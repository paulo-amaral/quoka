import Foundation
import QuokaCore

/// Chamadas HTTP comuns aos provedores. Mensagens de erro nunca incluem a chave nem o corpo da resposta.
enum Rede {
    static func pedido(_ url: URL, corpo: Data, chave: String? = nil) -> URLRequest {
        var pedido = URLRequest(url: url)
        pedido.httpMethod = "POST"
        pedido.timeoutInterval = 180
        pedido.setValue("application/json", forHTTPHeaderField: "Content-Type")
        pedido.setValue("application/json", forHTTPHeaderField: "Accept")
        if let chave {
            pedido.setValue("Bearer \(chave)", forHTTPHeaderField: "Authorization")
        }
        pedido.httpBody = corpo
        return pedido
    }

    static func enviar(_ pedido: URLRequest) async throws -> Data {
        do {
            let (dados, resposta) = try await URLSession.shared.data(for: pedido)
            try conferir(resposta)
            return dados
        } catch {
            throw traduzir(error)
        }
    }

    static func fluxo(_ pedido: URLRequest) async throws -> URLSession.AsyncBytes {
        do {
            let (bytes, resposta) = try await URLSession.shared.bytes(for: pedido)
            try conferir(resposta)
            return bytes
        } catch {
            throw traduzir(error)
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

    static func traduzir(_ erro: Error) -> Error {
        if erro is CancellationError { return ErroIA.cancelado }
        if let urlErro = erro as? URLError, urlErro.code == .cancelled { return ErroIA.cancelado }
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

    func responder(_ prompt: QuokaCore.Prompt) async throws -> String {
        let corpo = try FormatoOllama.corpo(modelo: modelo, prompt: prompt, transmitir: false)
        let dados = try await Rede.enviar(Rede.pedido(urlChat, corpo: corpo))
        return try FormatoOllama.interpretarLinha(dados).texto
    }

    func transmitir(_ prompt: QuokaCore.Prompt) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuacao in
            let tarefa = Task {
                do {
                    let corpo = try FormatoOllama.corpo(modelo: modelo, prompt: prompt, transmitir: true)
                    let bytes = try await Rede.fluxo(Rede.pedido(urlChat, corpo: corpo))
                    for try await linha in bytes.lines {
                        try Task.checkCancellation()
                        guard !linha.isEmpty else { continue }
                        let parte = try FormatoOllama.interpretarLinha(Data(linha.utf8))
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

/// Endpoint compatível com OpenAI, com chave do próprio usuário (formato /chat/completions).
struct ProvedorCompativel: ProvedorIA {
    let tipo = TipoProvedorIA.apiUsuario
    let orcamentoCaracteres = 24_000
    let urlChat: URL
    let modelo: String
    /// Usada só no cabeçalho da requisição. Não é impressa nem gravada.
    let chave: String

    func responder(_ prompt: QuokaCore.Prompt) async throws -> String {
        let corpo = try FormatoCompativel.corpo(modelo: modelo, prompt: prompt, transmitir: false)
        let dados = try await Rede.enviar(Rede.pedido(urlChat, corpo: corpo, chave: chave))
        return try FormatoCompativel.textoDaResposta(dados)
    }

    func transmitir(_ prompt: QuokaCore.Prompt) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuacao in
            let tarefa = Task {
                do {
                    let corpo = try FormatoCompativel.corpo(modelo: modelo, prompt: prompt, transmitir: true)
                    let bytes = try await Rede.fluxo(Rede.pedido(urlChat, corpo: corpo, chave: chave))
                    for try await linha in bytes.lines {
                        try Task.checkCancellation()
                        guard let parte = try FormatoCompativel.interpretarLinhaSSE(linha) else { continue }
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

        case .apiUsuario:
            guard let url = FormatoCompativel.urlChat(base: PreferenciasIA.apiEndereco) else {
                throw ErroIA.naoConfigurado("o endereço da API (começa com https://)")
            }
            let modelo = PreferenciasIA.apiModelo
            guard !modelo.isEmpty else { throw ErroIA.naoConfigurado("o modelo da API") }
            guard let chave = Chaveiro.ler() else { throw ErroIA.naoConfigurado("a chave de API") }
            return ProvedorCompativel(urlChat: url, modelo: modelo, chave: chave)
        }
    }
}
