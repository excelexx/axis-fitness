import Foundation

/// Small numerical primitives the quality metrics share.
///
/// These duplicate a little of `SkinMorphology` on purpose. That file's
/// operators are tuned for *skin relief* — sigmas near unit/100, absolute
/// contrast floors calibrated against the synthetic fixture — and quietly
/// reusing them here would couple the capture gate to thresholds chosen for a
/// different question. When the wrinkle detector's band-pass is retuned, the
/// focus metric must not silently move with it.
///
/// Everything here is `static` and pure, so each is testable in isolation.
enum QualitySignal {

    // MARK: - Descriptive statistics

    static func mean(_ values: [Double]) -> Double {
        guard !values.isEmpty else { return 0 }
        var total = 0.0
        for value in values { total += value }
        return total / Double(values.count)
    }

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
        sqrt(max(0, variance(values)))
    }

    /// The p-th percentile by linear interpolation, p in 0...1.
    ///
    /// Sorts a copy. Callers measuring a whole 448×448 frame should hoist the
    /// sort out rather than calling this repeatedly.
    static func percentile(_ values: [Double], _ p: Double) -> Double {
        guard !values.isEmpty else { return 0 }
        let sorted = values.sorted()
        return percentileOfSorted(sorted, p)
    }

    static func percentileOfSorted(_ sorted: [Double], _ p: Double) -> Double {
        guard !sorted.isEmpty else { return 0 }
        if sorted.count == 1 { return sorted[0] }
        let clamped = min(max(p, 0), 1)
        let position = clamped * Double(sorted.count - 1)
        let lower = Int(position.rounded(.down))
        let upper = min(lower + 1, sorted.count - 1)
        let fraction = position - Double(lower)
        return sorted[lower] * (1 - fraction) + sorted[upper] * fraction
    }

    static func median(_ values: [Double]) -> Double {
        percentile(values, 0.5)
    }

    /// Median absolute deviation, scaled to be a consistent estimator of sigma
    /// for Gaussian data.
    ///
    /// Used rather than the standard deviation wherever the quantity being
    /// estimated is *noise in the presence of structure* — a face has enormous
    /// legitimate variance, and an SD would read that as noise. The 1.4826
    /// factor is the reciprocal of the standard normal's 0.75 quantile.
    static func medianAbsoluteDeviation(_ values: [Double]) -> Double {
        guard !values.isEmpty else { return 0 }
        let med = median(values)
        var deviations = [Double](repeating: 0, count: values.count)
        for index in 0..<values.count {
            deviations[index] = abs(values[index] - med)
        }
        return 1.4826 * median(deviations)
    }

    // MARK: - Convolution helpers

    /// Separable box blur with a radius, edge-clamped.
    ///
    /// Edge-clamped rather than zero-padded: a zero pad makes the frame border
    /// look like an enormous dark edge, and every gradient metric below would
    /// then measure the padding rather than the image.
    static func boxBlur(
        _ source: [Double],
        width: Int,
        height: Int,
        radius: Int
    ) -> [Double] {
        guard radius > 0, width > 0, height > 0 else { return source }
        var horizontal = [Double](repeating: 0, count: source.count)
        let window = Double(radius * 2 + 1)

        for y in 0..<height {
            let row = y * width
            var total = 0.0
            for offset in -radius...radius {
                let sx = min(max(offset, 0), width - 1)
                total += source[row + sx]
            }
            horizontal[row] = total / window

            for x in 1..<width {
                let outgoingX = min(max(x - radius - 1, 0), width - 1)
                let incomingX = min(max(x + radius, 0), width - 1)
                total -= source[row + outgoingX]
                total += source[row + incomingX]
                horizontal[row + x] = total / window
            }
        }

        var output = [Double](repeating: 0, count: source.count)
        for x in 0..<width {
            var total = 0.0
            for offset in -radius...radius {
                let sy = min(max(offset, 0), height - 1)
                total += horizontal[sy * width + x]
            }
            output[x] = total / window

            for y in 1..<height {
                let outgoingY = min(max(y - radius - 1, 0), height - 1)
                let incomingY = min(max(y + radius, 0), height - 1)
                total -= horizontal[outgoingY * width + x]
                total += horizontal[incomingY * width + x]
                output[y * width + x] = total / window
            }
        }
        return output
    }

    /// Approximate Gaussian blur by three successive box blurs.
    ///
    /// Three passes is the usual point of diminishing returns — the result is
    /// within a couple of percent of a true Gaussian and costs a small constant
    /// per pixel rather than a kernel width.
    static func gaussianBlur(
        _ source: [Double],
        width: Int,
        height: Int,
        sigma: Double
    ) -> [Double] {
        guard sigma > 0 else { return source }
        let radius = max(1, Int((sigma * 1.5).rounded()))
        var output = source
        for _ in 0..<3 {
            output = boxBlur(output, width: width, height: height, radius: radius)
        }
        return output
    }

    /// The 4-neighbour discrete Laplacian, edge-clamped.
    ///
    /// This is the operator behind the classic focus measure. It is a
    /// second-derivative filter, so it responds to *change in gradient* rather
    /// than gradient — which is what separates an in-focus edge from a smooth
    /// ramp of the same total contrast.
    static func laplacian(
        _ source: [Double],
        width: Int,
        height: Int
    ) -> [Double] {
        var output = [Double](repeating: 0, count: source.count)
        guard width > 2, height > 2 else { return output }
        for y in 0..<height {
            let up = min(max(y - 1, 0), height - 1) * width
            let mid = y * width
            let down = min(max(y + 1, 0), height - 1) * width
            for x in 0..<width {
                let left = min(max(x - 1, 0), width - 1)
                let right = min(max(x + 1, 0), width - 1)
                output[mid + x] = source[up + x]
                    + source[down + x]
                    + source[mid + left]
                    + source[mid + right]
                    - 4 * source[mid + x]
            }
        }
        return output
    }

    /// Central-difference gradient. Returns (dx, dy), edge-clamped.
    static func gradient(
        _ source: [Double],
        width: Int,
        height: Int
    ) -> (dx: [Double], dy: [Double]) {
        var dx = [Double](repeating: 0, count: source.count)
        var dy = [Double](repeating: 0, count: source.count)
        guard width > 2, height > 2 else { return (dx, dy) }
        for y in 0..<height {
            let up = min(max(y - 1, 0), height - 1) * width
            let mid = y * width
            let down = min(max(y + 1, 0), height - 1) * width
            for x in 0..<width {
                let left = min(max(x - 1, 0), width - 1)
                let right = min(max(x + 1, 0), width - 1)
                dx[mid + x] = (source[mid + right] - source[mid + left]) * 0.5
                dy[mid + x] = (source[down + x] - source[up + x]) * 0.5
            }
        }
        return (dx, dy)
    }

    // MARK: - Masked reductions

    /// Values of `source` where `mask` is true.
    ///
    /// Every metric in this module runs over the face, not the frame. A
    /// beautifully exposed background behind an underexposed face would
    /// otherwise pass a whole-frame exposure check, which is the single most
    /// common way a naive quality gate is useless.
    static func masked(_ source: [Double], mask: [Bool]) -> [Double] {
        var output: [Double] = []
        output.reserveCapacity(source.count / 4)
        for index in 0..<min(source.count, mask.count) where mask[index] {
            output.append(source[index])
        }
        return output
    }

    static func maskedCount(_ mask: [Bool]) -> Int {
        var total = 0
        for value in mask where value { total += 1 }
        return total
    }

    /// Fraction of masked pixels at or above `level`.
    static func fractionAtOrAbove(
        _ source: [Double],
        mask: [Bool],
        level: Double
    ) -> Double {
        var hits = 0
        var total = 0
        for index in 0..<min(source.count, mask.count) where mask[index] {
            total += 1
            if source[index] >= level { hits += 1 }
        }
        guard total > 0 else { return 0 }
        return Double(hits) / Double(total)
    }

    /// Fraction of masked pixels at or below `level`.
    static func fractionAtOrBelow(
        _ source: [Double],
        mask: [Bool],
        level: Double
    ) -> Double {
        var hits = 0
        var total = 0
        for index in 0..<min(source.count, mask.count) where mask[index] {
            total += 1
            if source[index] <= level { hits += 1 }
        }
        guard total > 0 else { return 0 }
        return Double(hits) / Double(total)
    }

    // MARK: - Shape

    /// Clamp to 0...1.
    static func clamp01(_ value: Double) -> Double {
        min(max(value, 0), 1)
    }

    /// Map `value` onto 0...1 across `low`...`high`, clamped.
    ///
    /// Returns 0 at or below `low` and 1 at or above `high`. If the interval is
    /// degenerate the result is a step at `low`, which is the correct
    /// degenerate behaviour and avoids a divide by zero.
    static func ramp(_ value: Double, low: Double, high: Double) -> Double {
        guard high > low else { return value >= low ? 1 : 0 }
        return clamp01((value - low) / (high - low))
    }
}
