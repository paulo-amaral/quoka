import Foundation

/// De onde vem a resposta. Usado para escolha automática e para o aviso de privacidade.
public enum TipoProvedorIA: String, Codable, CaseIterable, Sendable {
    /// Modelo do próprio aparelho (Apple Foundation Models). Nada sai do Mac.
    case aparelho
    /// Ollama rodando neste Mac. Nada sai do Mac.
    case ollama
    /// Endpoint compatível com OpenAI configurado pelo usuário. O texto sai do Mac.
    case apiUsuario

    public var saiDoMac: Bool { self == .apiUsuario }

    public var nome: String {
        switch self {
        case .aparelho: return "Apple Intelligence (no aparelho)"
        case .ollama: return "Ollama (neste Mac)"
        case .apiUsuario: return "Chave de API própria"
        }
    }
}

/// Instrução para o modelo: regras e conteúdo separados.
public struct Prompt: Equatable, Sendable {
    public let sistema: String
    public let usuario: String

    public init(sistema: String, usuario: String) {
        self.sistema = sistema
        self.usuario = usuario
    }
}

/// Contrato único dos provedores de IA. Os adaptadores ficam na camada de app.
public protocol ProvedorIA: Sendable {
    var tipo: TipoProvedorIA { get }
    /// Quantos caracteres de contexto o provedor aceita por pedido (texto dos trechos mais a instrução).
    var orcamentoCaracteres: Int { get }
    func responder(_ prompt: Prompt) async throws -> String
    /// Respostas em partes. Por padrão entrega a resposta inteira de uma vez.
    func transmitir(_ prompt: Prompt) -> AsyncThrowingStream<String, Error>
}

public extension ProvedorIA {
    func transmitir(_ prompt: Prompt) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuacao in
            let tarefa = Task {
                do {
                    let texto = try await responder(prompt)
                    continuacao.yield(texto)
                    continuacao.finish()
                } catch {
                    continuacao.finish(throwing: error)
                }
            }
            continuacao.onTermination = { _ in tarefa.cancel() }
        }
    }
}
