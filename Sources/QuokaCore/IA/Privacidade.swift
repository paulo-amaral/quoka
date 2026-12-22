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
    /// Diz se o endereço aponta para o próprio Mac (localhost / 127.0.0.1 / ::1).
    public static func ehLocalhost(_ endereco: String) -> Bool {
        let limpa = endereco.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: limpa), let host = url.host?.lowercased() else { return false }
        return ["localhost", "127.0.0.1", "::1"].contains(host)
    }

    /// Com resposta já dada, vale o provedor que respondeu. Senão, vale o modo escolhido.
    /// No modo automático, sem resposta ainda, o aviso diz que a escolha vem na pergunta.
    public static func indicador(
        modo: ModoIA,
        usado: TipoProvedorIA?,
        lmStudioLocal: Bool = true,
        apiLocal: Bool = false
    ) -> IndicadorPrivacidade {
        if let usado {
            return indicador(para: usado, lmStudioLocal: lmStudioLocal, apiLocal: apiLocal)
        }
        switch modo {
        case .automatico:
            return IndicadorPrivacidade(texto: "Escolhe ao perguntar", saiDoMac: false, simbolo: "sparkles")
        case .aparelho, .ollama:
            return IndicadorPrivacidade(texto: "Neste Mac", saiDoMac: false, simbolo: "desktopcomputer")
        case .lmStudio:
            return lmStudioLocal
                ? IndicadorPrivacidade(texto: "Neste Mac", saiDoMac: false, simbolo: "desktopcomputer")
                : IndicadorPrivacidade(texto: "Envia para o seu servidor", saiDoMac: true, simbolo: "arrow.up.forward.app")
        case .openAI:
            return IndicadorPrivacidade(texto: "Envia para OpenAI", saiDoMac: true, simbolo: "arrow.up.forward.app")
        case .anthropic:
            return IndicadorPrivacidade(texto: "Envia para Anthropic", saiDoMac: true, simbolo: "arrow.up.forward.app")
        case .chatGPT:
            return IndicadorPrivacidade(texto: "Envia para OpenAI", saiDoMac: true, simbolo: "arrow.up.forward.app")
        case .claudeCode:
            return IndicadorPrivacidade(texto: "Envia para Anthropic", saiDoMac: true, simbolo: "arrow.up.forward.app")
        case .apiUsuario:
            return apiLocal
                ? IndicadorPrivacidade(texto: "Neste Mac", saiDoMac: false, simbolo: "desktopcomputer")
                : IndicadorPrivacidade(texto: "Envia para o seu servidor", saiDoMac: true, simbolo: "arrow.up.forward.app")
        }
    }

    private static func indicador(para tipo: TipoProvedorIA, lmStudioLocal: Bool, apiLocal: Bool) -> IndicadorPrivacidade {
        switch tipo {
        case .aparelho, .ollama:
            return IndicadorPrivacidade(texto: "Neste Mac", saiDoMac: false, simbolo: "desktopcomputer")
        case .lmStudio:
            return lmStudioLocal
                ? IndicadorPrivacidade(texto: "Neste Mac", saiDoMac: false, simbolo: "desktopcomputer")
                : IndicadorPrivacidade(texto: "Envia para o seu servidor", saiDoMac: true, simbolo: "arrow.up.forward.app")
        case .openAI:
            return IndicadorPrivacidade(texto: "Envia para OpenAI", saiDoMac: true, simbolo: "arrow.up.forward.app")
        case .anthropic:
            return IndicadorPrivacidade(texto: "Envia para Anthropic", saiDoMac: true, simbolo: "arrow.up.forward.app")
        case .chatGPT:
            return IndicadorPrivacidade(texto: "Envia para OpenAI", saiDoMac: true, simbolo: "arrow.up.forward.app")
        case .claudeCode:
            return IndicadorPrivacidade(texto: "Envia para Anthropic", saiDoMac: true, simbolo: "arrow.up.forward.app")
        case .apiUsuario:
            return apiLocal
                ? IndicadorPrivacidade(texto: "Neste Mac", saiDoMac: false, simbolo: "desktopcomputer")
                : IndicadorPrivacidade(texto: "Envia para o seu servidor", saiDoMac: true, simbolo: "arrow.up.forward.app")
        }
    }
}
