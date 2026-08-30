import Foundation
import XCTest

@testable import Axis

/// Preserving what a comparison found.
///
/// The failure this exists to prevent is documented rather than hypothetical:
/// the original default-model bake-off was run, a conclusion was drawn, and the
/// sample and numbers exist nowhere. The evaluation screen reproduced that in
/// miniature until this was added.
final class JudgeRunLogTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() {
        super.setUp()
        suiteName = "judge-runs-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    private func answer(
        _ judgeId: String,
        _ direction: Direction?,
        confidence: Double = 0.8,
        duration: TimeInterval = 1.0,
        failure: String? = nil
    ) -> JudgeRun.Answer {
        JudgeRun.Answer(
            judgeId: judgeId,
            direction: direction,
            magnitude: direction == .improved ? .slight : nil,
            confidence: direction == nil ? nil : confidence,
            failure: failure,
            duration: duration
        )
    }

    private func run(
        _ answers: [JudgeRun.Answer],
        promptVersion: Int = JudgePrompt.version,
        fingerprint: String = "fp-1"
    ) -> JudgeRun {
        JudgeRun(
            target: "skin texture",
            goal: .decrease,
            daysApart: 14,
            promptVersion: promptVersion,
            answers: answers,
            pairFingerprint: fingerprint
        )
    }

    // MARK: - One run's shape

    func testUnanimityRequiresMoreThanOneAnswer() {
        let single = run([answer("a", .improved)])
        XCTAssertFalse(single.unanimous, "one answer is not a consensus")

        let agreeing = run([answer("a", .improved), answer("b", .improved)])
        XCTAssertTrue(agreeing.unanimous)
    }

    /// A failed model is not a dissenting model — the same rule as
    /// `JudgeEvaluation`.
    func testAFailedAnswerIsExcludedFromAgreement() {
        let mixed = run([
            answer("a", .improved),
            answer("b", .improved),
            answer("c", nil, failure: "rate limited"),
        ])

        XCTAssertTrue(mixed.unanimous)
        XCTAssertEqual(mixed.answered.count, 2)
        XCTAssertEqual(mixed.answers.count, 3, "the failure is still recorded")
    }

    func testAMajorityIsReportedAndATieIsNot() {
        let majority = run([
            answer("a", .improved), answer("b", .improved), answer("c", .worse),
        ])
        XCTAssertEqual(majority.majority, .improved)

        let tie = run([answer("a", .improved), answer("b", .worse)])
        XCTAssertNil(tie.majority, "a tie must not be rounded to a winner")
    }

    func testTheSummaryNeverReadsAsEmpty() {
        let cases = [
            run([]),
            run([answer("a", nil, failure: "x")]),
            run([answer("a", .improved)]),
            run([answer("a", .improved), answer("b", .improved)]),
            run([answer("a", .improved), answer("b", .worse)]),
        ]
        for run in cases {
            XCTAssertFalse(run.summary.isEmpty)
        }
    }

    // MARK: - The fingerprint

    /// This is what makes a cross-session determinism check possible: the same
    /// pair is recognisable later without the images being stored.
    func testTheSamePairFingerprintsIdentically() {
        let a = SyntheticSubject.jpeg(.init(seed: 1))
        let b = SyntheticSubject.jpeg(.init(seed: 2))

        XCTAssertEqual(
            JudgeRun.fingerprint(baseline: a, current: b),
            JudgeRun.fingerprint(baseline: a, current: b)
        )
    }

    func testDifferentPairsFingerprintDifferently() {
        let a = SyntheticSubject.jpeg(.init(seed: 1))
        let b = SyntheticSubject.jpeg(.init(seed: 2))
        let c = SyntheticSubject.jpeg(.init(seed: 3))

        XCTAssertNotEqual(
            JudgeRun.fingerprint(baseline: a, current: b),
            JudgeRun.fingerprint(baseline: a, current: c)
        )
    }

    /// Swapping the order asks a different question, so it must not match.
    func testASwappedPairFingerprintsDifferently() {
        let a = SyntheticSubject.jpeg(.init(seed: 1))
        let b = SyntheticSubject.jpeg(.init(seed: 2))

        XCTAssertNotEqual(
            JudgeRun.fingerprint(baseline: a, current: b),
            JudgeRun.fingerprint(baseline: b, current: a)
        )
    }

    /// The images must not be recoverable from what is stored.
    func testARecordedRunCarriesNoImageData() throws {
        let stored = run([answer("a", .improved)])
        let json = try JSONEncoder().encode(stored)
        let text = try XCTUnwrap(String(data: json, encoding: .utf8))

        XCTAssertFalse(text.contains("base64"))
        XCTAssertLessThan(text.count, 800, "a run this large is carrying something it should not")
    }

    // MARK: - Storage

    func testRunsSurviveANewLog() async {
        let account = "runs-\(UUID().uuidString)"
        let first = JudgeRunLog(accountID: account, defaults: defaults)
        await first.record(run([answer("a", .improved)]))

        let reopened = JudgeRunLog(accountID: account, defaults: defaults)
        let all = await reopened.all()
        XCTAssertEqual(all.count, 1)
    }

    func testTheLogIsBounded() async {
        let log = JudgeRunLog(accountID: "bounded", defaults: defaults)
        for _ in 0..<(JudgeRunLog.capacity + 12) {
            await log.record(run([answer("a", .improved)]))
        }

        let all = await log.all()
        XCTAssertEqual(all.count, JudgeRunLog.capacity)
    }

    func testRunsAreNewestFirst() async {
        let log = JudgeRunLog(accountID: "ordering", defaults: defaults)
        let older = run([answer("a", .improved)], fingerprint: "old")
        let newer = run([answer("a", .worse)], fingerprint: "new")

        await log.record(older)
        await log.record(newer)

        let all = await log.all()
        XCTAssertEqual(all.first?.pairFingerprint, "new")
    }

    func testRunsAreFoundByFingerprint() async {
        let log = JudgeRunLog(accountID: "matching", defaults: defaults)
        await log.record(run([answer("a", .improved)], fingerprint: "same"))
        await log.record(run([answer("a", .unchanged)], fingerprint: "same"))
        await log.record(run([answer("a", .worse)], fingerprint: "other"))

        let matches = await log.runs(matching: "same")
        XCTAssertEqual(matches.count, 2)
    }

    func testAReadingCanBeAttachedAfterTheFact() async {
        let log = JudgeRunLog(accountID: "reading", defaults: defaults)
        let recorded = run([answer("a", .improved)])
        await log.record(recorded)

        await log.setReading(.unchanged, for: recorded.id)

        let all = await log.all()
        XCTAssertEqual(all.first?.operatorReading, .unchanged)
    }

    func testAttachingAReadingToAnUnknownRunIsHarmless() async {
        let log = JudgeRunLog(accountID: "unknown", defaults: defaults)
        await log.record(run([answer("a", .improved)]))

        await log.setReading(.worse, for: UUID())

        let all = await log.all()
        XCTAssertNil(all.first?.operatorReading)
    }

    func testClearingEmptiesTheLog() async {
        let log = JudgeRunLog(accountID: "clearing", defaults: defaults)
        await log.record(run([answer("a", .improved)]))

        await log.clear()

        let all = await log.all()
        XCTAssertTrue(all.isEmpty)
    }

    // MARK: - The summary

    func testAnEmptyLogReportsNothing() async {
        let log = JudgeRunLog(accountID: "empty", defaults: defaults)
        let summary = await log.summary()

        XCTAssertEqual(summary.runs, 0)
        XCTAssertNil(summary.agreementRate)
        XCTAssertEqual(summary.headline, "No comparisons recorded yet.")
    }

    /// The same threshold and the same reasoning as `JudgeAgreementReport`: a
    /// rate over three comparisons is noise.
    func testASmallSampleReportsNoRate() async {
        let log = JudgeRunLog(accountID: "small", defaults: defaults)
        for _ in 0..<3 {
            await log.record(run([answer("a", .improved), answer("b", .improved)]))
        }

        let summary = await log.summary()
        XCTAssertFalse(summary.isReportable)
        XCTAssertTrue(summary.headline.contains("before an agreement rate means anything"))
    }

    func testASufficientSampleReportsAnAgreementRate() async {
        let log = JudgeRunLog(accountID: "sufficient", defaults: defaults)
        for _ in 0..<8 {
            await log.record(run([answer("a", .improved), answer("b", .improved)]))
        }
        for _ in 0..<2 {
            await log.record(run([answer("a", .improved), answer("b", .worse)]))
        }

        let summary = await log.summary()
        XCTAssertTrue(summary.isReportable)
        XCTAssertEqual(summary.unanimous, 8)
        XCTAssertEqual(summary.split, 2)
        XCTAssertEqual(summary.agreementRate ?? 0, 0.8, accuracy: 0.0001)
    }

    /// Single-model runs cannot agree or disagree, so they must not enter the
    /// denominator.
    func testSingleModelRunsAreExcludedFromTheAgreementRate() async {
        let log = JudgeRunLog(accountID: "single", defaults: defaults)
        for _ in 0..<10 {
            await log.record(run([answer("a", .improved)]))
        }

        let summary = await log.summary()
        XCTAssertEqual(summary.runs, 10)
        XCTAssertEqual(summary.unanimous, 0)
        XCTAssertEqual(summary.split, 0)
        XCTAssertNil(summary.agreementRate)
    }

    /// Verdicts under different prompts are not on one scale — the same rule
    /// the cache and the label store follow.
    func testRunsFromAnotherPromptVersionAreExcluded() async {
        let log = JudgeRunLog(accountID: "versions", defaults: defaults)
        await log.record(run([answer("a", .improved), answer("b", .improved)]))
        await log.record(
            run([answer("a", .improved), answer("b", .improved)], promptVersion: 99)
        )

        let summary = await log.summary()
        XCTAssertEqual(summary.runs, 1, "only the current prompt version counts")
    }

    func testAnswerRatesAreReportedPerJudge() async {
        let log = JudgeRunLog(accountID: "rates", defaults: defaults)
        await log.record(run([answer("reliable", .improved), answer("flaky", .improved)]))
        await log.record(
            run([answer("reliable", .improved), answer("flaky", nil, failure: "busy")])
        )

        let summary = await log.summary()
        XCTAssertEqual(summary.answerRates["reliable"] ?? 0, 1.0, accuracy: 0.0001)
        XCTAssertEqual(summary.answerRates["flaky"] ?? 0, 0.5, accuracy: 0.0001)
    }

    /// Median, so one timeout does not characterise a provider.
    func testMedianDurationIgnoresAnOutlier() async {
        let log = JudgeRunLog(accountID: "durations", defaults: defaults)
        for duration in [1.0, 1.0, 1.0, 60.0] {
            await log.record(run([answer("a", .improved, duration: duration)]))
        }

        let summary = await log.summary()
        XCTAssertEqual(summary.medianDurations["a"] ?? 0, 1.0, accuracy: 0.001)
    }

    func testAFailedAnswerDoesNotContributeADuration() async {
        let log = JudgeRunLog(accountID: "failed-duration", defaults: defaults)
        await log.record(run([answer("a", nil, duration: 30, failure: "timeout")]))
        await log.record(run([answer("a", .improved, duration: 2)]))

        let summary = await log.summary()
        XCTAssertEqual(summary.medianDurations["a"] ?? 0, 2.0, accuracy: 0.001)
    }

    func testLogsAreScopedPerAccount() async {
        let first = JudgeRunLog(accountID: "one", defaults: defaults)
        let second = JudgeRunLog(accountID: "two", defaults: defaults)

        await first.record(run([answer("a", .improved)]))

        let firstAll = await first.all()
        let secondAll = await second.all()
        XCTAssertEqual(firstAll.count, 1)
        XCTAssertTrue(secondAll.isEmpty)
    }
}
