import Foundation
import XCTest

@testable import Axis

/// Changepoint detection on the reference patch.
///
/// `STATE.md`'s uncontested item 4, and it calls this "the only defence found
/// against silent photometric drift". The control patch is physically constant,
/// so a step in its measured value is an OS update, a lens hand-off or a new
/// learned prior — and every reading after the step is offset from every
/// reading before it.
final class ChangepointTests: XCTestCase {

    private let epoch = Date(timeIntervalSince1970: 1_760_000_000)

    /// Deterministic noise, so a failure reproduces.
    private struct Noise {
        private var state: UInt32
        init(seed: UInt32) { state = seed }
        mutating func gaussian() -> Double {
            func step(_ value: inout UInt32) -> Double {
                value &+= 0x6D2B79F5
                var z = value
                z = (z ^ (z >> 15)) &* (z | 1)
                z ^= z &+ (z ^ (z >> 7)) &* (z | 61)
                return Double((z ^ (z >> 14)) & 0xFFFFFF) / Double(0x1000000)
            }
            let u1 = max(step(&state), 1e-9)
            let u2 = step(&state)
            return (-2 * log(u1)).squareRoot() * cos(2 * Double.pi * u2)
        }
    }

    private func provenance(os: String = "26.1.2", lens: String = "Back Dual Wide")
        -> MeasurementProvenance {
        MeasurementProvenance(
            deviceModel: "iPhone17,2", osVersion: os, appVersion: "1.4.0",
            weightsHash: "abc", lensIdentifier: lens, focalLength35mm: 26,
            capturedAt: epoch, localHour: 10)
    }

    private func point(
        _ index: Int, _ value: Double,
        provenance: MeasurementProvenance? = nil
    ) -> ChangepointDetector.Point {
        ChangepointDetector.Point(
            at: epoch.addingTimeInterval(Double(index) * 86_400),
            value: value, provenance: provenance)
    }

    private func steady(seed: UInt32 = 99, count: Int = 24) -> [ChangepointDetector.Point] {
        var noise = Noise(seed: seed)
        return (0..<count).map { point($0, 0.50 + noise.gaussian() * 0.004) }
    }

    private func stepped(
        seed: UInt32 = 7,
        explained: Bool = true
    ) -> [ChangepointDetector.Point] {
        var noise = Noise(seed: seed)
        var points: [ChangepointDetector.Point] = []
        for index in 0..<12 {
            points.append(point(index, 0.50 + noise.gaussian() * 0.004,
                                provenance: provenance()))
        }
        for index in 12..<24 {
            points.append(point(index, 0.62 + noise.gaussian() * 0.004,
                                provenance: provenance(os: explained ? "26.2.0" : "26.1.2")))
        }
        return points
    }

    // MARK: - Detection

    /// Finding a step here would split a person's history for no reason.
    func testASteadyControlHasNoChangepoints() {
        XCTAssertTrue(ChangepointDetector.detect(steady()).isEmpty)
        XCTAssertEqual(ChangepointDetector.segments(steady()).count, 1)
    }

    func testAPermanentStepIsDetectedAndLocated() throws {
        let found = ChangepointDetector.detect(stepped())
        let first = try XCTUnwrap(found.first)
        XCTAssertLessThanOrEqual(abs(first.index - 12), 1)
        XCTAssertEqual(abs(first.shift), 0.12, accuracy: 0.01)
    }

    /// The whole value of the composition: a step that coincides with an OS
    /// change is explained, and an unexplained one is the more worrying case.
    func testAStepIsExplainedByTheProvenance() throws {
        let first = try XCTUnwrap(ChangepointDetector.detect(stepped()).first)
        XCTAssertTrue(first.isExplained)
        XCTAssertTrue(first.explanation.contains(.osVersionChanged))
        XCTAssertTrue(ChangepointDetector.message(for: first).contains("camera"))
    }

    func testAnUnexplainedStepSaysLess() throws {
        let first = try XCTUnwrap(
            ChangepointDetector.detect(stepped(explained: false)).first)
        XCTAssertFalse(first.isExplained)
        XCTAssertTrue(ChangepointDetector.message(for: first).contains("cannot tell"))
    }

    /// Binary segmentation on a constant null splits a slow ramp exactly as
    /// happily as a step, and they are different findings: a step is
    /// instrumental, a ramp is the shape a real slow change makes. Cutting at a
    /// ramp discards real history to defend against an artefact that is not
    /// there.
    func testASlowDriftIsNotMistakenForAStep() {
        var noise = Noise(seed: 3)
        let drifting = (0..<24).map {
            point($0, 0.50 + Double($0) * 0.001 + noise.gaussian() * 0.004)
        }
        XCTAssertTrue(ChangepointDetector.detect(drifting).isEmpty)
    }

    func testTheRampModelIsWhatDistinguishesThem() {
        var noise = Noise(seed: 3)
        let drifting = (0..<24).map {
            point($0, 0.50 + Double($0) * 0.001 + noise.gaussian() * 0.004)
        }.map(\.value)
        XCTAssertLessThan(
            ChangepointDetector.linearResidualVariance(drifting),
            ChangepointDetector.twoMeansResidualVariance(drifting, splitAt: 12))

        let jumped = stepped().map(\.value)
        XCTAssertGreaterThan(
            ChangepointDetector.linearResidualVariance(jumped),
            ChangepointDetector.twoMeansResidualVariance(jumped, splitAt: 12)
                * ChangepointDetector.minimumAdvantageOverRamp)
    }

    // MARK: - Segments

    func testASteppedSeriesIsSplitInTwo() {
        XCTAssertEqual(ChangepointDetector.segments(stepped()).count, 2)
    }

    /// Only the most recent segment may be compared against a new reading.
    func testTheCurrentSegmentIsTheLatestOne() throws {
        let current = try XCTUnwrap(ChangepointDetector.currentSegment(stepped()))
        XCTAssertGreaterThan(current.lowerBound, 10)
        XCTAssertEqual(current.upperBound, 24)
    }

    func testSegmentsTileTheSeriesWithNoGaps() {
        let points = stepped()
        XCTAssertEqual(
            ChangepointDetector.segments(points).reduce(0) { $0 + $1.count },
            points.count)
    }

    // MARK: - Refusals

    func testAShortSeriesYieldsNothingRatherThanGuessing() {
        XCTAssertTrue(ChangepointDetector.detect(Array(steady().prefix(6))).isEmpty)
        XCTAssertTrue(ChangepointDetector.segments([]).isEmpty)
    }

    func testAConstantSeriesCannotBeSplit() {
        XCTAssertNil(ChangepointDetector.bestSplit((0..<20).map { point($0, 0.5) }))
    }

    /// A false changepoint splits a person's history and orphans their
    /// baseline, which is far worse than reporting through a small step — so
    /// the threshold is set by the asymmetry of harms, not a p-value.
    func testTheThresholdIsDeliberatelyHigh() {
        XCTAssertGreaterThanOrEqual(ChangepointDetector.minimumStrength, 3)
        XCTAssertGreaterThan(ChangepointDetector.minimumAdvantageOverRamp, 1)
    }
}
