import CoreGraphics
import Foundation

/// Turns one photograph into the set of bilateral comparisons it supports.
///
/// ## What this is and is not
///
/// This is `P12` in `QuestionPrimitive` — contemporaneous bilateral comparison
/// — and it is the capability eighteen of the eighty-four MVP questions were
/// blocked on. `brownfield/STATE.md` called it the cheapest accurate thing Axis
/// could add, because both sides come from one frame: same light, same lens,
/// same instant, no registration between sessions and therefore none of the
/// drift that makes longitudinal comparison hard.
///
/// That argument is sound and it is also the trap. "No registration needed"
/// invites the conclusion that no gating is needed either, and the arithmetic
/// in `BilateralPose` says otherwise: a ten-degree head turn manufactures
/// roughly six percent of apparent asymmetry, which is larger than the smallest
/// asymmetry a human can see. The single frame removes the *temporal*
/// confounds. It leaves the geometric and radiometric ones completely intact,
/// and they are the ones that bite here.
///
/// So the engine is mostly gates, and the measurement is the short part.
///
/// ## Pure once the pixels are in hand
///
/// Same property as `SkinLandmarks.geometry(in:points:)` and
/// `BodyAnalysisEngine.analyzeSynchronously`: everything below takes a raster
/// and a geometry and returns a value, with no camera, no Vision call and no
/// I/O. That is what lets `Tools/VerifyBilateral.swift` drive the whole thing
/// against drawn fixtures with known ground truth, including the fixtures where
/// the right answer is a refusal.
enum BilateralEngine {

    /// Luma at or above which a pixel is treated as a clipped highlight.
    ///
    /// Not a percentile of the frame: a highlight is an absolute fact about the
    /// sensor running out of range, and a face photographed in flat light has
    /// a 99th percentile too, which a relative definition would call a
    /// highlight. 244 of 255 leaves headroom for the shoulder of the response
    /// curve without catching merely bright skin.
    static let highlightLuma = 244.0

    /// Everything one frame supports saying about left against right.
    struct Result: Sendable {
        let pose: BilateralPose.Reading
        let illumination: BilateralIllumination.Field
        /// The disjoint masks the comparison actually measured over.
        let regions: BilateralRegions
        /// The in-frame negative control per measurement — the spread of that
        /// same statistic across the region pairs that share this frame.
        let controls: [BilateralMeasure: BilateralControl]
        let comparisons: [BilateralComparison]
        /// Whole-side differences, which one photograph cannot attribute to
        /// the person rather than to the lighting. Kept apart from
        /// `comparisons` because they carry a different kind of certainty.
        let globals: [BilateralGlobalFinding]

        var findings: [BilateralComparison] {
            comparisons.filter { $0.outcome.isFinding }
        }

        /// Comparisons the frame could not support, which is a different list
        /// from the ones it measured and found nothing in.
        var withheld: [BilateralComparison] {
            comparisons.filter { !$0.outcome.wasMeasured }
        }

        /// Whether the frame supported anything at all.
        var isEmpty: Bool { comparisons.allSatisfy { !$0.outcome.wasMeasured } }
    }

    /// Read every supported bilateral comparison from one frame.
    static func analyse(
        raster: SkinRaster,
        geometry: SkinGeometry,
        regions: SkinRegionMap
    ) -> Result {
        let frame = regions.frame
        let luma = raster.luma()

        let pose = readPose(geometry: geometry, frame: frame)

        // Disjoint masks, not the region map's own. `SkinRegions` assigns a
        // pixel to every region containing it, which is right for the skin
        // readout and wrong for a control — see BilateralRegions.
        let disjoint = BilateralRegions.build(from: regions)
        let samples = illuminationSamples(
            raster: raster, regions: disjoint, unit: frame.unit, luma: luma)
        let field = BilateralIllumination.field(from: samples)

        // --- pass one: read every pair, judge nothing -----------------------
        //
        // Nothing can be judged until every pair has been read, because each
        // pair's floor is the spread of its siblings. Judging as the readings
        // arrive would mean the first pair had no control and the last had
        // four, which is how the same asymmetry becomes a finding or not
        // depending on where the region sits in a list.
        var readings: [BilateralReading] = []

        for pair in BilateralRegionPair.all {
            guard disjoint.isUsable(pair.negative, unit: frame.unit),
                  disjoint.isUsable(pair.positive, unit: frame.unit) else { continue }
            let negative = SkinColor.stats(of: raster, mask: disjoint.mask(pair.negative))
            let positive = SkinColor.stats(of: raster, mask: disjoint.mask(pair.positive))

            // Two colour channels, kept apart. Erythema answers the redness
            // questions — after wine, under a watch strap. Melanin answers the
            // pigment one, which is the driving-side photodamage question, and
            // reporting redness for that would answer something else entirely.
            readings.append(BilateralReading(
                measure: .regionColour,
                label: pair.label,
                negative: negative.erythema,
                positive: positive.erythema,
                negativeSupport: negative.pixels,
                positiveSupport: positive.pixels))

            readings.append(BilateralReading(
                measure: .regionPigment,
                label: pair.label,
                negative: negative.melanin,
                positive: positive.melanin,
                negativeSupport: negative.pixels,
                positiveSupport: positive.pixels))

            let negativeRoughness = SkinTexture.roughness(
                luma, mask: disjoint.mask(pair.negative),
                width: raster.width, height: raster.height, unit: frame.unit)
            let positiveRoughness = SkinTexture.roughness(
                luma, mask: disjoint.mask(pair.positive),
                width: raster.width, height: raster.height, unit: frame.unit)
            readings.append(BilateralReading(
                measure: .regionTexture,
                label: pair.label,
                negative: negativeRoughness,
                positive: positiveRoughness,
                negativeSupport: disjoint.area(pair.negative),
                positiveSupport: disjoint.area(pair.positive)))
        }

        // Silhouette half-width. One comparison for the whole face rather than
        // per region: it is a property of the outline, and slicing it into
        // pieces would be five chances to find the same single fact.
        if let widths = contourHalfWidths(geometry: geometry, frame: frame) {
            readings.append(BilateralReading(
                measure: .contourWidth,
                label: "face width",
                negative: widths.negative,
                positive: widths.positive,
                negativeSupport: widths.negativeSupport,
                positiveSupport: widths.positiveSupport))
        }

        // Paired landmark geometry: how far each pupil sits from the midline.
        //
        // Deliberately the only landmark distance offered. Vision reports pupil
        // centres directly and they are the landmarks it places most reliably;
        // eyelid crease height and palpebral fissure height, which two of the
        // eighteen questions actually want, need the eye outline sampled at
        // specific positions and Axis does not extract those yet.
        let negativeOffset = abs(frame.toLocal(
            x: Int(geometry.leftPupil.x), y: Int(geometry.leftPupil.y)).u)
        let positiveOffset = abs(frame.toLocal(
            x: Int(geometry.rightPupil.x), y: Int(geometry.rightPupil.y)).u)
        readings.append(BilateralReading(
            measure: .landmarkDistance,
            label: "eye position",
            negative: negativeOffset,
            positive: positiveOffset,
            negativeSupport: 64,
            positiveSupport: 64))

        // --- pass two: build the controls, then judge -----------------------
        var controls: [BilateralMeasure: BilateralControl] = [:]
        for measure in BilateralMeasure.allCases where measure.isPerRegionPair {
            let control = BilateralControl.from(readings: readings, measure: measure)
            guard control.available else { continue }
            controls[measure] = control
        }

        let comparisons = readings.map {
            judge($0, pose: pose, field: field, control: controls[$0.measure])
        }

        let globals = globalFindings(controls: controls, field: field)

        return Result(
            pose: pose,
            illumination: field,
            regions: disjoint,
            controls: controls,
            comparisons: comparisons,
            globals: globals)
    }

    /// Gate and judge one reading against its measurement's control.
    static func judge(
        _ reading: BilateralReading,
        pose: BilateralPose.Reading,
        field: BilateralIllumination.Field,
        control: BilateralControl?
    ) -> BilateralComparison {
        let decision = BilateralGate.decide(
            measure: reading.measure,
            pose: pose,
            illumination: field,
            control: control,
            supportIsBalanced: reading.supportIsBalanced,
            support: min(reading.negativeSupport, reading.positiveSupport),
            label: reading.label)

        return BilateralComparison.judge(
            reading,
            decision: decision,
            control: control,
            perceptualThreshold: reading.measure.hasPerceptualThreshold
                ? BilateralNorms.perceptibleInInterocularUnits
                : nil)
    }

    /// Whole-side differences, and whether the lighting explains them.
    ///
    /// The global component is only worth reporting when it is larger than the
    /// spread it was measured against — otherwise "one whole side is higher" is
    /// a description of noise. The lighting is called plausible when the
    /// brightness tilt runs the same way and is at least as large, which is a
    /// weak test on purpose: it is being used to add a caveat, not to remove
    /// one.
    static func globalFindings(
        controls: [BilateralMeasure: BilateralControl],
        field: BilateralIllumination.Field
    ) -> [BilateralGlobalFinding] {
        controls.values
            .filter { $0.available && abs($0.global) > $0.floor }
            .map { control in
                let side: BilateralSide = control.global > 0 ? .positiveU : .negativeU
                let lightingAgrees = (field.tilt > 0) == (control.global > 0)
                return BilateralGlobalFinding(
                    measure: control.measure,
                    magnitude: control.global,
                    larger: side,
                    lightingIsPlausible: control.measure.sensitiveToIllumination
                        && lightingAgrees
                        && abs(field.tilt) >= abs(control.global))
            }
            // Sorted so the report is stable across runs: a dictionary's values
            // arrive in whatever order the hashing gave them.
            .sorted { $0.measure.rawValue < $1.measure.rawValue }
    }

    // MARK: - Pose

    /// Assemble the pose reading from a located face.
    static func readPose(geometry: SkinGeometry, frame: SkinFrame) -> BilateralPose.Reading {
        func localU(_ point: CGPoint) -> Double {
            frame.toLocal(x: Int(point.x), y: Int(point.y)).u
        }

        // Brow, mouth and chin only. The nose tip is deliberately absent: it
        // is not on the midline — out by up to 0.34 interocular units where
        // these three agree to within 0.02 — and including it would make the
        // residual a measure of the nose landmark rather than of the face.
        let midlineOffsets = [
            localU(geometry.browCentre),
            localU(geometry.mouthCentre),
            localU(geometry.chin),
        ]

        return BilateralPose.read(
            visionYaw: geometry.visionYaw,
            midlineOffsets: midlineOffsets,
            rollDegrees: geometry.roll)
    }

    /// How far the face mask reaches either side of the midline.
    ///
    /// Measured over the band between the brow and the chin, because above the
    /// brow the mask boundary is the hairline — which is not symmetric, is not
    /// a face edge, and moves with a parting.
    ///
    /// The 95th percentile of `|u|` rather than the maximum: the maximum is one
    /// pixel, and one stray pixel of mask on an ear or a strand of hair sets
    /// the whole half-width. Returns `nil` when either side has too few rows to
    /// be a silhouette.
    static func contourHalfWidths(
        geometry: SkinGeometry,
        frame: SkinFrame
    ) -> (negative: Double, positive: Double, negativeSupport: Int, positiveSupport: Int)? {
        var negative: [Double] = []
        var positive: [Double] = []

        for y in 0..<geometry.height {
            for x in 0..<geometry.width {
                let index = y * geometry.width + x
                guard geometry.faceMask[index] == 1 else { continue }
                let local = frame.toLocal(x: x, y: y)
                guard local.v >= frame.browV, local.v <= frame.chinV else { continue }
                if local.u < 0 {
                    negative.append(-local.u)
                } else if local.u > 0 {
                    positive.append(local.u)
                }
            }
        }

        guard negative.count >= 24, positive.count >= 24 else { return nil }

        return (
            negative: SkinTexture.percentile(negative, 0.95),
            positive: SkinTexture.percentile(positive, 0.95),
            negativeSupport: negative.count,
            positiveSupport: positive.count
        )
    }

    // MARK: - Illumination

    /// Mean brightness and highlight coverage for every usable region pair.
    static func illuminationSamples(
        raster: SkinRaster,
        regions: BilateralRegions,
        unit: Double,
        luma: [Double]
    ) -> [BilateralIllumination.PairSample] {
        var samples: [BilateralIllumination.PairSample] = []

        for pair in BilateralRegionPair.all {
            guard regions.isUsable(pair.negative, unit: unit),
                  regions.isUsable(pair.positive, unit: unit) else { continue }
            let negative = brightness(
                raster: raster, luma: luma, mask: regions.mask(pair.negative))
            let positive = brightness(
                raster: raster, luma: luma, mask: regions.mask(pair.positive))
            guard negative.count > 0, positive.count > 0 else { continue }

            samples.append(BilateralIllumination.PairSample(
                label: pair.label,
                negative: negative.mean,
                positive: positive.mean,
                specularShare: max(negative.highlightShare, positive.highlightShare),
                clippedShare: max(negative.clippedShare, positive.clippedShare)))
        }

        return samples
    }

    private static func brightness(
        raster: SkinRaster,
        luma: [Double],
        mask: [UInt8]
    ) -> (mean: Double, highlightShare: Double, clippedShare: Double, count: Int) {
        var total = 0.0
        var highlights = 0
        var clipped = 0
        var count = 0
        for index in 0..<mask.count where mask[index] == 1 {
            let value = luma[index]
            total += value
            if value >= highlightLuma { highlights += 1 }
            // Per channel, not on luma: a warmly lit face clips red while
            // green and blue are still in range, and red is the channel
            // `erythemaIndex` weights at 1.335.
            let p = index * 4
            if Double(raster.pixels[p]) >= BilateralIllumination.clippedChannel
                || Double(raster.pixels[p + 1]) >= BilateralIllumination.clippedChannel
                || Double(raster.pixels[p + 2]) >= BilateralIllumination.clippedChannel {
                clipped += 1
            }
            count += 1
        }
        guard count > 0 else { return (0, 0, 0, 0) }
        return (total / Double(count), Double(highlights) / Double(count),
                Double(clipped) / Double(count), count)
    }
}
