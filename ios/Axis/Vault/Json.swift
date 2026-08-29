import Foundation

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
}
