import Foundation
import Security

/// Conta no Keychain para cada provedor com chave de API.
enum ContaChaveiro: String {
    case apiUsuario = "chave-api"
    case openAI = "chave-openai"
    case anthropic = "chave-anthropic"
    /// Sessão do "Entrar com o ChatGPT": um registro JSON com os tokens.
    case sessaoChatGPT = "sessao-chatgpt"
}

/// Chave de API guardada no Keychain do macOS. Nunca em UserDefaults, arquivo ou log.
enum Chaveiro {
    private static func consultaBase(conta: ContaChaveiro) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "br.com.quoka.ia",
            kSecAttrAccount as String: conta.rawValue
        ]
    }

    /// Grava a chave, substituindo a anterior. Devolve falso se o Keychain recusar.
    @discardableResult
    static func salvar(_ chave: String, conta: ContaChaveiro = .apiUsuario) -> Bool {
        let base = consultaBase(conta: conta)
        _ = SecItemDelete(base as CFDictionary)
        guard !chave.isEmpty else { return true }
        var novo = base
        novo[kSecValueData as String] = Data(chave.utf8)
        novo[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(novo as CFDictionary, nil) == errSecSuccess
    }

    /// Lê a chave para uso imediato. Não guarde o retorno em lugar nenhum além do pedido.
    static func ler(conta: ContaChaveiro = .apiUsuario) -> String? {
        var consulta = consultaBase(conta: conta)
        consulta[kSecReturnData as String] = true
        consulta[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        guard SecItemCopyMatching(consulta as CFDictionary, &item) == errSecSuccess,
              let dados = item as? Data else { return nil }
        return String(data: dados, encoding: .utf8)
    }

    /// Diz se existe uma chave, sem ler o conteúdo.
    static func existe(conta: ContaChaveiro = .apiUsuario) -> Bool {
        var consulta = consultaBase(conta: conta)
        consulta[kSecReturnAttributes as String] = true
        consulta[kSecMatchLimit as String] = kSecMatchLimitOne
        return SecItemCopyMatching(consulta as CFDictionary, nil) == errSecSuccess
    }

    static func apagar(conta: ContaChaveiro = .apiUsuario) {
        _ = SecItemDelete(consultaBase(conta: conta) as CFDictionary)
    }
}
