import Foundation

/// A person's own measurement noise, estimated from harvested duplicate pairs.
///
/// ## What this is for
///
/// So that the app can stop saying "your redness improved" when the number
/// moved by less than it moves when nothing happens.
///
/// `StatsRepeatability` computes the statistics; this file is the part that
/// knows what a *capture pair* is, keeps them, and refuses to report a
/// conclusion the data cannot support. The division matters because the
/// statistics are general and these rules are specific to how this product
/// collects data.
///
/// ## The limits, which travel with the estimate
///
/// Every estimate produced here is **within-session, within-device,
/// single-person**. It is not the between-day figure the product's longitudinal
/// claim actually needs, and it will be smaller — probably much smaller —
/// because the two captures share a room, a lamp, a time of day, a level of
/// hydration and a facial expression.
///
/// So `Estimate.scope` is not decoration. A within-session SEM quoted as if it
/// were between-day understates the noise floor and makes every change look
/// significant, which is precisely the error this whole module exists to
/// prevent. `DOSSIER_TEMPLATE.md` names conflating measurement scopes as a hard
/// rule for the research corpus; the same rule applies to the code.
enum PersonalNoise {

    /// One harvested pair: two readings of the same person, minutes apart.
    struct Pair: Codable, Sendable, Equatable {
        let firstAt: Date
        let secondAt: Date
        /// Reading per measurand key, first capture.
        let first: [String: Double]
        /// Same keys, second capture.
        let second: [String: Double]
        /// Whether both captures passed the quality gate. Pairs where either
        /// frame was narrowed are kept but excluded from the estimate by
        /// default — see `usable`.
        let bothCapturesClean: Bool

        var interval: TimeInterval { secondAt.timeIntervalSince(firstAt) }

        /// A pair counts only if both frames were clean and they really were
        /// close together in time.
        func usable(maximumInterval: TimeInterval) -> Bool {
            bothCapturesClean
                && interval >= 0
                && interval <= maximumInterval
                && !first.isEmpty
                && Set(first.keys).intersection(second.keys).isEmpty == false
        }
    }

    /// What scope an estimate covers, carried so it cannot be mistaken for a
    /// stronger claim.
    enum Scope: String, Codable, Sendable {
        /// Two captures minutes apart, one device, one person.
        case withinSession
        /// Two captures on different days, one device, one person.
        case betweenDay
        /// The formal multi-subject study. Never produced by this file.
        case population

        var caveat: String {
            switch self {
            case .withinSession:
                return "Measured from captures taken minutes apart, so it does "
                    + "not include day-to-day variation in lighting, hydration "
                    + "or expression. The real noise over weeks is larger."
            case .betweenDay:
                return "Measured from captures on different days by one person "
                    + "on one device."
            case .population:
                return "Measured across subjects."
            }
        }
    }

    struct Estimate: Codable, Sendable, Equatable {
        let measurand: String
        let scope: Scope
        /// Standard error of measurement, in the measurand's units.
        let sem: Double
        /// The change below which nothing should be reported.
        let smallestDetectableChange: Double
        /// Pairs the estimate is built from.
        let pairCount: Int
        /// Confidence interval on the SEM, from the chi-squared distribution of
        /// a variance estimate. Wide at small n, which is the point of showing
        /// it: at 5 pairs the interval spans roughly a factor of two.
        let semLowerBound: Double
        let semUpperBound: Double

        var summary: String {
            String(
                format: "%@: SEM %.4g (95%% CI %.4g–%.4g) from %d pairs; "
                    + "changes below %.4g are not distinguishable from noise",
                measurand, sem, semLowerBound, semUpperBound,
                pairCount, smallestDetectableChange)
        }
    }

    /// Fewest pairs before an estimate is reported at all.
    ///
    /// Three is the absolute floor for a variance to exist; the interval on it
    /// at n=3 spans about a factor of four, which is wide enough that a person
    /// would be misled by the point estimate. Reporting starts at 5 and the
    /// interval is always shown.
    static let minimumPairs = 5

    /// Estimate noise for one measurand from a set of pairs.
    ///
    /// Returns nil rather than a number when there is not enough data. That
    /// nil is the difference between `ChangeVerdict.unknown` and
    /// `.indistinguishable` downstream, and collapsing it would let the app
    /// claim it had measured something it had not.
    static func estimate(
        measurand: String,
        from pairs: [Pair],
        scope: Scope = .withinSession,
        maximumInterval: TimeInterval = NoiseHarvest.Policy.standard.maximumPairInterval,
        confidence: Double = 0.95
    ) -> Estimate? {
        var rows: [[Double]] = []
        for pair in pairs where pair.usable(maximumInterval: maximumInterval) {
            guard let a = pair.first[measurand], let b = pair.second[measurand],
                  a.isFinite, b.isFinite else { continue }
            rows.append([a, b])
        }
        guard rows.count >= minimumPairs else { return nil }

        // Each pair is one "subject" measured twice, which is exactly the
        // repeated-measures shape. Using the ICC machinery rather than a
        // bespoke paired-difference formula keeps one implementation of the
        // error mean square, and that one is checked against SciPy.
        guard let sample = try? StatsSample.RepeatedMeasures(rows) else { return nil }
        let result = StatsRepeatability.analyse(sample, confidence: confidence)

        // The SEM is a square root of a variance estimate, so its interval
        // comes from chi-squared on the error degrees of freedom.
        let df = Double(rows.count * (2 - 1))
        let alpha = 1 - confidence
        let lowerChi = StatsDistribution.chiSquaredQuantile(1 - alpha / 2, degreesOfFreedom: df)
        let upperChi = StatsDistribution.chiSquaredQuantile(alpha / 2, degreesOfFreedom: df)
        let variance = result.sem * result.sem
        let semLower = lowerChi > 0 ? (df * variance / lowerChi).squareRoot() : 0
        let semUpper = upperChi > 0 ? (df * variance / upperChi).squareRoot() : 0

        return Estimate(
            measurand: measurand,
            scope: scope,
            sem: result.sem,
            smallestDetectableChange: result.smallestDetectableChange,
            pairCount: rows.count,
            semLowerBound: semLower,
            semUpperBound: semUpper
        )
    }

    /// Every measurand that appears in enough pairs to be estimated.
    static func estimateAll(
        from pairs: [Pair],
        scope: Scope = .withinSession,
        maximumInterval: TimeInterval = NoiseHarvest.Policy.standard.maximumPairInterval,
        confidence: Double = 0.95
    ) -> [Estimate] {
        var keys = Set<String>()
        for pair in pairs where pair.usable(maximumInterval: maximumInterval) {
            keys.formUnion(pair.first.keys)
        }
        return keys.sorted().compactMap {
            estimate(measurand: $0, from: pairs, scope: scope,
                     maximumInterval: maximumInterval, confidence: confidence)
        }
    }
}
