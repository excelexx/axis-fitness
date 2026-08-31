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

    private func archive(profiles: Int = 3, checkIns: Int = 2) -> VaultArchive.Archive {
        var archive = VaultArchive.Archive(exportedAt: epoch)
        archive.targets = (0..<2).map {
            FaceTarget(
                id: "target-\($0)",
                label: "T\($0)",
                goal: .decrease,
                createdAt: epoch.addingTimeInterval(Double($0)),
                cadenceDays: 14
            )
        }
        archive.checkIns = (0..<checkIns).map {
            FaceCheckIn(
                id: "checkin-\($0)",
                targetId: "target-0",
                seq: $0,
                at: epoch.addingTimeInterval(Double($0)),
                blobId: "blob\($0)"
            )
        }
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

    // MARK: - Restore

    func testPreviewCountsOnlyWhatIsNew() {
        var existing = AccountStoreData()
        existing.targets = [FaceTarget(
            id: "target-0",
            label: "already here",
            goal: .decrease,
            createdAt: epoch,
            cadenceDays: 14
        )]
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
