import CoreGraphics
import Foundation

/// Turns a located face into the fifty-seven numbers the model reads.
///
/// The expensive operators — the ridge bank, the band-passes — run once over
/// the whole frame rather than once per region, because this runs on a phone
/// over up to three frames.
///
/// Two things this is careful about, both of which produced confident wrong
/// numbers when they were got wrong in the web build:
///
///   Every operator runs on the geometry's own downscaled frame. Masks built
///   at one resolution and indexed into a raster at another read plausible
///   nonsense rather than throwing, so the raster comes from the geometry and
///   the opportunity does not arise.
///
///   Everything outside the skin is flattened to the mean skin level *before*
///   any derivative operator runs. Eroding the regions keeps a measurement off
///   the silhouette but cannot help a Gaussian whose kernel still reaches the
///   hairline, and a hundred-unit step there swamps the two-unit ridge of an
///   actual wrinkle.
enum SkinFeatureExtractor {

    /// What every operator produced for one region, before assembly.
    private struct RegionMeasures {
        var colour: SkinColor.Stats = .empty
        var specular: SkinTexture.SpecularMeasure = .none
        var pores: SkinTexture.PoreMeasure = .none
        var flaking: Double = 0
        var roughness: Double = 0
        var usable: Bool = false
    }

    static func extract(
        geometry: SkinGeometry,
        regions: SkinRegionMap
    ) -> SkinFeatureExtraction {
        let raster = geometry.raster
        let width = geometry.width
        let height = geometry.height
        let unit = regions.frame.unit

        var vector = SkinFeatureVector()

        let grey = raster.luma()
        let saturation = raster.saturation()
        let minimum = raster.minimumChannel()

        // Filled once and reused: this is the image every derivative operator
        // below actually reads.
        let greyFilled = SkinTexture.fillOutside(grey, mask: geometry.skinMask, width: width)

        // Scales: a wrinkle at this working resolution is two to five pixels
        // across, expressed in interocular units to stay independent of how
        // close the camera was.
        let ridges = SkinTexture.multiScaleRidges(
            greyFilled,
            width: width,
            height: height,
            sigmas: [max(0.8, unit / 60), max(1.2, unit / 32), max(1.8, unit / 18)]
        )

        // These filters depend on the frame and scale, never on the region.
        // Reusing them avoids repeating seven full-frame convolutions for
        // every cheek, eye, forehead and zone on each of the three captures.
        let smoothedMinimum = SkinTexture.gaussianBlur(
            minimum, width: width, height: height, sigma: max(1, unit / 30))
        let poreResponse = SkinTexture.bandPass(
            greyFilled, width: width, height: height, sigma: max(0.7, unit / 55), ratio: 2.2)
        let flakingDetail = SkinTexture.bandPass(
            greyFilled, width: width, height: height, sigma: max(0.8, unit / 70), ratio: 2)
        let roughnessDetail = SkinTexture.bandPass(
            greyFilled, width: width, height: height, sigma: max(0.8, unit / 100), ratio: 2)

        var measures: [SkinRegion: RegionMeasures] = [:]
        for region in SkinRegion.allCases {
            guard regions.isUsable(region) else {
                measures[region] = RegionMeasures()
                continue
            }
            let mask = regions.mask(region)
            measures[region] = RegionMeasures(
                colour: SkinColor.stats(of: raster, mask: mask),
                specular: SkinTexture.measureSpecular(
                    minimumChannel: minimum, luma: grey, mask: mask,
                    width: width, height: height, unit: unit, smoothedMinimum: smoothedMinimum
                ),
                pores: SkinTexture.measurePores(
                    greyFilled, mask: mask, width: width, height: height, unit: unit, poreResponse: poreResponse
                ),
                flaking: SkinTexture.measureFlaking(
                    grey: greyFilled, saturation: saturation, mask: mask,
                    width: width, height: height, unit: unit, flakingDetail: flakingDetail
                ),
                roughness: SkinTexture.roughness(
                    greyFilled, mask: mask, width: width, height: height, unit: unit, roughnessDetail: roughnessDetail
                ),
                usable: true
            )
        }

        func m(_ region: SkinRegion) -> RegionMeasures { measures[region] ?? RegionMeasures() }

        let tMask = regions.union(SkinRegion.tZone)
        let uMask = regions.union(SkinRegion.uZone)
        let tSpecular = SkinTexture.measureSpecular(
            minimumChannel: minimum, luma: grey, mask: tMask,
            width: width, height: height, unit: unit, smoothedMinimum: smoothedMinimum
        )
        let uSpecular = SkinTexture.measureSpecular(
            minimumChannel: minimum, luma: grey, mask: uMask,
            width: width, height: height, unit: unit, smoothedMinimum: smoothedMinimum
        )
        let globalColour = SkinColor.stats(of: raster, mask: regions.all)

        func set(_ feature: SkinFeature, _ value: Double, missing: Bool = false) {
            if missing { vector.markMissing(feature) } else { vector[feature] = value }
        }

        // MARK: Tone and global colour

        // ITA runs about -60..+70 in practice; mapped so 0 is the dark end.
        set(.toneITA, (globalColour.ita + 60) / 130)
        // Melanin index over skin spans roughly 15..90 in this normalisation.
        set(.melaninGlobal, (globalColour.melanin - 15) / 75)
        // Erythema index of calm skin sits near 8; 40 is a thoroughly flushed face.
        set(.erythemaGlobal, (globalColour.erythema - 4) / 36)
        // 14 units of L* spread across the face is visibly blotchy.
        set(.lightnessSpread, globalColour.lightnessSpread / 14)
        set(.erythemaSpread, globalColour.erythemaSpread / 16)

        // MARK: Shine

        // 35% of a zone carrying specular highlight is a frankly oily face.
        set(.shineTZone, tSpecular.coverage / 0.35)
        set(.shineUZone, uSpecular.coverage / 0.35)
        // The T:U ratio is the single most useful oil feature: it separates
        // combination skin from uniformly oily or uniformly dry, and unlike raw
        // coverage it survives a change of lighting, because both zones move
        // together under a brighter bulb.
        set(.shineRatio, squashedRatio(tSpecular.coverage, uSpecular.coverage))
        set(.shineIntensity, tSpecular.intensity / 40)
        set(.shineDiffuseness, tSpecular.spread)
        set(.shineForehead, m(.forehead).specular.coverage / 0.35, missing: !m(.forehead).usable)
        set(.shineNose, m(.nose).specular.coverage / 0.35, missing: !m(.nose).usable)
        set(
            .shineCheek,
            pairMean(measures, .cheekLeft, .cheekRight) { $0.specular.coverage } / 0.35,
            missing: !m(.cheekLeft).usable && !m(.cheekRight).usable
        )
        set(.shineChin, m(.chin).specular.coverage / 0.35, missing: !m(.chin).usable)

        // MARK: Pores

        // 24 pores per square interocular unit is a visibly porous nose.
        //
        // Was 8, and never exercised: the detector returned zero on every real
        // face, so the divisor was chosen against a measurement that never
        // fired. With `measurePores` fixed, the fixture's visibly-porous
        // setting yields about 24 and its maximum about 28, while nine real
        // faces land between 0 and 13.6 with a median of 3.9 — so 24 puts a
        // clearly porous nose near the top of the scale and ordinary skin in
        // the lower third.
        //
        // The zero point is deliberately *not* taken from the fixture. Its
        // default surface grain clusters into pore-shaped blobs and reads 11.8
        // with no pores drawn at all, which real faces do not do — four of the
        // nine measure exactly zero. Calibrating the floor against a drawing
        // would import an artefact of the drawing.
        //
        // PROVENANCE: `[reasoned]`, cross-checked against nine faces. Not a
        // population calibration; the number of blobs on a nose is small
        // (0 to 3 on real faces), so this measurement is coarse and the divisor
        // should be re-derived from a real distribution.
        set(.poreDensityNose, m(.nose).pores.density / 24, missing: !m(.nose).usable)
        set(
            .poreDensityCheek,
            pairMean(measures, .cheekLeft, .cheekRight) { $0.pores.density } / 24,
            missing: !m(.cheekLeft).usable && !m(.cheekRight).usable
        )
        set(.poreSizeNose, m(.nose).pores.size, missing: !m(.nose).usable)
        set(.poreCoverageTZone, (m(.forehead).pores.coverage + m(.nose).pores.coverage) / 0.1)

        // MARK: Dryness

        // 6% of a region reading as achromatic scale is heavy visible flaking.
        set(.flakeUZone, zoneMean(measures, SkinRegion.uZone) { $0.flaking } / 0.06)
        set(.flakeTZone, zoneMean(measures, SkinRegion.tZone) { $0.flaking } / 0.06)
        set(.flakeCheek, pairMean(measures, .cheekLeft, .cheekRight) { $0.flaking } / 0.06)
        // 2.5 units of relief at this band is a visibly rough surface.
        set(.microtextureU, zoneMean(measures, SkinRegion.uZone) { $0.roughness } / 2.5)
        set(
            .roughnessGlobal,
            SkinTexture.roughness(greyFilled, mask: regions.all, width: width, height: height, unit: unit) / 2.5
        )
        set(.roughnessCheek, pairMean(measures, .cheekLeft, .cheekRight) { $0.roughness } / 2.5)

        // MARK: Lines

        func lines(_ region: SkinRegion, _ angle: Double, _ tolerance: Double) -> SkinTexture.LineMeasure {
            SkinTexture.measureLines(
                ridges, mask: regions.mask(region), width: width,
                expectedAngle: angle, tolerance: tolerance, unit: unit
            )
        }

        // Forehead lines run across the face: horizontal, which is 0 here.
        let forehead = lines(.forehead, 0, .pi / 5)
        set(.lineForeheadDensity, forehead.density / 0.14, missing: !m(.forehead).usable)
        set(.lineForeheadAlignment, forehead.alignment, missing: !m(.forehead).usable)
        // A line spanning 1.4 interocular units crosses the whole forehead.
        set(.lineForeheadLongest, forehead.longest / 1.4, missing: !m(.forehead).usable)

        // Glabellar "eleven" lines are vertical.
        set(.lineGlabella, lines(.glabella, .pi / 2, .pi / 5).density / 0.14, missing: !m(.glabella).usable)

        // Crow's feet radiate, so alignment is not diagnostic; density and reach are.
        let crowsLeft = lines(.crowsFeetLeft, .pi / 4, .pi / 3)
        let crowsRight = lines(.crowsFeetRight, -.pi / 4, .pi / 3)
        let crowsUsable = m(.crowsFeetLeft).usable || m(.crowsFeetRight).usable
        set(.lineCrowsFeet, ((crowsLeft.density + crowsRight.density) / 2) / 0.14, missing: !crowsUsable)
        set(.lineCrowsFeetLongest, max(crowsLeft.longest, crowsRight.longest) / 0.6, missing: !crowsUsable)

        // Nasolabial folds run down and out from the nose.
        let nasoLeft = lines(.nasolabialLeft, .pi / 3, .pi / 4)
        let nasoRight = lines(.nasolabialRight, -.pi / 3, .pi / 4)
        let nasoUsable = m(.nasolabialLeft).usable || m(.nasolabialRight).usable
        set(.lineNasolabial, ((nasoLeft.density + nasoRight.density) / 2) / 0.16, missing: !nasoUsable)
        set(.nasolabialDepth, max(nasoLeft.longest, nasoRight.longest) / 0.7, missing: !nasoUsable)

        set(.linePerioral, lines(.perioral, .pi / 2, .pi / 4).density / 0.14, missing: !m(.perioral).usable)

        let underEyeLeft = lines(.periorbitalLeft, 0, .pi / 4)
        let underEyeRight = lines(.periorbitalRight, 0, .pi / 4)
        let periUsable = m(.periorbitalLeft).usable || m(.periorbitalRight).usable
        set(.lineUnderEye, ((underEyeLeft.density + underEyeRight.density) / 2) / 0.14, missing: !periUsable)
        set(
            .underEyeLineDensity,
            ((underEyeLeft.longest + underEyeRight.longest) / 2) / 0.5,
            missing: !periUsable
        )

        // MARK: Periorbital

        let periorbital = measurePeriorbital(
            measures: measures, regions: regions, grey: greyFilled, width: width, unit: unit
        )
        set(.underEyeDarkness, periorbital.darkness / 10, missing: !periUsable)
        set(.underEyeVascular, periorbital.vascular / 8, missing: !periUsable)
        set(.underEyePigment, periorbital.pigment / 10, missing: !periUsable)
        set(.underEyeAsymmetry, periorbital.asymmetry / 6, missing: !periUsable)
        set(.eyeBagShadow, periorbital.bagShadow, missing: !periUsable)
        set(.eyeBagSharpness, periorbital.bagSharpness, missing: !periUsable)

        // MARK: Pigment

        let spots = measureSpots(
            greyFilled, mask: regions.all, width: width, height: height, unit: unit
        )
        set(.spotDensity, spots.density / 6)
        set(.spotContrast, (spots.contrast - 2) / 22)
        set(.spotSizeMean, spots.size)
        set(
            .melaninSpreadCheek,
            pairMean(measures, .cheekLeft, .cheekRight) { $0.colour.lightnessSpread } / 12
        )
        // Evenness reads better inverted, so the model and the UI agree on
        // which direction is good.
        set(.evenness, 1 - clamp01(globalColour.lightnessSpread / 14))

        // MARK: Vascular

        let cheekErythema = pairMean(measures, .cheekLeft, .cheekRight) { $0.colour.erythema }
        set(.erythemaCheek, (cheekErythema - 4) / 36)
        set(.erythemaNose, (m(.nose).colour.erythema - 4) / 36, missing: !m(.nose).usable)
        // Central bias: cheeks and nose redder than forehead and jaw. This is a
        // distribution, reported as a pattern — it is never called a diagnosis.
        let peripheral = (
            m(.forehead).colour.erythema
                + zoneMean(measures, [.jawLeft, .jawRight]) { $0.colour.erythema }
        ) / 2
        set(
            .erythemaCentralBias,
            ((cheekErythema + m(.nose).colour.erythema) / 2 - peripheral) / 12
        )
        set(
            .erythemaPatchiness,
            pairMean(measures, .cheekLeft, .cheekRight) { $0.colour.erythemaSpread } / 16
        )
        set(
            .vesselDensity,
            measureVessels(raster, mask: regions.all, width: width, height: height, unit: unit) / 0.05
        )

        // MARK: Lesions

        let lesionsT = measureLesions(raster, mask: tMask, width: width, height: height, unit: unit)
        let lesionsU = measureLesions(raster, mask: uMask, width: width, height: height, unit: unit)
        set(.lesionDensityTZone, lesionsT.density / 5)
        set(.lesionDensityUZone, lesionsU.density / 5)
        set(.lesionSizeMean, (lesionsT.size + lesionsU.size) / 2)

        // MARK: Structure

        set(
            .jawlineDefinition,
            measureJawline(grey, geometry: geometry, width: width, height: height)
        )

        // MARK: Capture quality

        // Not grey-world: skin is emphatically not grey, so measuring the
        // illuminant by how far the face is from neutral reports a heavy cast
        // on every correctly exposed photograph.
        set(.colourCast, SkinColor.castDeviation(mean: globalColour.mean))
        set(.landmarkConfidence, geometry.confidence)

        var readings: [SkinRegion: SkinRegionReading] = [:]
        for region in SkinRegion.allCases where m(region).usable {
            let measure = m(region)
            readings[region] = SkinRegionReading(
                shine: clamp01(measure.specular.coverage / 0.35),
                roughness: clamp01(measure.roughness / 2.5),
                flaking: clamp01(measure.flaking / 0.06),
                erythema: clamp01((measure.colour.erythema - 4) / 36),
                melanin: clamp01((measure.colour.melanin - 15) / 75),
                poreDensity: clamp01(measure.pores.density / 8),
                relativeLightness: measure.colour.lab.l - globalColour.lab.l
            )
        }

        return SkinFeatureExtraction(
            vector: vector,
            regionsUsed: SkinRegion.allCases.filter { m($0).usable },
            readings: readings,
            unit: unit
        )
    }

    // MARK: - Periorbital

    /// The under-eye luminance dip, in luma units, of a shadow anyone would
    /// call pronounced. The scale `eyeBagShadow` is expressed against.
    static let pronouncedShadowLuma = 40.0

    private struct PeriorbitalMeasure {
        var darkness = 0.0
        var vascular = 0.0
        var pigment = 0.0
        var asymmetry = 0.0
        var bagShadow = 0.0
        var bagSharpness = 0.0
    }

    /// Under-eye measurement, split by cause.
    ///
    /// "Dark circles" is three different things wearing one name, and they take
    /// different treatment, so measuring them separately is the whole point:
    ///
    ///   vascular   thin skin over congested vessels — blue-purple, so it shows
    ///              as a drop in b* with erythema that does not scale with the
    ///              surrounding skin's own redness
    ///   pigment    genuine hyperpigmentation — a melanin-index excess over the
    ///              cheek directly below, with b* unchanged
    ///   shadow     a bag or a hollow casting a shadow — no colour change at
    ///              all, just a luminance dip with a sharp lower edge, which is
    ///              why the vertical profile is measured and not only the mean
    ///
    /// All three are quoted against the cheek below the same eye, so a person's
    /// own skin is the reference and the numbers do not shift with tone.
    private static func measurePeriorbital(
        measures: [SkinRegion: RegionMeasures],
        regions: SkinRegionMap,
        grey: [Double],
        width: Int,
        unit: Double
    ) -> PeriorbitalMeasure {
        let sides: [(eye: SkinRegion, cheek: SkinRegion)] = [
            (.periorbitalLeft, .cheekLeft),
            (.periorbitalRight, .cheekRight)
        ]

        var darkness: [Double] = []
        var vascular: [Double] = []
        var pigment: [Double] = []
        var shadows: [Double] = []
        var sharpness: [Double] = []

        for side in sides {
            guard let eye = measures[side.eye], eye.usable,
                  let cheek = measures[side.cheek], cheek.usable else { continue }

            darkness.append(max(0, cheek.colour.lab.l - eye.colour.lab.l))
            // Bluer than the cheek means vessels; the erythema excess confirms it.
            let blueShift = max(0, cheek.colour.lab.b - eye.colour.lab.b)
            vascular.append(blueShift + max(0, eye.colour.erythema - cheek.colour.erythema) * 0.5)
            pigment.append(max(0, eye.colour.melanin - cheek.colour.melanin))

            let profile = verticalProfile(grey, mask: regions.mask(side.eye), width: width)
            shadows.append(profile.dip)
            sharpness.append(profile.sharpness)
        }

        guard !darkness.isEmpty else { return PeriorbitalMeasure() }

        return PeriorbitalMeasure(
            darkness: mean(darkness),
            vascular: mean(vascular),
            pigment: mean(pigment),
            asymmetry: darkness.count == 2 ? abs(darkness[0] - darkness[1]) : 0,
            // Normalised by a luminance, not by a length.
            //
            // This divided by `max(1, unit * 0.06)` — the interocular distance
            // in pixels — while `dip` is a difference of row-mean luma in
            // 0..255. Dividing a brightness by a length is dimensionally
            // meaningless, and the consequence was not subtle: for a typical
            // face the divisor came out near 3.4, so any dip over about three
            // luma units clamped to 1.0.
            //
            // Measured over nine real faces, the dip runs 11 to 57 luma units
            // with a median of 18. Every one of them saturated. `eyeBagShadow`
            // carries weight 0.40 in the `eyeBags` sign, so it contributed a
            // constant 40 severity points to every person — which is exactly
            // where that sign sat: 40 to 62 across nine different faces, never
            // once reaching "clear" or "mild".
            //
            // The irony is three lines up: the row-count floor exists because
            // narrow rows "manufacture a dip in every profile, which would
            // report an eye bag on everyone". That hazard was seen and guarded;
            // the divisor did it anyway.
            //
            // PROVENANCE: `[reasoned]`, checked against nine faces. 40 luma is
            // the order of a shadow that is plainly visible in a photograph —
            // about 15% of the full range — and it puts the observed
            // distribution across the usable scale (median 0.44) instead of
            // pinned at the top. It is not a population calibration and should
            // be re-derived from one.
            bagShadow: clamp01(mean(shadows) / pronouncedShadowLuma),
            bagSharpness: clamp01(mean(sharpness))
        )
    }

    /// Mean luma down a region, and how sharply it dips.
    ///
    /// A bag is a convexity: light from above leaves its lower border in
    /// shadow, so the profile falls and then recovers, with a defined edge. A
    /// hollow dips and stays down. Both are dark; the shape is what tells them
    /// apart, and the shape is what changes when someone sleeps.
    /// Exposed rather than private so `Tools/VerifyAgainstPhotographs.swift`
    /// can measure its distribution over real faces. That is how the
    /// saturation below was found, and a private helper cannot be measured.
    static func verticalProfile(
        _ grey: [Double],
        mask: [UInt8],
        width: Int
    ) -> (dip: Double, sharpness: Double) {
        var sums: [Int: (sum: Double, count: Int)] = [:]
        for index in 0..<mask.count where mask[index] == 1 {
            let y = index / width
            var row = sums[y] ?? (0, 0)
            row.sum += grey[index]
            row.count += 1
            sums[y] = row
        }
        guard sums.count >= 4 else { return (0, 0) }

        // Rows at the very top and bottom of an ellipse contain two or three
        // pixels and their means are noise. Including them manufactures a dip
        // in every profile, which would report an eye bag on everyone.
        let widest = sums.values.map(\.count).max() ?? 0
        let floor = max(3, Int(Double(widest) * 0.35))
        let rows = sums.filter { $0.value.count >= floor }.keys.sorted()
        guard rows.count >= 4 else { return (0, 0) }

        let values = rows.map { y -> Double in
            let row = sums[y] ?? (0, 1)
            return row.sum / Double(max(1, row.count))
        }

        let reference = max(values.first ?? 0, values.last ?? 0)
        var minimum = Double.infinity
        var minimumIndex = 0
        for (index, value) in values.enumerated() where value < minimum {
            minimum = value
            minimumIndex = index
        }

        let dip = max(0, reference - minimum)
        // How fast it falls into the minimum: a shadow edge is abrupt, a
        // gradual gradient is just the curve of the face.
        let window = max(1, Int(Double(values.count) * 0.25))
        let before = values[max(0, minimumIndex - window)]
        let slope = dip == 0 ? 0 : abs(before - minimum) / Double(window)

        return (dip, clamp01(slope / 3))
    }

    // MARK: - Pigment, vessels, lesions

    private struct SpotMeasure {
        var density = 0.0
        var contrast = 0.0
        var size = 0.0
    }

    /// Hyperpigmented macules — sun spots, old marks, freckle clusters.
    ///
    /// Larger than pores and flatter than lesions: the size gate distinguishes
    /// them. The shape gate matters just as much — a mark is a patch and a
    /// crease is a stroke, and without it a lined forehead is reported as a
    /// field of hyperpigmentation and then treated with the wrong ingredient.
    private static func measureSpots(
        _ grey: [Double],
        mask: [UInt8],
        width: Int,
        height: Int,
        unit: Double
    ) -> SpotMeasure {
        let detail = SkinTexture.bandPass(
            grey, width: width, height: height, sigma: max(1.2, unit / 22), ratio: 2.2
        )

        var darkness: [Double] = []
        var magnitudes: [Double] = []
        for index in 0..<mask.count where mask[index] == 1 {
            darkness.append(-detail[index])
            magnitudes.append(abs(detail[index]))
        }
        guard darkness.count >= 64 else { return SpotMeasure() }

        let noise = SkinTexture.percentile(magnitudes, 0.5)
        let threshold = max(SkinTexture.percentile(darkness, 0.97), 2, noise * 4)

        var spots = [UInt8](repeating: 0, count: mask.count)
        var contrastSum = 0.0
        var contrastCount = 0
        for index in 0..<mask.count where mask[index] == 1 && -detail[index] >= threshold {
            spots[index] = 1
            contrastSum += -detail[index]
            contrastCount += 1
        }

        let minArea = max(3, Int((Double.pi * (unit / 30) * (unit / 30)).rounded()))
        let maxArea = max(minArea + 2, Int((Double.pi * (unit / 9) * (unit / 9)).rounded()))
        let blobs = SkinMorphology.labelBlobs(
            spots, width: width, height: height,
            minArea: minArea, maxArea: maxArea, maxElongation: 2.5, minFill: 0.45
        )
        guard !blobs.isEmpty else { return SpotMeasure() }

        let region = SkinMorphology.count(of: mask)
        let area = blobs.reduce(0) { $0 + $1.area }

        return SpotMeasure(
            density: Double(blobs.count) / Double(max(1, region)) * max(1, unit * unit),
            contrast: contrastCount == 0 ? 0 : contrastSum / Double(contrastCount),
            size: clamp01(
                (Double(area) / Double(blobs.count) - Double(minArea))
                    / Double(max(1, maxArea - minArea))
            )
        )
    }

    /// Fine linear red structures. Reported as a texture measurement and never
    /// named as a condition — visible vessels have many causes and this app is
    /// in no position to say which.
    /// Ridge strength above which a linear red structure counts as a vessel.
    ///
    /// Exposed so `verify-skin.sh` can assert the detector fires below it and
    /// not above it, which is the check that was missing when it was raised out
    /// of reach.
    static let vesselRidgeThreshold = 0.35

    private static func measureVessels(
        _ raster: SkinRaster,
        mask: [UInt8],
        width: Int,
        height: Int,
        unit: Double
    ) -> Double {
        let redness = raster.redness()
        // Ridges are dark valleys, so a bright linear structure is found by
        // negating first.
        var negated = [Double](repeating: 0, count: redness.count)
        for index in negated.indices { negated[index] = -redness[index] }

        let field = SkinTexture.multiScaleRidges(
            SkinTexture.fillOutside(negated, mask: mask, width: width),
            width: width, height: height, sigmas: [max(0.8, unit / 50)]
        )

        var count = 0
        var region = 0
        for index in 0..<mask.count where mask[index] == 1 {
            region += 1
            // 0.35, restored from 0.6.
            //
            // It was raised to 0.6 to be conservative — "a value this high is a
            // genuine linear structure, not the strongest speck of grain" — and
            // the change made the feature unreachable rather than strict.
            // Nothing caught it, because `SkinFixture` had no way to draw a
            // vessel and every real face in the reference set has none, so no
            // test and no photograph ever put a linear red structure in front
            // of it.
            //
            // Measured, once the fixture could draw one:
            //
            //   drawn vessels      max ridge strength
            //   0                  0.006
            //   4                  0.585
            //   40                 0.465
            //
            // Unambiguous, deliberately drawn telangiectasia peaks at 0.585.
            // The threshold sat above every input the detector can ever
            // receive, so `vesselDensity` was a constant zero by construction.
            //
            // 0.35 separates cleanly: zero pixels on a clean fixture, 25 with
            // four vessels drawn. On nine real faces it is still almost silent,
            // which is the right answer — none of them has visible
            // telangiectasia — but the detector can now fire, and
            // `verify-skin.sh` proves it does.
            if field.strength[index] > vesselRidgeThreshold { count += 1 }
        }
        return region == 0 ? 0 : Double(count) / Double(region)
    }

    private struct LesionMeasure {
        var density = 0.0
        var size = 0.0
    }

    private static func measureLesions(
        _ raster: SkinRaster,
        mask: [UInt8],
        width: Int,
        height: Int,
        unit: Double
    ) -> LesionMeasure {
        let redness = raster.redness()
        let detail = SkinTexture.bandPass(
            SkinTexture.fillOutside(redness, mask: mask, width: width),
            width: width, height: height, sigma: max(1.0, unit / 24), ratio: 2.0
        )

        var values: [Double] = []
        for index in 0..<mask.count where mask[index] == 1 { values.append(detail[index]) }
        guard values.count >= 64 else { return LesionMeasure() }

        let noise = SkinTexture.percentile(values.map(abs), 0.5)
        let threshold = max(SkinTexture.percentile(values, 0.975), 2.5, noise * 4)

        var spots = [UInt8](repeating: 0, count: mask.count)
        for index in 0..<mask.count where mask[index] == 1 && detail[index] >= threshold {
            spots[index] = 1
        }

        let minArea = max(3, Int((Double.pi * (unit / 28) * (unit / 28)).rounded()))
        let maxArea = max(minArea + 4, Int((Double.pi * (unit / 8) * (unit / 8)).rounded()))
        let blobs = SkinMorphology.labelBlobs(
            spots, width: width, height: height,
            minArea: minArea, maxArea: maxArea, maxElongation: 2.5, minFill: 0.45
        )
        guard !blobs.isEmpty else { return LesionMeasure() }

        let region = SkinMorphology.count(of: mask)
        let area = blobs.reduce(0) { $0 + $1.area }

        return LesionMeasure(
            density: Double(blobs.count) / Double(max(1, region)) * max(1, unit * unit),
            size: clamp01(
                (Double(area) / Double(blobs.count) - Double(minArea))
                    / Double(max(1, maxArea - minArea))
            )
        )
    }

    /// Jawline definition, as edge contrast along the lower face boundary.
    ///
    /// A crude proxy for laxity, and flagged as one everywhere it surfaces: it
    /// moves with head angle and with what is behind the person, so it is only
    /// meaningful as a trend under a fixed capture protocol.
    private static func measureJawline(
        _ grey: [Double],
        geometry: SkinGeometry,
        width: Int,
        height: Int
    ) -> Double {
        let mask = geometry.faceMask
        let box = geometry.box
        guard box.height > 0 else { return 0 }

        var total = 0.0
        var count = 0
        let from = Int(box.minY + box.height * 0.6)
        let to = min(height - 1, Int(box.minY + box.height * 0.99))
        guard from < to else { return 0 }

        for y in from..<to {
            let lower = max(1, Int(box.minX))
            let upper = min(width - 1, Int(box.maxX))
            guard lower < upper else { continue }
            for x in lower..<upper {
                let index = y * width + x
                guard mask[index] == 1 else { continue }
                let isEdge = mask[index - 1] != 1 || mask[index + 1] != 1
                    || mask[index - width] != 1 || mask[index + width] != 1
                guard isEdge else { continue }
                let gx = grey[index + 1] - grey[index - 1]
                let gy = grey[index + width] - grey[index - width]
                total += hypot(gx, gy)
                count += 1
            }
        }
        guard count > 0 else { return 0 }
        // 120 units of mean edge gradient is as crisp a separation as a
        // photograph of a person against a wall ever produces.
        return clamp01(total / Double(count) / 120)
    }

    // MARK: - Small helpers

    /// T:U ratio, squashed so 1:1 sits at 0.5 and 3:1 approaches 1.
    private static func squashedRatio(_ top: Double, _ bottom: Double) -> Double {
        let value = (top + 0.01) / (bottom + 0.01)
        return clamp01(log2(value) / 3 + 0.5)
    }

    private static func pairMean(
        _ measures: [SkinRegion: RegionMeasures],
        _ left: SkinRegion,
        _ right: SkinRegion,
        _ pick: (RegionMeasures) -> Double
    ) -> Double {
        let usable = [measures[left], measures[right]].compactMap { $0 }.filter(\.usable)
        guard !usable.isEmpty else { return 0 }
        return usable.map(pick).reduce(0, +) / Double(usable.count)
    }

    private static func zoneMean(
        _ measures: [SkinRegion: RegionMeasures],
        _ regions: [SkinRegion],
        _ pick: (RegionMeasures) -> Double
    ) -> Double {
        let usable = regions.compactMap { measures[$0] }.filter(\.usable)
        guard !usable.isEmpty else { return 0 }
        return usable.map(pick).reduce(0, +) / Double(usable.count)
    }

    private static func mean(_ values: [Double]) -> Double {
        values.isEmpty ? 0 : values.reduce(0, +) / Double(values.count)
    }
}
