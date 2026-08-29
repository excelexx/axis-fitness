import CoreGraphics
import UIKit

/// Is this pair of photographs even comparable?
///
/// Ported from `face/comparability.ts` at its final, hard-won shape — read
/// that file's header in full before touching this one, because two earlier
/// approaches were tried and measurably failed:
///
///   1. A brightness cutoff. Measured against a documented four-week acne
///      treatment response as a positive control, a cutoff tight enough to
///      block a real false-verdict pair (14.79 mean-luma apart) also blocked
///      a genuine clinical improvement (14.19 apart). Clearing acne changes
///      global brightness too, so signal and nuisance are entangled in that
///      one statistic.
///   2. Illumination normalisation anchored on clear skin. The false pair
///      survived unchanged (14.79 → 15.66).
///
/// What actually separates them is FRAMING: the false pair had 5x more skin
/// in frame because the second photo was taken from much further away — the
/// lesions genuinely occupied less of the image, so "less acne visible" was
/// true of the photograph and false of the person. True pairs measured 1.02
/// and 1.12; the false pair measured 5.06.
///
/// So this blocks on how much of the frame is skin, not on brightness, and it
/// uses a deliberately TIGHTER skin gate than `PersonFrame`'s — that one is
/// tuned not to miss a face and over-includes pale background as a result,
/// which was measured to collapse the false pair's ratio from 5.06 to 1.06.
enum Comparability {
    /// Above this, a pair is not worth judging at all.
    static let maxFramingRatio = 2.0
    static let maxBrightnessDelta = 30.0
    /// Above this the reading still happens, but the difference is surfaced.
    static let warnFramingRatio = 1.4
    static let warnBrightnessDelta = 18.0
    /// Below this there is no face in frame and a ratio would be meaningless.
    private static let minSkinFraction = 0.02

    struct Result {
        var ok: Bool
        var warning: String?
        var reason: String?
        var framingRatio: Double
        var brightnessDelta: Double
    }

    /// A small raw RGBA raster, downscaled for speed — this is a whole-frame
    /// statistic, so a 160px edge gives the same answer as a full photo for a
    /// fraction of the work.
    private static func raster(from image: UIImage, maxEdge: CGFloat = 160) -> (bytes: [UInt8], width: Int, height: Int)? {
        guard let cgImage = image.cgImage else { return nil }
        let scale = maxEdge / CGFloat(max(cgImage.width, cgImage.height))
        let width = max(1, Int(CGFloat(cgImage.width) * min(1, scale)))
        let height = max(1, Int(CGFloat(cgImage.height) * min(1, scale)))

        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: &bytes, width: width, height: height, bitsPerComponent: 8,
            bytesPerRow: width * 4, space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        return (bytes, width, height)
    }

    private static func skinFraction(_ raster: (bytes: [UInt8], width: Int, height: Int)) -> Double {
        let total = raster.width * raster.height
        guard total > 0 else { return 0 }
        var count = 0
        raster.bytes.withUnsafeBufferPointer { buffer in
            var p = 0
            while p < buffer.count {
                let r = Double(buffer[p]), g = Double(buffer[p + 1]), b = Double(buffer[p + 2])
                let y = 0.299 * r + 0.587 * g + 0.114 * b
                let cb = 128 - 0.168736 * r - 0.331264 * g + 0.5 * b
                let cr = 128 + 0.5 * r - 0.418688 * g - 0.081312 * b
                if y > 50, cb > 77, cb < 127, cr > 133, cr < 173 { count += 1 }
                p += 4
            }
        }
        return Double(count) / Double(total)
    }

    /// Rec.709 luma, matching the web app's shared `luma()` helper — used only
    /// for the (warn-only) brightness delta.
    private static func meanLuma(_ raster: (bytes: [UInt8], width: Int, height: Int)) -> Double {
        let total = raster.width * raster.height
        guard total > 0 else { return 0 }
        var sum = 0.0
        raster.bytes.withUnsafeBufferPointer { buffer in
            var p = 0
            while p < buffer.count {
                let r = Double(buffer[p]), g = Double(buffer[p + 1]), b = Double(buffer[p + 2])
                sum += 0.2126 * r + 0.7152 * g + 0.0722 * b
                p += 4
            }
        }
        return sum / Double(total)
    }

    static func compare(baseline: UIImage, current: UIImage) -> Result {
        guard let a = raster(from: baseline), let b = raster(from: current) else {
            return Result(ok: true, warning: nil, reason: nil, framingRatio: 1, brightnessDelta: 0)
        }
        let skinA = skinFraction(a), skinB = skinFraction(b)
        let brightnessDelta = abs(meanLuma(a) - meanLuma(b))

        let measurable = skinA >= minSkinFraction && skinB >= minSkinFraction
        let framingRatio = measurable ? max(skinA, skinB) / min(skinA, skinB) : 1

        if framingRatio > maxFramingRatio {
            return Result(
                ok: false, warning: nil,
                reason: "This photo was taken from a very different distance to your baseline, so a comparison would not mean much. Try to match the faded outline.",
                framingRatio: framingRatio, brightnessDelta: brightnessDelta
            )
        }
        if framingRatio > warnFramingRatio {
            return Result(
                ok: true,
                warning: "You were a bit closer or further away than your baseline photo.",
                reason: nil, framingRatio: framingRatio, brightnessDelta: brightnessDelta
            )
        }
        if brightnessDelta > warnBrightnessDelta {
            return Result(
                ok: true,
                warning: "The light was different from your baseline, which can look like a change on its own.",
                reason: nil, framingRatio: framingRatio, brightnessDelta: brightnessDelta
            )
        }
        return Result(ok: true, warning: nil, reason: nil, framingRatio: framingRatio, brightnessDelta: brightnessDelta)
    }

    // MARK: - Live framing guidance

    enum FramingHint { case closer, back, good }

    /// The same ratio the gate blocks on, turned around: guidance while the
    /// viewfinder is still open, using the WARN threshold rather than the
    /// block threshold — by the time a capture would be blocked the user has
    /// already drifted a long way.
    static func framingHint(baselineSkin: Double, currentSkin: Double) -> FramingHint? {
        guard baselineSkin >= minSkinFraction, currentSkin >= minSkinFraction else { return nil }
        let ratio = currentSkin / baselineSkin
        if ratio > warnFramingRatio { return .back }
        if ratio < 1 / warnFramingRatio { return .closer }
        return .good
    }

    static func framingHintText(_ hint: FramingHint) -> String {
        switch hint {
        case .closer: return "Move a little closer"
        case .back: return "Move back a little"
        case .good: return "Framing matches — hold it"
        }
    }

    /// Exposed for the live viewfinder overlay, which needs the same
    /// statistic on a raw camera frame every ~500ms rather than through the
    /// full `compare()` pair — same threshold, same downsample, so the live
    /// hint and the eventual gate can never disagree with each other.
    static func liveSkinFraction(of image: UIImage, maxEdge: CGFloat = 160) -> Double {
        guard let r = raster(from: image, maxEdge: maxEdge) else { return 0 }
        return skinFraction(r)
    }
}
