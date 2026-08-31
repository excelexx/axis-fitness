import Foundation

/// Sensor and ISP noise, estimated where the skin is flat.
///
/// ## Why this is the metric that matters most for repeatability
///
/// Noise does not usually produce a *wrong* reading. It produces an *unstable*
/// one — and instability is precisely what the acceptance criterion for this
/// module is about. Two captures of an unchanged face, one clean and one noisy,
/// will disagree, and the product's entire claim is about change over time.
///
/// It is also the defect a person is least able to perceive. Blur is obvious in
/// the preview; noise at ISO 3200 on a 6-inch screen is not. That asymmetry is
/// the argument for measuring it rather than trusting the person to notice.
///
/// ## Estimating noise on a face
///
/// Naively, sigma over a flat patch. But a face has almost no flat patches at
/// full resolution, and every real one is small. The approach here:
///
/// 1. Subtract a small blur to get the high-frequency residual.
/// 2. Restrict to pixels whose *local gradient* is low — skin, not lashes.
/// 3. Take the MAD of the residual there, scaled to sigma.
///
/// MAD rather than SD because step 2 is imperfect: a few structural pixels
/// always survive it, and a standard deviation would let them dominate. This is
/// the same reasoning behind the absolute noise floors in `SkinMorphology` —
/// robust statistics wherever structure and noise share a region.
enum QualityNoise {

    struct Reading: Sendable, Equatable {
        /// Estimated noise sigma in luma units.
        let sigma: Double
        /// Fraction of face pixels flat enough to be used.
        let flatFraction: Double
        /// Pixels the estimate is over.
        let sampleCount: Int
    }

    static func measure(
        luma: [Double],
        mask: [Bool],
        width: Int,
        height: Int
    ) -> Reading {
        let interior = QualityFocus.erode(mask, width: width, height: height, radius: 3)
        let faceCount = QualitySignal.maskedCount(interior)
        guard faceCount > 0, width > 4, height > 4 else {
            return Reading(sigma: 0, flatFraction: 0, sampleCount: 0)
        }

        // A small blur — deliberately smaller than any skin feature, so the
        // residual is dominated by per-pixel noise rather than by texture.
        let smoothed = QualitySignal.boxBlur(luma, width: width, height: height, radius: 1)
        let (dx, dy) = QualitySignal.gradient(smoothed, width: width, height: height)

        // Flatness is judged against the frame's own gradient distribution
        // rather than an absolute number, because a dark frame has small
        // gradients everywhere and an absolute cut would call all of it flat.
        var gradientMagnitudes: [Double] = []
        gradientMagnitudes.reserveCapacity(faceCount)
        for index in 0..<min(interior.count, dx.count) where interior[index] {
            gradientMagnitudes.append(sqrt(dx[index] * dx[index] + dy[index] * dy[index]))
        }
        guard !gradientMagnitudes.isEmpty else {
            return Reading(sigma: 0, flatFraction: 0, sampleCount: 0)
        }
        let flatCut = QualitySignal.percentile(gradientMagnitudes, 0.35)

        var residuals: [Double] = []
        residuals.reserveCapacity(faceCount / 2)
        for index in 0..<min(interior.count, dx.count) where interior[index] {
            let magnitude = sqrt(dx[index] * dx[index] + dy[index] * dy[index])
            guard magnitude <= flatCut else { continue }
            residuals.append(luma[index] - smoothed[index])
        }
        guard residuals.count >= 500 else {
            return Reading(sigma: 0, flatFraction: 0, sampleCount: residuals.count)
        }

        // The box blur at radius 1 averages 9 samples, so the residual's
        // variance is (1 - 1/9) of the underlying noise variance. Dividing by
        // sqrt(8/9) recovers the true sigma; without it the estimate is ~6%
        // low, which is small but free to correct.
        let raw = QualitySignal.medianAbsoluteDeviation(residuals)
        let sigma = raw / (8.0 / 9.0).squareRoot()

        return Reading(
            sigma: sigma,
            flatFraction: Double(residuals.count) / Double(faceCount),
            sampleCount: residuals.count
        )
    }

    static func findings(_ reading: Reading) -> [QualityMeasure.Finding] {
        guard reading.sampleCount >= 500 else { return [] }
        guard reading.sigma >= QualityThresholds.noiseSigmaMarginal else { return [] }
        return [QualityMeasure.Finding(
            defect: .noisy,
            severity: reading.sigma >= QualityThresholds.noiseSigmaDisqualifying
                ? .disqualifying : .marginal,
            value: reading.sigma,
            threshold: QualityThresholds.noiseSigmaMarginal,
            metric: "noiseSigma"
        )]
    }
}
