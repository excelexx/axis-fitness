import Foundation

/// Illumination: how evenly the light falls, and whether any of it has an edge.
///
/// Two distinct failures share the word "lighting" and need separating,
/// because one is far worse than the other:
///
/// - **Uneven illumination** is a smooth ramp — a window on one side. It biases
///   every regional comparison but leaves local texture intact, so lines and
///   pores survive it while symmetry does not.
/// - **A hard shadow** has an edge. It is worse, because a luminance step
///   across skin is exactly what a pigment boundary looks like, and the spot
///   and pigmentation detectors have no way to tell them apart.
///
/// The corpus reached the same distinction from the other direction: the 2001
/// wrinkle survey (catalogued `skin.objective-wrinkle-assessment`) records that
/// image-analysis wrinkle scores are exquisitely sensitive to illumination
/// *angle* — which is a statement about direction, not brightness.
enum QualityIllumination {

    struct Reading: Sendable, Equatable {
        /// Range of heavily blurred face luma divided by its mean. Unitless.
        let asymmetry: Double
        /// Difference between mean luma of the left and right half of the face,
        /// signed, in luma units. Positive means the left of the image is
        /// brighter.
        let lateralImbalance: Double
        /// Strongest coherent luminance step found inside the face.
        let hardEdgeStrength: Double
        let sampleCount: Int
    }

    static func measure(
        luma: [Double],
        mask: [Bool],
        width: Int,
        height: Int
    ) -> Reading {
        let interior = QualityFocus.erode(mask, width: width, height: height, radius: 3)
        let sampleCount = QualitySignal.maskedCount(interior)
        guard sampleCount > 0 else {
            return Reading(asymmetry: 0, lateralImbalance: 0, hardEdgeStrength: 0, sampleCount: 0)
        }

        // A heavy blur isolates the illumination field from the skin's own
        // structure. Sigma is a fraction of the face width rather than a fixed
        // pixel count so the measure means the same thing at any face size.
        let sigma = Double(width) / 12.0
        let field = QualitySignal.gaussianBlur(luma, width: width, height: height, sigma: sigma)

        let fieldValues = QualitySignal.masked(field, mask: interior)
        let mean = QualitySignal.mean(fieldValues)
        let sorted = fieldValues.sorted()
        // Percentiles rather than min/max: a single stray pixel should not
        // define the illumination range.
        let low = QualitySignal.percentileOfSorted(sorted, 0.02)
        let high = QualitySignal.percentileOfSorted(sorted, 0.98)
        let asymmetry = mean > 1e-6 ? (high - low) / mean : 0

        // Lateral imbalance uses the face's own centroid rather than the frame
        // centre, so an off-centre but evenly lit face does not read as lit
        // from one side.
        var sumX = 0.0
        var counted = 0.0
        for y in 0..<height {
            for x in 0..<width where interior[y * width + x] {
                sumX += Double(x)
                counted += 1
            }
        }
        let centroidX = counted > 0 ? sumX / counted : Double(width) / 2

        var leftTotal = 0.0, leftCount = 0.0
        var rightTotal = 0.0, rightCount = 0.0
        for y in 0..<height {
            for x in 0..<width where interior[y * width + x] {
                let value = field[y * width + x]
                if Double(x) < centroidX {
                    leftTotal += value; leftCount += 1
                } else {
                    rightTotal += value; rightCount += 1
                }
            }
        }
        let lateralImbalance = (leftCount > 0 && rightCount > 0)
            ? (leftTotal / leftCount) - (rightTotal / rightCount)
            : 0

        return Reading(
            asymmetry: asymmetry,
            lateralImbalance: lateralImbalance,
            hardEdgeStrength: hardEdge(luma: luma, mask: interior, width: width, height: height),
            sampleCount: sampleCount
        )
    }

    /// The strongest broad luminance step inside the face.
    ///
    /// Measured on a *moderately* blurred image, not the raw one. Raw skin is
    /// full of small sharp edges — lash lines, lip borders, individual
    /// blemishes — and the question here is whether a step spans a meaningful
    /// distance, which only survives the blur if it is a real illumination
    /// boundary.
    private static func hardEdge(
        luma: [Double],
        mask: [Bool],
        width: Int,
        height: Int
    ) -> Double {
        let sigma = Double(width) / 90.0
        let smoothed = QualitySignal.gaussianBlur(luma, width: width, height: height, sigma: sigma)
        let (dx, dy) = QualitySignal.gradient(smoothed, width: width, height: height)

        var magnitudes: [Double] = []
        magnitudes.reserveCapacity(mask.count / 4)
        for index in 0..<min(mask.count, dx.count) where mask[index] {
            magnitudes.append(sqrt(dx[index] * dx[index] + dy[index] * dy[index]))
        }
        guard !magnitudes.isEmpty else { return 0 }

        // The 99.5th percentile rather than the maximum: a shadow edge is a
        // *line* of high gradient, so it occupies a real share of pixels, while
        // the maximum is reachable by a single artefact.
        return QualitySignal.percentile(magnitudes, 0.995)
    }

    static func findings(_ reading: Reading) -> [QualityMeasure.Finding] {
        var out: [QualityMeasure.Finding] = []
        guard reading.sampleCount >= 2000 else { return out }

        if reading.asymmetry >= QualityThresholds.illuminationAsymmetryMarginal {
            out.append(QualityMeasure.Finding(
                defect: .unevenIllumination,
                severity: reading.asymmetry
                    >= QualityThresholds.illuminationAsymmetryDisqualifying
                    ? .disqualifying : .marginal,
                value: reading.asymmetry,
                threshold: QualityThresholds.illuminationAsymmetryMarginal,
                metric: "illuminationAsymmetry"
            ))
        }

        if reading.hardEdgeStrength >= QualityThresholds.hardShadowEdgeStrength {
            out.append(QualityMeasure.Finding(
                defect: .hardShadow,
                severity: .disqualifying,
                value: reading.hardEdgeStrength,
                threshold: QualityThresholds.hardShadowEdgeStrength,
                metric: "hardShadowEdgeStrength"
            ))
        }

        return out
    }
}
