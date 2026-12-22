import Foundation

/// Erros da camada de IA. A mensagem já está em português para a interface.
public enum ErroIA: Error, Equatable, Sendable {
    case indisponivel(String)
    case naoConfigurado(String)
    case falhaRede(String)
    case respostaVazia
    case semTexto
    case orcamentoExcedido
    case consentimentoNecessario
    case cancelado

    public var mensagem: String {
        switch self {
        case .indisponivel(let motivo): return motivo
        case .naoConfigurado(let o): return "Configure \(o) em Preferências (⌘,)."
        case .falhaRede(let motivo): return "Não consegui falar com o provedor: \(motivo)"
        case .respostaVazia: return "O provedor não devolveu texto. Tente de novo."
        case .semTexto: return "Não encontrei texto neste PDF. Ele pode ser só imagem; o OCR chega numa versão futura."
        case .orcamentoExcedido: return "O documento é grande demais para resumir de uma vez. Resuma menos páginas."
        case .consentimentoNecessario: return "Envio para API externa não autorizado."
        case .cancelado: return "Resposta interrompida."
        }
    }
}
