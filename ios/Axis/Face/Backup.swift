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
    static func build(from vault: Vault) async throws -> Backup {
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
    static func restore(_ backup: Backup, into vault: Vault) async throws -> ImportResult {
        var result = ImportResult()
        let existingTargetIds = Set(try await FaceStore.listTargets(in: vault).map(\.id))
        var data = try await vault.loadData()
        let existingCheckInIds = Set(data.checkIns.map(\.id))
        let photoByBlob = Dictionary(uniqueKeysWithValues: backup.photos.map { ($0.blobId, $0) })

        for target in backup.targets {
            if existingTargetIds.contains(target.id) {
                result.skipped += 1
                continue
            }
            data.targets.append(target)
            result.targets += 1
        }

        for checkIn in backup.checkIns {
            if existingCheckInIds.contains(checkIn.id) {
                result.skipped += 1
                continue
            }
            // Photograph first: a record pointing at a missing blob renders as
            // a broken check-in forever, whereas an orphan blob is invisible.
            if let photo = photoByBlob[checkIn.blobId], let jpeg = Data(base64Encoded: photo.data) {
                try await vault.putBlob(id: checkIn.blobId, jpegData: jpeg)
                result.photos += 1
            }
            data.checkIns.append(checkIn)
            result.checkIns += 1
        }

        try await vault.saveData(data)
        return result
    }

    /// Filename that sorts chronologically and says what it is.
    static func filename(now: Date = Date()) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone(identifier: "UTC")
        return "axis-backup-\(formatter.string(from: now)).json"
    }
}
