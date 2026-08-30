import CoreGraphics
import ImageIO
import UIKit
import UniformTypeIdentifiers
import XCTest

@testable import Axis

/// What leaves the device, measured.
///
/// The claims in `JudgeImagePipeline` are quantitative — "a 24Mpx upload is
/// resampled down to under 2Mpx at the far end" — so the tests are too. Every
/// assertion here is on the bytes and the pixel dimensions actually produced,
/// not on whether a function was called.
final class JudgeImagePipelineTests: XCTestCase {

    // MARK: - Fixtures

    /// A JPEG at exactly the requested pixel size.
    ///
    /// `SyntheticSubject` renders at the screen scale, so asking it for 512
    /// yields 1536 pixels on a 3× device. That is useful for exercising the
    /// downscale path but useless for asserting an exact dimension, so this
    /// pins scale to 1.
    private func jpeg(width: Int, height: Int, quality: CGFloat = 0.9) -> Data {
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(
            size: CGSize(width: width, height: height), format: format)
        let image = renderer.image { context in
            // Noise rather than a flat fill. A flat image compresses to almost
            // nothing, which would make every byte-count assertion vacuous.
            var generator = SyntheticSubject.Seeded(seed: 7)
            let cell = 8
            for y in stride(from: 0, to: height, by: cell) {
                for x in stride(from: 0, to: width, by: cell) {
                    let value = CGFloat(generator.next() % 256) / 255
                    context.cgContext.setFillColor(
                        red: value, green: value * 0.8, blue: value * 0.7, alpha: 1)
                    context.cgContext.fill(
                        CGRect(x: x, y: y, width: cell, height: cell))
                }
            }
        }
        return image.jpegData(compressionQuality: quality)!
    }

    /// A JPEG that compresses like a photograph rather than like static.
    ///
    /// The noise fixture above is the worst case JPEG can face — every 8×8
    /// block uncorrelated with its neighbours — and it is the right fixture for
    /// testing a ceiling. It is the wrong fixture for asserting how much a real
    /// capture sheds, because a face is mostly smooth gradient with detail in a
    /// few places, and that is what the numbers in `JudgeImagePipeline` are
    /// about. Both fixtures appear below, each where it belongs.
    private func photographicJPEG(width: Int, height: Int) -> Data {
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(
            size: CGSize(width: width, height: height), format: format)
        let image = renderer.image { context in
            let cg = context.cgContext
            let space = CGColorSpaceCreateDeviceRGB()
            let gradient = CGGradient(
                colorsSpace: space,
                colors: [
                    UIColor(red: 0.86, green: 0.71, blue: 0.62, alpha: 1).cgColor,
                    UIColor(red: 0.62, green: 0.45, blue: 0.38, alpha: 1).cgColor,
                ] as CFArray,
                locations: [0, 1]
            )!
            cg.drawLinearGradient(
                gradient,
                start: .zero,
                end: CGPoint(x: width, y: height),
                options: []
            )
            // A handful of marks, the way a cheek has a handful of marks.
            var generator = SyntheticSubject.Seeded(seed: 11)
            for _ in 0..<24 {
                let x = CGFloat(generator.next() % UInt64(width))
                let y = CGFloat(generator.next() % UInt64(height))
                let r = CGFloat(4 + generator.next() % 12)
                cg.setFillColor(
                    UIColor(red: 0.5, green: 0.3, blue: 0.28, alpha: 0.7).cgColor)
                cg.fillEllipse(in: CGRect(x: x, y: y, width: r, height: r))
            }
        }
        return image.jpegData(compressionQuality: 0.9)!
    }

    private func pixelSize(of data: Data) -> (width: Int, height: Int)? {
        guard
            let source = CGImageSourceCreateWithData(data as CFData, nil),
            let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil)
                as? [String: Any],
            let width = properties[kCGImagePropertyPixelWidth as String] as? Int,
            let height = properties[kCGImagePropertyPixelHeight as String] as? Int
        else { return nil }
        return (width, height)
    }

    // MARK: - Downscaling

    func testALargeImageIsReducedToThePolicyLongEdge() throws {
        let original = jpeg(width: 3024, height: 4032)  // a 12Mpx portrait frame
        let prepared = try JudgeImagePipeline.prepare(original, policy: .gemini)

        XCTAssertEqual(prepared.longEdge, JudgeImagePipeline.Policy.gemini.maxDimension)
        XCTAssertEqual(prepared.pixelHeight, 1024)
        // Aspect ratio preserved: 3024/4032 = 0.75, so 1024 * 0.75 = 768.
        XCTAssertEqual(prepared.pixelWidth, 768)

        let actual = try XCTUnwrap(pixelSize(of: prepared.data))
        XCTAssertEqual(actual.width, prepared.pixelWidth, "reported size must match the bytes")
        XCTAssertEqual(actual.height, prepared.pixelHeight)
    }

    /// The headline claim, stated as a number, on a photograph-like frame.
    func testTheReductionIsLargeEnoughToBeWorthDoing() throws {
        let original = photographicJPEG(width: 3024, height: 4032)
        let prepared = try JudgeImagePipeline.prepare(original, policy: .gemini)

        XCTAssertLessThan(
            prepared.byteCount, original.count / 4,
            """
            A 12Mpx frame reduced to a 1024px long edge should shed most of its \
            bytes. Original \(original.count), prepared \(prepared.byteCount).
            """
        )
        XCTAssertGreaterThan(prepared.bytesSaved, 0.75)
        XCTAssertTrue(prepared.wasResampled)
    }

    /// And the honest bound on the same claim.
    ///
    /// On pure noise — every block uncorrelated, the worst case JPEG can be
    /// given — the same reduction sheds far less, because there is no
    /// redundancy left to remove. The saving is real but it is not uniform, and
    /// a test that only ever ran on the friendly fixture would be quoting a
    /// best case as though it were a floor.
    func testTheReductionIsSmallerOnIncompressibleDetail() throws {
        let original = jpeg(width: 3024, height: 4032)
        let prepared = try JudgeImagePipeline.prepare(original, policy: .gemini)

        XCTAssertGreaterThan(prepared.bytesSaved, 0.3)
        XCTAssertLessThanOrEqual(
            prepared.byteCount, JudgeImagePipeline.Policy.gemini.maxBytes!,
            "the ceiling is what makes the worst case bounded at all")
    }

    func testTheByteCeilingIsMetByLoweringQualityFirst() throws {
        let original = photographicJPEG(width: 4000, height: 4000)
        let policy = JudgeImagePipeline.Policy(
            maxDimension: 2000, jpegQuality: 0.95, maxBytes: 120_000)
        let prepared = try JudgeImagePipeline.prepare(original, policy: policy)

        XCTAssertLessThanOrEqual(prepared.byteCount, policy.maxBytes!)
        XCTAssertLessThan(
            prepared.quality, policy.jpegQuality,
            "quality is the first term to give")
    }

    /// The case that made the ceiling real rather than aspirational.
    ///
    /// On incompressible detail, quality bottoms out at the artefact floor with
    /// the image still over budget — quality controls how finely detail is
    /// coded, not how much of it there is. Dimension is the term that always
    /// converges, so it gives way next.
    func testTheCeilingFallsBackToShrinkingWhenQualityBottomsOut() throws {
        let original = jpeg(width: 4000, height: 4000, quality: 1.0)
        // The ceiling that ships, not a contrived one: 900KB is what the Gemini
        // policy sets, and at 2000px this fixture sits above a megabyte even
        // at the quality floor.
        let policy = JudgeImagePipeline.Policy(
            maxDimension: 2000, jpegQuality: 0.95, maxBytes: 900_000)
        let prepared = try JudgeImagePipeline.prepare(original, policy: policy)

        XCTAssertLessThanOrEqual(prepared.byteCount, policy.maxBytes!)
        XCTAssertLessThan(
            prepared.longEdge, policy.maxDimension,
            "the image had to come down in size, not only in quality")
        XCTAssertGreaterThanOrEqual(
            prepared.longEdge, JudgeImagePipeline.minimumDimension,
            "but never below the size at which the marks stop being visible")
    }

    /// The floor on that stepping. Below 0.5 the artefacts are visible as
    /// texture, which would trade a byte problem for a correctness one.
    /// Both floors hold against a ceiling that cannot be met at all.
    ///
    /// The quality floor specifically: `0.9 - 0.1 × 4` is `0.5000000000000001`
    /// in binary floating point, so a loop guarded on `quality > 0.5` takes one
    /// more step and lands on 0.4. This test is the reason the guard is written
    /// against the next value instead.
    func testNeitherFloorIsCrossedByAnUnmeetableCeiling() throws {
        let original = jpeg(width: 2000, height: 2000, quality: 1.0)
        let impossible = JudgeImagePipeline.Policy(
            maxDimension: 2000, jpegQuality: 0.9, maxBytes: 10)
        let prepared = try JudgeImagePipeline.prepare(original, policy: impossible)

        XCTAssertGreaterThanOrEqual(prepared.quality, JudgeImagePipeline.minimumQuality)
        XCTAssertGreaterThanOrEqual(prepared.longEdge, JudgeImagePipeline.minimumDimension)
        XCTAssertGreaterThan(
            prepared.byteCount, impossible.maxBytes!,
            "an unmeetable ceiling is exceeded rather than met by destroying the image")
    }

    // MARK: - Leaving small images alone

    func testAnImageAlreadyInsideThePolicyIsNotReEncoded() throws {
        let original = jpeg(width: 600, height: 800)
        let prepared = try JudgeImagePipeline.prepare(original, policy: .gemini)

        XCTAssertEqual(
            prepared.data, original,
            "a pointless re-encode is a generational quality loss for nothing")
        XCTAssertFalse(prepared.wasResampled)
        XCTAssertEqual(prepared.bytesSaved, 0)
    }

    func testASmallImageIsNeverUpscaled() throws {
        let original = jpeg(width: 320, height: 240)
        let prepared = try JudgeImagePipeline.prepare(original, policy: .anthropic)

        XCTAssertEqual(prepared.pixelWidth, 320)
        XCTAssertEqual(prepared.pixelHeight, 240)
    }

    // MARK: - Symmetry

    /// The invariant the pair type exists to carry.
    func testAMismatchedPairIsBroughtOntoOneGrid() throws {
        // A baseline from an older device and a current from a new one.
        let baseline = jpeg(width: 640, height: 853)
        let current = jpeg(width: 3024, height: 4032)

        let pair = try JudgeImagePipeline.prepare(
            baseline: baseline, current: current, policy: .gemini)

        XCTAssertTrue(pair.isSymmetric)
        XCTAssertEqual(pair.baseline.pixelWidth, pair.current.pixelWidth)
        XCTAssertEqual(pair.baseline.pixelHeight, pair.current.pixelHeight)
    }

    /// Matching downward, never upward. Upscaling the 640px baseline to meet
    /// the 3024px current would invent detail, and interpolation artefacts read
    /// as texture.
    func testThePairMatchesDownToTheSmallerImage() throws {
        let baseline = jpeg(width: 640, height: 853)
        let current = jpeg(width: 3024, height: 4032)

        let pair = try JudgeImagePipeline.prepare(
            baseline: baseline, current: current, policy: .gemini)

        XCTAssertEqual(pair.baseline.longEdge, 853, "the smaller image is untouched")
        XCTAssertFalse(pair.baseline.wasResampled)
        XCTAssertEqual(pair.current.longEdge, 853, "the larger comes down to meet it")
        XCTAssertTrue(pair.current.wasResampled)
    }

    func testThePolicyStillCapsAPairOfLargeImages() throws {
        let baseline = jpeg(width: 3024, height: 4032)
        let current = jpeg(width: 3024, height: 4032)

        let pair = try JudgeImagePipeline.prepare(
            baseline: baseline, current: current, policy: .gemini)

        XCTAssertEqual(pair.baseline.longEdge, 1024)
        XCTAssertEqual(pair.current.longEdge, 1024)
        XCTAssertTrue(pair.isSymmetric)
    }

    /// Two images with the same long edge but opposite orientation are not the
    /// same framing. Forcing them onto one grid would distort one of them, so
    /// the pipeline refuses rather than guessing.
    func testOppositeOrientationsAreRefusedRatherThanDistorted() {
        let portrait = jpeg(width: 768, height: 1024)
        let landscape = jpeg(width: 1024, height: 768)

        XCTAssertThrowsError(
            try JudgeImagePipeline.prepare(
                baseline: portrait, current: landscape, policy: .gemini)
        ) { error in
            guard case JudgeImagePipeline.Failure.asymmetric = error else {
                return XCTFail("expected .asymmetric, got \(error)")
            }
        }
    }

    func testUndecodableDataIsReportedRatherThanCrashed() {
        let garbage = Data("not a jpeg".utf8)
        XCTAssertThrowsError(try JudgeImagePipeline.prepare(garbage, policy: .gemini)) {
            XCTAssertEqual($0 as? JudgeImagePipeline.Failure, .undecodable)
        }
    }

    // MARK: - Metadata

    /// The guarantee, asserted against the bytes rather than the code path.
    func testPreparedImagesCarryNoIdentifyingMetadata() throws {
        let original = jpeg(width: 3024, height: 4032)
        let prepared = try JudgeImagePipeline.prepare(original, policy: .gemini)
        let found = JudgeImagePipeline.identifyingMetadata(in: prepared.data)

        XCTAssertTrue(
            found.isEmpty,
            "The prepared image carries \(found). None of it should leave the device.")
    }

    /// Why the check is on fields rather than on blocks.
    ///
    /// `UIImage.jpegData` writes an `{Exif}` and a `{TIFF}` dictionary into
    /// every file it makes. A check that rejected the presence of those blocks
    /// would fail on this perfectly clean image — and the natural fix, allowing
    /// the block, would then pass on one carrying GPS.
    func testAnOrdinaryEncodeCarriesStructuralBlocksButNoIdentifyingFields() {
        let plain = jpeg(width: 200, height: 200)

        XCTAssertFalse(
            JudgeImagePipeline.metadataBlocks(in: plain).isEmpty,
            "the blocks are there — that is the point")
        XCTAssertTrue(
            JudgeImagePipeline.identifyingMetadata(in: plain).isEmpty,
            "but they contain only pixel dimensions, colour space and resolution")
    }

    /// The detector has to be able to see metadata, or the test above proves
    /// nothing at all. This builds a JPEG deliberately carrying GPS, a capture
    /// timestamp and a device model, and confirms each is caught — then confirms
    /// the pipeline removes them.
    ///
    /// The two halves only mean something together: a detector that sees
    /// nothing would pass the cleanliness test on any input.
    func testTheDetectorSeesMetadataAndThePipelineRemovesIt() throws {
        let withMetadata = try taggedJPEG()

        let found = JudgeImagePipeline.identifyingMetadata(in: withMetadata)
        XCTAssertTrue(found.contains("{GPS}.Latitude"), "\(found)")
        XCTAssertTrue(found.contains("{GPS}.Longitude"), "\(found)")
        XCTAssertTrue(found.contains("{Exif}.DateTimeOriginal"), "\(found)")
        XCTAssertTrue(found.contains("{TIFF}.Model"), "\(found)")

        let scrubbed = try JudgeImagePipeline.prepare(
            withMetadata,
            policy: JudgeImagePipeline.Policy(
                maxDimension: 100, jpegQuality: 0.85, maxBytes: nil)
        )
        XCTAssertTrue(
            JudgeImagePipeline.identifyingMetadata(in: scrubbed.data).isEmpty,
            "\(JudgeImagePipeline.identifyingMetadata(in: scrubbed.data))")
    }

    /// The trap this guards against: an image already small enough is returned
    /// untouched, which is right for quality and wrong for metadata. A tagged
    /// 200px photograph would sail through every policy in the app.
    func testASmallImageIsStillScrubbedEvenThoughItIsNotResized() throws {
        let withMetadata = try taggedJPEG()
        let prepared = try JudgeImagePipeline.prepare(withMetadata, policy: .gemini)

        XCTAssertTrue(
            JudgeImagePipeline.identifyingMetadata(in: prepared.data).isEmpty,
            """
            A small tagged image was passed through unchanged: \
            \(JudgeImagePipeline.identifyingMetadata(in: prepared.data))
            """
        )
    }

    /// A 200×200 JPEG carrying GPS, a capture time and a device model.
    private func taggedJPEG() throws -> Data {
        let plain = jpeg(width: 200, height: 200)
        let source = try XCTUnwrap(CGImageSourceCreateWithData(plain as CFData, nil))
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))

        let tagged = NSMutableData()
        let destination = try XCTUnwrap(
            CGImageDestinationCreateWithData(
                tagged, UTType.jpeg.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(
            destination,
            image,
            [
                kCGImagePropertyGPSDictionary as String: [
                    kCGImagePropertyGPSLatitude as String: 37.3349,
                    kCGImagePropertyGPSLongitude as String: 122.0090,
                ],
                kCGImagePropertyExifDictionary as String: [
                    kCGImagePropertyExifDateTimeOriginal as String: "2026:08:30 09:41:00"
                ],
                kCGImagePropertyTIFFDictionary as String: [
                    kCGImagePropertyTIFFModel as String: "iPhone 17 Pro",
                    kCGImagePropertyTIFFMake as String: "Apple",
                ],
            ] as CFDictionary
        )
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return tagged as Data
    }

    // MARK: - Request integration

    func testPreparingARequestReplacesTheImagesAndNothingElse() throws {
        let request = CompareRequest(
            baselineJPEG: jpeg(width: 3024, height: 4032),
            currentJPEG: jpeg(width: 3024, height: 4032),
            target: "Left cheek",
            goal: .decrease,
            daysApart: 14
        )

        let (prepared, pair) = JudgeImagePipeline.prepare(request, for: .gemini)
        let reported = try XCTUnwrap(pair)

        XCTAssertEqual(prepared.target, request.target)
        XCTAssertEqual(prepared.goal, request.goal)
        XCTAssertEqual(prepared.daysApart, request.daysApart)
        XCTAssertEqual(prepared.baselineJPEG, reported.baseline.data)
        XCTAssertEqual(prepared.currentJPEG, reported.current.data)
        XCTAssertLessThan(prepared.baselineJPEG.count, request.baselineJPEG.count)
    }

    /// A pair that cannot be prepared is still a pair worth judging. Refusing
    /// the comparison because an optimisation did not apply would trade a real
    /// answer for a hypothetical saving.
    func testAnUnpreparableRequestPassesThroughUnchanged() {
        let request = CompareRequest(
            baselineJPEG: Data("not a jpeg".utf8),
            currentJPEG: Data("also not".utf8),
            target: "Chin",
            goal: .decrease,
            daysApart: nil
        )

        let (prepared, pair) = JudgeImagePipeline.prepare(request, for: .gemini)

        XCTAssertNil(pair)
        XCTAssertEqual(prepared.baselineJPEG, request.baselineJPEG)
        XCTAssertEqual(prepared.currentJPEG, request.currentJPEG)
    }

    // MARK: - Reporting

    func testTheSummaryStatesConcreteNumbers() throws {
        let pair = try JudgeImagePipeline.prepare(
            baseline: jpeg(width: 3024, height: 4032),
            current: jpeg(width: 3024, height: 4032),
            policy: .gemini
        )

        let summary = pair.summary
        XCTAssertTrue(summary.contains("768×1024"), summary)
        XCTAssertTrue(summary.contains("%"), summary)
        XCTAssertFalse(
            summary.lowercased().contains("optimis"),
            "\"optimised\" tells a person nothing they can check")
    }

    func testTheSummaryDoesNotClaimASavingWhenThereIsNone() throws {
        let pair = try JudgeImagePipeline.prepare(
            baseline: jpeg(width: 400, height: 400),
            current: jpeg(width: 400, height: 400),
            policy: .gemini
        )

        XCTAssertTrue(pair.summary.contains("as captured"), pair.summary)
        XCTAssertEqual(pair.bytesSaved, 0, accuracy: 0.001)
    }

    // MARK: - Per-provider policy

    /// Each ceiling is derived from that provider's documented resampling, so
    /// a change to one of these numbers should be a deliberate act with a
    /// source, not a tidy-up.
    func testEachProviderGetsItsOwnDocumentedCeiling() {
        XCTAssertEqual(JudgeImagePipeline.Policy.forProvider(.gemini).maxDimension, 1024)
        XCTAssertEqual(JudgeImagePipeline.Policy.forProvider(.anthropic).maxDimension, 1568)
        XCTAssertEqual(JudgeImagePipeline.Policy.forProvider(.openAI).maxDimension, 1536)

        for provider in JudgeProvider.allCases {
            let policy = JudgeImagePipeline.Policy.forProvider(provider)
            XCTAssertGreaterThan(policy.maxDimension, 768, "\(provider): below every tile grid")
            XCTAssertLessThanOrEqual(policy.maxDimension, 2048, "\(provider): above every cap")
            XCTAssertNotNil(policy.maxBytes, "\(provider): an unbounded payload is not a policy")
        }
    }

    /// Every synthetic pair the trials use survives preparation with its
    /// symmetry intact. These are the exact pairs the live experiments send, so
    /// a regression here would silently change what those measure.
    func testEveryTrialPairSurvivesPreparation() throws {
        let pairs: [(String, (Data, Data))] = [
            ("illumination", SyntheticSubject.illuminationPair()),
            ("distance", SyntheticSubject.distancePair()),
            ("pose", SyntheticSubject.posePair()),
            ("colourTemperature", SyntheticSubject.colourTemperaturePair()),
            ("expression", SyntheticSubject.expressionPair()),
            ("skinState", SyntheticSubject.skinStatePair()),
            ("encoding", SyntheticSubject.encodingPair()),
            ("identical", SyntheticSubject.identicalPair()),
            ("realChange", SyntheticSubject.realChangePair()),
        ]

        for (name, (baseline, current)) in pairs {
            let prepared = try JudgeImagePipeline.prepare(
                baseline: baseline, current: current, policy: .gemini)
            XCTAssertTrue(prepared.isSymmetric, "\(name) came out asymmetric")
            XCTAssertTrue(
                JudgeImagePipeline.identifyingMetadata(in: prepared.current.data).isEmpty,
                "\(name) carried metadata")
        }
    }
}

/// The worked example the transparency screen shows.
///
/// Split from the pipeline's own tests because what is being checked is
/// different: not that the pipeline works, but that the screen's numbers are
/// produced by running it rather than written beside it.
final class JudgeImageDemonstrationTests: XCTestCase {

    func testTheDemonstrationMeasuresARealCaptureSize() throws {
        let demo = try XCTUnwrap(JudgeImagePipeline.demonstrate(for: .gemini))

        XCTAssertEqual(demo.originalPixels, "3024×4032")
        XCTAssertEqual(demo.preparedPixels, "768×1024")
        XCTAssertGreaterThan(demo.originalBytes, demo.preparedBytes)
    }

    /// The point of measuring rather than claiming: if the resize were removed,
    /// this number would go to zero and the screen would say so.
    func testTheReportedSavingIsSubstantialAndNotFabricated() throws {
        let demo = try XCTUnwrap(JudgeImagePipeline.demonstrate(for: .gemini))

        XCTAssertGreaterThan(demo.saved, 0.5)
        XCTAssertLessThan(
            demo.saved, 0.99,
            """
            A saving this large means the stand-in image compresses to nothing, \
            which would make the figure meaningless on a screen whose whole \
            purpose is not overclaiming.
            """
        )
        XCTAssertEqual(
            demo.savedPercent,
            Int((demo.saved * 100).rounded()),
            "the percentage shown must be the fraction measured")
    }

    /// A worked example presenting itself as a photograph of a person would be
    /// a worse answer than no example at all, on this screen of all screens.
    func testTheCaptionSaysTheSubjectIsSynthetic() throws {
        let demo = try XCTUnwrap(JudgeImagePipeline.demonstrate(for: .gemini))

        XCTAssertTrue(demo.caption.contains("stand-in"), demo.caption)
        XCTAssertTrue(
            demo.caption.contains("rather than one of your photos"), demo.caption)
        XCTAssertTrue(demo.caption.contains("Measured"), demo.caption)
    }

    func testEveryProviderCanBeDemonstrated() throws {
        for provider in JudgeProvider.allCases {
            let demo = try XCTUnwrap(
                JudgeImagePipeline.demonstrate(for: provider), "\(provider)")
            XCTAssertEqual(demo.policy, JudgeImagePipeline.Policy.forProvider(provider))
            XCTAssertGreaterThan(demo.saved, 0.3, "\(provider)")
        }
    }

    /// The screen lists what is not sent. Camera tags are on that list, so the
    /// list has to be true.
    func testTheExcludedListMentionsCameraTags() {
        XCTAssertTrue(
            JudgeRequestInspector.excluded.contains { $0.contains("camera tags") },
            "the resize is what makes this claim true; the claim should be made")
    }
}
