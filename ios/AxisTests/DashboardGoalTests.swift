import XCTest
@testable import Axis

final class DashboardGoalTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 2_000_000_000)
    private var target: FaceTarget {
        FaceTarget(id: "acne", label: "Reduce acne", goal: .decrease, createdAt: start, cadenceDays: 7, category: .acne)
    }
    private func check(_ seq: Int, day: Double, direction: Direction? = nil, confidence: Double = 0.9, epoch: Int = 0) -> FaceCheckIn {
        FaceCheckIn(id: "c\(seq)", targetId: target.id, seq: seq, at: start.addingTimeInterval(day * 86_400), blobId: "b\(seq)",
                    verdict: direction.map { Verdict(direction: $0, magnitude: .noticeable, confidence: confidence, evidence: [], confounds: []) },
                    referenceId: seq == 0 ? nil : "c0", referenceEpoch: epoch)
    }
    func testEmptyAndOneScanBuildBaselineWithoutClaimingProgress() {
        XCTAssertEqual(SkinGoalProgress(target: target, checkIns: []).state, .needsBaseline)
        XCTAssertEqual(SkinGoalProgress(target: target, checkIns: [check(0, day: 0)]).state, .building)
    }
    func testOneGoodComparisonIsNotATrend() {
        let result = SkinGoalProgress(target: target, checkIns: [check(0, day: 0), check(1, day: 7, direction: .improved)])
        XCTAssertEqual(result.state, .building)
    }
    func testRepeatedComparableAcneImprovementsEarnQualifiedTrend() {
        let result = SkinGoalProgress(target: target, checkIns: [check(2, day: 14, direction: .improved), check(0, day: 0), check(1, day: 7, direction: .improved)])
        XCTAssertEqual(result.state, .improving)
        XCTAssertEqual(result.title, "Visible blemishes trending down")
        XCTAssertFalse(result.title.contains("%"))
    }
    func testWorseningAndFlatAreNotImprovement() {
        for (direction, state) in [(Direction.worse, SkinGoalProgress.State.worsening), (.unchanged, .steady)] {
            XCTAssertEqual(SkinGoalProgress(target: target, checkIns: [check(0, day: 0), check(1, day: 7, direction: direction), check(2, day: 14, direction: direction)]).state, state)
        }
    }
    func testUncertainLatestCannotReuseAnOldImprovementClaim() {
        let previous = [check(0, day: 0), check(1, day: 7, direction: .improved), check(2, day: 14, direction: .improved)]
        for latest in [check(3, day: 21), check(3, day: 21, direction: .unclear), check(3, day: 21, direction: .improved, confidence: 0.2)] {
            XCTAssertEqual(SkinGoalProgress(target: target, checkIns: previous + [latest]).state, .uncertain)
        }
    }
    func testSameDayRetakesAreNotIndependentEvidence() {
        XCTAssertEqual(SkinGoalProgress(target: target, checkIns: [check(0, day: 0), check(1, day: 7, direction: .improved), check(2, day: 7.001, direction: .improved)]).state, .building)
        XCTAssertEqual(SkinGoalProgress(target: target, checkIns: [check(0, day: 0), check(1, day: 0.1, direction: .improved), check(2, day: 0.2, direction: .improved)]).state, .uncertain)
    }
    func testNewReferenceDoesNotPoolOldTrend() {
        let result = SkinGoalProgress(target: target, checkIns: [check(0, day: 0), check(1, day: 7, direction: .improved), check(2, day: 14, direction: .improved, epoch: 1)])
        XCTAssertEqual(result.state, .building)
    }
    func testNextScanUsesEarliestGoalCadenceAndRequiresBaselineFirst() {
        var quick = target; quick.id = "quick"; quick.cadenceDays = 3
        let goals = [FacePhotoCollection(target: target, checkIns: [check(0, day: 0)]), FacePhotoCollection(target: quick, checkIns: [check(0, day: 0)])]
        let next = SkinNextCheckIn(goals: goals, latestScan: start)
        XCTAssertFalse(next.isDue(at: start.addingTimeInterval(2 * 86_400)))
        XCTAssertTrue(next.isDue(at: start.addingTimeInterval(3 * 86_400)))
        XCTAssertTrue(SkinNextCheckIn(goals: [FacePhotoCollection(target: target, checkIns: [])], latestScan: start).needsBaseline)
    }
    func testNoGoalUsesWeeklyScanRhythmWithoutInventingAGoal() {
        let next = SkinNextCheckIn(goals: [], latestScan: start)
        XCTAssertFalse(next.needsBaseline)
        XCTAssertFalse(next.isDue(at: start.addingTimeInterval(6 * 86_400)))
        XCTAssertTrue(next.isDue(at: start.addingTimeInterval(7 * 86_400)))
        XCTAssertTrue(SkinNextCheckIn(goals: [], latestScan: nil).needsBaseline)
    }
}
