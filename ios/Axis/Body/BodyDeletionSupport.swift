import Foundation

/// A protected on-disk intent record for crash-safe per-session deletion.
/// `BodyScanStore` should write this before atomically removing the session from
/// its index, then keep it until every listed media file has been removed.
struct BodySessionDeletionJournal: Codable, Hashable, Identifiable {
    static let currentSchemaVersion = 1

    let schemaVersion: Int
    let id: UUID
    let sessionID: UUID
    let requestedAt: Date
    private let mediaFileNames: [String]

    init(session: BodyScanSession, now: Date = Date()) throws {
        let inventory = try BodySessionMediaInventory(session: session)
        schemaVersion = Self.currentSchemaVersion
        id = UUID()
        sessionID = session.id
        requestedAt = now
        mediaFileNames = inventory.deletionFileNames.sorted()
    }

    var fileName: String {
        "delete-\(id.uuidString.lowercased()).json"
    }

    /// Always validate after decoding a journal. A corrupt journal must never
    /// be allowed to turn a deletion retry into an arbitrary path operation.
    func validatedMediaFileNames() throws -> [String] {
        guard schemaVersion == Self.currentSchemaVersion,
              !mediaFileNames.isEmpty,
              Set(mediaFileNames).count == mediaFileNames.count,
              mediaFileNames.allSatisfy(BodySessionMediaInventory.isSafeFileName) else {
            throw BodyExportError.invalidMediaReference
        }
        return mediaFileNames
    }
}

enum BodySessionDeletionCleanupOutcome: Equatable {
    /// Index and all owned files are gone; the transaction journal was removed.
    case completed
    /// The index no longer exposes the session, but one or more files remain.
    /// Keep the journal and retry cleanup on the next Body store load.
    case pendingFileCleanup
}
