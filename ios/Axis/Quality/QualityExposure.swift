import Foundation

/// Exposure: clipping, dynamic range, and where the face sits in the sensor's
/// response.
///
/// Everything here is measured **per channel over face pixels only**. Both
/// halves of that matter.
///
/// Per channel, because clipping is a channel-wise event and a luma average
/// hides it: a face lit by a warm bulb can have red fully saturated while luma
/// still reads a comfortable 180. That frame's red channel carries no
/// information, so the erythema index — a log-ratio that has red in the
/// numerator — is not merely noisy, it is a constant.
///
/// Over face pixels only, because a whole-frame histogram is dominated by
/// whatever is behind the person. A bright window behind a backlit face
/// produces a histogram that looks well spread and a face that is unmeasurable.
enum QualityExposure {

    struct Reading: Sendable, Equatable {
        /// Fraction of face pixels at 255 in at least one channel.
        let highlightClipFraction: Double
        /// Fraction at 0 in at least one channel.
        let shadowClipFraction: Double
        /// Per-channel clipping at the top, in R, G, B order.
        let perChannelHighlightClip: [Double]
        /// Per-channel clipping at the bottom.
        let perChannelShadowClip: [Double]
        /// 95th minus 5th percentile of face luma.
        let dynamicRange: Double
        /// Mean face luma.
        let meanLuma: Double
        let sampleCount: Int
    }

    static func measure(
        raster: SkinRaster,
        mask: [Bool]
    ) -> Reading {
        let luma = raster.luma()
        let count = min(raster.count, mask.count)

        var highlightAny = 0
        var shadowAny = 0
        var perHigh = [0, 0, 0]
        var perLow = [0, 0, 0]
        var total = 0
        var lumaValues: [Double] = []
        lumaValues.reserveCapacity(count / 3)

        raster.pixels.withUnsafeBufferPointer { buffer in
            for index in 0..<count where mask[index] {
                total += 1
                let p = index * 4
                let r = buffer[p]
                let g = buffer[p + 1]
                let b = buffer[p + 2]

                if r == 255 { perHigh[0] += 1 }
                if g == 255 { perHigh[1] += 1 }
                if b == 255 { perHigh[2] += 1 }
                if r == 0 { perLow[0] += 1 }
                if g == 0 { perLow[1] += 1 }
                if b == 0 { perLow[2] += 1 }

                if r == 255 || g == 255 || b == 255 { highlightAny += 1 }
                if r == 0 || g == 0 || b == 0 { shadowAny += 1 }

                lumaValues.append(luma[index])
            }
        }

        guard total > 0 else {
            return Reading(
                highlightClipFraction: 0,
                shadowClipFraction: 0,
                perChannelHighlightClip: [0, 0, 0],
                perChannelShadowClip: [0, 0, 0],
                dynamicRange: 0,
                meanLuma: 0,
                sampleCount: 0
            )
        }

        let denominator = Double(total)
        let sorted = lumaValues.sorted()
        let p05 = QualitySignal.percentileOfSorted(sorted, 0.05)
        let p95 = QualitySignal.percentileOfSorted(sorted, 0.95)

        return Reading(
            highlightClipFraction: Double(highlightAny) / denominator,
            shadowClipFraction: Double(shadowAny) / denominator,
            perChannelHighlightClip: perHigh.map { Double($0) / denominator },
            perChannelShadowClip: perLow.map { Double($0) / denominator },
            dynamicRange: p95 - p05,
            meanLuma: QualitySignal.mean(lumaValues),
            sampleCount: total
        )
    }

    static func findings(_ reading: Reading) -> [QualityMeasure.Finding] {
        var out: [QualityMeasure.Finding] = []
        guard reading.sampleCount >= 2000 else { return out }

        if reading.highlightClipFraction >= QualityThresholds.highlightClipFractionMarginal {
            out.append(QualityMeasure.Finding(
                defect: .highlightClipped,
                severity: reading.highlightClipFraction
                    >= QualityThresholds.highlightClipFractionDisqualifying
                    ? .disqualifying : .marginal,
                value: reading.highlightClipFraction,
                threshold: QualityThresholds.highlightClipFractionMarginal,
                metric: "highlightClipFraction"
            ))
        }

        if reading.shadowClipFraction >= QualityThresholds.shadowClipFractionMarginal {
            out.append(QualityMeasure.Finding(
                defect: .shadowClipped,
                severity: reading.shadowClipFraction
                    >= QualityThresholds.shadowClipFractionDisqualifying
                    ? .disqualifying : .marginal,
                value: reading.shadowClipFraction,
                threshold: QualityThresholds.shadowClipFractionMarginal,
                metric: "shadowClipFraction"
            ))
        }

        // Mean luma outside the working band is reported as a clipping defect
        // in the direction it errs, because that is the remedy the person needs
        // even when literal clipping has not started yet.
        if reading.meanLuma < QualityThresholds.meanLumaFloor {
            out.append(QualityMeasure.Finding(
                defect: .shadowClipped,
                severity: reading.meanLuma < QualityThresholds.meanLumaHardFloor
                    ? .disqualifying : .marginal,
                value: reading.meanLuma,
                threshold: QualityThresholds.meanLumaFloor,
                metric: "meanFaceLuma"
            ))
        } else if reading.meanLuma > QualityThresholds.meanLumaCeiling {
            out.append(QualityMeasure.Finding(
                defect: .highlightClipped,
                severity: reading.meanLuma > QualityThresholds.meanLumaHardCeiling
                    ? .disqualifying : .marginal,
                value: reading.meanLuma,
                threshold: QualityThresholds.meanLumaCeiling,
                metric: "meanFaceLuma"
            ))
        }

        if reading.dynamicRange < QualityThresholds.dynamicRangeFloor {
            out.append(QualityMeasure.Finding(
                defect: .flatDynamicRange,
                severity: .marginal,
                value: reading.dynamicRange,
                threshold: QualityThresholds.dynamicRangeFloor,
                metric: "faceDynamicRange"
            ))
        }

        return out
    }

    /// The channel that clipped worst at the top, if any did.
    ///
    /// Exposed because which channel clipped decides which measurand dies:
    /// red clipping kills erythema, all three clipping kills sebum.
    static func worstHighlightChannel(_ reading: Reading) -> Int? {
        guard let maximum = reading.perChannelHighlightClip.max(),
              maximum >= QualityThresholds.highlightClipFractionMarginal else { return nil }
        return reading.perChannelHighlightClip.firstIndex(of: maximum)
    }
}
