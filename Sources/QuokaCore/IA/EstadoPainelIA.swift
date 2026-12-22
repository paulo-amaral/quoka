import Foundation

/// Ação sugerida dentro de uma bolha de erro no painel de IA.
public enum AcaoErroIA: String, Codable, Equatable, Sendable {
    case preferencias
    case gerirUso
    case continuarChatGPT

    public var titulo: String {
        switch self {
        case .preferencias: return "Abrir Preferências de IA…"
        case .gerirUso: return "Gerir uso"
        case .continuarChatGPT: return "Continuar com ChatGPT"
        }
    }
}

/// Código de erro específico de provedor de assinatura (para escolher o botão da bolha).
public enum CodigoErroAssinatura: String, Codable, Equatable, Sendable {
    case usageLimit = "usage_limit"
    case signedOut = "signed_out"

    public var acao: AcaoErroIA {
        switch self {
        case .usageLimit: return .gerirUso
        case .signedOut: return .continuarChatGPT
        }
    }
}

/// Trecho selecionado no PDF para perguntar à IA (chip A5).
public struct TrechoSelecionadoIA: Equatable, Sendable {
    public static let limiteCaracteres = 90

    /// Página real do documento (começa em 1).
    public let pagina: Int
    public let texto: String

    public init(pagina: Int, texto: String) {
        self.pagina = pagina
        self.texto = texto.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Texto curto do chip: `p. N: “…”`, limitado a 90 caracteres no trecho.
    public var textoChip: String {
        let normalizado = texto
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
        if normalizado.count <= Self.limiteCaracteres {
            return "p. \(pagina): “\(normalizado)”"
        }
        let fim = normalizado.index(normalizado.startIndex, offsetBy: Self.limiteCaracteres - 1)
        return "p. \(pagina): “\(normalizado[..<fim])…”"
    }
}

/// Textos e estados puros do painel de IA (A5, A9, P5–P7).
public enum EstadoPainelIA {
    /// Linha de progresso de preparação (A9).
    public static func textoProgresso(atual: Int, total: Int) -> String {
        let seguroTotal = max(1, total)
        let seguroAtual = min(max(0, atual), seguroTotal)
        return "A procurar no texto · \(seguroAtual) / \(seguroTotal) páginas"
    }

    /// Linha de cobrança/assinatura no rodapé (P6).
    public static func textoAssinatura(provedor: TipoProvedorIA?, assinatura: AssinaturaIA? = nil) -> String? {
        if let assinatura {
            switch assinatura {
            case .chatGPT: return "Usando o seu plano ChatGPT · Gerir uso"
            case .claude: return "Usando a sua assinatura Claude via Claude Code"
            }
        }
        switch provedor {
        case .apiUsuario: return "Cobrado pelo seu provedor"
        case .aparelho, .ollama, nil: return nil
        }
    }

    /// Mensagem de boas-vindas depois de ligar ChatGPT (P5).
    public static func boasVindasChatGPT(email: String) -> String {
        let limpo = email.trimmingCharacters(in: .whitespacesAndNewlines)
        return "Ligado como \(limpo). As perguntas usam o seu plano ChatGPT."
    }

    /// Decide se a boas-vindas do ChatGPT deve aparecer (uma vez por utilizador).
    public static func mostrarBoasVindasChatGPT(flagAtiva: Bool, conectado: Bool, jaDispensada: Bool) -> Bool {
        flagAtiva && conectado && !jaDispensada
    }

    /// Provedores de assinatura previstos na spec (atrás de `RecursosIA.loginAssinatura`).
    public enum AssinaturaIA: String, Codable, Equatable, Sendable {
        case chatGPT
        case claude
    }
}
