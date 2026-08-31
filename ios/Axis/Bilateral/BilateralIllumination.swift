import Foundation

/// How unevenly the two sides were lit, and what that costs each kind of
/// measurement.
///
/// ## The second confound, and the one that separates cleanly
///
/// `BilateralPose` handles geometry. This handles everything measured from
/// pixel values — erythema, pigment, texture, shine — where the dominant
/// confound is that almost nobody is lit symmetrically. A window, a lamp, the
/// sun through a car window: any of them puts more light on one side of the
/// face than the other, and a side that is more brightly lit reads as redder,
/// lighter, and smoother than its twin.
///
/// Three of the eighteen bilateral questions are colour questions — *is my
/// redness worse after wine*, *am I more sun-damaged on my driving side*, *is
/// my contact dermatitis from the new watch strap* — and the third of those is
/// asking Axis to attribute a cause. Answering any of them from an asymmetric
/// key light would produce a finding that is entirely an artefact of where the
/// person was standing.
///
/// ## Why this is separable and pose is not
///
/// Uneven lighting has a property yaw does not: it is **global**. A light to
/// one side raises every region on that side by roughly the same factor, while
/// a real localised finding — dermatitis on one cheek, a sunburnt driving side
/// — is confined to some regions and not others.
///
/// So the two are decomposed rather than lumped:
///
///  - the **global tilt** is the median log-ratio across all region pairs. A
///    median rather than a mean because one genuinely affected pair must not
///    drag the estimate of the lighting toward itself, which is precisely how
///    a real finding would erase its own evidence;
///  - the **per-pair residual** is what is left after removing that tilt, and
///    it is the only part treated as a finding.
///
/// This is the negative-control idea from `ChangeReport` turned sideways. There
/// the control is a region expected not to change over time; here it is the
/// other region pairs, expected to share the lighting but not the condition.
///
/// ## Why a large tilt is refused rather than corrected
///
/// The correction above is a single multiplicative factor, which is only the
/// right model while the shading is mild. Past that, the lit side clips toward
/// white and the shadowed side crushes toward black, both non-linearly and both
/// in the direction that destroys the chroma the measurement wants. Dividing
/// out a ratio at that point produces a number that looks corrected and is not,
/// which is worse than no number.
enum BilateralIllumination {

    /// Log-ratio beyond which a colour or texture comparison is withheld.
    ///
    /// `0.22` in natural log is about a 25% brightness difference between the
    /// two sides. Chosen as the point where a single multiplicative correction
    /// stops describing the shading: below it the two sides are on the same
    /// part of the response curve, above it they are not.
    ///
    /// **This threshold is reasoned, not measured.** It has the same standing
    /// as the capture-quality thresholds recorded as calibrated on a synthetic
    /// fixture in `brownfield/STATE.md`, and it should be re-derived against
    /// real captures before anyone treats a near-threshold verdict as
    /// authoritative. `BilateralGate` reports which side of it a frame fell on
    /// so that the dependence is visible rather than buried.
    static let refuseAboveLogRatio = 0.22

    /// How far the tilt estimate itself moves between two measurements of the
    /// same face.
    ///
    /// **Measured.** Re-detecting the same photograph from its mirror moved
    /// `|tilt|` by a median of **0.029** over nine faces. The tilt is a median
    /// over three to five region pairs, and a median over so few values moves
    /// when the landmarks do.
    ///
    /// It matters because a hard threshold on a noisy quantity is not a
    /// reproducible decision. One photograph in the sample sat at 0.185 one way
    /// round and 0.246 the other, straddling the 0.220 refusal — so whether its
    /// colour comparisons were admitted depended on which way the image was
    /// flipped, which is not a property of the person.
    ///
    /// So the gate fails closed: a frame is refused when the tilt could
    /// plausibly exceed the threshold, not only when the point estimate does.
    /// That refuses more photographs, which is the right direction for a gate
    /// whose purpose is to keep the lighting out of the measurement.
    ///
    /// **The median, deliberately, and this is a real limitation.** The same
    /// run puts the p90 at 0.127, but with nine samples the p90 *is* the
    /// maximum and is not a tail estimate. Charging 0.127 would drop the
    /// effective threshold to 0.093 — under a 10% brightness difference — and
    /// refuse most ordinary indoor photographs on the strength of one outlier.
    /// The median is the robust choice available at this sample size, and it
    /// is not enough to make every near-threshold case reproducible: the
    /// photograph above still falls either side of 0.191 when flipped.
    ///
    /// Fixing that properly needs more photographs, not a different constant.
    ///
    /// **The worst movement observed, not the median.** Two independent
    /// measurements exist and they disagree about how much room to leave:
    /// re-detecting from a mirror moved the tilt by a median of 0.029, while
    /// re-taking the photograph slightly differently — six percent of exposure,
    /// three percent of framing, a degree and a half of tilt — moved it by up
    /// to **0.0587**.
    ///
    /// The larger figure wins, because the smaller one demonstrably did not
    /// work. At 0.029 the effective threshold was 0.191, and a photograph
    /// sitting at 0.185 produced a finding that **vanished when the exposure
    /// was raised by six percent** — the gate flipped, not the face. A gate
    /// whose decision depends on the exposure of the same scene is not a gate.
    ///
    /// At 0.06 that photograph is refused every time, which is the correct
    /// answer for a frame whose lighting cannot be assessed reproducibly.
    ///
    /// PROVENANCE: `[measured]` — `Tools/VerifyAgainstPhotographs.swift`, nine
    /// faces across five perturbations, `make photos`. Small: the worst of 45
    /// re-measurements, not a tail estimate.
    static let tiltUncertainty = 0.060

    /// The tilt above which a colour comparison is refused once the estimate's
    /// own uncertainty is taken into account.
    static var refuseAboveEffectiveTilt: Double {
        max(0, refuseAboveLogRatio - tiltUncertainty)
    }

    /// Below this the sides are close enough that the correction is a
    /// formality. Reported so a person can tell "corrected" from "did not need
    /// correcting".
    static let negligibleLogRatio = 0.04

    /// Share of a region's pixels that may be clipped before it is refused.
    ///
    /// ## Why this is separate from the specular gate, and far tighter
    ///
    /// Comparing optical densities by subtraction cancels exposure exactly —
    /// scaling both channels by `k` shifts `erythemaIndex` by `33.5·log₁₀ k` on
    /// both sides, and the difference is untouched. That guarantee holds right
    /// up to the point a channel saturates, and then it fails completely,
    /// because a clipped pixel no longer moves with the exposure at all.
    ///
    /// The measurement is unambiguous. Raising exposure by six percent drifted
    /// a regional erythema difference by 0.14 index points at the median and
    /// 0.59 at worst; *lowering* it by the same six percent drifted 0.03 and
    /// 0.07. That asymmetry has only one cause — brightening clips and
    /// darkening does not — and it was enough to turn an injected flush of
    /// −2.32 into −0.14.
    ///
    /// The specular gate did not catch it: it thresholds at 12% of a region,
    /// which is the right order for "this side is under a highlight" and two
    /// orders too loose for "the invariance no longer holds". A single percent
    /// of clipped pixels is already enough to break subtraction, so that is
    /// where this sits.
    ///
    /// PROVENANCE: `[reasoned]` from the invariance argument, with the
    /// asymmetry above as the evidence that something at this scale was
    /// missing. The exact figure is not measured and 1% is the round number
    /// below the smallest clipped fraction that produced a visible drift.
    static let refuseAboveClippedShare = 0.01

    /// Channel value at or above which a pixel is treated as saturated.
    ///
    /// Per channel, not on luma. A face lit warmly can clip red while green and
    /// blue are still well inside range, and it is precisely the red channel
    /// that `erythemaIndex` weights at 1.335 — so a luma test would miss the
    /// clipping that matters most here.
    static let clippedChannel = 250.0

    /// Specular coverage beyond which shine, not skin, is being measured.
    ///
    /// A highlight is the light source reflected off oil, not a property of the
    /// surface underneath, and it saturates. A side carrying appreciably more
    /// of it will read smoother and lighter no matter what is beneath.
    static let refuseAboveSpecularShare = 0.12

    /// One region pair's brightness on each side.
    struct PairSample: Equatable, Sendable {
        let label: String
        /// Mean luma, 0..255, on the `u < 0` side.
        let negative: Double
        /// Mean luma, 0..255, on the `u > 0` side.
        let positive: Double
        /// Share of the pair's pixels that are specular highlight, worst side.
        let specularShare: Double
        /// Share of the pair's pixels with a saturated channel, worst side.
        let clippedShare: Double

        /// Natural log of positive over negative. Symmetric about zero, so a
        /// tilt one way and the same tilt the other are the same magnitude —
        /// which a plain ratio is not, and which matters because the median
        /// below is taken over signed values.
        var logRatio: Double {
            guard negative > 1, positive > 1 else { return 0 }
            return log(positive / negative)
        }
    }

    /// The lighting across the whole face, and what survives it.
    struct Field: Equatable, Sendable {
        /// The global left/right tilt, as a natural log ratio.
        let tilt: Double
        /// Per-pair log-ratio after the global tilt is removed, keyed by label.
        let residuals: [String: Double]
        /// The worst specular share seen on any pair.
        let specularShare: Double
        /// The worst clipped share seen on any pair.
        let clippedShare: Double
        /// Whether the tilt is small enough that a colour comparison means
        /// anything.
        let admitsColour: Bool
        /// Whether the tilt was large enough to be worth mentioning at all.
        let corrected: Bool

        /// How much of the *un*corrected difference on a pair was lighting.
        ///
        /// Reported so a person who sees a finding shrink after correction can
        /// see what shrank it. A correction that is never shown is a number
        /// changing for reasons the reader cannot audit.
        func attributedToLighting(_ label: String) -> Double? {
            guard let residual = residuals[label] else { return nil }
            let observed = residual + tilt
            guard abs(observed) > 1e-9 else { return 0 }
            return abs(tilt) / abs(observed)
        }
    }

    /// Decompose paired brightness into a global tilt and per-pair residuals.
    ///
    /// With fewer than three pairs the median is not a median and one affected
    /// region can define the "lighting". In that case the tilt is reported as
    /// zero and colour is refused: an uncorrected comparison presented as
    /// corrected is the failure this whole decomposition exists to avoid.
    static func field(from samples: [PairSample]) -> Field {
        let worstSpecular = samples.map(\.specularShare).max() ?? 0
        let worstClipped = samples.map(\.clippedShare).max() ?? 0

        guard samples.count >= 3 else {
            return Field(
                tilt: 0,
                residuals: Dictionary(
                    uniqueKeysWithValues: samples.map { ($0.label, $0.logRatio) }),
                specularShare: worstSpecular,
                clippedShare: worstClipped,
                admitsColour: false,
                corrected: false)
        }

        let ratios = samples.map(\.logRatio).sorted()
        let middle = ratios.count / 2
        let tilt = ratios.count % 2 == 1
            ? ratios[middle]
            : (ratios[middle - 1] + ratios[middle]) / 2

        var residuals: [String: Double] = [:]
        for sample in samples {
            residuals[sample.label] = sample.logRatio - tilt
        }

        return Field(
            tilt: tilt,
            residuals: residuals,
            specularShare: worstSpecular,
            clippedShare: worstClipped,
            // Fails closed. `refuseAboveEffectiveTilt` charges the estimate's
            // own measured uncertainty against it, so a frame near the
            // boundary is refused rather than admitted on a number that would
            // land the other side of it if measured again. Clipping is refused
            // outright: past it, comparing densities by subtraction stops
            // cancelling exposure, which is the whole basis of the comparison.
            admitsColour: abs(tilt) <= refuseAboveEffectiveTilt
                && worstSpecular <= refuseAboveSpecularShare
                && worstClipped <= refuseAboveClippedShare,
            corrected: abs(tilt) > negligibleLogRatio)
    }

    /// A sentence describing the lighting, for the report.
    ///
    /// Written to be useful rather than reassuring: someone told their lighting
    /// was uneven can move and take another photograph, which is the only thing
    /// that actually fixes it.
    static func summary(_ field: Field) -> String {
        if field.clippedShare > refuseAboveClippedShare {
            return "Part of your skin is overexposed — bright enough that the "
                + "camera ran out of range and stopped recording differences. "
                + "Nothing measured there can be compared. Try again with less "
                + "light on you, or step out of direct sun."
        }
        if field.specularShare > refuseAboveSpecularShare {
            return "One side is catching a highlight. That is the light "
                + "reflecting off the surface, not the skin underneath, and it "
                + "makes that side read smoother and lighter than it is."
        }
        if !field.admitsColour {
            let percent = Int(((exp(abs(field.tilt)) - 1) * 100).rounded())
            return "One side of your face is about \(percent)% brighter than "
                + "the other. That is too uneven to compare colour across — "
                + "turn so the light falls on you evenly, or step away from it."
        }
        if field.corrected {
            let percent = Int(((exp(abs(field.tilt)) - 1) * 100).rounded())
            return "One side was about \(percent)% brighter. That much has been "
                + "divided out, using the other regions of your face as the "
                + "reference for what the lighting was doing."
        }
        return "Both sides were lit evenly enough to compare directly."
    }
}
