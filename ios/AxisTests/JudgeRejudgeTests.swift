import Foundation
import XCTest

@testable import Axis

/// Bringing an old record onto the current instrument.
///
/// The feature exists because the instrument split has a cost — switch model
/// and twenty comparisons become two records of ten — and the readings are
/// still good. These tests cover the two things that decide whether it is worth
/// running: that it never spends a request on an answer it already holds, and
/// that a reattached reading actually lands where it is needed.
final class JudgeRejudgeTests: XCTestCase {

    private var suiteName: String!
    private var defaults: UserDefaults!
    private let now = Date(timeIntervalSince1970: 1_790_000_000)

    private let gemini = JudgeInstrument(
        judgeId: "gemini:gemini-3.5-flash-lite", promptVersion: 1)
    private let claude = JudgeInstrument(judgeId: "anthropic:claude-sonnet-5", promptVersion: 1)

    override func setUp() {
        super.setUp()
        suiteName = "rejudge-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    private func store() -> JudgeRejudgeStore {
        JudgeRejudgeStore(accountID: "t", defaults: defaults)
    }

    private func item(
        _ id: String, judge: JudgeInstrument? = nil, daysAgo: Int = 10
    ) -> JudgeReviewItem {
        JudgeReviewItem(
            checkInID: id,
            targetID: "t_1",
            targetLabel: "Left cheek",
            goal: .decrease,
            verdict: Verdict(
                direction: .improved, magnitude: .slight, confidence: 0.7,
                evidence: [], confounds: []),
            judgeId: (judge ?? gemini).judgeId,
            promptVersion: (judge ?? gemini).promptVersion,
            currentAt: now.addingTimeInterval(TimeInterval(-daysAgo * 86_400)),
            referenceAt: now.addingTimeInterval(-90 * 86_400),
            currentBlobID: "blob_\(id)",
            referenceBlobID: "blob_ref"
        )
    }

    private func reading(_ id: String, _ direction: Direction = .improved) -> JudgeLabel {
        JudgeLabel(
            checkInID: id, direction: direction, judgedDirection: .improved,
            judgeId: gemini.judgeId, promptVersion: gemini.promptVersion, at: now)
    }

    private func rejudgement(
        _ id: String, instrument: JudgeInstrument, direction: Direction = .unchanged,
        confidence: Double = 0.6
    ) -> Rejudgement {
        Rejudgement(
            checkInID: id,
            judgeId: instrument.judgeId,
            promptVersion: instrument.promptVersion,
            verdict: Verdict(
                direction: direction, magnitude: nil, confidence: confidence,
                evidence: [], confounds: []),
            at: now
        )
    }

    // MARK: - Planning

    func testThePlanExcludesPairsTheTargetAlreadyAnswered() {
        let plan = JudgeRejudge.plan(
            target: claude,
            items: [item("a"), item("b"), item("c")],
            labels: [],
            alreadyAnswered: ["b"]
        )

        XCTAssertEqual(plan.callCount, 2)
        XCTAssertEqual(plan.alreadyAnswered, 1)
        XCTAssertFalse(plan.candidates.contains { $0.item.checkInID == "b" })
    }

    /// Asking a model about a pair it produced in the first place is paying for
    /// an answer already held.
    func testThePlanExcludesPairsTheTargetProduced() {
        let plan = JudgeRejudge.plan(
            target: gemini,
            items: [item("a", judge: gemini), item("b", judge: claude)],
            labels: [],
            alreadyAnswered: []
        )

        XCTAssertEqual(plan.callCount, 1)
        XCTAssertEqual(plan.candidates.first?.item.checkInID, "b")
    }

    /// If a run stops early, the requests already spent should be the ones that
    /// produced usable comparisons.
    func testPairsWithAReadingAreAskedFirst() {
        let plan = JudgeRejudge.plan(
            target: claude,
            items: [item("unread", daysAgo: 1), item("read", daysAgo: 30)],
            labels: [reading("read")],
            alreadyAnswered: []
        )

        XCTAssertEqual(plan.candidates.map(\.item.checkInID), ["read", "unread"])
        XCTAssertEqual(plan.pairedCount, 1)
    }

    func testAnEmptyPlanSaysWhyItIsEmpty() {
        let done = JudgeRejudge.plan(
            target: claude, items: [item("a")], labels: [], alreadyAnswered: ["a"])
        XCTAssertTrue(done.isEmpty)
        XCTAssertTrue(done.summary.contains("already answered every pair"), done.summary)

        let nothing = JudgeRejudge.plan(
            target: claude, items: [], labels: [], alreadyAnswered: [])
        XCTAssertTrue(nothing.summary.contains("Nothing to re-judge"), nothing.summary)
    }

    /// The cost is stated in requests before anything runs.
    func testTheSummaryStatesTheCostInRequests() {
        let plan = JudgeRejudge.plan(
            target: claude,
            items: [item("a"), item("b")],
            labels: [reading("a")],
            alreadyAnswered: []
        )

        XCTAssertTrue(plan.summary.contains("2 requests"), plan.summary)
        XCTAssertTrue(plan.summary.contains("1 of them already have your reading"), plan.summary)
    }

    func testAPlanWithNoReadingsSaysItAddsVerdictsButNotComparisons() {
        let plan = JudgeRejudge.plan(
            target: claude, items: [item("a")], labels: [], alreadyAnswered: [])

        XCTAssertTrue(
            plan.summary.contains("adds verdicts but not comparisons"), plan.summary)
    }

    // MARK: - Storage

    func testARejudgementRoundTrips() async {
        let store = store()
        await store.record(rejudgement("a", instrument: claude))

        let found = await store.rejudgement(checkInID: "a", instrument: claude)
        XCTAssertEqual(found?.verdict.direction, .unchanged)
        let other = await store.rejudgement(checkInID: "a", instrument: gemini)
        XCTAssertNil(other)
    }

    /// The same question asked twice at temperature 0 is one observation, not
    /// two. Counting it twice would weight that pair double downstream.
    func testReRunningTheSamePairReplacesRatherThanAppends() async {
        let store = store()
        await store.record(rejudgement("a", instrument: claude, direction: .unchanged))
        await store.record(rejudgement("a", instrument: claude, direction: .worse))

        let all = await store.all()
        XCTAssertEqual(all.count, 1)
        XCTAssertEqual(all.first?.verdict.direction, .worse)
    }

    func testTheSamePairUnderTwoInstrumentsIsTwoRecords() async {
        let store = store()
        await store.record(rejudgement("a", instrument: claude))
        await store.record(rejudgement("a", instrument: gemini))

        let all = await store.all()
        XCTAssertEqual(all.count, 2)
        let byClaude = await store.answered(by: claude)
        let byGemini = await store.answered(by: gemini)
        XCTAssertEqual(byClaude, ["a"])
        XCTAssertEqual(byGemini, ["a"])
    }

    func testTheStoreSurvivesBeingReopened() async {
        await store().record(rejudgement("a", instrument: claude))

        let reopened = store()
        let restored = await reopened.all()
        XCTAssertEqual(restored.count, 1)
    }

    func testTheStoreIsBoundedAndDropsTheOldestFirst() async {
        let store = store()
        for index in 0..<(JudgeRejudgeStore.capacity + 10) {
            await store.record(
                Rejudgement(
                    checkInID: "c\(index)",
                    judgeId: claude.judgeId,
                    promptVersion: claude.promptVersion,
                    verdict: Verdict(
                        direction: .improved, magnitude: nil, confidence: 0.5,
                        evidence: [], confounds: []),
                    at: now.addingTimeInterval(TimeInterval(index))
                )
            )
        }

        let all = await store.all()
        XCTAssertEqual(all.count, JudgeRejudgeStore.capacity)
        XCTAssertFalse(
            all.contains { $0.checkInID == "c0" }, "the oldest should have gone first")
        XCTAssertTrue(all.contains { $0.checkInID == "c409" })
    }

    // MARK: - Reattaching readings

    /// The point of the whole feature: a reading given against one model counts
    /// again once another has answered the same pair.
    func testAReadingReattachesToTheInstrumentThatRejudgedThePair() {
        let split = JudgeInstruments.split(
            labels: [reading("a"), reading("b")],
            rejudgements: [
                rejudgement("a", instrument: claude),
                rejudgement("b", instrument: claude),
            ]
        )

        XCTAssertEqual(split.instruments.count, 2, "the original and the re-judged")
        XCTAssertEqual(split.elements(for: gemini).count, 2)
        XCTAssertEqual(split.elements(for: claude).count, 2)
    }

    /// A re-judged label carries the *new* answer, so agreement is computed
    /// against what that instrument said rather than against the old one.
    func testAReattachedReadingCarriesTheNewInstrumentsAnswer() {
        let split = JudgeInstruments.split(
            labels: [reading("a", .improved)],
            rejudgements: [rejudgement("a", instrument: claude, direction: .unchanged)]
        )

        let derived = split.elements(for: claude)
        XCTAssertEqual(derived.count, 1)
        XCTAssertEqual(derived[0].direction, .improved, "the person's reading is unchanged")
        XCTAssertEqual(derived[0].judgedDirection, .unchanged, "but it is now compared to Claude")
        XCTAssertEqual(derived[0].agrees, false)
    }

    /// A re-judgement of a pair nobody has read adds a verdict but no
    /// comparison, so it must not appear as a label.
    func testARejudgementWithNoReadingProducesNoLabel() {
        let split = JudgeInstruments.split(
            labels: [],
            rejudgements: [rejudgement("unread", instrument: claude)]
        )

        XCTAssertTrue(split.isEmpty)
    }

    /// The reading's own date survives. When the person looked is the fact
    /// worth keeping; when a model was asked again is bookkeeping.
    func testTheReattachedLabelKeepsTheReadingsDate() {
        let split = JudgeInstruments.split(
            labels: [reading("a")],
            rejudgements: [
                Rejudgement(
                    checkInID: "a", judgeId: claude.judgeId,
                    promptVersion: claude.promptVersion,
                    verdict: Verdict(
                        direction: .unchanged, magnitude: nil, confidence: 0.5,
                        evidence: [], confounds: []),
                    at: now.addingTimeInterval(999_999)
                )
            ]
        )

        XCTAssertEqual(split.elements(for: claude).first?.at, now)
    }

    /// The scenario the feature is for, end to end: ten readings against one
    /// model, below the floor; re-judged, the new instrument clears it too.
    func testASplitRecordIsBroughtBackOverTheReportingFloor() {
        let count = JudgeAgreementReport.minimumUsefulSample + 2
        let labels = (0..<count).map { reading("c\($0)") }
        let rejudgements = (0..<count).map { rejudgement("c\($0)", instrument: claude) }

        let before = JudgeInstruments.split(labels: labels)
        XCTAssertEqual(before.instruments.count, 1)
        XCTAssertNil(before.elements[claude])

        let after = JudgeInstruments.split(labels: labels, rejudgements: rejudgements)
        let report = JudgeAgreement.report(for: after.elements(for: claude))

        XCTAssertTrue(
            report.isReportable,
            "the readings should count against the new instrument without being re-asked")
        XCTAssertEqual(report.total, count)
    }

    // MARK: - The run summary

    func testTheSummaryReportsWhatHappened() {
        XCTAssertEqual(
            JudgeRejudgeRunner.Summary(asked: 0, answered: 0, failed: 0, stoppedEarly: false)
                .text,
            "Nothing was asked.")
        XCTAssertEqual(
            JudgeRejudgeRunner.Summary(asked: 5, answered: 5, failed: 0, stoppedEarly: false)
                .text,
            "5 of 5 answered.")
        XCTAssertEqual(
            JudgeRejudgeRunner.Summary(asked: 5, answered: 3, failed: 2, stoppedEarly: true)
                .text,
            "3 of 5 answered, 2 failed, stopped before the end.")
    }
}

/// Deleting an account has to take the judge's records with it.
///
/// Every store here keeps two copies of its data: the defaults, and the live
/// actor's memory. Clearing only the first leaves an actor that will persist
/// its records straight back on the next write — so the deletion a person asked
/// for silently does not happen.
final class JudgeRecordTeardownTests: XCTestCase {

    private let accountID = "teardown-\(UUID().uuidString)"

    override func tearDown() {
        JudgeRejudgeStore.removeAll(accountID: accountID)
        JudgeDisagreementLog.removeAll(accountID: accountID)
        JudgeLabelStore.removeAll(accountID: accountID)
        super.tearDown()
    }

    /// The failure this guards against, spelled out: clear the defaults, keep
    /// the actor, write once more, and the data is back.
    func testClearingDefaultsWithoutForgettingTheActorLosesNothing() async {
        let store = await JudgeRejudgeStore.shared(for: accountID)
        await store.record(
            Rejudgement(
                checkInID: "a", judgeId: "anthropic:claude-sonnet-5", promptVersion: 1,
                verdict: Verdict(
                    direction: .improved, magnitude: nil, confidence: 0.5,
                    evidence: [], confounds: []),
                at: Date()
            )
        )

        JudgeRejudgeStore.removeAll(accountID: accountID)

        // The cached actor still holds them, which is exactly why forgetting
        // it is part of deletion rather than an optimisation.
        let stillThere = await store.all()
        XCTAssertEqual(stillThere.count, 1)

        await JudgeRejudgeStore.forget(accountID)
        let afterForget = await JudgeRejudgeStore.shared(for: accountID)
        let gone = await afterForget.all()
        XCTAssertTrue(gone.isEmpty)
    }

    func testEveryJudgeSideRecordCanBeClearedAndForgotten() async {
        let labels = await JudgeLabelStore.shared(for: accountID)
        await labels.record(
            JudgeLabel(
                checkInID: "a", direction: .improved, judgedDirection: .improved,
                judgeId: "gemini:flash", promptVersion: 1, at: Date()))

        let disagreement = await JudgeDisagreementLog.shared(for: accountID)
        await disagreement.record(
            PanelOutcome(
                panelId: "ensemble(a+b)", responded: 2, agreeing: 2,
                direction: .improved, opinions: ["a": .improved, "b": .improved]))

        JudgeLabelStore.removeAll(accountID: accountID)
        await JudgeLabelStore.forget(accountID)
        JudgeDisagreementLog.removeAll(accountID: accountID)
        await JudgeDisagreementLog.forget(accountID)

        let labelsAfter = await JudgeLabelStore.shared(for: accountID).all()
        let disagreementAfter = await JudgeDisagreementLog.shared(for: accountID).report()
        XCTAssertTrue(labelsAfter.isEmpty)
        XCTAssertEqual(disagreementAfter.total, 0)
    }
}
