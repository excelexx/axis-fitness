import Foundation
import XCTest

@testable import Axis

/// The record of what the judge did.
///
/// Its whole value is answering "why did that check-in have no verdict" without
/// asking someone to reproduce the failure while describing it. That means the
/// classification has to be right and the bound has to hold.
final class JudgeDiagnosticsTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() {
        super.setUp()
        suiteName = "judge-diagnostics-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    private func makeLog(account: String = "diag-account") -> JudgeDiagnostics {
        JudgeDiagnostics(accountID: account, defaults: defaults)
    }

    private func entry(
        _ outcome: JudgeDiagnosticEntry.Outcome,
        at: Date = Date(),
        duration: TimeInterval? = nil
    ) -> JudgeDiagnosticEntry {
        JudgeDiagnosticEntry(at: at, judgeId: "gemini:test", outcome: outcome, duration: duration)
    }

    // MARK: - Classification

    /// The four failures a person cannot tell apart from the app — all of them
    /// produce a saved check-in with no verdict.
    func testEveryJudgeErrorMapsToItsOwnOutcome() {
        XCTAssertEqual(
            JudgeDiagnosticEntry.outcome(for: .refused("x")), .refused
        )
        XCTAssertEqual(JudgeDiagnosticEntry.outcome(for: .busy("x")), .busy)
        XCTAssertEqual(JudgeDiagnosticEntry.outcome(for: .malformed("x")), .malformed)
        XCTAssertEqual(
            JudgeDiagnosticEntry.outcome(for: .network(.init(message: "x"))), .network
        )
    }

    func testOnlyAnsweredAndCachedCountAsSuccess() {
        XCTAssertFalse(JudgeDiagnosticEntry.Outcome.answered.isFailure)
        XCTAssertFalse(JudgeDiagnosticEntry.Outcome.servedFromCache.isFailure)
        for outcome: JudgeDiagnosticEntry.Outcome in
            [.refused, .busy, .malformed, .network, .blockedByBudget, .noKey]
        {
            XCTAssertTrue(outcome.isFailure, "\(outcome.rawValue) should count as a failure")
        }
    }

    /// A failure with no remedy is an error message with extra steps.
    func testEveryFailureOffersSomethingToDoAboutIt() {
        for outcome: JudgeDiagnosticEntry.Outcome in
            [.refused, .busy, .malformed, .network, .blockedByBudget, .noKey]
        {
            XCTAssertNotNil(outcome.remedy, "\(outcome.rawValue) has no remedy")
            XCTAssertFalse(outcome.label.isEmpty)
        }
        XCTAssertNil(JudgeDiagnosticEntry.Outcome.answered.remedy)
        XCTAssertNil(JudgeDiagnosticEntry.Outcome.servedFromCache.remedy)
    }

    // MARK: - Storage

    func testEntriesComeBackNewestFirst() async {
        let log = makeLog()
        let old = entry(.answered, at: Date().addingTimeInterval(-100))
        let new = entry(.busy)

        await log.record(old)
        await log.record(new)

        let recent = await log.recent()
        XCTAssertEqual(recent.first?.id, new.id)
        XCTAssertEqual(recent.count, 2)
    }

    /// An unbounded log would quietly become a second, worse copy of the
    /// check-in record.
    func testTheLogIsBounded() async {
        let log = makeLog()
        for _ in 0..<(JudgeDiagnostics.capacity + 25) {
            await log.record(entry(.answered))
        }

        let recent = await log.recent(limit: 500)
        XCTAssertEqual(recent.count, JudgeDiagnostics.capacity)
    }

    func testTheLogSurvivesANewInstanceForTheSameAccount() async {
        let first = makeLog()
        await first.record(entry(.refused))

        let second = makeLog()
        let recent = await second.recent()
        XCTAssertEqual(recent.count, 1)
        XCTAssertEqual(recent.first?.outcome, .refused)
    }

    func testLogsAreScopedPerAccount() async {
        let first = makeLog(account: "one")
        let second = makeLog(account: "two")

        await first.record(entry(.answered))

        let firstRecent = await first.recent()
        let secondRecent = await second.recent()
        XCTAssertEqual(firstRecent.count, 1)
        XCTAssertTrue(secondRecent.isEmpty)
    }

    func testClearingEmptiesTheLog() async {
        let log = makeLog()
        await log.record(entry(.answered))

        await log.clear()

        let recent = await log.recent()
        XCTAssertTrue(recent.isEmpty)
    }

    // MARK: - Summary

    func testAnEmptyLogReportsNothingRatherThanClaimingHealth() async {
        let log = makeLog()
        let summary = await log.summary()

        XCTAssertEqual(summary.total, 0)
        XCTAssertEqual(summary.headline, "No comparisons yet")
        XCTAssertNil(summary.durationLabel)
    }

    func testAllSuccessesReadAsWorkingNormally() async {
        let log = makeLog()
        for _ in 0..<5 { await log.record(entry(.answered, duration: 1.0)) }

        let summary = await log.summary()
        XCTAssertTrue(summary.isHealthy)
        XCTAssertEqual(summary.headline, "Working normally")
    }

    func testACompleteOutageIsCalledOutAsSuch() async {
        let log = makeLog()
        for _ in 0..<4 { await log.record(entry(.network)) }

        let summary = await log.summary()
        XCTAssertFalse(summary.isHealthy)
        XCTAssertEqual(summary.headline, "Every recent comparison failed")
        XCTAssertEqual(summary.mostCommonFailure, .network)
    }

    func testAPartialFailureRateIsReportedAsAFraction() async {
        let log = makeLog()
        await log.record(entry(.answered))
        await log.record(entry(.answered))
        await log.record(entry(.busy))

        let summary = await log.summary()
        XCTAssertEqual(summary.recentFailures, 1)
        XCTAssertEqual(summary.recentSample, 3)
        XCTAssertEqual(summary.headline, "1 of the last 3 failed")
    }

    func testTheMostCommonFailureWinsOverASingleOutlier() async {
        let log = makeLog()
        await log.record(entry(.network))
        for _ in 0..<3 { await log.record(entry(.busy)) }

        let summary = await log.summary()
        XCTAssertEqual(summary.mostCommonFailure, .busy)
    }

    // MARK: - Duration

    /// Mean would let one 30-second timeout make a fast provider look slow
    /// forever.
    func testTheTypicalDurationIsAMedianNotAMean() {
        let withOutlier: [TimeInterval] = [1, 1, 1, 1, 60]
        XCTAssertEqual(JudgeDiagnostics.median(withOutlier), 1)
    }

    func testAnEvenNumberOfDurationsAveragesTheMiddleTwo() {
        XCTAssertEqual(JudgeDiagnostics.median([1, 2, 3, 4]), 2.5)
    }

    func testMedianOfNothingIsNothing() {
        XCTAssertNil(JudgeDiagnostics.median([]))
    }

    func testSubSecondDurationsAreShownInMilliseconds() async {
        let log = makeLog()
        await log.record(entry(.answered, duration: 0.42))

        let summary = await log.summary()
        XCTAssertEqual(summary.durationLabel, "420 ms")
    }

    func testMultiSecondDurationsAreShownInSeconds() async {
        let log = makeLog()
        await log.record(entry(.answered, duration: 2.35))

        let summary = await log.summary()
        XCTAssertEqual(summary.durationLabel, "2.4 s")
    }

    /// Entries with no round trip -- a budget block, a missing key -- must not
    /// be counted as instantaneous responses.
    func testEntriesWithoutADurationAreExcludedFromTheTypicalTime() async {
        let log = makeLog()
        await log.record(entry(.noKey))
        await log.record(entry(.blockedByBudget))
        await log.record(entry(.answered, duration: 3))

        let summary = await log.summary()
        XCTAssertEqual(summary.medianDuration, 3)
    }

    // MARK: - Privacy

    /// The log is a debugging aid, not analytics. Nothing here should be able
    /// to carry an image or identify a person.
    func testAnEntryCarriesNoImageData() throws {
        let recorded = JudgeDiagnosticEntry(
            judgeId: "gemini:test",
            outcome: .answered,
            duration: 1,
            detail: "ok"
        )
        let json = try JSONEncoder().encode(recorded)
        let text = String(data: json, encoding: .utf8) ?? ""

        // A round trip proves the shape is exactly these fields and nothing has
        // been added that could smuggle a payload.
        let decoded = try JSONDecoder().decode(JudgeDiagnosticEntry.self, from: json)
        XCTAssertEqual(decoded, recorded)
        XCTAssertFalse(text.contains("base64"))
        XCTAssertLessThan(text.count, 400, "an entry this large is carrying something it should not")
    }
}
