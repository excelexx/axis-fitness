import Foundation
import XCTest

@testable import Axis

/// The record that decides whether a panel earns its cost.
///
/// Every assertion here is really one assertion in different clothes: the
/// report has to be capable of saying the feature is not worth paying for. A
/// measurement that can only ever justify the thing it measures is not a
/// measurement.
final class JudgeDisagreementTests: XCTestCase {

    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() {
        super.setUp()
        suiteName = "disagreement-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    private func log() -> JudgeDisagreementLog {
        JudgeDisagreementLog(accountID: "test", defaults: defaults)
    }

    private func outcome(
        panel: String = "ensemble(a+b+c)",
        responded: Int = 3,
        agreeing: Int = 3,
        direction: Direction = .improved,
        opinions: [String: Direction] = ["a": .improved, "b": .improved, "c": .improved]
    ) -> PanelOutcome {
        PanelOutcome(
            panelId: panel,
            responded: responded,
            agreeing: agreeing,
            direction: direction,
            opinions: opinions
        )
    }

    // MARK: - Building from a consensus

    func testAnOutcomeIsDerivedFromTheConsensusRatherThanReconstructed() {
        let consensus = EnsembleJudge.Consensus(
            verdict: Verdict(
                direction: .improved, magnitude: .slight, confidence: 0.6,
                evidence: [], confounds: []),
            opinions: [
                .init(
                    judgeId: "a",
                    verdict: Verdict(
                        direction: .improved, magnitude: nil, confidence: 0.8,
                        evidence: [], confounds: []),
                    failure: nil),
                .init(
                    judgeId: "b",
                    verdict: Verdict(
                        direction: .unchanged, magnitude: nil, confidence: 0.7,
                        evidence: [], confounds: []),
                    failure: nil),
                .init(judgeId: "c", verdict: nil, failure: "Rate limited"),
            ],
            responded: 2,
            agreeing: 1
        )

        let recorded = PanelOutcome(consensus, panelId: "ensemble(a+b+c)")

        XCTAssertEqual(recorded.responded, 2)
        XCTAssertEqual(recorded.agreeing, 1)
        XCTAssertEqual(recorded.direction, .improved)
        XCTAssertEqual(recorded.opinions, ["a": .improved, "b": .unchanged])
        XCTAssertNil(
            recorded.opinions["c"],
            "a member that failed has no opinion; a timeout is not a dissent")
    }

    // MARK: - What gets recorded

    /// Recording a one-member run would drag the split rate towards zero with
    /// observations that could not have split.
    func testASingleResponseIsNotRecordedAtAll() async {
        let log = log()
        await log.record(outcome(responded: 1, agreeing: 1, opinions: ["a": .improved]))

        let report = await log.report()
        XCTAssertEqual(report.total, 0)
    }

    func testOutcomesAreBoundedAndNewestFirst() async {
        let log = log()
        for index in 0..<(JudgeDisagreementLog.capacity + 20) {
            await log.record(
                outcome(direction: index == 0 ? .worse : .improved))
        }

        let recent = await log.recent()
        XCTAssertEqual(recent.count, JudgeDisagreementLog.capacity)
        XCTAssertEqual(
            recent.first?.direction, .improved,
            "the most recently recorded is first")
    }

    func testTheRecordSurvivesBeingReopened() async {
        let first = log()
        await first.record(outcome())
        await first.record(outcome())

        let reopened = log()
        let report = await reopened.report()
        XCTAssertEqual(report.total, 2)
    }

    func testClearingEmptiesIt() async {
        let log = log()
        await log.record(outcome())
        await log.clear()

        let report = await log.report()
        XCTAssertEqual(report.total, 0)
    }

    // MARK: - Scoping to a panel

    /// Adding a third model changes the instrument. A rate computed across both
    /// configurations is a rate for neither.
    func testTheReportCanBeScopedToOnePanel() async {
        let log = log()
        await log.record(
            outcome(
                panel: "ensemble(a+b)", responded: 2, agreeing: 2,
                opinions: ["a": .improved, "b": .improved]))
        await log.record(
            outcome(
                panel: "ensemble(a+b+c)", responded: 3, agreeing: 2,
                opinions: ["a": .improved, "b": .improved, "c": .unchanged]))

        let all = await log.report()
        XCTAssertEqual(all.total, 2)
        XCTAssertEqual(all.split, 1)

        let twoModel = await log.report(panelId: "ensemble(a+b)")
        XCTAssertEqual(twoModel.total, 1)
        XCTAssertEqual(twoModel.split, 0)
    }

    // MARK: - Counting dissent

    func testAMemberDissentsWhenItDisagreesWithThePanel() async {
        let log = log()
        for _ in 0..<3 {
            await log.record(
                outcome(
                    responded: 3, agreeing: 2, direction: .improved,
                    opinions: ["a": .improved, "b": .improved, "c": .unchanged]))
        }

        let report = await log.report()
        XCTAssertEqual(report.dissentsByMember, ["c": 3])
        XCTAssertEqual(report.mostFrequentDissenter?.judgeId, "c")
        XCTAssertEqual(report.mostFrequentDissenter?.count, 3)
    }

    /// On an undecided panel every member disagrees with the reported
    /// `unclear`, which is correct: nobody said unclear, the combiner did.
    func testAnUndecidedPanelCountsEveryMemberAsDissenting() async {
        let log = log()
        await log.record(
            outcome(
                responded: 2, agreeing: 1, direction: .unclear,
                opinions: ["a": .improved, "b": .worse]))

        let report = await log.report()
        XCTAssertEqual(report.dissentsByMember, ["a": 1, "b": 1])
        XCTAssertEqual(report.undecided, 1)
    }

    func testThereIsNoDissenterWhenNobodyDissented() async {
        let log = log()
        await log.record(outcome())

        let report = await log.report()
        XCTAssertNil(report.mostFrequentDissenter)
    }

    // MARK: - The recommendation

    func testAnEmptyRecordSaysSoRatherThanQuotingZeroPercent() {
        let report = PanelReport(total: 0, split: 0, undecided: 0, dissentsByMember: [:])

        XCTAssertNil(report.splitRate)
        XCTAssertTrue(report.verdict.contains("No panel comparisons yet"), report.verdict)
    }

    /// A percentage over three observations is theatre.
    func testASmallSampleIsNotReportedAsARate() {
        let report = PanelReport(total: 3, split: 1, undecided: 0, dissentsByMember: [:])

        XCTAssertFalse(report.hasEnoughToJudge)
        XCTAssertFalse(report.verdict.contains("%"), report.verdict)
        XCTAssertTrue(report.verdict.contains("7 more"), report.verdict)
    }

    /// The assertion this whole file exists for.
    func testTotalAgreementRecommendsTurningThePanelOff() {
        let report = PanelReport(total: 20, split: 0, undecided: 0, dissentsByMember: [:])

        XCTAssertEqual(report.splitRate, 0)
        XCTAssertTrue(
            report.verdict.lowercased().contains("turning the panel off"),
            """
            With twenty unanimous comparisons the honest answer is that the extra \
            requests bought nothing. Got: \(report.verdict)
            """
        )
    }

    func testAResolvedSplitIsReportedAsWorkingRatherThanAsAProblem() {
        let report = PanelReport(total: 20, split: 6, undecided: 0, dissentsByMember: ["c": 6])

        XCTAssertEqual(report.splitRate ?? 0, 0.3, accuracy: 0.001)
        XCTAssertTrue(report.verdict.contains("30%"), report.verdict)
        XCTAssertTrue(report.verdict.contains("majority carried"), report.verdict)
        XCTAssertFalse(report.verdict.lowercased().contains("turning the panel off"))
    }

    /// The most interesting case: comparisons where a single model would have
    /// answered confidently and the panel refused to.
    func testUndecidedComparisonsAreCalledOutSpecifically() {
        let report = PanelReport(total: 20, split: 8, undecided: 3, dissentsByMember: [:])

        XCTAssertTrue(report.verdict.contains("no majority at all"), report.verdict)
        XCTAssertTrue(report.verdict.contains("3"), report.verdict)
    }

    /// One number, one definition. Two different answers to "how many
    /// observations before a percentage means something" would be indefensible.
    func testTheSampleFloorMatchesTheAgreementReport() {
        XCTAssertEqual(
            PanelReport.minimumUsefulSample,
            JudgeAgreementReport.minimumUsefulSample)
    }
}

/// Keying a panel's record on the pair rather than on a check-in.
///
/// The check-in record is created *after* the judge returns, so at the moment
/// a panel answers, the thing it answered about has no identity yet. The
/// verdict cache's key is derived from the two images plus the question and the
/// prompt version, so a screen holding the same pair can recompute it.
final class PanelOutcomeKeyingTests: XCTestCase {

    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "panel-keying-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    private var request: CompareRequest {
        CompareRequest(
            baselineJPEG: Data("baseline".utf8),
            currentJPEG: Data("current".utf8),
            target: "Left cheek",
            goal: .decrease,
            daysApart: 21
        )
    }

    func testAnOutcomeIsFoundByTheFingerprintThatWasRecorded() async {
        let log = JudgeDisagreementLog(accountID: "t", defaults: defaults)
        let fingerprint = JudgeCache.key(request: request, judgeId: "ensemble(a+b)")

        await log.record(
            PanelOutcome(
                pairFingerprint: fingerprint,
                panelId: "ensemble(a+b)",
                responded: 2,
                agreeing: 1,
                direction: .unclear,
                opinions: ["a": .improved, "b": .worse]
            )
        )

        let found = await log.outcome(forPair: fingerprint)
        XCTAssertEqual(found?.opinions, ["a": .improved, "b": .worse])
    }

    /// The fingerprint has to be reproducible from the same inputs, or the
    /// review screen looks up a key nothing was ever filed under.
    func testTheFingerprintIsDeterministicForTheSamePair() {
        XCTAssertEqual(
            JudgeCache.key(request: request, judgeId: "ensemble(a+b)"),
            JudgeCache.key(request: request, judgeId: "ensemble(a+b)")
        )
    }

    /// And it has to separate what should stay separate, or one pair's working
    /// is shown against another's.
    func testDifferentPairsAndPanelsGetDifferentFingerprints() {
        let base = JudgeCache.key(request: request, judgeId: "ensemble(a+b)")

        var otherImages = request
        otherImages.currentJPEG = Data("something else".utf8)

        XCTAssertNotEqual(base, JudgeCache.key(request: otherImages, judgeId: "ensemble(a+b)"))
        XCTAssertNotEqual(base, JudgeCache.key(request: request, judgeId: "ensemble(a+b+c)"))
        XCTAssertNotEqual(
            base,
            JudgeCache.key(request: request, judgeId: "ensemble(a+b)", promptVersion: 99))
    }

    /// A record written before the field existed still decodes, and simply has
    /// no working to show.
    func testARecordWithNoFingerprintIsNotMatchedByAnything() async {
        let log = JudgeDisagreementLog(accountID: "t", defaults: defaults)
        await log.record(
            PanelOutcome(
                panelId: "ensemble(a+b)",
                responded: 2,
                agreeing: 2,
                direction: .improved,
                opinions: ["a": .improved, "b": .improved]
            )
        )

        let report = await log.report()
        XCTAssertEqual(report.total, 1, "it still counts toward the rate")

        let found = await log.outcome(
            forPair: JudgeCache.key(request: request, judgeId: "ensemble(a+b)"))
        XCTAssertNil(found, "but it cannot be attributed to a pair")
    }

    /// Decoding a record written by a build that had no `pairFingerprint`.
    func testAStoredRecordFromAnOlderBuildStillDecodes() throws {
        let legacy = """
            [{"id":"\(UUID().uuidString)","at":780000000,"panelId":"ensemble(a+b)",\
            "responded":2,"agreeing":2,"direction":"improved",\
            "opinions":{"a":"improved","b":"improved"}}]
            """

        let decoded = try JSONDecoder().decode(
            [PanelOutcome].self, from: Data(legacy.utf8))

        XCTAssertEqual(decoded.count, 1)
        XCTAssertNil(decoded[0].pairFingerprint)
        XCTAssertEqual(decoded[0].responded, 2)
    }
}
