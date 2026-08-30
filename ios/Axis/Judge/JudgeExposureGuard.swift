import CoreGraphics
import Foundation
import UIKit

/// Refuses a pair whose exposure differs enough to be read as change.
///
/// **Built from a measurement, not a hunch.**
/// `brownfield/benchmarks/results/2026-08-30-judge-trials.md` ran four
/// acquisition confounds past the default model across five subjects each.
/// Exposure was the only one that failed: one of five brightened pairs drew a
/// confident `improved` when nothing about the subject had changed. Distance,
/// pose and byte-identical pairs produced none. The result reproduced across
/// two runs.
///
/// The interesting part is that the model *saw* the lighting difference in all
/// five — it named it as a confound every time — and still misattributed once.
/// **Naming a confound is not discounting it**, which is exactly why an
/// instruction in the prompt is not a substitute for a gate.
///
/// `Comparability` already computes a brightness delta and belongs to the Face
/// module. This is not a replacement for it: it is a second, judge-side check
/// on the images actually about to be transmitted, after any re-encoding, using
/// a threshold derived from the measurement above.
///
/// Deliberately advisory-by-default and refusing only at the extreme. A gate
/// tuned to catch that one case in five would refuse a large share of honest
/// check-ins, and a refused check-in is a real cost against a hypothetical one.
enum JudgeExposureGuard {

    struct Reading: Equatable {
        /// Mean luma, 0...1, of each image.
        let baseline: Double
        let current: Double

        /// Signed difference, current minus baseline. Positive means the newer
        /// photograph is brighter.
        var delta: Double { current - baseline }

        /// Ratio of the brighter to the darker. Scale-free, which matters
        /// because a 0.05 absolute difference means something very different at
        /// 0.1 luma than at 0.8.
        var ratio: Double {
            let low = min(baseline, current)
            let high = max(baseline, current)
            guard low > 0.001 else { return high > 0.001 ? .infinity : 1 }
            return high / low
        }
    }

    enum Assessment: Equatable {
        /// Comparable enough to send.
        case acceptable(Reading)
        /// Sendable, but the verdict should carry a warning.
        case advisory(Reading, String)
        /// Not worth a call. The photograph is still saved.
        case refuse(Reading, String)

        var reading: Reading {
            switch self {
            case .acceptable(let r), .advisory(let r, _), .refuse(let r, _): r
            }
        }

        var shouldSend: Bool {
            if case .refuse = self { return false }
            return true
        }

        var message: String? {
            switch self {
            case .acceptable: nil
            case .advisory(_, let message), .refuse(_, let message): message
            }
        }
    }

    /// Above this ratio, warn.
    ///
    /// Derived from the **measured luma** of the pair the model misattributed,
    /// not from the renderer's brightness parameter. Those are not the same
    /// number: the trial multiplied channels by 1.22, but values clamp at 1.0,
    /// so the pair's actual mean-luma ratio is 0.946/0.840 = **1.13**. Setting
    /// the threshold from the parameter would have left the gate blind to the
    /// exact case it was built for — a test caught that.
    ///
    /// Set slightly below the measured failure, at 1.10, because an advisory is
    /// cheap: it adds a sentence and still sends the comparison. Sensitivity
    /// costs almost nothing here, unlike at the refusal threshold.
    static let advisoryRatio = 1.10

    /// Above this, refuse. Set far beyond the measured failure — more than four
    /// times the excess over 1.0 — so it catches the clearly-incomparable case,
    /// a lamp on versus off, rather than ordinary variation between two
    /// mornings. A refused check-in is a real cost against a hypothetical one.
    static let refusalRatio = 1.60

    // MARK: - Measuring

    /// Mean luma of a JPEG, by downsampling to a small grid and averaging.
    ///
    /// Downsampled rather than read pixel by pixel because the answer is a
    /// single average and a full-size pass over two several-hundred-kilobyte
    /// images on the capture path would be wasted work. 16×16 is far more than
    /// enough for a mean.
    static func meanLuma(_ jpeg: Data, gridSize: Int = 16) -> Double? {
        guard let image = UIImage(data: jpeg), let cgImage = image.cgImage else { return nil }

        let width = max(1, gridSize)
        let height = max(1, gridSize)
        var pixels = [UInt8](repeating: 0, count: width * height * 4)

        guard
            let context = CGContext(
                data: &pixels,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
        else { return nil }

        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        var total = 0.0
        for index in stride(from: 0, to: pixels.count, by: 4) {
            let r = Double(pixels[index]) / 255
            let g = Double(pixels[index + 1]) / 255
            let b = Double(pixels[index + 2]) / 255
            // Rec. 709 luma. Perceptual weighting matters here: a green shift
            // and a blue shift of the same magnitude are not equally visible,
            // and a flat mean would treat them as such.
            total += 0.2126 * r + 0.7152 * g + 0.0722 * b
        }
        return total / Double(width * height)
    }

    static func read(baseline: Data, current: Data) -> Reading? {
        guard
            let baselineLuma = meanLuma(baseline),
            let currentLuma = meanLuma(current)
        else { return nil }
        return Reading(baseline: baselineLuma, current: currentLuma)
    }

    // MARK: - Judging the pair

    static func assess(baseline: Data, current: Data) -> Assessment? {
        guard let reading = read(baseline: baseline, current: current) else { return nil }
        return assess(reading)
    }

    static func assess(_ reading: Reading) -> Assessment {
        let brighter = reading.delta > 0

        if reading.ratio >= refusalRatio {
            return .refuse(
                reading,
                """
                These two photos were taken in very different light — one is about \
                \(percentage(reading.ratio)) brighter than the other. Axis saved this \
                check-in but did not compare it, because a lighting difference this \
                large reads as a change in your skin. Try to match the light next time.
                """
            )
        }

        if reading.ratio >= advisoryRatio {
            return .advisory(
                reading,
                """
                The newer photo is \(percentage(reading.ratio)) \(brighter ? "brighter" : "darker") \
                than the reference. Read this verdict with that in mind.
                """
            )
        }

        return .acceptable(reading)
    }

    private static func percentage(_ ratio: Double) -> String {
        guard ratio.isFinite else { return "far" }
        return "\(Int(((ratio - 1) * 100).rounded()))%"
    }
}
