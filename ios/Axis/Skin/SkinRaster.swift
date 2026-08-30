import Foundation

/// A plain RGBA buffer, so every measurement below is a pure function of bytes.
///
/// The same reason the web build worked on `{width, height, data}` rather than
/// on an `ImageData`: analysis that takes a raster runs in a unit test with no
/// camera, no photo library and no simulator display, which is the only way the
/// pixel work is testable at all.
///
/// This file imports Foundation and nothing else, and that is deliberate. Every
/// layer above it — colour, texture, features, the model, the routine — is pure
/// arithmetic on these bytes, so the whole subsystem below the image decoder
/// and the Vision call can be typechecked and reasoned about without an iOS
/// SDK. `SkinRaster+Image.swift` is the one file that needs UIKit.
struct SkinRaster {
    let width: Int
    let height: Int
    /// RGBA, four bytes per pixel, row-major.
    let pixels: [UInt8]

    var count: Int { width * height }

    init(width: Int, height: Int, pixels: [UInt8]) {
        self.width = width
        self.height = height
        self.pixels = pixels
    }

    /// The resolution every threshold in this subsystem is calibrated at.
    static let workingEdge = 448

    subscript(x: Int, y: Int) -> SkinColor.RGB {
        let p = (y * width + x) * 4
        return SkinColor.RGB(
            r: Double(pixels[p]),
            g: Double(pixels[p + 1]),
            b: Double(pixels[p + 2])
        )
    }

    /// ITU-R BT.709 luma, 0..255, one value per pixel.
    func luma() -> [Double] {
        var out = [Double](repeating: 0, count: count)
        pixels.withUnsafeBufferPointer { buffer in
            for index in 0..<count {
                let p = index * 4
                out[index] = 0.2126 * Double(buffer[p])
                    + 0.7152 * Double(buffer[p + 1])
                    + 0.0722 * Double(buffer[p + 2])
            }
        }
        return out
    }

    /// Excess of red over the other two channels, 0..255.
    ///
    /// Crude next to a proper a* channel and used only where a *relative*
    /// redness is wanted — lesion blobs, fine vessels. Anywhere an absolute
    /// redness matters, `SkinColor.erythemaIndex` is used instead, because this
    /// one is confounded with pigment.
    func redness() -> [Double] {
        var out = [Double](repeating: 0, count: count)
        pixels.withUnsafeBufferPointer { buffer in
            for index in 0..<count {
                let p = index * 4
                let r = Double(buffer[p])
                let g = Double(buffer[p + 1])
                let b = Double(buffer[p + 2])
                out[index] = max(0, r - (g + b) / 2)
            }
        }
        return out
    }

    /// The smallest channel at each pixel — the part every channel shares.
    ///
    /// Diffuse skin has a low minimum because it absorbs blue and green; a
    /// specular reflection carries the illuminant's own colour, so its minimum
    /// lifts. That difference is what separates sebum from pale skin, which a
    /// luma threshold cannot do.
    func minimumChannel() -> [Double] {
        var out = [Double](repeating: 0, count: count)
        pixels.withUnsafeBufferPointer { buffer in
            for index in 0..<count {
                let p = index * 4
                out[index] = Double(min(buffer[p], buffer[p + 1], buffer[p + 2]))
            }
        }
        return out
    }

    /// Saturation in the HSV sense, 0..1, used to tell an achromatic scale from
    /// an inflamed papule.
    func saturation() -> [Double] {
        var out = [Double](repeating: 0, count: count)
        pixels.withUnsafeBufferPointer { buffer in
            for index in 0..<count {
                let p = index * 4
                let high = Double(max(buffer[p], buffer[p + 1], buffer[p + 2]))
                let low = Double(min(buffer[p], buffer[p + 1], buffer[p + 2]))
                out[index] = high == 0 ? 0 : (high - low) / high
            }
        }
        return out
    }
}
