import Foundation
import XCTest

@testable import Axis

/// Entering a rate, and the ways that can go wrong.
///
/// The parsing rules are the interesting part and they are all defensive in the
/// same direction: a number Axis cannot read must never become zero, because a
/// rate of zero reports every comparison as free — an underestimate presented
/// with the authority of a computed figure, which is the exact failure the cost
/// model exists to avoid.
final class JudgeRateEntryTests: XCTestCase {

    private var suiteName: String!
    private var suite: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "judge-rate-\(UUID().uuidString)"
        suite = UserDefaults(suiteName: suiteName)
        JudgeSettings.store = suite
    }

    override func tearDown() {
        JudgeSettings.store = .standard
        suite.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    // MARK: - Storage

    func testARateSurvivesBeingWrittenAndReadBack() {
        let entered = Date(timeIntervalSince1970: 1_780_000_000)
        let rate = JudgeCost.Rate(
            inputPerMillion: 0.075, outputPerMillion: 0.30, enteredAt: entered)

        JudgeCost.Rates.set(rate, for: .gemini)
        let read = JudgeCost.Rates.rate(for: .gemini)

        XCTAssertEqual(read?.inputPerMillion, 0.075)
        XCTAssertEqual(read?.outputPerMillion, 0.30)
        XCTAssertEqual(
            read?.enteredAt.timeIntervalSince1970 ?? 0,
            entered.timeIntervalSince1970,
            accuracy: 1,
            "the entry date is what makes staleness reportable")
    }

    func testRatesAreScopedPerProvider() {
        JudgeCost.Rates.set(
            .init(inputPerMillion: 1, outputPerMillion: 1, enteredAt: Date()), for: .gemini)

        XCTAssertNotNil(JudgeCost.Rates.rate(for: .gemini))
        XCTAssertNil(JudgeCost.Rates.rate(for: .openAI))
        XCTAssertNil(JudgeCost.Rates.rate(for: .anthropic))
        XCTAssertEqual(JudgeCost.Rates.configured, [.gemini])
    }

    func testClearingARemovesItRatherThanZeroingIt() {
        JudgeCost.Rates.set(
            .init(inputPerMillion: 1, outputPerMillion: 1, enteredAt: Date()), for: .gemini)
        JudgeCost.Rates.set(nil, for: .gemini)

        XCTAssertNil(
            JudgeCost.Rates.rate(for: .gemini),
            "a cleared rate must be absent, not zero — zero reports every call as free")
    }

    // MARK: - Staleness

    func testAFreshRateIsNotStale() {
        let rate = JudgeCost.Rate(
            inputPerMillion: 1, outputPerMillion: 1,
            enteredAt: Date(timeIntervalSinceNow: -30 * 86_400))

        XCTAssertFalse(rate.isStale())
    }

    func testARateOlderThanThreeMonthsIsStale() {
        let rate = JudgeCost.Rate(
            inputPerMillion: 1, outputPerMillion: 1,
            enteredAt: Date(timeIntervalSinceNow: -100 * 86_400))

        XCTAssertTrue(rate.isStale())
    }

    /// The boundary, asserted from both sides so the interval is a decision
    /// rather than an accident of arithmetic.
    func testStalenessTurnsOverAtTheStatedInterval() {
        let interval = JudgeCost.Rate.stalenessInterval
        let now = Date()

        let justInside = JudgeCost.Rate(
            inputPerMillion: 1, outputPerMillion: 1,
            enteredAt: now.addingTimeInterval(-interval + 60))
        let justOutside = JudgeCost.Rate(
            inputPerMillion: 1, outputPerMillion: 1,
            enteredAt: now.addingTimeInterval(-interval - 60))

        XCTAssertFalse(justInside.isStale(now: now))
        XCTAssertTrue(justOutside.isStale(now: now))
    }

    // MARK: - What the figure says about itself

    /// Every figure derived from an entered rate says where it came from. A
    /// number that looks computed but was typed is the one thing this whole
    /// area is trying not to produce.
    func testEveryMoneyFigureAttributesItselfToTheEnteredRate() throws {
        JudgeCost.Rates.set(
            .init(inputPerMillion: 0.10, outputPerMillion: 0.40, enteredAt: Date()),
            for: .gemini)

        let image = JudgeImagePipeline.Prepared(
            data: Data(), pixelWidth: 768, pixelHeight: 1024,
            originalByteCount: 0, originalPixelWidth: 768, originalPixelHeight: 1024,
            quality: 0.85)
        let pair = JudgeImagePipeline.PreparedPair(
            baseline: image, current: image, policy: .gemini)
        let request = CompareRequest(
            baselineJPEG: Data(), currentJPEG: Data(),
            target: "Left cheek", goal: .decrease, daysApart: 14)

        let projection = JudgeCost.project(
            JudgeCost.estimate(pair: pair, request: request, provider: .gemini),
            provider: .gemini
        )

        XCTAssertNotNil(projection.money)
        XCTAssertTrue(
            projection.summary.contains("the rate you entered"),
            projection.summary)
    }

    /// A zero rate is a legitimate thing to enter — a free tier is genuinely
    /// free — and is stored rather than treated as absent. The distinction that
    /// matters is between "you told me it is free" and "I do not know", and
    /// those must not collapse into each other.
    func testAnExplicitZeroIsStoredRatherThanTreatedAsUnset() {
        JudgeCost.Rates.set(
            .init(inputPerMillion: 0, outputPerMillion: 0, enteredAt: Date()), for: .gemini)

        let rate = JudgeCost.Rates.rate(for: .gemini)
        XCTAssertNotNil(rate, "\"you told me it is free\" is not the same as \"I do not know\"")
        XCTAssertEqual(rate?.cost(input: 1_000_000, output: 1_000_000), 0)
        XCTAssertTrue(JudgeCost.Rates.configured.contains(.gemini))
    }

    // MARK: - The screen

    func testTheScreenBuildsWithAndWithoutStoredRates() {
        XCTAssertNotNil(JudgeRateView().body)

        JudgeCost.Rates.set(
            .init(inputPerMillion: 1.5, outputPerMillion: 6, enteredAt: Date()), for: .openAI)

        XCTAssertNotNil(JudgeRateView().body)
    }
}
