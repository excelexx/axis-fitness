import Foundation

/// Comparing one side of the body against the other, in a single frame.
///
/// ## Why this is the most valuable thing in the product
///
/// From `brownfield/expansion/QUESTION_SPACE_STRESS_TEST.md` §10.1, which
/// titles it *"Contralateral / split-body control replaces longitudinal
/// registration"*:
///
/// > **Replaces:** longitudinal correspondence, illumination normalisation
/// > across sessions, device drift handling, seasonal modelling — *all of it*,
/// > for 31 questions (18%).
/// >
/// > When both the treated and untreated side appear in the same frame, the
/// > comparison is made under identical illumination, identical camera,
/// > identical white balance, identical pose and identical physiological state.
/// > Every drift term cancels.
///
/// Read that list against what the rest of this codebase spends its effort on.
/// `CaptureProvenance` exists to detect device drift. `QualityCalibration`
/// exists because thresholds might not predict repeatability across sessions.
/// `PersonalNoise` exists to measure how much a reading moves between captures.
/// **A bilateral comparison needs none of it**, because there is only one
/// capture and the control is in the same photograph as the target.
///
/// It is also the only thing this product can answer *today*, with no history
/// at all — which under `CONSUMER_REFRAME.md`'s ordering (low friction first)
/// makes it the obvious flagship, and is why `STATE.md` next action 3 is "ship
/// the contralateral-pair question end to end. Zero nuisance, answerable
/// today."
///
/// ## The risk the dossier names, and this file implements
///
/// > **Risk:** genuinely bilateral conditions (symmetric oedema, generalised
/// > eczema) have no valid control side, and the compiler must detect this
/// > rather than silently producing a null.
///
/// That is `Verdict.noValidControl`. If both sides are affected, the difference
/// between them is near zero — and *near zero is exactly what "both sides are
/// fine" looks like*. The two are indistinguishable from the difference alone,
/// and reporting "no asymmetry detected" to someone with symmetric swelling is
/// the worst output this module could produce.
enum BilateralComparison {

    /// One side's reading, with the region it came from.
    struct Side: Sendable, Equatable {
        let laterality: TargetIdentity.Laterality
        let quantity: Quantity
        /// Pixels the measurement was taken over, for a coverage check.
        let sampleCount: Int
        /// Mean luma of the region, used to detect uneven lighting between the
        /// two sides — the one confound a single frame does *not* cancel.
        let meanLuma: Double
    }

    enum Verdict: Sendable, Equatable {
        /// One side differs from the other by more than natural asymmetry.
        case asymmetric(
            difference: Quantity,
            larger: TargetIdentity.Laterality,
            beyondNormal: Bool)
        /// The two sides match within natural asymmetry.
        case symmetric(within: Quantity)
        /// Both sides read as affected, so neither is a control.
        ///
        /// The dossier's named risk. Not the same as `symmetric`, and the
        /// difference is the whole value of this case.
        case noValidControl(reason: String)
        /// The frame cannot support a bilateral comparison.
        case frameUnsuitable(BilateralGate.Failure)
        /// Not enough of one side was measured.
        case insufficientCoverage(side: TargetIdentity.Laterality)
    }

    struct Result: Sendable, Equatable {
        let measurand: Measurand
        let left: Side
        let right: Side
        let verdict: Verdict
        /// The signed difference, left minus right, when one could be computed.
        let difference: Quantity?
        /// The reference used to decide what counts as beyond normal.
        let reference: AsymmetryReference?
    }

    /// Compare two sides measured from the same frame.
    ///
    /// - Parameters:
    ///   - quality: the capture-quality report for the frame. Required, not
    ///     optional-with-a-default, because the single failure mode that
    ///     survives a bilateral design is asymmetric illumination — and a
    ///     caller that could omit the check would omit it.
    ///   - affectedBoth: whether the person has said both sides are affected.
    ///     Passed in because no measurement can establish it: symmetric
    ///     bilateral disease and bilateral health produce the same number.
    static func compare(
        measurand: Measurand,
        left: Side,
        right: Side,
        quality: QualityReport,
        reference: AsymmetryReference? = nil,
        affectedBoth: Bool = false
    ) -> Result {
        // The frame first. A bilateral comparison under side lighting measures
        // the lamp, and QualityImpact already knows that `unevenIllumination`
        // and `hardShadow` block `.symmetry`.
        if let failure = BilateralGate.evaluate(
            quality: quality, left: left, right: right) {
            return Result(
                measurand: measurand, left: left, right: right,
                verdict: .frameUnsuitable(failure),
                difference: nil, reference: reference)
        }

        // Each side reports which side of the *person* it is, which is not
        // which side of the image it came from — see BilateralExtractor.
        // Orientation. Reading `.left` and `.right` literally here was a real
        // bug: on a selfie every verdict named the wrong side, consistently,
        // which reads as a finding rather than as an error.
        if left.sampleCount < BilateralGate.minimumSamplesPerSide {
            return Result(
                measurand: measurand, left: left, right: right,
                verdict: .insufficientCoverage(side: left.laterality),
                difference: nil, reference: reference)
        }
        if right.sampleCount < BilateralGate.minimumSamplesPerSide {
            return Result(
                measurand: measurand, left: left, right: right,
                verdict: .insufficientCoverage(side: right.laterality),
                difference: nil, reference: reference)
        }

        guard let difference = left.quantity - right.quantity else {
            return Result(
                measurand: measurand, left: left, right: right,
                verdict: .noValidControl(
                    reason: "These two readings cannot be subtracted from each other."),
                difference: nil, reference: reference)
        }

        // The named risk. When the person has said both sides are affected,
        // a small difference means "equally affected", not "fine" — and the
        // arithmetic cannot tell those apart.
        if affectedBoth {
            return Result(
                measurand: measurand, left: left, right: right,
                verdict: .noValidControl(
                    reason: "You've said both sides are affected, so neither one "
                        + "can act as a comparison. A photo from before would "
                        + "answer this better than left-versus-right."),
                difference: difference, reference: reference)
        }

        let larger: TargetIdentity.Laterality =
            difference.value >= 0 ? left.laterality : right.laterality
        let magnitude = abs(difference.value)

        // Two thresholds, and both matter.
        //
        // The measurement threshold asks whether the difference is bigger than
        // the instrument's own error. The *normal* threshold asks whether it is
        // bigger than the asymmetry a person has anyway — and almost everyone
        // has some. A product that reports every measurable asymmetry would
        // tell nearly every user that their face is lopsided, which is true,
        // useless, and lands squarely in the `safe: 1` appearance-anxiety class.
        let measurable = difference.uncertainty.standardError.map { error in
            error > 0 && magnitude > StatsDistribution.normalQuantile(0.975) * error
        } ?? false

        guard measurable else {
            let bound = difference.uncertainty.standardError.map {
                Quantity(StatsDistribution.normalQuantile(0.975) * $0,
                         difference.unit, uncertainty: .unknown)
            } ?? Quantity.unmeasuredUncertainty(0, difference.unit)
            return Result(
                measurand: measurand, left: left, right: right,
                verdict: .symmetric(within: bound),
                difference: difference, reference: reference)
        }

        let beyondNormal = reference?.isBeyondNormal(magnitude, unit: difference.unit) ?? false
        return Result(
            measurand: measurand, left: left, right: right,
            verdict: .asymmetric(
                difference: difference, larger: larger, beyondNormal: beyondNormal),
            difference: difference, reference: reference)
    }

    // MARK: - Wording

    /// What to tell the person.
    ///
    /// Phrasing matters more here than anywhere else in the app. Every
    /// bilateral question in the corpus carries `safe: 1` or higher, and
    /// telling someone their face is asymmetric is a sentence they will
    /// remember. So: a measurable-but-normal asymmetry is reported as normal
    /// *first* and measured second.
    static func message(for result: Result) -> String {
        switch result.verdict {
        case .frameUnsuitable(let failure):
            return failure.explanation

        case .insufficientCoverage(let side):
            return "Not enough of your \(side.label) side was visible in this photo."

        case .noValidControl(let reason):
            return reason

        case .symmetric(let bound):
            return "Your two sides match, to within \(bound.displayString) — "
                + "which is as close as this photo can measure."

        case .asymmetric(let difference, let larger, let beyondNormal):
            let side = larger.label
            if !beyondNormal {
                // Normal first. Almost everyone is measurably asymmetric.
                return "Your \(side) side measures slightly larger, by "
                    + "\(Quantity(abs(difference.value), difference.unit, uncertainty: difference.uncertainty).displayString). "
                    + "That is within the range most people show — near-perfect "
                    + "symmetry is the unusual case."
            }
            return "Your \(side) side measures larger by "
                + "\(Quantity(abs(difference.value), difference.unit, uncertainty: difference.uncertainty).displayString), "
                + "which is more than most people show."
        }
    }

    /// Whether this result should be shown at all.
    ///
    /// False for a normal asymmetry on a high-safety question. The measurement
    /// succeeded; showing it is what would do harm, and the corpus's `safe`
    /// axis exists because no technical taxonomy had a field for that.
    static func shouldSurface(_ result: Result, safety: QuestionAxes.SafetyClass) -> Bool {
        guard safety == .highRisk else { return true }
        if case .asymmetric(_, _, let beyondNormal) = result.verdict {
            return beyondNormal
        }
        return false
    }
}
