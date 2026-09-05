import Foundation

/// Getting **everything** out, and back in again.
///
/// ## Why this exists alongside `Face/Backup.swift`
///
/// `BackupManager` exports targets, check-ins and photographs. It was written
/// when those were the whole product. Since then the vault has grown
/// `skinProfiles`, `skinCorrections`, `skinPreferences` and `legacyGoals`, and
/// **none of them is in any backup.** A person who exports today, deletes the
/// app and restores gets their face history back and silently loses every skin
/// reading they have ever taken.
///
/// `brownfield/STATE.md` ranks this first among current next actions and is
/// explicit that it is not a rigour concern:
///
/// > Durability fix — `navigator.storage.persist()`, export, recovery. Not
/// > rigour; data loss.
///
/// The specific mechanism it names is web-era — this app no longer runs in a
/// browser, and `AccountStore` says plainly that *"there is intentionally no
/// app-level passphrase or key"*, so there is no passphrase to lose and iOS
/// file protection does the work `navigator.storage.persist()` was meant to.
/// The **reasoning** survives the port intact: a longitudinal product keeps its
/// only asset in one place with no way to get it out.
///
/// ## What is deliberately not exported
///
/// `apiKey` and anything else that authenticates. An export is a file a person
/// will put in cloud storage, mail to themselves, or hand to support. Bundling
/// a credential into it converts a backup into a leak, and the person has no
/// way to know they did it. `VaultArchive.excludedFields` names what is left
/// out and is asserted in the tests, so a field added to `AccountStoreData`
/// later cannot silently start travelling.
///
/// ## Compatibility
///
/// Each version is a superset of the one before it and uses the same JSON shape
/// for the fields they share, so `parse` accepts 1 through 6. An older file
/// restores exactly as it always did. This file only ever writes the current
/// version.
enum VaultArchive {

    static let version = 6
    static let kind = "axis-vault-archive"

    /// Fields of `AccountStoreData` that are intentionally never exported.
    ///
    /// Written down rather than left implicit so the omission is reviewable and
    /// so a test can assert it. A credential that leaks through a backup is
    /// invisible until it is not.
    static let excludedFields = ["apiKey"]

    /// Fields of `AccountStoreData` that this archive carries.
    ///
    /// Together with `excludedFields` this must account for **every** key the
    /// account record persists, and `uncovered(persistedKeys:)` is the check
    /// that says so. See that function for why the pair exists.
    static let exportedFields = [
        "targets", "checkIns", "bodyGoals", "profile",
        "skinProfiles", "skinCorrections", "skinPreferences",
        "measurements", "skinRoutineChecks", "skinScanPhotos", "skinCaptureSetup",
    ]

    // MARK: - Coverage

    /// Persisted keys that are neither carried nor declared excluded.
    ///
    /// This exists because of how the gap it guards was originally made.
    /// `BackupManager` was complete when it was written; four vault fields
    /// landed afterwards, none of them reached any backup, and **nothing
    /// reported an error at any point**. Someone who exported, deleted the app
    /// and restored got their face history back and silently lost every skin
    /// reading they had taken. The defect was not a missing feature. It was a
    /// feature that quietly stopped covering the thing it is named after.
    ///
    /// `excludedFields` alone does not prevent a recurrence, because asserting
    /// that excluded fields do not appear in the file is only half the claim.
    /// It says nothing about a field that is in neither list — which is exactly
    /// what a newly added one is. `profile` had already become such a field
    /// before this check existed.
    ///
    /// So the two lists must be exhaustive over what `AccountStoreData`
    /// actually encodes, and the keys are read back out of a real encoding
    /// rather than transcribed, so adding a field to the type is what breaks
    /// the gate. A list maintained by hand on both sides would drift the same
    /// way the backup did.
    static func uncovered(
        persistedKeys: Set<String>,
        carried: Set<String> = Set(exportedFields),
        excluded: Set<String> = Set(excludedFields)
    ) -> [String] {
        persistedKeys.subtracting(carried).subtracting(excluded).sorted()
    }

    /// The keys `AccountStoreData` actually writes, read back from an encoding.
    ///
    /// The caller must pass a record with every field populated: the encoder
    /// omits `profile` when there is none, and a fixture missing one would let
    /// that field pass the coverage check by not being there.
    static func persistedKeys(of data: AccountStoreData) throws -> Set<String> {
        let bytes = try Json.encoder.encode(data)
        let object = try JSONSerialization.jsonObject(with: bytes)
        guard let dictionary = object as? [String: Any] else { return [] }
        return Set(dictionary.keys)
    }

    // MARK: - Format

    struct Photo: Codable, Equatable {
        var blobId: String
        var mimeType: String
        /// base64, with no data-URL prefix.
        var data: String
    }

    struct Archive: Codable, Equatable {
        var kind: String = VaultArchive.kind
        var version: Int = VaultArchive.version
        var exportedAt: Date

        // v1 fields, same shape.
        var targets: [FaceTarget] = []
        var checkIns: [FaceCheckIn] = []
        var photos: [Photo] = []

        // v2 additions.
        var legacyGoals: [PreservedJSONValue] = []
        var skinProfiles: [SkinProfile] = []
        var skinCorrections: [SkinCorrection] = []
        var skinPreferences: SkinPreferences?

        /// Observations, noise estimates and control history.
        ///
        /// Added the moment `MeasurementStore` existed, rather than after
        /// someone noticed. The last time a vault field shipped without a
        /// backup entry, four of them accumulated before anyone did — see the
        /// commit that introduced this file.
        var measurements: MeasurementStore.Record?

        /// v3. The You profile: display name, focuses, units, height, routine.
        ///
        /// Not a credential, and losable in a way nothing else recovers —
        /// `heightCentimeters` in particular is the account-level value Body
        /// snapshots into every new capture, so an export without it restores a
        /// history whose future readings are worse than its past ones.
        var profile: AxisProfile?

        /// SHA-256 over the canonical encoding of the payload, hex.
        ///
        /// Not a security measure — anyone editing the file can recompute it.
        /// It catches the failure that actually happens: a truncated download,
        /// a half-written file, a transfer that mangled the encoding. Without
        /// it a partial archive imports partially and silently, and the person
        /// believes they restored.
        var checksum: String?

        /// Rows the exporter could not read. Recorded rather than dropped, so
        /// an export from a partly-corrupt vault says so instead of quietly
        /// being smaller than the history it came from.
        var omissions: [String] = []
        var skinRoutineChecks: [String: Date]?
        var skinScanPhotos: [SkinScanPhoto]?
        var skinCaptureSetup: SkinCaptureSetup?

        private enum CodingKeys: String, CodingKey {
            case kind, version, exportedAt, targets, checkIns, photos, skinProfiles, skinCorrections
            case skinPreferences, measurements, profile, checksum, omissions, skinRoutineChecks, skinScanPhotos
            case skinCaptureSetup
            case legacyGoals = "bodyGoals"
        }
    }

    enum ArchiveError: Error, LocalizedError, Equatable {
        case notJSON
        case notAnArchive
        case unsupportedVersion(Int)
        case checksumMismatch(expected: String, computed: String)

        var errorDescription: String? {
            switch self {
            case .notJSON:
                return "That file is not JSON."
            case .notAnArchive:
                return "That file is not an Axis backup."
            case .unsupportedVersion(let found):
                return "That backup was made by a newer version of Axis "
                    + "(format \(found); this build reads up to \(VaultArchive.version))."
            case .checksumMismatch:
                return "That backup is incomplete or was damaged in transit, "
                    + "so restoring it could lose data. Try exporting it again."
            }
        }
    }

    struct RestoreReport: Equatable {
        var targets = 0
        var checkIns = 0
        var photos = 0
        var legacyGoals = 0
        var scanPhotos = 0
        var captureSetups = 0
        var skinProfiles = 0
        var skinCorrections = 0
        var observations = 0
        var preferencesReplaced = false
        var profileReplaced = false
        var skipped = 0

        var total: Int {
            targets + checkIns + legacyGoals + scanPhotos + skinProfiles + skinCorrections
                + observations + captureSetups
        }

        var summary: String {
            guard total > 0 || skipped > 0 else { return "Nothing to restore." }
            var parts: [String] = []
            if targets > 0 { parts.append("\(targets) targets") }
            if checkIns > 0 { parts.append("\(checkIns) check-ins") }
            if photos > 0 { parts.append("\(photos) photos") }
            if scanPhotos > 0 { parts.append("\(scanPhotos) scan photos") }
            if captureSetups > 0 { parts.append("saved capture setup") }
            if legacyGoals > 0 { parts.append("\(legacyGoals) archived goals") }
            if skinProfiles > 0 { parts.append("\(skinProfiles) skin readings") }
            if skinCorrections > 0 { parts.append("\(skinCorrections) corrections") }
            if observations > 0 { parts.append("\(observations) measurements") }
            var text = parts.isEmpty ? "Nothing new" : "Restored " + parts.joined(separator: ", ")
            if skipped > 0 { text += "; \(skipped) already present" }
            return text + "."
        }
    }

    // MARK: - Checksum

    /// A canonical string over the payload, hashed.
    ///
    /// Built from the identifiers and counts rather than from the encoded JSON,
    /// because `JSONEncoder`'s key order is not guaranteed stable across OS
    /// versions and a checksum that changes when Apple reorders a dictionary
    /// would reject every old backup. What this needs to detect is truncation
    /// and mangling, and identifiers plus counts detect both.
    static func checksum(of archive: Archive) -> String {
        var parts: [String] = [
            "v\(archive.version)",
            "t\(archive.targets.count)",
            "c\(archive.checkIns.count)",
            "p\(archive.photos.count)",
            "g\(archive.legacyGoals.count)",
            "s\(archive.skinProfiles.count)",
            "k\(archive.skinCorrections.count)",
        ]
        // Only from v4. `checksum` runs against the version stored in the file,
        // not the current constant, so adding an unconditional term here would
        // recompute every previously written archive to a different value and
        // reject all of them as damaged -- the exact failure the comment above
        // describes, arriving by a different route.
        if archive.version >= 4 {
            parts.append("m\(archive.measurements?.observations.count ?? 0)")
        }
        if archive.version >= 5 {
            parts.append(contentsOf: (archive.skinScanPhotos ?? []).map { "scan:\($0.id):\($0.blobID)" }.sorted())
            parts.append(contentsOf: (archive.skinRoutineChecks ?? [:]).map { "check:\($0.key):\($0.value.timeIntervalSince1970)" }.sorted())
        }
        if archive.version >= 6 {
            parts.append("setup:\(archive.skinCaptureSetup?.id.uuidString ?? "none")")
        }
        parts.append(contentsOf: archive.targets.map(\.id).sorted())
        parts.append(contentsOf: archive.checkIns.map(\.id).sorted())
        parts.append(contentsOf: archive.photos.map(\.blobId).sorted())
        parts.append(contentsOf: archive.skinProfiles
            .map { String(format: "%.0f", $0.measuredAt.timeIntervalSince1970) }.sorted())
        return Json.sha256Hex(parts.joined(separator: "\u{1}"))
    }

    // MARK: - Export

    /// Build an archive from the vault.
    static func build(from vault: AccountStore, now: Date = Date()) async throws -> Archive {
        let data = try await vault.loadData()

        var archive = Archive(exportedAt: now)
        archive.targets = data.targets
        archive.checkIns = data.checkIns
        archive.legacyGoals = data.legacyGoals
        archive.skinRoutineChecks = data.skinRoutineChecks
        archive.skinScanPhotos = data.skinScanPhotos
        archive.skinCaptureSetup = data.skinCaptureSetup
        archive.skinProfiles = data.skinProfiles
        archive.skinCorrections = data.skinCorrections
        archive.skinPreferences = data.skinPreferences
        archive.measurements = data.measurements
        archive.profile = data.profile
        // A profile written by a newer build is held verbatim and cannot be
        // decoded here, so it cannot be re-encoded into the archive either.
        // Said out loud in the file rather than exported as "no profile",
        // which is what every other silent gap in this area looked like.
        if data.isPreservingNewerProfile {
            archive.omissions.append(
                "profile: written by a newer version of Axis and not included")
        }

        var photos: [Photo] = []
        for checkIn in data.checkIns {
            guard AccountStore.isValidBlobIdentifier(checkIn.blobId) else {
                archive.omissions.append("check-in \(checkIn.id): invalid photo identifier")
                continue
            }
            // A missing photograph is recorded rather than aborting the export.
            // An archive of the rows whose images have gone is far better than
            // no archive at all, and the person needs to know which.
            guard let bytes = (try? await vault.getBlob(id: checkIn.blobId)) ?? nil else {
                archive.omissions.append("check-in \(checkIn.id): photo not found")
                continue
            }
            photos.append(Photo(
                blobId: checkIn.blobId,
                mimeType: "image/jpeg",
                data: bytes.base64EncodedString()))
        }
        for photo in data.skinScanPhotos {
            guard AccountStore.isValidBlobIdentifier(photo.blobID),
                  let bytes = (try? await vault.getBlob(id: photo.blobID)) ?? nil else {
                archive.omissions.append("scan \(photo.id): photo not found")
                continue
            }
            photos.append(Photo(blobId: photo.blobID, mimeType: "image/jpeg", data: bytes.base64EncodedString()))
        }
        archive.photos = photos
        archive.checksum = checksum(of: archive)
        return archive
    }

    static func encode(_ archive: Archive) throws -> Data {
        try Json.encoder.encode(archive)
    }

    // MARK: - Import

    /// Parse and validate. Accepts v1 and v2.
    static func parse(_ bytes: Data) throws -> Archive {
        guard let archive = try? Json.decoder.decode(Archive.self, from: bytes) else {
            // Distinguish "not JSON at all" from "JSON that is not ours", since
            // the two need different advice.
            if (try? JSONSerialization.jsonObject(with: bytes)) == nil {
                throw ArchiveError.notJSON
            }
            throw ArchiveError.notAnArchive
        }
        guard archive.kind == kind || archive.kind == "axis-face-backup" else {
            throw ArchiveError.notAnArchive
        }
        guard archive.version <= version, archive.version >= 1 else {
            throw ArchiveError.unsupportedVersion(archive.version)
        }
        // v1 files carry no checksum, and that is not an error — it is what a
        // v1 file looks like. Only a checksum that is present and wrong is a
        // problem.
        if let stated = archive.checksum {
            let computed = checksum(of: archive)
            guard stated == computed else {
                throw ArchiveError.checksumMismatch(expected: stated, computed: computed)
            }
        }
        return archive
    }

    /// What a restore would do, without doing it.
    ///
    /// Restore is additive and cannot destroy anything, so a dry run is not a
    /// safety measure — it is an honesty measure. "Restored 0 items, 412
    /// already present" and "restored 412 items" look identical from the
    /// outside once the operation has run, and a person restoring onto the
    /// wrong account needs to find out before rather than after.
    static func preview(
        _ archive: Archive,
        against data: AccountStoreData
    ) -> RestoreReport {
        var report = RestoreReport()
        let targetIDs = Set(data.targets.map(\.id))
        let checkInIDs = Set(data.checkIns.map(\.id))
        let goalIDs = Set(data.legacyGoals.map(\.id))
        let scanIDs = Set(data.skinScanPhotos.map(\.id))
        if data.skinCaptureSetup == nil, archive.skinCaptureSetup?.isValid == true {
            report.captureSetups = 1
        }
        report.scanPhotos = (archive.skinScanPhotos ?? []).filter { !scanIDs.contains($0.id) }.count
        let profileStamps = Set(data.skinProfiles.map(\.measuredAt))
        let correctionIDs = Set(data.skinCorrections.map(\.id))

        for target in archive.targets {
            if targetIDs.contains(target.id) { report.skipped += 1 } else { report.targets += 1 }
        }
        for checkIn in archive.checkIns {
            if checkInIDs.contains(checkIn.id) { report.skipped += 1 } else { report.checkIns += 1 }
        }
        for goal in archive.legacyGoals {
            if goalIDs.contains(goal.id) { report.skipped += 1 } else { report.legacyGoals += 1 }
        }
        for profile in archive.skinProfiles {
            if profileStamps.contains(profile.measuredAt) {
                report.skipped += 1
            } else {
                report.skinProfiles += 1
            }
        }
        for correction in archive.skinCorrections {
            if correctionIDs.contains(correction.id) {
                report.skipped += 1
            } else {
                report.skinCorrections += 1
            }
        }
        let observationIDs = Set(data.measurements.observations.map(\.id))
        for observation in archive.measurements?.observations ?? [] {
            if observationIDs.contains(observation.id) {
                report.skipped += 1
            } else {
                report.observations += 1
            }
        }
        return report
    }

    /// Restore into the vault. Additive: it can only gain history.
    static func restore(
        _ archive: Archive,
        into vault: AccountStore,
        replacePreferences: Bool = false
    ) async throws -> RestoreReport {
        var photoByBlob: [String: Photo] = [:]
        for photo in archive.photos {
            guard AccountStore.isValidBlobIdentifier(photo.blobId) else {
                throw AccountStoreError.invalidBlobIdentifier
            }
            if photoByBlob[photo.blobId] == nil { photoByBlob[photo.blobId] = photo }
        }

        // Imported bytes get a deterministic, app-owned filename, so an
        // untrusted archive cannot replace an existing photograph by reusing a
        // legitimate-looking identifier. Same rule and same derivation as
        // BackupManager.restore, deliberately — two different rules for the
        // same hazard is how one of them ends up wrong.
        let prepared: [(checkIn: FaceCheckIn, jpeg: Data?)] = try archive.checkIns.map { source in
            guard AccountStore.isValidBlobIdentifier(source.blobId) else {
                throw AccountStoreError.invalidBlobIdentifier
            }
            var restored = source
            restored.blobId = "restored_" + AccountStore.accountKey(
                for: source.id + "\u{0}" + source.blobId)
            let jpeg = photoByBlob[source.blobId].flatMap { Data(base64Encoded: $0.data) }
            return (restored, jpeg)
        }

        let scanPhotos: [(photo: SkinScanPhoto, jpeg: Data?)] = try (archive.skinScanPhotos ?? []).map { source in
            guard AccountStore.isValidBlobIdentifier(source.blobID) else { throw AccountStoreError.invalidBlobIdentifier }
            let blobID = "restored_" + AccountStore.accountKey(for: "skin\u{0}" + source.id + "\u{0}" + source.blobID)
            return (SkinScanPhoto(id: source.id, blobID: blobID, measuredAt: source.measuredAt),
                    photoByBlob[source.blobID].flatMap { Data(base64Encoded: $0.data) })
        }
        return try await vault.updateDataAndPutBlobs { data in
            var report = RestoreReport()
            var targetIDs = Set(data.targets.map(\.id))
            var checkInIDs = Set(data.checkIns.map(\.id))
            var goalIDs = Set(data.legacyGoals.map(\.id))
            var profileStamps = Set(data.skinProfiles.map(\.measuredAt))
            var correctionIDs = Set(data.skinCorrections.map(\.id))
            var blobs: [String: Data] = [:]
            var scanIDs = Set(data.skinScanPhotos.map(\.id))
            for item in scanPhotos {
                guard scanIDs.insert(item.photo.id).inserted else {
                    if let existing = data.skinScanPhotos.first(where: { $0.id == item.photo.id }), let jpeg = item.jpeg {
                        blobs[existing.blobID] = jpeg
                    }
                    report.skipped += 1
                    continue
                }
                data.skinScanPhotos.append(item.photo)
                if let jpeg = item.jpeg { blobs[item.photo.blobID] = jpeg; report.photos += 1 }
                report.scanPhotos += 1
            }
            data.skinScanPhotos.sort { $0.measuredAt < $1.measuredAt }
            // Never replace a newer local capture setup during an additive restore.
            if data.skinCaptureSetup == nil, let setup = archive.skinCaptureSetup, setup.isValid {
                data.skinCaptureSetup = setup
                report.captureSetups = 1
            }
            for (key, date) in archive.skinRoutineChecks ?? [:] {
                if data.skinRoutineChecks[key].map({ $0 < date }) ?? true { data.skinRoutineChecks[key] = date }
            }

            for target in archive.targets {
                guard targetIDs.insert(target.id).inserted else {
                    report.skipped += 1; continue
                }
                data.targets.append(target)
                report.targets += 1
            }

            for item in prepared {
                guard checkInIDs.insert(item.checkIn.id).inserted else {
                    // An existing row is skipped, but its missing photograph
                    // may still be repaired — the store writes only where the
                    // destination is absent.
                    if let existing = data.checkIns.first(where: { $0.id == item.checkIn.id }),
                       let jpeg = item.jpeg,
                       AccountStore.isValidBlobIdentifier(existing.blobId),
                       blobs[existing.blobId] == nil {
                        blobs[existing.blobId] = jpeg
                    }
                    report.skipped += 1
                    continue
                }
                if let jpeg = item.jpeg {
                    blobs[item.checkIn.blobId] = jpeg
                    report.photos += 1
                }
                data.checkIns.append(item.checkIn)
                report.checkIns += 1
            }

            for goal in archive.legacyGoals {
                guard goalIDs.insert(goal.id).inserted else { report.skipped += 1; continue }
                data.legacyGoals.append(goal)
                report.legacyGoals += 1
            }

            // Skin readings have no identifier — `SkinProfile` is keyed by when
            // it was measured. That is adequate here because two readings a
            // person took at the same instant are the same reading, and it is
            // recorded as an assumption rather than left to be discovered.
            for profile in archive.skinProfiles {
                guard profileStamps.insert(profile.measuredAt).inserted else {
                    report.skipped += 1; continue
                }
                data.skinProfiles.append(profile)
                report.skinProfiles += 1
            }
            data.skinProfiles.sort { $0.measuredAt < $1.measuredAt }

            for correction in archive.skinCorrections {
                guard correctionIDs.insert(correction.id).inserted else {
                    report.skipped += 1; continue
                }
                data.skinCorrections.append(correction)
                report.skinCorrections += 1
            }
            data.skinCorrections.sort { $0.createdAt < $1.createdAt }

            // Measurements restore additively like everything else, and by id,
            // so a restore cannot duplicate a reading.
            report.observations = MeasurementStore.record(
                archive.measurements?.observations ?? [],
                into: &data.measurements)
            for (key, estimate) in archive.measurements?.noise ?? [:]
            where data.measurements.noise[key] == nil {
                data.measurements.noise[key] = estimate
            }

            // Preferences are a single value, not a list, so "additive" has no
            // meaning for them and merging silently would overwrite a choice
            // the person made after the export. Off unless asked for.
            if replacePreferences, let preferences = archive.skinPreferences {
                data.skinPreferences = preferences
                report.preferencesReplaced = true
            }

            // Same reasoning, same switch. The profile is one value too, and
            // restoring it silently would replace a height or a display name
            // the person set after the export. It rides on `replacePreferences`
            // rather than getting a second flag because a screen that asked two
            // near-identical questions would get one of them answered wrongly.
            if replacePreferences, let profile = archive.profile {
                data.setProfile(profile)
                report.profileReplaced = true
            }


            return (report, blobs)
        }
    }

    /// Filename that sorts chronologically and says what it is.
    static func filename(now: Date = Date()) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return "axis-vault-\(formatter.string(from: now)).json"
    }
}
