import Foundation

/// Deciding whether to tell someone something changed.
///
/// ## The rule
///
/// A number that moved by less than the measurement noise has not moved. The
/// app must not report it, must not colour it green, and must not put an arrow
/// next to it.
///
/// This is the single place that decision is made, so that the answer cannot
/// differ between two screens. `brownfield/STATE.md` records what happens
/// otherwise, about a different rule in this same repository:
///
/// > A rule written as a helper, tested, and never wired in is invisible. It
/// > passes review, it passes CI (when there is CI), and it reads as enforced.
///
/// So `ChangeReport.of` returns a type that **cannot express an unqualified
/// change**. There is no `Double` on it that a view can read and render with an
/// arrow; getting a magnitude out requires going through `.detected`, and the
/// other two cases carry text instead of a number.
enum ChangeReport {

    /// The three honest answers, and no fourth.
    enum Verdict: Equatable, Sendable {
        /// The change exceeds this person's measurement noise.
        case detected(delta: Double, threshold: Double, direction: Direction)
        /// The change is within noise. There is nothing to report.
        case withinNoise(threshold: Double)
        /// No noise estimate exists, so the question cannot be answered.
        ///
        /// The state the entire app is in today, and distinct from
        /// `withinNoise` on purpose: "we measured and it did not move" and "we
        /// have no idea whether it moved" are different claims.
        case notEstablished(pairsNeeded: Int)
    }

    enum Direction: String, Sendable {
        case improved, worsened

        /// Which way is good depends on the measurand, and nothing about the
        /// arithmetic knows that. Passed in rather than inferred from the sign,
        /// because a rising firmness score and a rising redness score point in
        /// opposite directions and a sign test would get one of them wrong.
        static func of(delta: Double, higherIsBetter: Bool) -> Direction {
            if higherIsBetter { return delta > 0 ? .improved : .worsened }
            return delta > 0 ? .worsened : .improved
        }
    }

    /// Classify a change.
    ///
    /// - Parameters:
    ///   - previous: the earlier reading.
    ///   - current: the later reading.
    ///   - noise: this person's estimate for the measurand, if one exists.
    ///   - higherIsBetter: whether a rise is an improvement for this measurand.
    static func of(
        previous: Double,
        current: Double,
        noise: PersonalNoise.Estimate?,
        higherIsBetter: Bool
    ) -> Verdict {
        guard let noise else {
            return .notEstablished(pairsNeeded: PersonalNoise.minimumPairs)
        }
        let delta = current - previous
        guard abs(delta) >= noise.smallestDetectableChange else {
            return .withinNoise(threshold: noise.smallestDetectableChange)
        }
        return .detected(
            delta: delta,
            threshold: noise.smallestDetectableChange,
            direction: Direction.of(delta: delta, higherIsBetter: higherIsBetter)
        )
    }

    /// The sentence to show, or nil when there is nothing to say.
    ///
    /// `withinNoise` returns nil rather than "no significant change detected".
    /// That phrasing is technically right and reads as a failure, and the
    /// reframe puts believability above completeness: a screen that says
    /// nothing about a measurement that did not move is better than one that
    /// explains statistics at someone.
    static func message(
        for verdict: Verdict,
        measurand: String
    ) -> String? {
        switch verdict {
        case .detected(let delta, _, let direction):
            let word = direction == .improved ? "better" : "higher"
            return String(format: "%@ is %@ — a change of %.3g, "
                          + "which is larger than this reading normally moves.",
                          measurand, word, abs(delta))
        case .withinNoise:
            return nil
        case .notEstablished:
            return nil
        }
    }

    /// The explanation shown when someone asks why a number has no trend on it.
    ///
    /// Distinct from `message` because it is pull, not push: it belongs behind
    /// a tap, not on the main screen.
    static func explanation(for verdict: Verdict, measurand: String) -> String {
        switch verdict {
        case .detected(let delta, let threshold, _):
            return String(
                format: "%@ moved by %.3g. Repeat captures of yours differ by "
                    + "up to %.3g, so this is larger than the app's own error.",
                measurand, abs(delta), threshold)
        case .withinNoise(let threshold):
            return String(
                format: "%@ moved by less than %.3g, which is how much repeat "
                    + "captures of yours differ from each other anyway. "
                    + "That is not enough to call it a change.",
                measurand, threshold)
        case .notEstablished(let needed):
            return "There is not yet enough information to know how much this "
                + "reading varies between captures of yours, so there is no "
                + "way to say whether a change is real. That takes about "
                + "\(needed) pairs of repeat photos."
        }
    }
}
