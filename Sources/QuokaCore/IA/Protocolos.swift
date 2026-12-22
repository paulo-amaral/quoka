import Foundation

/// Formato do Ollama (/api/chat). Só monta e lê dados; o envio é feito pelo app.
public enum FormatoOllama {
    struct Mensagem: Codable, Equatable { let role: String; let content: String }
    struct Pedido: Codable { let model: String; let messages: [Mensagem]; let stream: Bool }
    struct Linha: Decodable { let message: Mensagem?; let done: Bool?; let error: String? }

    /// Endereço do Ollama. Só aceita o próprio Mac (http://localhost), para o texto do PDF não sair daqui.
    public static func url(base: String, caminho: String) -> URL? {
        let limpa = base.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: limpa), url.scheme?.lowercased() == "http",
              let host = url.host?.lowercased(), ["localhost", "127.0.0.1", "::1"].contains(host) else {
            return nil
        }
        var texto = limpa
        while texto.hasSuffix("/") { texto.removeLast() }
        return URL(string: texto + caminho)
    }

    public static func corpo(modelo: String, prompt: Prompt, transmitir: Bool) throws -> Data {
        let pedido = Pedido(model: modelo, messages: [
            Mensagem(role: "system", content: prompt.sistema),
            Mensagem(role: "user", content: prompt.usuario)
        ], stream: transmitir)
        let codificador = JSONEncoder()
        codificador.outputFormatting = [.sortedKeys]
        return try codificador.encode(pedido)
    }

    /// Uma linha da resposta (sem stream: a resposta toda; com stream: uma linha por pedaço).
    public static func interpretarLinha(_ dados: Data) throws -> (texto: String, fim: Bool) {
        let linha = try JSONDecoder().decode(Linha.self, from: dados)
        if let erro = linha.error { throw ErroIA.falhaRede(erro) }
        return (linha.message?.content ?? "", linha.done ?? false)
    }
}

/// Formato compatível com OpenAI (/chat/completions). A chave de API nunca entra aqui.
public enum FormatoCompativel {
    struct Mensagem: Codable, Equatable { let role: String; let content: String }
    struct Pedido: Codable { let model: String; let messages: [Mensagem]; let stream: Bool }
    struct Resposta: Decodable { let choices: [Escolha] }
    struct Escolha: Decodable { let message: Conteudo?; let delta: Conteudo? }
    struct Conteudo: Decodable { let content: String? }

    public static func corpo(modelo: String, prompt: Prompt, transmitir: Bool) throws -> Data {
        let pedido = Pedido(model: modelo, messages: [
            Mensagem(role: "system", content: prompt.sistema),
            Mensagem(role: "user", content: prompt.usuario)
        ], stream: transmitir)
        let codificador = JSONEncoder()
        codificador.outputFormatting = [.sortedKeys]
        return try codificador.encode(pedido)
    }

    public static func textoDaResposta(_ dados: Data) throws -> String {
        let resposta = try JSONDecoder().decode(Resposta.self, from: dados)
        return resposta.choices.first?.message?.content ?? ""
    }

    /// Uma linha SSE ("data: {...}" ou "data: [DONE]").
    public static func interpretarLinhaSSE(_ linha: String) throws -> (texto: String, fim: Bool)? {
        guard linha.hasPrefix("data:") else { return nil }
        let carga = linha.dropFirst(5).trimmingCharacters(in: .whitespaces)
        if carga == "[DONE]" { return ("", true) }
        let resposta = try JSONDecoder().decode(Resposta.self, from: Data(carga.utf8))
        return (resposta.choices.first?.delta?.content ?? "", false)
    }

    /// URL do endpoint. Só aceita https; http apenas para o próprio computador.
    public static func urlChat(base: String) -> URL? {
        let limpa = base.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: limpa), let esquema = url.scheme?.lowercased(), let host = url.host?.lowercased() else {
            return nil
        }
        let local = ["localhost", "127.0.0.1", "::1"].contains(host)
        guard esquema == "https" || (esquema == "http" && local) else { return nil }
        var texto = limpa
        while texto.hasSuffix("/") { texto.removeLast() }
        return URL(string: texto + "/chat/completions")
    }

    /// URL de listagem de modelos (/models), usada pelo LM Studio e endpoints compatíveis.
    public static func urlModels(base: String) -> URL? {
        let limpa = base.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: limpa), let esquema = url.scheme?.lowercased(), let host = url.host?.lowercased() else {
            return nil
        }
        let local = ["localhost", "127.0.0.1", "::1"].contains(host)
        guard esquema == "https" || (esquema == "http" && local) else { return nil }
        var texto = limpa
        while texto.hasSuffix("/") { texto.removeLast() }
        return URL(string: texto + "/models")
    }

    private struct ListaModelos: Decodable {
        struct Item: Decodable { let id: String }
        let data: [Item]
    }

    public static func modelosDaResposta(_ dados: Data) throws -> [String] {
        try JSONDecoder().decode(ListaModelos.self, from: dados).data.map(\.id)
    }
}

/// Formato da Anthropic API (/v1/messages). A chave fica no cabeçalho x-api-key, nunca aqui.
public enum FormatoAnthropic {
    struct Mensagem: Codable, Equatable { let role: String; let content: String }
    struct Pedido: Codable {
        let model: String
        let max_tokens: Int
        let system: String
        let messages: [Mensagem]
        let stream: Bool
    }
    struct Resposta: Decodable {
        struct Bloco: Decodable { let type: String?; let text: String? }
        let content: [Bloco]?
    }
    struct EventoSSE: Decodable {
        struct Delta: Decodable { let type: String?; let text: String? }
        let type: String?
        let delta: Delta?
    }

    public static func urlMessages(base: String = "https://api.anthropic.com/v1") -> URL? {
        let limpa = base.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: limpa), url.scheme?.lowercased() == "https" else { return nil }
        var texto = limpa
        while texto.hasSuffix("/") { texto.removeLast() }
        return URL(string: texto + "/messages")
    }

    public static func corpo(modelo: String, prompt: Prompt, transmitir: Bool, maxTokens: Int = 2048) throws -> Data {
        let pedido = Pedido(
            model: modelo,
            max_tokens: max(1, maxTokens),
            system: prompt.sistema,
            messages: [Mensagem(role: "user", content: prompt.usuario)],
            stream: transmitir
        )
        let codificador = JSONEncoder()
        codificador.outputFormatting = [.sortedKeys]
        return try codificador.encode(pedido)
    }

    public static func textoDaResposta(_ dados: Data) throws -> String {
        let resposta = try JSONDecoder().decode(Resposta.self, from: dados)
        return (resposta.content ?? [])
            .filter { $0.type == nil || $0.type == "text" }
            .compactMap(\.text)
            .joined()
    }

    public static func interpretarLinhaSSE(_ linha: String) throws -> (texto: String, fim: Bool)? {
        guard linha.hasPrefix("data:") else { return nil }
        let carga = linha.dropFirst(5).trimmingCharacters(in: .whitespaces)
        if carga == "[DONE]" { return ("", true) }
        let evento = try JSONDecoder().decode(EventoSSE.self, from: Data(carga.utf8))
        if evento.type == "message_stop" { return ("", true) }
        if evento.type == "content_block_delta", let texto = evento.delta?.text {
            return (texto, false)
        }
        return nil
    }
}
