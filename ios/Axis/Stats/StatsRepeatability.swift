import Foundation

/// Test-retest repeatability: how much a measurement moves when nothing has.
///
/// ## Why this is the number the whole product turns on
///
/// From `brownfield/STATE.md`:
///
/// > Almost every remaining decision funnels into a test-retest study that has
/// > never been run by anyone, for any method, at any friction level. […] It
/// > needs no ground truth — rescan noise on an unchanged subject is computable
/// > without knowing the true value, which is precisely the number we care
/// > about and precisely the one nobody publishes.
///
/// That last sentence is the whole reason this file exists and is worth
/// re-reading. **Absolute accuracy and repeatability are different questions,
/// and this product needs the second one.** An app that reads every skin-tone
/// measurement 4 units too dark is perfectly useful for tracking change; an app
/// that reads correctly on average but moves ±8 units between two captures
/// taken a minute apart cannot detect anything real, however accurate it is.
/// `DOSSIER_TEMPLATE.md` makes never conflating the two a hard rule.
///
/// ## What the numbers mean
///
/// - **SEM** (standard error of measurement) — the SD of repeated measurements
///   on one unchanged subject. The base quantity; everything else is derived.
/// - **TEM** (technical error of measurement) — the same idea from the
///   anthropometry literature, computed from paired differences. Reported
///   because that is the term the body-measurement literature uses, and the
///   two are directly comparable.
/// - **Repeatability coefficient** — 1.96·√2·SEM. The difference between two
///   measurements that will be exceeded by chance only 5% of the time.
/// - **SDC / MDC** (smallest detectable change) — the same quantity, named as
///   the product needs to use it: **a change smaller than this is not
///   evidence of anything.** This is the number that should gate every
///   "you improved" message in the app.
///
/// The design target `STATE.md` names is 1 cm/month on a waist. The equivalent
/// question here is what SDC the skin measurements achieve, and the answer is
/// `NOT MEASURED`.
enum StatsRepeatability {

    struct Result: Codable, Sendable, Equatable {
        /// Standard error of measurement, in the units measured.
        let sem: Double
        /// Technical error of measurement.
        let tem: Double
        /// Relative TEM, as a fraction of the grand mean. Nil when the mean is
        /// near zero or the scale is not a ratio scale.
        let relativeTEM: Double?
        /// 1.96·√2·SEM.
        let repeatabilityCoefficient: Double
        /// Smallest detectable change at the stated confidence.
        let smallestDetectableChange: Double
        /// The reliability the SEM was derived alongside, for context.
        let icc: StatsReliability.Result
        let grandMean: Double
        let subjectCount: Int
        let repeatCount: Int
        let confidence: Double

        var summary: String {
            String(
                format: "SEM %.4g, repeatability coefficient %.4g, "
                    + "smallest detectable change %.4g (%.0f%%), n=%d×%d",
                sem, repeatabilityCoefficient, smallestDetectableChange,
                confidence * 100, subjectCount, repeatCount)
        }
    }

    /// Analyse a repeated-measures set.
    ///
    /// - Parameter sample: subjects × repeats, ideally with full repositioning
    ///   between repeats. Repeats taken without repositioning measure the
    ///   sensor and not the protocol, and will report a flatteringly small SEM
    ///   — which is why `BENCHMARKS.md` specifies repositioning explicitly and
    ///   why this doc comment repeats it. Nothing in the data distinguishes the
    ///   two designs, so the caller has to.
    static func analyse(
        _ sample: StatsSample.RepeatedMeasures,
        confidence: Double = 0.95
    ) -> Result {
        let ms = StatsSample.MeanSquares(sample)
        let icc = StatsReliability.icc(sample, form: .twoWayAbsoluteSingle,
                                       confidence: confidence)

        // SEM is the square root of the error mean square. Deriving it this way
        // rather than as SD·√(1−ICC) matters: the second form inherits the
        // ICC's dependence on how heterogeneous the sample happened to be, so
        // the same instrument reports a different SEM on a diverse sample than
        // on a uniform one. The error mean square does not move.
        let sem = max(0, ms.error).squareRoot()

        // TEM from the within-subject sums of squares, the anthropometry form.
        var withinSS = 0.0
        for row in sample.values {
            let rowMean = row.reduce(0, +) / Double(row.count)
            for value in row {
                let delta = value - rowMean
                withinSS += delta * delta
            }
        }
        let temDenominator = Double(sample.subjectCount * (sample.repeatCount - 1))
        let tem = temDenominator > 0 ? (withinSS / temDenominator).squareRoot() : 0

        let grandMean = sample.grandMean
        let relativeTEM: Double? = abs(grandMean) > 1e-9 ? tem / abs(grandMean) : nil

        // The coefficient uses the fixed 1.96 that defines a 95% coverage
        // interval, not the caller's confidence level — same distinction
        // StatsAgreement draws between the limits and the intervals around
        // them.
        let z = StatsDistribution.normalQuantile(1 - (1 - 0.95) / 2)
        let coefficient = z * 2.0.squareRoot() * sem

        let zc = StatsDistribution.normalQuantile(1 - (1 - confidence) / 2)
        let sdc = zc * 2.0.squareRoot() * sem

        return Result(
            sem: sem,
            tem: tem,
            relativeTEM: relativeTEM,
            repeatabilityCoefficient: coefficient,
            smallestDetectableChange: sdc,
            icc: icc,
            grandMean: grandMean,
            subjectCount: sample.subjectCount,
            repeatCount: sample.repeatCount,
            confidence: confidence
        )
    }

    // MARK: - Using the number

    /// Whether an observed change is larger than measurement noise.
    ///
    /// This is the function the product should call before telling anyone
    /// anything improved, and it is deliberately blunt: below the smallest
    /// detectable change there is **no** evidence, not weak evidence.
    enum ChangeVerdict: String, Codable, Sendable {
        /// Smaller than the smallest detectable change. Report nothing.
        case indistinguishable
        /// Larger than the SDC. A real change, at the stated confidence.
        case detected
        /// No repeatability figure exists, so the question cannot be answered.
        ///
        /// The honest default everywhere in this app today, since the study has
        /// not been run. It is a distinct case from `indistinguishable` on
        /// purpose: "we measured and it did not move" and "we have no idea
        /// whether it moved" are different statements and must not collapse.
        case unknown
    }

    static func classify(
        change: Double,
        repeatability: Result?
    ) -> ChangeVerdict {
        guard let repeatability, repeatability.sem > 0 else { return .unknown }
        return abs(change) >= repeatability.smallestDetectableChange
            ? .detected : .indistinguishable
    }

    /// How many repeats per session would be needed to reach a target SDC.
    ///
    /// Averaging k captures divides the SEM by √k, so this inverts that. Useful
    /// for the product question *"is asking for three photos instead of one
    /// worth the friction?"* — and the answer is often no, because the gain
    /// goes as √k while the friction goes as k.
    ///
    /// Returns nil when the target is already met, and caps at 25 because
    /// beyond that the honest answer is that the protocol needs changing rather
    /// than more repeats of the same one.
    static func repeatsNeeded(
        for targetSDC: Double,
        given repeatability: Result
    ) -> Int? {
        guard targetSDC > 0, repeatability.sem > 0 else { return nil }
        if repeatability.smallestDetectableChange <= targetSDC { return nil }
        let ratio = repeatability.smallestDetectableChange / targetSDC
        let needed = Int((ratio * ratio).rounded(.up))
        return needed > 25 ? nil : needed
    }
}
