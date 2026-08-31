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

    /// One feature straight off a fixture, for checks about absolute scale
    /// rather than about a sign.
    static func feature(_ options: SkinFixture.Options, _ feature: SkinFeature) throws -> Double {
        let raster = SkinFixture.face(options)
        let geometry = try SkinLandmarks.geometry(in: raster, points: SkinFixture.points())
        let regions = SkinRegions.build(from: geometry)
        return SkinFeatureExtractor.extract(geometry: geometry, regions: regions).vector[feature]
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

        // Monotonic across the range, not just at one point.
        //
        // A single comparison is satisfied by a detector that is broken
        // everywhere except between the two amounts it is asked about. This one
        // was: with the noise floor taken at the median of the same region, the
        // pores raised the threshold meant to exclude them, and the reported
        // density ran 3.94, 3.94, 7.88, **3.94** as the drawn amount rose. The
        // pair the old check used happened to straddle the one rise.
        var previousPores = -1.0
        var poresMonotonic = true
        for amount in [0.0, 0.2, 0.4, 0.6, 0.8] {
            options = baseline; options.pores = amount
            let value = try feature(options, .poreDensityNose)
            if value + 1e-9 < previousPores { poresMonotonic = false }
            previousPores = value
        }
        check.expect(poresMonotonic, "pore density never falls as pores are added")

        // The vessel detector, which until now no test could reach.
        //
        // `SkinFixture` had no way to draw a linear red structure, and the
        // threshold had been raised to 0.6 — above the 0.585 that unambiguous
        // drawn vessels produce — so the feature was a constant zero for every
        // possible input. Diffuse redness is not a substitute: the detector
        // looks for ridges and a uniform flush raises none.
        options = baseline; options.vessels = 0
        let noVessels = try feature(options, .vesselDensity)
        options = baseline; options.vessels = 6
        let someVessels = try feature(options, .vesselDensity)
        check.expect(noVessels == 0, "clean skin shows no vessels")
        check.expect(someVessels > noVessels, "drawn vessels are detected at all")

        options = baseline; options.redness = 0.9
        check.expect(try feature(options, .vesselDensity) == 0,
                     "a diffuse flush is not counted as vessels")

        // Smile lines, which also had no behavioural test because the fixture
        // could not draw a nasolabial fold. Unlike the pore and vessel
        // detectors this one turned out to be working: it was reading `clear`
        // on nine real faces because those faces have no folds, not because it
        // could not see one.
        var previousSmile = -1
        var smileMonotonic = true
        for amount in [0.0, 0.3, 0.6, 1.0] {
            options = baseline; options.smileLines = amount
            let value = try severity(options, .smileLines)
            if value < previousSmile { smileMonotonic = false }
            previousSmile = value
        }
        check.expect(smileMonotonic, "smile lines never fall as folds deepen")
        options = baseline; options.smileLines = 1.0
        check.greater(try severity(options, .smileLines),
                      try severity(baseline, .smileLines) + 40,
                      "a deep nasolabial fold is plainly detected")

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

        // --- capture-quality bridge -----------------------------------------
        //
        // SkinAnalysis now attaches a QualityReport per frame and suppresses
        // signs no frame could support. The rule is `all`, not `any`: a sign is
        // withheld only when EVERY measurand it reads from was blocked, because
        // most signs draw on three or four and suppressing on `any` would blank
        // most of the screen for one hard shadow.

        func report(blocking defect: QualityMeasure.Defect) -> QualityReport {
            QualityReport(
                findings: [QualityMeasure.Finding(
                    defect: defect, severity: .disqualifying,
                    value: 1, threshold: 0, metric: "synthetic")],
                statistics: [:],
                workingEdge: SkinRaster.workingEdge,
                assessedAt: Date(timeIntervalSince1970: 0))
        }

        let cleanReport = QualityReport(
            findings: [], statistics: [:],
            workingEdge: SkinRaster.workingEdge,
            assessedAt: Date(timeIntervalSince1970: 0))

        check.expect(
            SkinQualityBridge.blockedSigns(given: [cleanReport]).isEmpty,
            "a clean frame blocks no signs")

        // An unassessed report asserts nothing. Treating it as a block would
        // blank the screen for every reading taken before the gate existed.
        check.expect(
            SkinQualityBridge.blockedSigns(
                given: [QualityReport.unassessed(at: Date(timeIntervalSince1970: 0))]).isEmpty,
            "an unassessed frame blocks no signs")
        check.expect(
            SkinQualityBridge.blockedSigns(given: []).isEmpty,
            "no frames blocks no signs")

        // Blown highlights kill sebum, so oiliness goes -- it reads from sebum
        // alone. Forehead lines read from `lines`, which highlight clipping
        // also blocks, so they go too. Pores survive: nothing in that defect's
        // impact set touches them.
        let blownBlocked = SkinQualityBridge.blockedSigns(given: [report(blocking: .highlightClipped)])
        check.expect(blownBlocked.contains(.oiliness), "blown highlights block oiliness")
        check.expect(!blownBlocked.contains(.pores), "blown highlights leave pores readable")

        // Uneven illumination blocks pigmentation and erythema but not relief,
        // so line signs must survive it.
        let unevenBlocked = SkinQualityBridge.blockedSigns(
            given: [report(blocking: .unevenIllumination)])
        check.expect(unevenBlocked.contains(.redness), "side lighting blocks redness")
        check.expect(
            !unevenBlocked.contains(.foreheadLines),
            "side lighting leaves forehead lines readable")

        // The union rule: a measurand blocked in one frame but readable in
        // another was still measured, because the pipeline merges across frames.
        let mixed = SkinQualityBridge.blockedSigns(
            given: [report(blocking: .highlightClipped), cleanReport])
        check.expect(mixed.isEmpty, "a clean second frame rescues the whole set")

        // Nothing measurable at all blocks everything.
        let dead = SkinQualityBridge.blockedSigns(given: [report(blocking: .noFace)])
        check.expect(
            dead.count == SkinSign.allCases.count,
            "a frame with no face blocks every sign")

        check.expect(
            SkinQualityBridge.primaryCause(in: [report(blocking: .noisy),
                                                report(blocking: .screenCapture)])
                == .screenCapture,
            "the most specific defect is chosen to explain a suppression")
        check.expect(
            SkinQualityBridge.primaryCause(in: [cleanReport]) == nil,
            "a clean set has no defect to explain")

        // Every sign must map to at least one measurand, or it can never be
        // suppressed and the bridge silently does nothing for it.
        for sign in SkinSign.allCases {
            check.expect(
                !SkinQualityBridge.measurands(for: sign).isEmpty,
                "\(sign.rawValue) maps to at least one measurand")
        }

        // --- report ---------------------------------------------------------
        print("\(check.passed) checks passed, \(check.failed.count) failed.")
        for failure in check.failed { print("  FAIL  \(failure)") }
        if !check.failed.isEmpty { exit(1) }
    }
}
