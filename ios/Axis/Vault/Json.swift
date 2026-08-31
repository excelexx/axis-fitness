import Foundation
import CryptoKit

/// Shared JSON coding, used everywhere a `FaceTarget`/`FaceCheckIn` is
/// serialised — the vault file, and backup export/import.
///
/// Dates are epoch milliseconds, matching the web app's `Date.now()`-based
/// timestamps exactly. That is not an implementation detail: it is what makes
/// a backup file exported from the browser importable here, and vice versa,
/// with zero translation. Field names were kept identical to the TypeScript
/// source for the same reason.
enum Json {
    static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .millisecondsSince1970
        return encoder
    }

    static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .millisecondsSince1970
        return decoder
    }

    /// SHA-256 of a string's UTF-8, lowercase hex.
    ///
    /// Used by `VaultArchive` to detect a truncated or mangled backup. Not a
    /// security measure — anyone editing an archive can recompute it — and it
    /// is not used anywhere a security measure is required.
    static func sha256Hex(_ text: String) -> String {
        SHA256.hash(data: Data(text.utf8))
            .map { String(format: "%02x", $0) }
            .joined()
    }
}
