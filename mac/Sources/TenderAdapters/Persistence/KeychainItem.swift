import Foundation
import Security

public struct KeychainError: Error, Equatable {
    public let status: OSStatus
}

extension KeychainError: LocalizedError {
    public var errorDescription: String? {
        let message = SecCopyErrorMessageString(status, nil).map { $0 as String } ?? "unknown error"
        return "Keychain error \(status): \(message)"
    }
}

struct KeychainItem {
    let service: String
    let account: String

    func read() throws -> Data? {
        var query = identity
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        switch status {
        case errSecSuccess:
            return result as? Data
        case errSecItemNotFound:
            return nil
        default:
            throw KeychainError(status: status)
        }
    }

    func write(_ data: Data) throws {
        let update = SecItemUpdate(identity as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        guard update == errSecItemNotFound else {
            try check(update)
            return
        }
        var item = identity
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        item[kSecAttrLabel as String] = "Tender (\(account))"
        try check(SecItemAdd(item as CFDictionary, nil))
    }

    func delete() throws {
        let status = SecItemDelete(identity as CFDictionary)
        guard status != errSecItemNotFound else {
            return
        }
        try check(status)
    }

    private var identity: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
    }

    private func check(_ status: OSStatus) throws {
        guard status == errSecSuccess else {
            throw KeychainError(status: status)
        }
    }
}
