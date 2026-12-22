import Foundation
import QuokaCore

/// Chamadas HTTP comuns aos provedores. Mensagens de erro nunca incluem a chave nem o corpo da resposta.
enum Rede {
    static func pedido(
        _ url: URL,
        corpo: Data,
        chave: String? = nil,
        cabecalhosExtras: [String: String] = [:]
    ) -> URLRequest {
        var pedido = URLRequest(url: url)
        pedido.httpMethod = "POST"
        pedido.timeoutInterval = 180
        pedido.setValue("application/json", forHTTPHeaderField: "Content-Type")
        pedido.setValue("application/json", forHTTPHeaderField: "Accept")
        if let chave, !chave.isEmpty {
            pedido.setValue("Bearer \(chave)", forHTTPHeaderField: "Authorization")
        }
        for (campo, valor) in cabecalhosExtras {
            pedido.setValue(valor, forHTTPHeaderField: campo)
        }
        pedido.httpBody = corpo
        return pedido
    }

    static func enviar(_ pedido: URLRequest, mensagemOffline: String? = nil) async throws -> Data {
        do {
            let (dados, resposta) = try await URLSession.shared.data(for: pedido)
            try conferir(resposta)
            return dados
        } catch {
            throw traduzir(error, mensagemOffline: mensagemOffline)
        }
    }

    static func fluxo(_ pedido: URLRequest, mensagemOffline: String? = nil) async throws -> URLSession.AsyncBytes {
        do {
            let (bytes, resposta) = try await URLSession.shared.bytes(for: pedido)
            try conferir(resposta)
            return bytes
        } catch {
            throw traduzir(error, mensagemOffline: mensagemOffline)
        }
    }

    static func conferir(_ resposta: URLResponse) throws {
        guard let http = resposta as? HTTPURLResponse else {
            throw ErroIA.falhaRede("resposta inválida")
        }
        switch http.statusCode {
        case 200..<300:
            return
        case 401, 403:
            throw ErroIA.falhaRede("chave recusada pelo serviço (HTTP \(http.statusCode))")
        case 404:
            throw ErroIA.falhaRede("endereço ou modelo não encontrado (HTTP 404)")
        default:
            throw ErroIA.falhaRede("HTTP \(http.statusCode)")
        }
    }

    static func traduzir(_ erro: Error, mensagemOffline: String? = nil) -> Error {
        if erro is CancellationError { return ErroIA.cancelado }
        if let urlErro = erro as? URLError {
            if urlErro.code == .cancelled { return ErroIA.cancelado }
            if let mensagemOffline, [.cannotConnectToHost, .cannotFindHost, .networkConnectionLost, .timedOut].contains(urlErro.code) {
                return ErroIA.indisponivel(mensagemOffline)
            }
        }
        if erro is ErroIA { return erro }
        return ErroIA.falhaRede(erro.localizedDescription)
    }
}

/// Ollama rodando neste Mac (formato /api/chat).
struct ProvedorOllama: ProvedorIA {
    let tipo = TipoProvedorIA.ollama
    let orcamentoCaracteres = 6000
    let urlChat: URL
    let modelo: String
    private static let avisoOffline = "Abra o Ollama e ligue o servidor local."

    func responder(_ prompt: QuokaCore.Prompt) async throws -> String {
        let corpo = try FormatoOllama.corpo(modelo: modelo, prompt: prompt, transmitir: false)
        let dados = try await Rede.enviar(Rede.pedido(urlChat, corpo: corpo), mensagemOffline: Self.avisoOffline)
        return try FormatoOllama.interpretarLinha(dados).texto
    }

    func transmitir(_ prompt: QuokaCore.Prompt) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuacao in
            let tarefa = Task {
                do {
                    let corpo = try FormatoOllama.corpo(modelo: modelo, prompt: prompt, transmitir: true)
                    let bytes = try await Rede.fluxo(Rede.pedido(urlChat, corpo: corpo), mensagemOffline: Self.avisoOffline)
                    for try await linha in bytes.lines {
                        try Task.checkCancellation()
                        guard !linha.isEmpty else { continue }
                        let parte = try FormatoOllama.interpretarLinha(Data(linha.utf8))
                        if !parte.texto.isEmpty { continuacao.yield(parte.texto) }
                        if parte.fim { break }
                    }
                    continuacao.finish()
                } catch {
                    continuacao.finish(throwing: Rede.traduzir(error, mensagemOffline: Self.avisoOffline))
                }
            }
            continuacao.onTermination = { _ in tarefa.cancel() }
        }
    }
}

/// Endpoint compatível com OpenAI (OpenAI, LM Studio ou URL própria), com chave opcional.
struct ProvedorCompativel: ProvedorIA {
    let tipo: TipoProvedorIA
    let orcamentoCaracteres: Int
    let urlChat: URL
    let modelo: String
    /// Usada só no cabeçalho da requisição. Não é impressa nem gravada.
    let chave: String?
    let mensagemOffline: String?

    func responder(_ prompt: QuokaCore.Prompt) async throws -> String {
        let corpo = try FormatoCompativel.corpo(modelo: modelo, prompt: prompt, transmitir: false)
        let dados = try await Rede.enviar(
            Rede.pedido(urlChat, corpo: corpo, chave: chave),
            mensagemOffline: mensagemOffline
        )
        return try FormatoCompativel.textoDaResposta(dados)
    }

    func transmitir(_ prompt: QuokaCore.Prompt) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuacao in
            let tarefa = Task {
                do {
                    let corpo = try FormatoCompativel.corpo(modelo: modelo, prompt: prompt, transmitir: true)
                    let bytes = try await Rede.fluxo(
                        Rede.pedido(urlChat, corpo: corpo, chave: chave),
                        mensagemOffline: mensagemOffline
                    )
                    for try await linha in bytes.lines {
                        try Task.checkCancellation()
                        guard let parte = try FormatoCompativel.interpretarLinhaSSE(linha) else { continue }
                        if !parte.texto.isEmpty { continuacao.yield(parte.texto) }
                        if parte.fim { break }
                    }
                    continuacao.finish()
                } catch {
                    continuacao.finish(throwing: Rede.traduzir(error, mensagemOffline: mensagemOffline))
                }
            }
            continuacao.onTermination = { _ in tarefa.cancel() }
        }
    }
}

/// Anthropic API (/v1/messages), com chave no Keychain.
struct ProvedorAnthropic: ProvedorIA {
    let tipo = TipoProvedorIA.anthropic
    let orcamentoCaracteres = 24_000
    let urlMessages: URL
    let modelo: String
    let chave: String

    private var cabecalhos: [String: String] {
        [
            "x-api-key": chave,
            "anthropic-version": "2023-06-01"
        ]
    }

    func responder(_ prompt: QuokaCore.Prompt) async throws -> String {
        let corpo = try FormatoAnthropic.corpo(modelo: modelo, prompt: prompt, transmitir: false)
        let dados = try await Rede.enviar(Rede.pedido(urlMessages, corpo: corpo, cabecalhosExtras: cabecalhos))
        return try FormatoAnthropic.textoDaResposta(dados)
    }

    func transmitir(_ prompt: QuokaCore.Prompt) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuacao in
            let tarefa = Task {
                do {
                    let corpo = try FormatoAnthropic.corpo(modelo: modelo, prompt: prompt, transmitir: true)
                    let bytes = try await Rede.fluxo(Rede.pedido(urlMessages, corpo: corpo, cabecalhosExtras: cabecalhos))
                    for try await linha in bytes.lines {
                        try Task.checkCancellation()
                        guard let parte = try FormatoAnthropic.interpretarLinhaSSE(linha) else { continue }
                        if !parte.texto.isEmpty { continuacao.yield(parte.texto) }
                        if parte.fim { break }
                    }
                    continuacao.finish()
                } catch {
                    continuacao.finish(throwing: Rede.traduzir(error))
                }
            }
            continuacao.onTermination = { _ in tarefa.cancel() }
        }
    }
}

/// Monta o provedor pedido a partir das preferências. Falha com mensagem clara se faltar algo.
enum FabricaProvedor {
    static func criar(_ tipo: TipoProvedorIA) throws -> ProvedorIA {
        switch tipo {
        case .aparelho:
            if #available(macOS 26.0, *) {
                return ProvedorAparelho()
            }
            throw ErroIA.indisponivel("Apple Intelligence exige macOS 26 ou mais novo.")

        case .ollama:
            guard let url = FormatoOllama.url(base: PreferenciasIA.ollamaEndereco, caminho: "/api/chat") else {
                throw ErroIA.naoConfigurado("o endereço do Ollama (use http://localhost:11434)")
            }
            let modelo = PreferenciasIA.ollamaModelo
            guard !modelo.isEmpty else { throw ErroIA.naoConfigurado("o modelo do Ollama") }
            return ProvedorOllama(urlChat: url, modelo: modelo)

        case .lmStudio:
            guard let url = FormatoCompativel.urlChat(base: PreferenciasIA.lmStudioEndereco) else {
                throw ErroIA.naoConfigurado("o endereço do LM Studio (ex.: http://localhost:1234/v1)")
            }
            let modelo = PreferenciasIA.lmStudioModelo
            guard !modelo.isEmpty else { throw ErroIA.naoConfigurado("o modelo do LM Studio") }
            return ProvedorCompativel(
                tipo: .lmStudio,
                orcamentoCaracteres: 12_000,
                urlChat: url,
                modelo: modelo,
                chave: nil,
                mensagemOffline: "Abra o LM Studio e ligue o servidor local."
            )

        case .openAI:
            guard let url = FormatoCompativel.urlChat(base: "https://api.openai.com/v1") else {
                throw ErroIA.naoConfigurado("o endereço da OpenAI")
            }
            guard let chave = Chaveiro.ler(conta: .openAI) else {
                throw ErroIA.naoConfigurado("a chave da OpenAI")
            }
            return ProvedorCompativel(
                tipo: .openAI,
                orcamentoCaracteres: 24_000,
                urlChat: url,
                modelo: PreferenciasIA.openAIModelo,
                chave: chave,
                mensagemOffline: nil
            )

        case .anthropic:
            guard let url = FormatoAnthropic.urlMessages() else {
                throw ErroIA.naoConfigurado("o endereço da Anthropic")
            }
            guard let chave = Chaveiro.ler(conta: .anthropic) else {
                throw ErroIA.naoConfigurado("a chave da Anthropic")
            }
            return ProvedorAnthropic(
                urlMessages: url,
                modelo: PreferenciasIA.anthropicModelo,
                chave: chave
            )

        case .apiUsuario:
            guard let url = FormatoCompativel.urlChat(base: PreferenciasIA.apiEndereco) else {
                throw ErroIA.naoConfigurado("o endereço da API (começa com https://)")
            }
            let modelo = PreferenciasIA.apiModelo
            guard !modelo.isEmpty else { throw ErroIA.naoConfigurado("o modelo da API") }
            return ProvedorCompativel(
                tipo: .apiUsuario,
                orcamentoCaracteres: 24_000,
                urlChat: url,
                modelo: modelo,
                chave: Chaveiro.ler(conta: .apiUsuario),
                mensagemOffline: nil
            )

        case .chatGPT:
            return ProvedorChatGPT()

        case .claudeCode:
            guard let claude = ClaudeCodeLocal.executavel() else {
                throw ErroIA.indisponivel("Instale o Claude Code e entre com a sua assinatura do Claude.")
            }
            return ProvedorClaudeCode(executavel: claude)
        }
    }

    static func urlDestino(para tipo: TipoProvedorIA) -> URL? {
        switch tipo {
        case .aparelho, .ollama: return nil
        case .lmStudio: return FormatoCompativel.urlChat(base: PreferenciasIA.lmStudioEndereco)
        case .openAI: return FormatoCompativel.urlChat(base: "https://api.openai.com/v1")
        case .anthropic: return FormatoAnthropic.urlMessages()
        case .apiUsuario: return FormatoCompativel.urlChat(base: PreferenciasIA.apiEndereco)
        case .chatGPT: return FormatoChatGPT.urlRespostas
        case .claudeCode: return URL(string: "https://api.anthropic.com")
        }
    }
}
