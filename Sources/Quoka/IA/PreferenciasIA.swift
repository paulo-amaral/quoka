import Foundation
import QuokaCore

/// Preferências de IA em UserDefaults. Chaves de API ficam no Keychain.
enum PreferenciasIA {
    static let chaveModo = "ia.modo"
    static let chaveOllamaEndereco = "ia.ollama.endereco"
    static let chaveOllamaModelo = "ia.ollama.modelo"
    static let chaveLMStudioEndereco = "ia.lmstudio.endereco"
    static let chaveLMStudioModelo = "ia.lmstudio.modelo"
    static let chaveOpenAIModelo = "ia.openai.modelo"
    static let chaveAnthropicModelo = "ia.anthropic.modelo"
    static let chaveChatGPTModelo = "ia.chatgpt.modelo"
    static let chaveApiEndereco = "ia.api.endereco"
    static let chaveApiModelo = "ia.api.modelo"
    static let chaveApiAutorizadoPara = "ia.api.autorizadoPara"
    static let chaveDestinosAutorizados = "ia.destinosAutorizados"

    static var modo: ModoIA {
        ModoIA(rawValue: UserDefaults.standard.string(forKey: chaveModo) ?? "") ?? .automatico
    }

    static var ollamaEndereco: String {
        UserDefaults.standard.string(forKey: chaveOllamaEndereco) ?? "http://localhost:11434"
    }

    static var ollamaModelo: String {
        (UserDefaults.standard.string(forKey: chaveOllamaModelo) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static var lmStudioEndereco: String {
        UserDefaults.standard.string(forKey: chaveLMStudioEndereco) ?? "http://localhost:1234/v1"
    }

    static var lmStudioModelo: String {
        (UserDefaults.standard.string(forKey: chaveLMStudioModelo) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static var openAIModelo: String {
        let bruto = (UserDefaults.standard.string(forKey: chaveOpenAIModelo) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return bruto.isEmpty ? "gpt-4o-mini" : bruto
    }

    static var anthropicModelo: String {
        let bruto = (UserDefaults.standard.string(forKey: chaveAnthropicModelo) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return bruto.isEmpty ? "claude-3-5-sonnet-latest" : bruto
    }

    /// Vazio usa o primeiro modelo que a conta do ChatGPT lista.
    static var chatGPTModelo: String {
        (UserDefaults.standard.string(forKey: chaveChatGPTModelo) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static var apiEndereco: String {
        (UserDefaults.standard.string(forKey: chaveApiEndereco) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static var apiModelo: String {
        (UserDefaults.standard.string(forKey: chaveApiModelo) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Autorização de envio por provedor/endereço. Se o endereço mudar, pergunta de novo.
    static func autorizadoPara(_ destino: URL) -> Bool {
        if UserDefaults.standard.string(forKey: chaveApiAutorizadoPara) == destino.absoluteString {
            return true
        }
        let lista = UserDefaults.standard.stringArray(forKey: chaveDestinosAutorizados) ?? []
        return lista.contains(destino.absoluteString)
    }

    static func definirModo(_ modo: ModoIA) {
        UserDefaults.standard.set(modo.rawValue, forKey: chaveModo)
    }

    static func autorizar(_ destino: URL) {
        var lista = UserDefaults.standard.stringArray(forKey: chaveDestinosAutorizados) ?? []
        if !lista.contains(destino.absoluteString) {
            lista.append(destino.absoluteString)
            UserDefaults.standard.set(lista, forKey: chaveDestinosAutorizados)
        }
    }

    /// Diz se o provedor envia texto para fora deste Mac, considerando URLs editáveis.
    static func saiDoMac(_ tipo: TipoProvedorIA) -> Bool {
        switch tipo {
        case .aparelho, .ollama:
            return false
        case .lmStudio:
            return !Privacidade.ehLocalhost(lmStudioEndereco)
        case .openAI, .anthropic, .chatGPT, .claudeCode:
            return true
        case .apiUsuario:
            return !Privacidade.ehLocalhost(apiEndereco)
        }
    }

    /// Nome do modelo configurado para o provedor usado (somente leitura no painel).
    static func modeloAtivo(para tipo: TipoProvedorIA) -> String? {
        let bruto: String
        switch tipo {
        case .aparelho: return nil
        case .ollama: bruto = ollamaModelo
        case .lmStudio: bruto = lmStudioModelo
        case .openAI: bruto = openAIModelo
        case .anthropic: bruto = anthropicModelo
        case .apiUsuario: bruto = apiModelo
        case .chatGPT: bruto = chatGPTModelo
        case .claudeCode: return nil
        }
        return bruto.isEmpty ? nil : bruto
    }
}

extension ModoIA {
    var nome: String {
        switch self {
        case .automatico: return "Automático"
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
