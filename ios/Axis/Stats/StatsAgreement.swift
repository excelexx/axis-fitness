import Foundation

/// Bland-Altman agreement between two measurement methods.
///
/// ## What this answers and what it does not
///
/// Bland & Altman 1986 (`statistics.bland-altman` in the catalogue) exists
/// because people kept using **correlation** to argue that two methods agree,
/// and correlation cannot show that. Two methods where one reads exactly double
/// the other correlate at r = 1.0. Correlation measures whether the methods
/// *rank* the same subjects the same way, which is a different and much weaker
/// claim than measuring the same quantity.
///
/// What this gives instead:
///
/// - **Bias**: the mean difference. How far apart the two methods are on
///   average, in the units being measured.
/// - **Limits of agreement**: bias ± 1.96 SD of the differences. The interval
///   within which 95% of differences between the two methods fall — the number
///   you would quote to say "this app reads within ±X of a dermatologist".
/// - **Confidence intervals on both**, because the limits are themselves
///   estimates from a sample, and a limit of agreement from twelve subjects is
///   not the same claim as one from three hundred.
/// - **Proportional bias**: whether the difference grows with the magnitude.
///   The most common thing a Bland-Altman plot reveals, and the one that
///   invalidates a single pair of limits when present.
///
/// ## Status in this repository
///
/// `brownfield/STATE.md` records that no agreement-with-human-rater study
/// exists for any surface in this app, and `JUDGE.md` gap 2 says the same of
/// the judge. This file is the instrument for that question and **no reading
/// has been taken with it.**
///
/// It is written so it can return an unflattering answer. `Result.verdict`
/// will say the limits are too wide to be useful, and `proportionalBias` will
/// say a single pair of limits does not describe the data, and both are
/// outcomes rather than errors.
enum StatsAgreement {

    struct Interval: Codable, Sendable, Equatable {
        let estimate: Double
        let lowerBound: Double
        let upperBound: Double
    }

    struct Result: Codable, Sendable, Equatable {
        /// Mean of (b − a).
        let bias: Interval
        /// The 95% limits of agreement, each with its own confidence interval.
        let lowerLimit: Interval
        let upperLimit: Interval
        /// SD of the differences.
        let differenceSD: Double
        /// Slope of difference on average, and whether it differs from zero.
        let proportionalBiasSlope: Double
        let proportionalBiasPValue: Double
        let count: Int
        /// Confidence level used throughout.
        let confidence: Double

        /// Width of the limits of agreement — the number that decides whether
        /// the two methods are interchangeable in practice.
        var limitsWidth: Double { upperLimit.estimate - lowerLimit.estimate }

        /// True when the proportional-bias slope is significant at the stated
        /// level, meaning one pair of limits does not describe the data.
        var hasProportionalBias: Bool { proportionalBiasPValue < 1 - confidence }

        var summary: String {
            var text = String(
                format: "bias %.4g (%.0f%% CI %.4g to %.4g), "
                    + "limits of agreement %.4g to %.4g, n=%d",
                bias.estimate, confidence * 100,
                bias.lowerBound, bias.upperBound,
                lowerLimit.estimate, upperLimit.estimate, count)
            if hasProportionalBias {
                text += String(
                    format: " — PROPORTIONAL BIAS (slope %.4g, p=%.3g): "
                        + "a single pair of limits does not describe these data",
                    proportionalBiasSlope, proportionalBiasPValue)
            }
            return text
        }
    }

    /// Analyse a set of paired measurements.
    static func analyse(
        _ paired: StatsSample.Paired,
        confidence: Double = 0.95
    ) -> Result {
        let differences = paired.differences
        let averages = paired.averages
        let n = Double(differences.count)

        let bias = StatsDescriptive.mean(differences)
        let sd = StatsDescriptive.standardDeviation(differences)
        let df = n - 1
        let t = StatsDistribution.studentTCriticalValue(
            confidence: confidence, degreesOfFreedom: df)

        // The multiplier for the limits themselves is fixed at 1.96 — the
        // limits are defined as a 95% coverage interval regardless of what
        // confidence level is used for the intervals *around* them. Conflating
        // the two is a common and consequential error: it makes the limits
        // widen when you ask for more confidence in their position, which is
        // not what confidence in a limit means.
        let coverage = 1.959963984540054
        let lower = bias - coverage * sd
        let upper = bias + coverage * sd

        // Standard error of the bias.
        let biasSE = sd / n.squareRoot()

        // Standard error of a limit of agreement. Bland & Altman give
        // sqrt((1/n + 1.96^2 / (2(n-1))) * sd^2); the second term is the
        // contribution from uncertainty in sd itself, and dropping it — which
        // is easy to do — understates the interval by roughly a third at small
        // n, exactly where it matters.
        let limitVariance = (1 / n + coverage * coverage / (2 * (n - 1))) * sd * sd
        let limitSE = limitVariance.squareRoot()

        let (slope, slopeP) = regressionSlope(x: averages, y: differences)

        return Result(
            bias: Interval(
                estimate: bias,
                lowerBound: bias - t * biasSE,
                upperBound: bias + t * biasSE),
            lowerLimit: Interval(
                estimate: lower,
                lowerBound: lower - t * limitSE,
                upperBound: lower + t * limitSE),
            upperLimit: Interval(
                estimate: upper,
                lowerBound: upper - t * limitSE,
                upperBound: upper + t * limitSE),
            differenceSD: sd,
            proportionalBiasSlope: slope,
            proportionalBiasPValue: slopeP,
            count: differences.count,
            confidence: confidence
        )
    }

    /// Ordinary least squares slope of y on x, with a two-sided p-value for
    /// the null that the slope is zero.
    ///
    /// Used only for the proportional-bias test. Returns (0, 1) — no slope, no
    /// evidence — when x has no variance, rather than dividing by zero.
    static func regressionSlope(x: [Double], y: [Double]) -> (slope: Double, pValue: Double) {
        let n = Double(min(x.count, y.count))
        guard n >= 3 else { return (0, 1) }

        let meanX = StatsDescriptive.mean(x)
        let meanY = StatsDescriptive.mean(y)

        var sxx = 0.0
        var sxy = 0.0
        for index in 0..<Int(n) {
            let dx = x[index] - meanX
            sxx += dx * dx
            sxy += dx * (y[index] - meanY)
        }
        guard sxx > 1e-12 else { return (0, 1) }

        let slope = sxy / sxx
        let intercept = meanY - slope * meanX

        var residualSS = 0.0
        for index in 0..<Int(n) {
            let predicted = intercept + slope * x[index]
            let residual = y[index] - predicted
            residualSS += residual * residual
        }
        let df = n - 2
        guard df > 0 else { return (slope, 1) }
        let residualVariance = residualSS / df
        guard residualVariance > 1e-15 else {
            // A perfect fit. The slope is exact, so p is zero if there is a
            // slope at all and one if there is not.
            return (slope, abs(slope) > 1e-12 ? 0 : 1)
        }

        let slopeSE = (residualVariance / sxx).squareRoot()
        let t = slope / slopeSE
        let p = 2 * (1 - StatsDistribution.studentTCDF(abs(t), degreesOfFreedom: df))
        return (slope, min(max(p, 0), 1))
    }
}
