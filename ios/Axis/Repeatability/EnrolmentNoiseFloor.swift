import Foundation

/// Establishing a person's measurement noise in forty seconds, once.
///
/// ## The composition
///
/// From `brownfield/expansion/QUESTION_SPACE_STRESS_TEST.md` §10.3, *"Empirical
/// per-user noise floor replaces the missing repeatability literature"*:
///
/// > Ask for three captures in immediate succession at enrolment (put the phone
/// > down, pick it up, recapture — twice more). That yields a per-user,
/// > per-metric, per-device standard error of measurement, from which
/// > SDC = 1.96·√2·SEM follows directly. Total friction cost: about 40 seconds,
/// > once.
/// >
/// > This converts "REPEATABILITY: no published data found" from a blocker into
/// > a number the product computes for itself, and it is *better* than a
/// > literature value because it is specific to this user's lighting, this
/// > user's phone and this user's pose consistency.
///
/// ## How this differs from `NoiseHarvest`, and why both exist
///
/// `NoiseHarvest` samples duplicate captures rarely during ordinary use. This
/// asks for three at once, at enrolment. They are not alternatives:
///
/// - Enrolment gives an answer **immediately**, so the very first comparison
///   the product makes can be gated on a real noise floor rather than on
///   `unknown`. Harvesting takes twenty pairs and months.
/// - Harvesting keeps working as the person's lighting, phone and habits
///   change. Enrolment is a snapshot of one afternoon.
///
/// So enrolment seeds the estimate and harvesting maintains it, and
/// `PersonalNoise` consumes both.
///
/// ## The risk the corpus states, implemented
///
/// > **Risk:** back-to-back captures underestimate between-day variance; the
/// > honest version needs a same-week repeat too, and the reported SDC should
/// > be [widened accordingly].
///
/// That risk is not a footnote — it is the difference between a number that is
/// right and one that is optimistic in the direction that matters. Three
/// captures a minute apart share a room, a lamp, a time of day, a level of
/// hydration and an expression. Every one of those varies between real
/// captures, so an enrolment SEM is a **lower bound** on the true one.
///
/// `Estimate.scope` therefore stays `.withinSession` and `inflationFactor`
/// exists so a caller must decide explicitly whether to widen it. Nothing here
/// silently promotes a within-session figure to a between-day claim.
enum EnrolmentNoiseFloor {

    /// Captures the corpus specifies.
    static let requiredCaptures = 3

    /// Longest gap between the first and last capture for them to count as one
    /// session.
    ///
    /// Five minutes. The protocol is "put the phone down, pick it up,
    /// recapture" — a person who wanders off and comes back in an hour has
    /// changed room, light and posture, which is a different measurement.
    static let maximumSessionSpan: TimeInterval = 5 * 60

    /// Shortest gap between consecutive captures.
    ///
    /// Ten seconds. The point of putting the phone down is that the pose is
    /// *re-established* rather than held: three frames from one continuous hold
    /// measure the sensor, not the protocol, and would report a
    /// flatteringly small SEM. `BENCHMARKS.md` specifies full repositioning
    /// between repeats for exactly this reason.
    static let minimumInterval: TimeInterval = 10

    /// One capture in an enrolment set.
    struct Capture: Sendable, Equatable {
        let at: Date
        /// Reading per measurand key.
        let readings: [String: Double]
        /// Whether the capture-quality gate passed it.
        let clean: Bool
    }

    /// Why an enrolment set cannot be used.
    enum Failure: Equatable, Sendable {
        case tooFewCaptures(have: Int, need: Int)
        case sessionTooLong(span: TimeInterval)
        case capturesTooClose(gap: TimeInterval)
        case captureRejected(index: Int)
        case noSharedMeasurands

        var explanation: String {
            switch self {
            case .tooFewCaptures(let have, let need):
                return "Needs \(need) photos and got \(have)."
            case .sessionTooLong:
                return "Those photos were taken too far apart to compare directly. "
                    + "Take three in a row, a few seconds each."
            case .capturesTooClose:
                return "Put the phone down between each one — three photos "
                    + "without moving measures the camera rather than you."
            case .captureRejected(let index):
                return "Photo \(index + 1) could not be measured. Try that one again."
            case .noSharedMeasurands:
                return "Those photos did not measure the same things."
            }
        }
    }

    /// Validate an enrolment set.
    static func validate(_ captures: [Capture]) -> Failure? {
        guard captures.count >= requiredCaptures else {
            return .tooFewCaptures(have: captures.count, need: requiredCaptures)
        }
        for (index, capture) in captures.enumerated() where !capture.clean {
            return .captureRejected(index: index)
        }

        let ordered = captures.sorted { $0.at < $1.at }
        guard let first = ordered.first, let last = ordered.last else {
            return .tooFewCaptures(have: 0, need: requiredCaptures)
        }
        let span = last.at.timeIntervalSince(first.at)
        if span > maximumSessionSpan { return .sessionTooLong(span: span) }

        for index in 1..<ordered.count {
            let gap = ordered[index].at.timeIntervalSince(ordered[index - 1].at)
            if gap < minimumInterval { return .capturesTooClose(gap: gap) }
        }

        var shared = Set(ordered[0].readings.keys)
        for capture in ordered.dropFirst() {
            shared.formIntersection(capture.readings.keys)
        }
        if shared.isEmpty { return .noSharedMeasurands }

        return nil
    }

    /// How much to widen an enrolment SEM to approximate a between-day one.
    ///
    /// PROVENANCE: `[inference]`, and it is the weakest number in this file.
    /// The corpus states that back-to-back captures underestimate between-day
    /// variance and does not say by how much — nobody has measured it, which is
    /// the same gap that made the whole repeatability question open.
    ///
    /// 1.5 is a guess. It is exposed as a named constant rather than folded
    /// into the arithmetic so that it is visible, arguable, and replaceable by
    /// a measured value the moment `NoiseHarvest` accumulates enough same-week
    /// pairs to compute one — which is the honest version the corpus asks for.
    static let betweenDayInflation = 1.5

    /// Estimate the noise floor from an enrolment set.
    ///
    /// - Parameter inflateToBetweenDay: when true, the SEM is multiplied by
    ///   `betweenDayInflation` and the scope reported as `.betweenDay`. Off by
    ///   default: a caller has to opt into the weaker, wider claim, and the
    ///   default is the number that was actually measured.
    static func estimate(
        from captures: [Capture],
        inflateToBetweenDay: Bool = false,
        confidence: Double = 0.95
    ) -> [PersonalNoise.Estimate] {
        guard validate(captures) == nil else { return [] }
        let ordered = captures.sorted { $0.at < $1.at }

        var shared = Set(ordered[0].readings.keys)
        for capture in ordered.dropFirst() {
            shared.formIntersection(capture.readings.keys)
        }

        return shared.sorted().compactMap { key -> PersonalNoise.Estimate? in
            let values = ordered.compactMap { $0.readings[key] }.filter(\.isFinite)
            guard values.count == ordered.count, values.count >= requiredCaptures else {
                return nil
            }

            // One subject measured k times. Exactly the repeated-measures shape,
            // so the same checked-against-SciPy machinery computes it -- rather
            // than a second implementation of the same error term that could
            // drift from the first.
            guard let sample = try? StatsSample.RepeatedMeasures(
                [values], minimumSubjects: 1, minimumRepeats: requiredCaptures) else {
                return nil
            }

            // With one subject there is no between-subject term, so the
            // two-way error mean square is not defined and the *within*-subject
            // mean square is the SEM. StatsSample.MeanSquares computes both;
            // taking the right one matters.
            let squares = StatsSample.MeanSquares(sample)
            let sem = max(0, squares.withinSubjects).squareRoot()
            let scaled = inflateToBetweenDay ? sem * betweenDayInflation : sem

            let z = StatsDistribution.normalQuantile(1 - (1 - confidence) / 2)
            let sdc = z * 2.0.squareRoot() * scaled

            // Chi-squared interval on a variance from k-1 degrees of freedom.
            // At three captures that is two degrees of freedom and the interval
            // is enormous -- roughly a factor of five -- which is the honest
            // cost of a forty-second protocol and is shown rather than hidden.
            let df = Double(values.count - 1)
            let alpha = 1 - confidence
            let lowerChi = StatsDistribution.chiSquaredQuantile(
                1 - alpha / 2, degreesOfFreedom: df)
            let upperChi = StatsDistribution.chiSquaredQuantile(
                alpha / 2, degreesOfFreedom: df)
            let variance = scaled * scaled
            let lower = lowerChi > 0 ? (df * variance / lowerChi).squareRoot() : 0
            let upper = upperChi > 0 ? (df * variance / upperChi).squareRoot() : 0

            return PersonalNoise.Estimate(
                measurand: key,
                scope: inflateToBetweenDay ? .betweenDay : .withinSession,
                sem: scaled,
                smallestDetectableChange: sdc,
                pairCount: values.count,
                semLowerBound: lower,
                semUpperBound: upper)
        }
    }

    // MARK: - The ask

    static let title = "Three photos, forty seconds"

    /// The instruction. The repositioning is the protocol, not a nicety, so it
    /// is the sentence that gets the emphasis.
    static let body = """
        Take a photo, put the phone down, pick it up and take another. Then once \
        more. Putting it down matters — three photos without moving would measure \
        the camera rather than you.

        This tells Axis how much your readings move when nothing about you has \
        changed, which is what lets it say whether a change later on is real.
        """

    static let skip = "Skip for now"

    /// What to say once it is done.
    ///
    /// States the limitation in the same breath as the result. A person told
    /// "your noise floor is established" will reasonably assume it covers
    /// months, and it covers ninety seconds.
    static func completion(_ estimates: [PersonalNoise.Estimate]) -> String {
        guard !estimates.isEmpty else {
            return "Those photos could not be compared. You can try again any time."
        }
        return "Done. Axis now knows roughly how much your readings vary between "
            + "photos taken minutes apart. Day-to-day variation is larger, and it "
            + "will keep refining this as you use the app."
    }
}
