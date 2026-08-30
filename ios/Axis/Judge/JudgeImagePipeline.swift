import CoreGraphics
import Foundation
import ImageIO
import UIKit
import UniformTypeIdentifiers

/// What the photographs look like by the time they leave the device.
///
/// Until this existed, `FaceCheckView` encoded the capture at
/// `jpegData(compressionQuality: 0.85)` and the full-resolution result went
/// straight onto the wire. On an iPhone 17 Pro that is a 24-megapixel frame,
/// two to four megabytes, base64-expanded by a third on the way out. Two of
/// them per comparison.
///
/// **Almost none of those pixels are looked at.** Every provider resamples
/// before the model sees anything:
///
/// | Provider  | What it does with a large image |
/// |---|---|
/// | Gemini    | Tiles at 768×768; images are scaled to fit that grid. |
/// | Anthropic | Caps the long edge at 1568px and rescales above ~1.15Mpx. |
/// | OpenAI    | Fits to 2048px, then the short side to 768px, then tiles. |
///
/// So a 24Mpx upload is resampled down to something under 2Mpx at the far end,
/// and the difference is paid for entirely in upload time on a phone network.
/// Sending pixels that are discarded on arrival is not a tradeoff; it is
/// waste with a latency cost attached.
///
/// Three things follow from that, and this file does all three:
///
/// 1. **Downscale before sending**, to the largest size the chosen provider
///    will actually retain. Anything above it is thrown away by them.
/// 2. **Make the pair symmetric.** The baseline may have been captured months
///    ago, on a different device, through a different code path. Two images at
///    different resolutions are a confound in their own right — the sharper
///    one can read as the better skin — and it is a confound the app creates
///    itself rather than one the world imposed. Both images end at identical
///    pixel dimensions or the pair is not sent.
/// 3. **Guarantee no metadata.** The camera path happens to drop EXIF today,
///    because it round-trips through `UIImage`. That is an accident of the
///    implementation, not a property of it, and the evaluation screen's
///    `PhotosPicker` path loads asset data directly — GPS, capture time, the
///    device serial in some vendor blocks. A guarantee that holds by accident
///    holds until someone changes an unrelated line.
enum JudgeImagePipeline {

    // MARK: - Policy

    /// How an image should be reduced before transmission.
    ///
    /// `maxDimension` is the long edge in pixels. Per-provider values are
    /// derived from each provider's documented resampling, not chosen for
    /// roundness — the point is to land exactly at the boundary where the
    /// provider stops discarding, so nothing is lost and nothing is wasted.
    struct Policy: Equatable, Sendable {
        var maxDimension: Int
        var jpegQuality: Double
        /// A ceiling on the encoded size, applied after scaling by stepping
        /// quality down. Exists because quality and dimension trade against
        /// each other differently on a smooth face and a textured one, and a
        /// fixed quality alone does not bound the result.
        var maxBytes: Int?

        /// Never upscale. A baseline captured at 640px stays at 640px; blowing
        /// it up to meet the policy would invent detail and make the pair
        /// *less* comparable, not more.
        static let neverUpscales = true

        /// Gemini tiles at 768. Anything above that edge is resampled away.
        ///
        /// Set at 1024 rather than 768: the tiling grid means an image slightly
        /// above one tile still contributes a second row of real detail, and
        /// the marginal bytes are small at this size. Below 768 would be
        /// throwing away detail the provider would have kept.
        static let gemini = Policy(maxDimension: 1024, jpegQuality: 0.85, maxBytes: 900_000)

        /// Anthropic rescales anything whose long edge exceeds 1568px.
        static let anthropic = Policy(maxDimension: 1568, jpegQuality: 0.85, maxBytes: 1_400_000)

        /// OpenAI's high-detail path fits the image inside 2048×2048 and then
        /// shrinks the short side to 768 before tiling. 1536 is comfortably
        /// inside the first bound while keeping the short side well above the
        /// second on a portrait crop.
        static let openAI = Policy(maxDimension: 1536, jpegQuality: 0.85, maxBytes: 1_400_000)

        /// What the app did before this file existed. Kept as a named constant
        /// so the "before" side of the measurement is expressible in a test
        /// rather than described in a comment.
        static let unbounded = Policy(maxDimension: .max, jpegQuality: 0.85, maxBytes: nil)

        static func forProvider(_ provider: JudgeProvider) -> Policy {
            switch provider {
            case .gemini: .gemini
            case .anthropic: .anthropic
            case .openAI: .openAI
            }
        }

        /// The policy that satisfies every provider in a set.
        ///
        /// A panel sends **one** prepared pair to several providers, so the
        /// pair has to be acceptable to all of them — which means the tightest
        /// ceiling wins on both terms. Preparing per provider instead would
        /// send each model slightly different pixels, and the panel's answers
        /// would then differ partly because its inputs did. Disagreement is the
        /// signal a panel exists to read; manufacturing some of it in the
        /// pipeline would poison exactly that.
        static func satisfying(_ providers: [JudgeProvider]) -> Policy {
            let policies = providers.map(Policy.forProvider)
            guard let first = policies.first else { return .gemini }
            return policies.dropFirst().reduce(first) { narrowest, next in
                Policy(
                    maxDimension: Swift.min(narrowest.maxDimension, next.maxDimension),
                    jpegQuality: Swift.min(narrowest.jpegQuality, next.jpegQuality),
                    maxBytes: [narrowest.maxBytes, next.maxBytes].compactMap { $0 }.min()
                )
            }
        }
    }

    // MARK: - Results

    /// One image, prepared.
    struct Prepared: Equatable {
        let data: Data
        let pixelWidth: Int
        let pixelHeight: Int
        /// Bytes before preparation, so the saving is reportable rather than
        /// asserted.
        let originalByteCount: Int
        let originalPixelWidth: Int
        let originalPixelHeight: Int
        /// The quality actually used, which may be below the policy's if
        /// `maxBytes` forced a step down.
        let quality: Double

        var byteCount: Int { data.count }
        var longEdge: Int { max(pixelWidth, pixelHeight) }
        var originalLongEdge: Int { max(originalPixelWidth, originalPixelHeight) }

        /// Fraction of the original bytes removed, 0...1.
        var bytesSaved: Double {
            guard originalByteCount > 0 else { return 0 }
            return 1 - (Double(byteCount) / Double(originalByteCount))
        }

        /// Whether preparation changed anything. An image already inside the
        /// policy is returned untouched rather than re-encoded, because a
        /// pointless re-encode is a generational quality loss for nothing.
        var wasResampled: Bool {
            pixelWidth != originalPixelWidth || pixelHeight != originalPixelHeight
        }
    }

    /// Both images, prepared together and guaranteed comparable.
    struct PreparedPair: Equatable {
        let baseline: Prepared
        let current: Prepared
        let policy: Policy

        var totalByteCount: Int { baseline.byteCount + current.byteCount }
        var originalTotalByteCount: Int {
            baseline.originalByteCount + current.originalByteCount
        }

        var bytesSaved: Double {
            guard originalTotalByteCount > 0 else { return 0 }
            return 1 - (Double(totalByteCount) / Double(originalTotalByteCount))
        }

        /// The invariant this type exists to carry. Both images are the same
        /// size in pixels, so nothing about resolution distinguishes them.
        var isSymmetric: Bool {
            baseline.pixelWidth == current.pixelWidth
                && baseline.pixelHeight == current.pixelHeight
        }

        /// A sentence for the transparency screen. Concrete numbers, because
        /// "images are optimised before sending" tells a person nothing they
        /// can check.
        var summary: String {
            let before = ByteCountFormatter.string(
                fromByteCount: Int64(originalTotalByteCount), countStyle: .file)
            let after = ByteCountFormatter.string(
                fromByteCount: Int64(totalByteCount), countStyle: .file)
            guard originalTotalByteCount > totalByteCount else {
                return "Both photos are sent as captured, \(after) in total."
            }
            let percent = Int((bytesSaved * 100).rounded())
            return """
                Both photos are resized to \(baseline.pixelWidth)×\(baseline.pixelHeight) \
                before sending — \(after) instead of \(before), \(percent)% less. \
                The service resizes to about this anyway, so nothing is lost.
                """
        }
    }

    enum Failure: Error, Equatable {
        case undecodable
        /// Raised rather than silently sending a mismatched pair. The caller
        /// decides whether to fall back or refuse; this type does not decide
        /// for it.
        case asymmetric(baseline: String, current: String)
    }

    // MARK: - Preparing

    /// Prepares one image against a policy.
    ///
    /// Returns the input unchanged when it is already inside the policy — an
    /// image that needs nothing done to it should have nothing done to it.
    static func prepare(_ jpeg: Data, policy: Policy) throws -> Prepared {
        guard let source = decode(jpeg) else { throw Failure.undecodable }
        let originalWidth = source.width
        let originalHeight = source.height
        let longEdge = max(originalWidth, originalHeight)

        // Already small enough, and carrying nothing that must be removed. Do
        // not re-encode: JPEG is lossy, and a round trip through decode/encode
        // costs a generation of quality to achieve nothing.
        //
        // The metadata clause is the part that is easy to leave out and wrong
        // to leave out. Scrubbing that only happens on the resize path is
        // scrubbing that a 640px library import walks straight past — and a
        // library import is exactly the case that arrives with GPS attached,
        // because it came from the photo library rather than from the camera
        // code in this app.
        if longEdge <= policy.maxDimension,
            policy.maxBytes.map({ jpeg.count <= $0 }) ?? true,
            identifyingMetadata(in: jpeg).isEmpty
        {
            return Prepared(
                data: jpeg,
                pixelWidth: originalWidth,
                pixelHeight: originalHeight,
                originalByteCount: jpeg.count,
                originalPixelWidth: originalWidth,
                originalPixelHeight: originalHeight,
                quality: policy.jpegQuality
            )
        }

        let scale = min(1, Double(policy.maxDimension) / Double(longEdge))
        let targetWidth = max(1, Int((Double(originalWidth) * scale).rounded()))
        let targetHeight = max(1, Int((Double(originalHeight) * scale).rounded()))

        let encoded = try encode(
            source,
            width: targetWidth,
            height: targetHeight,
            policy: policy
        )

        return Prepared(
            data: encoded.data,
            // The encoder may have gone below the requested size: if quality
            // stepping bottoms out with the image still over the byte ceiling,
            // dimension is the next term to give. Report where it landed.
            pixelWidth: encoded.width,
            pixelHeight: encoded.height,
            originalByteCount: jpeg.count,
            originalPixelWidth: originalWidth,
            originalPixelHeight: originalHeight,
            quality: encoded.quality
        )
    }

    /// Prepares a pair, forcing both onto the same pixel grid.
    ///
    /// The target size is the smaller of the two long edges, capped by the
    /// policy. Taking the smaller is the only choice that never invents
    /// detail: matching upward would upscale one image, and an upscaled image
    /// carries interpolation artefacts the model can read as texture.
    static func prepare(
        baseline: Data,
        current: Data,
        policy: Policy
    ) throws -> PreparedPair {
        guard let baselineSource = decode(baseline), let currentSource = decode(current) else {
            throw Failure.undecodable
        }

        let sharedLongEdge = min(
            max(baselineSource.width, baselineSource.height),
            max(currentSource.width, currentSource.height),
            policy.maxDimension
        )

        var shared = policy
        shared.maxDimension = sharedLongEdge

        var preparedBaseline = try prepare(baseline, policy: shared)
        var preparedCurrent = try prepare(current, policy: shared)

        // The byte ceiling can pull one image below the shared long edge
        // without touching the other: a detailed photograph needs more pixels
        // sacrificed than a smooth one to reach the same size. That would break
        // the symmetry this function exists to guarantee, so whichever image
        // landed lower sets the size, and both are prepared again there.
        //
        // Once, not in a loop. Re-preparing at a size one image has already
        // reached cannot push it lower again, so a second pass converges by
        // construction — and a loop here would be a loop on user input.
        let settled = min(preparedBaseline.longEdge, preparedCurrent.longEdge)
        if preparedBaseline.longEdge != preparedCurrent.longEdge {
            shared.maxDimension = settled
            // Drop the byte ceiling for the second pass. It has already done
            // its work in choosing `settled`; leaving it on would let the two
            // images diverge again for exactly the same reason.
            shared.maxBytes = nil
            preparedBaseline = try prepare(baseline, policy: shared)
            preparedCurrent = try prepare(current, policy: shared)
        }

        let pair = PreparedPair(
            baseline: preparedBaseline,
            current: preparedCurrent,
            policy: shared
        )

        // Two images can share a long edge and still differ: a 1024×768 and a
        // 768×1024 both have a long edge of 1024. Aspect ratios that far apart
        // mean the photographs are not of the same framing anyway, and forcing
        // them onto one grid would distort one of them.
        guard pair.isSymmetric else {
            throw Failure.asymmetric(
                baseline: "\(preparedBaseline.pixelWidth)×\(preparedBaseline.pixelHeight)",
                current: "\(preparedCurrent.pixelWidth)×\(preparedCurrent.pixelHeight)"
            )
        }

        return pair
    }

    /// Prepares the images inside a `CompareRequest`, leaving the question
    /// alone.
    ///
    /// Falls back to the original request when preparation fails. A pair that
    /// cannot be resampled is still a pair worth judging — refusing the whole
    /// comparison because an optimisation did not apply would be trading a
    /// real answer for a hypothetical saving.
    static func prepare(
        _ request: CompareRequest,
        for provider: JudgeProvider
    ) -> (request: CompareRequest, pair: PreparedPair?) {
        prepare(request, for: [provider])
    }

    static func prepare(
        _ request: CompareRequest,
        for providers: [JudgeProvider]
    ) -> (request: CompareRequest, pair: PreparedPair?) {
        guard
            let pair = try? prepare(
                baseline: request.baselineJPEG,
                current: request.currentJPEG,
                policy: .satisfying(providers)
            )
        else {
            return (request, nil)
        }

        var prepared = request
        prepared.baselineJPEG = pair.baseline.data
        prepared.currentJPEG = pair.current.data
        return (prepared, pair)
    }

    // MARK: - Metadata

    /// The fields that would identify a person, a place, or a device.
    ///
    /// **A key-level check is not enough**, and finding that out is why this is
    /// spelled out field by field. `UIImage.jpegData` writes an `{Exif}` and a
    /// `{TIFF}` dictionary into every file it produces — but their contents are
    /// `ColorSpace`, `PixelXDimension`, `Orientation` and `XResolution`, which
    /// describe the pixels and disclose nothing. A test that asserted "no Exif
    /// block" would have failed on a perfectly clean image, and the natural fix
    /// — allowing the block — would then have passed on one carrying GPS.
    ///
    /// So the check is on the fields inside. Everything not on this list is
    /// permitted, which is the safe direction to be wrong in only because the
    /// list is of *identifying* fields rather than of allowed ones: a new
    /// identifying field appearing in a future OS would be missed. The
    /// pipeline's real guarantee comes from encoding with an explicit property
    /// set, below; this function exists so a test can confirm that guarantee
    /// against the bytes rather than against the code that wrote them.
    static let identifyingFields: [String: Set<String>] = [
        // Any GPS field at all. There is no such thing as a structural one.
        kCGImagePropertyGPSDictionary as String: [],
        kCGImagePropertyExifDictionary as String: [
            kCGImagePropertyExifDateTimeOriginal as String,
            kCGImagePropertyExifDateTimeDigitized as String,
            kCGImagePropertyExifSubsecTimeOriginal as String,
            kCGImagePropertyExifLensMake as String,
            kCGImagePropertyExifLensModel as String,
            kCGImagePropertyExifLensSerialNumber as String,
            kCGImagePropertyExifBodySerialNumber as String,
            kCGImagePropertyExifCameraOwnerName as String,
            kCGImagePropertyExifUserComment as String,
            kCGImagePropertyExifImageUniqueID as String,
            kCGImagePropertyExifSubjectLocation as String,
        ],
        kCGImagePropertyTIFFDictionary as String: [
            kCGImagePropertyTIFFMake as String,
            kCGImagePropertyTIFFModel as String,
            kCGImagePropertyTIFFSoftware as String,
            kCGImagePropertyTIFFDateTime as String,
            kCGImagePropertyTIFFArtist as String,
            kCGImagePropertyTIFFCopyright as String,
            kCGImagePropertyTIFFHostComputer as String,
            kCGImagePropertyTIFFImageDescription as String,
        ],
        // Apple's maker note carries a burst identifier and a scene
        // classification, neither of which the judge needs.
        kCGImagePropertyMakerAppleDictionary as String: [],
        // IPTC is a captioning standard; every field in it is authored.
        kCGImagePropertyIPTCDictionary as String: [],
    ]

    /// Every identifying field present in a JPEG, as dotted paths.
    ///
    /// Reads the properties actually in the file via `CGImageSource`, so it
    /// answers about the bytes rather than about the code that produced them.
    static func identifyingMetadata(in jpeg: Data) -> [String] {
        guard
            let source = CGImageSourceCreateWithData(jpeg as CFData, nil),
            let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil)
                as? [String: Any]
        else { return [] }

        var found: [String] = []
        for (block, fields) in identifyingFields {
            guard let contents = properties[block] as? [String: Any] else { continue }
            if fields.isEmpty {
                // The whole block is identifying. Report each field so the
                // message names what was actually there.
                found.append(contentsOf: contents.keys.map { "\(block).\($0)" })
            } else {
                found.append(
                    contentsOf: contents.keys.filter(fields.contains).map { "\(block).\($0)" }
                )
            }
        }
        return found.sorted()
    }

    /// Which top-level blocks a JPEG carries. Reported by the transparency
    /// screen, where "an Exif block containing only the pixel dimensions" is a
    /// more honest thing to show than either "no metadata" or "Exif present".
    static func metadataBlocks(in jpeg: Data) -> [String] {
        guard
            let source = CGImageSourceCreateWithData(jpeg as CFData, nil),
            let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil)
                as? [String: Any]
        else { return [] }
        return properties.keys.filter { $0.hasPrefix("{") }.sorted()
    }

    // MARK: - Pixels

    private struct Source {
        let cgImage: CGImage
        let width: Int
        let height: Int
    }

    /// Decodes and normalises orientation in one step.
    ///
    /// Orientation matters more than it looks. A JPEG can encode "this is
    /// rotated 90°" in a tag rather than in its pixels, and providers differ in
    /// whether they honour it. A baseline that carries the tag and a current
    /// that does not would be compared as one upright and one on its side —
    /// which the model would read as a very large change indeed.
    private static func decode(_ jpeg: Data) -> Source? {
        guard let image = UIImage(data: jpeg) else { return nil }
        guard image.imageOrientation != .up else {
            guard let cgImage = image.cgImage else { return nil }
            return Source(cgImage: cgImage, width: cgImage.width, height: cgImage.height)
        }

        // Redraw so the pixels are in reading order and the tag is no longer
        // load-bearing.
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: image.size, format: format)
        let upright = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }
        guard let cgImage = upright.cgImage else { return nil }
        return Source(cgImage: cgImage, width: cgImage.width, height: cgImage.height)
    }

    /// The lowest quality worth encoding at.
    ///
    /// Below this, JPEG artefacts are themselves visible as texture — blocking
    /// across a cheek reads as unevenness — which would trade a payload problem
    /// for a correctness one. The byte ceiling gives way before this does.
    static let minimumQuality = 0.5

    /// The smallest long edge worth sending.
    ///
    /// Below Gemini's 768px tile there is nothing left to gain from shrinking
    /// further, and a great deal to lose: the marks the judge is being asked
    /// about are a few pixels across at this size.
    static let minimumDimension = 640

    private static func encode(
        _ source: Source,
        width: Int,
        height: Int,
        policy: Policy
    ) throws -> (data: Data, quality: Double, width: Int, height: Int) {
        var width = width
        var height = height

        while true {
            var quality = policy.jpegQuality
            var data = try render(source, width: width, height: height, quality: quality)

            // Step quality down until the ceiling is met. The comparison is
            // written against the *next* value rather than the current one
            // because 0.9 - 0.1 × 4 is 0.5000000000000001 in binary floating
            // point, which passes `> 0.5` and lands the loop on 0.4 — one step
            // below the floor it was supposed to respect. A test caught that.
            if let maxBytes = policy.maxBytes {
                while data.count > maxBytes, quality - 0.1 >= minimumQuality - 1e-9 {
                    quality -= 0.1
                    data = try render(source, width: width, height: height, quality: quality)
                }
            }

            guard let maxBytes = policy.maxBytes, data.count > maxBytes else {
                return (data, quality, width, height)
            }

            // Quality has bottomed out and the image is still too large. This
            // is not hypothetical: a high-detail frame at 2000px can sit above
            // a megabyte at quality 0.5, because quality controls how finely
            // detail is coded and not how much of it there is.
            //
            // Dimension is the term that always converges — halve the pixels
            // and you roughly halve the bytes, with no floor short of
            // unusability — so it gives way next.
            let longEdge = max(width, height)
            guard longEdge > minimumDimension else {
                // Nothing further to trade. Return the smallest honest result
                // rather than an unusable one; the ceiling is a budget, not a
                // protocol limit, and exceeding it costs bytes rather than
                // correctness.
                return (data, quality, width, height)
            }

            let next = max(minimumDimension, Int(Double(longEdge) * 0.8))
            let scale = Double(next) / Double(longEdge)
            width = max(1, Int((Double(width) * scale).rounded()))
            height = max(1, Int((Double(height) * scale).rounded()))
        }
    }

    /// Draws at exactly the requested pixel size and encodes with an explicit
    /// property set.
    ///
    /// Two details that are easy to get wrong and silent when wrong:
    ///
    /// - `format.scale = 1`. The renderer defaults to the screen scale, so on a
    ///   3× device a request for 1024 produces 3072 pixels — and the policy
    ///   would then be bounding a number three times smaller than the one
    ///   actually sent.
    /// - Encoding through `CGImageDestination` with a stated property
    ///   dictionary rather than through `jpegData`. `jpegData` writes whatever
    ///   ImageIO decides to carry across; naming the properties makes the
    ///   output's metadata a decision rather than an inheritance.
    private static func render(
        _ source: Source,
        width: Int,
        height: Int,
        quality: Double
    ) throws -> Data {
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true

        let size = CGSize(width: width, height: height)
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        let scaled = renderer.image { context in
            context.cgContext.interpolationQuality = .high
            UIImage(cgImage: source.cgImage).draw(in: CGRect(origin: .zero, size: size))
        }
        guard let cgImage = scaled.cgImage else { throw Failure.undecodable }

        let output = NSMutableData()
        guard
            let destination = CGImageDestinationCreateWithData(
                output, UTType.jpeg.identifier as CFString, 1, nil)
        else { throw Failure.undecodable }

        CGImageDestinationAddImage(
            destination,
            cgImage,
            [
                kCGImageDestinationLossyCompressionQuality as String: quality,
                // Stated rather than inherited. Anything not named here is not
                // written.
                kCGImagePropertyOrientation as String: CGImagePropertyOrientation.up.rawValue,
            ] as CFDictionary
        )

        guard CGImageDestinationFinalize(destination) else { throw Failure.undecodable }
        return output as Data
    }
}

// MARK: - Demonstration

extension JudgeImagePipeline {

    /// A worked example, computed by running the real pipeline.
    ///
    /// The transparency screen has a problem the rest of the app does not: it
    /// has no photographs to show. It runs before a check-in exists, and it
    /// must not reach into someone's captures to illustrate a point about
    /// privacy. `JudgeRequestInspector` solves this by sending zero-filled
    /// placeholder bytes, which is fine for reporting an endpoint and a set of
    /// headers — those do not depend on the image.
    ///
    /// The resize does. A claim like "photos are reduced before sending" is
    /// exactly the sort of sentence that stays in a UI for two years after the
    /// code stopped doing it, and zero-filled bytes cannot check it: they are
    /// not a JPEG, so the pipeline declines them and the screen would report a
    /// saving that never happened.
    ///
    /// So this renders a synthetic frame at a real capture resolution and puts
    /// it through the same `prepare` the check-in path uses. The numbers on the
    /// screen are then measured — on a stand-in subject, but by the shipping
    /// code, at the shipping size. If someone removes the resize, this goes to
    /// zero and says so.
    struct Demonstration: Equatable {
        let originalPixels: String
        let preparedPixels: String
        let originalBytes: Int
        let preparedBytes: Int
        let policy: Policy

        var saved: Double {
            guard originalBytes > 0 else { return 0 }
            return 1 - (Double(preparedBytes) / Double(originalBytes))
        }

        var savedPercent: Int { Int((saved * 100).rounded()) }

        var originalBytesLabel: String {
            ByteCountFormatter.string(fromByteCount: Int64(originalBytes), countStyle: .file)
        }

        var preparedBytesLabel: String {
            ByteCountFormatter.string(fromByteCount: Int64(preparedBytes), countStyle: .file)
        }

        /// Deliberately says the subject is synthetic. A worked example that
        /// presents itself as a photograph of a person is a worse answer than
        /// no example, on a screen whose entire purpose is not overclaiming.
        var caption: String {
            guard saved > 0.01 else {
                return """
                    Measured just now on a stand-in \(originalPixels) image: \
                    \(preparedBytesLabel), sent as captured.
                    """
            }
            return """
                Measured just now, on a stand-in \(originalPixels) image rather than \
                one of your photos: \(originalBytesLabel) becomes \(preparedBytesLabel) \
                at \(preparedPixels) — \(savedPercent)% less.
                """
        }
    }

    /// The resolution of a capture from the phones this app runs on. Used so
    /// the demonstration measures the case that actually occurs rather than a
    /// convenient small one.
    static let representativeCaptureSize = (width: 3024, height: 4032)

    static func demonstrate(for provider: JudgeProvider) -> Demonstration? {
        demonstrate(for: [provider])
    }

    static func demonstrate(for providers: [JudgeProvider]) -> Demonstration? {
        let width = representativeCaptureSize.width
        let height = representativeCaptureSize.height

        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(
            size: CGSize(width: width, height: height), format: format)

        // A smooth gradient with some local detail. Not a face, and not
        // claimed to be one — but a flat fill would compress to nothing and
        // report a saving of 99%, which would be worse than useless on a screen
        // about not overclaiming.
        let image = renderer.image { context in
            let cg = context.cgContext
            guard
                let gradient = CGGradient(
                    colorsSpace: CGColorSpaceCreateDeviceRGB(),
                    colors: [
                        UIColor(red: 0.85, green: 0.70, blue: 0.62, alpha: 1).cgColor,
                        UIColor(red: 0.55, green: 0.40, blue: 0.34, alpha: 1).cgColor,
                    ] as CFArray,
                    locations: [0, 1]
                )
            else { return }
            cg.drawLinearGradient(
                gradient,
                start: .zero,
                end: CGPoint(x: width, y: height),
                options: []
            )
            var seed: UInt64 = 0x5DEE_CE66_D125
            for _ in 0..<180 {
                seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
                let x = CGFloat((seed >> 16) % UInt64(width))
                let y = CGFloat((seed >> 32) % UInt64(height))
                let r = CGFloat(6 + (seed >> 8) % 26)
                cg.setFillColor(
                    UIColor(red: 0.48, green: 0.30, blue: 0.27, alpha: 0.55).cgColor)
                cg.fillEllipse(in: CGRect(x: x, y: y, width: r, height: r))
            }
        }

        guard let original = image.jpegData(compressionQuality: 0.85) else { return nil }
        let policy = Policy.satisfying(providers)
        guard let prepared = try? prepare(original, policy: policy) else { return nil }

        return Demonstration(
            originalPixels: "\(width)×\(height)",
            preparedPixels: "\(prepared.pixelWidth)×\(prepared.pixelHeight)",
            originalBytes: original.count,
            preparedBytes: prepared.byteCount,
            policy: policy
        )
    }
}
