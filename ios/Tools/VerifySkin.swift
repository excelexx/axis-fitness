import Foundation

// Executed behaviour checks for the Skin subsystem, runnable without Xcode.
//
// `AxisTests/Skin*.swift` is the real suite and `make test` is the real gate,
// but XCTest ships with Xcode and a machine with only the Command Line Tools
// cannot run either. This covers the checks that matter most — that each
// measurement responds to the thing it measures and to nothing else — and it
// runs anywhere Swift does.
//
// It is deliberately behavioural rather than a second copy of every unit
// assertion. What it is here to catch is a regression in the pipeline as a
// whole: a change that makes shine read as wrinkles, or a smooth face read as
// lined, which is exactly the class of bug that has actually happened.

struct Check {
    var passed = 0
    var failed: [String] = []

    mutating func expect(_ condition: Bool, _ description: String) {
        if condition {
            passed += 1
        } else {
            failed.append(description)
        }
    }

    mutating func greater(_ lhs: Int, _ rhs: Int, _ description: String) {
        expect(lhs > rhs, "\(description) — expected \(lhs) > \(rhs)")
    }

    mutating func less(_ lhs: Int, _ rhs: Int, _ description: String) {
        expect(lhs < rhs, "\(description) — expected \(lhs) < \(rhs)")
    }
}

@main
struct VerifySkin {
    static func severity(_ options: SkinFixture.Options, _ sign: SkinSign) throws -> Int {
        let raster = SkinFixture.face(options)
        let geometry = try SkinLandmarks.geometry(in: raster, points: SkinFixture.points())
        let regions = SkinRegions.build(from: geometry)
        let extraction = SkinFeatureExtractor.extract(geometry: geometry, regions: regions)
        let quality = SkinFrameQuality.measure(raster)
        let signs = SkinSigns.score(vector: extraction.vector, frameQuality: quality.confidence)
        return SkinSigns.severity(signs, sign)
    }

    static func analyse(_ options: SkinFixture.Options) -> SkinAnalysisResult {
        SkinAnalysis.analyse(frames: [
            .init(pose: "front", raster: SkinFixture.face(options), points: SkinFixture.points())
        ])
    }

    static func main() throws {
        var check = Check()

        // --- geometry ------------------------------------------------------
        let geometry = try SkinFixture.geometry()
        check.expect(
            abs(geometry.interocular - 2 * SkinFixture.Truth.eyeOffset) < 1,
            "interocular distance recovered"
        )
        let regions = SkinRegions.build(from: geometry)
        check.expect(regions.usable.count == SkinRegion.allCases.count, "every region usable on a clean frontal frame")
        check.expect(
            abs(regions.area(.cheekLeft) - regions.area(.cheekRight)) < regions.area(.cheekLeft) / 10,
            "left and right cheeks the same size"
        )
        check.expect(regions.frame.browV < 0, "brow above the eye line")
        check.expect(regions.frame.mouthV > 0.9 && regions.frame.mouthV < 1.4, "mouth near the anthropometric mean")
        check.expect(regions.frame.chinV > regions.frame.mouthV, "chin below the mouth")

        // The eyes and lips are cut out by position: lips pass a chrominance
        // skin gate, and without the cut-out the perioral region straddles a
        // hard edge that reads as a deep line on every face.
        let mouthIndex = Int(SkinFixture.Truth.mouthY) * geometry.width + Int(SkinFixture.Truth.centreX)
        check.expect(geometry.skinMask[mouthIndex] == 0, "mouth excluded from the skin mask")

        // --- each measurement responds to its own thing --------------------
        var options = SkinFixture.Options.default
        let baseline = options

        options = baseline; options.shineT = 0.95
        check.greater(try severity(options, .oiliness), try severity(baseline, .oiliness) + 25, "shine raises oiliness")
        // The bug that motivated the both-shoulders test: shine used to raise
        // the lines reading by more than lines did.
        check.less(try severity(options, .foreheadLines), try severity(baseline, .foreheadLines) + 10, "shine does not read as lines")

        options = baseline; options.flaking = 0.9
        check.greater(try severity(options, .dryness), try severity(baseline, .dryness) + 12, "flaking raises dryness")
        check.less(try severity(options, .breakouts), 20, "achromatic scale is not an inflamed papule")

        options = baseline; options.foreheadLines = 0.95; options.crowsFeet = 0.95
        check.greater(try severity(options, .foreheadLines), try severity(baseline, .foreheadLines) + 30, "creases raise forehead lines")
        check.greater(try severity(options, .crowsFeet), try severity(baseline, .crowsFeet), "radiating creases raise crow's feet")
        check.less(try severity(options, .unevenTone), 30, "a wrinkle is not a pigmented mark")

        options = baseline; options.underEyeShadow = 0.95
        check.greater(try severity(options, .darkCircles), try severity(baseline, .darkCircles) + 40, "shadow raises dark circles")
        check.greater(try severity(options, .eyeBags), try severity(baseline, .eyeBags) + 20, "shadow raises puffiness")

        options = baseline; options.lesions = 16
        check.greater(try severity(options, .breakouts), try severity(baseline, .breakouts) + 6, "inflamed spots raise breakouts")

        options = baseline; options.pores = 0.9
        check.greater(try severity(options, .pores), try severity(baseline, .pores) + 15, "openings raise pore visibility")

        options = baseline; options.redness = 0.8
        check.greater(try severity(options, .redness), try severity(baseline, .redness) + 10, "redness raises redness")

        // A dark complexion must not read as a different face.
        options = baseline; options.toneScale = 0.5
        let darkRedness = try severity(options, .redness)
        let paleRedness = try severity(baseline, .redness)
        check.less(abs(darkRedness - paleRedness), 12, "tone does not move redness")

        // --- the gate ------------------------------------------------------
        options = baseline; options.grain = 0
        let filtered = analyse(options)
        check.expect(filtered.blocked, "a frame with no texture at all is refused")
        check.expect(filtered.skinType == nil && filtered.routine == nil, "a refused frame carries no type and no routine")
        check.expect(!analyse(baseline).blocked, "a normal frame is not refused")

        // --- end to end ----------------------------------------------------
        let result = analyse(baseline)
        check.expect(result.measured, "a normal frame produces a reading")
        check.expect(result.signs.count == SkinSign.allCases.count, "every sign scored")
        check.expect(result.routine != nil, "a routine is built")
        check.expect(result.skinType?.code.count == 4, "a four-letter code")
        check.expect(result.summary.count > 40, "a summary worth reading")

        if let routine = result.routine {
            check.expect(routine.morning.contains { $0.phase == .protect }, "sunscreen every morning")
            check.expect(!routine.evening.contains { $0.phase == .protect }, "and never at night")
            for night in routine.week {
                for a in night.ingredients {
                    for b in night.ingredients where a != b {
                        check.expect(!SkinIngredients.conflict(a, b), "no conflicting pair on one night")
                    }
                }
            }
        }

        // The reading rebuilds from what the vault would have stored.
        if let profile = result.profile {
            let rebuilt = SkinAnalysis.rebuild(from: profile)
            check.expect(rebuilt.measured, "a stored profile rebuilds")
            check.expect(rebuilt.skinType?.code == result.skinType?.code, "the same type comes back")
            check.expect(rebuilt.regionsUsed.isEmpty, "regions are reported unmeasured, not invented")
        }

        // --- the model -----------------------------------------------------
        check.expect(SkinWeights.inputSize == SkinFeature.count, "weights match the extractor width")
        let midpoint = [Double](repeating: 0.5, count: SkinFeature.count)
        for head in SkinHead.allCases {
            let prediction = SkinModel.predict(SkinAnalysis.seedModel[head]!, classes: head.classes, input: midpoint)
            check.expect(prediction.probabilities.count == head.classes.count, "\(head.rawValue) predicts every class")
            check.expect(
                abs(prediction.probabilities.reduce(0, +) - 1) < 1e-9,
                "\(head.rawValue) returns a distribution"
            )
        }

        // Temperature cannot change which class wins.
        var sharp = SkinAnalysis.seedModel[.type]!
        sharp.temperature = 0.5
        var soft = SkinAnalysis.seedModel[.type]!
        soft.temperature = 4
        check.expect(
            SkinModel.predict(sharp, classes: SkinHead.type.classes, input: midpoint).index
                == SkinModel.predict(soft, classes: SkinHead.type.classes, input: midpoint).index,
            "temperature preserves the winner"
        )

        // --- personalisation ------------------------------------------------
        let features = (0..<SkinFeature.count).map { _ in 0.5 }
        let corrections = (0..<8).map {
            SkinCorrection(id: "c\($0)", head: .pigment, label: 0, features: features, createdAt: Date())
        }
        let tuned = SkinPersonalisation.personalise(seed: SkinAnalysis.seedModel, corrections: corrections)
        check.expect(tuned.adjusted == [.pigment], "only the corrected head moves")
        check.expect(
            tuned.model[.type]!.outputWeights == SkinAnalysis.seedModel[.type]!.outputWeights,
            "the seed model is never mutated"
        )
        check.expect(
            SkinPersonalisation.personalise(seed: SkinAnalysis.seedModel, corrections: Array(corrections.prefix(2))).adjusted.isEmpty,
            "two corrections are not enough to move anything"
        )
        check.expect(
            !SkinCorrection(id: "bad", head: .pigment, label: 9, features: features, createdAt: Date()).isValid,
            "a label past the end of the layer is rejected"
        )

        // --- the confidence floor -------------------------------------------
        //
        // Both of these were found by someone running the XCTest suite, which
        // this harness could not: they live in the gap between "compiles" and
        // "runs", so they belong here now.

        // A sign whose own features were not measured must not be offered as
        // something to act on, however sharp the photograph was. `firmness`
        // inverts its driver, so with that driver missing it produces a
        // mid-range severity out of no information at all.
        var unsupported = SkinFeatureVector()
        unsupported.markMissing(.jawlineDefinition)
        unsupported.markMissing(.nasolabialDepth)
        let unsupportedScores = SkinSigns.score(vector: unsupported, frameQuality: 0.1)
        check.expect(
            !SkinSigns.ranked(unsupportedScores).contains { $0.sign == .firmness },
            "an unmeasured inverted sign is not offered as a priority"
        )
        check.expect(
            (SkinSigns.score(unsupportedScores, .firmness)?.confidence ?? 1) < SkinSigns.minimumActionableConfidence,
            "and its confidence is below the floor rather than just above it"
        )

        // A fully measured sign on a good frame still scores high, so the
        // change above did not simply make everything uncertain.
        var measured = SkinFeatureVector()
        measured[.shineTZone] = 0.8
        let measuredScores = SkinSigns.score(vector: measured, frameQuality: 0.9)
        check.expect(
            (SkinSigns.score(measuredScores, .oiliness)?.confidence ?? 0) > 0.85,
            "a fully measured sign on a sharp frame is still confident"
        )

        // Patchy colour with visible vessels reads as reactive; evenly red skin
        // does not. Reactivity is not a synonym for redness.
        func vector(_ patch: [SkinFeature: Double]) -> SkinFeatureVector {
            var vector = SkinFeatureVector()
            vector[.jawlineDefinition] = 0.9
            vector[.evenness] = 0.9
            for (feature, value) in patch { vector[feature] = value }
            return vector
        }
        let patchy = SkinSigns.score(
            vector: vector([
                .erythemaPatchiness: 0.9, .vesselDensity: 0.8, .erythemaSpread: 0.8, .evenness: 0.4
            ]),
            frameQuality: 0.9
        )
        let evenlyRed = SkinSigns.score(
            vector: vector([.erythemaGlobal: 0.9, .erythemaCheek: 0.9, .erythemaNose: 0.8]),
            frameQuality: 0.9
        )
        check.greater(SkinSigns.severity(patchy, .sensitivity), 50, "patchy colour reads as reactive")
        check.greater(SkinSigns.severity(evenlyRed, .redness), 50, "evenly red reads as red")
        check.less(SkinSigns.severity(evenlyRed, .sensitivity), 30, "but not as reactive")

        // --- report ---------------------------------------------------------
        print("\(check.passed) checks passed, \(check.failed.count) failed.")
        for failure in check.failed { print("  FAIL  \(failure)") }
        if !check.failed.isEmpty { exit(1) }
    }
}
