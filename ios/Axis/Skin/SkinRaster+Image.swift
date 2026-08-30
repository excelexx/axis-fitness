import CoreGraphics
import Foundation
import ImageIO
import UIKit

/// Getting pixels out of a `UIImage`, which is the only part of the skin
/// pipeline that needs UIKit at all. Everything else works on the raw buffer.
extension SkinRaster {
    /// Decode and downscale in one step.
    ///
    /// `maxEdge` is the working resolution every threshold in this subsystem is
    /// expressed against. Measuring at the camera's native size would make the
    /// numbers depend on which phone took the photograph, which is the same
    /// failure `CaptureProvenance` exists to catch elsewhere.
    init?(image: UIImage, maxEdge: Int = SkinRaster.workingEdge) {
        // Orientation is normalised here rather than carried.
        //
        // A `UIImage` from the camera is usually a landscape buffer plus an
        // orientation flag, and `cgImage` is the buffer without the flag. Vision
        // can be told the orientation, but then it returns points in the
        // *oriented* space while the masks below are built in buffer space, and
        // the two silently disagree by a quarter turn. Drawing upright once
        // removes the whole class of bug.
        guard let cgImage = image.uprightCGImage else { return nil }

        let longest = max(cgImage.width, cgImage.height)
        let scale = longest > maxEdge ? Double(maxEdge) / Double(longest) : 1
        let width = max(1, Int((Double(cgImage.width) * scale).rounded()))
        let height = max(1, Int((Double(cgImage.height) * scale).rounded()))

        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let drawn: Bool = bytes.withUnsafeMutableBytes { raw in
            guard let base = raw.baseAddress,
                  let context = CGContext(
                      data: base,
                      width: width,
                      height: height,
                      bitsPerComponent: 8,
                      bytesPerRow: width * 4,
                      space: CGColorSpaceCreateDeviceRGB(),
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                  ) else { return false }
            // High interpolation, not the default: this is a downscale, and
            // nearest-neighbour would alias skin texture into the measurement
            // as false high-frequency detail.
            context.interpolationQuality = .high
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }

        self.init(width: width, height: height, pixels: bytes)
    }
}

extension UIImage {
    /// The pixels as they should be read, with any orientation flag applied.
    ///
    /// Returns the backing image untouched when it is already upright, which is
    /// the common case for anything this app drew itself.
    var uprightCGImage: CGImage? {
        guard let cgImage else { return nil }
        if imageOrientation == .up { return cgImage }
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        let redrawn = renderer.image { _ in
            draw(in: CGRect(origin: .zero, size: size))
        }
        return redrawn.cgImage
    }
}

extension SkinLandmarks {
    /// The UIKit entry point. Everything below it works on the raw buffer, so
    /// this is the only place in the subsystem that needs an iOS-only type.
    static func locate(in image: UIImage) throws -> SkinGeometry {
        guard let raster = SkinRaster(image: image) else { throw SkinGeometryError.undecodable }
        return try locate(in: raster)
    }
}
