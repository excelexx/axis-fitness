import Foundation
import XCTest

@testable import Axis

/// Whether the model's confidence means anything.
///
/// The number under test decides whether `VerdictNarrator` states a verdict as
/// a finding or hedges it, so a model that says 0.9 while matching half the
/// time is not merely inaccurate — it is routing wrong answers past the gate
/// that exists to stop them. These tests are about detecting that, and about
/// refusing to claim detection from too small a sample.
final class JudgeCalibrationCurveTests: XCTestCase {

    private func label(
        _ id: String,
        person: Direction,
        model: Direction
    ) -> JudgeLabel {
        JudgeLabel(
            checkInID: id,
            direction: person,
            judgedDirection: model,
            judgeId: "gemini:gemini-3.5-flash-lite",
            promptVersion: JudgePrompt.version,
            at: Date()
        )
    }

    /// `count` comparisons at `confidence`, of which `agreeing` matched.
    private func sample(
        count: Int,
        confidence: Double,
        agreeing: Int,
        prefix: String = "c"
    ) -> (labels: [JudgeLabel], confidences: [String: Double]) {
        var labels: [JudgeLabel] = []
        var confidences: [String: Double] = [:]
        for index in 0..<count {
            let id = "\(prefix)_\(confidence)_\(index)"
            labels.append(
                label(
                    id,
                    person: index < agreeing ? .improved : .unchanged,
                    model: .improved
                )
            )
            confidences[id] = confidence
        }
        return (labels, confidences)
    }

    // MARK: - Binning

    /// A band straddling the threshold would mix claims the app states as
    /// findings with claims it hedges, and the resulting rate would describe
    /// neither.
    func testTheStatableThresholdIsABinEdgeRatherThanInsideABin() {
        XCTAssertTrue(
            JudgeCalibrationCurve.edges.contains(VerdictNarrator.statableThreshold),
            """
            \(VerdictNarrator.statableThreshold) must be a bin boundary; \
            edges are \(JudgeCalibrationCurve.edges)
            """
        )
    }

    func testEachVerdictLandsInExactlyOneBand() {
        let (labels, confidences) = sample(count: 4, confidence: 0.6, agreeing: 2)
        let curve = JudgeCalibrationCurve.build(from: labels, confidences: confidences)

        XCTAssertEqual(curve.total, 4)
        XCTAssertEqual(curve.bins.map(\.total).reduce(0, +), 4)
        XCTAssertEqual(curve.bins.first { $0.lower == 0.5 }?.total, 4)
    }

    /// The top edge is nudged past 1 so a confidence of exactly 1.0 lands in
    /// the top band rather than nowhere at all.
    func testAConfidenceOfExactlyOneIsCounted() {
        let (labels, confidences) = sample(count: 3, confidence: 1.0, agreeing: 3)
        let curve = JudgeCalibrationCurve.build(from: labels, confidences: confidences)

        XCTAssertEqual(curve.total, 3)
        XCTAssertEqual(curve.bins.last?.total, 3)
        XCTAssertEqual(curve.bins.last?.upper, 1.0, "but it is still reported as 100%")
        XCTAssertEqual(curve.bins.last?.label, "85–100%")
    }

    /// A bin holding four verdicts all at 0.51 is not centred at 0.6, and
    /// plotting it there would misstate what the model claimed.
    func testABandIsPlottedAtItsObservedMeanRatherThanItsMidpoint() {
        let (labels, confidences) = sample(count: 4, confidence: 0.51, agreeing: 2)
        let curve = JudgeCalibrationCurve.build(from: labels, confidences: confidences)
        let bin = curve.bins.first { $0.lower == 0.5 }!

        XCTAssertEqual(bin.meanConfidence, 0.51, accuracy: 0.001)
        XCTAssertNotEqual(bin.meanConfidence, 0.6, accuracy: 0.01)
    }

    // MARK: - The gap

    /// The assertion this file exists for.
    func testAnOverconfidentModelIsDetectedAndNamed() throws {
        // Twelve verdicts at 0.92, matching the person half the time.
        let (labels, confidences) = sample(count: 12, confidence: 0.92, agreeing: 6)
        // Padding so the curve clears its overall floor.
        let (more, moreConfidences) = sample(
            count: 10, confidence: 0.6, agreeing: 6, prefix: "pad")

        let curve = JudgeCalibrationCurve.build(
            from: labels + more,
            confidences: confidences.merging(moreConfidences) { first, _ in first }
        )

        let worst = try XCTUnwrap(curve.worstOverconfidence)
        XCTAssertEqual(worst.label, "85–100%")
        XCTAssertEqual(worst.gap ?? 0, 0.42, accuracy: 0.02)
        XCTAssertTrue(curve.summary.contains("overstating certainty"), curve.summary)
        XCTAssertTrue(curve.summary.contains("85–100%"), curve.summary)
    }

    /// Understating is the harmless direction and must not be reported as a
    /// defect.
    func testUnderconfidenceIsNotFlaggedAsOverconfidence() {
        let (labels, confidences) = sample(count: 22, confidence: 0.55, agreeing: 21)
        let curve = JudgeCalibrationCurve.build(from: labels, confidences: confidences)

        XCTAssertNil(curve.worstOverconfidence)
        let bin = curve.bins.first { $0.lower == 0.5 }!
        XCTAssertLessThan(bin.gap ?? 0, 0)
        XCTAssertFalse(curve.summary.contains("overstating"), curve.summary)
    }

    func testAWellCalibratedModelIsReportedAsSuch() {
        let (labels, confidences) = sample(count: 22, confidence: 0.75, agreeing: 17)
        let curve = JudgeCalibrationCurve.build(from: labels, confidences: confidences)

        XCTAssertTrue(curve.isReportable)
        XCTAssertTrue(
            curve.summary.contains("tracked how often you agreed"), curve.summary)
    }

    // MARK: - Refusing to report

    /// One disagreement in three moves the figure by 33 points.
    func testABandBelowItsFloorReportsNoRate() {
        let (labels, confidences) = sample(count: 3, confidence: 0.9, agreeing: 0)
        let curve = JudgeCalibrationCurve.build(from: labels, confidences: confidences)
        let bin = curve.bins.last!

        XCTAssertEqual(bin.total, 3)
        XCTAssertFalse(bin.isReportable)
        XCTAssertTrue(curve.reportableBins.isEmpty)
        XCTAssertNil(
            curve.worstOverconfidence,
            "a band below its floor must not be named as the worst offender")
    }

    func testTheWholeCurveHasItsOwnFloorAboveASingleBands() {
        XCTAssertGreaterThan(
            JudgeCalibrationCurve.minimumUsefulSample,
            JudgeCalibrationCurve.Bin.minimumUsefulSample,
            "a curve needs several populated bands to say more than one rate does")

        let (labels, confidences) = sample(count: 8, confidence: 0.9, agreeing: 2)
        let curve = JudgeCalibrationCurve.build(from: labels, confidences: confidences)

        XCTAssertFalse(curve.isReportable)
        XCTAssertTrue(curve.summary.contains("more before"), curve.summary)
    }

    func testAnEmptyRecordSaysWhatWouldFillIt() {
        let curve = JudgeCalibrationCurve.build(from: [], confidences: [:])

        XCTAssertEqual(curve.total, 0)
        XCTAssertTrue(curve.summary.contains("read verdicts yourself"), curve.summary)
    }

    // MARK: - What cannot be placed

    /// A curve built from half the record while claiming the whole of it is
    /// exactly the quiet omission this instrument is meant to detect.
    func testALabelWithNoRecordedConfidenceIsExcludedAndCounted() {
        let (labels, confidences) = sample(count: 5, confidence: 0.8, agreeing: 3)
        let orphan = label("gone", person: .improved, model: .improved)

        let curve = JudgeCalibrationCurve.build(
            from: labels + [orphan], confidences: confidences)

        XCTAssertEqual(curve.total, 5, "the orphan is not binned")
        XCTAssertEqual(curve.unreadable, 1, "but it is counted")
    }

    /// A reading recorded against a check-in that never produced a verdict has
    /// nothing to be calibrated against.
    func testALabelWithNoModelAnswerIsExcluded() {
        let unjudged = JudgeLabel(
            checkInID: "u",
            direction: .improved,
            judgedDirection: nil,
            judgeId: nil,
            promptVersion: JudgePrompt.version,
            at: Date()
        )

        let curve = JudgeCalibrationCurve.build(
            from: [unjudged], confidences: ["u": 0.8])

        XCTAssertEqual(curve.total, 0)
        XCTAssertEqual(curve.unreadable, 1)
    }

    // MARK: - What it claims to be

    /// A screen presenting this as accuracy would be doing the exact thing the
    /// instrument exists to detect.
    func testTheScopeNoteRefusesTheWordAccurate() {
        let note = JudgeCalibrationCurve.scopeNote.lowercased()

        XCTAssertTrue(note.contains("not against the truth"), note)
        XCTAssertTrue(note.contains("you are also sometimes wrong"), note)
        XCTAssertFalse(
            note.contains("accuracy"),
            "this is calibration against a second opinion, not accuracy")
    }
}
