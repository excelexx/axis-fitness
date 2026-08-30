import Foundation

/// Getting the history out, and back in again. Ported from `face/backup.ts`;
/// see that file for the full reasoning. Short version: restore is not
/// optional (a backup you cannot read back is a museum piece), the format is
/// plain JSON with base64 photographs rather than re-encrypted (so it stays
/// readable if this app ever stops existing, and so the SAME file can be
/// restored on the web build or this one), and import is additive — it can
/// only gain history, never destroy what is already there.
let backupVersion = 1

struct BackupPhoto: Codable {
    var blobId: String
    var mimeType: String
    var data: String // base64, no data-URL prefix
}

struct Backup: Codable {
    var kind: String = "axis-face-backup"
    var version: Int = backupVersion
    var exportedAt: Date
    var targets: [FaceTarget]
    var checkIns: [FaceCheckIn]
    var photos: [BackupPhoto]
}

enum BackupError: Error, LocalizedError {
    case notJSON
    case notABackup
    case wrongVersion(Int)
    case missingHistory

    var errorDescription: String? {
        switch self {
        case .notJSON: return "That file is not a backup — it is not valid JSON."
        case .notABackup: return "That file is not an Axis backup."
        case .wrongVersion(let v): return "That backup was made by a different version of Axis (\(v))."
        case .missingHistory: return "That backup is missing its history."
        }
    }
}

struct ImportResult {
    var targets = 0
    var checkIns = 0
    var photos = 0
    var skipped = 0
}

enum BackupManager {
    static func build(from vault: AccountStore) async throws -> Backup {
        let targets = try await FaceStore.listTargets(in: vault)
        var checkIns: [FaceCheckIn] = []
        var photos: [BackupPhoto] = []

        for target in targets {
            for checkIn in try await FaceStore.listCheckIns(targetId: target.id, in: vault) {
                checkIns.append(checkIn)
                // A record whose photograph is missing is still worth
                // exporting: dates and verdicts are the history, and dropping
                // the row would lose more than the missing image already has.
                if let jpeg = try? await vault.getBlob(id: checkIn.blobId) {
                    photos.append(BackupPhoto(blobId: checkIn.blobId, mimeType: "image/jpeg", data: jpeg.base64EncodedString()))
                }
            }
        }
        return Backup(exportedAt: Date(), targets: targets, checkIns: checkIns, photos: photos)
    }

    static func parse(_ text: Data) throws -> Backup {
        guard let backup = try? Json.decoder.decode(Backup.self, from: text) else {
            // Distinguish "not JSON at all" from "JSON, but not our schema" the
            // same way the web app does, since the error is genuinely different
            // information for the user.
            if (try? JSONSerialization.jsonObject(with: text)) == nil {
                throw BackupError.notJSON
            }
            throw BackupError.notABackup
        }
        guard backup.kind == "axis-face-backup" else { throw BackupError.notABackup }
        // Refuse a version we do not understand rather than guessing — a
        // half-read future format could overwrite a good history with a
        // mangled one, which is worse than declining to restore.
        guard backup.version == backupVersion else { throw BackupError.wrongVersion(backup.version) }
        return backup
    }

    /// Additive on purpose: restoring must never destroy a history that is
    /// already here. Anything already present by id is left exactly as it is.
    @discardableResult
    static func restore(_ backup: Backup, into vault: AccountStore) async throws -> ImportResult {
        var photoByBlob: [String: BackupPhoto] = [:]
        for photo in backup.photos {
            guard AccountStore.isValidBlobIdentifier(photo.blobId) else {
                throw AccountStoreError.invalidBlobIdentifier
            }
            // A duplicate identifier is ambiguous input, but it must never hit
            // Dictionary(uniqueKeysWithValues:) and terminate the process. The
            // first occurrence is deterministic and matches additive restore.
            if photoByBlob[photo.blobId] == nil {
                photoByBlob[photo.blobId] = photo
            }
        }

        let preparedCheckIns: [(checkIn: FaceCheckIn, jpeg: Data?)] = try backup.checkIns.map { source in
            guard AccountStore.isValidBlobIdentifier(source.blobId) else {
                throw AccountStoreError.invalidBlobIdentifier
            }
            var restored = source
            // Imported bytes get a deterministic, app-owned filename. That
            // prevents an untrusted backup from replacing an existing photo
            // even when it reuses a legitimate-looking blob identifier.
            restored.blobId = "restored_" + AccountStore.accountKey(
                for: source.id + "\u{0}" + source.blobId
            )
            let jpeg = photoByBlob[source.blobId].flatMap { Data(base64Encoded: $0.data) }
            return (restored, jpeg)
        }

        return try await vault.updateDataAndPutBlobs { data in
            var result = ImportResult()
            var existingTargetIDs = Set(data.targets.map(\.id))
            var existingCheckInIDs = Set(data.checkIns.map(\.id))
            var blobs: [String: Data] = [:]

            for target in backup.targets {
                guard existingTargetIDs.insert(target.id).inserted else {
                    result.skipped += 1
                    continue
                }
                data.targets.append(target)
                result.targets += 1
            }

            for prepared in preparedCheckIns {
                guard existingCheckInIDs.insert(prepared.checkIn.id).inserted else {
                    // An additive restore normally skips an existing row, but
                    // it may still repair that row's missing photograph. The
                    // account store writes only when the destination is absent.
                    if let existing = data.checkIns.first(where: { $0.id == prepared.checkIn.id }),
                       let jpeg = prepared.jpeg,
                       AccountStore.isValidBlobIdentifier(existing.blobId),
                       blobs[existing.blobId] == nil {
                        blobs[existing.blobId] = jpeg
                    }
                    result.skipped += 1
                    continue
                }
                if let jpeg = prepared.jpeg {
                    blobs[prepared.checkIn.blobId] = jpeg
                    result.photos += 1
                }
                data.checkIns.append(prepared.checkIn)
                result.checkIns += 1
            }

            return (result, blobs)
        }
    }

    /// Filename that sorts chronologically and says what it is.
    static func filename(now: Date = Date()) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone(identifier: "UTC")
        return "axis-backup-\(formatter.string(from: now)).json"
    }
}
