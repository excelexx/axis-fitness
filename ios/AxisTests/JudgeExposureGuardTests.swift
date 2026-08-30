import XCTest

@testable import Axis

/// The exposure gate, built from a measurement rather than a hunch.
///
/// `brownfield/benchmarks/results/2026-08-30-judge-trials.md`: exposure was the
/// only acquisition confound that produced a false positive, 1/5, reproduced
/// across two runs. These tests pin the thresholds that finding chose, and pin
/// the balance the gate has to hold — refusing a check-in is a real cost, so it
/// must not fire on ordinary variation.
final class JudgeExposureGuardTests: XCTestCase {

    /// Uses the same renderer as the live trials, so a threshold tested here is
    /// the threshold measured there.
    private func image(brightness: Double, seed: UInt64 = 42) -> Data {
        SyntheticSubject.jpeg(.init(seed: seed, brightness: brightness))
    }

    // MARK: - Measuring luma

    func testMeanLumaIsHigherForABrighterImage() throws {
        let dim = try XCTUnwrap(JudgeExposureGuard.meanLuma(image(brightness: 0.7)))
        let bright = try XCTUnwrap(JudgeExposureGuard.meanLuma(image(brightness: 1.2)))

        XCTAssertGreaterThan(bright, dim)
    }

    func testMeanLumaIsWithinRange() throws {
        for brightness in [0.4, 0.8, 1.0, 1.3] {
            let luma = try XCTUnwrap(JudgeExposureGuard.meanLuma(image(brightness: brightness)))
            XCTAssertTrue((0...1).contains(luma), "luma \(luma) out of range at \(brightness)")
        }
    }

    /// The same bytes must read the same. A guard that drifts would refuse
    /// pairs unpredictably.
    func testMeanLumaIsStableForIdenticalBytes() throws {
        let data = image(brightness: 1.0)
        let first = try XCTUnwrap(JudgeExposureGuard.meanLuma(data))
        let second = try XCTUnwrap(JudgeExposureGuard.meanLuma(data))

        XCTAssertEqual(first, second, accuracy: 0.0001)
    }

    func testGarbageBytesProduceNoReading() {
        XCTAssertNil(JudgeExposureGuard.meanLuma(Data("not a jpeg".utf8)))
        XCTAssertNil(JudgeExposureGuard.meanLuma(Data()))
    }

    /// A guard that cannot read the images must not refuse the pair. Failing
    /// open is correct here: the cost of a missed warning is a caveat, and the
    /// cost of a false refusal is a comparison the person wanted.
    func testAnUnreadablePairProducesNoAssessment() {
        XCTAssertNil(
            JudgeExposureGuard.assess(
                baseline: Data("junk".utf8), current: image(brightness: 1.0)
            )
        )
    }

    // MARK: - The ratio

    func testTheRatioIsScaleFreeAndOrderIndependent() {
        let brighter = JudgeExposureGuard.Reading(baseline: 0.4, current: 0.8)
        let darker = JudgeExposureGuard.Reading(baseline: 0.8, current: 0.4)

        XCTAssertEqual(brighter.ratio, 2.0, accuracy: 0.0001)
        XCTAssertEqual(
            darker.ratio, 2.0, accuracy: 0.0001,
            "the ratio must not depend on which photo came first"
        )
        XCTAssertGreaterThan(brighter.delta, 0)
        XCTAssertLessThan(darker.delta, 0, "the signed delta still records direction")
    }

    /// A 0.05 absolute difference means something very different at 0.1 luma
    /// than at 0.8, which is why the threshold is a ratio.
    func testTheSameAbsoluteDeltaGivesDifferentRatiosAtDifferentLevels() {
        let dark = JudgeExposureGuard.Reading(baseline: 0.10, current: 0.15)
        let light = JudgeExposureGuard.Reading(baseline: 0.70, current: 0.75)

        XCTAssertEqual(dark.delta, light.delta, accuracy: 0.0001)
        XCTAssertGreaterThan(dark.ratio, light.ratio)
    }

    func testANearBlackPairDoesNotDivideByZero() {
        let reading = JudgeExposureGuard.Reading(baseline: 0.0, current: 0.5)
        XCTAssertFalse(reading.ratio.isNaN)

        let both = JudgeExposureGuard.Reading(baseline: 0.0, current: 0.0)
        XCTAssertEqual(both.ratio, 1, "two black frames are not a lighting difference")
    }

    // MARK: - The thresholds

    func testAnIdenticalPairIsAcceptable() throws {
        let data = image(brightness: 1.0)
        let assessment = try XCTUnwrap(JudgeExposureGuard.assess(baseline: data, current: data))

        guard case .acceptable = assessment else {
            return XCTFail("identical images were not acceptable: \(assessment)")
        }
        XCTAssertTrue(assessment.shouldSend)
        XCTAssertNil(assessment.message)
    }

    /// Ordinary variation between two mornings must pass. A gate that refuses
    /// this would cost more check-ins than it saves.
    func testASmallExposureDifferenceIsAcceptable() throws {
        let assessment = try XCTUnwrap(
            JudgeExposureGuard.assess(
                baseline: image(brightness: 1.0),
                current: image(brightness: 1.06)
            )
        )

        guard case .acceptable = assessment else {
            return XCTFail("a 6% difference should pass: \(assessment)")
        }
    }

    func testTheAdvisoryBandWarnsButStillSends() {
        let reading = JudgeExposureGuard.Reading(baseline: 0.50, current: 0.62)
        let assessment = JudgeExposureGuard.assess(reading)

        guard case .advisory(_, let message) = assessment else {
            return XCTFail("expected an advisory, got \(assessment)")
        }
        XCTAssertTrue(assessment.shouldSend, "an advisory must not cost the comparison")
        XCTAssertTrue(message.contains("brighter"), "got: \(message)")
    }

    func testAnExtremeDifferenceRefusesAndExplainsWhy() {
        let reading = JudgeExposureGuard.Reading(baseline: 0.30, current: 0.75)
        let assessment = JudgeExposureGuard.assess(reading)

        guard case .refuse(_, let message) = assessment else {
            return XCTFail("expected a refusal, got \(assessment)")
        }
        XCTAssertFalse(assessment.shouldSend)
        // The check-in is not lost, and the message has to say so.
        XCTAssertTrue(message.contains("saved"), "got: \(message)")
        XCTAssertTrue(message.contains("light"), "the reason must be stated: \(message)")
    }

    func testARefusalReadsTheSameInEitherDirection() {
        let brighter = JudgeExposureGuard.assess(
            JudgeExposureGuard.Reading(baseline: 0.30, current: 0.75)
        )
        let darker = JudgeExposureGuard.assess(
            JudgeExposureGuard.Reading(baseline: 0.75, current: 0.30)
        )

        guard case .refuse = brighter, case .refuse = darker else {
            return XCTFail("a large difference must refuse whichever photo is brighter")
        }
    }

    // MARK: - Threshold ordering

    /// Advisory must sit below refusal, or the advisory band is unreachable and
    /// every warning becomes a refusal.
    func testTheAdvisoryThresholdIsBelowTheRefusalThreshold() {
        XCTAssertLessThan(JudgeExposureGuard.advisoryRatio, JudgeExposureGuard.refusalRatio)
        XCTAssertGreaterThan(JudgeExposureGuard.advisoryRatio, 1.0)
    }

    /// Pinned so a later change is deliberate rather than incidental.
    ///
    /// It must sit **below** the measured luma ratio of the failing pair. The
    /// first version was set from the renderer's brightness parameter (1.22)
    /// rather than from measured luma (1.13) — clamping compresses one into the
    /// other — and the gate was blind to the exact pair it existed for.
    func testTheAdvisoryThresholdSitsBelowTheMeasuredFailurePoint() throws {
        let pair = SyntheticSubject.illuminationPair()
        let reading = try XCTUnwrap(
            JudgeExposureGuard.read(baseline: pair.0, current: pair.1)
        )

        XCTAssertLessThan(
            JudgeExposureGuard.advisoryRatio, reading.ratio,
            """
            The threshold (\(JudgeExposureGuard.advisoryRatio)) is above the measured \
            failing pair (\(reading.ratio)), so the gate cannot see the case it was \
            built for.
            """
        )
    }

    /// And not so low that an identical pair trips it.
    func testTheAdvisoryThresholdIsAboveNoise() throws {
        let data = image(brightness: 1.0)
        let reading = try XCTUnwrap(JudgeExposureGuard.read(baseline: data, current: data))

        XCTAssertEqual(reading.ratio, 1.0, accuracy: 0.001)
        XCTAssertGreaterThan(JudgeExposureGuard.advisoryRatio, 1.02)
    }

    /// The refusal threshold is deliberately far above the measured failure. A
    /// gate tuned to catch that one case in five would refuse a large share of
    /// honest check-ins.
    func testTheRefusalThresholdIsWellAboveTheMeasuredFailurePoint() {
        XCTAssertGreaterThan(JudgeExposureGuard.refusalRatio, 1.4)
    }

    // MARK: - The measured case

    /// The exact pair from the trial: same subject, +22% brightness. It should
    /// warn — that is the band it falls in — and it must not refuse, because
    /// four times in five the model got it right and the comparison was worth
    /// making.
    func testTheMeasuredFailurePairWarnsRatherThanRefuses() throws {
        let pair = SyntheticSubject.illuminationPair()
        let assessment = try XCTUnwrap(
            JudgeExposureGuard.assess(baseline: pair.0, current: pair.1)
        )

        XCTAssertTrue(
            assessment.shouldSend,
            "the measured pair was judged correctly 4 times in 5 — refusing it costs more than it saves"
        )
        guard case .advisory = assessment else {
            return XCTFail("expected an advisory on the measured pair, got \(assessment)")
        }
    }

    /// The other three trial conditions produced no false positives, so none of
    /// them should be caught by an exposure gate.
    func testTheConfoundsThatPassedAreNotCaughtByThisGate() throws {
        for (name, pair) in [
            ("distance", SyntheticSubject.distancePair()),
            ("pose", SyntheticSubject.posePair()),
            ("identical", SyntheticSubject.identicalPair()),
        ] {
            let assessment = try XCTUnwrap(
                JudgeExposureGuard.assess(baseline: pair.0, current: pair.1)
            )
            XCTAssertTrue(
                assessment.shouldSend,
                "\(name) produced no false positives in the trial and must not be refused here"
            )
        }
    }

    // MARK: - Diagnostics

    func testTheNewOutcomeIsAFailureWithARemedy() {
        XCTAssertTrue(JudgeDiagnosticEntry.Outcome.notComparable.isFailure)
        XCTAssertNotNil(JudgeDiagnosticEntry.Outcome.notComparable.remedy)
        XCTAssertFalse(JudgeDiagnosticEntry.Outcome.notComparable.label.isEmpty)
    }
}
