import Foundation

/// What a depth measurement is allowed to say, and the evidence behind it.
///
/// ## Why a whole file for this
///
/// Because the sensor is good, and that is the danger.
///
/// Every other measurement in this app is visibly approximate: a unitless skin
/// index that only compares to itself, a severity on a scale of ten. Nobody
/// mistakes those for instruments. A number in millimetres, from a depth
/// sensor, with a published sub-millimetre trueness behind it, reads as a
/// measurement — and it *is* one, at the moment of capture. What it is not, and
/// what nothing in the corpus supports, is a measurement whose difference over
/// a month means anything yet.
///
/// `docs/BODY-SCAN-PLAN.md` §4 already established this pattern for the Body
/// surface: a metric may be shown as exact, validated or as a numeric change
/// only after a named list of conditions, and until then it appears as an
/// approximate estimate or not at all. That gate is the reason Body has never
/// overclaimed. This is the same gate for the face, and it is written down here
/// rather than remembered, because the failure it prevents is silent.
///
/// ## The evidence, exactly as it stands
///
/// | Claim | Value | Tag | Source |
/// | --- | --- | --- | --- |
/// | Trueness vs 3dMDface | RMS 0.86 ± 0.31 mm, 97% of landmarks < 2 mm | independent | PMID 37180897 |
/// | Within-session repeatability | ICC 0.96 intra-operator, 0.84 inter-operator | independent | PMID 37180897 |
/// | **Cross-day repeatability** | **NOT MEASURED** | — | nothing in the corpus |
/// | This app's own repeatability | **NOT MEASURED** | — | no harvested pairs |
///
/// The first two are properties of the sensor under a protocol that is not
/// ours. The last is the only one that licenses a claim about a person changing
/// over time, and it does not exist. Everything below follows from that.
enum DepthValidation {

    /// What may be said about a single capture or a comparison.
    ///
    /// Ordered from weakest to strongest. Nothing in this build can reach
    /// `establishedChange`, and the case exists so the gate that withholds it
    /// is visible rather than implied by absence.
    enum Claim: String, Equatable, Sendable, Codable {
        /// Nothing may be said. The capture or comparison was refused.
        case withheld
        /// A geometric quantity, at the moment of capture, in millimetres.
        ///
        /// Supported by the trueness figure above. This is a real measurement
        /// and may be shown as one.
        case measuredAtCapture
        /// A difference between two captures, shown as a magnitude with no
        /// direction claimed and no significance implied.
        ///
        /// The honest state for every longitudinal result this build produces.
        case differenceObserved
        /// A difference established as exceeding this person's own measurement
        /// noise.
        ///
        /// Requires a `PersonalNoise.Estimate` for the quantity, harvested from
        /// their own repeat captures. Unreachable today by construction.
        case establishedChange
    }

    /// Why a claim was capped below what the caller asked for.
    enum Limit: String, Equatable, Sendable {
        /// No per-person noise floor for this quantity.
        case noPersonalNoiseFloor
        /// The corpus has no cross-day repeatability for this sensor, so even a
        /// personal floor built within one session would not license a
        /// between-day claim on its own.
        case noCrossSessionRepeatabilityPublished
        /// The comparison itself was refused.
        case comparisonRefused

        var explanation: String {
            switch self {
            case .noPersonalNoiseFloor:
                return "Axis has not yet measured how much your own readings vary, so it "
                    + "cannot tell you whether this difference is real."
            case .noCrossSessionRepeatabilityPublished:
                return "How steady this measurement is between different days has never "
                    + "been established for this kind of scan, by anyone."
            case .comparisonRefused:
                return "These scans could not be compared."
            }
        }
    }

    /// A claim, with everything needed to judge it.
    struct Assessment: Equatable, Sendable {
        let claim: Claim
        /// Every reason the claim is not stronger. Empty at `measuredAtCapture`
        /// for a clean capture.
        let limits: [Limit]
        /// The published support for whatever is being claimed, verbatim.
        ///
        /// Carried on the value rather than looked up at the render site,
        /// because a claim that travels without its evidence eventually appears
        /// somewhere without it.
        let evidence: String

        var mayShowDirection: Bool { claim == .establishedChange }
        var mayShowMagnitude: Bool {
            claim == .measuredAtCapture || claim == .differenceObserved
                || claim == .establishedChange
        }
    }

    /// Verbatim, and quoted as a vendor-independent finding.
    static let captureEvidence =
        "Trueness against a 3dMDface reference: RMS 0.86 ± 0.31 mm, 97% of landmarks "
        + "under 2 mm [independent, PMID 37180897]. That is the sensor under a research "
        + "protocol, not this app under yours."

    static let differenceEvidence =
        "Repeatability within one session: ICC 0.96 intra-operator, 0.84 inter-operator "
        + "[independent, PMID 37180897]. Between different days: NOT MEASURED, by anyone."

    /// What may be claimed for a single capture.
    static func assess(capture defects: [FaceMesh.Defect], poseRefusals: [FacePoseGate.Refusal])
        -> Assessment
    {
        guard defects.isEmpty, poseRefusals.isEmpty else {
            return Assessment(claim: .withheld, limits: [.comparisonRefused],
                              evidence: captureEvidence)
        }
        return Assessment(claim: .measuredAtCapture, limits: [], evidence: captureEvidence)
    }

    /// What may be claimed for a comparison.
    ///
    /// `personalNoise` is the per-person floor for the quantity, when one has
    /// been established. It is `nil` everywhere in this build; the parameter
    /// exists so that the day it is not, the gate opens by evidence rather than
    /// by someone editing this function.
    ///
    /// Note that even a non-nil floor does not currently reach
    /// `establishedChange`. A floor harvested inside one session measures
    /// within-session noise, and the whole difficulty is that between-session
    /// noise is larger by an unknown factor. `EnrolmentNoiseFloor` already
    /// carries a `betweenDayInflation` constant for exactly this reason, and it
    /// is an assumption rather than a measurement, so it cannot license the
    /// strongest claim on its own.
    static func assess(
        comparison: FaceMeshComparison.Result?,
        personalNoise: PersonalNoise.Estimate?
    ) -> Assessment {
        guard comparison != nil else {
            return Assessment(claim: .withheld, limits: [.comparisonRefused],
                              evidence: differenceEvidence)
        }
        var limits: [Limit] = [.noCrossSessionRepeatabilityPublished]
        if personalNoise == nil { limits.insert(.noPersonalNoiseFloor, at: 0) }
        return Assessment(claim: .differenceObserved, limits: limits,
                          evidence: differenceEvidence)
    }

    /// The sentence shown under any longitudinal depth result.
    ///
    /// Not boilerplate. It is the difference between "your jaw has changed" and
    /// "these two scans differ by this much, and we cannot yet tell you whether
    /// that means anything", and the second one is true.
    static func caption(for assessment: Assessment) -> String {
        switch assessment.claim {
        case .withheld:
            return assessment.limits.first?.explanation ?? "Nothing can be said about this scan."
        case .measuredAtCapture:
            return "Measured from the depth camera at the moment of capture."
        case .differenceObserved:
            return "This is how much the two scans differ. Axis is not telling you "
                + "this is a change: "
                + (assessment.limits.first?.explanation.lowercased()
                   ?? "it has no noise floor to judge it against.")
        case .establishedChange:
            return "This difference is larger than your own measurement noise."
        }
    }
}
