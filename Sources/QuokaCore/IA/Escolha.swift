import Foundation

/// Preferência do usuário: escolha automática ou um provedor fixo.
public enum ModoIA: String, Codable, CaseIterable, Sendable {
    case automatico, aparelho, ollama, lmStudio, openAI, anthropic, apiUsuario, chatGPT, claudeCode
}

/// Quais provedores estão prontos agora. A camada de app preenche cada campo.
public struct DisponibilidadeIA: Equatable, Sendable {
    public var aparelho: Bool
    public var ollama: Bool
    public var lmStudio: Bool
    public var openAI: Bool
    public var anthropic: Bool
    public var apiConfigurada: Bool
    public var chatGPT: Bool
    public var claudeCode: Bool

    public init(
        aparelho: Bool = false,
        ollama: Bool = false,
        lmStudio: Bool = false,
        openAI: Bool = false,
        anthropic: Bool = false,
        apiConfigurada: Bool = false,
        chatGPT: Bool = false,
        claudeCode: Bool = false
    ) {
        self.aparelho = aparelho
        self.ollama = ollama
        self.lmStudio = lmStudio
        self.openAI = openAI
        self.anthropic = anthropic
        self.apiConfigurada = apiConfigurada
        self.chatGPT = chatGPT
        self.claudeCode = claudeCode
    }

    public func disponivel(_ tipo: TipoProvedorIA) -> Bool {
        switch tipo {
        case .aparelho: return aparelho
        case .ollama: return ollama
        case .lmStudio: return lmStudio
        case .openAI: return openAI
        case .anthropic: return anthropic
        case .apiUsuario: return apiConfigurada
        case .chatGPT: return chatGPT
        case .claudeCode: return claudeCode
        }
    }
}

public enum EscolhaIA {
    /// Ordem da escolha automática: aparelho, locais (Ollama, LM Studio) e só depois serviços externos.
    public static let ordemAutomatica: [TipoProvedorIA] = [.aparelho, .ollama, .lmStudio, .openAI, .anthropic, .chatGPT, .claudeCode, .apiUsuario]

    /// Provedor a usar. Modo fixo só vale se estiver disponível; nunca cai para outro sem avisar.
    public static func escolher(modo: ModoIA, disponibilidade: DisponibilidadeIA) -> TipoProvedorIA? {
        switch modo {
        case .automatico:
            return ordemAutomatica.first { disponibilidade.disponivel($0) }
        case .aparelho:
            return disponibilidade.aparelho ? .aparelho : nil
        case .ollama:
            return disponibilidade.ollama ? .ollama : nil
        case .lmStudio:
            return disponibilidade.lmStudio ? .lmStudio : nil
        case .openAI:
            return disponibilidade.openAI ? .openAI : nil
        case .anthropic:
            return disponibilidade.anthropic ? .anthropic : nil
        case .apiUsuario:
            return disponibilidade.apiConfigurada ? .apiUsuario : nil
        case .chatGPT:
            return disponibilidade.chatGPT ? .chatGPT : nil
        case .claudeCode:
            return disponibilidade.claudeCode ? .claudeCode : nil
        }
    }

    /// Antes de enviar texto para fora do Mac, precisa de autorização do usuário.
    public static func exigeAutorizacao(_ tipo: TipoProvedorIA, jaAutorizado: Bool, saiDoMac: Bool? = nil) -> Bool {
        (saiDoMac ?? tipo.saiDoMac) && !jaAutorizado
    }
}
