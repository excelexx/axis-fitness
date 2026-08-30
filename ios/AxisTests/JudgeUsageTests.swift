import Foundation
import XCTest

@testable import Axis

/// Reading what the provider says a request cost.
///
/// The reader is deliberately total: a provider that stops returning usage, or
/// returns it under a new name, must produce nil rather than throw. A
/// comparison failing because a calibration figure was missing would be trading
/// the feature for the measurement of the feature.
final class JudgeUsageReaderTests: XCTestCase {

    private func data(_ json: String) -> Data { Data(json.utf8) }

    // MARK: - Each provider's shape

    func testGeminiUsageIsRead() {
        let usage = JudgeUsageReader.read(
            data(
                """
                {"candidates":[],"usageMetadata":{"promptTokenCount":1362,\
                "candidatesTokenCount":88,"totalTokenCount":1450}}
                """),
            provider: .gemini
        )

        XCTAssertEqual(usage, ReportedUsage(inputTokens: 1362, outputTokens: 88))
    }

    func testOpenAIChatCompletionUsageIsRead() {
        let usage = JudgeUsageReader.read(
            data(#"{"usage":{"prompt_tokens":1100,"completion_tokens":64}}"#),
            provider: .openAI
        )

        XCTAssertEqual(usage, ReportedUsage(inputTokens: 1100, outputTokens: 64))
    }

    /// The responses API names them differently. Both are accepted rather than
    /// betting on which endpoint a future adapter uses.
    func testOpenAIResponsesApiNamesAreAlsoAccepted() {
        let usage = JudgeUsageReader.read(
            data(#"{"usage":{"input_tokens":1100,"output_tokens":64}}"#),
            provider: .openAI
        )

        XCTAssertEqual(usage, ReportedUsage(inputTokens: 1100, outputTokens: 64))
    }

    func testAnthropicUsageIsRead() {
        let usage = JudgeUsageReader.read(
            data(#"{"content":[],"usage":{"input_tokens":1580,"output_tokens":92}}"#),
            provider: .anthropic
        )

        XCTAssertEqual(usage, ReportedUsage(inputTokens: 1580, outputTokens: 92))
    }

    // MARK: - Absence is not failure

    func testAResponseWithNoUsageBlockReadsAsNil() {
        for provider in JudgeProvider.allCases {
            XCTAssertNil(
                JudgeUsageReader.read(data(#"{"candidates":[]}"#), provider: provider),
                "\(provider)")
        }
    }

    func testUnparseableBytesReadAsNilRatherThanThrowing() {
        for provider in JudgeProvider.allCases {
            XCTAssertNil(
                JudgeUsageReader.read(Data("not json at all".utf8), provider: provider),
                "\(provider)")
        }
    }

    /// Output missing is survivable — the input side is what the estimate
    /// predicts, and that is what is being scored.
    func testAMissingOutputCountDefaultsToZeroRatherThanDiscardingTheInput() {
        let usage = JudgeUsageReader.read(
            data(#"{"usageMetadata":{"promptTokenCount":900}}"#), provider: .gemini)

        XCTAssertEqual(usage, ReportedUsage(inputTokens: 900, outputTokens: 0))
    }

    /// Input missing is not: there is nothing to score.
    func testAMissingInputCountDiscardsTheObservation() {
        XCTAssertNil(
            JudgeUsageReader.read(
                data(#"{"usageMetadata":{"candidatesTokenCount":88}}"#), provider: .gemini))
    }

    /// A provider's response read as another provider's shape must not
    /// accidentally parse.
    func testEachProvidersShapeIsReadOnlyByThatProvider() {
        let gemini = data(#"{"usageMetadata":{"promptTokenCount":1362}}"#)

        XCTAssertNotNil(JudgeUsageReader.read(gemini, provider: .gemini))
        XCTAssertNil(JudgeUsageReader.read(gemini, provider: .openAI))
        XCTAssertNil(JudgeUsageReader.read(gemini, provider: .anthropic))
    }
}

/// Scoring the estimate against what actually happened.
final class JudgeUsageCalibrationTests: XCTestCase {

    private var suiteName: String!
    private var suite: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "judge-usage-\(UUID().uuidString)"
        suite = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        suite.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    private func monitor() -> JudgeUsageMonitor {
        JudgeUsageMonitor(defaults: suite)
    }

    private func observation(
        provider: JudgeProvider = .gemini,
        estimated: Int,
        reported: Int
    ) -> UsageObservation {
        UsageObservation(
            provider: provider,
            estimatedInput: estimated,
            reported: ReportedUsage(inputTokens: reported, outputTokens: 80)
        )
    }

    // MARK: - The error itself

    /// Positive means Axis over-predicted, which is the safe direction: nobody
    /// is harmed by a pleasant surprise.
    func testOverPredictingIsAPositiveError() {
        let over = observation(estimated: 1100, reported: 1000)
        XCTAssertEqual(over.relativeError ?? 0, 0.10, accuracy: 0.001)

        let under = observation(estimated: 900, reported: 1000)
        XCTAssertEqual(under.relativeError ?? 0, -0.10, accuracy: 0.001)
    }

    func testAZeroReportedCountHasNoDefinedError() {
        XCTAssertNil(observation(estimated: 1000, reported: 0).relativeError)
    }

    // MARK: - Recording

    func testObservationsAreBoundedAndPersisted() async {
        let first = monitor()
        for index in 0..<(JudgeUsageMonitor.capacity + 10) {
            await first.record(observation(estimated: 1000 + index, reported: 1000))
        }

        let reopened = monitor()
        let recent = await reopened.recent()
        XCTAssertEqual(recent.count, JudgeUsageMonitor.capacity)
    }

    /// A missing calibration figure is not a failure and must not become a
    /// zeroed observation, which would score the estimator against an input it
    /// never had.
    func testAResponseWithNoUsageRecordsNothing() async {
        let monitor = monitor()
        await monitor.record(
            responseBody: Data(#"{"candidates":[]}"#.utf8),
            provider: .gemini,
            estimatedInput: 1362
        )

        let calibration = await monitor.calibration()
        XCTAssertEqual(calibration.observations, 0)
    }

    func testAResponseWithUsageIsRecordedAgainstTheEstimate() async {
        let monitor = monitor()
        await monitor.record(
            responseBody: Data(
                #"{"usageMetadata":{"promptTokenCount":1300,"candidatesTokenCount":80}}"#
                    .utf8),
            provider: .gemini,
            estimatedInput: 1362
        )

        let calibration = await monitor.calibration()
        XCTAssertEqual(calibration.observations, 1)
        XCTAssertEqual(calibration.totalReportedTokens, 1380)
    }

    // MARK: - Scoping

    /// The three providers use completely different geometry, so an error in
    /// one pooled with two accurate ones reads as a small error everywhere
    /// rather than a large error in one place.
    func testCalibrationCanBeScopedToOneProvider() async {
        let monitor = monitor()
        for _ in 0..<5 {
            await monitor.record(
                observation(provider: .gemini, estimated: 1000, reported: 1000))
            await monitor.record(
                observation(provider: .anthropic, estimated: 2000, reported: 1000))
        }

        let pooled = await monitor.calibration()
        let anthropic = await monitor.calibration(provider: .anthropic)
        let gemini = await monitor.calibration(provider: .gemini)

        XCTAssertEqual(gemini.medianError ?? 1, 0, accuracy: 0.001)
        XCTAssertEqual(anthropic.medianError ?? 0, 1.0, accuracy: 0.001)
        XCTAssertEqual(
            pooled.medianError ?? -1, 0.5, accuracy: 0.001,
            "pooling hides which model is wrong, which is why scoping exists")
    }

    // MARK: - What it says

    func testASmallSampleIsNotScored() async {
        let monitor = monitor()
        await monitor.record(observation(estimated: 1200, reported: 1000))

        let calibration = await monitor.calibration()
        XCTAssertFalse(calibration.hasEnoughToJudge)
        XCTAssertNil(calibration.isAccurate)
        XCTAssertTrue(calibration.summary.contains("4 more"), calibration.summary)
    }

    func testAnAccurateEstimateSaysSoWithItsWorstCase() async {
        let monitor = monitor()
        for _ in 0..<6 {
            await monitor.record(observation(estimated: 1020, reported: 1000))
        }

        let calibration = await monitor.calibration()
        XCTAssertEqual(calibration.isAccurate, true)
        XCTAssertTrue(calibration.summary.contains("within 2%"), calibration.summary)
        XCTAssertTrue(
            calibration.summary.contains("worst case"),
            "a summary that reads well on average must not hide a bad case")
    }

    /// The assertion this whole file exists for: the calibration has to be able
    /// to say the estimate is wrong.
    func testAWrongEstimateIsReportedAsWrongAndInWhichDirection() async {
        let monitor = monitor()
        for _ in 0..<6 {
            await monitor.record(observation(estimated: 1500, reported: 1000))
        }

        let calibration = await monitor.calibration()
        XCTAssertEqual(calibration.isAccurate, false)
        XCTAssertTrue(calibration.summary.contains("50% over"), calibration.summary)
        XCTAssertTrue(calibration.summary.contains("overstated"), calibration.summary)
    }

    func testAnUnderEstimateSaysUnder() async {
        let monitor = monitor()
        for _ in 0..<6 {
            await monitor.record(observation(estimated: 700, reported: 1000))
        }

        let calibration = await monitor.calibration()
        XCTAssertTrue(calibration.summary.contains("under"), calibration.summary)
        XCTAssertTrue(calibration.summary.contains("understated"), calibration.summary)
    }

    func testAnEmptyRecordSaysNothingHasBeenChecked() async {
        let calibration = await monitor().calibration()

        XCTAssertEqual(calibration.observations, 0)
        XCTAssertTrue(
            calibration.summary.contains("has not been checked"), calibration.summary)
    }

    /// Median rather than mean, for the same reason the diagnostics screen uses
    /// one: a single pathological response should not define the summary
    /// forever.
    func testOnePathologicalResponseDoesNotDefineTheSummary() async {
        let monitor = monitor()
        for _ in 0..<6 {
            await monitor.record(observation(estimated: 1000, reported: 1000))
        }
        await monitor.record(observation(estimated: 50_000, reported: 1000))

        let calibration = await monitor.calibration()
        XCTAssertEqual(calibration.medianError ?? 1, 0, accuracy: 0.001)
        XCTAssertEqual(
            calibration.worstError ?? 0, 49, accuracy: 0.5,
            "but the outlier is still reported as the worst case")
    }
}
