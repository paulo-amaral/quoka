import Foundation

/// De onde vem a resposta. Usado para escolha automática e para o aviso de privacidade.
public enum TipoProvedorIA: String, Codable, CaseIterable, Sendable {
    /// Modelo do próprio aparelho (Apple Foundation Models). Nada sai do Mac.
    case aparelho
    /// Ollama rodando neste Mac. Nada sai do Mac.
    case ollama
    /// LM Studio (servidor compatível com OpenAI, padrão localhost:1234/v1).
    case lmStudio
    /// OpenAI oficial (api.openai.com), com chave no Keychain.
    case openAI
    /// Anthropic oficial (api.anthropic.com), com chave no Keychain.
    case anthropic
    /// Endpoint compatível com OpenAI configurado pelo usuário (chave opcional).
    case apiUsuario
    /// Plano do ChatGPT da pessoa, com login pelo navegador (Sign in with ChatGPT).
    case chatGPT
    /// Assinatura do Claude da pessoa, pelo Claude Code que ela instalou e em que entrou.
    case claudeCode

    /// Verdadeiro para provedores em nuvem fixa. Para LM Studio e Compatível, depende da URL.
    public var saiDoMac: Bool {
        switch self {
        case .aparelho, .ollama, .lmStudio: return false
        case .openAI, .anthropic, .apiUsuario, .chatGPT, .claudeCode: return true
        }
    }

    public var nome: String {
        switch self {
        case .aparelho: return "Apple Intelligence (no aparelho)"
        case .ollama: return "Ollama (neste Mac)"
        case .lmStudio: return "LM Studio"
        case .openAI: return "OpenAI (API)"
        case .anthropic: return "Anthropic (API)"
        case .apiUsuario: return "Compatível com OpenAI"
        case .chatGPT: return "ChatGPT (sua assinatura)"
        case .claudeCode: return "Claude (sua assinatura)"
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
