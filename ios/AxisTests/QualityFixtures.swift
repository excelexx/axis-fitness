import Foundation
import CoreGraphics
@testable import Axis

/// Synthetic frames for the capture-quality gate.
///
/// Built on the same principle as `SkinFixtures`, and for the same reason: the
/// six silent bugs in the skin pipeline were all found by a fixture that
/// changes **one thing at a time**, and every one of them produced a confident
/// wrong number rather than an error. A quality gate is if anything more
/// exposed to that failure — its whole job is to output a judgement, and a
/// wrong judgement looks exactly like a right one.
///
/// So each generator below starts from `cleanFace` and perturbs exactly one
/// physical property. A test then asserts two things: that the intended defect
/// fires, and — at least as important — that the *others do not*. A focus
/// metric that also fires on a colour cast is not a focus metric.
enum QualityFixtures {

    static let edge = 448

    /// A deterministic PRNG, so a failing test fails the same way twice.
    ///
    /// mulberry32, the same generator the skin corpus uses. Seeded per fixture
    /// rather than globally, so adding a fixture does not renumber the noise in
    /// every existing one.
    struct Random {
        private var state: UInt32
        init(seed: UInt32) { state = seed }

        mutating func next() -> Double {
            state &+= 0x6D2B79F5
            var z = state
            z = (z ^ (z >> 15)) &* (z | 1)
            z ^= z &+ (z ^ (z >> 7)) &* (z | 61)
            return Double((z ^ (z >> 14)) & 0xFFFFFF) / Double(0x1000000)
        }

        /// Box-Muller, for noise that is actually Gaussian — a uniform
        /// perturbation has the wrong tail and the MAD estimator would read it
        /// systematically low.
        mutating func gaussian() -> Double {
            let u1 = max(next(), 1e-9)
            let u2 = next()
            return sqrt(-2 * log(u1)) * cos(2 * Double.pi * u2)
        }
    }

    // MARK: - Geometry

    /// An ellipse covering the middle of the frame, standing in for a face.
    static func faceMask(
        width: Int = edge,
        height: Int = edge,
        centreX: Double? = nil,
        centreY: Double? = nil,
        radiusX: Double? = nil,
        radiusY: Double? = nil
    ) -> [Bool] {
        let cx = centreX ?? Double(width) / 2
        let cy = centreY ?? Double(height) / 2
        let rx = radiusX ?? Double(width) * 0.30
        let ry = radiusY ?? Double(height) * 0.40

        var mask = [Bool](repeating: false, count: width * height)
        for y in 0..<height {
            for x in 0..<width {
                let dx = (Double(x) - cx) / rx
                let dy = (Double(y) - cy) / ry
                mask[y * width + x] = (dx * dx + dy * dy) <= 1.0
            }
        }
        return mask
    }

    /// Framing input matching `faceMask`'s defaults — a well-placed frontal face.
    ///
    /// `visionYaw` replaced a `yawOffset` that moved a synthetic nose tip: yaw
    /// is no longer derived from the nose, because on real faces that landmark
    /// is not on the midline and the derivation flagged every front-on
    /// photograph as turned. `nil` is the honest default — a drawn fixture has
    /// no Vision pose estimate — and it exercises the path where the gate has
    /// no yaw to judge.
    static func framing(
        width: Int = edge,
        height: Int = edge,
        widthFraction: Double = 0.60,
        visionYaw: Double? = nil,
        rollDegrees: Double = 0,
        faceCount: Int = 1
    ) -> QualityFraming.Input {
        let boxWidth = Double(width) * widthFraction
        let boxHeight = boxWidth * 1.33
        let box = CGRect(
            x: (Double(width) - boxWidth) / 2,
            y: (Double(height) - boxHeight) / 2,
            width: boxWidth,
            height: boxHeight
        )
        let interocular = boxWidth * 0.46
        let cx = Double(width) / 2
        let cy = Double(height) / 2
        return QualityFraming.Input(
            box: box,
            frameWidth: width,
            frameHeight: height,
            interocular: interocular,
            rollDegrees: rollDegrees,
            visionYawDegrees: visionYaw,
            leftPupil: CGPoint(x: cx - interocular / 2, y: cy - boxHeight * 0.12),
            rightPupil: CGPoint(x: cx + interocular / 2, y: cy - boxHeight * 0.12),
            faceCount: faceCount
        )
    }

    // MARK: - The clean baseline

    /// A well-exposed, evenly lit, in-focus face with plausible skin texture.
    ///
    /// Every other fixture is this one with a single property changed. If this
    /// baseline itself trips a detector, every downstream test is meaningless —
    /// which is why `testCleanFaceHasNoDefects` exists and why it is the first
    /// test in the file.
    ///
    /// ## Why the texture is value noise and not a sum of sinusoids
    ///
    /// The first version of this fixture built texture from a few sine
    /// products, which was wrong twice over and the verifier caught both:
    ///
    /// 1. **Too smooth.** A sinusoid at an 11-pixel period has almost no
    ///    second derivative, so the whole frame read `laplacianVariance 0.6`
    ///    against a floor of 90 and *every* fixture reported itself defocused.
    ///    Focus lives at the 1–3 pixel scale and the fixture had no energy
    ///    there.
    /// 2. **Periodic.** Skin has no repeating structure at any scale, and the
    ///    screen detector exists precisely to notice structure that does. A
    ///    sinusoidal face scored 0.76 on an autocorrelation threshold of 0.42 —
    ///    the clean baseline claimed to be a photograph of a monitor.
    ///
    /// Value noise — random values on a coarse lattice, smoothly interpolated,
    /// summed over octaves — is band-limited like skin and aperiodic like skin,
    /// which is what both metrics need.
    static func cleanFace(
        seed: UInt32 = 1,
        baseLuma: Double = 148,
        textureAmplitude: Double = 11.0,
        noiseSigma: Double = 0.9
    ) -> SkinRaster {
        var random = Random(seed: seed)
        var pixels = [UInt8](repeating: 0, count: edge * edge * 4)

        // Octaves chosen so there is real energy at the 2-pixel scale the
        // Laplacian reads, and at the 16-pixel scale that stands in for pores
        // and fine relief.
        let fine = valueNoise(lattice: 2, seed: seed &* 7 &+ 11)
        let mid = valueNoise(lattice: 6, seed: seed &* 13 &+ 3)
        let coarse = valueNoise(lattice: 18, seed: seed &* 29 &+ 5)

        for y in 0..<edge {
            for x in 0..<edge {
                let index = y * edge + x
                let fx = Double(x)
                let fy = Double(y)

                // Central falloff, so the face is not a flat card. Real skin is
                // darker toward the silhouette — the effect that broke the
                // mean-fill inpainting in SkinMorphology — and it is also most
                // of the frame's legitimate dynamic range.
                let dx = (fx - Double(edge) / 2) / (Double(edge) / 2)
                let dy = (fy - Double(edge) / 2) / (Double(edge) / 2)
                let falloff = 1.0 - 0.22 * (dx * dx + dy * dy)

                let texture = (fine[index] * 0.45 + mid[index] * 0.75 + coarse[index] * 1.0)
                    * textureAmplitude

                let luma = baseLuma * falloff + texture + random.gaussian() * noiseSigma

                // Skin chromaticity: red above green above blue, in the ratios
                // the locus centre in QualityColourCast expects.
                let r = luma * 1.175
                let g = luma * 0.920
                let b = luma * 0.795

                let p = index * 4
                pixels[p] = clampByte(r)
                pixels[p + 1] = clampByte(g)
                pixels[p + 2] = clampByte(b)
                pixels[p + 3] = 255
            }
        }
        return SkinRaster(width: edge, height: edge, pixels: pixels)
    }

    /// Smooth aperiodic noise: random values on a lattice, cosine-interpolated.
    ///
    /// Returns roughly -1...1. Cosine rather than linear interpolation because
    /// linear leaves first-derivative discontinuities at every lattice line,
    /// and those are a regular grid — exactly the artefact the screen detector
    /// is built to find.
    static func valueNoise(lattice: Int, seed: UInt32) -> [Double] {
        let step = max(lattice, 1)
        let cells = edge / step + 2
        var random = Random(seed: seed)
        var corners = [Double](repeating: 0, count: cells * cells)
        for index in 0..<corners.count { corners[index] = random.next() * 2 - 1 }

        func corner(_ cx: Int, _ cy: Int) -> Double {
            let sx = min(max(cx, 0), cells - 1)
            let sy = min(max(cy, 0), cells - 1)
            return corners[sy * cells + sx]
        }

        var output = [Double](repeating: 0, count: edge * edge)
        for y in 0..<edge {
            let cy = y / step
            let ty = Double(y % step) / Double(step)
            let wy = (1 - cos(ty * Double.pi)) / 2
            for x in 0..<edge {
                let cx = x / step
                let tx = Double(x % step) / Double(step)
                let wx = (1 - cos(tx * Double.pi)) / 2

                let top = corner(cx, cy) * (1 - wx) + corner(cx + 1, cy) * wx
                let bottom = corner(cx, cy + 1) * (1 - wx) + corner(cx + 1, cy + 1) * wx
                output[y * edge + x] = top * (1 - wy) + bottom * wy
            }
        }
        return output
    }

    // MARK: - One-property perturbations

    /// Blur isotropically — defocus.
    static func defocused(_ source: SkinRaster, sigma: Double = 3.0) -> SkinRaster {
        blur(source, sigmaX: sigma, sigmaY: sigma)
    }

    /// Blur along one axis only — motion.
    static func motionBlurred(_ source: SkinRaster, extent: Double = 5.0) -> SkinRaster {
        blur(source, sigmaX: extent, sigmaY: 0)
    }

    /// Lift everything so a fraction of the face clips at 255.
    static func blownHighlights(_ source: SkinRaster, gain: Double = 1.55) -> SkinRaster {
        map(source) { r, g, b in (r * gain, g * gain, b * gain) }
    }

    /// Crush the bottom end.
    static func crushedShadows(_ source: SkinRaster, gain: Double = 0.30) -> SkinRaster {
        map(source) { r, g, b in
            ((r - 46) * gain, (g - 46) * gain, (b - 46) * gain)
        }
    }

    /// Compress toward the mean — flat, diffuse light.
    static func flatLighting(_ source: SkinRaster, compression: Double = 0.14) -> SkinRaster {
        map(source) { r, g, b in
            (148 + (r - 148) * compression,
             148 + (g - 148) * compression,
             148 + (b - 148) * compression)
        }
    }

    /// A smooth left-to-right brightness ramp — a window on one side.
    static func sideLit(_ source: SkinRaster, strength: Double = 0.42) -> SkinRaster {
        mapPositional(source) { x, _, r, g, b in
            let t = Double(x) / Double(edge)
            let factor = 1.0 + strength * (t - 0.5) * 2
            return (r * factor, g * factor, b * factor)
        }
    }

    /// A hard-edged shadow across part of the face.
    static func hardShadow(_ source: SkinRaster, at fraction: Double = 0.45) -> SkinRaster {
        let boundary = Double(edge) * fraction
        return mapPositional(source) { x, y, r, g, b in
            // A slanted edge rather than an axis-aligned one, so the detector
            // is not accidentally passing by only looking at one gradient axis.
            let line = boundary + Double(y) * 0.22
            let factor = Double(x) < line ? 1.0 : 0.52
            return (r * factor, g * factor, b * factor)
        }
    }

    /// Tint the illuminant.
    static func colourCast(
        _ source: SkinRaster,
        red: Double = 1.0,
        green: Double = 1.0,
        blue: Double = 1.0
    ) -> SkinRaster {
        map(source) { r, g, b in (r * red, g * green, b * blue) }
    }

    /// Add Gaussian sensor noise.
    static func noisy(_ source: SkinRaster, sigma: Double = 9.0, seed: UInt32 = 7) -> SkinRaster {
        var random = Random(seed: seed)
        var pixels = source.pixels
        for index in 0..<source.count {
            let p = index * 4
            let delta = random.gaussian() * sigma
            pixels[p] = clampByte(Double(pixels[p]) + delta)
            pixels[p + 1] = clampByte(Double(pixels[p + 1]) + delta * 0.94)
            pixels[p + 2] = clampByte(Double(pixels[p + 2]) + delta * 1.06)
        }
        return SkinRaster(width: source.width, height: source.height, pixels: pixels)
    }

    /// Overlay a regular grid — a photograph of a display.
    static func screenGrid(
        _ source: SkinRaster,
        period: Int = 6,
        amplitude: Double = 11.0
    ) -> SkinRaster {
        mapPositional(source) { x, y, r, g, b in
            let gridX = (x % period == 0) ? amplitude : 0
            let gridY = (y % period == 0) ? amplitude : 0
            let delta = gridX + gridY
            return (r + delta, g + delta, b + delta)
        }
    }

    // MARK: - Primitives

    static func clampByte(_ value: Double) -> UInt8 {
        UInt8(min(max(value.rounded(), 0), 255))
    }

    /// Separable Gaussian blur, allowing zero sigma on one axis so the same
    /// helper produces both defocus and motion blur.
    static func blur(_ source: SkinRaster, sigmaX: Double, sigmaY: Double) -> SkinRaster {
        var channels: [[Double]] = [[], [], []]
        for channel in 0..<3 {
            var plane = [Double](repeating: 0, count: source.count)
            for index in 0..<source.count {
                plane[index] = Double(source.pixels[index * 4 + channel])
            }
            if sigmaX > 0 {
                plane = directionalBlur(
                    plane, width: source.width, height: source.height,
                    sigma: sigmaX, horizontal: true)
            }
            if sigmaY > 0 {
                plane = directionalBlur(
                    plane, width: source.width, height: source.height,
                    sigma: sigmaY, horizontal: false)
            }
            channels[channel] = plane
        }

        var pixels = source.pixels
        for index in 0..<source.count {
            let p = index * 4
            pixels[p] = clampByte(channels[0][index])
            pixels[p + 1] = clampByte(channels[1][index])
            pixels[p + 2] = clampByte(channels[2][index])
        }
        return SkinRaster(width: source.width, height: source.height, pixels: pixels)
    }

    private static func directionalBlur(
        _ source: [Double],
        width: Int,
        height: Int,
        sigma: Double,
        horizontal: Bool
    ) -> [Double] {
        let radius = max(1, Int((sigma * 2.5).rounded()))
        var kernel = [Double](repeating: 0, count: radius * 2 + 1)
        var total = 0.0
        for offset in -radius...radius {
            let value = exp(-Double(offset * offset) / (2 * sigma * sigma))
            kernel[offset + radius] = value
            total += value
        }
        for index in 0..<kernel.count { kernel[index] /= total }

        var output = [Double](repeating: 0, count: source.count)
        for y in 0..<height {
            for x in 0..<width {
                var accumulated = 0.0
                for offset in -radius...radius {
                    let sx = horizontal ? min(max(x + offset, 0), width - 1) : x
                    let sy = horizontal ? y : min(max(y + offset, 0), height - 1)
                    accumulated += source[sy * width + sx] * kernel[offset + radius]
                }
                output[y * width + x] = accumulated
            }
        }
        return output
    }

    static func map(
        _ source: SkinRaster,
        _ transform: (Double, Double, Double) -> (Double, Double, Double)
    ) -> SkinRaster {
        mapPositional(source) { _, _, r, g, b in transform(r, g, b) }
    }

    static func mapPositional(
        _ source: SkinRaster,
        _ transform: (Int, Int, Double, Double, Double) -> (Double, Double, Double)
    ) -> SkinRaster {
        var pixels = source.pixels
        for y in 0..<source.height {
            for x in 0..<source.width {
                let p = (y * source.width + x) * 4
                let (r, g, b) = transform(
                    x, y,
                    Double(source.pixels[p]),
                    Double(source.pixels[p + 1]),
                    Double(source.pixels[p + 2])
                )
                pixels[p] = clampByte(r)
                pixels[p + 1] = clampByte(g)
                pixels[p + 2] = clampByte(b)
            }
        }
        return SkinRaster(width: source.width, height: source.height, pixels: pixels)
    }
}
