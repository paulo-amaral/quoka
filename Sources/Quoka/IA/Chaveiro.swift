import Foundation
import Security

/// Chave de API guardada no Keychain do macOS. Nunca em UserDefaults, arquivo ou log.
enum Chaveiro {
    private static let consultaBase: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "br.com.quoka.ia",
        kSecAttrAccount as String: "chave-api"
    ]

    /// Grava a chave, substituindo a anterior. Devolve falso se o Keychain recusar.
    @discardableResult
    static func salvar(_ chave: String) -> Bool {
        _ = SecItemDelete(consultaBase as CFDictionary)
        guard !chave.isEmpty else { return true }
        var novo = consultaBase
        novo[kSecValueData as String] = Data(chave.utf8)
        novo[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(novo as CFDictionary, nil) == errSecSuccess
    }

    /// Lê a chave para uso imediato. Não guarde o retorno em lugar nenhum além do pedido.
    static func ler() -> String? {
        var consulta = consultaBase
        consulta[kSecReturnData as String] = true
        consulta[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        guard SecItemCopyMatching(consulta as CFDictionary, &item) == errSecSuccess,
              let dados = item as? Data else { return nil }
        return String(data: dados, encoding: .utf8)
    }

    /// Diz se existe uma chave, sem ler o conteúdo.
    static func existe() -> Bool {
        var consulta = consultaBase
        consulta[kSecReturnAttributes as String] = true
        consulta[kSecMatchLimit as String] = kSecMatchLimitOne
        return SecItemCopyMatching(consulta as CFDictionary, nil) == errSecSuccess
    }

    static func apagar() {
        _ = SecItemDelete(consultaBase as CFDictionary)
    }
}
