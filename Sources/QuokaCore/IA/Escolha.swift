import Foundation

/// Preferência do usuário: escolha automática ou um provedor fixo.
public enum ModoIA: String, Codable, CaseIterable, Sendable {
    case automatico, aparelho, ollama, apiUsuario
}

/// Quais provedores estão prontos agora. A camada de app preenche cada campo.
public struct DisponibilidadeIA: Equatable, Sendable {
    public var aparelho: Bool
    public var ollama: Bool
    public var apiConfigurada: Bool

    public init(aparelho: Bool = false, ollama: Bool = false, apiConfigurada: Bool = false) {
        self.aparelho = aparelho
        self.ollama = ollama
        self.apiConfigurada = apiConfigurada
    }

    public func disponivel(_ tipo: TipoProvedorIA) -> Bool {
        switch tipo {
        case .aparelho: return aparelho
        case .ollama: return ollama
        case .apiUsuario: return apiConfigurada
        }
    }
}

public enum EscolhaIA {
    /// Ordem da escolha automática: aparelho, Ollama e só depois a API externa.
    public static let ordemAutomatica: [TipoProvedorIA] = [.aparelho, .ollama, .apiUsuario]

    /// Provedor a usar. Modo fixo só vale se estiver disponível; nunca cai para outro sem avisar.
    public static func escolher(modo: ModoIA, disponibilidade: DisponibilidadeIA) -> TipoProvedorIA? {
        switch modo {
        case .automatico:
            return ordemAutomatica.first { disponibilidade.disponivel($0) }
        case .aparelho:
            return disponibilidade.aparelho ? .aparelho : nil
        case .ollama:
            return disponibilidade.ollama ? .ollama : nil
        case .apiUsuario:
            return disponibilidade.apiConfigurada ? .apiUsuario : nil
        }
    }

    /// Antes de enviar texto para fora do Mac, precisa de autorização do usuário.
    public static func exigeAutorizacao(_ tipo: TipoProvedorIA, jaAutorizado: Bool) -> Bool {
        tipo.saiDoMac && !jaAutorizado
    }
}
