import Foundation
import CoreGraphics

/// Runs every metric over one frame and assembles the report.
///
/// The entry point for the module. Everything below it is pure arithmetic on a
/// byte buffer, so this whole file runs in a unit test with no camera, no photo
/// library and no simulator — the same split that makes `Skin/` testable.
enum QualityAssessor {

    /// Assess a frame.
    ///
    /// - Parameters:
    ///   - raster: the frame, ideally already at `SkinRaster.workingEdge`.
    ///   - faceMask: true for pixels belonging to the face. When nil, the
    ///     framing metrics still run but every pixel metric is skipped —
    ///     because a metric over the whole frame measures the room.
    ///   - framing: geometry from the detector, or nil if none was run.
    ///   - now: injected so reports are deterministic under test.
    static func assess(
        raster: SkinRaster,
        faceMask: [Bool]?,
        framing: QualityFraming.Input?,
        now: Date = Date()
    ) -> QualityReport {
        var findings: [QualityMeasure.Finding] = []
        var statistics: [String: Double] = [:]

        // Framing first: if there is no face, nothing else is worth computing
        // and reporting focus statistics for a photograph of a wall would be
        // actively misleading in the stored record.
        if let framing {
            let reading = QualityFraming.measure(framing)
            findings += QualityFraming.findings(reading)
            statistics["faceWidthFraction"] = reading.widthFraction
            statistics["faceEdgeMargin"] = reading.edgeMargin
            statistics["yawDegrees"] = reading.yawDegrees
            statistics["rollDegrees"] = reading.rollDegrees
            statistics["faceCount"] = Double(reading.faceCount)

            if reading.faceCount == 0 {
                return QualityReport(
                    findings: findings,
                    statistics: statistics,
                    workingEdge: raster.width,
                    assessedAt: now
                )
            }
        }

        guard let faceMask, QualitySignal.maskedCount(faceMask) > 0 else {
            return QualityReport(
                findings: findings,
                statistics: statistics,
                workingEdge: raster.width,
                assessedAt: now
            )
        }

        let luma = raster.luma()
        let width = raster.width
        let height = raster.height

        // Exposure runs first. Focus has preconditions that depend on it — see
        // QualityValidity — and evaluating focus before knowing whether there
        // is any contrast to focus-measure is how a dark frame gets reported as
        // a shaky one.
        let exposure = QualityExposure.measure(raster: raster, mask: faceMask)
        findings += QualityExposure.findings(exposure)
        statistics["highlightClipFraction"] = exposure.highlightClipFraction
        statistics["shadowClipFraction"] = exposure.shadowClipFraction
        statistics["faceDynamicRange"] = exposure.dynamicRange
        statistics["meanFaceLuma"] = exposure.meanLuma
        statistics["highlightClipR"] = exposure.perChannelHighlightClip[0]
        statistics["highlightClipG"] = exposure.perChannelHighlightClip[1]
        statistics["highlightClipB"] = exposure.perChannelHighlightClip[2]

        let focus = QualityFocus.measure(luma: luma, mask: faceMask, width: width, height: height)
        // The statistics are always recorded — a stored reading is worth having
        // even when it is not actionable, because re-thresholding later needs
        // the raw numbers. Only the *findings* are suppressed.
        statistics["laplacianVariance"] = focus.laplacianVariance
        statistics["tenengrad"] = focus.tenengrad
        statistics["gradientAnisotropy"] = focus.anisotropy
        statistics["dominantAxis"] = focus.dominantAxis

        let focusMeasurable = QualityValidity.focusIsMeasurable(
            dynamicRange: exposure.dynamicRange,
            meanLuma: exposure.meanLuma,
            shadowClipFraction: exposure.shadowClipFraction
        )
        statistics["focusMeasurable"] = focusMeasurable ? 1 : 0
        if focusMeasurable {
            findings += QualityFocus.findings(focus)
        }

        let illumination = QualityIllumination.measure(
            luma: luma, mask: faceMask, width: width, height: height)
        findings += QualityIllumination.findings(illumination)
        statistics["illuminationAsymmetry"] = illumination.asymmetry
        statistics["lateralImbalance"] = illumination.lateralImbalance
        statistics["hardShadowEdgeStrength"] = illumination.hardEdgeStrength

        let cast = QualityColourCast.measure(raster: raster, mask: faceMask)
        findings += QualityColourCast.findings(cast)
        statistics["skinLocusDistance"] = cast.castDistance
        statistics["chromaticityR"] = cast.meanR
        statistics["chromaticityG"] = cast.meanG

        let noise = QualityNoise.measure(
            luma: luma, mask: faceMask, width: width, height: height)
        findings += QualityNoise.findings(noise)
        statistics["noiseSigma"] = noise.sigma
        statistics["flatFraction"] = noise.flatFraction

        // The screen detector is the most expensive metric here — two axes by
        // twenty-four lags over the face — and the rarest to fire.
        //
        // It was originally skipped whenever the frame was already
        // disqualified, on the reasoning that its verdict could not change the
        // outcome. The fixture showed why that is wrong: a photographed display
        // has a hard grid, the noise estimator reads that grid as 8.1 sigma of
        // noise, and the frame is disqualified as `noisy` before the screen
        // detector ever runs. The person is then told "it's quite dark here" —
        // advice that is both false and unfollowable — about a screenshot.
        //
        // The verdict does not change *whether* the frame is rejected, but it
        // changes *what the person is told*, and that is the whole point of
        // reporting defects rather than a score. It now runs whenever it is
        // measurable at all.
        let screenMeasurable = QualityValidity.screenIsMeasurable(
            laplacianVariance: focus.laplacianVariance,
            dynamicRange: exposure.dynamicRange
        )
        if screenMeasurable {
            let screen = QualityScreenDetector.measure(
                luma: luma, mask: faceMask, width: width, height: height)
            findings += QualityScreenDetector.findings(screen)
            statistics["periodicityPeak"] = screen.periodicityPeak
            statistics["periodicityLag"] = Double(screen.peakLag)
        }

        return QualityReport(
            findings: findings,
            statistics: statistics,
            workingEdge: width,
            assessedAt: now
        )
    }

    /// Convert a `SkinGeometry`'s byte mask to the `[Bool]` this module uses.
    ///
    /// `Skin/` stores masks as `[UInt8]` because they double as weights in
    /// places. Nothing here needs a weight, and a `[Bool]` makes the intent
    /// explicit at every call site.
    static func mask(from bytes: [UInt8], threshold: UInt8 = 128) -> [Bool] {
        bytes.map { $0 >= threshold }
    }
}
