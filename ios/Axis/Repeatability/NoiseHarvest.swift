import Foundation

/// Harvesting per-user measurement noise from duplicate captures.
///
/// ## The idea, which is not mine
///
/// `brownfield/STATE.md`, current next actions, item 6:
///
/// > Instrument occasional duplicate captures to harvest per-user noise for
/// > free.
///
/// And, on why the number matters more than any accuracy figure:
///
/// > It needs no ground truth — rescan noise on an unchanged subject is
/// > computable without knowing the true value, which is precisely the number
/// > we care about and precisely the one nobody publishes.
///
/// The formal study — 30 subjects × 5 repeats × 2 sessions — needs ethics
/// review, consent, and recruitment, and has not been run by anyone for any
/// method. This is the cheap version that runs in production: **occasionally
/// ask for a second capture straight after the first, and treat the pair as a
/// test-retest pair.** Nothing has changed about the person in twenty seconds,
/// so every difference between the two readings is measurement noise.
///
/// It is strictly weaker than the study. It gives within-session,
/// within-device, one-person noise — not between-day, not between-device, not
/// population. Those limits are stated on the result rather than left for a
/// reader to infer, because a within-session SEM quoted as if it were a
/// between-day one would understate the real noise by an unknown factor and
/// make every change look significant.
///
/// ## Why it must be sampled rather than always-on
///
/// Asking for a second photo every time doubles the friction of the core loop,
/// and `brownfield/reports/CONSUMER_REFRAME.md` puts low friction above every
/// other consideration including accuracy. So the ask is rationed: rarely,
/// never on someone's first captures, never twice in a row, and never when the
/// first capture was already poor — a duplicate of an unusable frame measures
/// nothing.
enum NoiseHarvest {

    /// How often to ask, and when not to.
    struct Policy: Sendable, Equatable {
        /// Probability of asking on an eligible capture.
        var samplingRate: Double
        /// Captures a person must have taken before they are ever asked.
        var minimumPriorCaptures: Int
        /// Minimum interval between two asks.
        var minimumIntervalBetweenAsks: TimeInterval
        /// Longest gap between the two captures of a pair for them to still
        /// count as simultaneous.
        var maximumPairInterval: TimeInterval
        /// Stop asking once this many usable pairs exist.
        var targetPairCount: Int

        /// The shipping default.
        ///
        /// One capture in twelve, never in the first three, at most one ask a
        /// week, and stopping at 20 pairs. Twenty pairs gives a within-person
        /// SEM with a usable confidence interval, and past that the marginal
        /// pair buys very little against a weekly friction cost that never
        /// stops.
        ///
        /// PROVENANCE: `[inference]`. The stopping point follows from the width
        /// of a chi-squared interval on a variance at n=20; the sampling rate
        /// and the cooldown are product judgements with no evidence behind
        /// them, and are the first thing to revisit if anyone ever measures
        /// how often people abandon at the second ask.
        static let standard = Policy(
            samplingRate: 1.0 / 12.0,
            minimumPriorCaptures: 3,
            minimumIntervalBetweenAsks: 7 * 24 * 60 * 60,
            maximumPairInterval: 10 * 60,
            targetPairCount: 20
        )

        /// Never asks. For anyone who has declined once — see `optedOut`.
        static let disabled = Policy(
            samplingRate: 0,
            minimumPriorCaptures: .max,
            minimumIntervalBetweenAsks: .greatestFiniteMagnitude,
            maximumPairInterval: 0,
            targetPairCount: 0
        )
    }

    /// What the harvester knows about a person's history.
    struct Context: Sendable, Equatable {
        var priorCaptureCount: Int
        var lastAskedAt: Date?
        var usablePairCount: Int
        var optedOut: Bool

        init(
            priorCaptureCount: Int = 0,
            lastAskedAt: Date? = nil,
            usablePairCount: Int = 0,
            optedOut: Bool = false
        ) {
            self.priorCaptureCount = priorCaptureCount
            self.lastAskedAt = lastAskedAt
            self.usablePairCount = usablePairCount
            self.optedOut = optedOut
        }
    }

    /// Why an ask was or was not made. Returned rather than a bare Bool so the
    /// decision is inspectable — a sampling policy that silently never fires is
    /// otherwise indistinguishable from one that is working.
    enum Decision: Equatable, Sendable {
        case ask
        case skipOptedOut
        case skipTooEarly(priorCaptures: Int, needed: Int)
        case skipCooldown(secondsRemaining: TimeInterval)
        case skipTargetReached(pairs: Int)
        case skipFirstCaptureUnusable
        case skipNotSampled

        var shouldAsk: Bool { self == .ask }
    }

    /// Decide whether to ask for a duplicate.
    ///
    /// - Parameter roll: a uniform draw in 0..<1. Injected rather than drawn
    ///   here so the decision is a pure function and the whole policy is
    ///   testable without stubbing a random source.
    static func decide(
        context: Context,
        policy: Policy = .standard,
        firstCaptureIsUsable: Bool,
        now: Date,
        roll: Double
    ) -> Decision {
        if context.optedOut { return .skipOptedOut }
        if context.usablePairCount >= policy.targetPairCount {
            return .skipTargetReached(pairs: context.usablePairCount)
        }
        if context.priorCaptureCount < policy.minimumPriorCaptures {
            return .skipTooEarly(
                priorCaptures: context.priorCaptureCount,
                needed: policy.minimumPriorCaptures)
        }
        // A duplicate of a frame that could not be measured measures nothing,
        // and spending the friction budget on it is worse than not asking.
        if !firstCaptureIsUsable { return .skipFirstCaptureUnusable }
        if let last = context.lastAskedAt {
            let elapsed = now.timeIntervalSince(last)
            if elapsed < policy.minimumIntervalBetweenAsks {
                return .skipCooldown(
                    secondsRemaining: policy.minimumIntervalBetweenAsks - elapsed)
            }
        }
        return roll < policy.samplingRate ? .ask : .skipNotSampled
    }

    /// What the person is asked, and why.
    ///
    /// The wording matters and is deliberately honest about the purpose. The
    /// alternative — asking for a second photo without saying why — reads as a
    /// malfunction, and someone who thinks the app failed will change something
    /// about how they are posing, which destroys the very comparison the second
    /// capture exists to make.
    static let askTitle = "One more, exactly the same"

    static let askBody = """
        Take a second photo the same way. Nothing about you has changed in the \
        last few seconds, so any difference between the two is the app's own \
        measurement error — and knowing that error is what lets it tell you \
        whether a change later on is real.
        """

    static let askDecline = "Not now"
    static let askDeclineForever = "Don't ask again"
}

/// What the app has to remember between captures for `NoiseHarvest.decide` to
/// mean anything.
///
/// Kept in the account record rather than `UserDefaults` for one reason: it is
/// the provenance of a measurement. `PersonalNoise.Estimate` is only
/// interpretable if you know how its pairs were obtained, and a policy state
/// that lives in a different store from the pairs it produced can drift out of
/// step with them — a restored vault would carry the pairs and not the record
/// of how they were sampled.
///
/// Every field is optional-with-default so records written before harvesting
/// existed still decode. See `FaceModels.swift:139`.
struct NoiseHarvestState: Codable, Sendable, Equatable {
    /// When the person was last asked for a duplicate.
    var lastAskedAt: Date?
    /// The person said never again. Honoured permanently; `decide` checks it
    /// first, before any sampling.
    var optedOut: Bool = false
    /// The reading a pending ask is waiting to be paired with.
    ///
    /// Set when the person accepts an ask, cleared when the second capture
    /// arrives or when it stops being plausible that one will. Without it the
    /// second capture is indistinguishable from an ordinary rescan — and the
    /// difference matters, because an ordinary rescan is a biased sample: a
    /// person rescans when they did not like the first reading, which
    /// correlates with capture quality, which inflates apparent noise by an
    /// unknown factor. Only a capture the app asked for is a test-retest pair.
    var awaitingSecondCaptureSince: Date?

    static let empty = NoiseHarvestState()

    init(
        lastAskedAt: Date? = nil,
        optedOut: Bool = false,
        awaitingSecondCaptureSince: Date? = nil
    ) {
        self.lastAskedAt = lastAskedAt
        self.optedOut = optedOut
        self.awaitingSecondCaptureSince = awaitingSecondCaptureSince
    }
}
