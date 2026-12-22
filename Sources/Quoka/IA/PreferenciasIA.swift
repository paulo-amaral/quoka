import Foundation
import QuokaCore

/// Preferências de IA em UserDefaults. A chave de API não fica aqui (fica no Keychain).
enum PreferenciasIA {
    static let chaveModo = "ia.modo"
    static let chaveOllamaEndereco = "ia.ollama.endereco"
    static let chaveOllamaModelo = "ia.ollama.modelo"
    static let chaveApiEndereco = "ia.api.endereco"
    static let chaveApiModelo = "ia.api.modelo"
    static let chaveApiAutorizadoPara = "ia.api.autorizadoPara"
    static let chaveChatGPTBoasVindasDispensada = "ia.chatgpt.boasVindasDispensada"

    static var modo: ModoIA {
        ModoIA(rawValue: UserDefaults.standard.string(forKey: chaveModo) ?? "") ?? .automatico
    }

    static var ollamaEndereco: String {
        UserDefaults.standard.string(forKey: chaveOllamaEndereco) ?? "http://localhost:11434"
    }

    static var ollamaModelo: String {
        (UserDefaults.standard.string(forKey: chaveOllamaModelo) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static var apiEndereco: String {
        (UserDefaults.standard.string(forKey: chaveApiEndereco) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static var apiModelo: String {
        (UserDefaults.standard.string(forKey: chaveApiModelo) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Autorização de envio para um endereço específico. Se o endereço mudar, pergunta de novo.
    static func autorizadoPara(_ destino: URL) -> Bool {
        UserDefaults.standard.string(forKey: chaveApiAutorizadoPara) == destino.absoluteString
    }

    static func definirModo(_ modo: ModoIA) {
        UserDefaults.standard.set(modo.rawValue, forKey: chaveModo)
    }

    static func autorizar(_ destino: URL) {
        UserDefaults.standard.set(destino.absoluteString, forKey: chaveApiAutorizadoPara)
    }

    static var boasVindasChatGPTDispensada: Bool {
        get { UserDefaults.standard.bool(forKey: chaveChatGPTBoasVindasDispensada) }
        set { UserDefaults.standard.set(newValue, forKey: chaveChatGPTBoasVindasDispensada) }
    }

    /// Nome do modelo configurado para o provedor usado (somente leitura no painel).
    static func modeloAtivo(para tipo: TipoProvedorIA) -> String? {
        let bruto: String
        switch tipo {
        case .aparelho: return nil
        case .ollama: bruto = ollamaModelo
        case .apiUsuario: bruto = apiModelo
        }
        return bruto.isEmpty ? nil : bruto
    }
}

extension ModoIA {
    var nome: String {
        switch self {
        case .automatico: return "Automático"
        case .aparelho: return "Apple Intelligence (no aparelho)"
        case .ollama: return "Ollama neste Mac"
        case .apiUsuario: return "Chave de API própria"
        }
    }
}
