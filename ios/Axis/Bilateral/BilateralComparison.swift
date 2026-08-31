import Foundation

/// What one paired reading actually supports saying.
///
/// ## Four outcomes, not two
///
/// The obvious shape for this is a boolean — the sides differ, or they do not.
/// That shape is wrong here, and the reason is the same one that runs through
/// `BodyAnalyzedMetric` and `VerdictNarrator`: several different situations all
/// produce "no finding", and telling a person the wrong one is its own error.
///
///  - **withheld** — the frame could not support the measurement. Nothing is
///    known. This is not "your sides match".
///  - **indistinguishable** — measured, and the difference is inside what the
///    capture could have manufactured. Also not "your sides match" — it is "if
///    there is a difference, it is smaller than this photo can resolve".
///  - **belowPerception** — measured, real, larger than the capture noise, and
///    smaller than the smallest asymmetry anyone notices. This is the outcome
///    that stops Axis from being a machine for finding things to worry about,
///    and it only exists because the corpus supplies a perceptual threshold
///    with provenance.
///  - **present** — clears both floors.
///
/// The third of those is the one a competitor product does not have, and it is
/// the reason a bilateral feature is safe to ship at all. Every face is
/// asymmetric under a precise enough measurement. A tool that reports every
/// measurable asymmetry to someone who opened it because they were already
/// worried about their face is not a measurement tool, it is an anxiety
/// amplifier — which is exactly what `safe = 2` in the corpus is flagging.
struct BilateralComparison: Equatable, Sendable {

    enum Outcome: Equatable, Sendable {
        case withheld(BilateralGate.Refusal)
        case indistinguishable(floor: Double)
        case belowPerception(magnitude: Double, threshold: Double)
        case present(magnitude: Double, floor: Double)

        var isFinding: Bool {
            if case .present = self { return true }
            return false
        }

        var wasMeasured: Bool {
            if case .withheld = self { return false }
            return true
        }
    }

    let reading: BilateralReading
    let outcome: Outcome
    /// Which side the difference favours, or `nil` where no direction is
    /// supported. Present even for `belowPerception`, because a person who
    /// asked which side is which deserves the answer once a direction is real,
    /// whether or not the size is worth acting on.
    let larger: BilateralSide?

    var measure: BilateralMeasure { reading.measure }
    var label: String { reading.label }

    /// Judge one reading against a gate decision.
    ///
    /// The whole verdict is here and it is deliberately short: everything hard
    /// happened upstream, in deciding what the floor is. A verdict function
    /// that had to reason about lighting would be a verdict function nobody
    /// could test.
    static func judge(
        _ reading: BilateralReading,
        decision: BilateralGate.Decision,
        control: BilateralControl? = nil,
        perceptualThreshold: Double? = nil
    ) -> BilateralComparison {
        // `admits` is the decision, not `refusal`. An admitted decision can
        // still carry `.pitchUnknown`, which is a caveat the report prints
        // beside a real finding rather than a reason to withhold it — the
        // magnitude is already suppressed for those measures by
        // `BilateralMeasure.admitsMagnitude`.
        guard decision.admits else {
            return BilateralComparison(
                reading: reading,
                outcome: .withheld(decision.refusal ?? .noReference),
                larger: nil)
        }

        // A floor that rests on nothing measured cannot be compared against.
        // `StatsRepeatability` returns `unknown` rather than `unchanged` in the
        // same situation, and for the same reason: an ungrounded zero floor
        // would turn every difference into a finding.
        guard decision.floorIsGrounded else {
            return BilateralComparison(
                reading: reading,
                outcome: .withheld(.noReference),
                larger: nil)
        }

        guard let observed = reading.comparableDifference else {
            return BilateralComparison(
                reading: reading,
                outcome: .withheld(.noReference),
                larger: nil)
        }

        // Judged on the residual, not the raw difference. The whole-side
        // component every pair shares is reported separately by
        // `BilateralGlobalFinding`, because from one frame it cannot be told
        // apart from the room's lighting — see BilateralControl.
        let fraction = control.map { $0.residual(observed, for: reading.label) } ?? observed
        let magnitude = abs(fraction)
        let side: BilateralSide = fraction > 0 ? .positiveU : .negativeU

        guard magnitude > decision.floor else {
            return BilateralComparison(
                reading: reading,
                outcome: .indistinguishable(floor: decision.floor),
                larger: nil)
        }

        if let threshold = perceptualThreshold, magnitude < threshold {
            return BilateralComparison(
                reading: reading,
                outcome: .belowPerception(magnitude: magnitude, threshold: threshold),
                larger: side)
        }

        return BilateralComparison(
            reading: reading,
            outcome: .present(magnitude: magnitude, floor: decision.floor),
            larger: side)
    }

    /// The finding as a sentence, in the person's own framing of the sides.
    ///
    /// Every branch says what is known *and* what that does not mean. The
    /// second half is not padding: "we could not measure this" and "your sides
    /// match" are the two readings a person will take from a null result, and
    /// only one of them is ever true.
    func sentence(subject: BilateralSubject) -> String {
        switch outcome {
        case let .withheld(refusal):
            return refusal.summary

        case let .indistinguishable(floor):
            let percent = magnitudeText(floor)
            return "No difference in \(measure.plainName) that this photo can "
                + "resolve. Anything under about \(percent) here would be the "
                + "photo rather than you, so a real difference smaller than "
                + "that would not show up."

        case let .belowPerception(magnitude, threshold):
            let side = larger.map { subject.name(for: $0) } ?? "one side"
            return "There is a real difference — \(side) measures about "
                + "\(magnitudeText(magnitude)) more — but it is under the "
                + "\(magnitudeText(threshold)) that people can actually see. "
                + "Measurable, and not visible."

        case let .present(magnitude, _):
            let side = larger.map { subject.name(for: $0) } ?? "one side"
            guard measure.admitsMagnitude else {
                return "\(side.prefix(1).uppercased() + side.dropFirst()) reads "
                    + "higher for \(measure.plainName). Axis will not put a "
                    + "size on this one — the scale it is graded on is not "
                    + "precise enough for the number to mean anything."
            }
            return "\(side.prefix(1).uppercased() + side.dropFirst()) measures "
                + "about \(magnitudeText(magnitude)) more in "
                + "\(measure.plainName)."
        }
    }

    private func magnitudeText(_ fraction: Double) -> String {
        let percent = fraction * 100
        // Below a percent, a rounded integer reads as zero and the sentence
        // says "about 0% more", which is the sub-cent currency bug from
        // JudgeCost.Projection in a different unit.
        if percent < 1 { return "under 1%" }
        return "\(Int(percent.rounded()))%"
    }
}
