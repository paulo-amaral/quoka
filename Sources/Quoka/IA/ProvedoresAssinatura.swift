import AppKit
import Foundation
import QuokaCore

/// Respostas pelo plano do ChatGPT da pessoa (ContaChatGPT).
struct ProvedorChatGPT: ProvedorIA {
    let tipo = TipoProvedorIA.chatGPT
    let orcamentoCaracteres = 24_000

    func responder(_ prompt: QuokaCore.Prompt) async throws -> String {
        var texto = ""
        for try await parte in transmitir(prompt) { texto += parte }
        guard !texto.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw ErroIA.respostaVazia }
        return texto
    }

    func transmitir(_ prompt: QuokaCore.Prompt) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuacao in
            let tarefa = Task {
                do {
                    let conta = await ContaChatGPT.compartilhada
                    let token = try await conta.tokenAcesso()
                    let modelo = try await Self.modelo(conta)
                    let corpo = try FormatoChatGPT.corpo(modelo: modelo, prompt: prompt)
                    let bytes = try await Rede.fluxo(Rede.pedido(FormatoChatGPT.urlRespostas, corpo: corpo, chave: token))
                    var concluiu = false
                    for try await linha in bytes.lines {
                        try Task.checkCancellation()
                        guard let parte = try FormatoChatGPT.interpretarLinhaSSE(linha) else { continue }
                        if !parte.texto.isEmpty { continuacao.yield(parte.texto) }
                        if parte.fim { concluiu = true; break }
                    }
                    guard concluiu else { throw ErroIA.falhaRede("o ChatGPT parou antes de terminar a resposta") }
                    continuacao.finish()
                } catch {
                    continuacao.finish(throwing: Rede.traduzir(error))
                }
            }
            continuacao.onTermination = { _ in tarefa.cancel() }
        }
    }

    /// O modelo escolhido em Preferências ou o primeiro que a conta lista.
    @MainActor
    private static func modelo(_ conta: ContaChatGPT) async throws -> String {
        if !PreferenciasIA.chatGPTModelo.isEmpty { return PreferenciasIA.chatGPTModelo }
        if conta.modelos.isEmpty { await conta.carregarModelos() }
        guard let primeiro = conta.modelos.first else {
            throw ErroIA.indisponivel("Nenhum modelo do ChatGPT está disponível para esta conta.")
        }
        return primeiro
    }
}

/// Respostas pela assinatura do Claude, usando o Claude Code que a pessoa instalou e em que entrou.
/// O Quoka não faz login, não lê nem guarda credenciais do Claude: chama o `claude` original, como
/// a Anthropic permite ("an end user signing in to the unmodified Claude Code binary").
struct ProvedorClaudeCode: ProvedorIA {
    let tipo = TipoProvedorIA.claudeCode
    let orcamentoCaracteres = 24_000
    let executavel: URL

    func responder(_ prompt: QuokaCore.Prompt) async throws -> String {
        // Sem ferramentas: o Claude Code só lê o texto enviado, nunca arquivos deste Mac.
        // Pasta temporária vazia, para não carregar instruções de nenhum projeto.
        let argumentos = ["-p", "--output-format", "text", "--tools", "", "--no-session-persistence",
                          "--strict-mcp-config", "--setting-sources", "user", "--system-prompt", prompt.sistema]
        let saida = try await ClaudeCodeLocal.rodar(executavel, argumentos, entrada: prompt.usuario, limite: 180)
        let texto = saida.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !texto.isEmpty else { throw ErroIA.respostaVazia }
        return texto
    }
}

/// O `claude` instalado neste Mac: onde está, se a pessoa entrou e como abrir o login da Anthropic.
enum ClaudeCodeLocal {
    /// Apps abertos pelo Finder não herdam o PATH do Terminal; estes são os lugares do instalador oficial e do Homebrew.
    static func executavel() -> URL? {
        let casa = FileManager.default.homeDirectoryForCurrentUser.path
        return ["\(casa)/.local/bin/claude", "\(casa)/.claude/local/claude", "/opt/homebrew/bin/claude", "/usr/local/bin/claude"]
            .first { FileManager.default.isExecutableFile(atPath: $0) }
            .map { URL(fileURLWithPath: $0) }
    }

    static func estado() async -> StatusClaudeCode.Estado? {
        guard let claude = executavel(),
              let saida = try? await rodar(claude, ["auth", "status", "--json"], entrada: nil, limite: 15) else { return nil }
        return StatusClaudeCode.ler(Data(saida.utf8))
    }

    /// Abre o Terminal com `claude auth login`: o login acontece no fluxo da própria Anthropic, no navegador.
    @MainActor
    static func abrirLogin() {
        guard let claude = executavel() else { return }
        let roteiro = FileManager.default.temporaryDirectory.appendingPathComponent("quoka-entrar-claude.command")
        let texto = """
        #!/bin/zsh
        '\(claude.path.replacingOccurrences(of: "'", with: "'\\''"))' auth login --claudeai
        echo
        echo "Pronto. Pode fechar esta janela e voltar ao Quoka."
        """
        do {
            try texto.write(to: roteiro, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: roteiro.path)
            NSWorkspace.shared.open(roteiro)
        } catch {
            NSWorkspace.shared.open(URL(string: "https://code.claude.com/docs/en/authentication")!)
        }
    }

    /// Roda o `claude` e devolve a saída padrão. Os avisos dele vão para a saída de erro, que é descartada.
    static func rodar(_ executavel: URL, _ argumentos: [String], entrada: String?, limite: TimeInterval) async throws -> String {
        let processo = Process()
        processo.executableURL = executavel
        processo.arguments = argumentos
        // Pasta própria e vazia (0700) a cada execução: na pasta temporária comum, um .claude/ ou CLAUDE.md
        // deixado por outro programa seria lido pelo claude. Sai ao terminar.
        let pasta = FileManager.default.temporaryDirectory.appendingPathComponent("quoka-claude-\(UUID().uuidString)")
        do {
            try FileManager.default.createDirectory(at: pasta, withIntermediateDirectories: false,
                                                    attributes: [.posixPermissions: 0o700])
        } catch {
            throw ErroIA.indisponivel("Não consegui preparar a pasta para o Claude: \(error.localizedDescription)")
        }
        defer { try? FileManager.default.removeItem(at: pasta) }
        processo.currentDirectoryURL = pasta
        let saida = Pipe()
        let entradaPipe = Pipe()
        processo.standardOutput = saida
        processo.standardError = FileHandle.nullDevice
        processo.standardInput = entradaPipe

        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuacao: CheckedContinuation<String, Error>) in
                // Lê a saída enquanto o processo roda: esperar o fim antes de ler trava se a resposta encher o pipe.
                DispatchQueue.global(qos: .userInitiated).async {
                    do {
                        try processo.run()
                    } catch {
                        return continuacao.resume(throwing: ErroIA.indisponivel("Não consegui abrir o Claude Code: \(error.localizedDescription)"))
                    }
                    if let entrada { entradaPipe.fileHandleForWriting.write(Data(entrada.utf8)) }
                    try? entradaPipe.fileHandleForWriting.close()
                    DispatchQueue.global().asyncAfter(deadline: .now() + limite) {
                        if processo.isRunning { processo.terminate() }
                    }
                    let dados = saida.fileHandleForReading.readDataToEndOfFile()
                    processo.waitUntilExit()
                    if processo.terminationReason == .uncaughtSignal {
                        continuacao.resume(throwing: ErroIA.cancelado)
                    } else if processo.terminationStatus != 0 {
                        continuacao.resume(throwing: ErroIA.indisponivel(
                            "O Claude Code não respondeu (código \(processo.terminationStatus)). Confira se você entrou nele em Preferências (⌘,)."))
                    } else {
                        continuacao.resume(returning: String(decoding: dados, as: UTF8.self))
                    }
                }
            }
        } onCancel: {
            if processo.isRunning { processo.terminate() }
        }
    }
}
