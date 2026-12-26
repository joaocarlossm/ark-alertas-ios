import Foundation
import Security

/// Guarda o token da API só no Keychain (grupo compartilhado com a extensão). Nunca loga o valor.
enum Chaveiro {
    struct Falha: Error { let status: OSStatus }

    private static let servico = "api-token"
    private static let conta = "ark"
    private static let grupo = "636B35VG6U.app.arkalertas.compartilhado"

    private static var consulta: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: servico,
            kSecAttrAccount as String: conta,
            kSecAttrAccessGroup as String: grupo,
        ]
    }

    static func ler() -> String? {
        var q = consulta
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var resultado: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &resultado) == errSecSuccess,
              let dados = resultado as? Data,
              let token = String(data: dados, encoding: .utf8), !token.isEmpty else { return nil }
        return token
    }

    static func gravar(_ token: String) throws {
        let dados = Data(token.utf8)
        let atualizacao = SecItemUpdate(consulta as CFDictionary,
                                        [kSecValueData as String: dados] as CFDictionary)
        if atualizacao == errSecSuccess { return }
        guard atualizacao == errSecItemNotFound else { throw Falha(status: atualizacao) }
        var q = consulta
        q[kSecValueData as String] = dados
        q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        let status = SecItemAdd(q as CFDictionary, nil)
        guard status == errSecSuccess else { throw Falha(status: status) }
    }

    static func apagar() {
        SecItemDelete(consulta as CFDictionary)
    }
}
