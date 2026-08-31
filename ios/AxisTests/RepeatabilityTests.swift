import Foundation
import XCTest

@testable import Axis

/// The repeatability surface: harvesting noise, reporting change, and grading
/// the quality gate against what it collected.
///
/// The negative controls carry most of the weight here. Every type in this
/// surface exists to be able to return an unwelcome answer — `notPredictive`,
/// `inverted`, `withinNoise`, `notEstablished` — and an instrument that can
/// only ever agree with you is not an instrument.
final class RepeatabilityTests: XCTestCase {

    private let epoch = Date(timeIntervalSince1970: 1_760_000_000)

    /// Deterministic, so a failure reproduces.
    private struct Random {
        private var state: UInt32
        init(seed: UInt32) { state = seed }
        mutating func next() -> Double {
            state &+= 0x6D2B79F5
            var z = state
            z = (z ^ (z >> 15)) &* (z | 1)
            z ^= z &+ (z ^ (z >> 7)) &* (z | 61)
            return Double((z ^ (z >> 14)) & 0xFFFFFF) / Double(0x1000000)
        }
        mutating func gaussian() -> Double {
            let u1 = max(next(), 1e-9)
            return (-2 * log(u1)).squareRoot() * cos(2 * Double.pi * next())
        }
    }

    private func pairs(
        count: Int,
        sigma: Double,
        seed: UInt32,
        clean: Bool = true,
        interval: TimeInterval = 60
    ) -> [PersonalNoise.Pair] {
        var random = Random(seed: seed)
        return (0..<count).map { index in
            let truth = 50 + random.gaussian() * 10
            let at = epoch.addingTimeInterval(Double(index) * 86_400)
            return PersonalNoise.Pair(
                firstAt: at,
                secondAt: at.addingTimeInterval(interval),
                first: ["redness": truth + random.gaussian() * sigma],
                second: ["redness": truth + random.gaussian() * sigma],
                bothCapturesClean: clean)
        }
    }

    // MARK: - Harvest policy

    private var ready: NoiseHarvest.Context {
        NoiseHarvest.Context(priorCaptureCount: 10, usablePairCount: 0)
    }

    func testTheAskIsSampledRatherThanAlwaysOn() {
        XCTAssertEqual(
            NoiseHarvest.decide(
                context: ready, firstCaptureIsUsable: true, now: epoch, roll: 0.01),
            .ask)
        XCTAssertEqual(
            NoiseHarvest.decide(
                context: ready, firstCaptureIsUsable: true, now: epoch, roll: 0.99),
            .skipNotSampled)
    }

    /// Each refusal has its own case rather than collapsing to false, because a
    /// policy that silently never fires is otherwise indistinguishable from one
    /// that works.
    func testEveryRefusalSaysWhy() {
        XCTAssertEqual(
            NoiseHarvest.decide(
                context: NoiseHarvest.Context(priorCaptureCount: 99, optedOut: true),
                firstCaptureIsUsable: true, now: epoch, roll: 0),
            .skipOptedOut)
        XCTAssertEqual(
            NoiseHarvest.decide(
                context: NoiseHarvest.Context(priorCaptureCount: 1),
                firstCaptureIsUsable: true, now: epoch, roll: 0),
            .skipTooEarly(priorCaptures: 1, needed: 3))
        XCTAssertEqual(
            NoiseHarvest.decide(
                context: NoiseHarvest.Context(priorCaptureCount: 99, usablePairCount: 20),
                firstCaptureIsUsable: true, now: epoch, roll: 0),
            .skipTargetReached(pairs: 20))
        XCTAssertEqual(
            NoiseHarvest.decide(
                context: ready, firstCaptureIsUsable: false, now: epoch, roll: 0),
            .skipFirstCaptureUnusable)
    }

    func testCooldownIsRespected() {
        let recent = NoiseHarvest.Context(
            priorCaptureCount: 10, lastAskedAt: epoch.addingTimeInterval(-3600))
        guard case .skipCooldown = NoiseHarvest.decide(
            context: recent, firstCaptureIsUsable: true, now: epoch, roll: 0) else {
            return XCTFail("expected a cooldown skip")
        }
    }

    /// A duplicate of a frame that could not be measured measures nothing, and
    /// spending the friction budget on it is worse than not asking.
    func testAnUnusableFirstCaptureIsNeverDuplicated() {
        XCTAssertFalse(
            NoiseHarvest.decide(
                context: ready, firstCaptureIsUsable: false, now: epoch, roll: 0).shouldAsk)
    }

    func testDisabledPolicyNeverAsks() {
        XCTAssertFalse(
            NoiseHarvest.decide(
                context: ready, policy: .disabled,
                firstCaptureIsUsable: true, now: epoch, roll: 0).shouldAsk)
    }

    // MARK: - Personal noise

    func testRecoversAKnownStandardError() throws {
        let estimate = try XCTUnwrap(
            PersonalNoise.estimate(measurand: "redness", from: pairs(count: 400, sigma: 3, seed: 11)))
        XCTAssertEqual(estimate.sem, 3.0, accuracy: 0.3)
        XCTAssertLessThanOrEqual(estimate.semLowerBound, 3.0)
        XCTAssertGreaterThanOrEqual(estimate.semUpperBound, 3.0)
    }

    /// nil rather than a number. That nil is the difference between
    /// `withinNoise` and `notEstablished` downstream, and collapsing it would
    /// let the app claim it had measured something it had not.
    func testRefusesRatherThanGuessing() {
        XCTAssertNil(
            PersonalNoise.estimate(measurand: "redness", from: pairs(count: 4, sigma: 3, seed: 5)))
        XCTAssertNil(
            PersonalNoise.estimate(
                measurand: "redness", from: pairs(count: 30, sigma: 3, seed: 5, clean: false)))
        XCTAssertNil(
            PersonalNoise.estimate(
                measurand: "redness", from: pairs(count: 30, sigma: 3, seed: 5, interval: 86_400)))
        XCTAssertNil(
            PersonalNoise.estimate(
                measurand: "absent", from: pairs(count: 30, sigma: 3, seed: 5)))
    }

    func testANoisierPersonGetsALargerEstimate() throws {
        let quiet = try XCTUnwrap(
            PersonalNoise.estimate(measurand: "redness", from: pairs(count: 300, sigma: 1, seed: 21)))
        let loud = try XCTUnwrap(
            PersonalNoise.estimate(measurand: "redness", from: pairs(count: 300, sigma: 6, seed: 22)))
        XCTAssertLessThan(quiet.sem, loud.sem)
    }

    /// The scope travels with the estimate. A within-session figure quoted as
    /// if it were between-day would understate the noise floor and make every
    /// change look significant.
    func testScopeAndItsCaveatAreCarried() throws {
        let estimate = try XCTUnwrap(
            PersonalNoise.estimate(measurand: "redness", from: pairs(count: 100, sigma: 3, seed: 31)))
        XCTAssertEqual(estimate.scope, .withinSession)
        XCTAssertTrue(estimate.scope.caveat.contains("minutes apart"))
    }

    func testEstimateAllCoversEveryMeasurandPresent() {
        let mixed = (0..<30).map { index -> PersonalNoise.Pair in
            let at = epoch.addingTimeInterval(Double(index) * 86_400)
            return PersonalNoise.Pair(
                firstAt: at, secondAt: at.addingTimeInterval(60),
                first: ["redness": 40 + Double(index % 5), "pores": 20 + Double(index % 3)],
                second: ["redness": 41 + Double(index % 5), "pores": 21 + Double(index % 3)],
                bothCapturesClean: true)
        }
        XCTAssertEqual(
            Set(PersonalNoise.estimateAll(from: mixed).map(\.measurand)),
            ["pores", "redness"])
    }

    // MARK: - Change reporting

    func testThreeAnswersAndNoFourth() throws {
        let noise = try XCTUnwrap(
            PersonalNoise.estimate(measurand: "redness", from: pairs(count: 400, sigma: 3, seed: 11)))
        let sdc = noise.smallestDetectableChange

        guard case .detected(_, _, let direction) = ChangeReport.of(
            previous: 50, current: 50 + sdc * 1.5, noise: noise, higherIsBetter: false) else {
            return XCTFail("a large rise should be detected")
        }
        XCTAssertEqual(direction, .worsened)

        guard case .withinNoise = ChangeReport.of(
            previous: 50, current: 50 + sdc * 0.4, noise: noise, higherIsBetter: false) else {
            return XCTFail("a small change should be within noise")
        }

        guard case .notEstablished = ChangeReport.of(
            previous: 50, current: 90, noise: nil, higherIsBetter: false) else {
            return XCTFail("with no estimate the verdict must be notEstablished")
        }
    }

    /// A rising firmness score and a rising redness score point opposite ways,
    /// so a sign test alone would get one of them wrong.
    func testDirectionDependsOnTheMeasurandNotTheSign() throws {
        let noise = try XCTUnwrap(
            PersonalNoise.estimate(measurand: "redness", from: pairs(count: 400, sigma: 3, seed: 11)))
        let delta = noise.smallestDetectableChange * 2

        guard case .detected(_, _, let up) = ChangeReport.of(
            previous: 50, current: 50 + delta, noise: noise, higherIsBetter: true),
              case .detected(_, _, let down) = ChangeReport.of(
                previous: 50, current: 50 + delta, noise: noise, higherIsBetter: false) else {
            return XCTFail("both should be detected")
        }
        XCTAssertEqual(up, .improved)
        XCTAssertEqual(down, .worsened)
    }

    /// "No significant change detected" is technically right and reads as a
    /// failure. A screen that says nothing about a measurement that did not
    /// move is better than one that explains statistics at someone.
    func testOnlyADetectedChangeProducesAMessage() throws {
        let noise = try XCTUnwrap(
            PersonalNoise.estimate(measurand: "redness", from: pairs(count: 400, sigma: 3, seed: 11)))
        let sdc = noise.smallestDetectableChange

        XCTAssertNil(ChangeReport.message(
            for: .withinNoise(threshold: sdc), measurand: "Redness"))
        XCTAssertNil(ChangeReport.message(
            for: .notEstablished(pairsNeeded: 5), measurand: "Redness"))
        XCTAssertNotNil(ChangeReport.message(
            for: ChangeReport.of(previous: 50, current: 50 + sdc * 2,
                                 noise: noise, higherIsBetter: false),
            measurand: "Redness"))
    }

    func testEveryVerdictHasAnExplanationBehindATap() {
        for verdict: ChangeReport.Verdict in [
            .withinNoise(threshold: 1),
            .notEstablished(pairsNeeded: 5),
            .detected(delta: 3, threshold: 1, direction: .improved),
        ] {
            XCTAssertFalse(ChangeReport.explanation(for: verdict, measurand: "Redness").isEmpty)
        }
    }

    // MARK: - Quality calibration

    private func calibrationSet(
        coupled: Bool,
        seed: UInt32,
        count: Int = 120
    ) -> ([PersonalNoise.Pair], [Date: QualityReport]) {
        var random = Random(seed: seed)
        var pairs: [PersonalNoise.Pair] = []
        var reports: [Date: QualityReport] = [:]
        for index in 0..<count {
            let at = epoch.addingTimeInterval(Double(index) * 3600)
            let second = at.addingTimeInterval(60)
            let sigmaA = 1.0 + random.next() * 6
            let sigmaB = 1.0 + random.next() * 6
            let driver = coupled ? max(sigmaA, sigmaB) : 2.0
            pairs.append(PersonalNoise.Pair(
                firstAt: at, secondAt: second,
                first: ["redness": 50 + random.gaussian() * driver],
                second: ["redness": 50 + random.gaussian() * driver],
                bothCapturesClean: true))
            for (date, sigma) in [(at, sigmaA), (second, sigmaB)] {
                reports[date] = QualityReport(
                    findings: [], statistics: ["noiseSigma": sigma],
                    workingEdge: 448, assessedAt: date)
            }
        }
        return (pairs, reports)
    }

    func testDetectsARealQualityRepeatabilityRelationship() {
        let (pairs, reports) = calibrationSet(coupled: true, seed: 31)
        let reading = QualityCalibration.calibrate(
            measurand: "redness", statistic: "noiseSigma", higherIsWorse: true,
            pairs: pairs, qualityByCapture: reports)
        XCTAssertEqual(reading.verdict, .predictive, reading.summary)
    }

    /// The finding that matters most: the calibration must be able to say a
    /// gate buys nothing. A check that costs a retake and predicts nothing is
    /// actively harmful under the consumer reframe.
    func testReportsWhenAGateBuysNothing() {
        let (pairs, reports) = calibrationSet(coupled: false, seed: 41)
        let reading = QualityCalibration.calibrate(
            measurand: "redness", statistic: "noiseSigma", higherIsWorse: true,
            pairs: pairs, qualityByCapture: reports)
        XCTAssertEqual(reading.verdict, .notPredictive, reading.summary)
        XCTAssertTrue(QualityCalibration.report([reading]).contains("Buying nothing"))
    }

    /// A significant slope pointing the wrong way is not validation — it means
    /// worse frames measured more repeatably, which is a sign error or a
    /// confound and is worth flagging loudly.
    func testABackwardsRelationshipIsFlaggedNotCounted() {
        let (pairs, reports) = calibrationSet(coupled: true, seed: 31)
        let reading = QualityCalibration.calibrate(
            measurand: "redness", statistic: "noiseSigma", higherIsWorse: false,
            pairs: pairs, qualityByCapture: reports)
        XCTAssertEqual(reading.verdict, .inverted, reading.summary)
        XCTAssertTrue(QualityCalibration.report([reading]).contains("BACKWARDS"))
    }

    /// "We could not detect a relationship" reads as "there is none", so thin
    /// data must be NOT MEASURED rather than a null result.
    func testThinDataIsNotMeasuredRatherThanANullResult() {
        let (pairs, reports) = calibrationSet(coupled: true, seed: 31)
        let reading = QualityCalibration.calibrate(
            measurand: "redness", statistic: "noiseSigma", higherIsWorse: true,
            pairs: Array(pairs.prefix(6)), qualityByCapture: reports)
        guard case .insufficientData = reading.verdict else {
            return XCTFail("expected insufficientData, got \(reading.verdict)")
        }
        XCTAssertTrue(reading.verdict.sentence.contains("NOT MEASURED"))
    }

    func testEmptyCalibrationReportsNotMeasured() {
        XCTAssertTrue(QualityCalibration.report([]).contains("NOT MEASURED"))
    }

    func testCalibrateAllCoversEveryGatedStatistic() {
        let (pairs, reports) = calibrationSet(coupled: true, seed: 31)
        XCTAssertEqual(
            QualityCalibration.calibrateAll(
                measurand: "redness", pairs: pairs, qualityByCapture: reports).count,
            QualityCalibration.gatedStatistics.count)
    }
}
