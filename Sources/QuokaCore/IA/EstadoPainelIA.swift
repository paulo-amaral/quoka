import Foundation

/// Ação sugerida dentro de uma bolha de erro no painel de IA.
public enum AcaoErroIA: String, Codable, Equatable, Sendable {
    case preferencias

    public var titulo: String {
        "Abrir Preferências de IA…"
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

/// Textos e estados puros do painel de IA (A5, A9).
public enum EstadoPainelIA {
    /// Linha de progresso de preparação (A9).
    public static func textoProgresso(atual: Int, total: Int) -> String {
        let seguroTotal = max(1, total)
        let seguroAtual = min(max(0, atual), seguroTotal)
        return "A procurar no texto · \(seguroAtual) / \(seguroTotal) páginas"
    }

    /// Linha de cobrança no rodapé para provedores em nuvem.
    public static func textoCobranca(provedor: TipoProvedorIA?, saiDoMac: Bool) -> String? {
        guard saiDoMac else { return nil }
        switch provedor {
        case .openAI, .anthropic, .apiUsuario:
            return "Cobrado pelo seu provedor"
        case .chatGPT, .claudeCode:
            return "Usa o seu plano"
        case .aparelho, .ollama, .lmStudio, nil:
            return nil
        }
    }
}
