import CoreGraphics
import Foundation

#if canImport(UIKit)
import UIKit
#endif

// Stripped by Tools/check-skin-tests.sh, which compiles the Skin sources
// alongside these files as one module rather than importing them.
@testable import Axis

/// Synthetic faces with known ground truth.
///
/// The skin pipeline cannot be tested against photographs — there are none in
/// this repository and there should not be. What it can be tested against is a
/// frame built to contain exactly one thing: a face with shine, and otherwise
/// identical to a face without it, so an assertion that oiliness rises is an
/// assertion about the operator rather than about a picture.
///
/// Vision will not find a face in a bare ellipse, so the fixture draws enough
/// of one to be detected: shaded brow ridge and nose, sclera and iris rather
/// than dark slots, lips with a defined vermilion border, and eyebrows above
/// the eyes at a realistic separation. Where it is still a cartoon — a flat
/// background, no hair, perfect symmetry — that is deliberate, because every
/// one of those is a thing the measurement should be indifferent to.
enum SkinFixture {

    static let width = 420
    static let height = 520

    /// Where everything is drawn. Tests assert the finder recovers these.
    enum Truth {
        static let centreX = 210.0
        static let centreY = 268.0
        static let radiusX = 118.0
        static let radiusY = 162.0
        static let eyeY = 232.0
        static let eyeOffset = 52.0
        static let browY = 204.0
        static let mouthY = 348.0
        static let noseTipY = 300.0
    }

    struct Options {
        /// 0..1 specular film over the T-zone.
        var shineT = 0.0
        /// 0..1 specular film over the cheeks and jaw.
        var shineU = 0.0
        /// 0..1 achromatic scale on the outer face.
        var flaking = 0.0
        /// Horizontal forehead lines, 0..1.
        var foreheadLines = 0.0
        /// Radiating lines at the eye corners, 0..1.
        var crowsFeet = 0.0
        /// Darkness under the eyes, 0..1.
        var underEyeShadow = 0.0
        /// Count of inflamed spots.
        var lesions = 0
        /// Count of flat pigmented marks.
        var spots = 0
        /// Density of small dark pore openings over the T-zone, 0..1.
        var pores = 0.0
        /// Depth of the nasolabial folds, 0..1.
        ///
        /// Added for the same reason as `vessels`: nothing here could draw one,
        /// so `smileLines` had no behavioural test at all and read `clear` for
        /// every real face without anything being able to say whether that was
        /// right.
        var smileLines = 0.0
        /// Count of fine red linear structures on the cheeks — telangiectasia.
        ///
        /// Added because nothing in this fixture could draw one, so the vessel
        /// detector in `SkinFeatureExtractor.measureVessels` had never been
        /// exercised by any test. Measured over nine real faces its ridge
        /// strength never exceeded 0.429 against a threshold of 0.60, and over
        /// this fixture it never exceeded 0.054 — the detector could not fire
        /// on anything the suite was capable of showing it.
        ///
        /// Diffuse `redness` is not a substitute: a vessel is a *linear*
        /// structure and the detector looks for ridges, so a uniform flush
        /// raises no ridge at all.
        var vessels = 0
        /// Overall redness lift, 0..1.
        var redness = 0.0
        /// Multiplies the skin colour — a darker or lighter subject.
        var toneScale = 1.0
        /// Fine random surface texture, in luma units.
        ///
        /// Defaults to a realistic amount: real skin is never featureless, and a
        /// frame with no micro-texture at all is exactly what the reliability
        /// gate is built to refuse. Pass 0 to test that.
        var grain = 11.0
        var seed: UInt32 = 11

        static let `default` = Options()
    }

    private struct RGB {
        var r: Double
        var g: Double
        var b: Double
    }

    private static let background = RGB(r: 96, g: 104, b: 122)
    private static let skin = RGB(r: 218, g: 168, b: 140)
    private static let sclera = RGB(r: 226, g: 224, b: 222)
    private static let iris = RGB(r: 78, g: 62, b: 52)
    private static let pupil = RGB(r: 26, g: 22, b: 20)
    private static let brow = RGB(r: 74, g: 56, b: 44)
    private static let lip = RGB(r: 176, g: 104, b: 96)

    /// Builds the raster directly, with no UIKit and no image codec, so the
    /// fixture is the same bytes on every machine.
    static func face(_ options: Options = .default) -> SkinRaster {
        var random = SkinRandom(seed: options.seed)
        var pixels = [UInt8](repeating: 0, count: width * height * 4)

        func write(_ x: Int, _ y: Int, _ colour: RGB) {
            guard x >= 0, y >= 0, x < width, y < height else { return }
            let p = (y * width + x) * 4
            pixels[p] = byte(colour.r)
            pixels[p + 1] = byte(colour.g)
            pixels[p + 2] = byte(colour.b)
            pixels[p + 3] = 255
        }

        func add(_ x: Int, _ y: Int, _ dr: Double, _ dg: Double, _ db: Double) {
            guard x >= 0, y >= 0, x < width, y < height else { return }
            let p = (y * width + x) * 4
            pixels[p] = byte(Double(pixels[p]) + dr)
            pixels[p + 1] = byte(Double(pixels[p + 1]) + dg)
            pixels[p + 2] = byte(Double(pixels[p + 2]) + db)
        }

        for y in 0..<height {
            for x in 0..<width { write(x, y, background) }
        }

        let tone = options.toneScale
        let base = RGB(
            r: skin.r * tone + options.redness * 24,
            g: skin.g * tone - options.redness * 10,
            b: skin.b * tone - options.redness * 10
        )

        // --- the face, with shading so it reads as a head rather than a disc --
        forEachInEllipse(Truth.centreX, Truth.centreY, Truth.radiusX, Truth.radiusY) { x, y, dx, dy in
            let grain = (random.next() - 0.5) * 2 * options.grain
            // Light from above and slightly in front: the classic portrait key.
            // Vision leans on this shading, and a flatly filled ellipse is not
            // reliably detected as a face.
            let vertical = -0.10 * (dy / Truth.radiusY) * 46
            // Quadratic, not `abs`: a linear falloff in |dx| has a kink at the
            // centre line, and that kink is a perfectly straight vertical ridge
            // down the middle of the face which the ridge filter duly finds.
            let across = dx / Truth.radiusX
            let lateral = -across * across * 30
            let shade = vertical + lateral + grain
            write(x, y, RGB(r: base.r + shade, g: base.g + shade, b: base.b + shade))
        }

        // Brow ridge and nose shadow, which give the midface its relief.
        // Smoothly falling off at the edge: a hard-edged band is a horizontal
        // step, and a horizontal step across the forehead is indistinguishable
        // from the forehead line the fixture is supposed to draw only on request.
        forEachInEllipse(Truth.centreX, Truth.browY + 6, 96, 26) { x, y, dx, dy in
            let radial = min(1, (dx / 96) * (dx / 96) + (dy / 26) * (dy / 26))
            let falloff = (1 - radial) * (1 - radial)
            add(x, y, 10 * falloff, 8 * falloff, 6 * falloff)
        }
        for offset in [-1.0, 1.0] {
            forEachInEllipse(Truth.centreX + offset * 17, Truth.noseTipY - 18, 9, 44) { x, y, dx, dy in
                let radial = min(1, (dx / 9) * (dx / 9) + (dy / 44) * (dy / 44))
                let falloff = (1 - radial) * (1 - radial)
                add(x, y, -16 * falloff, -14 * falloff, -12 * falloff)
            }
        }
        forEachInEllipse(Truth.centreX, Truth.noseTipY, 24, 15) { x, y, dx, dy in
            let radial = min(1, (dx / 24) * (dx / 24) + (dy / 15) * (dy / 15))
            let lift = 12 * (1 - radial) * (1 - radial)
            add(x, y, lift, lift * 0.9, lift * 0.85)
        }

        // --- shine: bright and desaturated, which is what the operator finds --
        if options.shineT > 0 {
            specular(&pixels, &random, Truth.centreX, Truth.browY - 34, 92, 34, options.shineT)
            specular(&pixels, &random, Truth.centreX, Truth.noseTipY - 10, 24, 34, options.shineT)
        }
        if options.shineU > 0 {
            specular(&pixels, &random, Truth.centreX - 78, Truth.eyeY + 74, 42, 40, options.shineU)
            specular(&pixels, &random, Truth.centreX + 78, Truth.eyeY + 74, 42, 40, options.shineU)
        }

        // --- flaking: small achromatic bright scales -------------------------
        if options.flaking > 0 {
            for _ in 0..<Int(options.flaking * 900) {
                let side = random.next() < 0.5 ? -1.0 : 1.0
                let x = Int(Truth.centreX + side * (46 + random.next() * 60))
                let y = Int(Truth.eyeY + 44 + random.next() * 120)
                // Lifting all three channels equally is what makes it read as
                // scale rather than as an inflamed papule.
                let lift = 26 + random.next() * 22
                add(x, y, lift, lift, lift)
                add(x + 1, y, lift * 0.6, lift * 0.6, lift * 0.6)
            }
        }

        // --- lines: dark creases, three pixels deep --------------------------
        if options.foreheadLines > 0 {
            for row in 0..<4 {
                let y = Int(Truth.browY - 86 + Double(row) * 20)
                for x in Int(Truth.centreX - 74)...Int(Truth.centreX + 74) {
                    let depth = 34 * options.foreheadLines
                    for (dy, weight) in [(-1, 0.5), (0, 1.0), (1, 0.9), (2, 0.4)] {
                        add(x, y + dy, -depth * weight, -depth * weight * 0.9, -depth * weight * 0.85)
                    }
                }
            }
        }
        // A nasolabial fold: a crease running from beside the nostril down and
        // out to the corner of the mouth, drawn the same way as the other
        // creases so the detector sees the same kind of structure.
        if options.smileLines > 0 {
            // Placed from the region geometry, not by eye. `SkinRegions` puts
            // the nasolabial ellipse at u = ±0.46 with a radius of 0.20, and
            // v = 0.92·(eye-to-mouth) with a radius of 0.22 of the same — so a
            // fold drawn anywhere else is measured only where it happens to
            // overlap. The first attempt ran from beside the nostril and sat
            // mostly outside, which read as the detector barely responding.
            let interocular = Truth.eyeOffset * 2
            for side in [-1.0, 1.0] {
                let startX = Truth.centreX + side * 0.30 * interocular
                let startY = Truth.eyeY + 0.82 * interocular
                let endX = Truth.centreX + side * 0.60 * interocular
                let endY = Truth.eyeY + 1.22 * interocular
                let steps = 46
                for step in 0...steps {
                    let t = Double(step) / Double(steps)
                    let x = Int(startX + (endX - startX) * t)
                    let y = Int(startY + (endY - startY) * t)
                    let depth = 30 * options.smileLines
                    for (dx, weight) in [(-1, 0.5), (0, 1.0), (1, 0.9), (2, 0.4)] {
                        add(x + dx, y, -depth * weight, -depth * weight * 0.9,
                            -depth * weight * 0.85)
                    }
                }
            }
        }
        if options.crowsFeet > 0 {
            for side in [-1.0, 1.0] {
                for ray in -2...2 {
                    let angle = Double(ray) * 16 * .pi / 180
                    for step in 0..<28 {
                        let x = Int(Truth.centreX + side * (Truth.eyeOffset + 26 + Double(step) * cos(angle)))
                        let y = Int(Truth.eyeY + Double(step) * sin(angle))
                        let depth = 32 * options.crowsFeet
                        for (dy, weight) in [(0, 1.0), (1, 0.85), (2, 0.4)] {
                            add(x, y + dy, -depth * weight, -depth * weight * 0.9, -depth * weight * 0.85)
                        }
                    }
                }
            }
        }

        // --- under-eye shadow: darker and bluer, the vascular signature ------
        if options.underEyeShadow > 0 {
            for side in [-1.0, 1.0] {
                forEachInEllipse(Truth.centreX + side * Truth.eyeOffset, Truth.eyeY + 30, 38, 18) { x, y, _, _ in
                    let depth = 44 * options.underEyeShadow
                    add(x, y, -depth, -depth * 0.9, -depth * 0.45)
                }
            }
        }

        // --- pores, lesions and marks ----------------------------------------
        if options.pores > 0 {
            for _ in 0..<Int(options.pores * 520) {
                let x = Int(Truth.centreX + (random.next() - 0.5) * 146)
                let y = Int(Truth.eyeY + 14 + random.next() * 104)
                let depth = 22 + random.next() * 10
                add(x, y, -depth, -depth * 0.95, -depth * 0.9)
                add(x + 1, y, -depth * 0.8, -depth * 0.75, -depth * 0.7)
                add(x, y + 1, -depth * 0.8, -depth * 0.75, -depth * 0.7)
                add(x + 1, y + 1, -depth * 0.6, -depth * 0.55, -depth * 0.5)
            }
        }
        placeBlobs(&random, count: options.lesions, radius: 4.2) { x, y, fade in
            add(x, y, 42 * fade, -16 * fade, -14 * fade)
        }
        placeBlobs(&random, count: options.spots, radius: 6.5) { x, y, fade in
            add(x, y, -30 * fade, -26 * fade, -20 * fade)
        }

        // --- telangiectasia ---------------------------------------------------
        //
        // Thin red lines with a small random walk, on the cheeks where they
        // actually occur. Roughly one pixel wide at the fixture's scale, which
        // is what makes them ridges rather than patches: a wider stroke would
        // be found by the lesion detector instead and would test nothing.
        for index in 0..<options.vessels {
            let side = index.isMultiple(of: 2) ? -1.0 : 1.0
            var x = Truth.centreX + side * (52 + random.next() * 26)
            var y = Truth.centreY + (random.next() - 0.5) * 70
            var angle = random.next() * 2 * .pi
            let length = 26 + random.next() * 20
            for step in 0..<Int(length) {
                angle += (random.next() - 0.5) * 0.5
                x += cos(angle)
                y += sin(angle)
                let taper = 1 - Double(step) / length * 0.4
                add(Int(x), Int(y), 34 * taper, -20 * taper, -16 * taper)
            }
        }

        // --- eyes, brows and mouth, drawn last -------------------------------
        for side in [-1.0, 1.0] {
            let cx = Truth.centreX + side * Truth.eyeOffset
            // Sclera, iris and pupil rather than a dark slot: Vision looks for
            // an eye, and a black ellipse is not one.
            forEachInEllipse(cx, Truth.eyeY, 21, 10) { x, y, _, _ in write(x, y, sclera) }
            forEachInEllipse(cx, Truth.eyeY, 9.5, 9.5) { x, y, _, _ in write(x, y, iris) }
            forEachInEllipse(cx, Truth.eyeY, 4.2, 4.2) { x, y, _, _ in write(x, y, pupil) }
            // Upper lid line, which is most of what makes an eye read as one.
            forEachInEllipse(cx, Truth.eyeY - 9, 21, 3) { x, y, _, _ in write(x, y, brow) }
            forEachInEllipse(cx, Truth.browY, 26, 5) { x, y, _, _ in write(x, y, brow) }
        }
        forEachInEllipse(Truth.centreX, Truth.mouthY, 36, 12) { x, y, _, _ in write(x, y, lip) }
        forEachInEllipse(Truth.centreX, Truth.mouthY, 36, 2) { x, y, _, _ in
            add(x, y, -40, -30, -28)
        }

        return SkinRaster(width: width, height: height, pixels: pixels)
    }

    /// The landmarks a detector would report for this fixture, taken from the
    /// coordinates it was drawn at.
    ///
    /// Vision is not asked: its detector is a CNN trained on photographs and
    /// will not fire on a drawing, and there are no photographs here to give it.
    /// Handing the known-true points to `SkinLandmarks.geometry` tests mask
    /// construction, regions, features and everything above them against ground
    /// truth — which is the part of this that is mine to get right.
    static func points(confidence: Double = 0.92) -> SkinFacePoints {
        let eyeMid = CGPoint(x: Truth.centreX, y: Truth.eyeY)
        _ = eyeMid

        // A jaw contour, sampled the way Vision samples one: ear to chin to ear.
        var contour: [CGPoint] = []
        for step in 0...16 {
            let t = Double(step) / 16
            let angle = .pi * (0.08 + 0.84 * t)
            contour.append(CGPoint(
                x: Truth.centreX - cos(angle) * Truth.radiusX * 0.98,
                y: Truth.centreY + sin(angle) * Truth.radiusY * 0.96
            ))
        }

        func ellipsePolygon(_ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double) -> [CGPoint] {
            (0..<12).map { step in
                let angle = Double(step) / 12 * 2 * .pi
                return CGPoint(x: cx + cos(angle) * rx, y: cy + sin(angle) * ry)
            }
        }

        return SkinFacePoints(
            leftPupil: CGPoint(x: Truth.centreX - Truth.eyeOffset, y: Truth.eyeY),
            rightPupil: CGPoint(x: Truth.centreX + Truth.eyeOffset, y: Truth.eyeY),
            browCentre: CGPoint(x: Truth.centreX, y: Truth.browY),
            mouthCentre: CGPoint(x: Truth.centreX, y: Truth.mouthY),
            chin: CGPoint(x: Truth.centreX, y: Truth.centreY + Truth.radiusY * 0.96),
            noseTip: CGPoint(x: Truth.centreX, y: Truth.noseTipY),
            contour: contour,
            occluders: [
                ellipsePolygon(Truth.centreX - Truth.eyeOffset, Truth.eyeY, 22, 12),
                ellipsePolygon(Truth.centreX + Truth.eyeOffset, Truth.eyeY, 22, 12),
                ellipsePolygon(Truth.centreX - Truth.eyeOffset, Truth.browY, 27, 6),
                ellipsePolygon(Truth.centreX + Truth.eyeOffset, Truth.browY, 27, 6),
                ellipsePolygon(Truth.centreX, Truth.mouthY, 37, 13)
            ],
            confidence: confidence
        )
    }

    /// The fixture, located — the entry point almost every test uses.
    static func geometry(_ options: Options = .default) throws -> SkinGeometry {
        try SkinLandmarks.geometry(in: face(options), points: points())
    }

    /// A frame with no face in it at all.
    static func notAFace() -> SkinRaster {
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        for index in 0..<(width * height) {
            let p = index * 4
            pixels[p] = byte(background.r)
            pixels[p + 1] = byte(background.g)
            pixels[p + 2] = byte(background.b)
            pixels[p + 3] = 255
        }
        return SkinRaster(width: width, height: height, pixels: pixels)
    }

    // MARK: - Drawing helpers

    /// A specular patch: raises the minimum channel, which is what the detector
    /// thresholds on, rather than simply brightening the pixel.
    private static func specular(
        _ pixels: inout [UInt8],
        _ random: inout SkinRandom,
        _ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double,
        _ strength: Double
    ) {
        var local = random
        forEachInEllipse(cx, cy, rx, ry) { x, y, dx, dy in
            guard x >= 0, y >= 0, x < width, y < height else { return }
            // Smooth and radial. A falloff linear in |dx| has a kink, and the
            // ridge filter finds the kink rather than the film.
            let radial = min(1, (dx / rx) * (dx / rx) + (dy / ry) * (dy / ry))
            let falloff = (1 - radial) * (1 - radial)
            // Barely any jitter: a sebum film is smooth, and ±15% per-pixel
            // noise inside the patch is high-frequency texture the fixture has
            // no business drawing when it is meant to be testing shine.
            let lift = strength * 52 * falloff * (0.97 + local.next() * 0.06)
            let p = (y * width + x) * 4
            pixels[p] = byte(Double(pixels[p]) + lift)
            pixels[p + 1] = byte(Double(pixels[p + 1]) + lift)
            pixels[p + 2] = byte(Double(pixels[p + 2]) + lift * 1.05)
        }
        random = local
    }

    private static func placeBlobs(
        _ random: inout SkinRandom,
        count: Int,
        radius: Double,
        paint: (Int, Int, Double) -> Void
    ) {
        guard count > 0 else { return }
        for _ in 0..<count {
            // Deterministic but scattered, kept well inside the face ellipse.
            let angle = random.next() * .pi * 2
            let distance = random.next().squareRoot() * 0.70
            let cx = Truth.centreX + cos(angle) * Truth.radiusX * distance
            let cy = Truth.centreY + sin(angle) * Truth.radiusY * distance
            var dy = -radius
            while dy <= radius {
                var dx = -radius
                while dx <= radius {
                    if dx * dx + dy * dy <= radius * radius {
                        let fade = 1 - (dx * dx + dy * dy).squareRoot() / radius
                        paint(Int(cx + dx), Int(cy + dy), fade)
                    }
                    dx += 1
                }
                dy += 1
            }
        }
    }

    private static func forEachInEllipse(
        _ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double,
        _ visit: (Int, Int, Double, Double) -> Void
    ) {
        var y = (cy - ry).rounded(.down)
        while y <= (cy + ry).rounded(.up) {
            var x = (cx - rx).rounded(.down)
            while x <= (cx + rx).rounded(.up) {
                let dx = x - cx
                let dy = y - cy
                if (dx / rx) * (dx / rx) + (dy / ry) * (dy / ry) <= 1 {
                    visit(Int(x), Int(y), dx, dy)
                }
                x += 1
            }
            y += 1
        }
    }

    private static func byte(_ value: Double) -> UInt8 {
        UInt8(min(255, max(0, value.rounded())))
    }
}
