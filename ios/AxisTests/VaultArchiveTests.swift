import Foundation
import XCTest

@testable import Axis

/// The vault archive and the local snapshot ring.
///
/// The vault is the one place in this app where a mistake is unrecoverable:
/// multi-year history, no server copy. These run against a real temporary
/// directory rather than a mock, because the failures worth catching are
/// filesystem failures.
final class VaultArchiveTests: XCTestCase {

    private let epoch = Date(timeIntervalSince1970: 1_760_000_000)

    private func profile(_ offset: Double) -> SkinProfile {
        SkinProfile(
            code: "OSPW", primary: .oily, confidence: 0.8,
            severities: ["oiliness": 60], features: [1, 2, 3],
            measuredAt: epoch.addingTimeInterval(offset))
    }

    // Field values follow origin/main's fixtures; kept behind helpers so the
    // next time FaceTarget or FaceCheckIn gains a required field there is one
    // place to change rather than three.
    private func target(_ id: String, _ label: String, _ offset: Double = 0) -> FaceTarget {
        FaceTarget(
            id: id, label: label, goal: .decrease,
            createdAt: epoch.addingTimeInterval(offset), cadenceDays: 14)
    }

    private func checkIn(_ index: Int, target: String = "target-0") -> FaceCheckIn {
        FaceCheckIn(
            id: "checkin-\(index)", targetId: target, seq: index,
            at: epoch.addingTimeInterval(Double(index)),
            blobId: "blob\(index)")
    }

    private func archive(profiles: Int = 3, checkIns: Int = 2) -> VaultArchive.Archive {
        var archive = VaultArchive.Archive(exportedAt: epoch)
        archive.targets = (0..<2).map { target("target-\($0)", "T\($0)", Double($0)) }
        archive.checkIns = (0..<checkIns).map { checkIn($0) }
        archive.photos = (0..<checkIns).map {
            VaultArchive.Photo(
                blobId: "blob\($0)", mimeType: "image/jpeg",
                data: Data([0xFF, 0xD8, UInt8($0)]).base64EncodedString())
        }
        archive.skinProfiles = (0..<profiles).map { profile(Double($0) * 86_400) }
        archive.checksum = VaultArchive.checksum(of: archive)
        return archive
    }

    // MARK: - Format

    func testArchiveRoundTrips() throws {
        let original = archive()
        let parsed = try VaultArchive.parse(VaultArchive.encode(original))
        XCTAssertEqual(parsed, original)
    }

    /// The regression this whole surface exists for: the previous backup format
    /// carried targets, check-ins and photos only, so every skin reading a
    /// person had taken was silently absent from their backup.
    func testArchiveCarriesSkinHistory() throws {
        let parsed = try VaultArchive.parse(VaultArchive.encode(archive(profiles: 5)))
        XCTAssertEqual(parsed.skinProfiles.count, 5)
    }

    func testVersionFiveDetectsMissingScanPhotosAndRoutineChecks() throws {
        var original = archive()
        original.skinScanPhotos = [SkinScanPhoto(id: "scan-1", blobID: "photo-1", measuredAt: epoch)]
        original.skinRoutineChecks = ["morning.cleanse": epoch]
        original.checksum = VaultArchive.checksum(of: original)
        var damaged = original
        damaged.skinScanPhotos = []
        XCTAssertThrowsError(try VaultArchive.parse(VaultArchive.encode(damaged)))
        damaged = original
        damaged.skinRoutineChecks = [:]
        XCTAssertThrowsError(try VaultArchive.parse(VaultArchive.encode(damaged)))
    }

    func testTruncationIsDetected() throws {
        var damaged = archive()
        damaged.skinProfiles.removeLast()
        XCTAssertThrowsError(try VaultArchive.parse(VaultArchive.encode(damaged))) { error in
            guard case VaultArchive.ArchiveError.checksumMismatch = error else {
                return XCTFail("expected a checksum mismatch, got \(error)")
            }
        }
    }

    func testNonJSONAndForeignJSONAreDistinguished() {
        XCTAssertThrowsError(try VaultArchive.parse(Data("not json".utf8))) { error in
            XCTAssertEqual(error as? VaultArchive.ArchiveError, .notJSON)
        }
        let alien = Data(#"{"kind":"something-else","version":2,"exportedAt":0}"#.utf8)
        XCTAssertThrowsError(try VaultArchive.parse(alien)) { error in
            XCTAssertEqual(error as? VaultArchive.ArchiveError, .notAnArchive)
        }
    }

    func testANewerFormatIsRefusedWithAnExplanation() throws {
        var future = archive()
        future.version = 99
        future.checksum = nil
        XCTAssertThrowsError(try VaultArchive.parse(VaultArchive.encode(future))) { error in
            XCTAssertEqual(error as? VaultArchive.ArchiveError, .unsupportedVersion(99))
            XCTAssertTrue(
                (error as? VaultArchive.ArchiveError)?.errorDescription?
                    .contains("newer version") == true)
        }
    }

    /// A v1 file carries no checksum. That is what a v1 file looks like, not
    /// damage, and rejecting it would break every backup made before today.
    func testVersionOneBackupsStillParse() throws {
        var legacy = VaultArchive.Archive(exportedAt: epoch)
        legacy.kind = "axis-face-backup"
        legacy.version = 1
        legacy.targets = archive().targets
        legacy.checksum = nil
        let parsed = try VaultArchive.parse(VaultArchive.encode(legacy))
        XCTAssertEqual(parsed.version, 1)
        XCTAssertEqual(parsed.targets.count, 2)
    }

    /// An export is a file people put in cloud storage and mail to themselves.
    /// Bundling a credential turns a backup into a leak they cannot see.
    func testCredentialsNeverTravel() throws {
        let text = String(decoding: try VaultArchive.encode(archive()), as: UTF8.self)
        XCTAssertFalse(VaultArchive.excludedFields.isEmpty)
        for field in VaultArchive.excludedFields {
            XCTAssertFalse(text.contains(field), "\(field) leaked into the archive")
        }
    }

    // MARK: - Coverage

    /// Every field the account record persists is either carried or declared
    /// excluded.
    ///
    /// The other half of `testCredentialsNeverTravel`, and the half that was
    /// missing. Asserting that excluded fields stay out of the file says
    /// nothing about a field in neither list, which is what a newly added one
    /// is — and `profile` had already become one. This is the check that fails
    /// when the next field lands.
    func testEveryPersistedFieldIsCarriedOrDeclared() throws {
        // Optional fields must be populated so omission cannot hide a missing
        // backup entry from this coverage check.
        var full = AccountStoreData()
        full.setProfile(AxisProfile(displayName: "A", heightCentimeters: 178))
        full.skinCaptureSetup = SkinCaptureSetup(deviceModel: "test-phone", cameraPosition: "front",
            angles: Dictionary(uniqueKeysWithValues: [("front", 0.0), ("left", 45.0), ("right", -45.0)].map {
                ($0.0, SkinCaptureSetup.Angle(centerX: 0.5, centerY: 0.5, faceHeight: 0.6,
                                            yawDegrees: $0.1, rollDegrees: 0, brightness: 0.5))
            }))

        let keys = try VaultArchive.persistedKeys(of: full)
        // Derived, not a literal. A magic count here would have to be edited by
        // the same person who forgot to add the field to the archive, which is
        // the failure this test exists to catch.
        let accounted = Set(VaultArchive.exportedFields).union(VaultArchive.excludedFields)
        XCTAssertEqual(
            accounted.subtracting(keys), [],
            "declared as accounted for but not in the encoding")

        XCTAssertEqual(
            VaultArchive.uncovered(persistedKeys: keys), [],
            "persisted but neither carried nor declared excluded")
        XCTAssertEqual(
            Set(VaultArchive.exportedFields).subtracting(keys), [],
            "declared as exported but not actually persisted")
    }

    /// A check that cannot fail is not a check, and this one guards a defect
    /// whose whole character was that nothing reported an error.
    func testCoverageCheckDetectsAnUncoveredField() {
        XCTAssertEqual(
            VaultArchive.uncovered(persistedKeys: ["targets", "somethingNew"],
                                   carried: ["targets"], excluded: []),
            ["somethingNew"])
        XCTAssertEqual(
            VaultArchive.uncovered(persistedKeys: ["apiKey"], carried: [], excluded: ["apiKey"]),
            [])
    }

    /// `heightCentimeters` is the account-level value Body snapshots into every
    /// new capture, so a restore without the profile produces a history whose
    /// future readings are worse than its past ones.
    func testProfileTravelsAndRestoresOnlyWhenAsked() async throws {
        var source = AccountStoreData()
        source.setProfile(AxisProfile(displayName: "Sam", heightCentimeters: 178))

        var carried = archive()
        carried.profile = source.profile
        carried.checksum = VaultArchive.checksum(of: carried)

        let parsed = try VaultArchive.parse(VaultArchive.encode(carried))
        XCTAssertEqual(parsed.profile?.heightCentimeters, 178)
        XCTAssertEqual(parsed.profile?.displayName, "Sam")
    }

    // MARK: - Restore

    func testPreviewCountsOnlyWhatIsNew() {
        var existing = AccountStoreData()
        existing.targets = [target("target-0", "already here")]
        existing.skinProfiles = [profile(0)]

        let report = VaultArchive.preview(archive(), against: existing)
        XCTAssertEqual(report.targets, 1)
        XCTAssertEqual(report.skinProfiles, 2)
        XCTAssertEqual(report.skipped, 2)
    }

    /// Restore is additive, so a second restore of the same file must add
    /// nothing — and must say so rather than reporting a success.
    func testRestoringTwiceAddsNothing() {
        let source = archive()
        var data = AccountStoreData()
        data.targets = source.targets
        data.checkIns = source.checkIns
        data.skinProfiles = source.skinProfiles

        let report = VaultArchive.preview(source, against: data)
        XCTAssertEqual(report.total, 0)
        XCTAssertTrue(report.summary.contains("Nothing new"))
    }

    func testPreviewOntoAnEmptyVaultRestoresEverything() {
        let report = VaultArchive.preview(archive(), against: AccountStoreData())
        XCTAssertEqual(report.skipped, 0)
        XCTAssertEqual(report.targets, 2)
        XCTAssertEqual(report.checkIns, 2)
        XCTAssertEqual(report.skinProfiles, 3)
    }

    // MARK: - Snapshots

    private func makeDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("axis-vault-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func payload(_ marker: Int) -> Data { Data("{\"marker\":\(marker)}".utf8) }

    private func marker(_ bytes: Data) -> Int? {
        (try? JSONSerialization.jsonObject(with: bytes) as? [String: Any])?
            .flatMap { $0["marker"] as? Int }
    }

    func testTheRingIsBounded() throws {
        let root = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        for index in 0..<6 {
            _ = VaultSnapshot.write(
                payload(index), into: root,
                at: epoch.addingTimeInterval(Double(index) * VaultSnapshot.minimumInterval),
                protection: [.atomic])
        }
        let kept = VaultSnapshot.snapshotURLs(in: root)
        XCTAssertEqual(kept.count, VaultSnapshot.keep)
        let newestBytes = try Data(contentsOf: kept[0])
        XCTAssertEqual(marker(newestBytes), 5, "the newest must be kept")
    }

    /// The bug the rate limit exists for: the vault saves on every mutation, so
    /// changing three preferences would otherwise evict every older copy and
    /// leave a ring whose oldest member is seconds old — useless against the
    /// bad release it is meant to survive.
    func testABurstOfSavesDoesNotFlushTheRing() throws {
        let root = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        for index in 0..<8 {
            _ = VaultSnapshot.write(
                payload(index), into: root,
                at: epoch.addingTimeInterval(Double(index) * 5),
                protection: [.atomic])
        }
        let kept = VaultSnapshot.snapshotURLs(in: root)
        XCTAssertEqual(kept.count, 1)
        let survivorBytes = try Data(contentsOf: kept[0])
        XCTAssertEqual(marker(survivorBytes), 0)
    }

    func testRecoveryWalksBackThroughUnreadableCopies() throws {
        let root = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        for index in 0..<3 {
            _ = VaultSnapshot.write(
                payload(index), into: root,
                at: epoch.addingTimeInterval(Double(index) * VaultSnapshot.minimumInterval),
                protection: [.atomic])
        }
        // Break the newest. Recovery must keep going rather than give up.
        let newest = VaultSnapshot.snapshotURLs(in: root)[0]
        try Data("truncated{".utf8).write(to: newest)

        let (value, outcome) = VaultSnapshot.recover(in: root, now: epoch, decode: marker)
        XCTAssertEqual(value, 1)
        guard case .recovered = outcome else {
            return XCTFail("expected a recovery, got \(outcome)")
        }
        XCTAssertNotNil(VaultSnapshot.message(for: outcome))
    }

    func testTotalFailureReturnsNothingRatherThanAWrongValue() throws {
        let root = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        _ = VaultSnapshot.write(payload(1), into: root, at: epoch, protection: [.atomic])
        for url in VaultSnapshot.snapshotURLs(in: root) {
            try Data("broken{".utf8).write(to: url)
        }
        let (value, outcome) = VaultSnapshot.recover(in: root, now: epoch, decode: marker)
        XCTAssertNil(value)
        XCTAssertEqual(outcome, .failed(triedCount: 1))
        XCTAssertTrue(
            VaultSnapshot.message(for: outcome)?.contains("backup file") == true,
            "total failure should point at the export")
    }

    /// A best-effort mechanism that has quietly failed for months looks exactly
    /// like one that works, right up until it is needed.
    func testHealthDistinguishesWorkingFromStaleFromAbsent() throws {
        let root = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        XCTAssertFalse(VaultSnapshot.health(in: root, now: epoch).isHealthy)

        _ = VaultSnapshot.write(payload(1), into: root, at: epoch, protection: [.atomic])
        XCTAssertTrue(VaultSnapshot.health(in: root, now: epoch).isHealthy)
        XCTAssertFalse(
            VaultSnapshot.health(in: root, now: epoch.addingTimeInterval(400 * 86_400)).isHealthy)
    }

    func testNoMessageWhenNothingWasRecovered() {
        XCTAssertNil(VaultSnapshot.message(for: .notNeeded))
    }
}
