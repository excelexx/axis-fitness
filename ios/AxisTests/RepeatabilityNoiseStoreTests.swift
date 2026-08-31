import Foundation
import XCTest

@testable import Axis

/// Harvesting test-retest pairs into the vault.
///
/// Run against a real `AccountStore` rather than a fake, because every rule
/// worth checking here is about what survives a read-modify-write, and the one
/// that matters most — that an unasked-for rescan never becomes a pair — is a
/// rule about persisted state rather than about arithmetic.
///
/// Helpers are prefixed `Repeatability` per the naming rule in CLAUDE.md:
/// AxisTests is one compilation unit, so two files defining `makeProfile()` is
/// a hard error that blocks every suite in the target.
final class RepeatabilityNoiseStoreTests: XCTestCase {

    private var accountIDs: [String] = []
    private let epoch = Date(timeIntervalSince1970: 1_760_000_000)

    override func tearDown() {
        let accounts = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Accounts", isDirectory: true)
        for id in accountIDs {
            try? FileManager.default.removeItem(
                at: accounts.appendingPathComponent(AccountStore.accountKey(for: id)))
        }
        accountIDs = []
        super.tearDown()
    }

    private func repeatabilityStore() throws -> AccountStore {
        let id = "noise-\(UUID().uuidString)"
        accountIDs.append(id)
        return try AccountStore(accountID: id)
    }

    private func repeatabilityProfile(_ offset: Double, oiliness: Int = 60) -> SkinProfile {
        SkinProfile(
            code: "OSPW", primary: .oily, confidence: 0.8,
            severities: ["oiliness": oiliness, "redness": 30],
            features: [1, 2, 3],
            measuredAt: epoch.addingTimeInterval(offset))
    }

    /// Seed enough history that the policy's "never in the first few captures"
    /// rule is satisfied and asking is possible at all.
    private func repeatabilitySeed(
        _ vault: AccountStore, captures: Int = 8
    ) async throws {
        try await vault.updateData { data in
            data.skinProfiles = (0..<captures).map {
                repeatabilityProfile(Double($0) * 86_400)
            }
        }
    }

    // MARK: - The rule the whole file exists for

    /// An ordinary rescan is not a pair.
    ///
    /// This is the single most important assertion in the harvesting code. A
    /// person rescans immediately when they did not believe the first reading,
    /// which correlates with poor capture quality, which inflates apparent
    /// noise by an unknown factor. Harvesting those "free" pairs out of the
    /// timestamps would produce a number that is wrong in a direction nobody
    /// can bound, and it would be indistinguishable from a real one on screen.
    func testARescanNobodyAskedForIsNotAPair() async throws {
        let vault = try repeatabilityStore()
        try await repeatabilitySeed(vault)

        // Ten seconds after the last seeded reading — well inside the pair
        // window — with no outstanding ask. The offset has to land on the last
        // seeded capture, not past it: a "second capture" a day later is
        // rejected on the interval and would pass this test for the wrong
        // reason, proving nothing about the rule it is named for.
        let second = repeatabilityProfile(7 * 86_400 + 10)
        try await vault.updateData { $0.skinProfiles.append(second) }

        let pair = try await NoiseStore.recordSecondCapture(
            second, capturesAreClean: true, in: vault)
        XCTAssertNil(pair)
        let stored = try await NoiseStore.pairs(in: vault)
        XCTAssertTrue(stored.isEmpty)
    }

    func testACaptureTheAppAskedForIsAPair() async throws {
        let vault = try repeatabilityStore()
        try await repeatabilitySeed(vault)

        let decision = try await NoiseStore.considerAsking(
            firstCaptureIsUsable: true, now: epoch, roll: 0, in: vault)
        XCTAssertEqual(decision, .ask)

        let second = repeatabilityProfile(7 * 86_400 + 10, oiliness: 64)
        try await vault.updateData { $0.skinProfiles.append(second) }
        let pair = try await NoiseStore.recordSecondCapture(
            second, capturesAreClean: true, in: vault)

        let stored = try await NoiseStore.pairs(in: vault)
        XCTAssertEqual(stored.count, 1)
        XCTAssertEqual(pair?.first["oiliness"], 60)
        XCTAssertEqual(pair?.second["oiliness"], 64)
        XCTAssertTrue(pair?.bothCapturesClean == true)
    }

    /// The pending ask is cleared whether or not a pair was formed. Left set,
    /// it would silently capture the next ordinary scan — which is the same
    /// defect as the first test, arriving a day later.
    func testAPendingAskDoesNotSurviveIntoTheNextScan() async throws {
        let vault = try repeatabilityStore()
        try await repeatabilitySeed(vault)
        _ = try await NoiseStore.considerAsking(
            firstCaptureIsUsable: true, now: epoch, roll: 0, in: vault)

        // Too far apart to be simultaneous, so no pair — but the ask is spent.
        let late = repeatabilityProfile(20 * 86_400)
        try await vault.updateData { $0.skinProfiles.append(late) }
        // Hoisted: XCTAssert* take non-async autoclosures, and AccountStore
        // is an actor. See the trap recorded in CLAUDE.md.
        let noPair = try await NoiseStore.recordSecondCapture(
            late, capturesAreClean: true, in: vault)
        XCTAssertNil(noPair)
        let cleared = try await NoiseStore.state(in: vault).awaitingSecondCaptureSince
        XCTAssertNil(cleared)

        let next = repeatabilityProfile(20 * 86_400 + 10)
        try await vault.updateData { $0.skinProfiles.append(next) }
        let stillNoPair = try await NoiseStore.recordSecondCapture(
            next, capturesAreClean: true, in: vault)
        XCTAssertNil(stillNoPair)
        let none = try await NoiseStore.pairs(in: vault)
        XCTAssertTrue(none.isEmpty)
    }

    // MARK: - Policy

    func testOptingOutStopsEveryFutureAsk() async throws {
        let vault = try repeatabilityStore()
        try await repeatabilitySeed(vault)
        try await NoiseStore.optOut(in: vault)

        // roll 0 would otherwise always sample.
        let decision = try await NoiseStore.considerAsking(
            firstCaptureIsUsable: true, now: epoch, roll: 0, in: vault)
        XCTAssertEqual(decision, .skipOptedOut)
        let pending = try await NoiseStore.state(in: vault).awaitingSecondCaptureSince
        XCTAssertNil(pending)
    }

    func testAnUnusableFirstCaptureIsNotWorthTheFriction() async throws {
        let vault = try repeatabilityStore()
        try await repeatabilitySeed(vault)
        let decision = try await NoiseStore.considerAsking(
            firstCaptureIsUsable: false, now: epoch, roll: 0, in: vault)
        XCTAssertEqual(decision, .skipFirstCaptureUnusable)
    }

    func testSomeoneNewIsNeverAsked() async throws {
        let vault = try repeatabilityStore()
        try await repeatabilitySeed(vault, captures: 1)
        let decision = try await NoiseStore.considerAsking(
            firstCaptureIsUsable: true, now: epoch, roll: 0, in: vault)
        guard case .skipTooEarly = decision else {
            return XCTFail("expected skipTooEarly, got \(decision)")
        }
    }

    /// `decide` stops at the policy target, and the count it compares against
    /// must be pairs the estimator would actually use. Counting unusable ones
    /// would stop the asks early and leave the person short of the pairs they
    /// were asked for, with nothing saying so.
    func testTheTargetCountsOnlyPairsTheEstimatorWouldUse() {
        let unusable = PersonalNoise.Pair(
            firstAt: epoch, secondAt: epoch.addingTimeInterval(86_400),
            first: ["oiliness": 60], second: ["oiliness": 61],
            bothCapturesClean: true)
        let usable = PersonalNoise.Pair(
            firstAt: epoch, secondAt: epoch.addingTimeInterval(10),
            first: ["oiliness": 60], second: ["oiliness": 61],
            bothCapturesClean: true)
        XCTAssertEqual(NoiseStore.usablePairCount([unusable, usable]), 1)
    }

    // MARK: - Durability

    /// The pairs and the policy state that produced them travel together, and
    /// an estimate whose sampling provenance was lost is not interpretable.
    func testPairsAndTheirSamplingStateBothSurviveAnArchive() async throws {
        var data = AccountStoreData()
        data.noisePairs = [PersonalNoise.Pair(
            firstAt: epoch, secondAt: epoch.addingTimeInterval(10),
            first: ["oiliness": 60], second: ["oiliness": 61],
            bothCapturesClean: true)]
        data.noiseHarvest = NoiseHarvestState(lastAskedAt: epoch, optedOut: true)

        var archive = VaultArchive.Archive(exportedAt: epoch)
        archive.noisePairs = data.noisePairs
        archive.noiseHarvest = data.noiseHarvest
        archive.checksum = VaultArchive.checksum(of: archive)

        let parsed = try VaultArchive.parse(VaultArchive.encode(archive))
        XCTAssertEqual(parsed.noisePairs.count, 1)
        XCTAssertEqual(parsed.noiseHarvest?.optedOut, true)
        XCTAssertEqual(parsed.noiseHarvest?.lastAskedAt, epoch)
    }
}
