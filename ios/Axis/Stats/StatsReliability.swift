import Foundation

/// Intraclass correlation, in the forms Koo & Li 2016 says to report.
///
/// ## Which form, and why the question is not pedantry
///
/// There are ten ICCs. They disagree — sometimes by a lot on the same data —
/// and the literature is full of papers that report "ICC = 0.94" without saying
/// which one, which makes the number unusable. Koo & Li 2016
/// (`statistics.koo-icc-guideline` in the catalogue) exists because of exactly
/// that, and its selection rule turns on three questions:
///
/// 1. **One-way or two-way?** One-way if each subject is measured by a
///    different, randomly chosen rater. Two-way if every subject is measured by
///    the same set.
/// 2. **Absolute agreement or consistency?** Absolute agreement asks *do the
///    numbers match*. Consistency asks *do they rank the same*, and forgives a
///    constant offset between raters.
/// 3. **Single measurement or mean of k?** Report the form matching what the
///    product actually uses.
///
/// For this app the answers are fixed by the design and there is only one
/// defensible choice, which is why `recommendedForm` exists and returns it:
///
/// - **Two-way**, because it is the same phone measuring the same person every
///   time — the "raters" are repeat sessions, not a random sample of devices.
/// - **Absolute agreement**, because the product's claim is that a number means
///   the same thing in March as in January. A consistency ICC would forgive a
///   systematic drift between sessions, and systematic drift between sessions
///   is precisely the failure mode `brownfield/STATE.md` calls fatal.
/// - **Single measurement**, because a person takes one capture, not the mean
///   of five.
///
/// That is **ICC(2,1)**, absolute agreement, single measurement. Everything
/// else here is provided so that the choice is visible and arguable rather than
/// hard-coded.
///
/// ## Status
///
/// This is an instrument with no reading. `brownfield/STATE.md` has said since
/// 2026-08-28 that no test-retest data exists for any method at any friction
/// level, and that remains true — nothing in this file has been run on real
/// captures. What has changed is that the code to compute it now exists and is
/// checked against an independent implementation, so the study is no longer
/// blocked on anyone writing this.
enum StatsReliability {

    /// The forms, named as Shrout & Fleiss numbered them.
    enum Form: String, CaseIterable, Codable, Sendable {
        /// One-way random, single measurement.
        case oneWaySingle = "ICC(1,1)"
        /// One-way random, mean of k.
        case oneWayAverage = "ICC(1,k)"
        /// Two-way random, absolute agreement, single measurement.
        case twoWayAbsoluteSingle = "ICC(2,1)"
        /// Two-way random, absolute agreement, mean of k.
        case twoWayAbsoluteAverage = "ICC(2,k)"
        /// Two-way mixed, consistency, single measurement.
        case twoWayConsistencySingle = "ICC(3,1)"
        /// Two-way mixed, consistency, mean of k.
        case twoWayConsistencyAverage = "ICC(3,k)"

        var isAverage: Bool {
            self == .oneWayAverage
                || self == .twoWayAbsoluteAverage
                || self == .twoWayConsistencyAverage
        }

        var description: String {
            switch self {
            case .oneWaySingle:
                return "one-way random, single measurement"
            case .oneWayAverage:
                return "one-way random, mean of k"
            case .twoWayAbsoluteSingle:
                return "two-way random, absolute agreement, single measurement"
            case .twoWayAbsoluteAverage:
                return "two-way random, absolute agreement, mean of k"
            case .twoWayConsistencySingle:
                return "two-way mixed, consistency, single measurement"
            case .twoWayConsistencyAverage:
                return "two-way mixed, consistency, mean of k"
            }
        }
    }

    /// The form this product should report, and the reason.
    ///
    /// Exposed as a value rather than left implicit so that a caller choosing
    /// something else has to do so deliberately.
    static let recommendedForm = Form.twoWayAbsoluteSingle

    static let recommendedFormRationale = """
        ICC(2,1): the same device measures the same person across sessions, so \
        the design is two-way; the product's claim is that a value means the \
        same thing months apart, so absolute agreement rather than consistency; \
        and a person takes one capture, not the mean of several.
        """

    /// Koo & Li's qualitative bands.
    ///
    /// Reproduced because a bare coefficient invites over-reading, and because
    /// the paper is explicit that these apply to the **lower bound of the
    /// confidence interval**, not to the point estimate. Reporting a point
    /// estimate of 0.91 as "excellent" from twelve subjects, when the interval
    /// runs from 0.62, is the error the bands were written to prevent.
    enum Band: String, Codable, Sendable {
        case poor, moderate, good, excellent

        static func of(_ value: Double) -> Band {
            switch value {
            case ..<0.5:   return .poor
            case ..<0.75:  return .moderate
            case ..<0.9:   return .good
            default:       return .excellent
            }
        }
    }

    struct Result: Codable, Sendable, Equatable {
        let form: Form
        let value: Double
        let lowerBound: Double
        let upperBound: Double
        let confidence: Double
        let subjectCount: Int
        let repeatCount: Int

        /// The band of the **lower bound**, per Koo & Li.
        var band: Band { Band.of(lowerBound) }

        /// The band of the point estimate, for contrast. Reporting this alone
        /// is the mistake `band` avoids.
        var pointBand: Band { Band.of(value) }

        var summary: String {
            String(
                format: "%@ = %.3f (%.0f%% CI %.3f–%.3f, n=%d×%d) — %@ by the lower bound",
                form.rawValue, value, confidence * 100,
                lowerBound, upperBound, subjectCount, repeatCount,
                band.rawValue
            )
        }
    }

    /// Compute an ICC with its confidence interval.
    static func icc(
        _ sample: StatsSample.RepeatedMeasures,
        form: Form = recommendedForm,
        confidence: Double = 0.95
    ) -> Result {
        let ms = StatsSample.MeanSquares(sample)
        let n = Double(sample.subjectCount)
        let k = Double(sample.repeatCount)

        let value: Double
        switch form {
        case .oneWaySingle:
            value = safeRatio(
                ms.betweenSubjects - ms.withinSubjects,
                ms.betweenSubjects + (k - 1) * ms.withinSubjects)
        case .oneWayAverage:
            value = safeRatio(
                ms.betweenSubjects - ms.withinSubjects,
                ms.betweenSubjects)
        case .twoWayAbsoluteSingle:
            value = safeRatio(
                ms.betweenSubjects - ms.error,
                ms.betweenSubjects + (k - 1) * ms.error
                    + k * (ms.betweenRepeats - ms.error) / n)
        case .twoWayAbsoluteAverage:
            value = safeRatio(
                ms.betweenSubjects - ms.error,
                ms.betweenSubjects + (ms.betweenRepeats - ms.error) / n)
        case .twoWayConsistencySingle:
            value = safeRatio(
                ms.betweenSubjects - ms.error,
                ms.betweenSubjects + (k - 1) * ms.error)
        case .twoWayConsistencyAverage:
            value = safeRatio(
                ms.betweenSubjects - ms.error,
                ms.betweenSubjects)
        }

        let (lower, upper) = interval(
            form: form, meanSquares: ms, confidence: confidence)

        return Result(
            form: form,
            value: clamp(value),
            lowerBound: clamp(lower),
            upperBound: clamp(upper),
            confidence: confidence,
            subjectCount: sample.subjectCount,
            repeatCount: sample.repeatCount
        )
    }

    /// Every form at once, for a diagnostics screen.
    ///
    /// Useful precisely because the forms disagree: seeing ICC(3,1) well above
    /// ICC(2,1) on the same data is the signature of a systematic between-
    /// session offset, which consistency forgives and absolute agreement does
    /// not. That gap is a *finding*, not a nuisance.
    static func allForms(
        _ sample: StatsSample.RepeatedMeasures,
        confidence: Double = 0.95
    ) -> [Result] {
        Form.allCases.map { icc(sample, form: $0, confidence: confidence) }
    }

    // MARK: - Confidence intervals

    private static func interval(
        form: Form,
        meanSquares ms: StatsSample.MeanSquares,
        confidence: Double
    ) -> (Double, Double) {
        let n = Double(ms.subjectCount)
        let k = Double(ms.repeatCount)
        let alpha = 1 - confidence

        switch form {
        case .oneWaySingle, .oneWayAverage:
            // Shrout & Fleiss (1979) eq. for ICC(1,1): an F ratio of the two
            // one-way mean squares against the F distribution.
            let f = safeRatio(ms.betweenSubjects, ms.withinSubjects)
            let df1 = n - 1
            let df2 = n * (k - 1)
            let fUpper = StatsDistribution.fQuantile(1 - alpha / 2, df1, df2)
            let fLower = StatsDistribution.fQuantile(1 - alpha / 2, df2, df1)
            let lowerF = f / fUpper
            let upperF = f * fLower
            if form == .oneWaySingle {
                return ((lowerF - 1) / (lowerF + k - 1),
                        (upperF - 1) / (upperF + k - 1))
            }
            return (1 - 1 / lowerF, 1 - 1 / upperF)

        case .twoWayConsistencySingle, .twoWayConsistencyAverage:
            let f = safeRatio(ms.betweenSubjects, ms.error)
            let df1 = n - 1
            let df2 = (n - 1) * (k - 1)
            let fUpper = StatsDistribution.fQuantile(1 - alpha / 2, df1, df2)
            let fLower = StatsDistribution.fQuantile(1 - alpha / 2, df2, df1)
            let lowerF = f / fUpper
            let upperF = f * fLower
            if form == .twoWayConsistencySingle {
                return ((lowerF - 1) / (lowerF + k - 1),
                        (upperF - 1) / (upperF + k - 1))
            }
            return (1 - 1 / lowerF, 1 - 1 / upperF)

        case .twoWayAbsoluteSingle, .twoWayAbsoluteAverage:
            // McGraw & Wong (1996), as reproduced by Koo & Li. Messier than the
            // others because the absolute-agreement variance includes the
            // between-rater term, so the interval needs a Satterthwaite-style
            // approximation rather than a single F ratio.
            let msr = ms.betweenSubjects
            let msc = ms.betweenRepeats
            let mse = ms.error

            let a = (k * iccPoint(form: .twoWayAbsoluteSingle, ms: ms))
                / (n * (1 - iccPoint(form: .twoWayAbsoluteSingle, ms: ms)))
            let b = 1 + (k * iccPoint(form: .twoWayAbsoluteSingle, ms: ms) * (n - 1))
                / (n * (1 - iccPoint(form: .twoWayAbsoluteSingle, ms: ms)))
            let v = (a * msc + b * mse) * (a * msc + b * mse)
                / (((a * msc) * (a * msc)) / (k - 1)
                    + ((b * mse) * (b * mse)) / ((n - 1) * (k - 1)))

            let fStar = StatsDistribution.fQuantile(1 - alpha / 2, n - 1, v)
            let fStarLower = StatsDistribution.fQuantile(1 - alpha / 2, v, n - 1)

            var lower = (n * (msr - fStar * mse))
                / (fStar * (k * msc + (k * n - k - n) * mse) + n * msr)
            var upper = (n * (fStarLower * msr - mse))
                / (k * msc + (k * n - k - n) * mse + n * fStarLower * msr)

            if form == .twoWayAbsoluteAverage {
                lower = (lower * k) / (1 + lower * (k - 1))
                upper = (upper * k) / (1 + upper * (k - 1))
            }
            return (lower, upper)
        }
    }

    private static func iccPoint(form: Form, ms: StatsSample.MeanSquares) -> Double {
        let n = Double(ms.subjectCount)
        let k = Double(ms.repeatCount)
        switch form {
        case .twoWayAbsoluteSingle:
            return safeRatio(
                ms.betweenSubjects - ms.error,
                ms.betweenSubjects + (k - 1) * ms.error
                    + k * (ms.betweenRepeats - ms.error) / n)
        default:
            return safeRatio(ms.betweenSubjects - ms.error,
                             ms.betweenSubjects + (k - 1) * ms.error)
        }
    }

    // MARK: - Helpers

    private static func safeRatio(_ numerator: Double, _ denominator: Double) -> Double {
        guard abs(denominator) > 1e-12 else { return 0 }
        return numerator / denominator
    }

    /// ICCs are proportions of variance, so a negative estimate means the
    /// between-subject term came out below the error term — noise, not
    /// signal. Clamped to 0 because a negative variance ratio is not
    /// interpretable, and reporting "-0.08" invites someone to read a sign
    /// into it.
    private static func clamp(_ value: Double) -> Double {
        guard value.isFinite else { return 0 }
        return min(max(value, 0), 1)
    }
}
