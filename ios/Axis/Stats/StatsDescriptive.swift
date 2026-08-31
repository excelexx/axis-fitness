import Foundation

/// Descriptive statistics.
///
/// Kept separate from `QualitySignal`, which has near-identical functions, for
/// the reason that file gives: its operators are tuned for pixel work and
/// coupling the two would let a threshold chosen for skin relief drift into a
/// confidence interval.
enum StatsDescriptive {

    static func mean(_ values: [Double]) -> Double {
        guard !values.isEmpty else { return 0 }
        return values.reduce(0, +) / Double(values.count)
    }

    /// Sample variance, with Bessel's correction.
    static func variance(_ values: [Double]) -> Double {
        guard values.count > 1 else { return 0 }
        let mu = mean(values)
        var total = 0.0
        for value in values {
            let delta = value - mu
            total += delta * delta
        }
        return total / Double(values.count - 1)
    }

    static func standardDeviation(_ values: [Double]) -> Double {
        variance(values).squareRoot()
    }

    /// Standard error of the mean.
    static func standardError(_ values: [Double]) -> Double {
        guard values.count > 1 else { return 0 }
        return standardDeviation(values) / Double(values.count).squareRoot()
    }

    /// Coefficient of variation as a fraction, not a percentage.
    ///
    /// Returns nil rather than a number when the mean is near zero: a CV is a
    /// ratio to the mean, and for a quantity that can be zero — or that is on
    /// an interval rather than a ratio scale, like a Lab coordinate — it is not
    /// merely unstable but undefined. Several published skin studies quote a CV
    /// on exactly such a quantity.
    static func coefficientOfVariation(_ values: [Double]) -> Double? {
        let mu = mean(values)
        guard abs(mu) > 1e-9 else { return nil }
        return standardDeviation(values) / abs(mu)
    }

    /// A two-sided confidence interval for the mean, using the t distribution.
    static func meanConfidenceInterval(
        _ values: [Double],
        confidence: Double = 0.95
    ) -> (lower: Double, upper: Double) {
        guard values.count > 1 else {
            let single = mean(values)
            return (single, single)
        }
        let mu = mean(values)
        let se = standardError(values)
        let t = StatsDistribution.studentTCriticalValue(
            confidence: confidence,
            degreesOfFreedom: Double(values.count - 1))
        return (mu - t * se, mu + t * se)
    }

    static func percentile(_ values: [Double], _ p: Double) -> Double {
        guard !values.isEmpty else { return 0 }
        let sorted = values.sorted()
        if sorted.count == 1 { return sorted[0] }
        let clamped = min(max(p, 0), 1)
        let position = clamped * Double(sorted.count - 1)
        let lower = Int(position.rounded(.down))
        let upper = Swift.min(lower + 1, sorted.count - 1)
        let fraction = position - Double(lower)
        return sorted[lower] * (1 - fraction) + sorted[upper] * fraction
    }

    static func median(_ values: [Double]) -> Double { percentile(values, 0.5) }

    /// Pearson correlation.
    ///
    /// Provided with a warning attached: this is **not** a measure of
    /// agreement, and `StatsAgreement` exists because using it as one is the
    /// specific error Bland & Altman 1986 was written to stop. Two methods
    /// where one reads double the other correlate at 1.0.
    static func pearson(_ x: [Double], _ y: [Double]) -> Double {
        let n = Swift.min(x.count, y.count)
        guard n > 1 else { return 0 }
        let mx = mean(Array(x[0..<n]))
        let my = mean(Array(y[0..<n]))
        var sxy = 0.0, sxx = 0.0, syy = 0.0
        for index in 0..<n {
            let dx = x[index] - mx
            let dy = y[index] - my
            sxy += dx * dy
            sxx += dx * dx
            syy += dy * dy
        }
        guard sxx > 1e-12, syy > 1e-12 else { return 0 }
        return sxy / (sxx * syy).squareRoot()
    }
}
