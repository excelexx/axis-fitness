import Foundation
import Security

/// Where provider API keys live.
///
/// They used to live in `AccountStoreData.apiKey`, which is a plain `String`
/// field of the JSON written to `axis.json`. That file is protected — every
/// write goes out with `.completeFileProtection`, so the bytes are unreadable
/// while the device is locked — but it is still a secret sitting in a document
/// next to the check-in history, included in anything that copies the account
/// directory, and readable in full by anything that can read the container
/// after first unlock.
///
/// The Keychain is the place the platform provides for this. Items are stored
/// with `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`: `AfterFirstUnlock`
/// because a comparison can be started from a notification or a background
/// task when the device is locked, and `ThisDeviceOnly` because a key restored
/// onto a different handset from an encrypted backup is a key the person did
/// not knowingly move.
///
/// Items are scoped per account. A development account and a real signed-in
/// account are different `accountID`s, so a real key cannot leak into a mock
/// session, and two people signing into the same device do not share a key —
/// mirroring how `AccountStore` already partitions everything else on disk.
enum JudgeCredentials {
    /// Namespaced so a future non-judge secret cannot collide.
    private static let service = "com.festyve.AxisFitness.judge"

    // MARK: - Reading and writing

    static func key(for provider: JudgeProvider, accountID: String) -> String? {
        var query = baseQuery(provider: provider, accountID: accountID)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var item: CFTypeRef?
        guard
            SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
            let data = item as? Data,
            let value = String(data: data, encoding: .utf8),
            !value.isEmpty
        else { return nil }
        return value
    }

    /// Which providers this account has a key for.
    ///
    /// Reads rather than infers. The panel screen needs to know which models
    /// can actually answer, and a list derived from what the person once typed
    /// would go stale the moment a key was removed on another screen.
    static func providersWithKeys(accountID: String) -> Set<JudgeProvider> {
        Set(JudgeProvider.allCases.filter { key(for: $0, accountID: accountID) != nil })
    }

    @discardableResult
    static func save(
        _ key: String,
        for provider: JudgeProvider,
        accountID: String
    ) -> Bool {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return remove(provider: provider, accountID: accountID)
        }
        guard let data = trimmed.data(using: .utf8) else { return false }

        let query = baseQuery(provider: provider, accountID: accountID)
        let attributes: [String: Any] = [kSecValueData as String: data]

        // Update first: SecItemAdd on an existing item returns errSecDuplicateItem
        // rather than replacing it, which would silently keep the old key.
        let updated = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if updated == errSecSuccess { return true }
        guard updated == errSecItemNotFound else { return false }

        var insert = query
        insert[kSecValueData as String] = data
        insert[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(insert as CFDictionary, nil) == errSecSuccess
    }

    @discardableResult
    static func remove(provider: JudgeProvider, accountID: String) -> Bool {
        let status = SecItemDelete(
            baseQuery(provider: provider, accountID: accountID) as CFDictionary
        )
        return status == errSecSuccess || status == errSecItemNotFound
    }

    /// Called when an account is deleted. The Keychain outlives the account
    /// directory, so a key left behind here would survive a deletion the person
    /// asked for — which is exactly the kind of residue account deletion is
    /// supposed to remove.
    static func removeAll(accountID: String) {
        for provider in JudgeProvider.allCases {
            remove(provider: provider, accountID: accountID)
        }
    }

    static func configuredProviders(accountID: String) -> Set<JudgeProvider> {
        Set(JudgeProvider.allCases.filter { key(for: $0, accountID: accountID) != nil })
    }

    // MARK: - Migration

    /// Moves a key written by an earlier build out of `axis.json`.
    ///
    /// Runs on every load and is a no-op once done. The old field is blanked
    /// rather than removed from the Codable shape: `AccountStoreData` still
    /// decodes `apiKey`, so a record written by an older build — or restored
    /// from a backup made by one — still reads.
    ///
    /// The Keychain write is checked before the plaintext is cleared. Clearing
    /// first would lose the key outright if the Keychain refused.
    @discardableResult
    static func migrateLegacyKeyIfNeeded(
        accountID: String,
        in vault: AccountStore
    ) async -> Bool {
        guard
            let legacy = try? await FaceStore.apiKey(in: vault),
            !legacy.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else { return false }

        guard save(legacy, for: .gemini, accountID: accountID) else { return false }

        try? await FaceStore.saveApiKey("", in: vault)
        return true
    }

    // MARK: - Private

    private static func baseQuery(
        provider: JudgeProvider,
        accountID: String
    ) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: "\(accountID)/\(provider.rawValue)",
        ]
    }
}
