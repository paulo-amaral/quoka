import Foundation
import CryptoKit

/// "Entrar com o ChatGPT": a pessoa usa o próprio plano do ChatGPT em vez de uma chave de API.
/// Fluxo da OpenAI para apps locais de código aberto: OAuth com PKCE no navegador, retorno num
/// endereço 127.0.0.1 deste Mac e registro dinâmico do cliente no primeiro login. Portado do Capy.
/// https://developers.openai.com/siwc/token-sharing-open-source/sign-in
/// Aqui ficam só as partes sem rede, para teste; a conta e o Chaveiro ficam no app.
public enum LoginChatGPT {
    public static let emissor = "https://auth.openai.com"
    public static let recurso = "https://api.openai.com/v1"
    public static let escopoPlano = "chatgpt.tokens.use.direct"

    public enum Erro: Error, Equatable, Sendable {
        case cancelado, tempoEsgotado, estadoDiferente, negado, semPlano, sessaoEncerrada
        case servidor(String)

        public var mensagem: String {
            switch self {
            case .cancelado: return "O login foi cancelado."
            case .tempoEsgotado: return "O login passou de 5 minutos. Tente de novo."
            case .estadoDiferente: return "A resposta do login não era deste pedido e foi ignorada. Tente de novo."
            case .negado: return "O acesso não foi permitido no navegador."
            case .semPlano: return "Esta conta não liberou o uso do plano do ChatGPT. É preciso ChatGPT Plus ou Pro."
            case .sessaoEncerrada: return "A sessão do ChatGPT terminou. Entre de novo em Preferências (⌘,)."
            case .servidor(let motivo): return motivo
            }
        }
    }

    public struct PedidoAutorizacao: Sendable {
        public let idHost: String
        /// Cliente que a OpenAI emitiu no primeiro login; nil registra o Quoka de novo.
        public let clienteEmitido: String?
        public let enderecoRetorno: String
        public let estado: String
        public let nonce: String
        public let verificador: String

        public init(idHost: String, clienteEmitido: String?, enderecoRetorno: String,
                    estado: String = LoginChatGPT.token(), nonce: String = LoginChatGPT.token(),
                    verificador: String = LoginChatGPT.token(bytes: 64)) {
            self.idHost = idHost
            self.clienteEmitido = clienteEmitido
            self.enderecoRetorno = enderecoRetorno
            self.estado = estado
            self.nonce = nonce
            self.verificador = verificador
        }

        public var url: URL {
            var componentes = URLComponents(string: "\(LoginChatGPT.emissor)/api/accounts/authorize")!
            var itens: [URLQueryItem] = [
                .init(name: "client_id", value: clienteEmitido ?? "dynamic_agent_client"),
                .init(name: "ext_agent_host_id", value: idHost),
                .init(name: "response_type", value: "code"),
                .init(name: "redirect_uri", value: enderecoRetorno),
                .init(name: "scope", value: "openid profile email offline_access resource.invoke \(LoginChatGPT.escopoPlano)"),
                .init(name: "resource", value: LoginChatGPT.recurso),
                .init(name: "state", value: estado),
                .init(name: "nonce", value: nonce),
                .init(name: "code_challenge", value: LoginChatGPT.desafio(para: verificador)),
                .init(name: "code_challenge_method", value: "S256"),
            ]
            if clienteEmitido == nil { itens.append(.init(name: "agent_name_hint", value: "Quoka")) }
            componentes.queryItems = itens
            return componentes.url!
        }

        /// Confere o retorno e devolve o cliente para trocar o código: o recém-emitido ou o salvo.
        public func validar(retorno: [String: String]) throws -> String {
            guard retorno["state"] == estado else { throw Erro.estadoDiferente }
            if retorno["error"] != nil { throw Erro.negado }
            guard retorno["code"]?.isEmpty == false, let cliente = retorno["client_id"] ?? clienteEmitido else {
                throw Erro.servidor("A resposta do login veio sem código.")
            }
            return cliente
        }
    }

    public static func token(bytes: Int = 32) -> String {
        base64URL(Data((0..<bytes).map { _ in UInt8.random(in: .min ... .max) }))
    }

    public static func desafio(para verificador: String) -> String {
        base64URL(Data(SHA256.hash(data: Data(verificador.utf8))))
    }

    public static func base64URL(_ dados: Data) -> String {
        dados.base64EncodedString().replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
    }

    /// "GET /auth/callback?code=…&state=… HTTP/1.1" vira a consulta; qualquer outro caminho dá nil.
    public static func consultaRetorno(linhaPedido: String) -> [String: String]? {
        let partes = linhaPedido.split(separator: " ")
        guard partes.count >= 2, partes[0] == "GET",
              let componentes = URLComponents(string: "http://127.0.0.1\(partes[1])"),
              componentes.path == "/auth/callback" else { return nil }
        return Dictionary((componentes.queryItems ?? []).map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { primeiro, _ in primeiro })
    }

    public static func corpoFormulario(_ campos: [String: String]) -> Data {
        var permitidos = CharacterSet.alphanumerics
        permitidos.insert(charactersIn: "-._~")
        return Data(campos.sorted { $0.key < $1.key }
            .map { "\($0.key)=\($0.value.addingPercentEncoding(withAllowedCharacters: permitidos) ?? "")" }
            .joined(separator: "&").utf8)
    }

    /// Parte do meio do JWT, decodificada. A assinatura não é conferida: o token chega direto da OpenAI
    /// por TLS, e emissor, público e nonce são conferidos na troca do código.
    public static func declaracoes(idToken: String) -> [String: Any]? {
        let partes = idToken.split(separator: ".")
        guard partes.count == 3 else { return nil }
        var carga = String(partes[1]).replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        carga += String(repeating: "=", count: (4 - carga.count % 4) % 4)
        guard let dados = Data(base64Encoded: carga) else { return nil }
        return try? JSONSerialization.jsonObject(with: dados) as? [String: Any]
    }

    /// O id_token é deste pedido: emissor da OpenAI, público com o cliente e o mesmo nonce.
    public static func idTokenConfere(_ declaracoes: [String: Any], cliente: String, nonce: String) -> Bool {
        let publico = (declaracoes["aud"] as? [String]) ?? (declaracoes["aud"] as? String).map { [$0] } ?? []
        return declaracoes["iss"] as? String == emissor && publico.contains(cliente) && declaracoes["nonce"] as? String == nonce
    }
}

/// Respostas pelo plano do ChatGPT: Responses API com `store: false` e `stream: true`.
/// Essa rota recusa temperatura e limite de tokens, por isso eles não vão no pedido.
/// https://developers.openai.com/siwc/token-sharing-open-source/models-and-inference
public enum FormatoChatGPT {
    private struct Pedido: Encodable {
        struct Mensagem: Encodable { let role: String; let content: String }
        let model: String
        let instructions: String
        let input: [Mensagem]
        let store = false
        let stream = true
    }

    private struct Evento: Decodable {
        struct Falha: Decodable { let code: String?; let message: String? }
        struct Corpo: Decodable { let error: Falha? }
        let type: String
        let delta: String?
        let response: Corpo?
    }

    public static var urlRespostas: URL { URL(string: "\(LoginChatGPT.recurso)/responses")! }
    public static var urlModelos: URL { URL(string: "\(LoginChatGPT.recurso)/models")! }

    public static func corpo(modelo: String, prompt: Prompt) throws -> Data {
        let codificador = JSONEncoder()
        codificador.outputFormatting = [.sortedKeys]
        return try codificador.encode(Pedido(model: modelo, instructions: prompt.sistema,
                                             input: [.init(role: "user", content: prompt.usuario)]))
    }

    /// Uma linha do fluxo. O texto chega em `response.output_text.delta`; só `response.completed` fecha a resposta.
    public static func interpretarLinhaSSE(_ linha: String) throws -> (texto: String, fim: Bool)? {
        guard linha.hasPrefix("data:") else { return nil }
        let carga = linha.dropFirst(5).trimmingCharacters(in: .whitespaces)
        if carga == "[DONE]" { return ("", true) }
        guard let evento = try? JSONDecoder().decode(Evento.self, from: Data(carga.utf8)) else { return nil }
        switch evento.type {
        case "response.output_text.delta":
            return (evento.delta ?? "", false)
        case "response.completed":
            return ("", true)
        case "response.incomplete":
            throw ErroIA.indisponivel("O ChatGPT deixou a resposta incompleta.")
        case "response.failed", "error":
            let falha = evento.response?.error
            switch falha?.code {
            case "subscription_sharing_usage_limit_exceeded":
                throw ErroIA.indisponivel("O limite de uso do seu plano do ChatGPT acabou. Ele volta depois de um tempo (chatgpt.com/settings/usage).")
            case "subscription_sharing_usage_unavailable":
                throw ErroIA.indisponivel("O uso do plano do ChatGPT não está disponível para esta conta agora.")
            default:
                throw ErroIA.falhaRede("o ChatGPT falhou (\(falha?.message ?? falha?.code ?? "erro desconhecido"))")
            }
        default:
            return nil
        }
    }

    /// Modelos que a conta pode usar: os de `visibility == "list"`, ou todos se o campo não vier.
    public static func modelosDaResposta(_ dados: Data) throws -> [String] {
        struct Lista: Decodable {
            struct Item: Decodable { let slug: String?; let id: String?; let visibility: String? }
            let models: [Item]?
            let data: [Item]?
        }
        let lista = try JSONDecoder().decode(Lista.self, from: dados)
        return (lista.models ?? lista.data ?? []).compactMap { item in
            guard item.visibility == nil || item.visibility == "list" else { return nil }
            return item.slug ?? item.id
        }
    }
}

/// Estado do Claude Code instalado neste Mac, lido de `claude auth status --json`.
/// O Quoka não faz login no Claude: a pessoa entra no próprio Claude Code, pelo fluxo da Anthropic.
public enum StatusClaudeCode {
    public struct Estado: Equatable, Sendable {
        public let entrou: Bool
        /// "pro", "max" e assim por diante; nil quando o login é por chave de API ou não veio.
        public let assinatura: String?

        public init(entrou: Bool, assinatura: String?) {
            self.entrou = entrou
            self.assinatura = assinatura
        }
    }

    public static func ler(_ dados: Data) -> Estado? {
        struct Bruto: Decodable { let loggedIn: Bool?; let subscriptionType: String? }
        guard let bruto = try? JSONDecoder().decode(Bruto.self, from: dados), let entrou = bruto.loggedIn else { return nil }
        return Estado(entrou: entrou, assinatura: bruto.subscriptionType)
    }
}
