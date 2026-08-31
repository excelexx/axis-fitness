import Foundation

/// Showing a change instead of claiming one.
///
/// ## The composition
///
/// From `brownfield/expansion/QUESTION_SPACE_STRESS_TEST.md` §10.7,
/// *"Difference magnification replaces a numeric answer when the effect is
/// marginal"*:
///
/// > **Replaces:** the need to make a confident quantitative claim for the 79
/// > `marginal` questions (45.9%). Show the amplified, registered difference
/// > and let the user judge. No number, no false precision, no regulatory
/// > surface.
///
/// Forty-six percent of the corpus sits at `marginal` — the effect is
/// comparable to the noise, so a number would be false precision and a refusal
/// would be over-cautious. This is the third option: amplify the difference
/// between two registered frames and show it, making no claim at all.
///
/// The regulatory point is not incidental. A magnified image is a
/// visualisation; a number with a direction attached is closer to an
/// assessment, and 61 of the corpus's questions sit at the regulatory boundary
/// where "the phrasing decides".
///
/// ## The risk, which is the whole implementation
///
/// > **Risk:** magnification amplifies registration error and artefacts just as
/// > happily as it amplifies signal — it must be gated on a passing
/// > negative-control check (§10.2), or it becomes a hallucination engine.
///
/// That sentence is why this file depends on `ControlDrift`. Magnification at
/// 8× turns a two-pixel misalignment into an obvious dark crescent that looks
/// exactly like a real change, and a person shown it will believe it. So:
///
/// - `prepare` **requires** a control verdict and refuses on anything but
///   `.stable`. Not a warning, not a caveat — no image is produced.
/// - The gain is bounded by the measured alignment quality, so a poorly
///   registered pair is amplified less, not more.
/// - Any frame the capture-quality gate disqualified is refused outright.
///
/// A hallucination engine is a fair description of what this becomes without
/// those, and it would be a *convincing* one, which is worse than a wrong
/// number.
enum DifferenceMagnification {

    /// Why no magnified image will be produced.
    enum Refusal: String, Error, Sendable, Equatable {
        /// The negative control moved, so the two frames are not comparable and
        /// any difference shown would be drift.
        case controlDrifted
        /// There is no control to check, so the gate cannot be passed.
        case noControl
        /// One of the frames failed the capture-quality gate.
        case frameUnusable
        /// The two frames are too poorly aligned to difference at all.
        case alignmentTooPoor
        /// The frames differ in size, so they cannot be differenced.
        case dimensionMismatch
        /// The measurand is ephemeral, so a difference between two times of day
        /// is not a difference in the person.
        case ephemeralTarget

        var explanation: String {
            switch self {
            case .controlDrifted:
                return "The lighting or the camera changed enough between these "
                    + "two photos that any difference shown would be about the "
                    + "photos rather than about you."
            case .noControl:
                return "There is no unchanging part of the frame to check these "
                    + "two photos against, so Axis cannot confirm they are "
                    + "comparable."
            case .frameUnusable:
                return "One of these photos could not be measured."
            case .alignmentTooPoor:
                return "These two photos are framed too differently to overlay."
            case .dimensionMismatch:
                return "These two photos are different sizes."
            case .ephemeralTarget:
                return "This changes through the day, so two photos taken at "
                    + "different times are not comparable."
            }
        }
    }

    /// How well two frames line up.
    struct Alignment: Sendable, Equatable {
        /// Mean absolute difference over the region, in luma units, *before*
        /// magnification. A well-registered pair of an unchanged subject is
        /// close to the noise floor.
        let residual: Double
        /// The noise floor the residual is judged against.
        let noiseFloor: Double
        /// Pixels compared.
        let sampleCount: Int

        /// Residual in units of the noise floor.
        ///
        /// Near 1 means the two frames differ by about as much as two frames of
        /// an unchanged subject would, which is what good registration looks
        /// like. Much above 1 means either a real change or a misalignment, and
        /// nothing in the arithmetic can tell those apart — which is precisely
        /// why the control gate is separate.
        var normalisedResidual: Double {
            noiseFloor > 0 ? residual / noiseFloor : .infinity
        }

        var isUsable: Bool { normalisedResidual.isFinite && normalisedResidual <= 6 }
    }

    /// A prepared, gated magnification.
    struct Prepared: Sendable, Equatable {
        /// The per-pixel signed difference, second minus first.
        let difference: [Double]
        let width: Int
        let height: Int
        /// The gain actually applied. Bounded by alignment quality.
        let gain: Double
        let alignment: Alignment
        /// The sentence shown with the image.
        let caption: String
    }

    /// Highest gain ever applied.
    ///
    /// Eight. Beyond that a single-unit quantisation step becomes a visible
    /// band and the image is mostly sensor artefact — a very convincing image
    /// of nothing.
    ///
    /// PROVENANCE: chosen, NOT validated.
    static let maximumGain = 8.0

    /// Gain is reduced as alignment degrades, never increased.
    ///
    /// The instinct is the opposite — a subtle change wants more amplification
    /// — and it is exactly wrong: a poorly aligned pair has more artefact to
    /// amplify, so the worse the registration the *less* gain it earns.
    static func gain(for alignment: Alignment) -> Double {
        guard alignment.isUsable else { return 0 }
        let quality = max(0, min(1, 2 / max(alignment.normalisedResidual, 1e-6)))
        return max(1, min(maximumGain, maximumGain * quality))
    }

    /// Build a magnified difference, or refuse.
    ///
    /// - Parameters:
    ///   - control: the verdict from `ControlDrift.assess`. Required, not
    ///     optional: the corpus's stated risk is that magnification without a
    ///     control check is a hallucination engine, and an optional parameter
    ///     is one a caller omits.
    static func prepare(
        first: [Double],
        second: [Double],
        width: Int,
        height: Int,
        stationarity: Stationarity,
        quality: QualityReport,
        control: ControlDrift.Verdict,
        noiseFloor: Double
    ) -> Result<Prepared, Refusal> {
        guard stationarity.supportsLongitudinalComparison else {
            return .failure(.ephemeralTarget)
        }
        guard first.count == second.count,
              first.count == width * height,
              width > 0, height > 0 else {
            return .failure(.dimensionMismatch)
        }
        if !quality.isUnassessed && quality.isUnusable {
            return .failure(.frameUnusable)
        }

        // The gate. Anything but `.stable` produces no image at all.
        switch control {
        case .stable:
            break
        case .drifted:
            return .failure(.controlDrifted)
        case .noBaseline, .notAssessable:
            return .failure(.noControl)
        }

        var difference = [Double](repeating: 0, count: first.count)
        var absoluteTotal = 0.0
        for index in 0..<first.count {
            let delta = second[index] - first[index]
            difference[index] = delta
            absoluteTotal += abs(delta)
        }

        let alignment = Alignment(
            residual: absoluteTotal / Double(first.count),
            noiseFloor: noiseFloor,
            sampleCount: first.count)
        guard alignment.isUsable else { return .failure(.alignmentTooPoor) }

        let applied = gain(for: alignment)
        guard applied > 0 else { return .failure(.alignmentTooPoor) }

        for index in 0..<difference.count {
            difference[index] *= applied
        }

        return .success(Prepared(
            difference: difference,
            width: width, height: height,
            gain: applied,
            alignment: alignment,
            caption: caption(gain: applied)))
    }

    /// The sentence shown with the image.
    ///
    /// It says the difference is exaggerated, states by how much, and makes no
    /// claim about direction or magnitude — which is the entire point of
    /// choosing an image over a number for a marginal effect.
    static func caption(gain: Double) -> String {
        "Differences between your two photos, exaggerated about "
            + "\(Int(gain.rounded()))× so they are visible. This is a picture, "
            + "not a measurement — Axis is not claiming the change is "
            + "meaningful, only showing you where the photos differ."
    }

    /// Whether magnification is the right presentation for a question.
    ///
    /// The corpus's own criterion: it exists for the `marginal` set, where a
    /// number would be false precision and a refusal would be over-cautious.
    /// A `detectable` question deserves the number, and an `undetectable` one
    /// deserves the refusal.
    static func isAppropriate(for question: Question) -> Bool {
        question.signalToNoise == .marginal
            && question.stationarity.supportsLongitudinalComparison
            && question.visibility == .visible
    }
}
