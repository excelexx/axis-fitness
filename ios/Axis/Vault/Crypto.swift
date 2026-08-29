import CryptoKit
import CommonCrypto
import Foundation

/// PBKDF2-HMAC-SHA-256 key derivation and AES-256-GCM seal/unseal.
///
/// Mirrors the web app's `security/vault.ts` exactly in shape: 600,000
/// iterations (the same OWASP-era figure), a 16-byte random salt generated
/// once at vault creation, and a non-extractable-in-spirit symmetric key that
/// only ever exists in memory while unlocked.
enum Crypto {
    static let iterations: Int = 600_000
    static let saltLength = 16
    static let nonceLength = 12

    static func randomBytes(_ count: Int) -> Data {
        var bytes = [UInt8](repeating: 0, count: count)
        // SecRandomCopyBytes is the CSPRNG on Apple platforms; a failure here
        // is not something the app can recover from, so it traps rather than
        // silently falling back to a weaker source.
        let status = SecRandomCopyBytes(kSecRandomDefault, count, &bytes)
        precondition(status == errSecSuccess, "SecRandomCopyBytes failed")
        return Data(bytes)
    }

    static func deriveKey(passphrase: String, salt: Data) -> SymmetricKey {
        var derived = [UInt8](repeating: 0, count: 32) // 256-bit key
        let passphraseBytes = Array(passphrase.utf8)
        let saltBytes = Array(salt)

        let status = CCKeyDerivationPBKDF(
            CCPBKDFAlgorithm(kCCPBKDF2),
            passphraseBytes, passphraseBytes.count,
            saltBytes, saltBytes.count,
            CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),
            UInt32(iterations),
            &derived, derived.count
        )
        precondition(status == kCCSuccess, "PBKDF2 derivation failed")
        return SymmetricKey(data: derived)
    }

    /// Seals `plaintext` under `key`, binding it to `context` as authenticated
    /// (but not encrypted) associated data — the Swift analogue of the web
    /// vault's AAD, which stops a valid ciphertext from one record being moved
    /// onto another.
    static func seal(_ plaintext: Data, key: SymmetricKey, context: String) throws -> Data {
        let sealed = try AES.GCM.seal(plaintext, using: key, authenticating: Data(context.utf8))
        guard let combined = sealed.combined else {
            throw CryptoError.sealFailed
        }
        return combined
    }

    static func open(_ combined: Data, key: SymmetricKey, context: String) throws -> Data {
        let box = try AES.GCM.SealedBox(combined: combined)
        return try AES.GCM.open(box, using: key, authenticating: Data(context.utf8))
    }

    enum CryptoError: Error {
        case sealFailed
    }
}
