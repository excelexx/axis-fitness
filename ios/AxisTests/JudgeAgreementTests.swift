import Foundation
import XCTest

@testable import Axis

/// Checking the judge against the person looking at the same two photographs.
///
/// The rules here are about not manufacturing a finding: a small sample reports
/// no rate, an unjudged check-in is not a disagreement, and labels produced
/// under different instruments are never pooled.
final class JudgeAgreementTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() {
        super.setUp()
        suiteName = "judge-labels-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    private func label(
        _ id: String,
        person: Direction,
        judge: Direction?,
        judgeId: String? = "gemini:test",
        promptVersion: Int = JudgePrompt.version
    ) -> JudgeLabel {
        JudgeLabel(
            checkInID: id,
            direction: person,
            judgedDirection: judge,
            judgeId: judge == nil ? nil : judgeId,
            promptVersion: promptVersion,
            at: Date()
        )
    }

    private func labels(
        agreeing: Int = 0,
        judgeSaysImprovedPersonSaysUnchanged: Int = 0,
        judgeSaysUnchangedPersonSaysImproved: Int = 0,
        inverted: Int = 0
    ) -> [JudgeLabel] {
        var result: [JudgeLabel] = []
        var index = 0
        func next() -> String { index += 1; return "c\(index)" }

        for _ in 0..<agreeing {
            result.append(label(next(), person: .improved, judge: .improved))
        }
        for _ in 0..<judgeSaysImprovedPersonSaysUnchanged {
            result.append(label(next(), person: .unchanged, judge: .improved))
        }
        for _ in 0..<judgeSaysUnchangedPersonSaysImproved {
            result.append(label(next(), person: .improved, judge: .unchanged))
        }
        for _ in 0..<inverted {
            result.append(label(next(), person: .worse, judge: .improved))
        }
        return result
    }

    // MARK: - The rate

    func testAgreementIsCountedOnlyWhereBothHaveAnOpinion() {
        let report = JudgeAgreement.report(for: [
            label("a", person: .improved, judge: .improved),
            label("b", person: .worse, judge: .worse),
            label("c", person: .improved, judge: nil),
        ])

        XCTAssertEqual(report.total, 2, "an unjudged check-in has nothing to agree with")
        XCTAssertEqual(report.agreed, 2)
        XCTAssertEqual(report.unjudged, 1)
        XCTAssertEqual(report.agreementRate ?? 0, 1.0, accuracy: 0.0001)
    }

    /// An unjudged check-in must not read as a disagreement. Counting it as one
    /// would make a missing key look like an inaccurate model.
    func testAnUnjudgedCheckInIsNotADisagreement() {
        let report = JudgeAgreement.report(for: [
            label("a", person: .improved, judge: nil),
            label("b", person: .worse, judge: nil),
        ])

        XCTAssertEqual(report.total, 0)
        XCTAssertEqual(report.unjudged, 2)
        XCTAssertNil(report.agreementRate)
    }

    func testAnEmptySetReportsNothingRatherThanZeroPercent() {
        let report = JudgeAgreement.report(for: [])

        XCTAssertNil(report.agreementRate)
        XCTAssertEqual(report.headline, "No comparisons have been checked yet.")
        XCTAssertNil(report.notableFinding)
    }

    /// A rate over three samples is noise. Showing it as a finding would invite
    /// someone to switch models on the strength of one disagreement.
    func testASmallSampleReportsNoRate() {
        let report = JudgeAgreement.report(for: labels(agreeing: 3))

        XCTAssertFalse(report.isReportable)
        XCTAssertTrue(report.headline.contains("before a rate means anything"))
        XCTAssertNil(report.notableFinding, "no finding may be drawn from a small sample")
    }

    func testASufficientSampleReportsARate() {
        let report = JudgeAgreement.report(
            for: labels(agreeing: 8, judgeSaysImprovedPersonSaysUnchanged: 2)
        )

        XCTAssertTrue(report.isReportable)
        XCTAssertEqual(report.total, 10)
        XCTAssertEqual(report.agreed, 8)
        XCTAssertTrue(report.headline.contains("80%"))
    }

    // MARK: - Error modes are separated

    /// The error this product most needs to catch: the model claiming progress
    /// the person cannot see.
    func testAClaimedChangeAgainstNoObservedChangeIsCountedAsFalseChange() {
        let report = JudgeAgreement.report(
            for: labels(agreeing: 5, judgeSaysImprovedPersonSaysUnchanged: 5)
        )

        XCTAssertEqual(report.falseChange, 5)
        XCTAssertEqual(report.missedChange, 0)
        XCTAssertNotNil(report.notableFinding)
        XCTAssertTrue(report.notableFinding!.contains("manufactures progress"))
    }

    /// A miss is real but less damaging, and must be reported separately rather
    /// than folded into one accuracy number.
    func testAMissedChangeIsCountedSeparatelyFromAFalseOne() {
        let report = JudgeAgreement.report(
            for: labels(agreeing: 5, judgeSaysUnchangedPersonSaysImproved: 5)
        )

        XCTAssertEqual(report.missedChange, 5)
        XCTAssertEqual(report.falseChange, 0)
        XCTAssertTrue(report.notableFinding!.contains("framed consistently"))
    }

    /// Rare and serious: one of the two is reading the pair backwards.
    func testAnInvertedDirectionIsCalledOutAheadOfEverythingElse() {
        let report = JudgeAgreement.report(for: labels(agreeing: 9, inverted: 1))

        XCTAssertEqual(report.inverted, 1)
        XCTAssertTrue(report.notableFinding!.contains("which direction"))
    }

    func testAHealthySampleHasNoNotableFinding() {
        let report = JudgeAgreement.report(for: labels(agreeing: 12))

        XCTAssertTrue(report.isReportable)
        XCTAssertNil(report.notableFinding, "nothing stood out, so nothing should be claimed")
    }

    // MARK: - The matrix

    func testTheMatrixRecordsEveryPairing() {
        let report = JudgeAgreement.report(for: [
            label("a", person: .improved, judge: .improved),
            label("b", person: .unchanged, judge: .improved),
            label("c", person: .worse, judge: .unclear),
        ])

        XCTAssertEqual(report.matrix[.improved]?[.improved], 1)
        XCTAssertEqual(report.matrix[.improved]?[.unchanged], 1)
        XCTAssertEqual(report.matrix[.unclear]?[.worse], 1)
    }

    // MARK: - Partitioning

    /// The same rule as the verdict cache and the reference epochs: answers
    /// from different instruments are not on one scale. Pooling them would
    /// report an agreement rate for a measurement nobody made.
    func testLabelsArePartitionedByJudgeAndPromptVersion() {
        let mixed = [
            label("a", person: .improved, judge: .improved, judgeId: "gemini:x"),
            label("b", person: .improved, judge: .improved, judgeId: "openai:y"),
            label("c", person: .improved, judge: .improved, judgeId: "gemini:x", promptVersion: 99),
        ]

        let groups = JudgeAgreement.partitioned(mixed)

        XCTAssertEqual(groups.count, 3, "three distinct instruments")
        XCTAssertNotNil(groups["gemini:x@v\(JudgePrompt.version)"])
        XCTAssertNotNil(groups["gemini:x@v99"])
        XCTAssertNotNil(groups["openai:y@v\(JudgePrompt.version)"])
    }

    func testUnjudgedLabelsAreExcludedFromPartitions() {
        let groups = JudgeAgreement.partitioned([
            label("a", person: .improved, judge: nil),
            label("b", person: .improved, judge: .improved),
        ])

        XCTAssertEqual(groups.values.flatMap { $0 }.count, 1)
    }

    // MARK: - Storage

    func testALabelRoundTripsAndSurvivesANewStore() async {
        let account = "labels-\(UUID().uuidString)"
        let store = JudgeLabelStore(accountID: account, defaults: defaults)

        await store.record(label("check-1", person: .improved, judge: .unchanged))

        let reopened = JudgeLabelStore(accountID: account, defaults: defaults)
        let found = await reopened.label(for: "check-1")
        XCTAssertEqual(found?.direction, .improved)
        XCTAssertEqual(found?.judgedDirection, .unchanged)
        XCTAssertEqual(found?.agrees, false)
    }

    /// A person changing their mind is a correction, not a second observation.
    /// Appending would weight that pair double in the rate.
    func testRelabellingReplacesRatherThanAppends() async {
        let store = JudgeLabelStore(accountID: "relabel", defaults: defaults)

        await store.record(label("check-1", person: .improved, judge: .improved))
        await store.record(label("check-1", person: .unchanged, judge: .improved))

        let all = await store.all()
        XCTAssertEqual(all.count, 1)
        XCTAssertEqual(all.first?.direction, .unchanged)

        let report = await store.report()
        XCTAssertEqual(report.total, 1)
    }

    func testLabelsAreScopedPerAccount() async {
        let first = JudgeLabelStore(accountID: "one", defaults: defaults)
        let second = JudgeLabelStore(accountID: "two", defaults: defaults)

        await first.record(label("check-1", person: .improved, judge: .improved))

        let firstAll = await first.all()
        let secondAll = await second.all()
        XCTAssertEqual(firstAll.count, 1)
        XCTAssertTrue(secondAll.isEmpty)
    }

    func testRemovingALabelDropsItFromTheReport() async {
        let store = JudgeLabelStore(accountID: "remove", defaults: defaults)
        await store.record(label("check-1", person: .improved, judge: .improved))

        await store.remove(checkInID: "check-1")

        let report = await store.report()
        XCTAssertEqual(report.total, 0)
    }

    func testClearingEmptiesTheStore() async {
        let store = JudgeLabelStore(accountID: "clear", defaults: defaults)
        await store.record(label("check-1", person: .improved, judge: .improved))

        await store.clear()

        let all = await store.all()
        XCTAssertTrue(all.isEmpty)
    }

    func testLabelsAreReturnedNewestFirst() async {
        let store = JudgeLabelStore(accountID: "ordered", defaults: defaults)
        let older = JudgeLabel(
            checkInID: "old", direction: .improved, judgedDirection: .improved,
            judgeId: "g", promptVersion: 1, at: Date().addingTimeInterval(-1000)
        )
        let newer = JudgeLabel(
            checkInID: "new", direction: .worse, judgedDirection: .worse,
            judgeId: "g", promptVersion: 1, at: Date()
        )

        await store.record(older)
        await store.record(newer)

        let all = await store.all()
        XCTAssertEqual(all.map(\.checkInID), ["new", "old"])
    }

    // MARK: - The label itself

    func testAgreementIsNilWhenThereWasNoVerdict() {
        XCTAssertNil(label("a", person: .improved, judge: nil).agrees)
    }

    func testAgreementIsTrueOnlyForAnExactDirectionMatch() {
        XCTAssertEqual(label("a", person: .improved, judge: .improved).agrees, true)
        XCTAssertEqual(label("a", person: .improved, judge: .unclear).agrees, false)
        XCTAssertEqual(label("a", person: .unchanged, judge: .unchanged).agrees, true)
    }
}
