import CoreGraphics
import Foundation

/// Colour science for skin.
///
/// `Comparability` already works in RGB and mean luma, which is enough to ask
/// whether two photographs are comparable and not enough to say anything about
/// tone, pigment or vascularity. Those need a perceptually uniform space and
/// the two optical-density indices dermatology photography actually uses:
///
///   ITA°            individual typology angle, from CIE L* and b*. The
///                   standard way to place a skin tone on the very-light..dark
///                   scale from a photograph, and the reason this can adapt its
///                   thresholds to the person rather than assuming pale skin.
///   melanin index   log inverse reflectance in red. Melanin absorbs broadly,
///                   so the red channel's optical density tracks it.
///   erythema index  green density minus a fixed share of red density, which
///                   cancels melanin and leaves haemoglobin. This is what makes
///                   redness measurable on deeply pigmented skin, where a plain
///                   "red minus green" reads every face as inflamed.
///
/// All of it is arithmetic on pixels. Without a calibration target the absolute
/// values are indices rather than reflectance, and everything downstream treats
/// them that way — the same position `BodyAnalysisEngine` takes about its own
/// 2D candidates.
enum SkinColor {

    // MARK: - Transfer

    /// sRGB 0..255 to linear-light 0..1, with the real piecewise curve.
    ///
    /// The piecewise form matters near black, where it and a pure 2.4 power law
    /// disagree by a factor of two — and that is exactly the range where
    /// averaging in gamma space biases a measurement towards the lighter pixels.
    static func linear(fromEncoded channel: Double) -> Double {
        let c = min(1, max(0, channel / 255))
        return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
    }

    static func encoded(fromLinear linear: Double) -> Double {
        let c = min(1, max(0, linear))
        let value = c <= 0.0031308 ? c * 12.92 : 1.055 * pow(c, 1 / 2.4) - 0.055
        return value * 255
    }

    // MARK: - CIE Lab

    struct RGB: Equatable {
        var r: Double
        var g: Double
        var b: Double
    }

    struct Lab: Equatable {
        var l: Double
        var a: Double
        var b: Double
    }

    /// D65, the sRGB reference white.
    private static let whiteX = 0.95047
    private static let whiteY = 1.0
    private static let whiteZ = 1.08883

    static func lab(from rgb: RGB) -> Lab {
        let r = linear(fromEncoded: rgb.r)
        let g = linear(fromEncoded: rgb.g)
        let b = linear(fromEncoded: rgb.b)

        let x = (0.4124564 * r + 0.3575761 * g + 0.1804375 * b) / whiteX
        let y = (0.2126729 * r + 0.7151522 * g + 0.0721750 * b) / whiteY
        let z = (0.0193339 * r + 0.1191920 * g + 0.9503041 * b) / whiteZ

        let fx = labF(x)
        let fy = labF(y)
        let fz = labF(z)

        return Lab(l: 116 * fy - 16, a: 500 * (fx - fy), b: 200 * (fy - fz))
    }

    private static let epsilon = 216.0 / 24389.0
    private static let kappa = 24389.0 / 27.0

    private static func labF(_ t: Double) -> Double {
        t > epsilon ? cbrt(t) : (kappa * t + 16) / 116
    }

    /// CIE76. Coarse next to CIEDE2000, and adequate for a trend.
    static func deltaE(_ lhs: Lab, _ rhs: Lab) -> Double {
        let dl = lhs.l - rhs.l
        let da = lhs.a - rhs.a
        let db = lhs.b - rhs.b
        return (dl * dl + da * da + db * db).squareRoot()
    }

    // MARK: - Tone

    /// Individual typology angle, in degrees. Higher is lighter: above 55° is
    /// very light, below −30° is dark. Chardon's classification, used here to
    /// pick tone-appropriate thresholds rather than to label the person.
    static func individualTypologyAngle(_ lab: Lab) -> Double {
        guard lab.b != 0 else { return lab.l >= 50 ? 90 : -90 }
        return atan((lab.l - 50) / lab.b) * 180 / .pi
    }

    enum ToneClass: String {
        case veryLight = "very light"
        case light
        case intermediate
        case tan
        case brown
        case dark
    }

    static func toneClass(ita: Double) -> ToneClass {
        if ita > 55 { return .veryLight }
        if ita > 41 { return .light }
        if ita > 28 { return .intermediate }
        if ita > 10 { return .tan }
        if ita > -30 { return .brown }
        return .dark
    }

    /// Where a tone sits on 0..1, darkest to lightest. Thresholds that should
    /// scale with pigment multiply through this rather than being tuned on one
    /// complexion.
    static func tonePosition(ita: Double) -> Double {
        clamp01((ita + 50) / 120)
    }

    // MARK: - Optical density

    /// Melanin index: optical density of the red channel. Red light is absorbed
    /// by melanin and largely ignored by haemoglobin, which is what separates
    /// the two.
    static func melaninIndex(_ rgb: RGB) -> Double {
        100 * log10(1 / reflectance(rgb.r))
    }

    /// Erythema index (Dawson). The 1.335 coefficient is what cancels the
    /// melanin carried in the green channel — without it, redness and pigment
    /// are hopelessly confounded, and every deeply pigmented face reads as
    /// inflamed.
    static func erythemaIndex(_ rgb: RGB) -> Double {
        100 * (log10(1 / reflectance(rgb.g)) - 1.335 * log10(1 / reflectance(rgb.r)))
    }

    /// Guards the log: a pixel at zero is a clipped shadow, not infinite density.
    private static func reflectance(_ channel: Double) -> Double {
        min(1, max(0.004, channel / 255))
    }

    // MARK: - Illuminant

    /// Centre of the skin locus in normalised rgb, and how far off it counts as
    /// a cast.
    ///
    /// Skin chromaticity is remarkably consistent across every tone — it is why
    /// the fixed chrominance gate in `Comparability` finds faces at all.
    /// Melanin changes how much light comes back, not much its ratio. So a face
    /// sitting off this band is evidence about the light rather than about the
    /// person, which is exactly what a cast measure should capture.
    private static let skinLocusR = 0.415
    private static let skinLocusG = 0.327
    private static let castScale = 0.055

    /// How far the measured skin sits from the skin locus, 0..1.
    ///
    /// This replaces a grey-world estimate, which reports a heavy cast on every
    /// correctly exposed photograph of a face for the simple reason that skin
    /// is not grey.
    static func castDeviation(mean: RGB) -> Double {
        let total = mean.r + mean.g + mean.b
        guard total > 0 else { return 0 }
        let r = mean.r / total
        let g = mean.g / total
        return clamp01(hypot(r - skinLocusR, g - skinLocusG) / castScale)
    }

    // MARK: - Statistics over a region

    struct Stats: Equatable {
        var pixels: Int
        var mean: RGB
        var lab: Lab
        var ita: Double
        var tone: ToneClass
        var melanin: Double
        var erythema: Double
        /// Spread of L* across the region — the raw material of "evenness".
        var lightnessSpread: Double
        /// Spread of the erythema index — patchy redness rather than a flush.
        var erythemaSpread: Double

        static let empty = Stats(
            pixels: 0,
            mean: RGB(r: 0, g: 0, b: 0),
            lab: Lab(l: 0, a: 0, b: 0),
            ita: 0,
            tone: .intermediate,
            melanin: 0,
            erythema: 0,
            lightnessSpread: 0,
            erythemaSpread: 0
        )
    }

    /// Colour summary over a mask.
    ///
    /// Means are taken in linear light and converted once, because averaging
    /// gamma-encoded values biases every result towards the lighter pixels.
    static func stats(of raster: SkinRaster, mask: [UInt8]) -> Stats {
        var linearR = 0.0
        var linearG = 0.0
        var linearB = 0.0
        var count = 0

        var lightness: [Double] = []
        var erythema: [Double] = []
        lightness.reserveCapacity(mask.count / 4)
        erythema.reserveCapacity(mask.count / 4)

        raster.pixels.withUnsafeBufferPointer { buffer in
            for index in 0..<mask.count where mask[index] == 1 {
                let p = index * 4
                let rgb = RGB(
                    r: Double(buffer[p]),
                    g: Double(buffer[p + 1]),
                    b: Double(buffer[p + 2])
                )
                linearR += linear(fromEncoded: rgb.r)
                linearG += linear(fromEncoded: rgb.g)
                linearB += linear(fromEncoded: rgb.b)
                count += 1
                lightness.append(lab(from: rgb).l)
                erythema.append(erythemaIndex(rgb))
            }
        }

        guard count > 0 else { return .empty }

        let mean = RGB(
            r: encoded(fromLinear: linearR / Double(count)),
            g: encoded(fromLinear: linearG / Double(count)),
            b: encoded(fromLinear: linearB / Double(count))
        )
        let meanLab = lab(from: mean)
        let ita = individualTypologyAngle(meanLab)

        return Stats(
            pixels: count,
            mean: mean,
            lab: meanLab,
            ita: ita,
            tone: toneClass(ita: ita),
            melanin: melaninIndex(mean),
            erythema: erythemaIndex(mean),
            lightnessSpread: standardDeviation(lightness),
            erythemaSpread: standardDeviation(erythema)
        )
    }

    private static func standardDeviation(_ values: [Double]) -> Double {
        guard !values.isEmpty else { return 0 }
        let mean = values.reduce(0, +) / Double(values.count)
        let variance = values.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(values.count)
        return variance.squareRoot()
    }
}

func clamp01(_ value: Double) -> Double {
    min(1, max(0, value))
}

func clamp(_ value: Double, _ lower: Double, _ upper: Double) -> Double {
    min(upper, max(lower, value))
}
