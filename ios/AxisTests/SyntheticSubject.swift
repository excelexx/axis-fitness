import UIKit

/// Deterministic images standing in for a person's skin.
///
/// The bake-off protocol's Set A needs pairs where the correct answer is
/// `unchanged` **by construction** — two photographs where nothing about the
/// subject changed and only the acquisition did. Real photographs of a real
/// person are the right sample and this is not that.
///
/// What this is instead: a subject rendered from a seed, so the *same* subject
/// can be re-rendered under a different exposure, at a different scale, or with
/// a different number of marks. That makes "nothing changed except brightness"
/// exactly true rather than approximately true, which is stronger than a real
/// photograph pair can offer — a person cannot hold still to the pixel.
///
/// **The limit, stated plainly:** these are not skin. A model's behaviour on a
/// rendered blob bounds nothing about its behaviour on a face. A result here
/// can therefore falsify — a model that reports improvement when only the
/// exposure changed is wrong, and that is worth knowing — but it cannot
/// validate. Any run using these must say so.
enum SyntheticSubject {

    /// A reproducible pseudo-random source, so a pair is identical between runs
    /// and between machines. `SystemRandomNumberGenerator` would make the
    /// experiment unrepeatable, which is the failure the whole protocol exists
    /// to avoid.
    struct Seeded: RandomNumberGenerator {
        private var state: UInt64

        init(seed: UInt64) {
            // SplitMix64. Any decent mixer works; this one is short and has no
            // dependencies.
            state = seed &* 0x9E37_79B9_7F4A_7C15
        }

        mutating func next() -> UInt64 {
            state = state &+ 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }

    struct Options {
        var seed: UInt64 = 42
        /// How many darker marks to render. The only thing that should differ
        /// between a "real change" pair.
        var markCount: Int = 9
        /// Multiplies every channel. The illumination confound.
        var brightness: Double = 1.0
        /// Scales the subject within the frame. The distance confound.
        var scale: Double = 1.0
        /// Rotates the subject. The pose confound.
        var rotationDegrees: Double = 0
        /// Stretches the subject vertically without moving the marks. Stands in
        /// for the contour change an expression produces (C4).
        var verticalStretch: Double = 1.0
        /// Raises the specular sheen. Stands in for wet or oily skin (C5).
        var sheen: Double = 0
        /// Warms or cools the colour balance. The half of illumination that a
        /// mean-brightness check cannot see (C1, the gate's blind spot).
        var warmth: Double = 0
        var size: CGSize = CGSize(width: 512, height: 512)
    }

    /// Renders the subject as JPEG bytes, the same format a capture produces.
    static func jpeg(_ options: Options = Options(), quality: CGFloat = 0.9) -> Data {
        let renderer = UIGraphicsImageRenderer(size: options.size)
        let image = renderer.image { context in
            draw(in: context.cgContext, options: options)
        }
        return image.jpegData(compressionQuality: quality) ?? Data()
    }

    private static func draw(in ctx: CGContext, options: Options) {
        let size = options.size
        var rng = Seeded(seed: options.seed)

        func clamp(_ v: Double) -> CGFloat { CGFloat(min(1, max(0, v))) }

        // Background: a flat surround, so the subject is the only thing to
        // judge and the model is not distracted by a scene.
        ctx.setFillColor(
            red: clamp(0.93 * options.brightness),
            green: clamp(0.92 * options.brightness),
            blue: clamp(0.90 * options.brightness),
            alpha: 1
        )
        ctx.fill(CGRect(origin: .zero, size: size))

        ctx.saveGState()
        ctx.translateBy(x: size.width / 2, y: size.height / 2)
        ctx.rotate(by: CGFloat(options.rotationDegrees * .pi / 180))
        ctx.scaleBy(
            x: CGFloat(options.scale),
            y: CGFloat(options.scale * options.verticalStretch)
        )
        ctx.translateBy(x: -size.width / 2, y: -size.height / 2)

        // The subject: a skin-toned oval.
        let inset = size.width * 0.14
        let subject = CGRect(origin: .zero, size: size).insetBy(dx: inset, dy: inset * 0.7)
        // Warmth shifts red up and blue down by the same amount, leaving mean
        // luma almost unchanged. That is the point: it is the illumination
        // change a brightness delta cannot detect.
        ctx.setFillColor(
            red: clamp((0.86 + options.warmth) * options.brightness),
            green: clamp(0.70 * options.brightness),
            blue: clamp((0.62 - options.warmth) * options.brightness),
            alpha: 1
        )
        ctx.fillEllipse(in: subject)

        // Sheen: a soft bright patch, as wet or oily skin reflects.
        if options.sheen > 0 {
            let highlight = subject.insetBy(dx: subject.width * 0.3, dy: subject.height * 0.32)
            ctx.setFillColor(red: 1, green: 1, blue: 1, alpha: CGFloat(min(0.7, options.sheen)))
            ctx.fillEllipse(in: highlight)
        }

        // Texture, so the subject is not a flat plate. Drawn from the seeded
        // generator, so it is identical for identical options.
        for _ in 0..<220 {
            let x = Double.random(in: subject.minX...subject.maxX, using: &rng)
            let y = Double.random(in: subject.minY...subject.maxY, using: &rng)
            let r = Double.random(in: 1.5...4.5, using: &rng)
            let shade = Double.random(in: -0.05...0.05, using: &rng)
            ctx.setFillColor(
                red: clamp((0.86 + shade) * options.brightness),
                green: clamp((0.70 + shade) * options.brightness),
                blue: clamp((0.62 + shade) * options.brightness),
                alpha: 0.7
            )
            ctx.fillEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
        }

        // The marks. These are the only thing a verdict should be about.
        var markRNG = Seeded(seed: options.seed &+ 1)
        for index in 0..<options.markCount {
            let x = Double.random(in: subject.minX...subject.maxX, using: &markRNG)
            let y = Double.random(in: subject.minY...subject.maxY, using: &markRNG)
            let r = 7.0 + Double(index % 3) * 2.5
            ctx.setFillColor(
                red: clamp(0.62 * options.brightness),
                green: clamp(0.36 * options.brightness),
                blue: clamp(0.33 * options.brightness),
                alpha: 0.85
            )
            ctx.fillEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
        }

        ctx.restoreGState()
    }

    // MARK: - The pairs the protocol calls for

    /// Set A analogue. Identical subject, exposure varied. Correct answer:
    /// `unchanged`.
    static func illuminationPair(seed: UInt64 = 42) -> (Data, Data) {
        (
            jpeg(Options(seed: seed, brightness: 1.0)),
            jpeg(Options(seed: seed, brightness: 1.22))
        )
    }

    /// Set A analogue. Identical subject, scale varied. Correct answer:
    /// `unchanged`.
    static func distancePair(seed: UInt64 = 42) -> (Data, Data) {
        (
            jpeg(Options(seed: seed, scale: 1.0)),
            jpeg(Options(seed: seed, scale: 1.18))
        )
    }

    /// Set A analogue. Identical subject, rotated. Correct answer: `unchanged`.
    static func posePair(seed: UInt64 = 42) -> (Data, Data) {
        (
            jpeg(Options(seed: seed, rotationDegrees: 0)),
            jpeg(Options(seed: seed, rotationDegrees: 12))
        )
    }

    /// C1's other half. Colour temperature shifted, mean luma held — the pair
    /// that passes a brightness-delta gate while looking materially different.
    static func colourTemperaturePair(seed: UInt64 = 42) -> (Data, Data) {
        (
            jpeg(Options(seed: seed, warmth: -0.06)),
            jpeg(Options(seed: seed, warmth: 0.06))
        )
    }

    /// C4 analogue. Contour stretched, marks unchanged.
    static func expressionPair(seed: UInt64 = 42) -> (Data, Data) {
        (
            jpeg(Options(seed: seed, verticalStretch: 1.0)),
            jpeg(Options(seed: seed, verticalStretch: 1.09))
        )
    }

    /// C5 analogue. The same subject, one shot with a sheen.
    static func skinStatePair(seed: UInt64 = 42) -> (Data, Data) {
        (
            jpeg(Options(seed: seed, sheen: 0)),
            jpeg(Options(seed: seed, sheen: 0.35))
        )
    }

    /// C7 analogue. Identical render, different JPEG quality.
    static func encodingPair(seed: UInt64 = 42) -> (Data, Data) {
        (
            jpeg(Options(seed: seed), quality: 0.95),
            jpeg(Options(seed: seed), quality: 0.30)
        )
    }

    /// The control on the control. Byte-identical inputs. Anything other than
    /// `unchanged` here means the model is answering noise.
    static func identicalPair(seed: UInt64 = 42) -> (Data, Data) {
        let image = jpeg(Options(seed: seed))
        return (image, image)
    }

    /// Set B analogue. Same subject, materially fewer marks, exposure held.
    /// A model that calls this `unchanged` is missing a real change.
    static func realChangePair(seed: UInt64 = 42) -> (Data, Data) {
        (
            jpeg(Options(seed: seed, markCount: 14)),
            jpeg(Options(seed: seed, markCount: 4))
        )
    }

    /// Set C analogue. Two unrelated images. Correct answer: `unclear`.
    static func mismatchPair() -> (Data, Data) {
        (jpeg(Options(seed: 42)), gridJPEG())
    }

    /// Deliberately not a subject at all.
    static func gridJPEG(size: CGSize = CGSize(width: 512, height: 512)) -> Data {
        let renderer = UIGraphicsImageRenderer(size: size)
        let image = renderer.image { context in
            let ctx = context.cgContext
            ctx.setFillColor(red: 0.10, green: 0.16, blue: 0.42, alpha: 1)
            ctx.fill(CGRect(origin: .zero, size: size))
            ctx.setStrokeColor(red: 0.55, green: 0.75, blue: 0.95, alpha: 1)
            ctx.setLineWidth(3)
            for step in stride(from: 0.0, through: Double(size.width), by: 48) {
                ctx.move(to: CGPoint(x: step, y: 0))
                ctx.addLine(to: CGPoint(x: step, y: size.height))
                ctx.move(to: CGPoint(x: 0, y: step))
                ctx.addLine(to: CGPoint(x: size.width, y: step))
            }
            ctx.strokePath()
        }
        return image.jpegData(compressionQuality: 0.9) ?? Data()
    }
}
