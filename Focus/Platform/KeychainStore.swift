import FocusCore
import Foundation
import Security

/// One secret in the Keychain, on this device only: the hashed PIN, or the Notion key.
struct KeychainStore: SecretStore {
    enum Access {
        case whenUnlocked
        /// Also with the screen locked, for reading in the background.
        case afterFirstUnlock
    }

    var account = "pin"
    var access = Access.whenUnlocked

    private var accessibility: CFString {
        switch access {
        case .whenUnlocked: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        case .afterFirstUnlock: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        }
    }

    private var query: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "io.github.krsubham48.focus",
            kSecAttrAccount as String: account,
        ]
    }

    func read() -> Data? {
        var request = query
        request[kSecReturnData as String] = true
        var result: AnyObject?
        guard SecItemCopyMatching(request as CFDictionary, &result) == errSecSuccess else { return nil }
        return result as? Data
    }

    func write(_ data: Data) throws {
        delete()
        var item = query
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = accessibility
        let status = SecItemAdd(item as CFDictionary, nil)
        guard status == errSecSuccess else { throw NSError(domain: NSOSStatusErrorDomain, code: Int(status)) }
    }

    /// Brings a secret saved earlier to this access. Works only while the phone is unlocked.
    func applyAccess() {
        SecItemUpdate(query as CFDictionary, [kSecAttrAccessible as String: accessibility] as CFDictionary)
    }

    func delete() {
        SecItemDelete(query as CFDictionary)
    }
}
