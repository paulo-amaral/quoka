import AppKit
import Foundation
import Network
import QuokaCore

/// Sessão do "Entrar com o ChatGPT", portada do Capy. Os tokens ficam no Chaveiro e nunca vão para log.
@MainActor
final class ContaChatGPT: ObservableObject {
    static let compartilhada = ContaChatGPT()

    enum Estado: Equatable {
        case fora, entrando, dentro(email: String?), falhou(String)
    }

    @Published private(set) var estado: Estado = .fora
    /// Modelos que esta conta pode usar, lidos depois do login.
    @Published private(set) var modelos: [String] = []

    private var sessao: SessaoChatGPT?
    private var renovacao: Task<SessaoChatGPT, Error>?
    private var tarefaEntrada: Task<Void, Never>?
    /// Muda a cada Sair ou Cancelar. Um login ou renovação que termina depois disso não grava a sessão:
    /// os tokens novos são revogados, para a conta não voltar sozinha ao Keychain.
    private var geracao = 0
    private var ouvinte: NWListener?
    private static let chaveIdHost = "chatgpt.idHost"

    private init() {
        sessao = SessaoChatGPT.carregar()
        if let sessao { estado = .dentro(email: sessao.email) }
    }

    var entrou: Bool { if case .dentro = estado { true } else { false } }

    // MARK: Entrar e sair

    func entrar() {
        guard estado != .entrando else { return }
        estado = .entrando
        let inicio = geracao
        tarefaEntrada = Task {
            do {
                let nova = try await autorizar()
                guard inicio == geracao else { await Self.revogar(nova); return }
                try nova.salvar()
                sessao = nova
                estado = .dentro(email: nova.email)
                await carregarModelos()
            } catch {
                guard inicio == geracao else { return }
                estado = .falhou((error as? LoginChatGPT.Erro)?.mensagem ?? error.localizedDescription)
            }
        }
    }

    func cancelarEntrada() {
        geracao += 1
        tarefaEntrada?.cancel()
        tarefaEntrada = nil
        ouvinte?.cancel()
        ouvinte = nil
        if estado == .entrando { estado = sessao.map { .dentro(email: $0.email) } ?? .fora }
    }

    func sair() {
        geracao += 1
        tarefaEntrada?.cancel()
        tarefaEntrada = nil
        renovacao?.cancel()
        renovacao = nil
        if let sessao { Task { await Self.revogar(sessao) } }
        SessaoChatGPT.apagar()
        sessao = nil
        modelos = []
        estado = .fora
    }

    private func autorizar() async throws -> SessaoChatGPT {
        let (porta, esperarRetorno) = try await abrirRetorno()
        defer { ouvinte?.cancel(); ouvinte = nil }
        let pedido = LoginChatGPT.PedidoAutorizacao(
            idHost: Self.idHost(),
            clienteEmitido: sessao?.cliente,
            enderecoRetorno: "http://127.0.0.1:\(porta)/auth/callback"
        )
        NSWorkspace.shared.open(pedido.url)
        let retorno = try await esperarRetorno()
        NSApp.activate(ignoringOtherApps: true)
        let cliente = try pedido.validar(retorno: retorno)
        return try await Self.trocar(codigo: retorno["code"] ?? "", pedido: pedido, cliente: cliente)
    }

    /// Escolhido uma vez e mantido: a OpenAI reconhece o Quoka deste Mac por ele.
    private static func idHost() -> String {
        if let salvo = UserDefaults.standard.string(forKey: chaveIdHost) { return salvo }
        let novo = "urn:uuid:\(UUID().uuidString.lowercased())"
        UserDefaults.standard.set(novo, forKey: chaveIdHost)
        return novo
    }

    /// Porta livre em 127.0.0.1 (a OpenAI pede "127.0.0.1", nunca "localhost"; só a porta pode variar).
    private func abrirRetorno() async throws -> (UInt16, () async throws -> [String: String]) {
        let parametros = NWParameters.tcp
        parametros.requiredLocalEndpoint = NWEndpoint.hostPort(host: "127.0.0.1", port: .any)
        let ouvinte = try NWListener(using: parametros)
        self.ouvinte = ouvinte

        let (fluxo, continuacao) = AsyncThrowingStream<[String: String], Error>.makeStream()
        ouvinte.newConnectionHandler = { conexao in
            conexao.start(queue: .main)
            conexao.receive(minimumIncompleteLength: 1, maximumLength: 16_384) { dados, _, _, _ in
                let linha = dados.flatMap { String(data: $0, encoding: .utf8) }?.components(separatedBy: "\r\n").first ?? ""
                let pagina = "<html><head><meta charset=\"utf-8\"></head><body style=\"font: 15px -apple-system; padding: 40px\">Pode fechar esta aba e voltar ao Quoka.</body></html>"
                let resposta = "HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: \(pagina.utf8.count)\r\nConnection: close\r\n\r\n\(pagina)"
                conexao.send(content: Data(resposta.utf8), completion: .contentProcessed { _ in conexao.cancel() })
                if let consulta = LoginChatGPT.consultaRetorno(linhaPedido: linha) { continuacao.yield(consulta) }
            }
        }
        let pronto = AsyncThrowingStream<UInt16, Error>.makeStream()
        ouvinte.stateUpdateHandler = { estado in
            switch estado {
            case .ready: pronto.continuation.yield(ouvinte.port?.rawValue ?? 0)
            case .failed(let erro): pronto.continuation.finish(throwing: erro); continuacao.finish(throwing: erro)
            case .cancelled: pronto.continuation.finish(); continuacao.finish(throwing: LoginChatGPT.Erro.cancelado)
            default: break
            }
        }
        ouvinte.start(queue: .main)
        var prontidao = pronto.stream.makeAsyncIterator()
        guard let porta = try await prontidao.next() else { throw LoginChatGPT.Erro.cancelado }

        let esperar: () async throws -> [String: String] = {
            // Cinco minutos para terminar no navegador; um pedido sem código nem erro é ignorado.
            try await withThrowingTaskGroup(of: [String: String].self) { grupo in
                grupo.addTask {
                    for try await consulta in fluxo where consulta["code"] != nil || consulta["error"] != nil { return consulta }
                    throw LoginChatGPT.Erro.cancelado
                }
                grupo.addTask { try await Task.sleep(nanoseconds: 300_000_000_000); throw LoginChatGPT.Erro.tempoEsgotado }
                defer { grupo.cancelAll() }
                return try await grupo.next() ?? [:]
            }
        }
        return (porta, esperar)
    }

    // MARK: Token para os pedidos

    /// Token válido, renovado quando venceu ou está para vencer. O token de renovação muda a cada uso,
    /// por isso pedidos simultâneos dividem uma renovação só.
    func tokenAcesso() async throws -> String {
        guard let sessao else { throw ErroIA.naoConfigurado("o login do ChatGPT") }
        if sessao.validade.timeIntervalSinceNow > 60 { return sessao.tokenAcesso }
        if let renovacao { return try await renovacao.value.tokenAcesso }
        let inicio = geracao
        let tarefa = Task { try await Self.renovar(sessao) }
        renovacao = tarefa
        defer { if inicio == geracao { renovacao = nil } }
        do {
            let nova = try await tarefa.value
            guard inicio == geracao else {
                await Self.revogar(nova)
                throw ErroIA.naoConfigurado("o login do ChatGPT")
            }
            try nova.salvar()
            self.sessao = nova
            return nova.tokenAcesso
        } catch LoginChatGPT.Erro.sessaoEncerrada {
            guard inicio == geracao else { throw ErroIA.naoConfigurado("o login do ChatGPT") }
            SessaoChatGPT.apagar()
            self.sessao = nil
            estado = .falhou(LoginChatGPT.Erro.sessaoEncerrada.mensagem)
            throw ErroIA.indisponivel(LoginChatGPT.Erro.sessaoEncerrada.mensagem)
        }
    }

    func carregarModelos() async {
        guard let token = try? await tokenAcesso() else { return }
        var pedido = URLRequest(url: FormatoChatGPT.urlModelos)
        pedido.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        guard let (dados, _) = try? await URLSession.shared.data(for: pedido) else { return }
        modelos = (try? FormatoChatGPT.modelosDaResposta(dados)) ?? []
    }

    // MARK: HTTP do login

    private struct RespostaToken: Decodable {
        let access_token: String
        let refresh_token: String?
        let id_token: String?
        let expires_in: Double
        let scope: String?
    }

    private static func trocar(codigo: String, pedido: LoginChatGPT.PedidoAutorizacao, cliente: String) async throws -> SessaoChatGPT {
        let resposta: RespostaToken = try await postarFormulario([
            "grant_type": "authorization_code", "client_id": cliente, "code": codigo,
            "code_verifier": pedido.verificador, "redirect_uri": pedido.enderecoRetorno, "resource": LoginChatGPT.recurso,
        ])
        guard resposta.scope?.split(separator: " ").contains(Substring(LoginChatGPT.escopoPlano)) == true else {
            throw LoginChatGPT.Erro.semPlano
        }
        guard let renovacao = resposta.refresh_token else { throw LoginChatGPT.Erro.servidor("O login não devolveu o token de renovação.") }
        let declaracoes = resposta.id_token.flatMap { LoginChatGPT.declaracoes(idToken: $0) }
        if let declaracoes, !LoginChatGPT.idTokenConfere(declaracoes, cliente: cliente, nonce: pedido.nonce) {
            throw LoginChatGPT.Erro.servidor("A resposta do login não era deste pedido.")
        }
        return SessaoChatGPT(cliente: cliente, tokenAcesso: resposta.access_token, tokenRenovacao: renovacao,
                             validade: Date().addingTimeInterval(resposta.expires_in),
                             email: declaracoes?["email"] as? String)
    }

    private static func renovar(_ sessao: SessaoChatGPT) async throws -> SessaoChatGPT {
        do {
            let resposta: RespostaToken = try await postarFormulario([
                "grant_type": "refresh_token", "client_id": sessao.cliente,
                "refresh_token": sessao.tokenRenovacao, "resource": LoginChatGPT.recurso,
            ])
            var nova = sessao
            nova.tokenAcesso = resposta.access_token
            nova.tokenRenovacao = resposta.refresh_token ?? sessao.tokenRenovacao
            nova.validade = Date().addingTimeInterval(resposta.expires_in)
            return nova
        } catch LoginChatGPT.Erro.servidor(let motivo) where motivo.contains("invalid_grant") {
            throw LoginChatGPT.Erro.sessaoEncerrada
        }
    }

    /// Melhor esforço: sair sem conseguir falar com a OpenAI ainda apaga os tokens deste Mac.
    private static func revogar(_ sessao: SessaoChatGPT) async {
        struct Descoberta: Decodable { let revocation_endpoint: String? }
        guard let (dados, _) = try? await URLSession.shared.data(from: URL(string: "\(LoginChatGPT.emissor)/.well-known/openid-configuration")!),
              let destino = (try? JSONDecoder().decode(Descoberta.self, from: dados))?.revocation_endpoint,
              let url = URL(string: destino) else { return }
        var pedido = URLRequest(url: url)
        pedido.httpMethod = "POST"
        pedido.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        pedido.httpBody = LoginChatGPT.corpoFormulario(["token": sessao.tokenRenovacao, "token_type_hint": "refresh_token", "client_id": sessao.cliente])
        _ = try? await URLSession.shared.data(for: pedido)
    }

    private static func postarFormulario<T: Decodable>(_ campos: [String: String]) async throws -> T {
        var pedido = URLRequest(url: URL(string: "\(LoginChatGPT.emissor)/api/accounts/oauth/token")!)
        pedido.httpMethod = "POST"
        pedido.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        pedido.httpBody = LoginChatGPT.corpoFormulario(campos)
        let (dados, resposta) = try await URLSession.shared.data(for: pedido)
        let codigo = (resposta as? HTTPURLResponse)?.statusCode ?? 0
        guard codigo == 200 else {
            let falha = try? JSONDecoder().decode(FalhaToken.self, from: dados)
            let motivo = [falha?.error, falha?.error_description].compactMap { $0 }.joined(separator: ": ")
            throw LoginChatGPT.Erro.servidor(motivo.isEmpty ? "A OpenAI recusou o login (HTTP \(codigo))." : motivo)
        }
        return try JSONDecoder().decode(T.self, from: dados)
    }
}

private struct FalhaToken: Decodable { let error: String?; let error_description: String? }

/// Sessão salva: um item do Chaveiro com o registro em JSON.
struct SessaoChatGPT: Codable {
    var cliente: String
    var tokenAcesso: String
    var tokenRenovacao: String
    var validade: Date
    var email: String?

    static func carregar() -> SessaoChatGPT? {
        guard let json = Chaveiro.ler(conta: .sessaoChatGPT) else { return nil }
        return try? JSONDecoder().decode(SessaoChatGPT.self, from: Data(json.utf8))
    }

    func salvar() throws {
        let json = String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
        guard Chaveiro.salvar(json, conta: .sessaoChatGPT) else {
            throw LoginChatGPT.Erro.servidor("O Chaveiro do macOS recusou guardar o login.")
        }
    }

    static func apagar() {
        Chaveiro.apagar(conta: .sessaoChatGPT)
    }
}
