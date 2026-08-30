import Foundation
import XCTest

@testable import Axis

/// The parts of the judge layer that are not a provider: reading an answer,
/// not paying for the same answer twice, and keeping the key somewhere better
/// than a JSON file.
final class JudgeCoreTests: XCTestCase {

    // MARK: - Reading an answer

    /// A model that returns 1.4 is not wrong enough to discard the answer, but
    /// it is wrong enough that a progress bar somewhere should never see it.
    func testConfidenceIsClampedIntoRange() throws {
        let high = try VerdictDecoder.decode(text: JudgeFixture.verdictJSON(confidence: 1.4))
        XCTAssertEqual(high.confidence, 1)

        let low = try VerdictDecoder.decode(text: JudgeFixture.verdictJSON(confidence: -0.3))
        XCTAssertEqual(low.confidence, 0)
    }

    /// The prompt says magnitude must be "none" when the direction is unchanged
    /// or unclear, but a model saying "slight" anyway must not produce a verdict
    /// claiming a small change it also says did not happen.
    func testMagnitudeIsDroppedForUnchangedAndUnclear() throws {
        for direction in ["unchanged", "unclear"] {
            let verdict = try VerdictDecoder.decode(
                text: JudgeFixture.verdictJSON(direction: direction, magnitude: "noticeable")
            )
            XCTAssertNil(verdict.magnitude, "\(direction) must carry no magnitude")
        }
    }

    func testAMissingMagnitudeOnARealDirectionFallsBackToSlight() throws {
        let json = """
        {"direction":"improved","confidence":0.6,"evidence":[],"confounds":[]}
        """
        XCTAssertEqual(try VerdictDecoder.decode(text: json).magnitude, .slight)
    }

    func testEvidenceAndConfoundsAreTruncatedToThree() throws {
        let verdict = try VerdictDecoder.decode(
            text: JudgeFixture.verdictJSON(
                evidence: ["a", "b", "c", "d", "e"],
                confounds: ["f", "g", "h", "i"]
            )
        )
        XCTAssertEqual(verdict.evidence, ["a", "b", "c"])
        XCTAssertEqual(verdict.confounds, ["f", "g", "h"])
    }

    func testAnUnknownDirectionIsRejectedRatherThanCoerced() {
        let json = JudgeFixture.verdictJSON(direction: "much_better")
        XCTAssertThrowsError(try VerdictDecoder.decode(text: json)) { error in
            guard case JudgeError.malformed(let message)? = error as? JudgeError else {
                return XCTFail("expected .malformed, got \(error)")
            }
            XCTAssertTrue(message.contains("much_better"))
        }
    }

    /// Providers fence JSON in markdown even when asked not to.
    func testAFencedCodeBlockIsUnwrapped() throws {
        let fenced = "```json\n\(JudgeFixture.verdictJSON())\n```"
        XCTAssertEqual(try VerdictDecoder.decode(text: fenced).direction, .improved)
    }

    func testAnEmptyResponseIsReportedRatherThanReturningADefault() {
        XCTAssertThrowsError(try VerdictDecoder.decode(text: "   "))
    }

    // MARK: - The prompt

    func testTheGoalChangesWhatImprovedMeans() {
        let increase = JudgePrompt.text(for: JudgeFixture.request(goal: .increase))
        let decrease = JudgePrompt.text(for: JudgeFixture.request(goal: .decrease))

        XCTAssertTrue(increase.contains("bigger or more pronounced"))
        XCTAssertTrue(decrease.contains("smaller or less pronounced"))
        XCTAssertNotEqual(increase, decrease)
    }

    /// An unspecified goal should omit the line, not send an empty one — the
    /// prompt is the instrument and a stray blank line is a change to it.
    func testAnUnspecifiedGoalOmitsTheGoalLineEntirely() {
        let text = JudgePrompt.text(for: JudgeFixture.request(goal: .unspecified))
        XCTAssertFalse(text.contains("The user wants"))
        XCTAssertFalse(text.contains("\n\n\n"))
    }

    func testTheIntervalIsStatedWhenKnownAndOmittedWhenNot() {
        XCTAssertTrue(
            JudgePrompt.text(for: JudgeFixture.request(daysApart: 30)).contains("about 30 days apart")
        )
        XCTAssertFalse(
            JudgePrompt.text(for: JudgeFixture.request(daysApart: nil)).contains("days apart")
        )
    }

    func testTheTargetIsNamedInTheInstruction() {
        let text = JudgePrompt.text(for: JudgeFixture.request(target: "left cheek redness"))
        XCTAssertTrue(text.contains("Judge ONLY this: left cheek redness."))
    }

    // MARK: - The cache key

    func testTheSamePairAndQuestionProduceTheSameKey() {
        let a = JudgeCache.key(request: JudgeFixture.request(), judgeId: "gemini:x")
        let b = JudgeCache.key(request: JudgeFixture.request(), judgeId: "gemini:x")
        XCTAssertEqual(a, b)
    }

    func testADifferentPhotoProducesADifferentKey() {
        let a = JudgeCache.key(request: JudgeFixture.request(), judgeId: "gemini:x")
        let b = JudgeCache.key(
            request: JudgeFixture.request(current: Data("other".utf8)),
            judgeId: "gemini:x"
        )
        XCTAssertNotEqual(a, b)
    }

    /// Swapping the two photographs asks a different question — which way did
    /// it move — so it must not hit the same entry.
    func testSwappingBaselineAndCurrentProducesADifferentKey() {
        let forward = JudgeCache.key(request: JudgeFixture.request(), judgeId: "gemini:x")
        let reversed = JudgeCache.key(
            request: JudgeFixture.request(
                baseline: JudgeFixture.currentJPEG,
                current: JudgeFixture.baselineJPEG
            ),
            judgeId: "gemini:x"
        )
        XCTAssertNotEqual(forward, reversed)
    }

    func testTheTargetGoalAndIntervalAllAffectTheKey() {
        let base = JudgeCache.key(request: JudgeFixture.request(), judgeId: "gemini:x")
        XCTAssertNotEqual(base, JudgeCache.key(request: JudgeFixture.request(target: "chin"), judgeId: "gemini:x"))
        XCTAssertNotEqual(base, JudgeCache.key(request: JudgeFixture.request(goal: .increase), judgeId: "gemini:x"))
        XCTAssertNotEqual(base, JudgeCache.key(request: JudgeFixture.request(daysApart: 99), judgeId: "gemini:x"))
    }

    /// Two models are two instruments. A cached answer from one must not be
    /// served as though the other had given it.
    func testADifferentJudgeProducesADifferentKey() {
        let gemini = JudgeCache.key(request: JudgeFixture.request(), judgeId: "gemini:x")
        let openAI = JudgeCache.key(request: JudgeFixture.request(), judgeId: "openai:y")
        XCTAssertNotEqual(gemini, openAI)
    }

    /// The same reason the reference epochs exist in Template.swift: a verdict
    /// measured under a different prompt is a different measurement.
    func testADifferentPromptVersionProducesADifferentKey() {
        let v1 = JudgeCache.key(request: JudgeFixture.request(), judgeId: "gemini:x", promptVersion: 1)
        let v2 = JudgeCache.key(request: JudgeFixture.request(), judgeId: "gemini:x", promptVersion: 2)
        XCTAssertNotEqual(v1, v2)
    }

    // MARK: - The cache

    func testAStoredVerdictIsReturnedAndAnUnknownKeyIsNot() async {
        let cache = JudgeCache(accountID: "cache-test-\(UUID().uuidString)")
        let key = JudgeCache.key(request: JudgeFixture.request(), judgeId: "gemini:x")
        let verdict = Verdict(
            direction: .improved,
            magnitude: .noticeable,
            confidence: 0.8,
            evidence: ["clearer"],
            confounds: []
        )

        await cache.store(verdict, judgeId: "gemini:x", for: key)

        let hit = await cache.verdict(for: key)
        XCTAssertEqual(hit, verdict)
        let miss = await cache.verdict(for: "not-a-key")
        XCTAssertNil(miss)

        await cache.clear()
    }

    func testTheCacheEvictsOldestFirstOnceOverCapacity() async {
        let cache = JudgeCache(accountID: "evict-test-\(UUID().uuidString)", capacity: 3)
        let verdict = Verdict(
            direction: .unchanged, magnitude: nil, confidence: 0.5, evidence: [], confounds: []
        )

        for index in 0..<5 {
            await cache.store(verdict, judgeId: "gemini:x", for: "key-\(index)")
        }

        let count = await cache.count()
        XCTAssertEqual(count, 3)
        let evicted = await cache.verdict(for: "key-0")
        XCTAssertNil(evicted, "the oldest entry should have been evicted")
        let kept = await cache.verdict(for: "key-4")
        XCTAssertNotNil(kept, "the newest entry should survive")

        await cache.clear()
    }

    func testClearingEmptiesTheCache() async {
        let cache = JudgeCache(accountID: "clear-test-\(UUID().uuidString)")
        let verdict = Verdict(
            direction: .worse, magnitude: .slight, confidence: 0.4, evidence: [], confounds: []
        )
        await cache.store(verdict, judgeId: "gemini:x", for: "key")

        await cache.clear()

        let count = await cache.count()
        XCTAssertEqual(count, 0)
    }

    // MARK: - Credentials

    func testAKeyRoundTripsThroughTheKeychain() {
        let account = "keychain-test-\(UUID().uuidString)"
        defer { JudgeCredentials.removeAll(accountID: account) }

        XCTAssertTrue(JudgeCredentials.save("secret-value", for: .gemini, accountID: account))
        XCTAssertEqual(JudgeCredentials.key(for: .gemini, accountID: account), "secret-value")
    }

    /// SecItemAdd on an existing item returns errSecDuplicateItem rather than
    /// replacing it, so a save that only added would silently keep the old key.
    func testSavingTwiceReplacesRatherThanKeepingTheFirstKey() {
        let account = "keychain-replace-\(UUID().uuidString)"
        defer { JudgeCredentials.removeAll(accountID: account) }

        JudgeCredentials.save("first", for: .gemini, accountID: account)
        JudgeCredentials.save("second", for: .gemini, accountID: account)

        XCTAssertEqual(JudgeCredentials.key(for: .gemini, accountID: account), "second")
    }

    /// A development account and a real account are different accountIDs. A key
    /// from one must not be visible to the other.
    func testKeysAreScopedPerAccount() {
        let first = "scope-a-\(UUID().uuidString)"
        let second = "scope-b-\(UUID().uuidString)"
        defer {
            JudgeCredentials.removeAll(accountID: first)
            JudgeCredentials.removeAll(accountID: second)
        }

        JudgeCredentials.save("first-key", for: .gemini, accountID: first)

        XCTAssertEqual(JudgeCredentials.key(for: .gemini, accountID: first), "first-key")
        XCTAssertNil(JudgeCredentials.key(for: .gemini, accountID: second))
    }

    func testKeysAreScopedPerProvider() {
        let account = "provider-scope-\(UUID().uuidString)"
        defer { JudgeCredentials.removeAll(accountID: account) }

        JudgeCredentials.save("gemini-key", for: .gemini, accountID: account)
        JudgeCredentials.save("openai-key", for: .openAI, accountID: account)

        XCTAssertEqual(JudgeCredentials.key(for: .gemini, accountID: account), "gemini-key")
        XCTAssertEqual(JudgeCredentials.key(for: .openAI, accountID: account), "openai-key")
        XCTAssertNil(JudgeCredentials.key(for: .anthropic, accountID: account))
    }

    func testSavingAnEmptyStringRemovesTheKey() {
        let account = "empty-save-\(UUID().uuidString)"
        defer { JudgeCredentials.removeAll(accountID: account) }

        JudgeCredentials.save("something", for: .gemini, accountID: account)
        JudgeCredentials.save("   ", for: .gemini, accountID: account)

        XCTAssertNil(JudgeCredentials.key(for: .gemini, accountID: account))
    }

    /// Deleting an account must not leave the key behind — the Keychain
    /// outlives the account directory.
    func testRemoveAllClearsEveryProviderForThatAccount() {
        let account = "remove-all-\(UUID().uuidString)"
        for provider in JudgeProvider.allCases {
            JudgeCredentials.save("key", for: provider, accountID: account)
        }
        XCTAssertEqual(JudgeCredentials.configuredProviders(accountID: account).count, 3)

        JudgeCredentials.removeAll(accountID: account)

        XCTAssertTrue(JudgeCredentials.configuredProviders(accountID: account).isEmpty)
    }

    // MARK: - The provider catalogue

    func testEveryProviderHasExactlyOneDefaultModel() {
        for provider in JudgeProvider.allCases {
            let defaults = provider.models.filter(\.isDefault)
            XCTAssertEqual(defaults.count, 1, "\(provider.rawValue) needs exactly one default")
        }
    }

    func testModelIdentifiersAreUniqueAndResolvable() {
        let ids = JudgeModel.catalogue.map(\.id)
        XCTAssertEqual(Set(ids).count, ids.count, "model ids must be unique")
        for id in ids {
            XCTAssertNotNil(JudgeModel.named(id))
        }
    }

    func testTheMeasuredGeminiModelRemainsTheOverallDefault() {
        XCTAssertEqual(
            JudgeProvider.gemini.defaultModel.identifier,
            "gemini-3.5-flash-lite",
            "changing this discards the bake-off in brownfield/"
        )
    }

    // MARK: - The offline judge

    #if AXIS_MOCK_AUTH
    /// The cache assumes a judge is deterministic. The scripted one has to be
    /// too, or a cache hit would contradict a fresh answer.
    func testTheScriptedJudgeIsDeterministicForAPair() async throws {
        let judge = ScriptedJudge(behaviour: .derived, latency: .zero)
        let first = try await judge.compare(JudgeFixture.request())
        let second = try await judge.compare(JudgeFixture.request())
        XCTAssertEqual(first, second)
    }

    func testTheScriptedJudgeGivesDifferentPairsDifferentAnswers() async throws {
        let judge = ScriptedJudge(behaviour: .derived, latency: .zero)
        var seen: Set<Direction> = []
        for index in 0..<40 {
            let verdict = try await judge.compare(
                JudgeFixture.request(current: Data("image-\(index)".utf8))
            )
            seen.insert(verdict.direction)
        }
        XCTAssertGreaterThan(seen.count, 1, "a fixed reply would never show the other renderings")
    }

    func testTheScriptedJudgeNeverClaimsMagnitudeOnAnUnchangedVerdict() async throws {
        let judge = ScriptedJudge(behaviour: .derived, latency: .zero)
        for index in 0..<60 {
            let verdict = try await judge.compare(
                JudgeFixture.request(current: Data("sample-\(index)".utf8))
            )
            if verdict.direction == .unchanged || verdict.direction == .unclear {
                XCTAssertNil(verdict.magnitude)
            } else {
                XCTAssertNotNil(verdict.magnitude)
            }
            XCTAssertTrue((0...1).contains(verdict.confidence))
            XCTAssertLessThanOrEqual(verdict.evidence.count, 3)
            XCTAssertLessThanOrEqual(verdict.confounds.count, 3)
        }
    }

    func testTheScriptedJudgeCanForceEachFailureBranch() async {
        let cases: [(ScriptedJudge.Behaviour, String)] = [
            (.refused, "refused"), (.busy, "busy"), (.malformed, "malformed"), (.offline, "network"),
        ]
        for (behaviour, label) in cases {
            let judge = ScriptedJudge(behaviour: behaviour, latency: .zero)
            do {
                _ = try await judge.compare(JudgeFixture.request())
                XCTFail("\(label) should have thrown")
            } catch is JudgeError {
                // expected
            } catch {
                XCTFail("expected JudgeError for \(label), got \(error)")
            }
        }
    }
    #endif
}
