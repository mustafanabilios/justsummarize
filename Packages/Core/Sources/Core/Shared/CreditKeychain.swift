import Foundation
import Security

/// Keeps the credit ledger in the Keychain, shared with the Share Extension through the App
/// Group. Keychain items normally outlive the app, so deleting and reinstalling it neither
/// loses bought credits nor hands out the welcome gift a second time.
public struct KeychainCreditStorage: CreditStorage {
    private static let service = "com.vibecode.gistaudio.ancrms.credits"
    private let account: String

    public init(account: String) {
        self.account = account
    }

    private func query(group: String?) -> [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Self.service,
            kSecAttrAccount as String: account,
        ]
        if let group { query[kSecAttrAccessGroup as String] = group }
        return query
    }

    /// The App Group first; unsigned builds have no access to it, so they fall back to the
    /// app's own keychain.
    private var groups: [String?] { [AppConfig.appGroup, nil] }

    public func read() -> CreditState? {
        for group in groups {
            var request = query(group: group)
            request[kSecReturnData as String] = true
            request[kSecMatchLimit as String] = kSecMatchLimitOne
            var item: CFTypeRef?
            let status = SecItemCopyMatching(request as CFDictionary, &item)
            if status == errSecSuccess, let data = item as? Data {
                return try? JSONDecoder().decode(CreditState.self, from: data)
            }
            if status != errSecMissingEntitlement, status != errSecItemNotFound { return nil }
        }
        return nil
    }

    public func write(_ state: CreditState) {
        guard let data = try? JSONEncoder().encode(state) else { return }
        for group in groups {
            let base = query(group: group)
            var status = SecItemUpdate(base as CFDictionary, [kSecValueData as String: data] as CFDictionary)
            if status == errSecItemNotFound {
                var add = base
                add[kSecValueData as String] = data
                // Readable by the Share Extension while the phone is locked after first unlock.
                add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
                status = SecItemAdd(add as CFDictionary, nil)
            }
            if status != errSecMissingEntitlement { return }
        }
    }

    /// For UI tests only.
    public static func erase() {
        for group in [AppConfig.appGroup, nil] as [String?] {
            var query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service]
            if let group { query[kSecAttrAccessGroup as String] = group }
            SecItemDelete(query as CFDictionary)
        }
    }
}

/// Preview builds keep a ledger of their own, so test credits never reach a store install.
private struct CreditVault: CreditStorage {
    private var current: MirroredCreditStorage {
        let suffix = AppConfig.isPreviewBuild ? ".preview" : ""
        return MirroredCreditStorage(durable: KeychainCreditStorage(account: "ledger" + suffix),
                                     mirror: DefaultsCreditStorage(defaults: SharedContainer.defaults, key: "credits.state" + suffix))
    }

    func read() -> CreditState? { current.read() }
    func write(_ state: CreditState) { current.write(state) }
}

extension SharedContainer {
    /// The one credit ledger, seen by the app, the extension and intents.
    public static let credits = CreditLedger(storage: CreditVault(), defaults: defaults)
}
