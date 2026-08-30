import Foundation
import XCTest

@testable import Axis

/// The per-account store everything else writes through.
///
/// It was untested, which is uncomfortable for the layer that owns where a
/// person's photographs live, whether two accounts can see each other, and
/// whether a deletion actually removed anything.
///
/// Every test uses a fresh random account id, so each gets its own directory
/// under Application Support and nothing leaks between cases.
final class AccountStoreTests: XCTestCase {
    private var accountIDs: [String] = []

    override func tearDown() {
        // Removed directly rather than through the actor: tearDown is
        // synchronous, and these are only ever this test's own directories.
        let accounts = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Accounts", isDirectory: true)
        for id in accountIDs {
            try? FileManager.default.removeItem(
                at: accounts.appendingPathComponent(AccountStore.accountKey(for: id))
            )
        }
        accountIDs = []
        super.tearDown()
    }

    /// XCTAssertThrowsError takes a non-async autoclosure, so an actor call
    /// cannot be written inside it.
    private func assertThrows(
        _ message: String = "expected an error",
        file: StaticString = #filePath,
        line: UInt = #line,
        _ body: () async throws -> Void
    ) async {
        do {
            try await body()
            XCTFail(message, file: file, line: line)
        } catch {
            // expected
        }
    }

    private func makeStore(id: String = "store-\(UUID().uuidString)") throws -> AccountStore {
        accountIDs.append(id)
        return try AccountStore(accountID: id)
    }

    // MARK: - Round trips

    func testDataRoundTripsThroughDisk() async throws {
        let id = "roundtrip-\(UUID().uuidString)"
        let store = try makeStore(id: id)

        try await store.updateData { data in
            data.apiKey = "written"
        }

        // A second store on the same account reads from the file, not memory.
        let reopened = try AccountStore(accountID: id)
        let value = try await reopened.loadData().apiKey
        XCTAssertEqual(value, "written")
    }

    func testAnUntouchedAccountLoadsEmptyRatherThanThrowing() async throws {
        let store = try makeStore()
        let data = try await store.loadData()

        XCTAssertTrue(data.targets.isEmpty)
        XCTAssertTrue(data.checkIns.isEmpty)
        XCTAssertEqual(data.apiKey, "")
    }

    func testUpdateDataReturnsItsClosuresValue() async throws {
        let store = try makeStore()
        let returned = try await store.updateData { data -> Int in
            data.apiKey = "x"
            return 42
        }
        XCTAssertEqual(returned, 42)
    }

    // MARK: - Blobs

    func testABlobRoundTrips() async throws {
        let store = try makeStore()
        let jpeg = Data("pretend-jpeg".utf8)

        try await store.putBlob(id: "photo-1", jpegData: jpeg)

        let stored = try await store.getBlob(id: "photo-1")
        XCTAssertEqual(stored, jpeg)
    }

    func testAMissingBlobIsNilRatherThanAnError() async throws {
        let store = try makeStore()
        let missing = try await store.getBlob(id: "never-written")
        XCTAssertNil(missing)
    }

    func testDeletingABlobRemovesIt() async throws {
        let store = try makeStore()
        try await store.putBlob(id: "photo-1", jpegData: Data("x".utf8))

        await store.deleteBlob(id: "photo-1")

        let removed = try await store.getBlob(id: "photo-1")
        XCTAssertNil(removed)
    }

    /// Blob ids reach this from stored records. A traversal in one would let a
    /// crafted or corrupted record read or write outside the account
    /// directory.
    func testBlobIdentifiersRejectTraversalAndSeparators() {
        for bad in ["../escape", "a/b", "a\\b", "", "with space", "tab\there", "..", "."] {
            XCTAssertFalse(
                AccountStore.isValidBlobIdentifier(bad),
                "\(bad.debugDescription) should be rejected"
            )
        }
    }

    func testBlobIdentifiersAcceptWhatTheAppActuallyWrites() {
        for good in [
            "photo-1", "A1b2C3", "check_in_0001",
            UUID().uuidString.replacingOccurrences(of: "-", with: ""),
            String(repeating: "a", count: 128),
        ] {
            XCTAssertTrue(
                AccountStore.isValidBlobIdentifier(good),
                "\(good) should be accepted"
            )
        }
    }

    func testAnOverlongBlobIdentifierIsRejected() {
        XCTAssertFalse(
            AccountStore.isValidBlobIdentifier(String(repeating: "a", count: 129))
        )
    }

    // MARK: - Account isolation

    /// The single most important property here: two people on one device, or
    /// one person's real and development accounts, must not see each other.
    func testTwoAccountsDoNotShareData() async throws {
        let first = try makeStore()
        let second = try makeStore()

        try await first.updateData { $0.apiKey = "first-secret" }
        try await first.putBlob(id: "photo", jpegData: Data("first".utf8))

        let otherKey = try await second.loadData().apiKey
        let otherBlob = try await second.getBlob(id: "photo")
        XCTAssertEqual(otherKey, "")
        XCTAssertNil(otherBlob)
    }

    func testTheAccountKeyIsAStableHashOfTheIdentifier() {
        let once = AccountStore.accountKey(for: "user-abc")
        let twice = AccountStore.accountKey(for: "user-abc")

        XCTAssertEqual(once, twice, "the same account must resolve to the same directory")
        XCTAssertEqual(once.count, 64, "SHA-256 hex")
        XCTAssertNotEqual(once, AccountStore.accountKey(for: "user-abd"))
    }

    /// The directory name is derived, so a provider identifier that happens to
    /// contain a slash cannot become a path.
    func testTheAccountKeyNeverContainsPathSeparators() {
        for id in ["../../etc", "a/b/c", "user@example.com", ""] {
            let key = AccountStore.accountKey(for: id)
            XCTAssertFalse(key.contains("/"))
            XCTAssertFalse(key.contains("."))
            XCTAssertEqual(key.count, 64)
        }
    }

    // MARK: - The access gate

    /// This exists because a Face comparison can still be in flight when an
    /// account is signed out or deleted. Without the gate it would write into
    /// an account that is no longer open.
    func testAnInvalidatedStoreRefusesReads() async throws {
        let store = try makeStore()
        store.invalidate()

        await assertThrows { _ = try await store.loadData() }
    }

    func testAnInvalidatedStoreRefusesWrites() async throws {
        let store = try makeStore()
        store.invalidate()

        await assertThrows { try await store.updateData { $0.apiKey = "should not land" } }
        await assertThrows { try await store.putBlob(id: "x", jpegData: Data()) }
    }

    /// A gate, once dead, must stay dead: a later store for the same account
    /// must not resurrect a reference something else is still holding.
    func testANewStoreForTheSameAccountGetsAWorkingGate() async throws {
        let id = "gate-\(UUID().uuidString)"
        let first = try makeStore(id: id)
        first.invalidate()

        let second = try AccountStore(accountID: id)

        _ = try await second.loadData()
        await assertThrows("the old reference stays dead") { _ = try await first.loadData() }
    }

    func testInvalidatingTwiceIsHarmless() async throws {
        let store = try makeStore()
        store.invalidate()
        store.invalidate()

        await assertThrows { _ = try await store.loadData() }
    }

    // MARK: - Disk usage

    func testDiskUsageGrowsWithStoredPhotos() async throws {
        let store = try makeStore()
        let before = await store.diskUsage()

        try await store.putBlob(id: "photo-1", jpegData: Data(repeating: 0xAB, count: 40_000))

        let after = await store.diskUsage()
        XCTAssertGreaterThan(after, before)
    }

    func testDiskUsageOfAFreshAccountIsNotNegative() async throws {
        let store = try makeStore()
        let usage = await store.diskUsage()
        XCTAssertGreaterThanOrEqual(usage, 0)
    }

    // MARK: - Deletion

    func testDeletingRemovesDataAndBlobs() async throws {
        let id = "delete-\(UUID().uuidString)"
        let store = try makeStore(id: id)
        try await store.updateData { $0.apiKey = "gone-after" }
        try await store.putBlob(id: "photo", jpegData: Data("bytes".utf8))

        try await store.deleteAllData()

        let reopened = try AccountStore(accountID: id)
        let clearedKey = try await reopened.loadData().apiKey
        let clearedBlob = try await reopened.getBlob(id: "photo")
        XCTAssertEqual(clearedKey, "")
        XCTAssertNil(clearedBlob)
    }

    func testDeletingOneAccountLeavesAnotherIntact() async throws {
        let keptID = "kept-\(UUID().uuidString)"
        let kept = try makeStore(id: keptID)
        let doomed = try makeStore()

        try await kept.updateData { $0.apiKey = "still-here" }
        try await doomed.updateData { $0.apiKey = "not-for-long" }

        try await doomed.deleteAllData()

        let reopened = try AccountStore(accountID: keptID)
        let survived = try await reopened.loadData().apiKey
        XCTAssertEqual(survived, "still-here")
    }

    // MARK: - Forward compatibility

    /// A profile written by a *newer* build must survive a round trip through
    /// an older one. Losing it would be bad; making Face and Body history
    /// unreadable because of it would be much worse.
    ///
    /// Preservation is gated on `version`, not on the presence of unknown
    /// fields: a payload declaring a version this build does not know is kept
    /// verbatim, and one at a known version is decoded normally. See the
    /// same-version case below for the other half of that boundary.
    func testAnUnknownProfilePayloadIsPreservedVerbatim() async throws {
        let id = "preserve-\(UUID().uuidString)"
        accountIDs.append(id)
        let store = try AccountStore(accountID: id)
        try await store.updateData { $0.apiKey = "present" }

        // Write a profile shape this build does not know about.
        // version 99: a build from the future. That is the signal that makes
        // this payload opaque to us, not the unknown field itself.
        let raw = """
            {"targets":[],"checkIns":[],"apiKey":"present",\
            "profile":{"version":99,"displayName":"Ada","futureField":{"nested":[1,2,3]}}}
            """
        let url = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Accounts", isDirectory: true)
            .appendingPathComponent(AccountStore.accountKey(for: id), isDirectory: true)
            .appendingPathComponent("axis.json")
        try Data(raw.utf8).write(to: url, options: .atomic)

        let reopened = try AccountStore(accountID: id)
        // Touch something unrelated, forcing a re-encode of the whole record.
        try await reopened.updateData { $0.apiKey = "changed" }

        let written = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(
            written.contains("futureField"),
            "a newer profile was not preserved on re-encode: \(written)"
        )
        XCTAssertTrue(written.contains("changed"), "the unrelated edit still had to land")
    }

    /// The other half of the boundary, asserted so the line is explicit rather
    /// than incidental: at a version this build understands, the profile is
    /// decoded into the known shape and anything unrecognised is dropped. That
    /// is the deliberate contract -- a newer build is expected to bump
    /// `version` when it adds a field it wants kept.
    func testAnUnknownFieldAtAKnownVersionIsNotPreserved() async throws {
        let id = "same-version-\(UUID().uuidString)"
        accountIDs.append(id)
        _ = try AccountStore(accountID: id)

        let raw = """
            {"targets":[],"checkIns":[],"apiKey":"present",\
            "profile":{"version":\(AxisProfile.currentVersion),"displayName":"Ada",\
            "strayField":"dropped"}}
            """
        let url = Self.recordURL(for: id)
        try Data(raw.utf8).write(to: url, options: .atomic)

        let reopened = try AccountStore(accountID: id)
        try await reopened.updateData { $0.apiKey = "changed" }

        let written = try String(contentsOf: url, encoding: .utf8)
        XCTAssertFalse(written.contains("strayField"))
        XCTAssertTrue(written.contains("Ada"), "the known fields must still survive")
    }

    private static func recordURL(for accountID: String) -> URL {
        FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Accounts", isDirectory: true)
            .appendingPathComponent(AccountStore.accountKey(for: accountID), isDirectory: true)
            .appendingPathComponent("axis.json")
    }

    func testAnAccountRecordMissingNewerFieldsStillDecodes() async throws {
        let id = "legacy-\(UUID().uuidString)"
        accountIDs.append(id)
        _ = try AccountStore(accountID: id)

        // The shape an older build wrote: no profile key at all.
        let raw = #"{"targets":[],"checkIns":[],"apiKey":"legacy"}"#
        let url = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Accounts", isDirectory: true)
            .appendingPathComponent(AccountStore.accountKey(for: id), isDirectory: true)
            .appendingPathComponent("axis.json")
        try Data(raw.utf8).write(to: url, options: .atomic)

        let store = try AccountStore(accountID: id)
        let legacy = try await store.loadData().apiKey
        XCTAssertEqual(legacy, "legacy")
    }
}
