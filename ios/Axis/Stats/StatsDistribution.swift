import Foundation

/// Continuous distributions, implemented from scratch.
///
/// ## Why from scratch
///
/// Every confidence interval this app can honestly report needs a t or F
/// quantile, and there is no such thing in Foundation. The alternatives were a
/// dependency or a lookup table.
///
/// A dependency is not really available: `brownfield/capabilities/skin/SKIN_ECOSYSTEM_2026.md`
/// catalogued 71 repositories and found that **7 of 71** could link into an iOS
/// binary at all, none of them statistical. SciPy — the obvious answer — is
/// catalogued `ADOPT-reference-REJECT-runtime` precisely because it is a
/// reference to check against and can never ship.
///
/// A lookup table fails differently: the degrees of freedom here are set by how
/// many captures a person happens to have taken, so they are not known ahead of
/// time and interpolating a table is its own source of error in a module whose
/// whole job is to be honest about error.
///
/// ## What checks it
///
/// `Tools/VerifyStats.swift` compares every function here against values
/// computed by SciPy and printed into the harness as literals. That is the
/// `port-reference` role from the dossier being used for what it is for: the
/// Python is not shipped, it is the oracle.
///
/// Accuracy target is 1e-9 relative on the CDFs and 1e-7 absolute on the
/// quantiles, which is far tighter than anything downstream needs and is chosen
/// so that a regression shows up as a failure rather than as drift.
enum StatsDistribution {

    // MARK: - Constants

    /// Convergence limit for the continued fractions below. Reached only for
    /// arguments far outside anything this app produces; the fractions
    /// typically converge in under 30 iterations.
    static let maximumIterations = 300
    static let epsilon = 3e-16
    /// Smallest number the continued fractions may divide by.
    static let tiny = 1e-300

    // MARK: - Log gamma

    /// Lanczos approximation to log Γ(x), for x > 0.
    ///
    /// The g=7, n=9 coefficient set. Relative error below 1e-15 across the
    /// range, which is well past what the incomplete functions built on it
    /// need.
    static func logGamma(_ x: Double) -> Double {
        guard x > 0 else { return .nan }

        let coefficients = [
            0.99999999999980993,
            676.5203681218851,
            -1259.1392167224028,
            771.32342877765313,
            -176.61502916214059,
            12.507343278686905,
            -0.13857109526572012,
            9.9843695780195716e-6,
            1.5056327351493116e-7,
        ]

        // The reflection formula, for the half-plane the series does not cover.
        if x < 0.5 {
            return log(Double.pi / abs(sin(Double.pi * x))) - logGamma(1 - x)
        }

        let z = x - 1
        var series = coefficients[0]
        for index in 1..<coefficients.count {
            series += coefficients[index] / (z + Double(index))
        }
        let t = z + 7.5
        return 0.5 * log(2 * Double.pi) + (z + 0.5) * log(t) - t + log(series)
    }

    /// log B(a, b) = log Γ(a) + log Γ(b) − log Γ(a+b).
    static func logBeta(_ a: Double, _ b: Double) -> Double {
        logGamma(a) + logGamma(b) - logGamma(a + b)
    }

    // MARK: - Incomplete beta

    /// The regularised incomplete beta function I_x(a, b).
    ///
    /// Lentz's method on the standard continued fraction, with the symmetry
    /// I_x(a,b) = 1 − I_{1−x}(b,a) used to keep x on the fast-converging side.
    /// Without that swap the fraction converges slowly, and it is the single
    /// most common way a naive implementation of this is wrong in the tail —
    /// which is the only part anyone uses it for.
    static func incompleteBeta(_ x: Double, _ a: Double, _ b: Double) -> Double {
        guard a > 0, b > 0 else { return .nan }
        if x <= 0 { return 0 }
        if x >= 1 { return 1 }

        let front = exp(
            a * log(x) + b * log(1 - x) - logBeta(a, b)
        )

        if x < (a + 1) / (a + b + 2) {
            return front * betaContinuedFraction(x, a, b) / a
        }
        return 1 - exp(
            b * log(1 - x) + a * log(x) - logBeta(b, a)
        ) * betaContinuedFraction(1 - x, b, a) / b
    }

    private static func betaContinuedFraction(_ x: Double, _ a: Double, _ b: Double) -> Double {
        let qab = a + b
        let qap = a + 1
        let qam = a - 1

        var c = 1.0
        var d = 1 - qab * x / qap
        if abs(d) < tiny { d = tiny }
        d = 1 / d
        var result = d

        for m in 1...maximumIterations {
            let fm = Double(m)
            let m2 = 2 * fm

            // Even step.
            var numerator = fm * (b - fm) * x / ((qam + m2) * (a + m2))
            d = 1 + numerator * d
            if abs(d) < tiny { d = tiny }
            c = 1 + numerator / c
            if abs(c) < tiny { c = tiny }
            d = 1 / d
            result *= d * c

            // Odd step.
            numerator = -(a + fm) * (qab + fm) * x / ((a + m2) * (qap + m2))
            d = 1 + numerator * d
            if abs(d) < tiny { d = tiny }
            c = 1 + numerator / c
            if abs(c) < tiny { c = tiny }
            d = 1 / d
            let delta = d * c
            result *= delta

            if abs(delta - 1) < epsilon { break }
        }
        return result
    }

    // MARK: - Student's t

    /// P(T <= t) for `degreesOfFreedom` degrees of freedom.
    static func studentTCDF(_ t: Double, degreesOfFreedom: Double) -> Double {
        guard degreesOfFreedom > 0 else { return .nan }
        let v = degreesOfFreedom
        let x = v / (v + t * t)
        let tail = 0.5 * incompleteBeta(x, v / 2, 0.5)
        return t > 0 ? 1 - tail : tail
    }

    /// The two-sided critical value: t such that P(|T| <= t) = `confidence`.
    ///
    /// This is the number every confidence interval in this module multiplies a
    /// standard error by.
    static func studentTCriticalValue(
        confidence: Double,
        degreesOfFreedom: Double
    ) -> Double {
        let alpha = 1 - confidence
        return studentTQuantile(1 - alpha / 2, degreesOfFreedom: degreesOfFreedom)
    }

    /// The inverse CDF.
    static func studentTQuantile(_ p: Double, degreesOfFreedom: Double) -> Double {
        guard degreesOfFreedom > 0, p > 0, p < 1 else { return .nan }
        if p == 0.5 { return 0 }

        // Bracket, then bisect. Newton would be faster but the CDF's derivative
        // underflows in the far tail and the iteration walks off; bisection on
        // a guaranteed bracket cannot, and 200 halvings is instant at this
        // scale.
        var low = -1.0
        var high = 1.0
        while studentTCDF(low, degreesOfFreedom: degreesOfFreedom) > p, low > -1e12 {
            low *= 2
        }
        while studentTCDF(high, degreesOfFreedom: degreesOfFreedom) < p, high < 1e12 {
            high *= 2
        }

        for _ in 0..<200 {
            let mid = (low + high) / 2
            if studentTCDF(mid, degreesOfFreedom: degreesOfFreedom) < p {
                low = mid
            } else {
                high = mid
            }
            if high - low < 1e-12 * max(1, abs(mid)) { break }
        }
        return (low + high) / 2
    }

    // MARK: - F

    /// P(F <= f) for the given numerator and denominator degrees of freedom.
    static func fCDF(_ f: Double, _ d1: Double, _ d2: Double) -> Double {
        guard d1 > 0, d2 > 0 else { return .nan }
        if f <= 0 { return 0 }
        let x = d1 * f / (d1 * f + d2)
        return incompleteBeta(x, d1 / 2, d2 / 2)
    }

    /// The inverse F CDF.
    ///
    /// Every ICC confidence interval in `StatsReliability` is built from two of
    /// these, per Koo & Li's formulation.
    static func fQuantile(_ p: Double, _ d1: Double, _ d2: Double) -> Double {
        guard d1 > 0, d2 > 0, p > 0, p < 1 else { return .nan }

        var low = 0.0
        var high = 2.0
        while fCDF(high, d1, d2) < p, high < 1e14 { high *= 2 }

        for _ in 0..<300 {
            let mid = (low + high) / 2
            if fCDF(mid, d1, d2) < p {
                low = mid
            } else {
                high = mid
            }
            if high - low < 1e-12 * max(1, high) { break }
        }
        return (low + high) / 2
    }

    // MARK: - Normal

    /// The standard normal CDF, via the complementary error function.
    static func normalCDF(_ z: Double) -> Double {
        0.5 * erfc(-z / 2.0.squareRoot())
    }

    /// The standard normal inverse CDF.
    ///
    /// Acklam's rational approximation followed by one Halley refinement, which
    /// takes it to full double precision. Used where a large-sample
    /// approximation is genuinely appropriate; anywhere the sample is small,
    /// `studentTQuantile` is used instead and the difference matters.
    static func normalQuantile(_ p: Double) -> Double {
        guard p > 0, p < 1 else { return p <= 0 ? -.infinity : .infinity }

        let a = [-3.969683028665376e+01, 2.209460984245205e+02,
                 -2.759285104469687e+02, 1.383577518672690e+02,
                 -3.066479806614716e+01, 2.506628277459239e+00]
        let b = [-5.447609879822406e+01, 1.615858368580409e+02,
                 -1.556989798598866e+02, 6.680131188771972e+01,
                 -1.328068155288572e+01]
        let c = [-7.784894002430293e-03, -3.223964580411365e-01,
                 -2.400758277161838e+00, -2.549732539343734e+00,
                 4.374664141464968e+00, 2.938163982698783e+00]
        let d = [7.784695709041462e-03, 3.224671290700398e-01,
                 2.445134137142996e+00, 3.754408661907416e+00]

        let pLow = 0.02425
        let pHigh = 1 - pLow
        var x: Double

        if p < pLow {
            let q = (-2 * log(p)).squareRoot()
            x = (((((c[0] * q + c[1]) * q + c[2]) * q + c[3]) * q + c[4]) * q + c[5])
                / ((((d[0] * q + d[1]) * q + d[2]) * q + d[3]) * q + 1)
        } else if p <= pHigh {
            let q = p - 0.5
            let r = q * q
            x = (((((a[0] * r + a[1]) * r + a[2]) * r + a[3]) * r + a[4]) * r + a[5]) * q
                / (((((b[0] * r + b[1]) * r + b[2]) * r + b[3]) * r + b[4]) * r + 1)
        } else {
            let q = (-2 * log(1 - p)).squareRoot()
            x = -(((((c[0] * q + c[1]) * q + c[2]) * q + c[3]) * q + c[4]) * q + c[5])
                / ((((d[0] * q + d[1]) * q + d[2]) * q + d[3]) * q + 1)
        }

        // Halley refinement.
        let e = normalCDF(x) - p
        let u = e * (2 * Double.pi).squareRoot() * exp(x * x / 2)
        x = x - u / (1 + x * u / 2)
        return x
    }

    // MARK: - Chi-squared

    /// The regularised lower incomplete gamma P(a, x), by series and continued
    /// fraction on their respective fast sides.
    static func regularisedGammaP(_ a: Double, _ x: Double) -> Double {
        guard a > 0, x >= 0 else { return .nan }
        if x == 0 { return 0 }
        if x < a + 1 {
            // Series.
            var term = 1 / a
            var sum = term
            var n = a
            for _ in 0..<maximumIterations {
                n += 1
                term *= x / n
                sum += term
                if abs(term) < abs(sum) * epsilon { break }
            }
            return sum * exp(-x + a * log(x) - logGamma(a))
        }
        // Continued fraction for Q, then complement.
        var b = x + 1 - a
        var c = 1 / tiny
        var d = 1 / b
        var h = d
        for index in 1...maximumIterations {
            let an = -Double(index) * (Double(index) - a)
            b += 2
            d = an * d + b
            if abs(d) < tiny { d = tiny }
            c = b + an / c
            if abs(c) < tiny { c = tiny }
            d = 1 / d
            let delta = d * c
            h *= delta
            if abs(delta - 1) < epsilon { break }
        }
        let q = exp(-x + a * log(x) - logGamma(a)) * h
        return 1 - q
    }

    /// P(X <= x) for chi-squared with `degreesOfFreedom` degrees of freedom.
    static func chiSquaredCDF(_ x: Double, degreesOfFreedom: Double) -> Double {
        regularisedGammaP(degreesOfFreedom / 2, x / 2)
    }

    static func chiSquaredQuantile(_ p: Double, degreesOfFreedom: Double) -> Double {
        guard degreesOfFreedom > 0, p > 0, p < 1 else { return .nan }
        var low = 0.0
        var high = max(1.0, degreesOfFreedom * 2)
        while chiSquaredCDF(high, degreesOfFreedom: degreesOfFreedom) < p, high < 1e14 {
            high *= 2
        }
        for _ in 0..<300 {
            let mid = (low + high) / 2
            if chiSquaredCDF(mid, degreesOfFreedom: degreesOfFreedom) < p {
                low = mid
            } else {
                high = mid
            }
            if high - low < 1e-12 * max(1, high) { break }
        }
        return (low + high) / 2
    }
}
