import Foundation

// Behaviour checks for the vault archive and the local snapshot ring.
//
// The vault is the one place in this app where a mistake is unrecoverable: it
// holds multi-year history and there is no server copy. These checks run
// against a real temporary directory rather than a mock, because the failures
// worth catching here are filesystem failures -- a truncated file, a missing
// directory, a prune that removed the wrong copy.
//
// AccountStore itself needs an app container and is exercised by `make test`.
// What runs here is everything that does not: the archive format, the checksum,
// the additive-restore arithmetic, and the whole snapshot ring.

@main
struct VerifyVault {
    static func main() {
        var failures = 0
        var checks = 0

        func check(_ label: String, _ condition: Bool, _ detail: @autoclosure () -> String = "") {
            checks += 1
            if condition {
                print("  ok    \(label)")
            } else {
                failures += 1
                let extra = detail()
                print("  FAIL  \(label)" + (extra.isEmpty ? "" : " — \(extra)"))
            }
        }
        func section(_ title: String) { print("\n\(title)") }

        let epoch = Date(timeIntervalSince1970: 1_760_000_000)

        func makeProfile(_ offset: Double) -> SkinProfile {
            SkinProfile(
                code: "OSPW", primary: .oily, confidence: 0.8,
                severities: ["oiliness": 60], features: [1, 2, 3],
                measuredAt: epoch.addingTimeInterval(offset))
        }

        // Field values follow origin/main's fixtures; kept behind helpers so
        // the next time FaceTarget or FaceCheckIn gains a required field there
        // is one place to change rather than three.
        func makeTarget(_ id: String, _ label: String, _ offset: Double = 0) -> FaceTarget {
            FaceTarget(
                id: id, label: label, goal: .decrease,
                createdAt: epoch.addingTimeInterval(offset), cadenceDays: 14)
        }

        func makeCheckIn(_ index: Int, target: String = "target-0") -> FaceCheckIn {
            FaceCheckIn(
                id: "checkin-\(index)", targetId: target, seq: index,
                at: epoch.addingTimeInterval(Double(index)),
                blobId: "blob\(index)")
        }

        func makeArchive(profiles: Int = 3, checkIns: Int = 2) -> VaultArchive.Archive {
            var archive = VaultArchive.Archive(exportedAt: epoch)
            archive.targets = (0..<2).map { makeTarget("target-\($0)", "T\($0)", Double($0)) }
            archive.checkIns = (0..<checkIns).map { makeCheckIn($0) }
            archive.photos = (0..<checkIns).map {
                VaultArchive.Photo(
                    blobId: "blob\($0)", mimeType: "image/jpeg",
                    data: Data([0xFF, 0xD8, UInt8($0)]).base64EncodedString())
            }
            archive.skinProfiles = (0..<profiles).map { makeProfile(Double($0) * 86_400) }
            archive.checksum = VaultArchive.checksum(of: archive)
            return archive
        }

        // MARK: - Format

        section("Archive format — round-trips, and detects damage")

        let archive = makeArchive()
        do {
            let bytes = try VaultArchive.encode(archive)
            let parsed = try VaultArchive.parse(bytes)
            check("archive round-trips through JSON", parsed == archive)
            check("skin readings survive the round trip",
                  parsed.skinProfiles.count == 3,
                  "\(parsed.skinProfiles.count)")
        } catch {
            check("archive round-trips through JSON", false, "\(error)")
        }

        // The regression this whole file exists for: the previous backup
        // format carried targets, check-ins and photos only, so every skin
        // reading a person had ever taken was silently absent from their
        // backup.
        check("the archive carries skin history at all",
              !archive.skinProfiles.isEmpty)

        do {
            var damaged = archive
            damaged.skinProfiles.removeLast()
            let bytes = try VaultArchive.encode(damaged)
            _ = try VaultArchive.parse(bytes)
            check("a truncated archive is rejected", false, "parse accepted it")
        } catch let error as VaultArchive.ArchiveError {
            if case .checksumMismatch = error {
                check("a truncated archive is rejected", true)
            } else {
                check("a truncated archive is rejected", false, "\(error)")
            }
        } catch {
            check("a truncated archive is rejected", false, "\(error)")
        }

        do {
            _ = try VaultArchive.parse(Data("not json at all".utf8))
            check("non-JSON is rejected", false)
        } catch let error as VaultArchive.ArchiveError {
            check("non-JSON is rejected as notJSON", error == .notJSON, "\(error)")
        } catch {
            check("non-JSON is rejected", false, "\(error)")
        }

        do {
            let alien = Data(#"{"kind":"something-else","version":2,"exportedAt":0}"#.utf8)
            _ = try VaultArchive.parse(alien)
            check("another app's JSON is rejected", false)
        } catch let error as VaultArchive.ArchiveError {
            check("another app's JSON is rejected as notAnArchive",
                  error == .notAnArchive, "\(error)")
        } catch {
            check("another app's JSON is rejected", false, "\(error)")
        }

        do {
            var future = archive
            future.version = 99
            future.checksum = nil
            let bytes = try VaultArchive.encode(future)
            _ = try VaultArchive.parse(bytes)
            check("a newer format is rejected with a clear message", false)
        } catch let error as VaultArchive.ArchiveError {
            check("a newer format is rejected with a clear message",
                  error == .unsupportedVersion(99)
                    && (error.errorDescription ?? "").contains("newer version"),
                  "\(error)")
        } catch {
            check("a newer format is rejected", false, "\(error)")
        }

        // A v1 file carries no checksum. That is what a v1 file looks like, not
        // damage, and rejecting it would break every backup made before today.
        do {
            var legacy = VaultArchive.Archive(exportedAt: epoch)
            legacy.kind = "axis-face-backup"
            legacy.version = 1
            legacy.targets = archive.targets
            legacy.checkIns = archive.checkIns
            legacy.checksum = nil
            let bytes = try VaultArchive.encode(legacy)
            let parsed = try VaultArchive.parse(bytes)
            check("a version 1 backup with no checksum still parses",
                  parsed.version == 1 && parsed.targets.count == 2)
        } catch {
            check("a version 1 backup still parses", false, "\(error)")
        }

        // MARK: - Credentials

        section("Credentials — an export must not become a leak")

        do {
            let bytes = try VaultArchive.encode(archive)
            let text = String(decoding: bytes, as: UTF8.self)
            for field in VaultArchive.excludedFields {
                check("the archive does not carry `\(field)`", !text.contains(field))
            }
            check("excludedFields is not empty", !VaultArchive.excludedFields.isEmpty)
        } catch {
            check("credential exclusion", false, "\(error)")
        }

        do {
            // The hazard the version guard in `checksum` exists for: a term
            // added unconditionally would recompute every archive written
            // before it to a different value and reject all of them.
            for version in 1...VaultArchive.version {
                var older = makeArchive()
                older.version = version
                older.checksum = VaultArchive.checksum(of: older)
                let parsed = try VaultArchive.parse(VaultArchive.encode(older))
                check("a version \(version) archive still passes its own checksum",
                      parsed.version == version)
            }
        } catch {
            check("older archives still verify", false, "\(error)")
        }

        // MARK: - Coverage

        section("Coverage — every persisted field is carried or declared")

        do {
            // Populate optional fields too: otherwise a missing archive field
            // could pass simply because the fixture omitted it from encoding.
            var full = AccountStoreData()
            full.setProfile(AxisProfile())
            full.skinCaptureSetup = SkinCaptureSetup(
                deviceModel: "verification-phone", cameraPosition: "front-wide",
                angles: Dictionary(uniqueKeysWithValues: [("front", 0.0), ("left", 30.0), ("right", -30.0)].map {
                    ($0.0, SkinCaptureSetup.Angle(centerX: 0.5, centerY: 0.5, faceHeight: 0.6,
                        yawDegrees: $0.1, rollDegrees: 0, brightness: 0.5))
                }), createdAt: epoch)

            let keys = try VaultArchive.persistedKeys(of: full)
            // Derived, not a literal: a magic number here would have to be
            // edited by the same person who forgot the archive, which is the
            // failure this whole section exists to catch.
            let accounted = Set(VaultArchive.exportedFields)
                .union(VaultArchive.excludedFields)
            check("the fixture encodes every accounted-for field",
                  accounted.isSubset(of: keys),
                  "missing from the encoding: \(accounted.subtracting(keys).sorted())")

            let uncovered = VaultArchive.uncovered(persistedKeys: keys)
            check("no persisted field is unaccounted for",
                  uncovered.isEmpty,
                  "not carried and not declared excluded: \(uncovered.joined(separator: ", "))")

            check("every declared exported field is really persisted",
                  Set(VaultArchive.exportedFields).subtracting(keys).isEmpty,
                  "declared but not persisted: "
                    + Set(VaultArchive.exportedFields).subtracting(keys).sorted()
                        .joined(separator: ", "))

            // Negative control. A check that cannot fail is not a check, and
            // this one guards a defect whose entire character was that nothing
            // reported an error.
            check("a field in neither list is reported",
                  VaultArchive.uncovered(persistedKeys: keys.union(["somethingNew"]))
                    == ["somethingNew"])
            check("a field that is only excluded is not reported",
                  VaultArchive.uncovered(
                    persistedKeys: ["apiKey"], carried: [], excluded: ["apiKey"]).isEmpty)
            check("dropping a field from the carried list is reported",
                  VaultArchive.uncovered(
                    persistedKeys: keys,
                    carried: Set(VaultArchive.exportedFields).subtracting(["skinProfiles"]))
                    == ["skinProfiles"])
        } catch {
            check("coverage", false, "\(error)")
        }

        // MARK: - Restore arithmetic

        section("Restore — additive, and honest about what it would do")

        var existing = AccountStoreData()
        existing.targets = [makeTarget("target-0", "already here")]
        existing.skinProfiles = [makeProfile(0)]

        let preview = VaultArchive.preview(archive, against: existing)
        check("preview counts only what is new",
              preview.targets == 1 && preview.skinProfiles == 2,
              "targets \(preview.targets), profiles \(preview.skinProfiles)")
        check("preview counts what is already present as skipped",
              preview.skipped == 2, "\(preview.skipped)")
        check("preview total excludes skipped rows",
              preview.total == 1 + 2 + 2, "\(preview.total)")

        let emptyPreview = VaultArchive.preview(archive, against: AccountStoreData())
        check("previewing onto an empty vault restores everything",
              emptyPreview.skipped == 0 && emptyPreview.targets == 2
                && emptyPreview.skinProfiles == 3 && emptyPreview.checkIns == 2,
              emptyPreview.summary)

        let idempotent = VaultArchive.preview(archive, against: {
            var data = AccountStoreData()
            data.targets = archive.targets
            data.checkIns = archive.checkIns
            data.skinProfiles = archive.skinProfiles
            return data
        }())
        check("restoring the same archive twice adds nothing",
              idempotent.total == 0, idempotent.summary)
        check("a no-op restore says so rather than claiming success",
              idempotent.summary.contains("Nothing new"), idempotent.summary)


        // MARK: - Measurements travel too

        section("Measurements — the gap this file exists for, not reopened")

        // The last time a vault field shipped without a backup entry, four of
        // them accumulated before anyone noticed and every skin reading was
        // silently absent from every export. MeasurementStore.Record was added
        // to the archive the moment it existed.
        var withMeasurements = makeArchive()
        var record = MeasurementStore.Record()
        let jaw = Measurand(
            property: .contour, target: TargetIdentity(anatomy: .jawline),
            unit: .ratio, stationarity: .globalShape)
        for index in 0..<3 {
            if let observation = Observation(
                id: "m\(index)", measurand: jaw,
                quantity: Quantity(1.4 + Double(index) * 0.01, .ratio,
                                   uncertainty: .standard(0.01)),
                provenance: MeasurementProvenance(
                    deviceModel: "iPhone17,2", osVersion: "26.1.2",
                    appVersion: "1.4.0", weightsHash: "abc",
                    capturedAt: epoch.addingTimeInterval(Double(index) * 86_400),
                    localHour: 10)) {
                _ = MeasurementStore.record([observation], into: &record)
            }
        }
        withMeasurements.measurements = record
        withMeasurements.checksum = VaultArchive.checksum(of: withMeasurements)

        do {
            let parsed = try VaultArchive.parse(VaultArchive.encode(withMeasurements))
            check("measurements survive the round trip",
                  parsed.measurements?.observations.count == 3,
                  "\(parsed.measurements?.observations.count ?? -1)")
        } catch {
            check("measurements survive the round trip", false, "\(error)")
        }

        // The checksum covers them, so a truncated measurement history is
        // caught rather than restored silently.
        do {
            var damaged = withMeasurements
            damaged.measurements?.observations.removeLast()
            _ = try VaultArchive.parse(VaultArchive.encode(damaged))
            check("a truncated measurement history is caught", false)
        } catch let error as VaultArchive.ArchiveError {
            if case .checksumMismatch = error {
                check("a truncated measurement history is caught", true)
            } else {
                check("a truncated measurement history is caught", false, "\(error)")
            }
        } catch {
            check("a truncated measurement history is caught", false, "\(error)")
        }

        let measurementPreview = VaultArchive.preview(
            withMeasurements, against: AccountStoreData())
        check("the preview counts measurements",
              measurementPreview.observations == 3,
              "\(measurementPreview.observations)")
        check("and names them in the summary",
              measurementPreview.summary.contains("measurements"),
              measurementPreview.summary)

        var alreadyHas = AccountStoreData()
        alreadyHas.measurements = record
        check("restoring the same measurements twice adds nothing",
              VaultArchive.preview(withMeasurements, against: alreadyHas).observations == 0)

        // A v1 or v2 archive with no measurements key is not damaged.
        do {
            var without = makeArchive()
            without.measurements = nil
            without.checksum = VaultArchive.checksum(of: without)
            let parsed = try VaultArchive.parse(VaultArchive.encode(without))
            check("an archive with no measurements still parses",
                  parsed.measurements == nil)
        } catch {
            check("an archive with no measurements still parses", false, "\(error)")
        }

        // MARK: - Snapshots

        section("Snapshot ring — keeps a bounded history and recovers through it")

        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("axis-vault-verify-\(UInt32.random(in: 0...UInt32.max))")
        defer { try? FileManager.default.removeItem(at: root) }

        func payload(_ marker: Int) -> Data { Data("{\"marker\":\(marker)}".utf8) }

        // Indexing a snapshot listing directly crashed this harness
        // intermittently with a SIGTRAP: if a write loses a race the listing is
        // shorter than expected and `kept[0]` traps. A harness that crashes
        // instead of reporting is worse than a failing one -- the output says
        // nothing about what went wrong.
        func at(_ urls: [URL], _ index: Int) -> URL? {
            index >= 0 && index < urls.count ? urls[index] : nil
        }
        func markerAt(_ urls: [URL], _ index: Int) -> Int? {
            guard let url = at(urls, index), let bytes = try? Data(contentsOf: url) else {
                return nil
            }
            return markerOf(bytes)
        }
        func markerOf(_ bytes: Data) -> Int? {
            guard let object = try? JSONSerialization.jsonObject(with: bytes) as? [String: Any],
                  let marker = object["marker"] as? Int else { return nil }
            return marker
        }

        // Spaced beyond the minimum interval, so all six are taken.
        let spacing = VaultSnapshot.minimumInterval
        for index in 0..<6 {
            _ = VaultSnapshot.write(
                payload(index), into: root,
                at: epoch.addingTimeInterval(Double(index) * spacing),
                protection: [.atomic])
        }
        let kept = VaultSnapshot.snapshotURLs(in: root)
        check("the ring keeps exactly `keep` snapshots",
              kept.count == VaultSnapshot.keep, "\(kept.count)")
        check("the newest snapshot is kept, not the oldest",
              markerAt(kept, 0) == 5, "\(markerAt(kept, 0) ?? -1)")
        check("snapshots are ordered newest first",
              {
                  guard let newest = at(kept, 0), let next = at(kept, 1) else { return false }
                  return VaultSnapshot.timestamp(of: newest) > VaultSnapshot.timestamp(of: next)
              }())

        let (recovered, outcome) = VaultSnapshot.recover(
            in: root, now: epoch.addingTimeInterval(6 * spacing), decode: markerOf)
        check("recovery returns the newest readable snapshot", recovered == 5, "\(recovered ?? -1)")
        if case .recovered(_, let age) = outcome {
            check("recovery reports how far behind the copy is",
                  abs(age - spacing) < 1, "\(age)")
        } else {
            check("recovery reports its age", false, "\(outcome)")
        }
        check("recovery tells the person what was lost",
              VaultSnapshot.message(for: outcome) != nil)

        // The path that actually matters: the newest copies are unreadable and
        // it has to keep walking back rather than giving up on the first one.
        if let broken = at(kept, 0) {
            try? Data("truncated{".utf8).write(to: broken)
        }
        let (fallback, fallbackOutcome) = VaultSnapshot.recover(
            in: root, now: epoch, decode: markerOf)
        check("recovery skips an unreadable snapshot and keeps going",
              fallback == 4, "\(fallback ?? -1)")
        if case .recovered = fallbackOutcome {
            check("a fallback recovery is still reported as a recovery", true)
        } else {
            check("a fallback recovery is reported", false, "\(fallbackOutcome)")
        }

        for url in VaultSnapshot.snapshotURLs(in: root) {
            try? Data("all broken{".utf8).write(to: url)
        }
        let (none, failed) = VaultSnapshot.recover(in: root, now: epoch, decode: markerOf)
        check("total failure returns nothing rather than a wrong value", none == nil)
        check("total failure is reported as failure",
              failed == .failed(triedCount: VaultSnapshot.keep), "\(failed)")
        check("total failure points at the export file",
              (VaultSnapshot.message(for: failed) ?? "").contains("backup file"))

        let empty = root.appendingPathComponent("empty", isDirectory: true)
        try? FileManager.default.createDirectory(at: empty, withIntermediateDirectories: true)
        check("an empty directory recovers nothing and says so",
              VaultSnapshot.recover(in: empty, now: epoch, decode: markerOf).recovery
                == .failed(triedCount: 0))
        check("health reports honestly when nothing has been kept",
              VaultSnapshot.health(in: empty, now: epoch).isHealthy == false)
        check("health reports healthy when snapshots are fresh",
              VaultSnapshot.health(
                in: root, now: epoch.addingTimeInterval(6 * spacing)).isHealthy)

        // The bug this rate limit exists for: three saves in quick succession
        // would otherwise evict every older copy, leaving a ring whose oldest
        // member is seconds old -- useless against the bad release it is meant
        // to survive.
        let burst = root.appendingPathComponent("burst", isDirectory: true)
        for index in 0..<8 {
            _ = VaultSnapshot.write(
                payload(index), into: burst,
                at: epoch.addingTimeInterval(Double(index) * 5),
                protection: [.atomic])
        }
        let burstKept = VaultSnapshot.snapshotURLs(in: burst)
        check("a burst of saves does not flush the ring",
              burstKept.count == 1, "\(burstKept.count) snapshots from 8 rapid saves")
        check("the surviving copy is the first of the burst, not the last",
              markerAt(burstKept, 0) == 0, "\(markerAt(burstKept, 0) ?? -1)")
        check("a snapshot is due once the interval has passed",
              VaultSnapshot.isDue(
                in: burst, at: epoch.addingTimeInterval(VaultSnapshot.minimumInterval + 1)))
        check("a snapshot is not due before then",
              !VaultSnapshot.isDue(
                in: burst, at: epoch.addingTimeInterval(VaultSnapshot.minimumInterval - 1)))
        check("force overrides the interval",
              VaultSnapshot.write(payload(99), into: burst, at: epoch,
                                  protection: [.atomic], force: true))
        check("health notices a stale ring",
              VaultSnapshot.health(
                in: root, now: epoch.addingTimeInterval(400 * 86_400)).isHealthy == false)
        check("a snapshot write into a missing directory creates it",
              VaultSnapshot.write(
                payload(1),
                into: root.appendingPathComponent("fresh", isDirectory: true),
                at: epoch, protection: [.atomic]))
        check("the first snapshot in an empty ring is always due",
              VaultSnapshot.isDue(
                in: root.appendingPathComponent("never-used", isDirectory: true), at: epoch))
        check("no message is shown when nothing was recovered",
              VaultSnapshot.message(for: .notNeeded) == nil)

        // MARK: - Filenames

        section("Filenames")
        let name = VaultArchive.filename(now: epoch)
        check("the export filename sorts chronologically and names the app",
              name.hasPrefix("axis-vault-") && name.hasSuffix(".json"), name)

        print("\n\(checks - failures)/\(checks) checks passed")
        if failures > 0 {
            print("\(failures) FAILED")
            exit(1)
        }
    }
}
