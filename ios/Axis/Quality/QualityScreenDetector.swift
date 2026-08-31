import Foundation

/// Detects a photograph of a display.
///
/// ## Why bother
///
/// A photo of a photo passes every other check in this module — it can be sharp,
/// well exposed, evenly lit, correctly framed — and measures nothing about the
/// person holding the phone. It is the only defect here that produces a
/// completely valid-looking reading of the wrong subject, which makes it worth
/// detecting even though it is rare.
///
/// It also matters for the judge surface: a comparison against a screenshot of
/// an earlier capture would show zero change and look like excellent adherence.
///
/// ## How
///
/// A display has a regular sub-pixel grid. Photographed off-axis it produces
/// moiré; photographed square-on it produces a periodic high-frequency pattern
/// at the beat frequency between the display's pitch and the sensor's. Skin has
/// no periodic structure at any scale, so a sharp peak in the autocorrelation
/// of the high-pass residual is close to specific.
///
/// The detector looks for a peak at a non-trivial lag in the horizontal and
/// vertical autocorrelation of the residual, normalised by the zero-lag value.
///
/// ## The correction the fixture forced
///
/// Peak *height* alone does not work, and the fixture dump showed it clearly:
///
/// | frame | peak |
/// | --- | ---: |
/// | clean | 0.020 |
/// | defocused (sigma 3) | 0.363 |
/// | motion blurred (extent 5) | **0.809** |
/// | screen grid | 0.908 |
///
/// A blurred frame is *correlated at every small lag* — that is what blurring
/// is — so motion blur scored almost as high as a monitor and would have been
/// reported as a photograph of a screen. Telling someone their own face is a
/// screenshot because their hand shook is about the worst false positive this
/// module could produce.
///
/// The discriminator is not height but **prominence**. Blur's autocorrelation
/// decays monotonically with lag; a grid's has an interior local maximum at the
/// grid period. So the peak must exceed both of its neighbours by a margin, and
/// a monotonically decaying curve is rejected however high it starts.
///
/// ## Honest limits
///
/// PROVENANCE: `[inference]`. This detector has been exercised against
/// synthetic grids only — a real display photographed by a real phone was never
/// tested, because doing so needs the hardware this machine does not have. The
/// threshold is deliberately set to fire rarely: a false positive tells a
/// legitimate user their own face is a screen, which is a far worse experience
/// than a missed screenshot. Treat a hit as a hint, not proof.
enum QualityScreenDetector {

    struct Reading: Sendable, Equatable {
        /// Highest normalised autocorrelation at a non-trivial lag.
        let periodicityPeak: Double
        /// The lag, in pixels, at which the peak occurred.
        let peakLag: Int
        /// Which axis the peak was on: 0 horizontal, 1 vertical.
        let peakAxis: Int
        let sampleCount: Int
    }

    /// Lags searched. Below 3 the autocorrelation is dominated by the residual's
    /// own smoothness; above 24 a real skin feature can produce a spurious
    /// match at the scale of, say, evenly spaced pores.
    ///
    /// One lag either side of this range is also computed, so the endpoints can
    /// be tested for prominence like any other lag.
    static let minimumLag = 3
    static let maximumLag = 24

    /// How far a peak must stand above its two neighbours to count as periodic
    /// rather than as the shoulder of a decaying curve.
    ///
    /// Absolute rather than relative, because the quantity is already
    /// normalised to the zero-lag value and a relative margin would be
    /// vanishingly small wherever the whole curve is low.
    ///
    /// PROVENANCE: calibrated against the synthetic fixture, NOT validated.
    static let prominenceMargin = 0.035

    static func measure(
        luma: [Double],
        mask: [Bool],
        width: Int,
        height: Int
    ) -> Reading {
        let interior = QualityFocus.erode(mask, width: width, height: height, radius: 4)
        let sampleCount = QualitySignal.maskedCount(interior)
        guard sampleCount >= 4000, width > maximumLag * 2, height > maximumLag * 2 else {
            return Reading(periodicityPeak: 0, peakLag: 0, peakAxis: 0, sampleCount: sampleCount)
        }

        // High-pass by subtracting a small blur, so the autocorrelation sees
        // only fine structure. Without this the face's own low frequencies
        // dominate and every frame looks periodic.
        let smoothed = QualitySignal.boxBlur(luma, width: width, height: height, radius: 2)
        var residual = [Double](repeating: 0, count: luma.count)
        for index in 0..<luma.count {
            residual[index] = luma[index] - smoothed[index]
        }

        var zeroLag = 0.0
        var counted = 0.0
        for index in 0..<min(interior.count, residual.count) where interior[index] {
            zeroLag += residual[index] * residual[index]
            counted += 1
        }
        guard counted > 0, zeroLag > 1e-9 else {
            return Reading(periodicityPeak: 0, peakLag: 0, peakAxis: 0, sampleCount: sampleCount)
        }
        let normaliser = zeroLag / counted

        var bestPeak = 0.0
        var bestLag = 0
        var bestAxis = 0

        for axis in 0...1 {
            // The full curve, including one lag either side of the search
            // range, so every searched lag has two neighbours to be compared
            // against.
            let firstLag = minimumLag - 1
            let lastLag = maximumLag + 1
            var curve = [Double](repeating: -Double.infinity, count: lastLag + 1)

            for lag in firstLag...lastLag {
                var total = 0.0
                var pairs = 0.0
                for y in 0..<height {
                    for x in 0..<width {
                        let index = y * width + x
                        guard interior[index] else { continue }
                        let sx = axis == 0 ? x + lag : x
                        let sy = axis == 1 ? y + lag : y
                        guard sx < width, sy < height else { continue }
                        let other = sy * width + sx
                        guard interior[other] else { continue }
                        total += residual[index] * residual[other]
                        pairs += 1
                    }
                }
                guard pairs > 500 else { continue }
                curve[lag] = (total / pairs) / normaliser
            }

            // Keep only lags that are a genuine local maximum. This is the
            // whole discriminator: a blurred frame's curve decays monotonically
            // and contributes nothing here however high it sits.
            for lag in minimumLag...maximumLag {
                let value = curve[lag]
                guard value.isFinite else { continue }
                let before = curve[lag - 1]
                let after = curve[lag + 1]
                guard before.isFinite, after.isFinite else { continue }
                guard value >= before + prominenceMargin,
                      value >= after + prominenceMargin else { continue }
                if value > bestPeak {
                    bestPeak = value
                    bestLag = lag
                    bestAxis = axis
                }
            }
        }

        return Reading(
            periodicityPeak: bestPeak,
            peakLag: bestLag,
            peakAxis: bestAxis,
            sampleCount: sampleCount
        )
    }

    static func findings(_ reading: Reading) -> [QualityMeasure.Finding] {
        guard reading.sampleCount >= 4000 else { return [] }
        guard reading.periodicityPeak >= QualityThresholds.screenPeriodicityPeak else { return [] }
        return [QualityMeasure.Finding(
            defect: .screenCapture,
            severity: .disqualifying,
            value: reading.periodicityPeak,
            threshold: QualityThresholds.screenPeriodicityPeak,
            metric: "periodicityPeak"
        )]
    }
}
