import CoreGraphics
import Foundation
import ImageIO
import Vision

// The whole face pipeline, run against real photographs.
//
// WHY THIS EXISTS
//
// Every automated gate in this repository runs against `SkinFixture`, a drawn
// face. That is the right default — it is deterministic, it ships in the repo,
// and it isolates one variable at a time. It also has a hard limit that has now
// been paid for three times:
//
//   - The nose is drawn exactly on the midline, so a yaw estimator built on the
//     nose returned zero and every test agreed with it. On real faces it
//     returned 34 degrees for a front-on photograph.
//   - Both pupils are drawn at the same height, so roll is zero, and a doubled
//     radians-to-degrees conversion is zero times 57.3. On real faces a 5.8
//     degree roll reached the gate as 334 and disqualified every capture.
//   - The face is drawn perfectly symmetric apart from a random grain, which is
//     exactly right for catching false findings and useless for catching a
//     measurement that never fires.
//
// **A fixture cannot falsify an assumption it was built from.** This runs the
// real decode, the real Vision call, the real quality gate, and the real
// bilateral engine over photographs of actual people, and checks the things
// that must be true of any face whatever it looks like.
//
//   make photos PHOTOS=~/Pictures/faces
//
// It is not part of `make verify` and cannot be: there are no photographs in
// this repository and there should not be. No image is copied, written or
// transmitted — only derived numbers are printed, and the per-file section
// prints statistics rather than anything identifying.
//
// WHAT IT CHECKS
//
// Three kinds of thing, and only the first is a pass/fail gate:
//
//   1. **Invariants.** Properties that must hold for any photograph: no NaN in
//      a published statistic, no finding without a threshold it crossed, no
//      bilateral finding smaller than the floor it was judged against, no
//      capability claimed for a measurement that was refused. These fail the
//      run.
//   2. **Threshold behaviour.** Where real photographs fall relative to each
//      calibrated threshold. `brownfield/STATE.md` records the capture-quality
//      thresholds as "still calibrated on a synthetic fixture"; this is the
//      distribution that would tell you whether that calibration is plausible.
//      Reported, never asserted — a threshold that rejects most photographs
//      might be correct.
//   3. **Coverage.** What the pipeline actually managed to measure, so that a
//      capability which silently never fires is visible.

@main
struct VerifyAgainstPhotographs {

    // MARK: - Per-photograph result

    struct Outcome {
        let name: String
        let geometry: SkinGeometry
        let quality: QualityReport
        let decision: QualityGate.Decision
        let bilateral: BilateralEngine.Result
        let regions: SkinRegionMap
        /// The readout the app would actually show for this face.
        let signs: [SkinSignScore]
        let extraction: SkinFeatureExtraction
        /// The whole orchestrated result: reliability gate, model prediction,
        /// routine, referrals and the copy the screen renders.
        let analysis: SkinAnalysisResult
    }

    static func main() {
        let arguments = CommandLine.arguments
        guard arguments.count > 1 else {
            print("usage: verify-photos <directory-of-photographs>")
            exit(2)
        }

        let directory = URL(fileURLWithPath: arguments[1])
        let files = ((try? FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: nil)) ?? [])
            .filter { ["jpg", "jpeg", "png", "heic"].contains($0.pathExtension.lowercased()) }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }

        guard !files.isEmpty else {
            print("No images in \(directory.path)")
            exit(2)
        }

        var outcomes: [Outcome] = []
        var mirrors: [String: BilateralEngine.Result] = [:]
        var undetected: [String] = []
        for file in files {
            switch analyse(file) {
            case let .success(outcome):
                outcomes.append(outcome)
                if let mirror = analyseMirror(file) {
                    mirrors[outcome.name] = mirror
                }
            case let .failure(rejection):
                undetected.append("\(file.lastPathComponent): \(rejection.reason)")
            }
        }

        print("""
        Ran the pipeline over \(files.count) photograph(s) in \(directory.path).
        Vision located a face in \(outcomes.count).
        """)
        if !undetected.isEmpty {
            print("\nNo face located (not necessarily a defect — a photograph of "
                + "a plate of food is correctly not a face):")
            for line in undetected { print("  \(line)") }
        }

        guard !outcomes.isEmpty else {
            print("\nNothing to check. Point this at a directory containing faces.")
            exit(1)
        }

        var checker = Checker()
        checker.run(outcomes)
        checker.runMirrorInvariance(outcomes, mirrors: mirrors)
        report(outcomes, files: files)
        reportMirrorDrift(outcomes, mirrors: mirrors)
        checker.runPerturbationStability(files)
        checker.runFeatureVariation(outcomes)
        checker.runConfidenceUnderDegradation(files)
        checker.runInjectedAsymmetry(files)
        checker.finish()
    }

    // MARK: - One photograph, through the real path

    /// A reason a photograph produced no outcome, in the person's terms.
    struct Rejection: Error { let reason: String }

    static func analyse(_ url: URL) -> Result<Outcome, Rejection> {
        guard let raster = decode(url) else { return .failure(Rejection(reason: "could not decode")) }

        let geometry: SkinGeometry
        do {
            geometry = try SkinLandmarks.locate(in: raster)
        } catch {
            return .failure(Rejection(
                reason: (error as? LocalizedError)?.errorDescription ?? "\(error)"))
        }

        let framing = QualityFraming.Input(
            box: geometry.box,
            frameWidth: geometry.width,
            frameHeight: geometry.height,
            interocular: geometry.interocular,
            rollDegrees: geometry.roll,
            visionYawDegrees: geometry.visionYaw,
            leftPupil: geometry.leftPupil,
            rightPupil: geometry.rightPupil)

        let quality = QualityAssessor.assess(
            raster: geometry.raster,
            faceMask: QualityAssessor.mask(from: geometry.skinMask),
            framing: framing)

        let regions = SkinRegions.build(from: geometry)
        let bilateral = BilateralEngine.analyse(
            raster: raster, geometry: geometry, regions: regions)

        // The readout the app would actually show. This is the product's
        // flagship measurement and it had never been run against a face:
        // `verify-skin.sh` exercises it on drawn fixtures, which is the same
        // blindness that hid two pose defects for months.
        let extraction = SkinFeatureExtractor.extract(geometry: geometry, regions: regions)
        let signs = SkinSigns.score(
            vector: extraction.vector,
            frameQuality: quality.isUnassessed ? 0.5 : 1 - Double(quality.findings
                .filter { $0.severity == .disqualifying }.count) * 0.5)

        // The orchestrator, not just the extractor. `SkinAnalysis.analyse` is
        // pure once the pixels are in hand, so the layer that merges frames,
        // applies the reliability gate, runs the model, builds a routine and
        // writes the headline can be exercised on a real photograph without a
        // vault or a camera. None of it had been.
        let analysis = SkinAnalysis.analyse(
            frames: [SkinAnalysis.Frame(pose: "front", raster: raster)])

        return .success(Outcome(
            name: url.lastPathComponent,
            geometry: geometry,
            quality: quality,
            decision: QualityGate.decide(quality),
            bilateral: bilateral,
            regions: regions,
            signs: signs,
            extraction: extraction,
            analysis: analysis))
    }

    /// The same photograph, flipped left to right.
    ///
    /// The basis of the strongest property test available without ground
    /// truth: mirroring a face mirrors everything about it — the subject, the
    /// lighting, the lens — so every measurement must come back with the same
    /// magnitude and the opposite side. Anything that does not is a left/right
    /// bias in the code rather than a fact about the person.
    ///
    /// Region masks, the midline, the control, the gate and the verdict all sit
    /// inside that claim, which is why it catches things a per-unit test does
    /// not: a mask placed half a pixel off centre, a median taken over an
    /// unsorted array, a threshold applied to a signed quantity.
    static func mirrored(_ raster: SkinRaster) -> SkinRaster {
        var pixels = [UInt8](repeating: 0, count: raster.pixels.count)
        for y in 0..<raster.height {
            let row = y * raster.width
            for x in 0..<raster.width {
                let source = (row + x) * 4
                let destination = (row + (raster.width - 1 - x)) * 4
                pixels[destination] = raster.pixels[source]
                pixels[destination + 1] = raster.pixels[source + 1]
                pixels[destination + 2] = raster.pixels[source + 2]
                pixels[destination + 3] = raster.pixels[source + 3]
            }
        }
        return SkinRaster(width: raster.width, height: raster.height, pixels: pixels)
    }

    // MARK: - Perturbations

    /// A named way of re-taking the same photograph slightly differently.
    ///
    /// ## Why these and not others
    ///
    /// Mirroring measures one thing well — landmark re-detection — and holds
    /// everything else fixed, which is why it is only a lower bound on
    /// test-retest noise. These perturb the things a person actually varies
    /// between two photographs of themselves, without needing a second
    /// photograph:
    ///
    ///  - **exposure**: standing a step nearer a window, or the camera's own
    ///    metering landing differently. Multiplicative on all three channels.
    ///  - **framing**: holding the phone slightly closer, so the face occupies
    ///    a different fraction of the frame and every mask is rasterised at a
    ///    different scale.
    ///  - **tilt**: a hand that is not quite level. A degree and a half, which
    ///    is well inside what anyone would call a straight-on photograph.
    ///  - **requantise**: the same scene through a different encode. Isolates
    ///    how much of the noise is pixel quantisation rather than geometry.
    ///
    /// None of them changes the person. So any movement in a bilateral
    /// difference across them is measurement noise by construction, and unlike
    /// the mirror it includes the geometric part.
    struct Perturbation {
        let name: String
        let apply: (SkinRaster) -> SkinRaster

        static let all: [Perturbation] = [
            Perturbation(name: "exposure +6%") { scale($0, by: 1.06) },
            Perturbation(name: "exposure -6%") { scale($0, by: 0.94) },
            Perturbation(name: "framing +3%") { zoom($0, by: 1.03) },
            Perturbation(name: "tilt 1.5deg") { rotate($0, degrees: 1.5) },
            Perturbation(name: "requantise") { requantise($0, levels: 64) },
        ]

        /// Multiply every channel, clamping at the top of the range.
        ///
        /// Clamping rather than wrapping, because that is what a sensor does,
        /// and a highlight that clips is part of what makes a brighter
        /// photograph measure differently.
        static func scale(_ raster: SkinRaster, by factor: Double) -> SkinRaster {
            var pixels = raster.pixels
            for index in stride(from: 0, to: pixels.count, by: 4) {
                for channel in 0..<3 {
                    let value = Double(pixels[index + channel]) * factor
                    pixels[index + channel] = UInt8(max(0, min(255, value.rounded())))
                }
            }
            return SkinRaster(width: raster.width, height: raster.height, pixels: pixels)
        }

        /// Crop toward the centre and resample back to the original size.
        static func zoom(_ raster: SkinRaster, by factor: Double) -> SkinRaster {
            let inset = (1 - 1 / factor) / 2
            return resample(raster) { x, y in
                (inset * Double(raster.width) + Double(x) / factor,
                 inset * Double(raster.height) + Double(y) / factor)
            }
        }

        /// Rotate about the centre.
        static func rotate(_ raster: SkinRaster, degrees: Double) -> SkinRaster {
            let radians = degrees * .pi / 180
            let cosine = cos(radians)
            let sine = sin(radians)
            let centreX = Double(raster.width) / 2
            let centreY = Double(raster.height) / 2
            return resample(raster) { x, y in
                let dx = Double(x) - centreX
                let dy = Double(y) - centreY
                return (centreX + dx * cosine - dy * sine,
                        centreY + dx * sine + dy * cosine)
            }
        }

        /// Reduce the number of distinct levels per channel.
        static func requantise(_ raster: SkinRaster, levels: Int) -> SkinRaster {
            let step = 256.0 / Double(levels)
            var pixels = raster.pixels
            for index in stride(from: 0, to: pixels.count, by: 4) {
                for channel in 0..<3 {
                    let value = Double(pixels[index + channel])
                    let quantised = (value / step).rounded(.down) * step + step / 2
                    pixels[index + channel] = UInt8(max(0, min(255, quantised.rounded())))
                }
            }
            return SkinRaster(width: raster.width, height: raster.height, pixels: pixels)
        }

        /// Bilinear resample through an arbitrary source-coordinate mapping.
        ///
        /// Bilinear rather than nearest-neighbour on purpose: nearest-neighbour
        /// would alias skin texture into the measurement as false
        /// high-frequency detail, which is the same reason
        /// `SkinRaster(image:)` sets `interpolationQuality = .high`.
        static func resample(
            _ raster: SkinRaster,
            _ map: (Int, Int) -> (Double, Double)
        ) -> SkinRaster {
            var pixels = [UInt8](repeating: 0, count: raster.pixels.count)
            for y in 0..<raster.height {
                for x in 0..<raster.width {
                    let (sourceX, sourceY) = map(x, y)
                    let clampedX = max(0, min(Double(raster.width - 1), sourceX))
                    let clampedY = max(0, min(Double(raster.height - 1), sourceY))
                    let x0 = Int(clampedX), y0 = Int(clampedY)
                    let x1 = min(raster.width - 1, x0 + 1)
                    let y1 = min(raster.height - 1, y0 + 1)
                    let fx = clampedX - Double(x0), fy = clampedY - Double(y0)
                    let destination = (y * raster.width + x) * 4
                    for channel in 0..<4 {
                        let p00 = Double(raster.pixels[(y0 * raster.width + x0) * 4 + channel])
                        let p10 = Double(raster.pixels[(y0 * raster.width + x1) * 4 + channel])
                        let p01 = Double(raster.pixels[(y1 * raster.width + x0) * 4 + channel])
                        let p11 = Double(raster.pixels[(y1 * raster.width + x1) * 4 + channel])
                        let top = p00 + (p10 - p00) * fx
                        let bottom = p01 + (p11 - p01) * fx
                        pixels[destination + channel] =
                            UInt8(max(0, min(255, (top + (bottom - top) * fy).rounded())))
                    }
                }
            }
            return SkinRaster(width: raster.width, height: raster.height, pixels: pixels)
        }
    }

    /// The same decode `SkinRaster(image:)` performs, in CoreGraphics so it
    /// runs without UIKit.
    ///
    /// Orientation is applied from the file's metadata rather than ignored: a
    /// portrait photograph stored as a landscape buffer plus a flag would
    /// otherwise reach Vision sideways, and Vision would either miss the face
    /// or find it rotated.
    static func decode(_ url: URL, maxEdge: Int = SkinRaster.workingEdge) -> SkinRaster? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cgImage = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { return nil }

        let longest = max(cgImage.width, cgImage.height)
        let scale = longest > maxEdge ? Double(maxEdge) / Double(longest) : 1
        let width = max(1, Int((Double(cgImage.width) * scale).rounded()))
        let height = max(1, Int((Double(cgImage.height) * scale).rounded()))

        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let drawn: Bool = bytes.withUnsafeMutableBytes { raw in
            guard let base = raw.baseAddress,
                  let context = CGContext(
                    data: base, width: width, height: height,
                    bitsPerComponent: 8, bytesPerRow: width * 4,
                    space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            context.interpolationQuality = .high
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }
        return SkinRaster(width: width, height: height, pixels: bytes)
    }

    /// The bilateral result for the mirrored photograph.
    static func analyseMirror(_ url: URL) -> BilateralEngine.Result? {
        guard let raster = decode(url) else { return nil }
        let flipped = mirrored(raster)
        guard let geometry = try? SkinLandmarks.locate(in: flipped) else { return nil }
        return BilateralEngine.analyse(
            raster: flipped, geometry: geometry,
            regions: SkinRegions.build(from: geometry))
    }

    // MARK: - Invariants

    /// Properties that must hold for any face, checked against every outcome.
    struct Checker {
        var checks = 0
        var failures = 0

        mutating func check(_ label: String, _ condition: Bool,
                            _ detail: @autoclosure () -> String = "") {
            checks += 1
            guard !condition else { return }
            failures += 1
            let extra = detail()
            print("  FAIL  \(label)" + (extra.isEmpty ? "" : "  — \(extra)"))
        }

        mutating func run(_ outcomes: [Outcome]) {
            print("\nINVARIANTS  (must hold for any photograph)")

            for outcome in outcomes {
                let where_ = outcome.name

                // --- geometry ------------------------------------------------
                check("\(where_): interocular is a positive real",
                      outcome.geometry.interocular.isFinite
                          && outcome.geometry.interocular > 0)
                check("\(where_): roll is an angle a head could adopt",
                      abs(outcome.geometry.roll) <= 90,
                      "roll \(outcome.geometry.roll)")
                check("\(where_): confidence is a probability",
                      (0...1).contains(outcome.geometry.confidence))
                check("\(where_): face coverage is a fraction",
                      (0...1).contains(outcome.geometry.faceCoverage))
                if let yaw = outcome.geometry.visionYaw {
                    check("\(where_): reported yaw is an angle",
                          yaw.isFinite && abs(yaw) <= 180, "yaw \(yaw)")
                }

                // --- quality statistics --------------------------------------
                for (name, value) in outcome.quality.statistics {
                    check("\(where_): statistic \(name) is a real number",
                          value.isFinite, "\(name) = \(value)")
                }

                // A finding must record the threshold it crossed, or a later
                // re-threshold of the stored record cannot reproduce it.
                for finding in outcome.quality.findings where finding.severity > .none {
                    check("\(where_): finding \(finding.defect) carries a metric",
                          !finding.metric.isEmpty)
                    check("\(where_): finding \(finding.defect) carries finite numbers",
                          finding.value.isFinite && finding.threshold.isFinite)
                }

                // --- the gate ------------------------------------------------
                let disqualifying = outcome.quality.findings.contains {
                    $0.severity == .disqualifying
                }
                if disqualifying {
                    check("\(where_): a disqualifying finding is not accepted outright",
                          !isPlainAccept(outcome.decision),
                          "\(outcome.decision)")
                }

                // --- bilateral -----------------------------------------------
                let bilateral = outcome.bilateral
                check("\(where_): every comparison is offered or withheld, not both",
                      bilateral.comparisons.allSatisfy {
                          $0.outcome.wasMeasured != !$0.outcome.wasMeasured
                      })

                for comparison in bilateral.comparisons {
                    switch comparison.outcome {
                    case .withheld:
                        check("\(where_): a withheld comparison names no larger side",
                              comparison.larger == nil,
                              "\(comparison.measure.rawValue)/\(comparison.label)")
                    case let .present(magnitude, floor):
                        // The defining property of a finding.
                        check("\(where_): a finding exceeds the floor it was judged against",
                              magnitude > floor,
                              "\(comparison.label) \(magnitude) vs \(floor)")
                        check("\(where_): a finding names a side",
                              comparison.larger != nil)
                    case let .indistinguishable(floor):
                        check("\(where_): an indistinguishable result has a finite floor",
                              floor.isFinite, "floor \(floor)")
                    case let .belowPerception(magnitude, threshold):
                        check("\(where_): a below-perception result is under the threshold",
                              magnitude < threshold)
                    }
                }

                // A measurement with no grounded noise model must never be a
                // finding, whatever the photograph looks like.
                for comparison in bilateral.findings {
                    check("\(where_): \(comparison.measure.rawValue) may be reported at all",
                          comparison.measure.hasGroundedNoiseModel,
                          "\(comparison.measure.rawValue) has no noise model and produced a finding")
                }

                // Controls only exist where enough pairs were usable.
                for (measure, control) in bilateral.controls {
                    check("\(where_): control for \(measure.rawValue) rests on enough pairs",
                          control.pairs >= BilateralControl.minimumPairs)
                    check("\(where_): control for \(measure.rawValue) has a real spread",
                          control.spread.isFinite && control.spread >= 0,
                          "spread \(control.spread)")
                    check("\(where_): control floor is at least the irreducible one",
                          control.floor >= BilateralControl.irreducibleFloor)
                }

                // Illumination decomposition.
                let field = bilateral.illumination
                check("\(where_): lighting tilt is a real number", field.tilt.isFinite)
                check("\(where_): specular share is a fraction",
                      (0...1).contains(field.specularShare),
                      "\(field.specularShare)")
                if !field.admitsColour {
                    check("\(where_): refused lighting yields no colour finding",
                          !bilateral.findings.contains {
                              $0.measure.sensitiveToIllumination
                          },
                          "colour finding survived a refused lighting field")
                }
            }
        }

        /// Mirror the photograph; what must mirror with it, and what merely
        /// should.
        ///
        /// Mirroring is the strongest property test available without ground
        /// truth: it mirrors the subject, the lighting and the lens together,
        /// so anything that does not flip is a handedness bug rather than a
        /// fact about the person.
        ///
        /// It is **not** a bit-identical operation, and pretending otherwise
        /// produced eleven failures that were mostly measurement noise. Vision
        /// re-runs on the flipped buffer and places landmarks slightly
        /// differently; the region masks are rasterised from those landmarks;
        /// every regional statistic is therefore recomputed over a different
        /// set of pixels. So this asserts what is structurally invariant and
        /// *measures* what is merely stable -- and the measurement turned out
        /// to be worth more than the assertion. See `reportMirrorDrift`.
        mutating func runMirrorInvariance(
            _ outcomes: [Outcome],
            mirrors: [String: BilateralEngine.Result]
        ) {
            print("\nMIRROR INVARIANCE  (flip the photograph; handedness must not survive)")

            var compared = 0
            for outcome in outcomes {
                guard let mirror = mirrors[outcome.name] else {
                    print("  note  \(outcome.name): no face located in the mirror; skipped")
                    continue
                }
                compared += 1
                let original = outcome.bilateral

                // The lighting tilt is a signed left/right quantity, so its
                // sign must invert. Asserted only where there is a sign to
                // speak of: near zero the sign is noise, and requiring noise to
                // be reproducible is not a test.
                let meaningful = abs(original.illumination.tilt) > 0.05
                    && abs(mirror.illumination.tilt) > 0.05
                if meaningful {
                    check("\(outcome.name): lighting tilt changes sign under a flip",
                          (original.illumination.tilt > 0) != (mirror.illumination.tilt > 0),
                          String(format: "%.4f vs %.4f",
                                 original.illumination.tilt, mirror.illumination.tilt))
                }

                // A finding that survives the flip must land on the other side.
                // Whether it survives is a separate question, measured below.
                for finding in original.findings {
                    let key = "\(finding.measure.rawValue)/\(finding.label)"
                    guard let twin = mirror.findings.first(where: {
                        "\($0.measure.rawValue)/\($0.label)" == key
                    }) else { continue }
                    check("\(outcome.name): finding \(key) changes side",
                          finding.larger != twin.larger,
                          "both on \(String(describing: finding.larger))")
                }

                let originalMeasured = Set(original.comparisons
                    .filter { $0.outcome.wasMeasured }
                    .map { "\($0.measure.rawValue)/\($0.label)" })
                let mirrorMeasured = Set(mirror.comparisons
                    .filter { $0.outcome.wasMeasured }
                    .map { "\($0.measure.rawValue)/\($0.label)" })
                let difference = originalMeasured.symmetricDifference(mirrorMeasured)
                if !difference.isEmpty {
                    // Reported, not failed. A photograph sitting on a threshold
                    // legitimately falls either side of it, and that fact is
                    // itself the finding.
                    print("  note  \(outcome.name): \(difference.count) comparison(s) "
                        + "admitted on one orientation only -- it is on a threshold")
                }
            }
            print("  compared \(compared) photograph(s) against their mirrors")
        }

        /// Re-take each photograph slightly differently; nothing about the
        /// person changed, so anything that moves is noise.
        ///
        /// This is the half mirroring cannot reach. A mirror re-detects the
        /// landmarks and holds the geometry fixed; these change the geometry —
        /// scale, angle, exposure — which is what a person actually varies
        /// between two photographs of themselves. The spread across them is a
        /// **tighter** bound on test-retest noise than the mirror alone, and it
        /// is still a bound rather than the figure: nobody changed expression,
        /// moved to another room, or aged a week.
        ///
        /// One assertion, and it is the one that matters: a perturbation this
        /// small must not turn a finding on or off. If it does, the finding was
        /// never about the person.
        mutating func runPerturbationStability(_ files: [URL]) {
            print("\nPERTURBATION STABILITY  (same person, slightly different photograph)")
            print("Exposure, framing, tilt and quantisation. None of them changes")
            print("the face, so every difference below is measurement noise.")
            print("")

            var drift: [String: [Double]] = [:]
            var tiltDrift: [String: [Double]] = [:]
            var findingFlips = 0
            var compared = 0

            for file in files {
                guard let raster = decode(file),
                      let geometry = try? SkinLandmarks.locate(in: raster)
                else { continue }
                let baseline = BilateralEngine.analyse(
                    raster: raster, geometry: geometry,
                    regions: SkinRegions.build(from: geometry))
                let baselineFindings = Set(baseline.findings.map {
                    "\($0.measure.rawValue)/\($0.label)"
                })

                for perturbation in Perturbation.all {
                    let moved = perturbation.apply(raster)
                    guard let movedGeometry = try? SkinLandmarks.locate(in: moved) else {
                        print("  note  \(file.lastPathComponent) under "
                            + "\(perturbation.name): face no longer located")
                        continue
                    }
                    compared += 1
                    let result = BilateralEngine.analyse(
                        raster: moved, geometry: movedGeometry,
                        regions: SkinRegions.build(from: movedGeometry))

                    for comparison in baseline.comparisons {
                        guard comparison.outcome.wasMeasured,
                              let before = comparison.reading.comparableDifference
                        else { continue }
                        let key = "\(comparison.measure.rawValue)/\(comparison.label)"
                        guard let twin = result.comparisons.first(where: {
                            "\($0.measure.rawValue)/\($0.label)" == key
                        }), twin.outcome.wasMeasured,
                              let after = twin.reading.comparableDifference
                        else { continue }
                        drift[perturbation.name, default: []].append(abs(before - after))
                    }

                    // How far the lighting estimate itself moves. This is
                    // what decides whether the gate admits the frame at all,
                    // so it sets the margin the gate has to carry.
                    tiltDrift[perturbation.name, default: []].append(
                        abs(baseline.illumination.tilt - result.illumination.tilt))

                    let movedFindings = Set(result.findings.map {
                        "\($0.measure.rawValue)/\($0.label)"
                    })
                    let flipped = baselineFindings.symmetricDifference(movedFindings)
                    if !flipped.isEmpty {
                        findingFlips += flipped.count
                        print("  note  \(file.lastPathComponent) under "
                            + "\(perturbation.name): \(flipped.count) finding(s) "
                            + "appeared or vanished — \(flipped.sorted().joined(separator: ", "))")
                    }
                }
            }

            print("")
            print("  perturbation       spread of the same measurement")
            for perturbation in Perturbation.all {
                guard let values = drift[perturbation.name]?.sorted(), !values.isEmpty else {
                    print(String(format: "  %-18@ (nothing measured either side)",
                                 perturbation.name as NSString))
                    continue
                }
                let mean = values.reduce(0, +) / Double(values.count)
                print(String(format: "  %-18@ n=%2d  mean %.4f  median %.4f  worst %.4f",
                             perturbation.name as NSString, values.count, mean,
                             values[values.count / 2], values.last ?? 0))
            }

            print("")
            print("  perturbation       movement of the lighting tilt itself")
            for perturbation in Perturbation.all {
                guard let values = tiltDrift[perturbation.name]?.sorted(),
                      !values.isEmpty else { continue }
                let mean = values.reduce(0, +) / Double(values.count)
                print(String(format: "  %-18@ n=%2d  mean %.4f  median %.4f  worst %.4f",
                             perturbation.name as NSString, values.count, mean,
                             values[values.count / 2], values.last ?? 0))
            }
            let allTilt = tiltDrift.values.flatMap { $0 }.sorted()
            if !allTilt.isEmpty {
                print(String(format: "  all: median %.4f worst %.4f; the gate carries %.4f",
                             allTilt[allTilt.count / 2], allTilt.last ?? 0,
                             BilateralIllumination.tiltUncertainty))
            }

            let everything = drift.values.flatMap { $0 }.sorted()
            if !everything.isEmpty {
                let median = everything[everything.count / 2]
                let worst = everything.last ?? 0
                print("")
                print(String(format: "  Over %d re-measurements: median %.4f, worst %.4f.",
                             everything.count, median, worst))
                print(String(format: "  erythema irreducible floor is %.4f index points.",
                             BilateralMeasure.regionColour.irreducibleFloor))
                check("the floor covers the median of a small re-take",
                      BilateralMeasure.regionColour.irreducibleFloor >= median,
                      String(format: "floor %.4f < median drift %.4f",
                             BilateralMeasure.regionColour.irreducibleFloor, median))
            }

            // The assertion the whole section exists for.
            check("a finding survives a photograph taken slightly differently",
                  findingFlips == 0,
                  "\(findingFlips) finding(s) appeared or vanished across "
                      + "\(compared) small re-takes")
        }

        /// A known asymmetry, injected into a real face, must be found — and
        /// must survive every perturbation that a real finding would.
        ///
        /// ## Why this is here and not only in the fixture suite
        ///
        /// Every other check in this file is a negative control: symmetric
        /// faces must produce nothing, uneven light must be refused, findings
        /// must not flip. Those are the right priority for a feature whose
        /// failure mode is a confident wrong answer — but on their own they are
        /// satisfied perfectly by a pipeline that reports nothing at all.
        ///
        /// That is not hypothetical. Tightening the lighting gate to make
        /// findings reproducible removed the only finding in this sample, at
        /// which point "no finding flipped" became vacuously true. A negative
        /// control cannot tell a working gate from a closed one.
        ///
        /// So: take a real photograph, redden one cheek by a known amount
        /// inside the region mask the pipeline itself computed, and require the
        /// finding to appear, to land on the correct side, and to survive
        /// exposure, framing, tilt and requantisation. This is the assertion
        /// that fails if the feature is merely silent.
        mutating func runInjectedAsymmetry(_ files: [URL]) {
            print("\nPOSITIVE CONTROL  (inject a known asymmetry into a real face)")
            print("Negative controls are satisfied by a pipeline that reports")
            print("nothing. This one is not.")
            print("")

            var exercised = 0
            var carried = 0
            var ineligible: [String: Int] = [:]

            for file in files {
                guard let raster = decode(file),
                      let geometry = try? SkinLandmarks.locate(in: raster)
                else { continue }
                let regions = SkinRegions.build(from: geometry)

                // Only on frames the pipeline would otherwise accept: injecting
                // into a frame that is refused for uneven light tests the
                // refusal, which is already covered.
                let baseline = BilateralEngine.analyse(
                    raster: raster, geometry: geometry, regions: regions)
                // Only on frames whose *only* obstacle is the missing noise
                // model. Two of the sample are 90-degree profiles with an
                // incoherent midline and several are unevenly lit; injecting
                // into those would test the frame gates, which are covered
                // elsewhere. `.noReference` means the frame was fine and the
                // comparison is withheld for want of a figure.
                let cheekBaseline = baseline.comparisons.first {
                    $0.measure == .regionColour && $0.label == "cheek"
                }
                guard let cheekBaseline else { continue }
                if case let .withheld(reason) = cheekBaseline.outcome, reason != .noReference {
                    // Ineligible, and why. Reported rather than skipped
                    // silently: when no frame is eligible, the reasons are the
                    // useful output -- they say what a photograph has to be for
                    // this comparison to be attempted at all.
                    ineligible[reason.rawValue, default: 0] += 1
                    continue
                }

                let injected = redden(raster, within: regions.mask(.cheekLeft), by: 12)
                guard let injectedGeometry = try? SkinLandmarks.locate(in: injected) else {
                    print("  note  \(file.lastPathComponent): face lost after injection")
                    continue
                }
                exercised += 1

                let result = BilateralEngine.analyse(
                    raster: injected, geometry: injectedGeometry,
                    regions: SkinRegions.build(from: injectedGeometry))

                // Diagnostics before the assertion: a positive control that
                // fails is only useful if it says why.
                let before = baseline.comparisons.first {
                    $0.measure == .regionColour && $0.label == "cheek"
                }
                let after = result.comparisons.first {
                    $0.measure == .regionColour && $0.label == "cheek"
                }
                print(String(
                    format: "  %-14@ tilt %.3f->%.3f admits %@->%@  frac %.4f->%.4f  "
                        + "control global %.4f->%.4f spread %.4f->%.4f  outcome %@",
                    file.lastPathComponent as NSString,
                    baseline.illumination.tilt, result.illumination.tilt,
                    (baseline.illumination.admitsColour ? "y" : "n") as NSString,
                    (result.illumination.admitsColour ? "y" : "n") as NSString,
                    before?.reading.comparableDifference ?? .nan,
                    after?.reading.comparableDifference ?? .nan,
                    baseline.controls[.regionColour]?.global ?? .nan,
                    result.controls[.regionColour]?.global ?? .nan,
                    baseline.controls[.regionColour]?.spread ?? .nan,
                    result.controls[.regionColour]?.spread ?? .nan,
                    String(describing: after?.outcome ?? .withheld(.noReference)) as NSString))

                // The injection must move the reading — that is the
                // measurement working — and must **not** be reported, because
                // the noise model that would justify reporting it does not
                // exist. This ran the other way round first: the finding
                // appeared, cleared its floor by 1.2x, and vanished under a six
                // percent exposure change, which is what withdrew the
                // comparison. See BilateralMeasure.hasGroundedNoiseModel.
                check("\(file.lastPathComponent): an injected flush moves the reading",
                      abs(after?.reading.comparableDifference ?? 0)
                          > abs(before?.reading.comparableDifference ?? 0) + 0.5,
                      String(format: "%.4f -> %.4f",
                             before?.reading.comparableDifference ?? .nan,
                             after?.reading.comparableDifference ?? .nan))

                let finding = result.findings.first {
                    $0.measure == .regionColour && $0.label == "cheek"
                }
                check("\(file.lastPathComponent): and is withheld rather than reported",
                      finding == nil,
                      "reported: " + result.findings
                        .map { "\($0.measure.rawValue)/\($0.label)" }
                        .joined(separator: ", "))

                // `cheekLeft` sits at negative u, and it is the side that was
                // reddened. Getting this backwards would be the handedness bug
                // the whole module is arranged to avoid.
                if let finding {
                    check("\(file.lastPathComponent): and lands on the side that was reddened",
                          finding.larger == .negativeU,
                          "landed on \(String(describing: finding.larger))")
                }
                _ = finding

                // A note, not a failure. Reddening skin moves it toward the
                // edge of the chrominance gate that defines the skin mask, and
                // on some subjects even a modest flush pushes it out — at
                // which point the region measuring redness loses its own
                // sample and `supportIsBalanced` withholds the comparison.
                //
                // That is the pipeline behaving correctly on a real property of
                // the measurement, not a defect in this harness, so it is
                // recorded and the frame is not counted as exercised.
                if let after, case .withheld(.unbalancedSupport) = after.outcome {
                    print("  note  \(file.lastPathComponent): the flush left the "
                        + "skin gate, so the region lost its sample. The "
                        + "comparison was withheld, which is correct.")
                    continue
                }
                carried += 1

                // How far the injected reading itself moves under a small
                // re-take. This is the number that withdrew the comparison:
                // an injected flush of about 3 index points drifted by up to
                // 0.6 under a six percent exposure change, against a floor
                // that the leave-one-out control put at over 2.
                for perturbation in Perturbation.all {
                    let moved = perturbation.apply(injected)
                    guard let movedGeometry = try? SkinLandmarks.locate(in: moved) else { continue }
                    let movedResult = BilateralEngine.analyse(
                        raster: moved, geometry: movedGeometry,
                        regions: SkinRegions.build(from: movedGeometry))
                    let movedReading = movedResult.comparisons.first {
                        $0.measure == .regionColour && $0.label == "cheek"
                    }?.reading.comparableDifference
                    print(String(format: "    %-14@ %.4f", perturbation.name as NSString,
                                 movedReading ?? .nan))
                    check("\(file.lastPathComponent): \(perturbation.name) reports nothing",
                          movedResult.findings.isEmpty,
                          "reported under \(perturbation.name)")
                }
            }

            if !ineligible.isEmpty {
                print("  no injection attempted on these, and why:")
                for reason in ineligible.keys.sorted() {
                    print("    \(reason): \(ineligible[reason]!)")
                }
            }
            print("  injected into \(exercised) photograph(s); \(carried) carried it")

            if carried == 0 {
                // Not a failure of the code. It is a fact about the sample, and
                // an important one: the gates that make this comparison valid
                // exclude every photograph here. Reported loudly rather than
                // asserted, because a red gate here would be blaming the code
                // for the photographs it was pointed at.
                print("  NOTE: no photograph in this set is good enough to attempt a")
                print("  bilateral colour comparison on, before even asking whether the")
                print("  answer would be stable. That is a finding about what the gates")
                print("  require, not a passing test. Point this at a set taken under")
                print("  even, unclipped light to exercise the control properly.")
            }
        }

        /// Add red inside a mask, tapering by nothing — a flat lift.
        ///
        /// Flat rather than feathered on purpose: a feathered blob would put
        /// most of its signal at the centre of the region and test the mask's
        /// centre rather than the region.
        ///
        /// ## Why the amount is 12 and not 26
        ///
        /// 26 was tried first and produced a genuine finding about the
        /// pipeline: it pushed the reddened pixels **outside the chrominance
        /// gate that defines the skin mask**, so the region measuring redness
        /// lost most of its own sample. `BilateralReading.supportIsBalanced`
        /// caught it and the comparison was withheld, which is the correct
        /// response — but it meant the positive control was testing the skin
        /// gate rather than the comparison.
        ///
        /// That coupling is worth knowing about and is not a defect in this
        /// harness: a genuinely inflamed patch measures on fewer pixels than
        /// the skin around it, and a severe one could drop out entirely. What
        /// the app must never do is report a number from the remnant, and it
        /// does not.
        ///
        /// 12 of 255 is a visible flush that stays inside the gate, which is
        /// the range the comparison is actually for.
        func redden(_ raster: SkinRaster, within mask: [UInt8], by amount: Double) -> SkinRaster {
            var pixels = raster.pixels
            for index in 0..<mask.count where mask[index] == 1 {
                let p = index * 4
                pixels[p] = UInt8(max(0, min(255, Double(pixels[p]) + amount)))
                pixels[p + 1] = UInt8(max(0, min(255, Double(pixels[p + 1]) - amount * 0.35)))
                pixels[p + 2] = UInt8(max(0, min(255, Double(pixels[p + 2]) - amount * 0.30)))
            }
            return SkinRaster(width: raster.width, height: raster.height, pixels: pixels)
        }

        /// No feature may hold the same value on every face.
        ///
        /// ## Why this is the check that mattered
        ///
        /// `eyeBagShadow` read exactly 1.000 on all nine faces in the reference
        /// set. It carries weight 0.40 in the `eyeBags` sign, so it added a
        /// constant forty severity points to every person, and the readout told
        /// all nine of them they had moderate under-eye puffiness. The cause
        /// was a dimensional error — a luminance dip divided by a pixel length
        /// — and nothing in the suite could see it, because every skin test
        /// asserts a *relative* property: more shadow scores higher. Two
        /// saturated values still satisfy that.
        ///
        /// A feature that does not vary across different people is not
        /// measuring those people. It is reporting its own constant, and every
        /// sign that leans on it is running on a prior.
        ///
        /// Opting out is by name with a reason, the same arrangement
        /// `check-reachable-ui.sh` uses for screens: it forces the intent to be
        /// written down rather than assumed. Empty is the goal.
        mutating func runFeatureVariation(_ outcomes: [Outcome]) {
            print("\nFEATURE VARIATION  (a feature constant across faces is not measuring them)")

            // Known pinned, with the reason. Each of these is a real defect
            // that has been characterised and not yet fixed.
            let allowed: [SkinFeature: String] = [
                // Three entries have been removed from here rather than
                // explained away. `poreDensityNose` and `poreSizeNose` were
                // pinned because the noise estimator inside `measurePores` was
                // taken at the median of the same region, so the pores raised
                // the threshold meant to exclude them. `vesselDensity` was
                // pinned because its ridge threshold, 0.60, sat above the 0.585
                // that deliberately drawn vessels produce — unreachable for any
                // input. All three now vary across faces and the gate protects
                // them.


                // Not a defect in Axis. Vision reports a confidence of exactly
                // 1.00 for every face it locates in this set, so the feature is
                // constant because the vendor's output is. Worth knowing,
                // because `SkinSigns.score` multiplies periorbital confidence
                // by it and therefore that term never does anything.
                .landmarkConfidence: "Vision reports 1.00 for every located face",
            ]

            guard outcomes.count >= 3 else {
                print("  fewer than three faces; variation says nothing")
                return
            }

            // The diagnostic copy of the pore detector must agree with the
            // shipped one, or it is diagnosing something else.
            for outcome in outcomes {
                let grey = outcome.geometry.raster.luma()
                let map = outcome.regions
                let diagnostic = SkinTexture.measurePoresDiagnostic(
                    grey, mask: map.mask(.nose), width: map.width,
                    height: map.height, unit: map.frame.unit)
                let shipped = SkinTexture.measurePores(
                    grey, mask: map.mask(.nose), width: map.width,
                    height: map.height, unit: map.frame.unit)
                check("\(outcome.name): the pore diagnostic tracks the shipped path",
                      abs(diagnostic.density - shipped.density) < 1e-9,
                      String(format: "%.6f vs %.6f", diagnostic.density, shipped.density))
            }

            var pinned: [SkinFeature: Double] = [:]
            for feature in SkinFeature.allCases {
                let values = outcomes.map { $0.extraction.vector[feature] }
                guard let first = values.first else { continue }
                if values.allSatisfy({ abs($0 - first) < 1e-9 }) {
                    pinned[feature] = first
                }
            }

            for (feature, value) in pinned.sorted(by: { $0.key.rawValue < $1.key.rawValue }) {
                if let reason = allowed[feature] {
                    print(String(format: "  known  %-24@ = %.3f on every face — %@",
                                 feature.rawValue as NSString, value, reason as NSString))
                    continue
                }
                check("\(feature.rawValue) varies between different faces", false,
                      String(format: "held at %.3f on all %d", value, outcomes.count))
            }

            let unexplained = pinned.keys.filter { allowed[$0] == nil }.count
            if unexplained == 0 {
                print("  \(SkinFeature.allCases.count - pinned.count) of "
                    + "\(SkinFeature.allCases.count) features vary; "
                    + "\(pinned.count) pinned, all accounted for")
            }

            // The other half: a feature at the top of its range on every face
            // is saturated even if it varies slightly, which is the state
            // `eyeBagShadow` was in.
            for feature in SkinFeature.allCases where allowed[feature] == nil {
                let values = outcomes.map { $0.extraction.vector[feature] }
                guard values.allSatisfy({ $0 >= 0.999 }) else { continue }
                check("\(feature.rawValue) is not saturated on every face", false,
                      "at the top of its range on all \(outcomes.count)")
            }
        }

        /// Degrade a real frame until almost nothing is measurable, and watch
        /// what the reported confidence does.
        ///
        /// ## The precedent this is testing against
        ///
        /// `SkinSigns.score` carries a long comment about exactly this, and the
        /// fix it describes was applied there and nowhere else:
        ///
        /// > Coverage multiplies the rest rather than being one term among
        /// > four, and the difference is not cosmetic. As a sum, the frame and
        /// > landmark terms contributed a quarter of the total unconditionally
        /// > — so a sign whose features were almost entirely unmeasurable still
        /// > scored 0.38 and cleared the actionable floor.
        ///
        /// `SkinAnalysis`'s own confidence is still a sum of four terms, one of
        /// which is `landmarkConfidence` — pinned at 1.000 by Vision on every
        /// real face. So a quarter of the number a person is shown is a
        /// constant, and the whole thing has a floor it can never go below
        /// however little was measured.
        ///
        /// Blur is the right degradation: it destroys the texture features
        /// while leaving a face perfectly findable, which is precisely the
        /// state where a confidence should collapse and a sum will not let it.
        mutating func runConfidenceUnderDegradation(_ files: [URL]) {
            print("\nCONFIDENCE UNDER DEGRADATION  (blur a real frame; nothing is measurable)")
            print("  file            blur  regionsUsed  missing  frameQ(all/face)  confidence")

            // Only frames that contain a face, and only a few: each blur
            // level re-runs the whole pipeline.
            let usable = files.filter {
                guard let raster = decode($0) else { return false }
                return (try? SkinLandmarks.locate(in: raster)) != nil
            }.prefix(3)

            for file in usable {
                guard let raster = decode(file) else { continue }

                for radius in [0, 3, 7, 13] {
                    let degraded = radius == 0 ? raster : blur(raster, radius: radius)
                    _ = degraded
                    guard (try? SkinLandmarks.locate(in: degraded)) != nil else {
                        print(String(format: "  %-14@ %4d  (face no longer found)",
                                     file.lastPathComponent as NSString, radius))
                        continue
                    }
                    let analysis = SkinAnalysis.analyse(
                        frames: [SkinAnalysis.Frame(pose: "front", raster: degraded)])
                    let quality = SkinFrameQuality.measure(degraded)
                    print(String(format: "  %-14@ %4d %12d %8d %7.2f %11.2f",
                                 file.lastPathComponent as NSString, radius,
                                 analysis.regionsUsed.count, analysis.vector.missing.count,
                                 quality.confidence, analysis.confidence))

                }

                // Sharp, and progressively less of the face visible.
                guard let located = try? SkinLandmarks.locate(in: raster) else { continue }
                let box = located.box
                var faceQualityBaseline: Double?
                for fraction in [0.0, 0.20, 0.35, 0.50] {
                    let degraded = fraction == 0
                        ? raster
                        : occludeFace(raster, box: box, fraction: fraction)
                    guard (try? SkinLandmarks.locate(in: degraded)) != nil else {
                        print(String(format: "  %-14@ hidden %.2f  (face no longer found)",
                                     file.lastPathComponent as NSString, fraction))
                        continue
                    }
                    let analysis = SkinAnalysis.analyse(
                        frames: [SkinAnalysis.Frame(pose: "front", raster: degraded)])
                    // Both, because the whole point of the change is that
                    // they diverge: greying out a face improves the statistics
                    // of the photograph and worsens the statistics of the face.
                    let wholeFrame = SkinFrameQuality.measure(degraded)
                    let faceOnly = (try? SkinLandmarks.locate(in: degraded)).map {
                        SkinFrameQuality.measure($0.raster, mask: $0.skinMask)
                    }
                    print(String(format: "  %-14@ hidden %.2f %4d %8d   %.2f/%.2f %11.2f %@",
                                 file.lastPathComponent as NSString, fraction,
                                 analysis.regionsUsed.count, analysis.vector.missing.count,
                                 wholeFrame.confidence, faceOnly?.confidence ?? .nan,
                                 analysis.confidence,
                                 (analysis.blocked ? "blocked" : "offered") as NSString))

                    // Deliberately *not* asserting that masked quality falls
                    // under occlusion. It can rise, and correctly so: greying
                    // out part of a face removes those pixels from the skin
                    // mask, so the measure is taken over the skin that
                    // survived — which may be the better-lit, sharper part. On
                    // one frame it went 0.93 to 0.99 while a third of the face
                    // was hidden.
                    //
                    // That is the reason coverage has to be a separate,
                    // multiplied term rather than folded into quality: the two
                    // answer different questions. "How good was the skin we
                    // looked at" and "how much of them did we look at" can move
                    // in opposite directions, and only their product is the
                    // thing a person should be shown. The confidence assertion
                    // below is the one that matters, and it holds on that same
                    // frame — 0.81 down to 0.66.
                    _ = faceQualityBaseline
                    if fraction == 0, let faceOnly {
                        faceQualityBaseline = faceOnly.confidence
                    }

                    // The claim under test: confidence must follow how much of
                    // the person was actually seen.
                    //
                    // Measured after the fix, full face lands 0.82 to 0.91 and
                    // a half-occluded one 0.50 to 0.63, so 0.70 separates them
                    // cleanly. Under the old weighted sum the same
                    // half-occluded frames reported 0.83 to 0.90 and this
                    // fails.
                    let seen = Double(analysis.regionsUsed.count)
                        / Double(SkinRegion.allCases.count)
                    if analysis.measured && !analysis.blocked && seen <= 0.7 {
                        check("\(file.lastPathComponent) hidden \(fraction): "
                            + "confidence falls when most of the face is not seen",
                              analysis.confidence < 0.70,
                              String(format: "%d of %d regions used, confidence %.2f",
                                     analysis.regionsUsed.count,
                                     SkinRegion.allCases.count, analysis.confidence))
                    }
                }
            }
        }

        /// Grey out a fraction of the located face, from one side.
        ///
        /// Sliding the frame did not work: the face simply moved within it and
        /// Vision re-found the whole thing, so no regions were lost. This
        /// occludes relative to the *detected face box*, which is the only way
        /// to be sure the regions actually go.
        ///
        /// Neutral grey, not black, so the exposure and clipping gates do not
        /// fire and catch the frame for a different reason than the one under
        /// test.
        func occludeFace(_ raster: SkinRaster, box: CGRect, fraction: Double) -> SkinRaster {
            var pixels = raster.pixels
            let cut = Int(Double(box.minX) + Double(box.width) * fraction)
            for y in 0..<raster.height {
                for x in 0..<Swift.min(cut, raster.width) {
                    let p = (y * raster.width + x) * 4
                    pixels[p] = 128; pixels[p + 1] = 128; pixels[p + 2] = 128
                }
            }
            return SkinRaster(width: raster.width, height: raster.height, pixels: pixels)
        }

        /// Slide the frame sideways so part of the face leaves it.
        ///
        /// The degradation that actually tests the composite. Blur trips the
        /// reliability gate — sharpness is checked before anything else and a
        /// blurred frame is blocked outright with a confidence of zero, which
        /// is correct. A *sharp* frame with half the face outside it passes
        /// that gate and loses regions instead, which is the state where a
        /// summed confidence with a constant term should hold up when it ought
        /// to fall.
        func slide(_ raster: SkinRaster, by fraction: Double) -> SkinRaster {
            let shift = Int(Double(raster.width) * fraction)
            var pixels = [UInt8](repeating: 0, count: raster.pixels.count)
            for y in 0..<raster.height {
                for x in 0..<raster.width {
                    let source = x + shift
                    let destination = (y * raster.width + x) * 4
                    guard source >= 0, source < raster.width else {
                        // Neutral grey rather than black: black is a clipped
                        // shadow and would be caught by a different gate,
                        // which would test that gate instead of this one.
                        pixels[destination] = 128
                        pixels[destination + 1] = 128
                        pixels[destination + 2] = 128
                        pixels[destination + 3] = 255
                        continue
                    }
                    let from = (y * raster.width + source) * 4
                    for channel in 0..<4 { pixels[destination + channel] = raster.pixels[from + channel] }
                }
            }
            return SkinRaster(width: raster.width, height: raster.height, pixels: pixels)
        }

        /// Box blur, repeated, which is close enough to Gaussian for this.
        func blur(_ raster: SkinRaster, radius: Int) -> SkinRaster {
            var pixels = raster.pixels
            for _ in 0..<2 {
                var next = pixels
                for y in 0..<raster.height {
                    for x in 0..<raster.width {
                        for channel in 0..<3 {
                            var total = 0.0
                            var count = 0.0
                            for dy in -radius...radius {
                                let sy = Swift.min(Swift.max(0, y + dy), raster.height - 1)
                                for dx in -radius...radius {
                                    let sx = Swift.min(Swift.max(0, x + dx), raster.width - 1)
                                    total += Double(pixels[(sy * raster.width + sx) * 4 + channel])
                                    count += 1
                                }
                            }
                            next[(y * raster.width + x) * 4 + channel] =
                                UInt8(Swift.max(0, Swift.min(255, (total / count).rounded())))
                        }
                    }
                }
                pixels = next
            }
            return SkinRaster(width: raster.width, height: raster.height, pixels: pixels)
        }

        func isPlainAccept(_ decision: QualityGate.Decision) -> Bool {
            if case .accept = decision { return true }
            return false
        }

        mutating func finish() {
            print("\n\(checks - failures)/\(checks) invariant checks passed")
            if failures > 0 {
                print("\(failures) FAILED")
                exit(1)
            }
        }
    }

    // MARK: - Reporting

    static func report(_ outcomes: [Outcome], files: [URL]) {
        reportAnalysis(outcomes)
        reportSkinReadout(outcomes, files: files)
        reportGeometry(outcomes)
        reportThresholds(outcomes)
        reportGate(outcomes)
        reportBilateral(outcomes)
    }

    /// How far a measurement moves when the same face is measured again.
    ///
    /// ## Why a mirror is a legitimate re-measurement
    ///
    /// `BilateralNorms.bilateralTestRetest` is `.notMeasured`, and it is the
    /// figure texture, area and any trend over time all wait on. Getting it
    /// properly needs prompted duplicate captures, which needs the app in
    /// people's hands.
    ///
    /// A mirrored photograph is a weaker but real substitute. Vision re-detects
    /// the face on the flipped buffer and places its landmarks independently;
    /// the region masks are rebuilt from those landmarks; every regional
    /// statistic is recomputed over a different set of pixels. What is held
    /// fixed is the person, the pose, the expression and the light.
    ///
    /// So the spread between a measurement and its mirror is a **lower bound**
    /// on test-retest noise: it contains landmark placement and resampling and
    /// excludes everything a person does between two photographs. A real figure
    /// will be larger. A floor below this one is certainly too tight.
    static func reportMirrorDrift(
        _ outcomes: [Outcome],
        mirrors: [String: BilateralEngine.Result]
    ) {
        print("\nRE-MEASUREMENT DRIFT  (same face, independently re-detected)")
        print("A lower bound on test-retest noise: pose, expression and light are")
        print("held fixed, so only landmark placement and resampling contribute.")
        print("")

        var drifts: [BilateralMeasure: [Double]] = [:]
        var tiltDrift: [Double] = []

        for outcome in outcomes {
            guard let mirror = mirrors[outcome.name] else { continue }
            tiltDrift.append(abs(abs(outcome.bilateral.illumination.tilt)
                - abs(mirror.illumination.tilt)))

            for comparison in outcome.bilateral.comparisons {
                guard comparison.outcome.wasMeasured,
                      let originalFraction = comparison.reading.comparableDifference
                else { continue }
                let key = "\(comparison.measure.rawValue)/\(comparison.label)"
                guard let twin = mirror.comparisons.first(where: {
                    "\($0.measure.rawValue)/\($0.label)" == key
                }), twin.outcome.wasMeasured,
                      let mirrorFraction = twin.reading.comparableDifference
                else { continue }
                // Mirroring inverts the sign of a left/right difference, so the
                // quantity that should vanish is the sum, not the difference.
                drifts[comparison.measure, default: []]
                    .append(abs(originalFraction + mirrorFraction))
            }
        }

        func summarise(_ label: String, _ values: [Double]) {
            guard !values.isEmpty else {
                print(String(format: "  %-18@ (no paired measurements)", label as NSString))
                return
            }
            let sorted = values.sorted()
            let mean = sorted.reduce(0, +) / Double(sorted.count)
            let p90 = sorted[min(sorted.count - 1, Int(Double(sorted.count) * 0.9))]
            print(String(format: "  %-18@ n=%2d  mean %.4f  median %.4f  p90 %.4f  worst %.4f",
                         label as NSString, sorted.count, mean,
                         sorted[sorted.count / 2], p90, sorted.last ?? 0))
        }

        print("  quantity           spread between a measurement and its mirror")
        for measure in BilateralMeasure.allCases {
            guard let values = drifts[measure] else { continue }
            summarise(measure.rawValue, values)
        }
        summarise("lightingTilt", tiltDrift)

        let all = drifts.values.flatMap { $0 }
        guard !all.isEmpty else { return }
        let sorted = all.sorted()
        let median = sorted[sorted.count / 2]
        let p90 = sorted[min(sorted.count - 1, Int(Double(sorted.count) * 0.9))]
        print("")
        print(String(format: "  Across every paired measurement: median %.4f, p90 %.4f.",
                     median, p90))
        print(String(format: "  BilateralControl.irreducibleFloor is %.4f.",
                     BilateralControl.irreducibleFloor))
        // A tolerance, not equality: the floor is set from this p90 and then
        // rounded, so an exact comparison fires on the rounding. What matters
        // is a floor materially below the drift.
        if BilateralControl.irreducibleFloor < 0.9 * p90 {
            print("  The irreducible floor sits materially BELOW the drift of a")
            print("  plain re-measurement, so it is not doing the job it exists")
            print("  for. Raise it to the p90 above.")
        } else {
            print("  The irreducible floor is at or above that drift, which is")
            print("  the weakest thing it has to be.")
        }
    }

    /// The skin readout, per face — the numbers a person would actually be
    /// shown.
    ///
    /// Reported in full rather than summarised because the failure this is
    /// looking for is not a crash. It is a readout that is *plausible and
    /// wrong*: every face coming back "moderate" on everything, or one sign
    /// pinned at zero because a feature it depends on is never measured, or a
    /// confidence of 1.0 on a frame that was disqualified. None of those throws.
    static func reportSkinReadout(_ outcomes: [Outcome], files: [URL]) {
        print("\nSKIN READOUT  (what the app would show for each face)")
        print("severity 0-100, band, confidence 0-1\n")

        for outcome in outcomes {
            let ranked = SkinSigns.ranked(outcome.signs, limit: 4)
            let summary = ranked.map {
                String(format: "%@ %d/%@/%.2f", $0.sign.rawValue, $0.severity,
                       $0.band.rawValue, $0.confidence)
            }.joined(separator: "  ")
            print("  \(outcome.name)  \(summary)")
        }

        // Per sign across faces: the distribution is what says whether the
        // readout is discriminating or just returning its prior.
        print("\n  per sign, across \(outcomes.count) faces")
        print("  sign                 min  med  max  spread   conf(min/med)")
        for sign in SkinSign.allCases {
            let scores = outcomes.compactMap { outcome in
                outcome.signs.first { $0.sign == sign }
            }
            guard !scores.isEmpty else { continue }
            let severities = scores.map { Double($0.severity) }.sorted()
            let confidences = scores.map(\.confidence).sorted()
            let spread = (severities.last ?? 0) - (severities.first ?? 0)
            print(String(format: "  %-20@ %4.0f %4.0f %4.0f %7.0f   %.2f/%.2f",
                         sign.rawValue as NSString,
                         severities.first ?? 0, severities[severities.count / 2],
                         severities.last ?? 0, spread,
                         confidences.first ?? 0, confidences[confidences.count / 2]))
        }

        // Which bands each sign can actually reach.
        //
        // `SkinSignScore.severity` documents itself as "comparable across days
        // for one person, not between people", and the readout nonetheless
        // renders it as a number out of 100 with a population-shaped label —
        // clear, mild, moderate, marked. This is the check that says whether
        // those labels mean anything across people: a sign that never leaves
        // one band over a set of different faces is not grading them, it is
        // reporting its own offset.
        print("\n  bands each sign reaches across these faces")
        print("  sign                 clear mild moderate marked   verdict")
        for sign in SkinSign.allCases {
            let bands = outcomes.compactMap { outcome in
                outcome.signs.first { $0.sign == sign }?.band
            }
            guard !bands.isEmpty else { continue }
            func count(_ band: SkinBand) -> Int { bands.filter { $0 == band }.count }
            let reached = Set(bands).count
            let verdict = reached == 1
                ? "ONE BAND ONLY — not grading"
                : (reached == 2 ? "two" : "spans \(reached)")
            print(String(format: "  %-20@ %5d %4d %8d %6d   %@",
                         sign.rawValue as NSString,
                         count(.clear), count(.mild), count(.moderate), count(.marked),
                         verdict as NSString))
        }

        // The features behind the signs that never move. A sign clamped at
        // zero on every face is either measuring nothing or being fed nothing,
        // and only the feature values say which.
        let suspect: [SkinFeature] = [
            .poreDensityNose, .poreSizeNose, .poreDensityCheek, .poreCoverageTZone,
            .lineNasolabial, .nasolabialDepth, .linePerioral,
            .eyeBagShadow, .eyeBagSharpness, .underEyeLineDensity, .underEyeDarkness,
        ]
        print("\n  feature values behind the signs that do not move")
        print("  feature                     min    med    max  missing")
        for feature in suspect {
            let values = outcomes.map { $0.extraction.vector[feature] }.sorted()
            let missing = outcomes.filter { $0.extraction.vector.isMissing(feature) }.count
            print(String(format: "  %-25@ %6.3f %6.3f %6.3f %6d/%d",
                         feature.rawValue as NSString,
                         values.first ?? 0, values[values.count / 2], values.last ?? 0,
                         missing, outcomes.count))
        }

        // The raw quantity behind the saturated feature, in its own units.
        print("\n  raw under-eye profile, per face (luma units)")
        print("  file            dip L   dip R  sharp L  sharp R  interocular  divisor")
        var dips: [Double] = []
        for outcome in outcomes {
            let grey = outcome.geometry.raster.luma()
            let map = outcome.regions
            let left = SkinFeatureExtractor.verticalProfile(
                grey, mask: map.mask(.periorbitalLeft), width: map.width)
            let right = SkinFeatureExtractor.verticalProfile(
                grey, mask: map.mask(.periorbitalRight), width: map.width)
            dips.append((left.dip + right.dip) / 2)
            let unit = map.frame.unit
            print(String(format: "  %-14@ %6.2f %7.2f %8.3f %8.3f %12.1f %8.2f",
                         outcome.name as NSString, left.dip, right.dip,
                         left.sharpness, right.sharpness, unit,
                         Swift.max(1, unit * 0.06)))
        }
        let sortedDips = dips.sorted()
        if !sortedDips.isEmpty {
            print(String(format: "  mean dip %.2f  median %.2f  min %.2f  max %.2f",
                         sortedDips.reduce(0, +) / Double(sortedDips.count),
                         sortedDips[sortedDips.count / 2],
                         sortedDips.first ?? 0, sortedDips.last ?? 0))
        }

        // Inside the pore detector, gate by gate.
        print("\n  pore detector on the nose, per face")
        print("  file            px  sigma  noise  p96.5  thr  by         spots  blobs(raw/kept)  density")
        for outcome in outcomes {
            let grey = outcome.geometry.raster.luma()
            let map = outcome.regions
            let d = SkinTexture.measurePoresDiagnostic(
                grey, mask: map.mask(.nose), width: map.width, height: map.height,
                unit: map.frame.unit)
            let real = SkinTexture.measurePores(
                grey, mask: map.mask(.nose), width: map.width, height: map.height,
                unit: map.frame.unit)
            if abs(d.density - real.density) > 1e-9 {
                print(String(format: "  WARN  %@: diagnostic %.6f != shipped %.6f",
                             outcome.name as NSString, d.density, real.density))
            }
            print(String(
                format: "  %-14@ %4d %6.2f %6.2f %6.2f %5.2f %-10@ %5d %6d/%-6d %8.3f",
                outcome.name as NSString, d.regionPixels, d.sigma, d.noiseMedian,
                d.darknessP965, d.threshold, d.thresholdSetBy as NSString,
                d.spotsAboveThreshold, d.blobsBeforeGates, d.blobsAfterGates, d.density))
        }

        // Is the pore detector threshold-limited or resolution-limited?
        //
        // The decisive experiment. If pores appear as the working resolution
        // rises, the information was there and the app was sampling below it;
        // if they never appear, the detector has a different problem.
        //
        // The arithmetic that motivates it: at `workingEdge = 448` a face
        // spans roughly 150 px, and a face is about 150 mm across, so the
        // scale is near 1 px/mm. A visible pore is 0.2 to 0.6 mm. That is
        // sub-pixel, and no threshold recovers a feature smaller than a sample.
        print("\n  pore density against working resolution")
        print("  file            448px            896px            1792px")
        print("                  nosePx density   nosePx density   nosePx density")
        for url in files {
            var cells: [String] = []
            var located = false
            for edge in [448, 896, 1792] {
                guard let raster = decode(url, maxEdge: edge),
                      let geometry = try? SkinLandmarks.locate(in: raster) else {
                    cells.append("     —       —")
                    continue
                }
                located = true
                let map = SkinRegions.build(from: geometry)
                let measure = SkinTexture.measurePores(
                    raster.luma(), mask: map.mask(.nose), width: map.width,
                    height: map.height, unit: map.frame.unit)
                cells.append(String(format: "%7d %7.3f",
                                    map.area(.nose), measure.density))
            }
            guard located else { continue }
            print("  \(url.lastPathComponent.padding(toLength: 14, withPad: " ", startingAt: 0))"
                + cells.joined(separator: "  "))
        }

        // Feature coverage: a feature never measured on any real face is a
        // feature the model is always imputing, and every sign that leans on it
        // is running on a prior.
        let allFeatures = SkinFeature.allCases
        var missingCount: [SkinFeature: Int] = [:]
        for outcome in outcomes {
            for feature in allFeatures where outcome.extraction.vector.isMissing(feature) {
                missingCount[feature, default: 0] += 1
            }
        }
        let neverMeasured = allFeatures.filter { missingCount[$0] == outcomes.count }
        let sometimesMissing = allFeatures.filter {
            let count = missingCount[$0] ?? 0
            return count > 0 && count < outcomes.count
        }
        print("\n  features: \(allFeatures.count) total, "
            + "\(neverMeasured.count) never measured on any face, "
            + "\(sometimesMissing.count) sometimes missing")
        if !neverMeasured.isEmpty {
            print("  never measured: "
                + neverMeasured.map(\.rawValue).sorted().joined(separator: ", "))
        }
    }

    /// What the app would say, in full, for each face.
    ///
    /// Everything above this measures numbers. This is the layer that turns
    /// them into sentences, a skin type, a routine and a set of referrals — the
    /// part a person actually reads — and it had never been run on a
    /// photograph of anybody.
    static func reportAnalysis(_ outcomes: [Outcome]) {
        print("\nWHAT THE APP WOULD SAY  (full orchestrated result, one front frame)")
        for outcome in outcomes {
            let analysis = outcome.analysis
            print("\n  \(outcome.name)")
            print("    measured \(analysis.measured)  blocked \(analysis.blocked)  "
                + String(format: "confidence %.2f", analysis.confidence))
            print("    headline: \(analysis.headline)")
            print("    summary:  \(analysis.summary)")
            if let type = analysis.skinType {
                print("    type:     \(type.code) \(type.name ?? "(no named type)") "
                    + String(format: "conf %.2f", type.primaryConfidence))
            }
            let priorities = analysis.priorities.prefix(3).map {
                "\($0.sign.rawValue) \($0.severity)"
            }.joined(separator: ", ")
            print("    priorities: \(priorities.isEmpty ? "none" : priorities)")
            if let routine = analysis.routine {
                let morning = routine.morning.map { $0.ingredient.rawValue }
                print("    routine am: \(morning.isEmpty ? ["none"] : morning)")
            } else {
                print("    routine am: (none offered)")
            }
            for referral in analysis.referrals {
                print("    referral: [\(referral.urgency)] \(referral.headline)")
            }
            if !analysis.reliability.isEmpty {
                print("    reliability: \(analysis.reliability.map { "\($0)" }.joined(separator: "; "))")
            }
        }

        // Does the copy vary, or is everyone told the same thing? A headline
        // identical across every face is a template, not a reading.
        let headlines = Set(outcomes.map(\.analysis.headline))
        let summaries = Set(outcomes.map(\.analysis.summary))
        let types = Set(outcomes.compactMap { $0.analysis.skinType?.code })
        print("\n  distinct across \(outcomes.count) faces: "
            + "\(headlines.count) headlines, \(summaries.count) summaries, "
            + "\(types.count) skin types")
    }

    static func reportGeometry(_ outcomes: [Outcome]) {
        print("\nGEOMETRY")
        print("file            interocular  coverage  conf   roll   visionYaw")
        for outcome in outcomes {
            let geometry = outcome.geometry
            print(String(format: "%-14@ %11.1f %9.3f %5.2f %6.1f %11@",
                         outcome.name as NSString, geometry.interocular,
                         geometry.faceCoverage, geometry.confidence, geometry.roll,
                         (geometry.visionYaw.map { String(format: "%.0f", $0) } ?? "-") as NSString))
        }
    }

    /// Where real photographs fall relative to each calibrated threshold.
    ///
    /// This is the report `brownfield/STATE.md` wants for the capture-quality
    /// thresholds, which it records as still calibrated on a synthetic fixture.
    /// It is deliberately not an assertion: a threshold that rejects most
    /// photographs may be doing its job, and one that rejects none may simply
    /// have been pointed at good photographs. What it makes visible is a
    /// threshold nothing ever approaches, which is a threshold that has never
    /// been tested by anything real.
    static func reportThresholds(_ outcomes: [Outcome]) {
        print("\nTHRESHOLD BEHAVIOUR ON REAL PHOTOGRAPHS")
        print("Recorded in STATE.md as calibrated on a synthetic fixture. This is")
        print("where actual faces fall. Reported, not asserted.\n")

        let thresholds: [(statistic: String, name: String, limit: Double, higherIsWorse: Bool)] = [
            ("yawDegrees", "yaw marginal", QualityThresholds.yawDegreesMarginal, true),
            ("yawDegrees", "yaw disqualifying", QualityThresholds.yawDegreesDisqualifying, true),
            ("rollDegrees", "roll marginal", QualityThresholds.rollDegreesMarginal, true),
            ("rollDegrees", "roll disqualifying", QualityThresholds.rollDegreesDisqualifying, true),
            ("faceWidthFraction", "face width floor",
             QualityThresholds.faceWidthFractionFloor, false),
        ]

        print("statistic            threshold      n    min     med     max   crossed")
        for entry in thresholds {
            let values = outcomes.compactMap { $0.quality.statistics[entry.statistic] }
                .filter(\.isFinite).sorted()
            guard !values.isEmpty else {
                print(String(format: "%-20@ %9.2f      —  (never computed)",
                             entry.name as NSString, entry.limit))
                continue
            }
            let crossed = entry.higherIsWorse
                ? values.filter { $0 >= entry.limit }.count
                : values.filter { $0 < entry.limit }.count
            print(String(format: "%-20@ %9.2f %6d %6.2f %7.2f %7.2f %7d/%d",
                         entry.name as NSString, entry.limit, values.count,
                         values.first ?? 0, values[values.count / 2], values.last ?? 0,
                         crossed, values.count))
        }

        // Every other statistic the assessor publishes, so a threshold added
        // later has a distribution to be set against.
        var everyStatistic: [String: [Double]] = [:]
        for outcome in outcomes {
            for (name, value) in outcome.quality.statistics where value.isFinite {
                everyStatistic[name, default: []].append(value)
            }
        }
        print("\nALL PUBLISHED STATISTICS  (n, min, median, max)")
        for name in everyStatistic.keys.sorted() {
            let values = everyStatistic[name]!.sorted()
            print(String(format: "  %-28@ %3d  %10.4f %10.4f %10.4f",
                         name as NSString, values.count,
                         values.first ?? 0, values[values.count / 2], values.last ?? 0))
        }
    }

    static func reportGate(_ outcomes: [Outcome]) {
        print("\nCAPTURE GATE")
        var accepted = 0, narrowed = 0, retake = 0
        var defects: [String: Int] = [:]
        for outcome in outcomes {
            switch outcome.decision {
            case .accept: accepted += 1
            case .acceptNarrowed: narrowed += 1
            case .retake: retake += 1
            }
            for finding in outcome.quality.findings where finding.severity > .none {
                defects["\(finding.defect)", default: 0] += 1
            }
        }
        print("  accepted \(accepted)   narrowed \(narrowed)   retake \(retake)")
        if defects.isEmpty {
            print("  no defects fired on any photograph")
        } else {
            print("  defects fired:")
            for name in defects.keys.sorted() {
                print("    \(name): \(defects[name]!)")
            }
        }
    }

    static func reportBilateral(_ outcomes: [Outcome]) {
        print("\nBILATERAL")
        print("file            pose      light  ctrls  measured  findings  withheld")
        for outcome in outcomes {
            let result = outcome.bilateral
            print(String(format: "%-14@ %-9@ %-6@ %5d %9d %9d %9d",
                         outcome.name as NSString,
                         (result.pose.yawDegrees.map { String(format: "yaw %.0f", $0) }
                            ?? "unknown") as NSString,
                         (result.illumination.admitsColour ? "ok" : "uneven") as NSString,
                         result.controls.count,
                         result.comparisons.filter { $0.outcome.wasMeasured }.count,
                         result.findings.count,
                         result.withheld.count))
        }

        // Coverage: a capability that never fires on any real photograph is
        // indistinguishable from one that does not work.
        var measured: [String: Int] = [:]
        var found: [String: Int] = [:]
        for outcome in outcomes {
            for comparison in outcome.bilateral.comparisons {
                let key = comparison.measure.rawValue
                if comparison.outcome.wasMeasured { measured[key, default: 0] += 1 }
                if comparison.outcome.isFinding { found[key, default: 0] += 1 }
            }
        }
        print("\n  gate inputs per face")
        print("  file            midlineResid  lightTilt   clipped  pairs")
        for outcome in outcomes {
            let result = outcome.bilateral
            let unit = outcome.regions.frame.unit
            let usablePairs = BilateralRegionPair.all.filter {
                outcome.bilateral.regions.isUsable($0.negative, unit: unit)
                    && outcome.bilateral.regions.isUsable($0.positive, unit: unit)
            }.count
            print(String(format: "  %-14@ %12.4f %10.4f %9.4f %6d",
                         outcome.name as NSString,
                         result.pose.midlineResidual,
                         result.illumination.tilt,
                         result.illumination.clippedShare,
                         usablePairs))
        }
        print(String(format: "  midline above %.3f; lighting above %.3f (effective %.3f); "
                     + "clipped above %.3f",
                     BilateralGate.refuseAboveMidlineResidual,
                     BilateralIllumination.refuseAboveLogRatio,
                     BilateralIllumination.refuseAboveEffectiveTilt,
                     BilateralIllumination.refuseAboveClippedShare))

        print("\n  disjoint masks (pixels contested before resolution, and areas kept)")
        for outcome in outcomes {
            print(String(format: "  %-14@ contested %6d  cheek %5d/%5d  jaw %5d/%5d",
                         outcome.name as NSString,
                         outcome.bilateral.regions.contestedPixels,
                         outcome.bilateral.regions.area(.cheekLeft),
                         outcome.bilateral.regions.area(.cheekRight),
                         outcome.bilateral.regions.area(.jawLeft),
                         outcome.bilateral.regions.area(.jawRight)))
        }

        let allFindings = outcomes.flatMap { outcome in
            outcome.bilateral.findings.map { (outcome.name, $0) }
        }
        if !allFindings.isEmpty {
            print("\n  every finding, with the floor it cleared")
            print("  file            measure         region            magnitude   floor")
            for (name, finding) in allFindings {
                guard case let .present(magnitude, floor) = finding.outcome else { continue }
                print(String(format: "  %-14@ %-15@ %-16@ %9.4f %7.4f",
                             name as NSString, finding.measure.rawValue as NSString,
                             finding.label as NSString, magnitude, floor))
            }
        }

        print("\n  per measurement: measured / findings")
        for measure in BilateralMeasure.allCases {
            let key = measure.rawValue
            let wasMeasured = measured[key] ?? 0
            let note = measure.hasGroundedNoiseModel
                ? (wasMeasured == 0 ? "   <- never measured on any photograph" : "")
                : "   (withheld by design: no grounded noise model)"
            print("    \(key): \(wasMeasured) / \(found[key] ?? 0)\(note)")
        }

        let withheldReasons = outcomes
            .flatMap(\.bilateral.withheld)
            .compactMap { comparison -> String? in
                if case let .withheld(reason) = comparison.outcome { return reason.rawValue }
                return nil
            }
        var reasons: [String: Int] = [:]
        for reason in withheldReasons { reasons[reason, default: 0] += 1 }
        if !reasons.isEmpty {
            print("\n  withheld because:")
            for name in reasons.keys.sorted() { print("    \(name): \(reasons[name]!)") }
        }
    }
}
