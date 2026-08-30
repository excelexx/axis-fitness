import Foundation
import XCTest

@testable import Axis

/// The sequence of verdicts, and the claims it refuses to make.
///
/// Most of these tests assert an absence. A chart of four points from an
/// instrument with no validated relationship to reality invites a trend line, a
/// projection and an "improving" summary, and each of those would manufacture
/// exactly the confident wrong answer the product is built to avoid. The tests
/// that matter here pin what the timeline will not say.
final class JudgeTimelineTests: XCTestCase {

    private func item(
        checkIn: String,
        target: String = "t_1",
        label: String = "Left cheek",
        goal: TargetGoal = .decrease,
        direction: Direction = .improved,
        magnitude: Magnitude? = .slight,
        confidence: Double = 0.7,
        daysAgo: Int
    ) -> JudgeReviewItem {
        let now = Date(timeIntervalSince1970: 1_790_000_000)
        return JudgeReviewItem(
            checkInID: checkIn,
            targetID: target,
            targetLabel: label,
            goal: goal,
            verdict: Verdict(
                direction: direction, magnitude: magnitude, confidence: confidence,
                evidence: [], confounds: []),
            judgeId: "gemini:gemini-3.5-flash-lite",
            promptVersion: JudgePrompt.version,
            currentAt: now.addingTimeInterval(TimeInterval(-daysAgo * 86_400)),
            referenceAt: now.addingTimeInterval(-120 * 86_400),
            currentBlobID: "blob_\(checkIn)",
            referenceBlobID: "blob_ref"
        )
    }

    // MARK: - Grouping and order

    func testOneTimelinePerTargetOldestPointFirst() {
        let timelines = JudgeTimeline.build(
            from: [
                item(checkIn: "a", target: "t_1", daysAgo: 1),
                item(checkIn: "b", target: "t_1", daysAgo: 30),
                item(checkIn: "c", target: "t_2", label: "Chin", daysAgo: 10),
            ],
            labels: [:]
        )

        XCTAssertEqual(timelines.count, 2)
        let cheek = timelines.first { $0.targetID == "t_1" }!
        XCTAssertEqual(
            cheek.points.map(\.checkInID), ["b", "a"], "a sequence reads left to right")
    }

    /// A target somebody stopped tracking in April should not sit above the one
    /// they photographed yesterday.
    func testTimelinesAreOrderedByMostRecentActivity() {
        let timelines = JudgeTimeline.build(
            from: [
                item(checkIn: "old", target: "t_stale", label: "Stale", daysAgo: 200),
                item(checkIn: "new", target: "t_live", label: "Live", daysAgo: 1),
            ],
            labels: [:]
        )

        XCTAssertEqual(timelines.map(\.targetLabel), ["Live", "Stale"])
    }

    // MARK: - Horizontal placement

    /// Index spacing would draw three check-ins in one week and one six months
    /// later as four evenly spaced marks — a picture of a different history.
    func testPointsAreSpacedByDateRatherThanByIndex() {
        let timeline = JudgeTimeline.build(
            from: [
                item(checkIn: "a", daysAgo: 100),
                item(checkIn: "b", daysAgo: 99),
                item(checkIn: "c", daysAgo: 0),
            ],
            labels: [:]
        ).first!

        let positions = timeline.points.map { timeline.position(of: $0) }
        XCTAssertEqual(positions[0], 0, accuracy: 0.001)
        XCTAssertEqual(positions[1], 0.01, accuracy: 0.001)
        XCTAssertEqual(positions[2], 1, accuracy: 0.001)
        XCTAssertLessThan(
            positions[1], 0.1,
            "two check-ins a day apart must not be drawn a third of the chart apart")
    }

    /// With no span to divide by, everything would land on the left edge.
    func testASinglePointIsCentredRatherThanPinnedToTheEdge() {
        let timeline = JudgeTimeline.build(
            from: [item(checkIn: "only", daysAgo: 5)], labels: [:]).first!

        XCTAssertEqual(timeline.position(of: timeline.points[0]), 0.5, accuracy: 0.001)
    }

    func testSameDayPointsAreCentredRatherThanStacked() {
        let timeline = JudgeTimeline.build(
            from: [item(checkIn: "a", daysAgo: 3), item(checkIn: "b", daysAgo: 3)],
            labels: [:]
        ).first!

        for point in timeline.points {
            XCTAssertEqual(timeline.position(of: point), 0.5, accuracy: 0.001)
        }
    }

    // MARK: - Vertical placement

    func testTowardTheGoalIsPositiveAndAwayIsNegative() {
        let improved = JudgeTimeline.build(
            from: [item(checkIn: "a", direction: .improved, daysAgo: 1)], labels: [:]
        ).first!.points[0]
        let worse = JudgeTimeline.build(
            from: [item(checkIn: "a", direction: .worse, daysAgo: 1)], labels: [:]
        ).first!.points[0]

        XCTAssertGreaterThan(improved.axis, 0)
        XCTAssertLessThan(worse.axis, 0)
        XCTAssertEqual(improved.axis, -worse.axis, accuracy: 0.001)
    }

    func testMagnitudeSetsTheDistanceFromTheMidline() {
        let sizes: [Magnitude?] = [.slight, .noticeable, .major]
        let axes = sizes.map { magnitude in
            JudgeTimeline.build(
                from: [item(checkIn: "a", magnitude: magnitude, daysAgo: 1)], labels: [:]
            ).first!.points[0].axis
        }

        XCTAssertEqual(axes, axes.sorted(), "bigger claims sit further out")
        XCTAssertLessThanOrEqual(axes.last!, 1.0, "and never leave the chart")
    }

    /// "Nothing moved" and "I cannot say" are different statements. Placing
    /// them at different heights would imply an ordering between them that does
    /// not exist, so they share a position and are distinguished by drawing.
    func testUnchangedAndUnclearShareThePositionAndDifferInDrawing() {
        let unchanged = JudgeTimeline.build(
            from: [item(checkIn: "a", direction: .unchanged, daysAgo: 1)], labels: [:]
        ).first!.points[0]
        let unclear = JudgeTimeline.build(
            from: [item(checkIn: "a", direction: .unclear, magnitude: nil, daysAgo: 1)],
            labels: [:]
        ).first!.points[0]

        XCTAssertEqual(unchanged.axis, 0)
        XCTAssertEqual(unclear.axis, 0)
        XCTAssertFalse(unclear.isStatable, "an unclear verdict is never a finding")
    }

    // MARK: - Certainty

    /// A row of filled dots would read as a row of results.
    func testAClaimBelowTheStatableThresholdIsNotDrawnAsAFinding() {
        let weak = JudgeTimeline.build(
            from: [
                item(
                    checkIn: "a", direction: .improved,
                    confidence: VerdictNarrator.statableThreshold - 0.01, daysAgo: 1)
            ],
            labels: [:]
        ).first!.points[0]
        let strong = JudgeTimeline.build(
            from: [
                item(
                    checkIn: "a", direction: .improved,
                    confidence: VerdictNarrator.statableThreshold, daysAgo: 1)
            ],
            labels: [:]
        ).first!.points[0]

        XCTAssertFalse(weak.isStatable)
        XCTAssertTrue(strong.isStatable)
    }

    // MARK: - The person's reading

    func testAReadingIsAttachedToItsPoint() {
        let timeline = JudgeTimeline.build(
            from: [item(checkIn: "a", direction: .improved, daysAgo: 1)],
            labels: ["a": .unchanged]
        ).first!

        XCTAssertEqual(timeline.points[0].reading, .unchanged)
        XCTAssertEqual(timeline.points[0].agrees, false)
        XCTAssertEqual(timeline.differed, 1)
        XCTAssertEqual(timeline.read, 1)
    }

    /// Nil and false are different, and a chart that conflated them would draw
    /// every unread verdict as agreement.
    func testAnUnreadPointHasNoAgreementRatherThanDisagreement() {
        let timeline = JudgeTimeline.build(
            from: [item(checkIn: "a", daysAgo: 1)], labels: [:]).first!

        XCTAssertNil(timeline.points[0].agrees)
        XCTAssertEqual(timeline.differed, 0)
        XCTAssertEqual(timeline.read, 0)
    }

    // MARK: - What the summary refuses to say

    /// The temptation is "3 of 5 improved". It is wrong twice over: each
    /// verdict is against the same reference rather than the one before it, so
    /// they are not increments to be summed; and counting outcomes from an
    /// unvalidated instrument produces a statistic with the shape of evidence
    /// and none of the substance.
    func testTheSummaryMakesNoClaimAboutDirection() {
        let timeline = JudgeTimeline.build(
            from: [
                item(checkIn: "a", direction: .improved, daysAgo: 40),
                item(checkIn: "b", direction: .improved, daysAgo: 20),
                item(checkIn: "c", direction: .improved, daysAgo: 1),
            ],
            labels: [:]
        ).first!

        let summary = timeline.summary
        for claim in [
            "improv", "better", "worse", "trend", "progress", "on track", "%",
        ] {
            XCTAssertFalse(
                summary.lowercased().contains(claim),
                "\"\(claim)\" is a direction claim: \(summary)")
        }
        XCTAssertTrue(summary.contains("3 comparisons"), summary)
        XCTAssertTrue(
            summary.contains("same reference"),
            "the reader has to know these are not increments: \(summary)")
    }

    func testTheSummaryHandlesEveryShape() {
        XCTAssertEqual(
            JudgeTimeline(targetID: "t", targetLabel: "L", goal: .decrease, points: [])
                .summary,
            "No verdicts yet.")

        let oneDay = JudgeTimeline.build(
            from: [item(checkIn: "a", daysAgo: 4), item(checkIn: "b", daysAgo: 4)],
            labels: [:]
        ).first!
        XCTAssertEqual(oneDay.summary, "2 comparisons, all on one day.")

        let months = JudgeTimeline.build(
            from: [item(checkIn: "a", daysAgo: 200), item(checkIn: "b", daysAgo: 1)],
            labels: [:]
        ).first!
        XCTAssertTrue(months.summary.contains("months"), months.summary)
    }

    func testAnEmptyTimelineHasNoSpan() {
        let empty = JudgeTimeline(
            targetID: "t", targetLabel: "L", goal: .decrease, points: [])

        XCTAssertTrue(empty.isEmpty)
        XCTAssertNil(empty.span)
    }
}
