import Foundation

/// What makes a frame usable for a left-versus-right comparison.
///
/// ## The one confound a bilateral design does not cancel
///
/// The dossier's claim for §10.1 is sweeping and correct: in a single frame the
/// two sides share illumination, camera, white balance, pose and physiological
/// state, so *"every drift term cancels"*.
///
/// Every drift term between **sessions**. Within one frame there is exactly one
/// way for the two sides to differ for a non-bodily reason, and it is the
/// obvious one: **the light can fall unevenly across the face.** A window on
/// the left makes the left cheek brighter, and a colour or texture measurement
/// will faithfully report that the left side is different.
///
/// This is not a hypothetical. `QualityImpact` already lists `.symmetry` as
/// invalidated by `unevenIllumination` and by `hardShadow`, which was written
/// before this module existed and independently arrived at the same conclusion.
/// This file is where that knowledge is enforced rather than merely recorded.
///
/// The second failure is pose: a head turned even slightly foreshortens one
/// side, so a width or contour measurement finds a real difference in the
/// image that does not exist in the person.
enum BilateralGate {

    /// Why a frame cannot support a bilateral comparison.
    enum Failure: String, Sendable, Equatable {
        /// The illumination differs across the face.
        case unevenIllumination
        /// A hard shadow crosses one side.
        case hardShadow
        /// The head is turned, so one side is foreshortened.
        case posed
        /// The two regions differ in brightness beyond what the quality gate
        /// caught, which usually means one side is partly shaded.
        case sideBrightnessMismatch
        /// The frame is unusable for any measurement.
        case frameUnusable

        var explanation: String {
            switch self {
            case .unevenIllumination:
                return "The light is falling more on one side than the other, so "
                    + "a left-right comparison would measure the lighting rather "
                    + "than you. Turn so the light reaches both sides evenly."
            case .hardShadow:
                return "There is a shadow across part of your face, which a "
                    + "left-right comparison cannot see past. Open shade works well."
            case .posed:
                return "Your head is turned, which makes the far side look smaller "
                    + "than it is. Look straight at the camera."
            case .sideBrightnessMismatch:
                return "One side of this photo is noticeably brighter than the "
                    + "other. Facing a window rather than standing beside one "
                    + "usually fixes it."
            case .frameUnusable:
                return "This photo could not be measured."
            }
        }
    }

    /// Pixels needed on each side.
    ///
    /// Below this the per-side statistic is too unstable to difference, and a
    /// difference of two unstable numbers is worse than either.
    static let minimumSamplesPerSide = 1_500

    /// Largest tolerated ratio between the two sides' mean brightness.
    ///
    /// A 10% difference in mean luma across the face is enough to shift a
    /// colour or texture measurement by more than a real asymmetry would.
    ///
    /// PROVENANCE: chosen, NOT validated. This is the threshold most likely to
    /// be wrong on real photographs, and it is deliberately tighter than
    /// `QualityThresholds.illuminationAsymmetryMarginal` because a bilateral
    /// comparison is *specifically* a lateral measurement — the whole-face
    /// asymmetry gate is a general check and this is the case it was written
    /// for.
    static let maximumSideBrightnessRatio = 0.10

    /// Evaluate a frame. Nil means it is suitable.
    static func evaluate(
        quality: QualityReport,
        left: BilateralComparison.Side,
        right: BilateralComparison.Side
    ) -> Failure? {
        // An unassessed frame asserts nothing, so it cannot justify blocking —
        // the same rule QualityGate follows, and for the same reason.
        if !quality.isUnassessed {
            if quality.isUnusable { return .frameUnusable }
            if quality.blockedMeasurands.contains(.symmetry) {
                // Report the specific cause rather than "symmetry blocked", so
                // the person gets an instruction rather than a category.
                for finding in quality.activeFindings where finding.severity == .disqualifying {
                    switch finding.defect {
                    case .unevenIllumination: return .unevenIllumination
                    case .hardShadow:         return .hardShadow
                    case .posed:              return .posed
                    default:                  continue
                    }
                }
                return .unevenIllumination
            }
        }

        // The direct check, independent of the quality gate. It exists because
        // the quality gate measures illumination over the *whole face mask*,
        // and a comparison of two specific regions can be spoiled by a
        // brightness difference too local for that to catch.
        let mean = (left.meanLuma + right.meanLuma) / 2
        if mean > 1 {
            let ratio = abs(left.meanLuma - right.meanLuma) / mean
            if ratio > maximumSideBrightnessRatio { return .sideBrightnessMismatch }
        }

        return nil
    }
}

/// What counts as a *normal* left-right difference.
///
/// ## Why this exists at all
///
/// Nearly everyone is measurably asymmetric. A product that reports every
/// asymmetry it can measure would tell almost every user that their face is
/// lopsided — true, useless, and squarely in the corpus's `safe: 1`
/// appearance-anxiety class, which it flags as "**New axis, absent from every
/// capability taxonomy**".
///
/// So a difference has to clear two bars: bigger than the instrument's error,
/// *and* bigger than the asymmetry people have anyway. This type is the second.
///
/// ## Where the numbers come from, and how far to trust them
///
/// The one figure the corpus supplies is a perceptual threshold rather than an
/// anatomical distribution: question A11 records that asymmetry becomes
/// noticeable at roughly **3.4 mm to a lay observer and 2.5 mm to a clinician**
/// [paper, via the corpus].
///
/// That is a genuinely useful anchor and it is not a population distribution.
/// Everything else here is `[inference]` from it, and `isPopulationDerived`
/// says so per reference so a screen can decline to make a population claim.
struct AsymmetryReference: Sendable, Equatable {

    /// The difference below which an asymmetry is unremarkable.
    let normalThreshold: Double
    let unit: MeasurandUnit
    /// Whether this came from a measured population or was inferred.
    let isPopulationDerived: Bool
    /// Where it came from, shown wherever the number is.
    let source: String

    func isBeyondNormal(_ magnitude: Double, unit other: MeasurandUnit) -> Bool {
        guard let converted = other.convert(magnitude, to: unit) else {
            // Not comparable. The honest answer is "we cannot say this is
            // beyond normal", not "it is".
            return false
        }
        return converted > normalThreshold
    }

    /// Perceptual threshold for facial asymmetry.
    ///
    /// The lay figure rather than the clinician one, because the person looking
    /// is a lay observer — and because reporting an asymmetry a clinician could
    /// see but nobody else can is exactly the kind of true, useless, anxious
    /// number this reference exists to suppress.
    static let facialPerceptual = AsymmetryReference(
        normalThreshold: 3.4,
        unit: .millimetre,
        isPopulationDerived: false,
        source: "Perceptual threshold, ~3.4 mm for a lay observer "
            + "[paper, via brownfield question A11]")

    /// For scale-free ratio measurements.
    ///
    /// PROVENANCE: `[inference]`. A 4% side-to-side difference in a
    /// scale-free measure is roughly where the facial perceptual threshold
    /// lands for a typical face width, and that derivation is an
    /// approximation. It is the weakest number in this module.
    static let ratioInferred = AsymmetryReference(
        normalThreshold: 0.04,
        unit: .ratio,
        isPopulationDerived: false,
        source: "[inference] scaled from the 3.4 mm perceptual threshold; "
            + "no population distribution was found")

    /// Limb girth asymmetry.
    ///
    /// PROVENANCE: `[inference]`. Dominant-arm hypertrophy is well known to be
    /// real and its distribution was not researched here. Marked
    /// non-population-derived so no screen quotes it as a norm.
    static let limbGirthInferred = AsymmetryReference(
        normalThreshold: 10,
        unit: .millimetre,
        isPopulationDerived: false,
        source: "[inference] dominant-limb difference is normal; "
            + "no population distribution was found")

    /// The reference for a measurand, or nil where none is defensible.
    ///
    /// Returning nil is the honest answer for most measurands, and it is why
    /// `Verdict.asymmetric` carries `beyondNormal` as a `Bool` that defaults to
    /// false rather than as an optional the UI might coerce.
    static func reference(for measurand: Measurand) -> AsymmetryReference? {
        switch measurand.unit {
        case .millimetre, .centimetre:
            switch measurand.target.anatomy {
            case .upperArm, .forearm, .thigh, .calf:
                return limbGirthInferred
            default:
                return facialPerceptual
            }
        case .ratio:
            return ratioInferred
        default:
            return nil
        }
    }
}
