import Foundation

/// How coloured the illuminant is, measured as distance from the skin locus.
///
/// ## Why not just white-balance harder
///
/// The tempting answer to a colour cast is a stronger correction. The corpus
/// argues against it, and the citation is in the catalogue: Gijsenij et al.
/// 2011 (`skin.color-constancy-survey`) surveys computational colour constancy
/// and concludes that **no single algorithm wins across datasets**. A stronger
/// correction is therefore not uniformly better — it is better on some scenes
/// and worse on others, and which is which cannot be known from inside one
/// frame.
///
/// `SkinColor` already applies a skin-locus cast correction, which works
/// because skin under ordinary illuminants occupies a narrow, well-characterised
/// region of chromaticity space. That is a strong prior and it is doing real
/// work. This file's job is to notice when the prior is being asked for more
/// than it can give, and to decline the frame instead of correcting harder.
///
/// ## The measure
///
/// Chromaticity in normalised r-g space (`r/(r+g+b)`, `g/(r+g+b)`), which
/// divides out intensity and leaves colour. The skin locus is approximated as a
/// disc; the reading is the distance from the face's mean chromaticity to that
/// disc, zero inside it.
enum QualityColourCast {

    /// Centre of the skin-locus approximation in normalised r-g.
    ///
    /// PROVENANCE: this is a *coarse* stand-in for the published skin locus,
    /// which is a curved band rather than a disc, and it was fitted to the
    /// synthetic corpus rather than to photographs. It is adequate for
    /// detecting a strong cast — which is a large effect — and is not adequate
    /// for correcting one. `SkinColor` does the correcting.
    static let locusCentre = (r: 0.4085, g: 0.3195)

    /// Radius inside which no cast is reported.
    static let locusRadius = 0.0385

    struct Reading: Sendable, Equatable {
        /// Mean normalised r of face pixels.
        let meanR: Double
        /// Mean normalised g.
        let meanG: Double
        /// Distance beyond the locus disc. Zero when inside.
        let castDistance: Double
        /// Direction of the cast in radians, for a human-readable hint.
        let castAngle: Double
        let sampleCount: Int

        /// A rough name for the cast direction, for diagnostics only.
        var castDescription: String {
            guard castDistance > 0 else { return "neutral" }
            let degrees = castAngle * 180 / Double.pi
            switch degrees {
            case -22.5..<22.5:   return "red"
            case 22.5..<67.5:    return "yellow"
            case 67.5..<112.5:   return "green"
            case 112.5..<157.5:  return "cyan"
            case -67.5 ..< -22.5: return "magenta"
            case -112.5 ..< -67.5: return "blue"
            default:             return "blue-magenta"
            }
        }
    }

    static func measure(raster: SkinRaster, mask: [Bool]) -> Reading {
        var totalR = 0.0
        var totalG = 0.0
        var counted = 0
        let limit = min(raster.count, mask.count)

        raster.pixels.withUnsafeBufferPointer { buffer in
            for index in 0..<limit where mask[index] {
                let p = index * 4
                let r = Double(buffer[p])
                let g = Double(buffer[p + 1])
                let b = Double(buffer[p + 2])
                let sum = r + g + b
                // Near-black pixels have meaningless chromaticity — the
                // division amplifies quantisation into a random hue. Excluded
                // rather than clamped, because clamping would pull the mean
                // toward grey and mask a real cast.
                guard sum > 30 else { continue }
                totalR += r / sum
                totalG += g / sum
                counted += 1
            }
        }

        guard counted > 0 else {
            return Reading(meanR: 0, meanG: 0, castDistance: 0, castAngle: 0, sampleCount: 0)
        }

        let meanR = totalR / Double(counted)
        let meanG = totalG / Double(counted)
        let dr = meanR - locusCentre.r
        let dg = meanG - locusCentre.g
        let distance = sqrt(dr * dr + dg * dg)

        return Reading(
            meanR: meanR,
            meanG: meanG,
            castDistance: max(0, distance - locusRadius),
            castAngle: atan2(dg, dr),
            sampleCount: counted
        )
    }

    static func findings(_ reading: Reading) -> [QualityMeasure.Finding] {
        guard reading.sampleCount >= 2000 else { return [] }
        guard reading.castDistance >= QualityThresholds.colourCastMarginal else { return [] }
        return [QualityMeasure.Finding(
            defect: .strongColourCast,
            severity: reading.castDistance >= QualityThresholds.colourCastDisqualifying
                ? .disqualifying : .marginal,
            value: reading.castDistance,
            threshold: QualityThresholds.colourCastMarginal,
            metric: "skinLocusDistance"
        )]
    }
}
