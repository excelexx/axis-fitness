import Foundation

/// Which metrics are valid to *read* on a given frame.
///
/// ## The problem this solves
///
/// Not every metric is meaningful on every frame, and a metric asked a question
/// it cannot answer does not return an error — it returns a number. The fixture
/// dump made this concrete:
///
/// | frame | laplacianVariance | tenengrad |
/// | --- | ---: | ---: |
/// | clean | 29.2 | 6.74 |
/// | crushed shadows | 3.2 | 0.57 |
/// | flat lighting | 1.1 | 0.14 |
/// | defocused (sigma 3) | 0.99 | 0.69 |
///
/// A frame with crushed shadows or ring-light-flat illumination scores as low
/// on both focus measures as a genuinely out-of-focus one. It is not out of
/// focus. There is simply **no contrast left for a focus metric to work on** —
/// focus is measured from the sharpness of edges, and those frames have no
/// edges regardless of what the lens was doing.
///
/// Reporting that as `defocused` is wrong in the way that matters most: the
/// remedy attached to it is *"hold still and let the camera focus"*, and the
/// person will do exactly that, take an identically dark frame, and be told the
/// same thing again. A gate that sends someone into a loop it cannot get them
/// out of is worse than no gate.
///
/// ## The rule
///
/// A metric has **preconditions**. When they fail, the metric is not reported
/// as passing and it is not reported as failing — it is not reported at all,
/// and whatever broke the precondition is reported instead. That defect always
/// exists, because the precondition failure *is* a defect: the frame is too
/// dark, or too flat, or has no face.
///
/// This is the same distinction `QualityReport.unassessed` draws and the same
/// one the `SkinSigns` confidence fix turned on — coverage is *whether* there
/// was a measurement, and it must gate rather than average.
enum QualityValidity {

    /// Preconditions that must hold before a focus reading means anything.
    ///
    /// - Parameters:
    ///   - dynamicRange: 5th-to-95th percentile luma spread over the face.
    ///   - meanLuma: mean face luma.
    ///   - shadowClipFraction: fraction of face pixels at 0.
    static func focusIsMeasurable(
        dynamicRange: Double,
        meanLuma: Double,
        shadowClipFraction: Double
    ) -> Bool {
        // Below the dynamic-range floor there is no edge contrast to measure
        // sharpness from. This is the flat-lighting case.
        guard dynamicRange >= QualityThresholds.dynamicRangeFloor else { return false }
        // Below the luma floor the signal sits in the part of the sensor
        // response where quantisation dominates. This is the crushed-shadow
        // case, and it is also why the floor is shared with the exposure
        // metric rather than given its own constant — they are the same claim.
        guard meanLuma >= QualityThresholds.meanLumaFloor else { return false }
        // Heavy shadow clipping removes edges outright.
        guard shadowClipFraction < QualityThresholds.shadowClipFractionDisqualifying else {
            return false
        }
        return true
    }

    /// Preconditions for the screen detector.
    ///
    /// Its residual autocorrelation needs high-frequency energy to correlate.
    /// On a blurred or flat frame there is none, and the prominence gate in
    /// `QualityScreenDetector` already rejects the monotonic curves that
    /// result — but running it at all is wasted work on a frame that is
    /// disqualified anyway, and the assessor skips it for that reason.
    static func screenIsMeasurable(
        laplacianVariance: Double,
        dynamicRange: Double
    ) -> Bool {
        laplacianVariance >= QualityThresholds.laplacianVarianceHardFloor
            && dynamicRange >= QualityThresholds.dynamicRangeFloor
    }

    /// Preconditions for the noise estimator.
    ///
    /// It needs flat regions to estimate from, and `QualityNoise` already
    /// returns a zero sample count when it cannot find enough. This exists so
    /// callers can ask the question before paying for the measurement.
    static func noiseIsMeasurable(faceSampleCount: Int) -> Bool {
        faceSampleCount >= 2000
    }
}
