import Foundation

/// Aviso de onde o texto vai, mostrado ao lado do seletor de provedor. Não depende só de cor.
public struct IndicadorPrivacidade: Equatable, Sendable {
    /// Texto curto ao lado do ícone.
    public let texto: String
    /// Verdadeiro quando o texto do PDF sai do Mac.
    public let saiDoMac: Bool
    /// Nome do símbolo do sistema (SF Symbols).
    public let simbolo: String
}

public enum Privacidade {
    /// Com resposta já dada, vale o provedor que respondeu. Senão, vale o modo escolhido.
    /// No modo automático, sem resposta ainda, o aviso diz que a escolha vem na pergunta.
    public static func indicador(modo: ModoIA, usado: TipoProvedorIA?) -> IndicadorPrivacidade {
        if let usado {
            return indicador(para: usado)
        }
        switch modo {
        case .automatico:
            return IndicadorPrivacidade(texto: "Escolhe ao perguntar", saiDoMac: false, simbolo: "sparkles")
        case .aparelho, .ollama:
            return IndicadorPrivacidade(texto: "Neste Mac", saiDoMac: false, simbolo: "desktopcomputer")
        case .apiUsuario:
            return IndicadorPrivacidade(texto: "Envia para o seu servidor", saiDoMac: true, simbolo: "arrow.up.forward.app")
        }
    }

    private static func indicador(para tipo: TipoProvedorIA) -> IndicadorPrivacidade {
        switch tipo {
        case .aparelho, .ollama:
            return IndicadorPrivacidade(texto: "Neste Mac", saiDoMac: false, simbolo: "desktopcomputer")
        case .apiUsuario:
            return IndicadorPrivacidade(texto: "Envia para o seu servidor", saiDoMac: true, simbolo: "arrow.up.forward.app")
        }
    }
}
