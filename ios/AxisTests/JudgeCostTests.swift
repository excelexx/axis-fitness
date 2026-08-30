import Foundation
import XCTest

@testable import Axis

/// Estimating what a comparison costs.
///
/// The property under test throughout is honesty rather than precision. A token
/// count is a property of the request and can be computed; a price is a
/// property of somebody's billing account and cannot. The tests that matter
/// most here are the ones asserting that Axis declines to produce a number it
/// does not have.
final class JudgeCostTests: XCTestCase {

    private var suiteName: String!
    private var suite: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "judge-cost-\(UUID().uuidString)"
        suite = UserDefaults(suiteName: suiteName)
        JudgeSettings.store = suite
    }

    override func tearDown() {
        JudgeSettings.store = .standard
        suite.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    private var request: CompareRequest {
        CompareRequest(
            baselineJPEG: Data(),
            currentJPEG: Data(),
            target: "Left cheek",
            goal: .decrease,
            daysApart: 21
        )
    }

    private func pair(width: Int, height: Int) -> JudgeImagePipeline.PreparedPair {
        let image = JudgeImagePipeline.Prepared(
            data: Data(repeating: 0, count: 400_000),
            pixelWidth: width,
            pixelHeight: height,
            originalByteCount: 400_000,
            originalPixelWidth: width,
            originalPixelHeight: height,
            quality: 0.85
        )
        return JudgeImagePipeline.PreparedPair(
            baseline: image, current: image, policy: .gemini)
    }

    // MARK: - Gemini tiling

    func testASmallImageIsOneGeminiTile() {
        XCTAssertEqual(JudgeCost.geminiImageTokens(width: 400, height: 500), 258)
        XCTAssertEqual(JudgeCost.geminiImageTokens(width: 768, height: 768), 258)
    }

    func testALargerImageIsChargedPerTile() {
        // 1024×768 is two tiles across, one down.
        XCTAssertEqual(JudgeCost.geminiImageTokens(width: 1024, height: 768), 2 * 258)
        // 1024×1024 is two by two.
        XCTAssertEqual(JudgeCost.geminiImageTokens(width: 1024, height: 1024), 4 * 258)
    }

    // MARK: - Anthropic area

    func testAnthropicScalesWithArea() {
        let small = JudgeCost.anthropicImageTokens(width: 500, height: 500)
        let large = JudgeCost.anthropicImageTokens(width: 1000, height: 1000)

        XCTAssertEqual(small, Int((500.0 * 500 / 750).rounded()))
        XCTAssertEqual(
            Double(large) / Double(small), 4, accuracy: 0.05,
            "twice the edge is four times the area")
    }

    /// The long edge is capped before the area is computed, so an enormous
    /// image does not produce an enormous estimate.
    func testAnthropicCapsTheLongEdgeBeforeMeasuringArea() {
        let atCap = JudgeCost.anthropicImageTokens(width: 1568, height: 1176)
        let wayOver = JudgeCost.anthropicImageTokens(width: 4032, height: 3024)

        XCTAssertEqual(Double(wayOver), Double(atCap), accuracy: Double(atCap) * 0.02)
    }

    // MARK: - OpenAI tiles

    func testOpenAIChargesABasePlusTiles() {
        // 512×512 is exactly one tile.
        XCTAssertEqual(JudgeCost.openAIImageTokens(width: 512, height: 512), 85 + 170)
        // 1024×512 is two.
        XCTAssertEqual(JudgeCost.openAIImageTokens(width: 1024, height: 512), 85 + 2 * 170)
    }

    func testOpenAIFitsTheShortSideBeforeTiling() {
        // A 4032-long-edge portrait is fitted to 2048, then its short side to
        // 768 — so it can never be charged as though it were 4032 tall.
        let huge = JudgeCost.openAIImageTokens(width: 3024, height: 4032)
        let bound = 85 + 2 * 3 * 170

        XCTAssertLessThanOrEqual(huge, bound, "the fit must bound the tile count")
    }

    // MARK: - Estimating a whole request

    /// Estimating from the capture rather than the prepared pair would overstate
    /// the cost by an order of magnitude — the same failure this file exists to
    /// avoid, pointed the other way.
    func testTheEstimateUsesThePreparedDimensions() {
        let prepared = pair(width: 768, height: 1024)
        let estimate = JudgeCost.estimate(
            pair: prepared, request: request, provider: .gemini)

        XCTAssertEqual(estimate.imageCount, 2)
        XCTAssertEqual(estimate.imageTokens, 2 * JudgeCost.geminiImageTokens(width: 768, height: 1024))
        XCTAssertGreaterThan(estimate.promptTokens, 0)
        XCTAssertEqual(estimate.totalTokens, estimate.imageTokens + estimate.promptTokens)
    }

    func testTheMethodNamesTheProvidersOwnGeometry() {
        let prepared = pair(width: 768, height: 1024)

        XCTAssertTrue(
            JudgeCost.estimate(pair: prepared, request: request, provider: .gemini)
                .method.contains("768×768"))
        XCTAssertTrue(
            JudgeCost.estimate(pair: prepared, request: request, provider: .openAI)
                .method.contains("512×512"))
        XCTAssertTrue(
            JudgeCost.estimate(pair: prepared, request: request, provider: .anthropic)
                .method.contains("750"))
    }

    func testThePromptIsMeasuredFromTheRealPrompt() {
        let tokens = JudgeCost.promptTokens(for: request)
        let text = JudgePrompt.text(for: request)

        XCTAssertEqual(tokens, Int((Double(text.count) / 4).rounded(.up)))
        XCTAssertGreaterThan(tokens, 20, "the real prompt is not two words")
    }

    // MARK: - Declining to invent money

    /// The assertion this file is really about.
    func testWithNoRateThereIsNoMoneyFigureAtAll() {
        let estimate = JudgeCost.estimate(
            pair: pair(width: 768, height: 1024), request: request, provider: .gemini)
        let projection = JudgeCost.project(estimate, provider: .gemini)

        XCTAssertNil(projection.money)
        XCTAssertGreaterThan(projection.tokens, 0)
        XCTAssertTrue(
            projection.summary.contains("does not know what your key is billed at"),
            projection.summary)
        XCTAssertFalse(
            projection.summary.contains("$"),
            "a token count must never be dressed up as a cost")
    }

    /// The failure this nearly shipped with.
    ///
    /// At a tenth of a dollar per million tokens, one comparison is worth about
    /// fourteen hundredths of a cent — which a currency formatter renders as
    /// "$0.00". A person reading that concludes the feature is free. The
    /// misleading underestimate arrives through the formatter rather than
    /// through a price table, and it is no less misleading for that.
    func testACostBelowOneCentIsQuotedPerBatchRatherThanAsZero() {
        JudgeCost.Rates.set(
            .init(inputPerMillion: 0.10, outputPerMillion: 0.40, enteredAt: Date()),
            for: .gemini)

        let estimate = JudgeCost.estimate(
            pair: pair(width: 768, height: 1024), request: request, provider: .gemini)
        let projection = JudgeCost.project(estimate, provider: .gemini)

        XCTAssertTrue(projection.isSubCent, "this rate really is sub-cent per comparison")
        XCTAssertFalse(
            projection.summary.contains("$0.00"),
            "a real cost rendered as zero reads as free: \(projection.summary)")
        XCTAssertTrue(
            projection.summary.contains("per \(JudgeCost.Projection.batchSize) comparisons"),
            projection.summary)
    }

    /// And the other side: a cost the formatter can express is quoted directly,
    /// not padded into a batch nobody asked about.
    func testACostAboveOneCentIsQuotedPerComparison() {
        JudgeCost.Rates.set(
            .init(inputPerMillion: 50, outputPerMillion: 200, enteredAt: Date()),
            for: .gemini)

        let estimate = JudgeCost.estimate(
            pair: pair(width: 768, height: 1024), request: request, provider: .gemini)
        let projection = JudgeCost.project(estimate, provider: .gemini)

        XCTAssertFalse(projection.isSubCent)
        XCTAssertFalse(
            projection.summary.contains("comparisons"),
            projection.summary)
        XCTAssertTrue(projection.summary.contains("per comparison"), projection.summary)
    }

    /// An entered zero is genuinely free and stays zero. "You told me it costs
    /// nothing" is not the same as "this is too small to show".
    func testAnExplicitlyFreeRateIsNotDressedUpAsABatch() {
        JudgeCost.Rates.set(
            .init(inputPerMillion: 0, outputPerMillion: 0, enteredAt: Date()), for: .gemini)

        let estimate = JudgeCost.estimate(
            pair: pair(width: 768, height: 1024), request: request, provider: .gemini)
        let projection = JudgeCost.project(estimate, provider: .gemini)

        XCTAssertEqual(projection.money, 0)
        XCTAssertFalse(projection.isSubCent)
    }

    func testARateTheyEnteredProducesAFigureAttributedToThem() {
        JudgeCost.Rates.set(
            .init(inputPerMillion: 0.10, outputPerMillion: 0.40, enteredAt: Date()),
            for: .gemini
        )

        let estimate = JudgeCost.estimate(
            pair: pair(width: 768, height: 1024), request: request, provider: .gemini)
        let projection = JudgeCost.project(estimate, provider: .gemini)

        let money = try? XCTUnwrap(projection.money)
        XCTAssertGreaterThan(money ?? 0, 0)
        XCTAssertTrue(
            projection.summary.contains("the rate you entered"),
            projection.summary)
    }

    func testAnOldRateIsShownAsOldRatherThanAsCurrent() {
        JudgeCost.Rates.set(
            .init(
                inputPerMillion: 0.10,
                outputPerMillion: 0.40,
                enteredAt: Date(timeIntervalSinceNow: -120 * 86_400)
            ),
            for: .gemini
        )

        let estimate = JudgeCost.estimate(
            pair: pair(width: 768, height: 1024), request: request, provider: .gemini)
        let projection = JudgeCost.project(estimate, provider: .gemini)

        XCTAssertTrue(projection.rateIsStale)
        XCTAssertTrue(
            projection.summary.contains("more than three months old"), projection.summary)
    }

    func testTheArithmeticIsPerMillionTokens() {
        let rate = JudgeCost.Rate(
            inputPerMillion: 1.0, outputPerMillion: 2.0, enteredAt: Date())

        XCTAssertEqual(
            rate.cost(input: 1_000_000, output: 0), 1.0, accuracy: 0.0001)
        XCTAssertEqual(
            rate.cost(input: 0, output: 1_000_000), 2.0, accuracy: 0.0001)
        XCTAssertEqual(
            rate.cost(input: 500_000, output: 500_000), 1.5, accuracy: 0.0001)
    }

    func testARateRoundTripsAndCanBeCleared() {
        let rate = JudgeCost.Rate(
            inputPerMillion: 3.0, outputPerMillion: 15.0, enteredAt: Date())
        JudgeCost.Rates.set(rate, for: .anthropic)

        XCTAssertEqual(JudgeCost.Rates.rate(for: .anthropic), rate)
        XCTAssertEqual(JudgeCost.Rates.configured, [.anthropic])

        JudgeCost.Rates.set(nil, for: .anthropic)
        XCTAssertNil(JudgeCost.Rates.rate(for: .anthropic))
        XCTAssertTrue(JudgeCost.Rates.configured.isEmpty)
    }

    // MARK: - A panel

    /// Three members at three price points is not three times one price, and
    /// presenting it that way is exactly the arithmetic error a panel makes
    /// easy to commit.
    func testAPanelIsSummedAcrossItsMembersRatherThanMultiplied() {
        JudgeCost.Rates.set(
            .init(inputPerMillion: 1.0, outputPerMillion: 1.0, enteredAt: Date()),
            for: .gemini)
        JudgeCost.Rates.set(
            .init(inputPerMillion: 10.0, outputPerMillion: 10.0, enteredAt: Date()),
            for: .anthropic)

        let prepared = pair(width: 768, height: 1024)
        let models = [
            JudgeProvider.gemini.defaultModel,
            JudgeProvider.anthropic.defaultModel,
        ]

        let panel = JudgeCost.project(panel: models, pair: prepared, request: request)
        let geminiOnly = JudgeCost.project(
            JudgeCost.estimate(pair: prepared, request: request, provider: .gemini),
            provider: .gemini
        )

        let panelMoney = try? XCTUnwrap(panel.money)
        let soloMoney = try? XCTUnwrap(geminiOnly.money)
        XCTAssertGreaterThan(
            panelMoney ?? 0, (soloMoney ?? 0) * 2,
            "the expensive member should dominate, not be averaged away")
    }

    /// A figure covering one third of the spend would read as the whole of it.
    func testAPartialSetOfRatesProducesNoMoneyFigure() {
        JudgeCost.Rates.set(
            .init(inputPerMillion: 1.0, outputPerMillion: 1.0, enteredAt: Date()),
            for: .gemini)

        let panel = JudgeCost.project(
            panel: [
                JudgeProvider.gemini.defaultModel,
                JudgeProvider.anthropic.defaultModel,
            ],
            pair: pair(width: 768, height: 1024),
            request: request
        )

        XCTAssertNil(
            panel.money,
            "one of two rates known is not a total, and a partial total reads as a whole one")
        XCTAssertGreaterThan(panel.tokens, 0, "the token count is still honest")
    }

    func testAPanelsTokenCountIsTheSumOfItsMembers() {
        let prepared = pair(width: 768, height: 1024)
        let models = [
            JudgeProvider.gemini.defaultModel,
            JudgeProvider.openAI.defaultModel,
        ]

        let panel = JudgeCost.project(panel: models, pair: prepared, request: request)
        let expected = models.reduce(0) { total, model in
            total
                + JudgeCost.estimate(
                    pair: prepared, request: request, provider: model.provider
                ).totalTokens
        }

        XCTAssertEqual(panel.tokens, expected)
    }

    /// Output is bounded by the schema, not estimated. The response has five
    /// fields and no room for prose.
    func testOutputIsAStatedBoundRatherThanAGuess() {
        XCTAssertGreaterThan(JudgeCost.boundedOutputTokens, 0)
        XCTAssertLessThan(
            JudgeCost.boundedOutputTokens, 1000,
            "a schema with five fields cannot produce a thousand tokens")
    }
}
