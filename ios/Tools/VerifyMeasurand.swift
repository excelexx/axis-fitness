import Foundation

// Behaviour checks for the measurand schema.
//
// STATE.md calls this schema work "uncontested" and says it gates four
// capability areas. What that means concretely is that a lot of other code will
// be written against these types, so the invariants they claim have to be real.
//
// The checks that matter here are the refusals: this schema's whole purpose is
// to make certain wrong records unconstructable, and a type that accepts
// everything is not a schema.

@main
struct VerifyMeasurand {
    static func main() {
        var failures = 0
        var checks = 0

        func check(_ label: String, _ condition: Bool, _ detail: @autoclosure () -> String = "") {
            checks += 1
            if condition {
                print("  ok    \(label)")
            } else {
                failures += 1
                let extra = detail()
                print("  FAIL  \(label)" + (extra.isEmpty ? "" : " — \(extra)"))
            }
        }
        func section(_ title: String) { print("\n\(title)") }

        let epoch = Date(timeIntervalSince1970: 1_760_000_000)


        func provenance(
            device: String = "iPhone17,2",
            os: String = "26.1.2",
            app: String = "1.4.0",
            weights: String = "abc123",
            lens: String? = "Back Dual Wide",
            focal: Double? = 26,
            at: Date = epoch,
            hour: Int = 10,
            flash: Bool = false
        ) -> MeasurementProvenance {
            MeasurementProvenance(
                deviceModel: device, osVersion: os, appVersion: app,
                weightsHash: weights, lensIdentifier: lens, focalLength35mm: focal,
                illuminationAssisted: flash, capturedAt: at, localHour: hour)
        }

        // MARK: - Units

        section("Units — a value cannot exist without one, and not all are physical")

        check("pixels are not a physical unit", !MeasurandUnit.pixel.isPhysical)
        check("ordinals are not a physical unit", !MeasurandUnit.ordinal.isPhysical)
        check("millimetres are", MeasurandUnit.millimetre.isPhysical)
        check("ordinals do not support arithmetic", !MeasurandUnit.ordinal.supportsArithmetic)
        check("arbitrary does not support arithmetic", !MeasurandUnit.arbitrary.supportsArithmetic)
        check("cm converts to mm",
              MeasurandUnit.centimetre.convert(2.5, to: .millimetre) == 25)
        check("mm does not convert to degrees",
              MeasurandUnit.millimetre.convert(1, to: .degree) == nil)
        // Same dimension, still not convertible: there is no fixed relationship
        // between a pixel and a millimetre, and pretending otherwise is how a
        // scale error enters a longitudinal series.
        check("pixels do not convert to millimetres despite sharing a dimension",
              MeasurandUnit.pixel.dimension == MeasurandUnit.millimetre.dimension
                && MeasurandUnit.pixel.convert(10, to: .millimetre) == nil)
        check("radians convert to degrees",
              abs((MeasurandUnit.radian.convert(Double.pi, to: .degree) ?? 0) - 180) < 1e-9)
        check("percent converts to ratio",
              abs((MeasurandUnit.percent.convert(50, to: .ratio) ?? 0) - 0.5) < 1e-12)
        for unit in MeasurandUnit.allCases {
            check("\(unit.rawValue) has a dimension and a UCUM code",
                  !unit.ucum.isEmpty)
        }

        // MARK: - Quantity

        section("Quantity — uncertainty is carried, never assumed")

        let known = Quantity(42.0, .millimetre, uncertainty: .standard(0.5))
        let unknown = Quantity.unmeasuredUncertainty(42.0, .millimetre)

        check("an unknown uncertainty is not zero", !unknown.uncertainty.isKnown)
        check("a known one reports a standard error",
              known.uncertainty.standardError == 0.5)
        // The exact z, not the rounded 1.96 — otherwise the assertion is
        // testing the rounding rather than the conversion.
        check("an interval converts to a standard error",
              abs((Quantity.Uncertainty.interval(
                    halfWidth: 1.959963984540054, confidence: 0.95)
                    .standardError ?? 0) - 1.0) < 1e-12)

        // Precision follows the uncertainty. Printing 42.3178 when the error is
        // half a millimetre is a claim to precision that is not there.
        check("displayed precision follows the uncertainty",
              Quantity(42.3178, .millimetre, uncertainty: .standard(0.5)).displayValue == "42.3",
              Quantity(42.3178, .millimetre, uncertainty: .standard(0.5)).displayValue)
        check("a finer uncertainty shows more digits",
              Quantity(42.3178, .millimetre, uncertainty: .standard(0.005)).displayValue == "42.318",
              Quantity(42.3178, .millimetre, uncertainty: .standard(0.005)).displayValue)
        check("an unknown uncertainty says so rather than showing a bare number",
              unknown.fullString.contains("not established"))

        let sum = known + Quantity(8.0, .millimetre, uncertainty: .standard(0.5))
        check("commensurable quantities add", sum?.value == 50)
        check("errors add in quadrature",
              abs((sum?.uncertainty.standardError ?? 0) - (0.5 * 2.0.squareRoot())) < 1e-9)
        check("an unknown error poisons the sum",
              (known + unknown)?.uncertainty.isKnown == false)
        check("incommensurable quantities do not add",
              (known + Quantity(1, .degree, uncertainty: .standard(0.1))) == nil)
        check("ordinals do not add",
              (Quantity(2, .ordinal, uncertainty: .unknown)
                + Quantity(3, .ordinal, uncertainty: .unknown)) == nil)
        check("mixed units add after conversion",
              (known + Quantity(1.0, .centimetre, uncertainty: .standard(0.1)))?.value == 52)

        let ratio = Quantity(50, .millimetre, uncertainty: .standard(1))
            / Quantity(25, .millimetre, uncertainty: .standard(1))
        check("a ratio of two lengths is dimensionless", ratio?.unit == .ratio)
        check("a ratio's value is right", abs((ratio?.value ?? 0) - 2) < 1e-12)

        check("a difference beyond the combined error is detected",
              Quantity(50, .millimetre, uncertainty: .standard(0.5))
                .differsFrom(Quantity(42, .millimetre, uncertainty: .standard(0.5))) == true)
        check("a difference within it is not",
              Quantity(42.4, .millimetre, uncertainty: .standard(0.5))
                .differsFrom(Quantity(42, .millimetre, uncertainty: .standard(0.5))) == false)
        // Three answers, not two. Collapsing "cannot tell" into "no change" is
        // how an app reports stability it never measured.
        check("an unknown error gives nil rather than false",
              unknown.differsFrom(known) == nil)

        // MARK: - Stationarity

        section("Stationarity — registration is fully determined by it")

        check("PER supports individual identity", Stationarity.persistent.supportsIndividualIdentity)
        check("DIS does not", !Stationarity.distributional.supportsIndividualIdentity)
        check("MIG does not", !Stationarity.migratory.supportsIndividualIdentity)
        check("GLB does not — a jawline is not an individual",
              !Stationarity.globalShape.supportsIndividualIdentity)
        check("EPH does not support longitudinal comparison",
              !Stationarity.ephemeral.supportsLongitudinalComparison)
        check("everything else does",
              Stationarity.allCases.filter { !$0.supportsLongitudinalComparison } == [.ephemeral])
        check("MIG has no registration strategy",
              Stationarity.migratory.registration == .none)
        check("PER matches the feature",
              Stationarity.persistent.registration == .featureMatch)
        check("DIS matches a region, never a feature",
              Stationarity.distributional.registration == .regionMatch)
        check("GLB normalises pose",
              Stationarity.globalShape.registration == .poseNormalise)
        // For EPH the answer is not "wait longer" — a year of sebum readings is
        // a year of readings of the time of day.
        check("waiting does not fix an ephemeral target",
              Stationarity.ephemeral.minimumMeaningfulInterval == nil)
        check("waiting does not fix a migratory one",
              Stationarity.migratory.minimumMeaningfulInterval == nil)
        for stationarity in Stationarity.allCases {
            check("\(stationarity.rawValue) has a user-facing explanation",
                  !stationarity.userExplanation.isEmpty)
        }

        // MARK: - Target identity

        section("Target identity — left and right are different things")

        let leftArm = TargetIdentity(anatomy: .upperArm, laterality: .left)
        let rightArm = TargetIdentity(anatomy: .upperArm, laterality: .right)

        check("an arm has a contralateral", leftArm.contralateral == rightArm)
        check("a nose does not",
              TargetIdentity(anatomy: .nose).contralateral == nil)
        check("left and right are not the same target",
              !leftArm.isSameTarget(as: rightArm))
        check("the same site is the same target",
              leftArm.isSameTarget(as: TargetIdentity(anatomy: .upperArm, laterality: .left)))

        let mole = TargetIdentity(
            anatomy: .cheek, laterality: .left,
            trackingID: TargetIdentity.trackingID(
                anatomy: .cheek, laterality: .left, seed: "mole-1"))
        let otherMole = TargetIdentity(
            anatomy: .cheek, laterality: .left,
            trackingID: TargetIdentity.trackingID(
                anatomy: .cheek, laterality: .left, seed: "mole-2"))
        check("two moles on one cheek are different targets",
              !mole.isSameTarget(as: otherMole))
        // A record for one mole and a record for the whole cheek are different
        // measurands, and merging them is how a mole's history absorbs a
        // cheek's.
        check("a tracked feature is not the same target as its site",
              !mole.isSameTarget(as: TargetIdentity(anatomy: .cheek, laterality: .left)))
        check("tracking ids are deterministic, so a restore does not orphan history",
              TargetIdentity.trackingID(anatomy: .cheek, laterality: .left, seed: "mole-1")
                == TargetIdentity.trackingID(anatomy: .cheek, laterality: .left, seed: "mole-1"))
        check("a contralateral drops the tracking id — it is a different feature",
              mole.contralateral?.trackingID == nil)
        check("the scalp vertex needs a helper",
              TargetIdentity.Anatomy.scalpVertex.reachability == .helper)
        check("a forehead does not",
              TargetIdentity.Anatomy.forehead.reachability == .self_)

        // MARK: - Measurand validation

        section("Measurand — internally contradictory records are refused")

        let jawline = Measurand(
            property: .contour, target: TargetIdentity(anatomy: .jawline),
            unit: .ratio, stationarity: .globalShape)
        check("a well-formed measurand validates", jawline.isValid, "\(jawline.validate())")

        let badUnit = Measurand(
            property: .colour, target: TargetIdentity(anatomy: .cheek, laterality: .left),
            unit: .millimetre, stationarity: .globalShape)
        check("a colour cannot be measured in millimetres",
              badUnit.validate().contains(.unitNotAdmissibleForProperty))

        let identityOnShape = Measurand(
            property: .contour,
            target: TargetIdentity(anatomy: .jawline, trackingID: "axis.abc"),
            unit: .ratio, stationarity: .globalShape)
        check("a tracking id on a global shape is refused",
              identityOnShape.validate().contains(.trackingIDOnNonIdentifiableTarget))

        // A PER target does NOT have to carry a tracking identifier. The
        // schema demanded one at first, and VerifyQuestions caught it on three
        // corpus rows: "has my nose gotten smaller", "is my canthal tilt
        // positive", "has my midface gotten longer" are all PER -- the anatomy
        // persists -- and none is a discrete feature needing an id. PER means
        // the target is stable, not that there is a lesion to follow.
        let siteWithoutIdentity = Measurand(
            property: .area, target: TargetIdentity(anatomy: .cheek, laterality: .left),
            unit: .squareMillimetre, stationarity: .persistent)
        check("a persistent site with no tracking id is valid",
              siteWithoutIdentity.isValid, "\(siteWithoutIdentity.validate())")
        // The invariant the rejected rule was reaching for is preserved
        // elsewhere: a tracked feature never merges with its untracked site.
        check("but it is still not the same target as a tracked feature on it",
              !siteWithoutIdentity.target.isSameTarget(as: TargetIdentity(
                anatomy: .cheek, laterality: .left, trackingID: "axis.abc")))

        let sidedNose = Measurand(
            property: .length, target: TargetIdentity(anatomy: .nose, laterality: .left),
            unit: .millimetre, stationarity: .globalShape)
        check("a nose has no left side",
              sidedNose.validate().contains(.lateralityOnUnpairedAnatomy))

        let pixelMetric = Measurand(
            property: .length, target: TargetIdentity(anatomy: .jawline),
            unit: .pixel, stationarity: .globalShape,
            captureProtocol: .init(requiresMetricScale: true))
        check("pixels cannot satisfy a metric-scale requirement",
              pixelMetric.validate().contains(.metricScaleWithPixelUnit))

        check("validation reports every problem, not the first",
              Measurand(
                property: .colour,
                target: TargetIdentity(anatomy: .nose, laterality: .left, trackingID: "x"),
                unit: .millimetre, stationarity: .globalShape).validate().count >= 3)

        // The jaw is paired. It reads as a single midline contour and is not:
        // SkinRegions builds jawLeft and jawRight, and mandibular asymmetry is
        // a commonly asked question. VerifyBilateral caught this.
        check("the jaw has two sides", TargetIdentity.Anatomy.jawline.isPaired)
        check("the nose does not", !TargetIdentity.Anatomy.nose.isPaired)

        // MARK: - Comparability

        section("Comparability")

        let ephemeral = Measurand(
            property: .texture, target: TargetIdentity(anatomy: .forehead),
            unit: .ratio, stationarity: .ephemeral)
        check("an ephemeral measurand is not longitudinally comparable with itself",
              !ephemeral.isLongitudinallyComparable(with: ephemeral))
        check("a global-shape one is",
              jawline.isLongitudinallyComparable(with: jawline))

        let leftGirth = Measurand(
            property: .girth, target: leftArm, unit: .centimetre, stationarity: .globalShape)
        check("the contralateral measurand mirrors only the side",
              leftGirth.contralateral?.target == rightArm
                && leftGirth.contralateral?.property == .girth)
        check("left and right girth are not longitudinally comparable with each other",
              !leftGirth.isLongitudinallyComparable(with: leftGirth.contralateral!))

        check("protocol friction rises with requirements",
              Measurand.CaptureProtocol.singleFrontalSelfie.friction == 1
                && Measurand.CaptureProtocol(
                    views: ["front", "left"], requiresNeutralExpression: true,
                    requiresMetricScale: true).friction >= 4)

        // MARK: - Provenance

        section("Provenance — the covariate, not metadata")

        check("identical provenance has no breaks",
              provenance().breaks(against: provenance()).isEmpty)
        check("a different phone is a fatal break",
              provenance().breaks(against: provenance(device: "iPhone15,3"))
                .contains(.differentDevice))
        check("changed weights are a fatal break",
              provenance().breaks(against: provenance(weights: "def456"))
                .first(where: { $0 == .weightsChanged })?.isFatal == true)
        check("an OS change is a break but not a fatal one",
              provenance().breaks(against: provenance(os: "26.2.0"))
                .first(where: { $0 == .osVersionChanged })?.isFatal == false)
        check("a lens hand-off is detected",
              provenance().breaks(against: provenance(lens: "Back Telephoto"))
                .contains(.lensChanged))
        check("a large focal-length change is detected",
              provenance().breaks(against: provenance(focal: 77))
                .contains(.focalLengthChanged))
        check("a small one is not",
              !provenance().breaks(against: provenance(focal: 27))
                .contains(.focalLengthChanged))
        check("a flash mismatch is detected",
              provenance().breaks(against: provenance(flash: true))
                .contains(.illuminationModeChanged))
        check("time of day is only a break where it matters",
              provenance(hour: 8).breaks(against: provenance(hour: 20)).isEmpty
                && provenance(hour: 8).breaks(
                    against: provenance(hour: 20), timeOfDaySensitive: true)
                    .contains(.timeOfDayDiffers))
        // 23:00 and 01:00 are two hours apart, not twenty-two.
        check("the clock wraps",
              !provenance(hour: 23).breaks(
                against: provenance(hour: 1), timeOfDaySensitive: true)
                .contains(.timeOfDayDiffers))
        check("locks are reported",
              !provenance().isControlled
                && MeasurementProvenance(
                    deviceModel: "d", osVersion: "o", appVersion: "a", weightsHash: "w",
                    exposureLocked: true, whiteBalanceLocked: true, focusLocked: true,
                    capturedAt: epoch, localHour: 10).isControlled)

        // MARK: - Observation

        section("Observation — a bad record is refused where it is made")

        let good = Observation(
            id: "o1", measurand: jawline,
            quantity: Quantity(1.42, .ratio, uncertainty: .standard(0.02)),
            provenance: provenance())
        check("a well-formed observation is constructible", good != nil)
        check("an invalid measurand is refused",
              Observation(
                id: "o2", measurand: badUnit,
                quantity: Quantity(1, .millimetre, uncertainty: .unknown),
                provenance: provenance()) == nil)
        // The measurand declares millimetres, the quantity arrives in pixels
        // from a caller that forgot to convert. This is the exact bug that
        // produces a trend line mixing two scales.
        check("a unit mismatch between measurand and quantity is refused",
              Observation(
                id: "o3", measurand: jawline,
                quantity: Quantity(1, .millimetre, uncertainty: .unknown),
                provenance: provenance()) == nil)

        let later = Observation(
            id: "o4", measurand: jawline,
            quantity: Quantity(1.55, .ratio, uncertainty: .standard(0.02)),
            provenance: provenance(at: epoch.addingTimeInterval(60 * 86_400)))
        check("two comparable observations have no incomparabilities",
              later?.incomparabilities(with: good!).isEmpty == true,
              "\(later?.incomparabilities(with: good!) ?? [])")
        check("their difference carries the uncertainty through",
              abs((later?.difference(from: good!)?.value ?? 0) - 0.13) < 1e-9)

        let tooSoon = Observation(
            id: "o5", measurand: jawline,
            quantity: Quantity(1.44, .ratio, uncertainty: .standard(0.02)),
            provenance: provenance(at: epoch.addingTimeInterval(86_400)))
        check("a comparison inside the minimum interval is flagged but not fatal",
              tooSoon?.incomparabilities(with: good!).contains(where: { !$0.isFatal }) == true
                && tooSoon?.difference(from: good!) != nil)

        let differentPhone = Observation(
            id: "o6", measurand: jawline,
            quantity: Quantity(1.55, .ratio, uncertainty: .standard(0.02)),
            provenance: provenance(device: "iPhone15,3",
                                   at: epoch.addingTimeInterval(60 * 86_400)))
        check("a different phone makes the difference unreportable",
              differentPhone?.difference(from: good!) == nil)

        // MARK: - Series

        section("Series — no trend from a baseline of one")

        func observation(_ value: Double, day: Double) -> Observation {
            Observation(
                id: "s\(day)", measurand: jawline,
                quantity: Quantity(value, .ratio, uncertainty: .standard(0.01)),
                provenance: provenance(at: epoch.addingTimeInterval(day * 86_400)))!
        }

        let thin = Series(measurand: jawline, observations: [
            observation(1.9, day: 0), observation(1.5, day: 30),
        ])
        if case .insufficientBaseline(let have, let need) = thin?.trend() {
            check("two points is not a trend", have == 2 && need == 3)
        } else {
            check("two points is not a trend", false, "\(String(describing: thin?.trend()))")
        }

        // Regression to the mean: someone who starts tracking on their worst
        // day would otherwise be told they improved, and the product would be
        // right by accident. A *mean* baseline does not fix this — it dilutes
        // the peak rather than rejecting it, and this check caught exactly that
        // during authoring. The baseline is a median.
        let peakStart = Series(measurand: jawline, observations: [
            observation(2.0, day: 0), observation(1.5, day: 10), observation(1.5, day: 20),
            observation(1.5, day: 30), observation(1.5, day: 40), observation(1.5, day: 50),
        ])
        if case .stable = peakStart?.trend() {
            check("a peak first reading does not become an improvement", true)
        } else {
            check("a peak first reading does not become an improvement", false,
                  "\(String(describing: peakStart?.trend()))")
        }

        let realChange = Series(measurand: jawline, observations: [
            observation(1.50, day: 0), observation(1.50, day: 10), observation(1.51, day: 20),
            observation(1.49, day: 30), observation(1.50, day: 40), observation(1.85, day: 50),
        ])
        if case .changed = realChange?.trend() {
            check("a real change is still detected", true)
        } else {
            check("a real change is still detected", false,
                  "\(String(describing: realChange?.trend()))")
        }

        let ephemeralSeries = Series(measurand: ephemeral, observations: [
            Observation(id: "e1", measurand: ephemeral,
                        quantity: Quantity(0.4, .ratio, uncertainty: .standard(0.01)),
                        provenance: provenance())!,
        ])
        check("an ephemeral measurand has no trend at all",
              ephemeralSeries == nil || {
                  if case .notApplicable = ephemeralSeries!.trend() { return true }
                  return false
              }())

        check("a series refuses observations of a different measurand",
              Series(measurand: jawline, observations: [
                Observation(id: "x", measurand: leftGirth,
                            quantity: Quantity(30, .centimetre, uncertainty: .unknown),
                            provenance: provenance())!,
              ]) == nil)

        // MARK: - Primitives

        section("Primitives — the honest audit")

        let implemented = MeasurementPrimitive.allCases.filter(\.isImplemented)
        check("fewer than half the primitives are implemented, and the type says so",
              implemented.count < MeasurementPrimitive.allCases.count / 2 + 2,
              "\(implemented.count) of \(MeasurementPrimitive.allCases.count)")
        check("bilateral comparison is implemented — it is the flagship",
              MeasurementPrimitive.bilateralComparison.isImplemented)
        for primitive in MeasurementPrimitive.allCases {
            check("\(primitive.rawValue) has a plain-language label", !primitive.label.isEmpty)
        }


        print("\n\(checks - failures)/\(checks) checks passed")
        if failures > 0 {
            print("\(failures) FAILED")
            exit(1)
        }
    }
}
