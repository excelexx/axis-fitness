import Foundation
import XCTest

@testable import Axis

/// The contralateral comparison and the in-frame negative control.
///
/// The corpus's two highest-leverage compositions. A left-right comparison in
/// one frame cancels every drift term the rest of this codebase spends its
/// effort on, because the control is in the same photograph as the target.
final class BilateralTests: XCTestCase {

    private let epoch = Date(timeIntervalSince1970: 0)

    private func report(
        blocking defect: QualityMeasure.Defect? = nil,
        assessed: Bool = true
    ) -> QualityReport {
        guard assessed else { return QualityReport.unassessed(at: epoch) }
        let findings = defect.map {
            [QualityMeasure.Finding(defect: $0, severity: .disqualifying,
                                    value: 1, threshold: 0, metric: "synthetic")]
        } ?? []
        return QualityReport(findings: findings, statistics: [:],
                             workingEdge: 448, assessedAt: epoch)
    }

    private var cheek: Measurand {
        Measurand(property: .colour,
                  target: TargetIdentity(anatomy: .cheek, laterality: .left),
                  unit: .ratio, stationarity: .globalShape)
    }

    private func side(
        _ laterality: TargetIdentity.Laterality,
        _ value: Double,
        error: Double? = 0.01,
        samples: Int = 5000,
        luma: Double = 140
    ) -> BilateralComparison.Side {
        BilateralComparison.Side(
            laterality: laterality,
            quantity: Quantity(value, .ratio,
                               uncertainty: error.map { .standard($0) } ?? .unknown),
            sampleCount: samples, meanLuma: luma)
    }

    // MARK: - The gate

    /// The one confound a single frame does not cancel. A window on the left
    /// makes the left cheek brighter and a colour measurement faithfully
    /// reports that the left side is different.
    func testSideLightingRefusesRatherThanReportingTheLamp() {
        let result = BilateralComparison.compare(
            measurand: cheek, left: side(.left, 0.60), right: side(.right, 0.50),
            quality: report(blocking: .unevenIllumination),
            reference: .ratioInferred)
        guard case .frameUnsuitable = result.verdict else {
            return XCTFail("expected frameUnsuitable, got \(result.verdict)")
        }
        XCTAssertNil(result.difference, "a refused frame must yield no difference")
    }

    func testHardShadowAndPoseAreCaughtSeparately() {
        XCTAssertEqual(
            BilateralGate.evaluate(quality: report(blocking: .hardShadow),
                                   left: side(.left, 0.5), right: side(.right, 0.5)),
            .hardShadow)
        XCTAssertEqual(
            BilateralGate.evaluate(quality: report(blocking: .posed),
                                   left: side(.left, 0.5), right: side(.right, 0.5)),
            .posed)
    }

    /// The quality gate measures illumination over the whole face; two specific
    /// regions can differ more locally than that catches.
    func testALocalBrightnessMismatchIsCaughtOnAnOtherwiseCleanFrame() {
        XCTAssertEqual(
            BilateralGate.evaluate(
                quality: report(),
                left: side(.left, 0.5, luma: 160),
                right: side(.right, 0.5, luma: 120)),
            .sideBrightnessMismatch)
        XCTAssertNil(
            BilateralGate.evaluate(
                quality: report(),
                left: side(.left, 0.5, luma: 142),
                right: side(.right, 0.5, luma: 138)))
    }

    /// An unassessed frame asserts nothing, so it cannot justify blocking.
    func testAnUnassessedFrameDoesNotBlock() {
        XCTAssertNil(BilateralGate.evaluate(
            quality: report(assessed: false),
            left: side(.left, 0.5), right: side(.right, 0.5)))
    }

    // MARK: - Verdicts

    func testMatchingSidesReadAsSymmetric() {
        let result = BilateralComparison.compare(
            measurand: cheek, left: side(.left, 0.50), right: side(.right, 0.505),
            quality: report(), reference: .ratioInferred)
        guard case .symmetric = result.verdict else {
            return XCTFail("got \(result.verdict)")
        }
    }

    func testALargeDifferenceNamesTheLargerSide() {
        let result = BilateralComparison.compare(
            measurand: cheek, left: side(.left, 0.60), right: side(.right, 0.50),
            quality: report(), reference: .ratioInferred)
        guard case .asymmetric(_, let larger, let beyond) = result.verdict else {
            return XCTFail("got \(result.verdict)")
        }
        XCTAssertEqual(larger, .left)
        XCTAssertTrue(beyond)
    }

    /// Nearly everyone is measurably asymmetric. Reporting every measurable
    /// asymmetry would tell almost every user their face is lopsided — true,
    /// useless, and squarely in the corpus's appearance-anxiety class.
    func testAMeasurableButOrdinaryAsymmetryIsReportedAsNormalFirst() {
        let result = BilateralComparison.compare(
            measurand: cheek,
            left: side(.left, 0.52, error: 0.001),
            right: side(.right, 0.50, error: 0.001),
            quality: report(), reference: .ratioInferred)
        guard case .asymmetric(_, _, let beyond) = result.verdict else {
            return XCTFail("got \(result.verdict)")
        }
        XCTAssertFalse(beyond)
        XCTAssertTrue(BilateralComparison.message(for: result)
            .contains("within the range most people show"))
    }

    /// The dossier's named risk. Symmetric bilateral disease and bilateral
    /// health produce the same number, and no measurement can separate them.
    func testSymmetricBilateralDiseaseIsNotReportedAsNoAsymmetry() {
        let affected = BilateralComparison.compare(
            measurand: cheek, left: side(.left, 0.80), right: side(.right, 0.80),
            quality: report(), reference: .ratioInferred, affectedBoth: true)
        guard case .noValidControl = affected.verdict else {
            return XCTFail("got \(affected.verdict)")
        }
        XCTAssertTrue(BilateralComparison.message(for: affected).contains("before"))

        let healthy = BilateralComparison.compare(
            measurand: cheek, left: side(.left, 0.80), right: side(.right, 0.80),
            quality: report(), reference: .ratioInferred, affectedBoth: false)
        XCTAssertNotEqual(affected.verdict, healthy.verdict,
                          "identical numbers must give different verdicts")
    }

    func testWithoutAnUncertaintyNothingIsCalledAsymmetric() {
        let result = BilateralComparison.compare(
            measurand: cheek,
            left: side(.left, 0.60, error: nil), right: side(.right, 0.50, error: nil),
            quality: report())
        guard case .symmetric = result.verdict else {
            return XCTFail("got \(result.verdict)")
        }
    }

    func testInsufficientCoverageNamesTheSide() {
        let result = BilateralComparison.compare(
            measurand: cheek, left: side(.left, 0.6, samples: 100), right: side(.right, 0.5),
            quality: report())
        guard case .insufficientCoverage(let which) = result.verdict else {
            return XCTFail("got \(result.verdict)")
        }
        XCTAssertEqual(which, .left)
    }

    // MARK: - Safety

    /// A successful measurement that should not be shown. The corpus's `safe`
    /// axis is "absent from every capability taxonomy".
    func testAnOrdinaryAsymmetryIsWithheldOnAHighRiskQuestion() {
        let ordinary = BilateralComparison.compare(
            measurand: cheek,
            left: side(.left, 0.52, error: 0.001), right: side(.right, 0.50, error: 0.001),
            quality: report(), reference: .ratioInferred)
        XCTAssertFalse(BilateralComparison.shouldSurface(ordinary, safety: .highRisk))
        XCTAssertTrue(BilateralComparison.shouldSurface(ordinary, safety: .none))
    }

    // MARK: - Orientation

    /// Image left is the person's right in a selfie. Getting this wrong is
    /// consistently wrong, which looks like a finding rather than a bug.
    /// The regression the end-to-end check found: `compare` read `.left` and
    /// `.right` literally instead of the laterality each `Side` reports, so on
    /// a selfie every verdict named the wrong side — consistently, which reads
    /// as a finding rather than as an error.
    func testTheVerdictNamesThePersonsSideNotTheImages() {
        let result = BilateralComparison.compare(
            measurand: cheek,
            left: side(.right, 0.70),   // image-left region, person's right
            right: side(.left, 0.50),   // image-right region, person's left
            quality: report(), reference: .ratioInferred)
        guard case .asymmetric(_, let larger, _) = result.verdict else {
            return XCTFail("got \(result.verdict)")
        }
        XCTAssertEqual(larger, .right)
    }

    func testInsufficientCoverageAlsoNamesThePersonsSide() {
        let result = BilateralComparison.compare(
            measurand: cheek,
            left: side(.right, 0.70, samples: 100), right: side(.left, 0.50),
            quality: report())
        guard case .insufficientCoverage(let which) = result.verdict else {
            return XCTFail("got \(result.verdict)")
        }
        XCTAssertEqual(which, .right)
    }

    func testSelfiesSwapTheSides() {
        XCTAssertEqual(
            BilateralExtractor.Orientation.mirrored.personSide(imageSide: .left), .right)
        XCTAssertEqual(
            BilateralExtractor.Orientation.direct.personSide(imageSide: .left), .left)
        XCTAssertEqual(
            BilateralExtractor.Orientation.mirrored.personSide(imageSide: .midline), .midline)
    }

    // MARK: - Coverage and wiring

    /// A left cheek mask twice the size of the right samples different skin,
    /// and any difference it finds is about the mask.
    func testMasksMustSampleComparableAreas() {
        XCTAssertTrue(BilateralExtractor.coverageIsComparable(leftCount: 5000, rightCount: 4400))
        XCTAssertFalse(BilateralExtractor.coverageIsComparable(leftCount: 5000, rightCount: 2500))
        XCTAssertFalse(BilateralExtractor.coverageIsComparable(leftCount: 0, rightCount: 0))
    }

    func testEveryPairedRegionYieldsAValidMeasurand() {
        for comparable in BilateralExtractor.Comparable.allCases {
            for pair in BilateralExtractor.pairs {
                XCTAssertTrue(pair.anatomy.isPaired, pair.anatomy.rawValue)
                let measurand = BilateralExtractor.measurand(
                    for: comparable, anatomy: pair.anatomy, laterality: .left)
                XCTAssertTrue(measurand.isValid,
                              "\(comparable.rawValue)/\(pair.anatomy.rawValue): "
                                + "\(measurand.validate())")
            }
        }
    }

    // MARK: - Asymmetry references

    /// The only anchor the corpus supplies is a perceptual threshold, and it is
    /// not a population distribution. No reference may claim to be one.
    func testNoAsymmetryReferenceClaimsToBePopulationDerived() {
        for reference in [AsymmetryReference.facialPerceptual,
                          .ratioInferred, .limbGirthInferred] {
            XCTAssertFalse(reference.isPopulationDerived)
            XCTAssertFalse(reference.source.isEmpty)
        }
        XCTAssertEqual(AsymmetryReference.facialPerceptual.normalThreshold, 3.4)
    }

    func testAnIncommensurableMagnitudeIsNeverCalledBeyondNormal() {
        XCTAssertFalse(
            AsymmetryReference.facialPerceptual.isBeyondNormal(999, unit: .ordinal))
    }

    func testOrdinalMeasurandsGetNoReference() {
        XCTAssertNil(AsymmetryReference.reference(for: Measurand(
            property: .grade, target: TargetIdentity(anatomy: .cheek, laterality: .left),
            unit: .ordinal, stationarity: .globalShape)))
    }

    // MARK: - Negative control

    /// The corpus's own example, and the reason `select` takes a measurand
    /// rather than returning a default.
    func testTheForeheadIsRejectedAsAControlForATextureQuestion() {
        let sebum = Measurand(
            property: .texture, target: TargetIdentity(anatomy: .cheek, laterality: .left),
            unit: .ratio, stationarity: .globalShape)
        XCTAssertEqual(NegativeControl.reject(.midForehead, for: sebum),
                       .notInvariantUnderThisQuestion)
        XCTAssertNotEqual(NegativeControl.select(for: sebum), .midForehead)
    }

    func testTheStrongestControlIsTheOtherSide() {
        let cheekColour = Measurand(
            property: .colour, target: TargetIdentity(anatomy: .cheek, laterality: .left),
            unit: .ratio, stationarity: .globalShape)
        XCTAssertEqual(NegativeControl.select(for: cheekColour), .contralateral)
        XCTAssertEqual(NegativeControl.candidates(for: cheekColour).first, .contralateral)
    }

    /// A tooth is visible only in a smile, and a smile moves the very regions
    /// it would be a control for.
    func testAToothIsRejectedWhereItWouldChangeTheExpression() {
        XCTAssertEqual(
            NegativeControl.reject(.tooth, for: Measurand(
                property: .colour,
                target: TargetIdentity(anatomy: .nasolabial, laterality: .left),
                unit: .ratio, stationarity: .globalShape)),
            .requiresConflictingExpression)
    }

    /// Nil is a real answer. A caller that needs a control and gets nil must
    /// report an absolute value, not divide by something arbitrary.
    func testAMidlineDensityQuestionHasNoValidControl() {
        XCTAssertNil(NegativeControl.select(for: Measurand(
            property: .density, target: TargetIdentity(anatomy: .forehead),
            unit: .perSquareMillimetre, stationarity: .globalShape)))
    }

    func testAZeroControlYieldsNothingRatherThanAnEnormousRatio() {
        XCTAssertNil(NegativeControl.relative(
            target: Quantity(0.6, .ratio, uncertainty: .unknown),
            control: Quantity(0, .ratio, uncertainty: .unknown),
            region: .contralateral))
    }

    // MARK: - Control drift

    /// The first capture has nothing to drift against, and calling it stable
    /// would claim a check that was never run.
    func testNoBaselineIsDistinctFromStable() {
        XCTAssertEqual(
            ControlDrift.assess(current: Quantity(0.5, .ratio, uncertainty: .unknown),
                                baseline: []),
            .noBaseline)
    }

    func testADriftedControlDiscardsTheReading() {
        let baseline = [0.50, 0.51, 0.49].map {
            Quantity($0, .ratio, uncertainty: .standard(0.005))
        }
        guard case .drifted = ControlDrift.assess(
            current: Quantity(0.80, .ratio, uncertainty: .standard(0.005)),
            baseline: baseline) else {
            return XCTFail("expected drifted")
        }
        XCTAssertTrue(ControlDrift.message(for: .drifted(by: 0.5, threshold: 0.15))?
            .contains("not been added") == true)
    }

    /// One bad first capture must not become the reference.
    func testTheDriftBaselineIsRobustToOneBadCapture() {
        let peaked = [0.90, 0.50, 0.50].map {
            Quantity($0, .ratio, uncertainty: .standard(0.005))
        }
        guard case .stable = ControlDrift.assess(
            current: Quantity(0.50, .ratio, uncertainty: .standard(0.005)),
            baseline: peaked) else {
            return XCTFail("expected stable")
        }
    }

    // MARK: - Enrolment

    private func capture(_ offset: Double, _ value: Double, clean: Bool = true)
        -> EnrolmentNoiseFloor.Capture {
        EnrolmentNoiseFloor.Capture(
            at: epoch.addingTimeInterval(offset),
            readings: ["redness": value], clean: clean)
    }

    /// Three frames from one continuous hold measure the sensor, not the
    /// protocol, and would report a flatteringly small SEM.
    func testCapturesWithoutRepositioningAreRefused() {
        guard case .capturesTooClose = EnrolmentNoiseFloor.validate(
            [capture(0, 50), capture(1, 50.1), capture(2, 49.9)]) else {
            return XCTFail("expected capturesTooClose")
        }
    }

    func testAnEnrolmentSetRecoversTheSpread() throws {
        let estimates = EnrolmentNoiseFloor.estimate(
            from: [capture(0, 50), capture(20, 53), capture(40, 47)])
        let estimate = try XCTUnwrap(estimates.first)
        XCTAssertEqual(estimate.sem, 3.0, accuracy: 0.5)
        XCTAssertEqual(estimate.scope, .withinSession)
    }

    /// Back-to-back captures underestimate between-day variance, so promoting
    /// the figure must be an explicit choice.
    func testBetweenDayInflationIsOptIn() throws {
        let plain = try XCTUnwrap(EnrolmentNoiseFloor.estimate(
            from: [capture(0, 50), capture(20, 53), capture(40, 47)]).first)
        let inflated = try XCTUnwrap(EnrolmentNoiseFloor.estimate(
            from: [capture(0, 50), capture(20, 53), capture(40, 47)],
            inflateToBetweenDay: true).first)
        XCTAssertGreaterThan(inflated.sem, plain.sem)
        XCTAssertEqual(inflated.scope, .betweenDay)
        XCTAssertGreaterThan(EnrolmentNoiseFloor.betweenDayInflation, 1)
    }

    /// At two degrees of freedom the interval spans about a factor of five,
    /// which is the honest cost of a forty-second protocol.
    func testTheIntervalOnThreeCapturesIsVeryWide() throws {
        let estimate = try XCTUnwrap(EnrolmentNoiseFloor.estimate(
            from: [capture(0, 50), capture(20, 53), capture(40, 47)]).first)
        XCTAssertGreaterThan(estimate.semUpperBound / max(estimate.semLowerBound, 1e-9), 3)
    }
}
