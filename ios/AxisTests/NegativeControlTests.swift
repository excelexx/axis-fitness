import Foundation
import XCTest

@testable import Axis

/// The in-frame negative control and the enrolment noise floor —
/// compositions §10.2 and §10.3.
///
/// Two things carry the weight. Control selection is question-conditioned: the
/// corpus names the failure, "forehead is a terrible control for a sebum
/// question", and a wrong control is worse than none because it divides the
/// signal by something that moved. And an enrolment SEM is a *lower bound* on
/// the real one — three captures a minute apart share a room, a lamp, a time of
/// day and an expression.
final class NegativeControlTests: XCTestCase {

    private let epoch = Date(timeIntervalSince1970: 1_760_000_000)

    private func measurand(
        _ property: Measurand.Property,
        _ anatomy: TargetIdentity.Anatomy,
        _ laterality: TargetIdentity.Laterality = .midline,
        unit: MeasurandUnit = .ratio
    ) -> Measurand {
        Measurand(property: property,
                  target: TargetIdentity(anatomy: anatomy, laterality: laterality),
                  unit: unit, stationarity: .globalShape)
    }

    // MARK: - Selection

    /// The corpus's own example, and the reason `select` takes a measurand
    /// rather than returning a default.
    func testTheForeheadIsRejectedForATextureQuestion() {
        let sebum = measurand(.texture, .cheek, .left)
        XCTAssertEqual(NegativeControl.reject(.midForehead, for: sebum),
                       .notInvariantUnderThisQuestion)
        XCTAssertNotEqual(NegativeControl.select(for: sebum), .midForehead)
    }

    /// The strongest control shares everything with the target except the
    /// condition.
    func testTheContralateralRegionIsPreferred() {
        XCTAssertEqual(NegativeControl.select(for: measurand(.colour, .cheek, .left)),
                       .contralateral)
        XCTAssertEqual(NegativeControl.candidates(for: measurand(.colour, .cheek, .left)).first,
                       .contralateral)
    }

    func testAMidlineTargetGetsNoContralateral() {
        XCTAssertNotEqual(NegativeControl.select(for: measurand(.colour, .forehead)),
                          .contralateral)
    }

    func testARegionIsNeverItsOwnControl() {
        XCTAssertEqual(NegativeControl.reject(.chin, for: measurand(.colour, .chin)),
                       .sameRegionAsTarget)
    }

    /// A tooth is visible only in a smile, and a smile moves the very regions
    /// it would be a control for.
    func testAToothIsRejectedWhereItWouldChangeTheExpression() {
        XCTAssertEqual(
            NegativeControl.reject(.tooth, for: measurand(.colour, .nasolabial, .left)),
            .requiresConflictingExpression)
        XCTAssertNil(NegativeControl.reject(.tooth, for: measurand(.colour, .forehead)))
    }

    func testASclerasHasNoSkinProperties() {
        XCTAssertEqual(NegativeControl.reject(.sclera, for: measurand(.texture, .forehead)),
                       .propertyNotMeasurableThere)
        XCTAssertNil(NegativeControl.reject(.sclera, for: measurand(.colour, .forehead)))
    }

    /// Pore and lesion density are region-specific, so there is no region whose
    /// density is invariant while another's changes.
    func testDensityAcceptsOnlyTheContralateralControl() {
        XCTAssertEqual(
            NegativeControl.candidates(
                for: measurand(.density, .cheek, .left, unit: .perSquareMillimetre)),
            [.contralateral])
    }

    /// Nil is a real answer. A caller that needs a control and gets nil must
    /// report an absolute value rather than dividing by something arbitrary.
    func testAMidlineDensityQuestionHasNoValidControl() {
        XCTAssertNil(NegativeControl.select(
            for: measurand(.density, .forehead, unit: .perSquareMillimetre)))
    }

    func testEveryRegionHasALabel() {
        for region in NegativeControl.Region.allCases {
            XCTAssertFalse(region.label.isEmpty, region.rawValue)
        }
    }

    // MARK: - Relative reporting

    func testATargetIsExpressibleRelativeToItsControl() throws {
        let relative = try XCTUnwrap(NegativeControl.relative(
            target: Quantity(0.6, .ratio, uncertainty: .standard(0.01)),
            control: Quantity(0.4, .ratio, uncertainty: .standard(0.01)),
            region: .contralateral))
        XCTAssertEqual(relative.ratio.value, 1.5, accuracy: 1e-9)
        XCTAssertTrue(relative.ratio.uncertainty.isKnown)
    }

    /// A control that has gone to zero is a broken measurement, not an infinite
    /// signal.
    func testAZeroControlYieldsNothing() {
        XCTAssertNil(NegativeControl.relative(
            target: Quantity(0.6, .ratio, uncertainty: .unknown),
            control: Quantity(0, .ratio, uncertainty: .unknown),
            region: .contralateral))
    }

    // MARK: - Drift

    private var baseline: [Quantity] {
        [0.50, 0.51, 0.49].map { Quantity($0, .ratio, uncertainty: .standard(0.005)) }
    }

    func testAHeldControlReadsAsStable() {
        guard case .stable = ControlDrift.assess(
            current: Quantity(0.505, .ratio, uncertainty: .standard(0.005)),
            baseline: baseline) else {
            return XCTFail("expected stable")
        }
    }

    func testAMovedControlIsCaught() {
        guard case .drifted = ControlDrift.assess(
            current: Quantity(0.80, .ratio, uncertainty: .standard(0.005)),
            baseline: baseline) else {
            return XCTFail("expected drifted")
        }
    }

    /// The first capture has nothing to drift against, and calling it stable
    /// would claim a check that was never run.
    func testNoBaselineIsNotStable() {
        XCTAssertEqual(
            ControlDrift.assess(current: Quantity(0.5, .ratio, uncertainty: .unknown),
                                baseline: []),
            .noBaseline)
    }

    /// One bad first capture must not become the reference — the same error the
    /// `Series` baseline made and its harness caught.
    func testTheDriftBaselineIsAMedian() {
        let peaked = [0.90, 0.50, 0.50].map {
            Quantity($0, .ratio, uncertainty: .standard(0.005))
        }
        guard case .stable = ControlDrift.assess(
            current: Quantity(0.50, .ratio, uncertainty: .standard(0.005)),
            baseline: peaked) else {
            return XCTFail("expected stable")
        }
    }

    /// A control whose own measurement error is large has not drifted merely by
    /// moving within that error.
    func testANoisyControlIsJudgedAgainstItsOwnNoise() {
        let noisy = baseline.map { Quantity($0.value, .ratio, uncertainty: .standard(0.08)) }
        guard case .stable = ControlDrift.assess(
            current: Quantity(0.60, .ratio, uncertainty: .standard(0.08)),
            baseline: noisy) else {
            return XCTFail("expected stable")
        }
    }

    func testMismatchedUnitsGiveNoBaseline() {
        XCTAssertEqual(
            ControlDrift.assess(
                current: Quantity(0.5, .ratio, uncertainty: .unknown),
                baseline: [Quantity(0.5, .millimetre, uncertainty: .unknown)]),
            .noBaseline)
    }

    /// A drifted capture is not the person's fault and is not a defect they can
    /// see, so the message explains the consequence rather than the mechanism.
    func testTheDriftMessageExplainsTheConsequence() {
        XCTAssertTrue(ControlDrift.message(for: .drifted(by: 0.5, threshold: 0.15))?
            .contains("not been added") == true)
        XCTAssertNil(ControlDrift.message(for: .stable(drift: 0.01)))
        XCTAssertNil(ControlDrift.message(for: .noBaseline))
    }

    // MARK: - Enrolment

    private func capture(_ offset: Double, _ value: Double, clean: Bool = true)
        -> EnrolmentNoiseFloor.Capture {
        EnrolmentNoiseFloor.Capture(
            at: epoch.addingTimeInterval(offset),
            readings: ["redness": value], clean: clean)
    }

    private var goodSet: [EnrolmentNoiseFloor.Capture] {
        [capture(0, 50), capture(20, 53), capture(40, 47)]
    }

    func testAWellFormedSetValidates() {
        XCTAssertNil(EnrolmentNoiseFloor.validate(goodSet))
    }

    func testTwoCapturesIsNotEnough() {
        XCTAssertEqual(
            EnrolmentNoiseFloor.validate(Array(goodSet.prefix(2))),
            .tooFewCaptures(have: 2, need: 3))
    }

    /// Three frames from one continuous hold measure the sensor, not the
    /// protocol, and would report a flatteringly small SEM. BENCHMARKS.md
    /// specifies full repositioning for exactly this reason.
    func testCapturesWithoutRepositioningAreRefused() {
        guard case .capturesTooClose = EnrolmentNoiseFloor.validate(
            [capture(0, 50), capture(1, 50.1), capture(2, 49.9)]) else {
            return XCTFail("expected capturesTooClose")
        }
    }

    func testASetSpreadOverAnHourIsRefused() {
        guard case .sessionTooLong = EnrolmentNoiseFloor.validate(
            [capture(0, 50), capture(20, 53), capture(3600, 47)]) else {
            return XCTFail("expected sessionTooLong")
        }
    }

    func testAnUnusableCaptureIsNamedByPosition() {
        guard case .captureRejected(let index) = EnrolmentNoiseFloor.validate(
            [capture(0, 50), capture(20, 53, clean: false), capture(40, 47)]) else {
            return XCTFail("expected captureRejected")
        }
        XCTAssertEqual(index, 1)
    }

    func testTheEstimateRecoversTheSpread() throws {
        let estimate = try XCTUnwrap(EnrolmentNoiseFloor.estimate(from: goodSet).first)
        XCTAssertEqual(estimate.sem, 3.0, accuracy: 0.5)
        XCTAssertEqual(estimate.scope, .withinSession)
        XCTAssertEqual(
            estimate.smallestDetectableChange,
            1.959963984540054 * 2.0.squareRoot() * estimate.sem,
            accuracy: 1e-9)
    }

    /// Back-to-back captures underestimate between-day variance, so promoting
    /// the figure has to be an explicit choice.
    func testBetweenDayInflationIsOptIn() throws {
        let plain = try XCTUnwrap(EnrolmentNoiseFloor.estimate(from: goodSet).first)
        let inflated = try XCTUnwrap(
            EnrolmentNoiseFloor.estimate(from: goodSet, inflateToBetweenDay: true).first)
        XCTAssertGreaterThan(inflated.sem, plain.sem)
        XCTAssertEqual(inflated.scope, .betweenDay)
        XCTAssertGreaterThan(EnrolmentNoiseFloor.betweenDayInflation, 1)
    }

    /// At two degrees of freedom the interval spans about a factor of five,
    /// which is the honest cost of a forty-second protocol.
    func testTheIntervalOnThreeCapturesIsVeryWide() throws {
        let estimate = try XCTUnwrap(EnrolmentNoiseFloor.estimate(from: goodSet).first)
        XCTAssertGreaterThan(estimate.semUpperBound / max(estimate.semLowerBound, 1e-9), 3)
    }

    func testAnInvalidSetProducesNoEstimate() {
        XCTAssertTrue(EnrolmentNoiseFloor.estimate(from: Array(goodSet.prefix(2))).isEmpty)
    }

    /// The repositioning is the protocol, not a nicety, so it is the sentence
    /// that gets the emphasis.
    func testTheAskEmphasisesRepositioning() {
        XCTAssertTrue(EnrolmentNoiseFloor.body.lowercased()
            .contains("putting it down matters"))
    }

    /// A person told "your noise floor is established" will assume it covers
    /// months. It covers ninety seconds.
    func testTheCompletionMessageStatesTheLimitation() throws {
        let estimates = EnrolmentNoiseFloor.estimate(from: goodSet)
        XCTAssertTrue(EnrolmentNoiseFloor.completion(estimates).contains("Day-to-day"))
        XCTAssertTrue(EnrolmentNoiseFloor.completion([]).contains("could not be compared"))
    }
}
