import Foundation
import XCTest

@testable import Axis

/// The queue that finally puts something into the label store.
///
/// `JudgeAgreementView` could report an agreement rate from the day it shipped
/// and never had one, because nothing recorded a reading. These tests cover the
/// eligibility rules, which are where the measurement can quietly be
/// contaminated — by counting readings against verdicts that do not exist, by
/// pairing a label with an answer it was never a reading of, or by showing the
/// same photograph twice.
final class JudgeReviewQueueTests: XCTestCase {

    private var suiteName: String!
    private var suite: UserDefaults!
    private var accountID: String!

    override func setUp() {
        super.setUp()
        suiteName = "review-queue-\(UUID().uuidString)"
        suite = UserDefaults(suiteName: suiteName)
        accountID = "review-\(UUID().uuidString)"
    }

    override func tearDown() {
        suite.removePersistentDomain(forName: suiteName)
        JudgeLabelStore.removeAll(accountID: accountID, defaults: .standard)
        super.tearDown()
    }

    private func item(
        checkIn: String = "ci_1",
        verdict: Direction = .improved,
        currentAt: Date = Date(),
        referenceAt: Date? = Date(timeIntervalSinceNow: -21 * 86_400),
        goal: TargetGoal = .decrease
    ) -> JudgeReviewItem {
        JudgeReviewItem(
            checkInID: checkIn,
            targetID: "t_1",
            targetLabel: "Left cheek",
            goal: goal,
            verdict: Verdict(
                direction: verdict, magnitude: .slight, confidence: 0.7,
                evidence: [], confounds: []),
            judgeId: "gemini:gemini-3.5-flash-lite",
            promptVersion: JudgePrompt.version,
            currentAt: currentAt,
            referenceAt: referenceAt,
            currentBlobID: "blob_current",
            referenceBlobID: "blob_reference"
        )
    }

    // MARK: - The interval

    func testTheIntervalIsPhrasedAtAScaleAPersonWouldUse() {
        let cases: [(Int, String)] = [
            (0, "the same day"),
            (1, "a day apart"),
            (5, "5 days apart"),
            (21, "3 weeks apart"),
            (90, "3 months apart"),
        ]
        for (days, expected) in cases {
            let now = Date()
            let reviewed = item(
                currentAt: now,
                referenceAt: Calendar.current.date(byAdding: .day, value: -days, to: now)
            )
            XCTAssertEqual(reviewed.intervalLabel, expected, "\(days) days")
        }
    }

    /// An invented interval on a screen about honest measurement would be a
    /// poor start.
    func testAnUnknownReferenceDateProducesNoIntervalRatherThanZero() {
        let reviewed = item(referenceAt: nil)

        XCTAssertNil(reviewed.daysApart)
        XCTAssertNil(reviewed.intervalLabel)
    }

    // MARK: - Recording

    /// The judge's answer is stored **on** the label rather than looked up
    /// later, so the pairing survives a verdict being recomputed under a
    /// different model or a bumped prompt.
    func testALabelCarriesTheAnswerItWasAReadingOf() async {
        let reviewed = item(verdict: .improved)
        await JudgeReviewQueue.record(.unchanged, for: reviewed, accountID: accountID)

        let store = await JudgeLabelStore.shared(for: accountID)
        let label = await store.label(for: reviewed.checkInID)

        XCTAssertEqual(label?.direction, .unchanged, "what the person said")
        XCTAssertEqual(label?.judgedDirection, .improved, "what the model said at the time")
        XCTAssertEqual(label?.judgeId, "gemini:gemini-3.5-flash-lite")
        XCTAssertEqual(label?.agrees, false)
    }

    func testAgreementIsRecordedAsAgreement() async {
        let reviewed = item(verdict: .improved)
        await JudgeReviewQueue.record(.improved, for: reviewed, accountID: accountID)

        let store = await JudgeLabelStore.shared(for: accountID)
        // `XCTAssertEqual` takes a non-async autoclosure and `JudgeLabelStore`
        // is an actor, so the await is hoisted. Documented in CLAUDE.md.
        let label = await store.label(for: reviewed.checkInID)
        XCTAssertEqual(label?.agrees, true)
    }

    /// Changing your mind is a correction, not a second observation. Counting
    /// it twice would weight that pair double.
    func testRelabellingReplacesRatherThanAppends() async {
        let reviewed = item()
        await JudgeReviewQueue.record(.improved, for: reviewed, accountID: accountID)
        await JudgeReviewQueue.record(.worse, for: reviewed, accountID: accountID)

        let store = await JudgeLabelStore.shared(for: accountID)
        let all = await store.all()

        XCTAssertEqual(all.count, 1)
        XCTAssertEqual(all.first?.direction, .worse)
    }

    // MARK: - Progress

    func testProgressCountsWhatHasBeenRead() {
        XCTAssertEqual(
            JudgeReviewQueue.Progress(judged: 10, labelled: 3).pending, 7)
        XCTAssertEqual(
            JudgeReviewQueue.Progress(judged: 10, labelled: 3).fraction, 0.3, accuracy: 0.001)
        XCTAssertTrue(JudgeReviewQueue.Progress(judged: 4, labelled: 4).isComplete)
        XCTAssertFalse(JudgeReviewQueue.Progress(judged: 0, labelled: 0).isComplete)
    }

    /// "3 of 14 read" and "11 to go!" are the same number and only one of them
    /// is asking for compliance. A person pushed into producing labels produces
    /// labels, not readings.
    func testTheSummaryStatesTheFactRatherThanSettingATarget() {
        let partial = JudgeReviewQueue.Progress(judged: 14, labelled: 3).summary

        XCTAssertEqual(partial, "3 of 14 verdicts read.")
        for pressure in ["to go", "!", "left", "remaining", "keep"] {
            XCTAssertFalse(
                partial.lowercased().contains(pressure), "\(partial) reads as a target")
        }
    }

    func testTheSummaryHandlesEveryBoundary() {
        XCTAssertEqual(
            JudgeReviewQueue.Progress(judged: 0, labelled: 0).summary,
            "No verdicts yet. This fills in as you check in.")
        XCTAssertEqual(
            JudgeReviewQueue.Progress(judged: 1, labelled: 0).summary,
            "1 verdict on record, none read yet.")
        XCTAssertEqual(
            JudgeReviewQueue.Progress(judged: 5, labelled: 0).summary,
            "5 verdicts on record, none read yet.")
        XCTAssertEqual(
            JudgeReviewQueue.Progress(judged: 4, labelled: 4).summary,
            "All 4 verdicts read.")
    }

    /// A count that could go negative would render "−2 waiting".
    func testPendingNeverGoesNegative() {
        XCTAssertEqual(JudgeReviewQueue.Progress(judged: 2, labelled: 5).pending, 0)
    }

    // MARK: - Goal-relative phrasing

    /// "Improved" is meaningless without knowing whether the person is trying
    /// to increase or decrease the thing. The options invert with the goal.
    func testTheOptionsAreGoalRelative() {
        let improved = JudgeVerdictReviewView.options.first { $0.direction == .improved }!
        let worse = JudgeVerdictReviewView.options.first { $0.direction == .worse }!

        XCTAssertEqual(improved.title(for: .decrease), "There is less of it")
        XCTAssertEqual(improved.title(for: .increase), "There is more of it")
        XCTAssertEqual(worse.title(for: .decrease), "There is more of it")
        XCTAssertEqual(worse.title(for: .increase), "There is less of it")

        XCTAssertEqual(
            improved.title(for: .unspecified), "It moved toward the goal",
            "with no stated goal there is nothing to phrase against")
    }

    /// Under one goal, "improved" and "worse" must never read the same.
    func testTheTwoDirectionalOptionsAreNeverIdentical() {
        let improved = JudgeVerdictReviewView.options.first { $0.direction == .improved }!
        let worse = JudgeVerdictReviewView.options.first { $0.direction == .worse }!

        for goal in [TargetGoal.decrease, .increase, .unspecified] {
            XCTAssertNotEqual(improved.title(for: goal), worse.title(for: goal), "\(goal)")
        }
    }

    /// Every direction the model can return has to be answerable, or a person
    /// literally cannot agree with some verdicts.
    func testEveryDirectionIsOfferedAsAnOption() {
        let offered = Set(JudgeVerdictReviewView.options.map(\.direction))

        XCTAssertEqual(offered, [.improved, .unchanged, .worse, .unclear])
    }

    /// "Can't tell" is a real reading, not a way of skipping. It must not be
    /// phrased as a refusal.
    func testTheUnclearOptionIsPhrasedAsAReadingRatherThanASkip() {
        let unclear = JudgeVerdictReviewView.options.first { $0.direction == .unclear }!

        XCTAssertEqual(unclear.title(for: .decrease), "I can't tell from these")
        for skipping in ["skip", "later", "not now", "don't know"] {
            XCTAssertFalse(
                unclear.detail.lowercased().contains(skipping), unclear.detail)
        }
    }

    // MARK: - Ordering

    func testOptionsRunFromTowardTheGoalToAwayFromIt() {
        XCTAssertEqual(
            JudgeVerdictReviewView.options.map(\.direction),
            [.improved, .unchanged, .worse, .unclear],
            """
            The order is a scale with the hedge at the end. Reordering it would \
            change what a hurried tap means.
            """
        )
    }
}
