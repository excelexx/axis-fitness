import Foundation

/// What the app will actually do to answer a question.
///
/// ## A plan is a protocol, not an answer
///
/// From `brownfield/capabilities/compiler/MEASUREMENT_COMPILER.md` §1, which is
/// the framing that shapes this whole type:
///
/// > the compiler's output is not an answer, it is a **protocol**. A protocol
/// > that is 100% right once and 60% right on the re-ask is worse than useless,
/// > because the metric it produces will change for reasons unrelated to the
/// > body. So the number I hunt for throughout is not "does the model
/// > understand the question" but **"does it emit the same plan, grounded on
/// > the same physical target, on re-ask, on a different day, on a slightly
/// > different photo."** That number is essentially absent from the literature.
/// > That absence is the single most important finding in this dossier.
///
/// Two consequences run through the design.
///
/// **The plan must be deterministic.** `QuestionCompiler` is a lookup and a set
/// of rules, not a model. The same question produces a byte-identical plan every
/// time, forever, which is a property no LLM-based compiler can offer and the
/// dossier says nobody has measured for one.
///
/// **The plan must be storable and comparable.** `planHash` exists so a reading
/// can record which protocol produced it, and so a change to the compiler is
/// visible as an instrument change rather than as a change in the person —
/// the same discipline `CaptureProvenance.weightsHash` applies to the model.
struct MeasurementPlan: Sendable, Equatable {

    /// The question this answers.
    let questionID: String

    /// What will be measured, fully specified.
    ///
    /// Plural because several questions need a pair — every bilateral question
    /// measures both sides, and the comparison is between them.
    let measurands: [Measurand]

    /// How the answer is expressed.
    let output: Output

    /// What the person must do to produce the capture.
    let captureProtocol: Measurand.CaptureProtocol

    /// How long before a change could show.
    ///
    /// Nil for single-session questions — a bilateral comparison is answered
    /// from one frame and has no horizon at all, which is precisely why the
    /// dossier calls it the highest-leverage composition.
    let horizon: TimeInterval?

    /// Caveats that must be shown with the answer.
    let caveats: [Caveat]

    /// What kind of answer comes out.
    ///
    /// `STATE.md` next action 4 asks for "bucket + direction + percentile
    /// outputs" rather than raw numbers, and the reason is in
    /// `CONSUMER_REFRAME.md`: directional correctness and believability beat
    /// exact accuracy. A bucket is also honest in a way a decimal is not — it
    /// does not imply precision the instrument lacks.
    enum Output: Sendable, Equatable {
        /// A position among named buckets, e.g. mild / moderate / marked.
        case bucket(labels: [String])
        /// Which way it moved, and whether that is an improvement.
        case direction(higherIsBetter: Bool)
        /// Where this person sits against a reference distribution.
        ///
        /// Carries the reference explicitly, because a percentile without one
        /// is meaningless and the temptation is to compare against other users
        /// of the app — which is a self-selected sample, not a population.
        case percentile(reference: String)
        /// A difference between two contemporaneous measurements.
        case bilateralDifference
        /// A raw quantity. Used sparingly: it is the output that most invites
        /// over-reading.
        case quantity

        var label: String {
            switch self {
            case .bucket:               return "a rating"
            case .direction:            return "which way it moved"
            case .percentile:           return "how you compare"
            case .bilateralDifference:  return "left versus right"
            case .quantity:             return "a measurement"
            }
        }
    }

    /// Something that must be said alongside the answer.
    ///
    /// Not a warning list to be collapsed into an icon. Each of these changes
    /// how the number should be read, and a plan that carries them without
    /// showing them is a plan that has laundered its own limitations.
    enum Caveat: String, Sendable, CaseIterable, Equatable {
        /// The signal is comparable to the noise; only large changes are real.
        case marginalSignal
        /// Only an ordinal grade is defensible, so no arithmetic on the result.
        case ordinalOnly
        /// The metric was constructed for this product and is not validated.
        case unvalidatedMetric
        /// The phrasing sits near a medical claim.
        case regulatoryBoundary
        /// Appearance-anxiety exposure.
        case sensitiveSubject
        /// Needs a mirror or a second person.
        case needsAssistance
        /// The result depends on time of day.
        case diurnal
        /// The result depends on time since exercise.
        case exerciseConfounded
        /// A primitive this needs does not exist yet in this build.
        case primitiveNotImplemented

        var text: String {
            switch self {
            case .marginalSignal:
                return "This one sits close to the limit of what a phone can "
                    + "see, so only a large change means anything."
            case .ordinalOnly:
                return "This is a rating rather than a measurement — the steps "
                    + "between grades are not equal, so it will not be averaged."
            case .unvalidatedMetric:
                return "There is no standard measure for this, so Axis uses one "
                    + "of its own. It is consistent with itself and not "
                    + "comparable to anything else."
            case .regulatoryBoundary:
                return "Axis measures appearance, not health. If something "
                    + "concerns you, that is a question for a clinician."
            case .sensitiveSubject:
                return "You can turn this one off in Settings."
            case .needsAssistance:
                return "This needs a mirror or someone to hold the phone."
            case .diurnal:
                return "This changes through the day, so take photos at a "
                    + "similar time."
            case .exerciseConfounded:
                return "Training changes this for a few hours afterwards. "
                    + "Photograph before, or well after."
            case .primitiveNotImplemented:
                return "Axis cannot measure this yet."
            }
        }

        /// Whether this caveat means the plan cannot be run at all.
        var isBlocking: Bool { self == .primitiveNotImplemented }
    }

    var isRunnable: Bool { !caveats.contains(where: \.isBlocking) }

    /// A stable identifier for this exact protocol.
    ///
    /// Recorded with every reading the plan produces. When the compiler
    /// changes, the hash changes, and a trend built across the change is
    /// visible as two instruments rather than one — which is the failure
    /// `CaptureProvenance.weightsHash` exists for on the model side, and the
    /// same failure `JudgeAgreement.partitioned` was written for and never
    /// wired into.
    var planHash: String {
        var parts: [String] = [questionID]
        for measurand in measurands {
            parts.append("\(measurand.property.rawValue)"
                + "/\(measurand.target.anatomy.rawValue)"
                + "/\(measurand.target.laterality.rawValue)"
                + "/\(measurand.unit.rawValue)"
                + "/\(measurand.stationarity.rawValue)")
        }
        parts.append(String(describing: output))
        parts.append(captureProtocol.views.joined(separator: "+"))
        parts.append(captureProtocol.requiresNeutralExpression ? "neutral" : "any")
        return Json.sha256Hex(parts.joined(separator: "|")).prefix(16).description
    }
}
