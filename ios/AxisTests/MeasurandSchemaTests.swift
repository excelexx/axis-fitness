import Foundation
import XCTest

@testable import Axis

/// The measurand schema.
///
/// `STATE.md` calls this work uncontested and says it gates four capability
/// areas, so a lot of code will be written against these types. The assertions
/// that matter are the **refusals**: the schema exists to make certain wrong
/// records unconstructable, and a type that accepts everything is not a schema.
final class MeasurandSchemaTests: XCTestCase {

    private let epoch = Date(timeIntervalSince1970: 1_760_000_000)

    private func provenance(
        device: String = "iPhone17,2",
        os: String = "26.1.2",
        weights: String = "abc123",
        lens: String? = "Back Dual Wide",
        focal: Double? = 26,
        at: Date? = nil,
        hour: Int = 10,
        flash: Bool = false
    ) -> MeasurementProvenance {
        MeasurementProvenance(
            deviceModel: device, osVersion: os, appVersion: "1.4.0",
            weightsHash: weights, lensIdentifier: lens, focalLength35mm: focal,
            illuminationAssisted: flash, capturedAt: at ?? epoch, localHour: hour)
    }

    // MARK: - Units

    /// Pixels share a dimension with millimetres and are not convertible to
    /// them. There is no fixed relationship, and pretending otherwise is how a
    /// scale error enters a longitudinal series.
    func testPixelsAreNotConvertibleToMillimetresDespiteSharingADimension() {
        XCTAssertEqual(MeasurandUnit.pixel.dimension, MeasurandUnit.millimetre.dimension)
        XCTAssertNil(MeasurandUnit.pixel.convert(10, to: .millimetre))
        XCTAssertFalse(MeasurandUnit.pixel.isPhysical)
    }

    /// The interval between grade 2 and grade 3 on a photonumeric scale is not
    /// the interval between 3 and 4, so their mean is not a grade.
    func testOrdinalsRefuseArithmetic() {
        XCTAssertFalse(MeasurandUnit.ordinal.supportsArithmetic)
        let a = Quantity(2, .ordinal, uncertainty: .unknown)
        let b = Quantity(3, .ordinal, uncertainty: .unknown)
        XCTAssertNil(a + b)
        XCTAssertNil(a - b)
        XCTAssertNil(a * 2)
    }

    func testConversionsAreExact() {
        XCTAssertEqual(MeasurandUnit.centimetre.convert(2.5, to: .millimetre), 25)
        XCTAssertEqual(MeasurandUnit.radian.convert(Double.pi, to: .degree) ?? 0, 180, accuracy: 1e-12)
        XCTAssertEqual(MeasurandUnit.percent.convert(50, to: .ratio) ?? 0, 0.5, accuracy: 1e-12)
        XCTAssertNil(MeasurandUnit.millimetre.convert(1, to: .degree))
    }

    func testEveryUnitCarriesAUCUMCode() {
        for unit in MeasurandUnit.allCases {
            XCTAssertFalse(unit.ucum.isEmpty, unit.rawValue)
        }
    }

    // MARK: - Quantity

    /// An unknown uncertainty is not zero. Zero reads as perfectly measured.
    func testUnknownUncertaintyIsDistinctFromZero() {
        let unknown = Quantity.unmeasuredUncertainty(42, .millimetre)
        XCTAssertFalse(unknown.uncertainty.isKnown)
        XCTAssertNil(unknown.uncertainty.standardError)
        XCTAssertTrue(unknown.fullString.contains("not established"))
    }

    /// Printing 42.3178 when the error is half a millimetre is a claim to
    /// precision that is not there.
    func testDisplayedPrecisionFollowsTheUncertainty() {
        XCTAssertEqual(
            Quantity(42.3178, .millimetre, uncertainty: .standard(0.5)).displayValue, "42.3")
        XCTAssertEqual(
            Quantity(42.3178, .millimetre, uncertainty: .standard(0.005)).displayValue, "42.318")
    }

    func testErrorsAddInQuadrature() throws {
        let sum = try XCTUnwrap(
            Quantity(42, .millimetre, uncertainty: .standard(0.5))
                + Quantity(8, .millimetre, uncertainty: .standard(0.5)))
        XCTAssertEqual(sum.value, 50, accuracy: 1e-12)
        XCTAssertEqual(sum.uncertainty.standardError ?? 0,
                       0.5 * 2.0.squareRoot(), accuracy: 1e-12)
    }

    /// An error you cannot bound does not become boundable by being added to
    /// one you can.
    func testAnUnknownErrorPoisonsTheSum() throws {
        let sum = try XCTUnwrap(
            Quantity(42, .millimetre, uncertainty: .standard(0.5))
                + Quantity.unmeasuredUncertainty(8, .millimetre))
        XCTAssertFalse(sum.uncertainty.isKnown)
    }

    /// Three answers, not two. Collapsing "cannot tell" into "no change" is how
    /// an app reports stability it never measured.
    func testDifferenceTestHasThreeOutcomes() {
        let base = Quantity(42, .millimetre, uncertainty: .standard(0.5))
        XCTAssertEqual(
            Quantity(50, .millimetre, uncertainty: .standard(0.5)).differsFrom(base), true)
        XCTAssertEqual(
            Quantity(42.4, .millimetre, uncertainty: .standard(0.5)).differsFrom(base), false)
        XCTAssertNil(Quantity.unmeasuredUncertainty(50, .millimetre).differsFrom(base))
    }

    // MARK: - Stationarity

    /// The corpus's claim is that registration strategy is fully determined by
    /// stationarity and nothing else, so the mapping must be total.
    func testEveryStationarityClassDeterminesARegistrationStrategy() {
        for stationarity in Stationarity.allCases {
            XCTAssertFalse(stationarity.userExplanation.isEmpty, stationarity.rawValue)
            _ = stationarity.registration
        }
        XCTAssertEqual(Stationarity.persistent.registration, .featureMatch)
        XCTAssertEqual(Stationarity.distributional.registration, .regionMatch)
        XCTAssertEqual(Stationarity.globalShape.registration, .poseNormalise)
        XCTAssertEqual(Stationarity.migratory.registration, .none)
    }

    /// For an ephemeral target the answer to "wait longer" is not a bigger
    /// number: a year of sebum readings is a year of readings of the time of
    /// day.
    func testWaitingDoesNotFixAnEphemeralOrMigratoryTarget() {
        XCTAssertNil(Stationarity.ephemeral.minimumMeaningfulInterval)
        XCTAssertNil(Stationarity.migratory.minimumMeaningfulInterval)
        XCTAssertFalse(Stationarity.ephemeral.supportsLongitudinalComparison)
        XCTAssertEqual(
            Stationarity.allCases.filter { !$0.supportsLongitudinalComparison }, [.ephemeral])
    }

    // MARK: - Target identity

    func testContralateralMirrorsOnlyPairedAnatomy() {
        let left = TargetIdentity(anatomy: .upperArm, laterality: .left)
        XCTAssertEqual(left.contralateral,
                       TargetIdentity(anatomy: .upperArm, laterality: .right))
        XCTAssertNil(TargetIdentity(anatomy: .nose).contralateral)
    }

    /// A jawline reads as a single midline contour and is not: SkinRegions
    /// builds jawLeft and jawRight, and mandibular asymmetry is a commonly
    /// asked question.
    func testTheJawIsPaired() {
        XCTAssertTrue(TargetIdentity.Anatomy.jawline.isPaired)
        XCTAssertFalse(TargetIdentity.Anatomy.nose.isPaired)
    }

    /// The mole on the left arm is not the mole on the right arm.
    func testContralateralDropsTheTrackingIdentifier() {
        let mole = TargetIdentity(
            anatomy: .cheek, laterality: .left,
            trackingID: TargetIdentity.trackingID(
                anatomy: .cheek, laterality: .left, seed: "m1"))
        XCTAssertNil(mole.contralateral?.trackingID)
    }

    /// A backup that reassigned identifiers would orphan every history it
    /// contained.
    func testTrackingIdentifiersAreDeterministic() {
        XCTAssertEqual(
            TargetIdentity.trackingID(anatomy: .cheek, laterality: .left, seed: "m1"),
            TargetIdentity.trackingID(anatomy: .cheek, laterality: .left, seed: "m1"))
        XCTAssertNotEqual(
            TargetIdentity.trackingID(anatomy: .cheek, laterality: .left, seed: "m1"),
            TargetIdentity.trackingID(anatomy: .cheek, laterality: .left, seed: "m2"))
    }

    /// A tracked feature must never merge its history with its site's.
    func testATrackedFeatureIsNotItsSite() {
        let site = TargetIdentity(anatomy: .cheek, laterality: .left)
        let mole = TargetIdentity(anatomy: .cheek, laterality: .left, trackingID: "axis.abc")
        XCTAssertFalse(site.isSameTarget(as: mole))
        XCTAssertFalse(mole.isSameTarget(as: site))
    }

    // MARK: - Measurand validation

    func testMeasurandRefusesInternallyContradictoryRecords() {
        XCTAssertTrue(
            Measurand(property: .colour,
                      target: TargetIdentity(anatomy: .cheek, laterality: .left),
                      unit: .millimetre, stationarity: .globalShape)
                .validate().contains(.unitNotAdmissibleForProperty))

        XCTAssertTrue(
            Measurand(property: .contour,
                      target: TargetIdentity(anatomy: .jawline, trackingID: "axis.x"),
                      unit: .ratio, stationarity: .globalShape)
                .validate().contains(.trackingIDOnNonIdentifiableTarget))

        XCTAssertTrue(
            Measurand(property: .length,
                      target: TargetIdentity(anatomy: .nose, laterality: .left),
                      unit: .millimetre, stationarity: .globalShape)
                .validate().contains(.lateralityOnUnpairedAnatomy))
    }

    /// PER means the target is stable, not that there is a lesion to follow.
    /// "Has my nose gotten smaller" is PER and is not a discrete feature.
    func testAPersistentSiteNeedsNoTrackingIdentifier() {
        let site = Measurand(
            property: .area, target: TargetIdentity(anatomy: .cheek, laterality: .left),
            unit: .squareMillimetre, stationarity: .persistent)
        XCTAssertTrue(site.isValid, "\(site.validate())")
    }

    func testValidationReportsEveryProblem() {
        let bad = Measurand(
            property: .colour,
            target: TargetIdentity(anatomy: .nose, laterality: .left, trackingID: "x"),
            unit: .millimetre, stationarity: .globalShape)
        XCTAssertGreaterThanOrEqual(bad.validate().count, 3)
    }

    // MARK: - Provenance

    /// A different phone and changed weights are different instruments; an OS
    /// change is the same instrument used differently.
    func testOnlyDeviceAndWeightsAreFatalBreaks() {
        XCTAssertTrue(
            provenance().breaks(against: provenance(device: "iPhone15,3"))
                .contains { $0.isFatal })
        XCTAssertTrue(
            provenance().breaks(against: provenance(weights: "zzz"))
                .contains { $0.isFatal })
        XCTAssertFalse(
            provenance().breaks(against: provenance(os: "26.2.0"))
                .contains { $0.isFatal })
    }

    /// 23:00 and 01:00 are two hours apart, not twenty-two.
    func testTheClockWrapsForTimeOfDaySensitiveTargets() {
        XCTAssertFalse(
            provenance(hour: 23).breaks(
                against: provenance(hour: 1), timeOfDaySensitive: true)
                .contains(.timeOfDayDiffers))
        XCTAssertTrue(
            provenance(hour: 8).breaks(
                against: provenance(hour: 20), timeOfDaySensitive: true)
                .contains(.timeOfDayDiffers))
    }

    func testTimeOfDayIsOnlyABreakWhereItMatters() {
        XCTAssertTrue(
            provenance(hour: 8).breaks(against: provenance(hour: 20)).isEmpty)
    }

    func testLensHandoffAndFocalLengthChangesAreDetected() {
        XCTAssertTrue(
            provenance().breaks(against: provenance(lens: "Back Telephoto"))
                .contains(.lensChanged))
        XCTAssertTrue(
            provenance().breaks(against: provenance(focal: 77))
                .contains(.focalLengthChanged))
        XCTAssertFalse(
            provenance().breaks(against: provenance(focal: 27))
                .contains(.focalLengthChanged))
    }

    // MARK: - Observation

    private var jawline: Measurand {
        Measurand(property: .contour, target: TargetIdentity(anatomy: .jawline),
                  unit: .ratio, stationarity: .globalShape)
    }

    /// A measurand declaring millimetres and a quantity arriving in pixels is
    /// the bug that produces a trend line mixing two scales.
    func testObservationRefusesAUnitMismatch() {
        XCTAssertNil(Observation(
            id: "x", measurand: jawline,
            quantity: Quantity(1, .millimetre, uncertainty: .unknown),
            provenance: provenance()))
    }

    func testObservationRefusesAnInvalidMeasurand() {
        let bad = Measurand(
            property: .colour, target: TargetIdentity(anatomy: .cheek, laterality: .left),
            unit: .millimetre, stationarity: .globalShape)
        XCTAssertNil(Observation(
            id: "x", measurand: bad,
            quantity: Quantity(1, .millimetre, uncertainty: .unknown),
            provenance: provenance()))
    }

    func testADifferentPhoneMakesTheDifferenceUnreportable() throws {
        let first = try XCTUnwrap(Observation(
            id: "a", measurand: jawline,
            quantity: Quantity(1.42, .ratio, uncertainty: .standard(0.02)),
            provenance: provenance()))
        let second = try XCTUnwrap(Observation(
            id: "b", measurand: jawline,
            quantity: Quantity(1.55, .ratio, uncertainty: .standard(0.02)),
            provenance: provenance(device: "iPhone15,3",
                                   at: epoch.addingTimeInterval(60 * 86_400))))
        XCTAssertNil(second.difference(from: first))
    }

    // MARK: - Series

    private func observation(_ value: Double, day: Double) throws -> Observation {
        try XCTUnwrap(Observation(
            id: "s\(day)", measurand: jawline,
            quantity: Quantity(value, .ratio, uncertainty: .standard(0.01)),
            provenance: provenance(at: epoch.addingTimeInterval(day * 86_400))))
    }

    func testTwoPointsIsNotATrend() throws {
        let series = Series(measurand: jawline, observations: [
            try observation(1.9, day: 0), try observation(1.5, day: 30),
        ])
        guard case .insufficientBaseline(let have, let need) = series?.trend() else {
            return XCTFail("expected insufficientBaseline")
        }
        XCTAssertEqual(have, 2)
        XCTAssertEqual(need, 3)
    }

    /// The corpus's dominant failure mode: users begin tracking at a symptom
    /// peak, placebo arms alone show up to 51.2% lesion reduction, and a
    /// product with a mean baseline tells almost everyone they improved and is
    /// right by accident. A median baseline rejects the peak rather than
    /// diluting it.
    func testAPeakFirstReadingDoesNotBecomeAnImprovement() throws {
        let series = Series(measurand: jawline, observations: [
            try observation(2.0, day: 0), try observation(1.5, day: 10),
            try observation(1.5, day: 20), try observation(1.5, day: 30),
            try observation(1.5, day: 40), try observation(1.5, day: 50),
        ])
        guard case .stable = series?.trend() else {
            return XCTFail("expected stable, got \(String(describing: series?.trend()))")
        }
    }

    func testARealChangeIsStillDetected() throws {
        let series = Series(measurand: jawline, observations: [
            try observation(1.50, day: 0), try observation(1.50, day: 10),
            try observation(1.51, day: 20), try observation(1.49, day: 30),
            try observation(1.50, day: 40), try observation(1.85, day: 50),
        ])
        guard case .changed = series?.trend() else {
            return XCTFail("expected changed, got \(String(describing: series?.trend()))")
        }
    }

    func testASeriesRefusesObservationsOfADifferentMeasurand() throws {
        let other = Measurand(
            property: .girth, target: TargetIdentity(anatomy: .calf, laterality: .left),
            unit: .centimetre, stationarity: .globalShape)
        let foreign = try XCTUnwrap(Observation(
            id: "x", measurand: other,
            quantity: Quantity(30, .centimetre, uncertainty: .unknown),
            provenance: provenance()))
        XCTAssertNil(Series(measurand: jawline, observations: [foreign]))
    }

    // MARK: - Primitives

    /// The honest audit: five of fourteen.
    func testMostPrimitivesAreNotImplementedAndTheTypeSaysSo() {
        let implemented = MeasurementPrimitive.allCases.filter(\.isImplemented)
        XCTAssertLessThan(implemented.count, MeasurementPrimitive.allCases.count)
        XCTAssertTrue(MeasurementPrimitive.bilateralComparison.isImplemented)
        for primitive in MeasurementPrimitive.allCases {
            XCTAssertFalse(primitive.label.isEmpty, primitive.rawValue)
        }
    }
}
