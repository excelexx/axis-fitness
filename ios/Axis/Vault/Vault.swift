import CryptoKit
import Foundation

/// Everything the app persists, as one encrypted document.
///
/// The web app spreads records across IndexedDB object stores; a native app
/// with a few hundred check-ins at most does not need that, so this keeps it
/// simple: one JSON document (targets, check-ins, the user's own API key) is
/// sealed as a single AES-GCM ciphertext, and photographs are sealed
/// separately as individual files so opening the vault does not mean decoding
/// every photo in memory at once.
struct VaultData: Codable {
    var targets: [FaceTarget] = []
    var checkIns: [FaceCheckIn] = []
    var apiKey: String = ""
}

/// The on-disk container. Every field except `version` and `salt` is opaque
/// ciphertext; nothing here reveals content, only that a vault exists.
private struct VaultFile: Codable {
    var version: Int = 1
    var salt: Data
    var verifier: Data
    var data: Data
}

enum VaultError: Error, LocalizedError {
    case alreadyExists
    case notFound
    case badPassphrase
    case throttled(retryAfter: TimeInterval)
    case locked
    case corrupt

    var errorDescription: String? {
        switch self {
        case .alreadyExists: return "A vault already exists on this device."
        case .notFound: return "No vault exists yet."
        case .badPassphrase: return "That passphrase does not open this vault."
        case .throttled(let seconds):
            return "Too many attempts. Try again in \(Int(seconds.rounded(.up)))s."
        case .locked: return "The vault is locked."
        case .corrupt: return "The vault file is unreadable."
        }
    }
}

/// Holds the derived key in memory only while unlocked. `lock()` drops it;
/// nothing about the vault is recoverable from this object afterwards.
actor Vault {
    private var key: SymmetricKey?

    private init(key: SymmetricKey) {
        self.key = key
    }

    var isOpen: Bool { key != nil }

    func lock() {
        key = nil
    }

    // MARK: - File locations

    /// Every write in this file goes through `.completeFileProtection`, and
    /// every directory is created asking for the same class.
    ///
    /// The vault is already sealed with the user's passphrase, so this is not
    /// what keeps the record private — it closes a narrower window. Between
    /// boot and the first unlock, and again whenever the device locks, iOS can
    /// otherwise hand the raw ciphertext file to anything with container
    /// access. Cheap, and it removes a class of offline attack that the
    /// passphrase alone leaves open.
    static let protection: Data.WritingOptions = [.atomic, .completeFileProtection]

    private static func directory(_ url: URL) -> URL {
        try? FileManager.default.createDirectory(
            at: url,
            withIntermediateDirectories: true,
            attributes: [.protectionKey: FileProtectionType.complete]
        )
        return url
    }

    private static var vaultURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return directory(dir).appendingPathComponent("axis.vault")
    }

    private static var photosDirectory: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Photos", isDirectory: true)
        return directory(dir)
    }

    private static func photoURL(_ blobId: String) -> URL {
        photosDirectory.appendingPathComponent(blobId + ".enc")
    }

    static func exists() -> Bool {
        FileManager.default.fileExists(atPath: vaultURL.path)
    }

    // MARK: - Throttling

    /// Wrong-guess attempts are throttled on an escalating schedule, tracked
    /// outside the encrypted vault since we do not yet have the key to check
    /// anything else. This is UserDefaults, not the keychain — it is a delay
    /// counter, not a secret, and losing it on reinstall just resets the count.
    private enum Throttle {
        static let attemptsKey = "axis.unlock.attempts"
        static let lastAttemptKey = "axis.unlock.lastAttempt"

        static func checkAllowed() throws {
            let attempts = UserDefaults.standard.integer(forKey: attemptsKey)
            guard attempts > 0 else { return }
            let last = UserDefaults.standard.double(forKey: lastAttemptKey)
            let delay = min(pow(2.0, Double(attempts - 1)), 30.0)
            let elapsed = Date().timeIntervalSince1970 - last
            if elapsed < delay {
                throw VaultError.throttled(retryAfter: delay - elapsed)
            }
        }

        static func recordFailure() {
            let attempts = UserDefaults.standard.integer(forKey: attemptsKey)
            UserDefaults.standard.set(attempts + 1, forKey: attemptsKey)
            UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: lastAttemptKey)
        }

        static func reset() {
            UserDefaults.standard.removeObject(forKey: attemptsKey)
            UserDefaults.standard.removeObject(forKey: lastAttemptKey)
        }
    }

    // MARK: - Lifecycle

    static func create(passphrase: String) throws -> Vault {
        guard !exists() else { throw VaultError.alreadyExists }
        let salt = Crypto.randomBytes(Crypto.saltLength)
        let key = Crypto.deriveKey(passphrase: passphrase, salt: salt)
        let vault = Vault(key: key)

        let verifier = try Crypto.seal(Data("AXIS-VAULT-OK".utf8), key: key, context: "verifier")
        let dataBlob = try Crypto.seal(
            try Json.encoder.encode(VaultData()), key: key, context: "vault-data"
        )
        let file = VaultFile(salt: salt, verifier: verifier, data: dataBlob)
        try Json.encoder.encode(file).write(to: vaultURL, options: protection)
        Throttle.reset()
        return vault
    }

    static func unlock(passphrase: String) throws -> Vault {
        guard exists() else { throw VaultError.notFound }
        try Throttle.checkAllowed()

        let fileData = try Data(contentsOf: vaultURL)
        guard let file = try? Json.decoder.decode(VaultFile.self, from: fileData) else {
            throw VaultError.corrupt
        }
        let key = Crypto.deriveKey(passphrase: passphrase, salt: file.salt)

        guard let opened = try? Crypto.open(file.verifier, key: key, context: "verifier"),
              opened == Data("AXIS-VAULT-OK".utf8) else {
            Throttle.recordFailure()
            throw VaultError.badPassphrase
        }
        Throttle.reset()
        return Vault(key: key)
    }

    static func destroy() throws {
        if FileManager.default.fileExists(atPath: vaultURL.path) {
            try FileManager.default.removeItem(at: vaultURL)
        }
        if FileManager.default.fileExists(atPath: photosDirectory.path) {
            try FileManager.default.removeItem(at: photosDirectory)
        }
        Throttle.reset()
    }

    // MARK: - Data

    func loadData() throws -> VaultData {
        guard let key else { throw VaultError.locked }
        let fileData = try Data(contentsOf: Self.vaultURL)
        let file = try Json.decoder.decode(VaultFile.self, from: fileData)
        let plaintext = try Crypto.open(file.data, key: key, context: "vault-data")
        return try Json.decoder.decode(VaultData.self, from: plaintext)
    }

    func saveData(_ data: VaultData) throws {
        guard let key else { throw VaultError.locked }
        let fileData = try Data(contentsOf: Self.vaultURL)
        var file = try Json.decoder.decode(VaultFile.self, from: fileData)
        file.data = try Crypto.seal(try Json.encoder.encode(data), key: key, context: "vault-data")
        try Json.encoder.encode(file).write(to: Self.vaultURL, options: Self.protection)
    }

    // MARK: - Photographs

    /// Stores a photo already re-encoded to JPEG, sealed under the vault key.
    /// The blob is content-addressed by an id the caller mints, matching the
    /// web store's `blobId` so the backup format lines up across platforms.
    func putBlob(id: String, jpegData: Data) throws {
        guard let key else { throw VaultError.locked }
        let sealed = try Crypto.seal(jpegData, key: key, context: "blob:\(id)")
        try sealed.write(to: Self.photoURL(id), options: Self.protection)
    }

    func getBlob(id: String) throws -> Data? {
        guard let key else { throw VaultError.locked }
        let url = Self.photoURL(id)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        let sealed = try Data(contentsOf: url)
        return try Crypto.open(sealed, key: key, context: "blob:\(id)")
    }

    func deleteBlob(id: String) {
        try? FileManager.default.removeItem(at: Self.photoURL(id))
    }

    /// Total bytes on disk across the vault file and every photograph — the
    /// native equivalent of the web app's `navigator.storage.estimate()`.
    static func diskUsage() -> Int64 {
        var total: Int64 = 0
        if let attrs = try? FileManager.default.attributesOfItem(atPath: vaultURL.path),
           let size = attrs[.size] as? Int64 {
            total += size
        }
        if let items = try? FileManager.default.contentsOfDirectory(
            at: photosDirectory, includingPropertiesForKeys: [.fileSizeKey]
        ) {
            for item in items {
                if let size = try? item.resourceValues(forKeys: [.fileSizeKey]).fileSize {
                    total += Int64(size)
                }
            }
        }
        return total
    }
}
