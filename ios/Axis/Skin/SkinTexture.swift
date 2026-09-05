import Foundation

/// Texture operators: the four things skin does to light that the colour
/// channels cannot see.
///
///   shine    sebum is a smooth film, so it reflects specularly. A specular
///            highlight is bright *and* desaturated, because it reflects the
///            illuminant rather than the skin — which is what separates oil
///            from a pale patch, and why "bright pixels" alone is useless.
///   lines    a wrinkle is a dark valley with one long axis. That is exactly
///            the structure a Hessian ridge filter is built to find, and the
///            eigenvector gives the direction, so horizontal forehead lines can
///            be told apart from radiating crow's feet.
///   pores    small, round, dark, all one size. A band-pass at the pore scale
///            responds to those and ignores both fine noise and the broad
///            shading a cheek carries.
///   flaking  dry skin lifts into small bright scales — high-frequency positive
///            excursions in luma with almost no colour of their own.
///
/// Everything here is scale-aware: the caller passes sigma in pixels, derived
/// from the interocular distance, so holding the phone closer does not read as
/// coarser skin.
enum SkinTexture {

    // MARK: - Filters

    /// Separable Gaussian blur. Radius is three sigma, where the kernel has
    /// fallen to about 0.4% of its peak.
    static func gaussianBlur(
        _ source: [Double],
        width: Int,
        height: Int,
        sigma: Double
    ) -> [Double] {
        guard sigma > 0 else { return source }
        let radius = max(1, Int(ceil(sigma * 3)))
        var kernel = [Double](repeating: 0, count: radius * 2 + 1)
        var total = 0.0
        for i in -radius...radius {
            let value = exp(-Double(i * i) / (2 * sigma * sigma))
            kernel[i + radius] = value
            total += value
        }
        for i in kernel.indices { kernel[i] /= total }

        var horizontal = [Double](repeating: 0, count: source.count)
        for y in 0..<height {
            let row = y * width
            for x in 0..<width {
                var acc = 0.0
                for k in -radius...radius {
                    let sx = min(width - 1, max(0, x + k))
                    acc += source[row + sx] * kernel[k + radius]
                }
                horizontal[row + x] = acc
            }
        }

        var out = [Double](repeating: 0, count: source.count)
        for y in 0..<height {
            for x in 0..<width {
                var acc = 0.0
                for k in -radius...radius {
                    let sy = min(height - 1, max(0, y + k))
                    acc += horizontal[sy * width + x] * kernel[k + radius]
                }
                out[y * width + x] = acc
            }
        }
        return out
    }

    /// Difference of Gaussians — a band-pass, used to isolate one texture scale.
    static func bandPass(
        _ source: [Double],
        width: Int,
        height: Int,
        sigma: Double,
        ratio: Double = 1.6
    ) -> [Double] {
        let inner = gaussianBlur(source, width: width, height: height, sigma: sigma)
        let outer = gaussianBlur(source, width: width, height: height, sigma: sigma * ratio)
        var out = [Double](repeating: 0, count: source.count)
        for index in out.indices { out[index] = inner[index] - outer[index] }
        return out
    }

    /// Extend the masked values outwards, so no filter ever sees the boundary.
    ///
    /// Not tidiness — necessity. The skin mask's boundary is the silhouette,
    /// the lash line and the edge of the lips, and across all three the luma
    /// steps sharply. A Gaussian at sigma 5 reaches fifteen pixels, so a
    /// forehead pixel well inside the mask still has the hairline inside its
    /// kernel, and that step swamps the two-unit ridge of an actual wrinkle.
    /// Masking *after* filtering cannot help: by then the boundary has already
    /// leaked into every pixel within the kernel's reach.
    ///
    /// Filling with the region's mean is not enough either, and that is worth
    /// stating because it was tried. Skin near the silhouette is darker than
    /// skin at the centre — that is the shape of a face — so a constant fill
    /// leaves a step of its own at the boundary, tens of luma units tall.
    /// Measured on a fixture, that residual step alone put a crow's-feet
    /// reading of 71/100 on a face with no lines drawn on it at all.
    ///
    /// So the values are pushed outward instead: each ring of empty pixels
    /// takes the mean of its filled neighbours, repeatedly, until the fill
    /// reaches past the largest kernel. The boundary stops existing rather than
    /// being moved.
    static func fillOutside(_ values: [Double], mask: [UInt8], width: Int, rings: Int = 18) -> [Double] {
        var sum = 0.0
        var count = 0
        for index in 0..<mask.count where mask[index] == 1 {
            sum += values[index]
            count += 1
        }
        guard count > 0 else { return values }
        let mean = sum / Double(count)
        let height = values.count / max(1, width)

        var out = values
        var filled = mask
        for index in 0..<out.count where filled[index] != 1 { out[index] = mean }

        for _ in 0..<rings {
            var next = filled
            var changed = false
            for y in 0..<height {
                for x in 0..<width {
                    let index = y * width + x
                    guard filled[index] != 1 else { continue }
                    var total = 0.0
                    var neighbours = 0
                    if x > 0, filled[index - 1] == 1 { total += out[index - 1]; neighbours += 1 }
                    if x < width - 1, filled[index + 1] == 1 { total += out[index + 1]; neighbours += 1 }
                    if y > 0, filled[index - width] == 1 { total += out[index - width]; neighbours += 1 }
                    if y < height - 1, filled[index + width] == 1 { total += out[index + width]; neighbours += 1 }
                    guard neighbours > 0 else { continue }
                    out[index] = total / Double(neighbours)
                    next[index] = 1
                    changed = true
                }
            }
            filled = next
            if !changed { break }
        }

        return out
    }

    // MARK: - Ridges

    struct RidgeField {
        /// 0..1 — how much this pixel looks like a dark line.
        var strength: [Double]
        /// Direction the line runs, radians, 0 = horizontal, wrapping at pi.
        var orientation: [Double]
    }

    /// Floor on the Frangi contrast constant.
    ///
    /// Frangi normalises by the frame's own largest structureness, and that
    /// alone makes a purely *relative* detector: on a smooth surface it
    /// promotes the largest speck of noise to a strength near one, so every
    /// face measures as heavily lined. The floor is in the units of the
    /// scale-normalised Hessian and corresponds to roughly two luma units of
    /// curvature across the crease — about the shallowest structure a phone
    /// camera resolves at all.
    static let minimumStructure = 2.5

    /// Hessian ridge filter — Frangi's vesselness measure, in 2D.
    ///
    /// A wrinkle is a valley: bright skin, dark crease, bright skin. In the
    /// Hessian that is one large positive eigenvalue across the crease and a
    /// small one along it. Frangi's ratio of the two rejects blobs — a spot has
    /// two large eigenvalues — which is what keeps this from counting every
    /// blemish as a line.
    static func ridges(
        _ grey: [Double],
        width: Int,
        height: Int,
        sigma: Double
    ) -> RidgeField {
        let smoothed = gaussianBlur(grey, width: width, height: height, sigma: sigma)
        /*
         * Why the curvature test alone is not enough.
         *
         * Frangi accepts a positive principal curvature — the signature of a
         * dark valley. The rim of a *bright* patch has one too: walking outward
         * from a highlight the luma falls and then flattens, which is concave
         * up. So an oily forehead grows a ring of apparent wrinkle around every
         * patch of shine, and the lines reading rises with the oil rather than
         * with the lines. Comparing against a local background does not fix it,
         * because a background that includes the bright interior is above the
         * rim by construction.
         *
         * What actually separates them is that a valley has higher ground on
         * *both* sides and a rim has it on one. So each candidate is sampled
         * across its own principal direction, and both shoulders have to be
         * brighter than the floor. That is the definition of a crease.
         */
        let shoulder = max(1.5, sigma * 2)
        var strength = [Double](repeating: 0, count: grey.count)
        var orientation = [Double](repeating: 0, count: grey.count)
        var structure = [Double](repeating: 0, count: grey.count)
        var blobness = [Double](repeating: 0, count: grey.count)
        var principal = [Double](repeating: 0, count: grey.count)

        let norm = sigma * sigma
        let beta = 0.5

        for y in 1..<max(2, height - 1) {
            for x in 1..<max(2, width - 1) {
                let i = y * width + x
                let centre = smoothed[i]
                let lxx = norm * (smoothed[i - 1] - 2 * centre + smoothed[i + 1])
                let lyy = norm * (smoothed[i - width] - 2 * centre + smoothed[i + width])
                let lxy = norm * (
                    smoothed[i - width - 1] + smoothed[i + width + 1]
                        - smoothed[i - width + 1] - smoothed[i + width - 1]
                ) / 4

                let half = (lxx + lyy) / 2
                let spread = max(0, ((lxx - lyy) / 2) * ((lxx - lyy) / 2) + lxy * lxy).squareRoot()
                let first = half + spread
                let second = half - spread

                // Ordered by magnitude: big is across the line, small along it.
                let big = abs(first) >= abs(second) ? first : second
                let small = abs(first) >= abs(second) ? second : first

                // A dark line has a positive principal curvature. A bright
                // ridge — the highlight on the bridge of the nose — has a
                // negative one and is dropped rather than counted as a crease.
                guard big > 0 else { continue }

                // Both shoulders brighter than the floor, sampled across the
                // principal direction. This is what rejects the rim of a
                // highlight, which has higher ground on one side only.
                let across = 0.5 * atan2(2 * lxy, lxx - lyy)
                let nx = Foundation.cos(across) * shoulder
                let ny = Foundation.sin(across) * shoulder
                let floorValue = smoothed[i]
                guard let left = sample(smoothed, width, height, Double(x) - nx, Double(y) - ny),
                      let right = sample(smoothed, width, height, Double(x) + nx, Double(y) + ny),
                      left > floorValue, right > floorValue else { continue }

                principal[i] = big
                blobness[i] = abs(small) / abs(big)
                structure[i] = hypot(first, second)

                orientation[i] = wrap(across + .pi / 2)
            }
        }

        let maxStructure = structure.max() ?? 0
        let c = max(minimumStructure, maxStructure / 2)

        for i in strength.indices where principal[i] > 0 {
            let rb = blobness[i]
            let s = structure[i]
            strength[i] = exp(-(rb * rb) / (2 * beta * beta)) * (1 - exp(-(s * s) / (2 * c * c)))
        }

        return RidgeField(strength: strength, orientation: orientation)
    }

    /// Strongest ridge response across several scales — wrinkles are not all
    /// one width.
    static func multiScaleRidges(
        _ grey: [Double],
        width: Int,
        height: Int,
        sigmas: [Double]
    ) -> RidgeField {
        var strength = [Double](repeating: 0, count: grey.count)
        var orientation = [Double](repeating: 0, count: grey.count)
        for sigma in sigmas {
            let field = ridges(grey, width: width, height: height, sigma: sigma)
            for i in strength.indices where field.strength[i] > strength[i] {
                strength[i] = field.strength[i]
                orientation[i] = field.orientation[i]
            }
        }
        return RidgeField(strength: strength, orientation: orientation)
    }

    struct LineMeasure {
        /// Mean ridge strength over the region, 0..1.
        var density: Double
        /// Share of ridge energy running within tolerance of the expected direction.
        var alignment: Double
        /// Longest connected run of ridge pixels, in interocular units.
        var longest: Double

        static let none = LineMeasure(density: 0, alignment: 0, longest: 0)
    }

    /// How lined a region is, and whether the lines run the way that region's
    /// lines run.
    ///
    /// Forehead lines are horizontal; crow's feet radiate; a nasolabial fold
    /// runs diagonally. Scoring alignment as well as density is what stops a
    /// stray shadow or a strand of hair from reading as a wrinkle.
    static func measureLines(
        _ field: RidgeField,
        mask: [UInt8],
        width: Int,
        expectedAngle: Double,
        tolerance: Double,
        unit: Double
    ) -> LineMeasure {
        var values: [Double] = []
        for index in 0..<mask.count where mask[index] == 1 {
            values.append(field.strength[index])
        }
        guard !values.isEmpty else { return .none }

        let threshold = max(0.06, percentile(values, 0.9))
        var strong = [UInt8](repeating: 0, count: mask.count)
        var total = 0.0
        var count = 0
        var aligned = 0.0
        var strongEnergy = 0.0

        for index in 0..<mask.count where mask[index] == 1 {
            let strength = field.strength[index]
            total += strength
            count += 1
            guard strength >= threshold else { continue }
            strong[index] = 1
            strongEnergy += strength
            if angleDifference(field.orientation[index], expectedAngle) <= tolerance {
                aligned += strength
            }
        }

        return LineMeasure(
            density: count == 0 ? 0 : total / Double(count),
            alignment: strongEnergy == 0 ? 0 : aligned / strongEnergy,
            longest: longestExtent(strong, width: width) / max(1, unit)
        )
    }

    /// Diagonal extent of the longest 8-connected chain, in pixels.
    ///
    /// Extent rather than pixel count: a blob of forty pixels is not a line.
    private static func longestExtent(_ strong: [UInt8], width: Int) -> Double {
        var seen = [UInt8](repeating: 0, count: strong.count)
        var stack: [Int] = []
        var best = 0.0
        let height = strong.count / max(1, width)

        for start in 0..<strong.count {
            guard strong[start] == 1, seen[start] == 0 else { continue }
            seen[start] = 1
            stack.removeAll(keepingCapacity: true)
            stack.append(start)
            var minX = width
            var maxX = 0
            var minY = height
            var maxY = 0

            while let index = stack.popLast() {
                let x = index % width
                let y = index / width
                minX = min(minX, x)
                maxX = max(maxX, x)
                minY = min(minY, y)
                maxY = max(maxY, y)

                for dy in -1...1 {
                    let ny = y + dy
                    guard ny >= 0, ny < height else { continue }
                    for dx in -1...1 {
                        let nx = x + dx
                        guard nx >= 0, nx < width else { continue }
                        let neighbour = ny * width + nx
                        if strong[neighbour] == 1, seen[neighbour] == 0 {
                            seen[neighbour] = 1
                            stack.append(neighbour)
                        }
                    }
                }
            }
            best = max(best, hypot(Double(maxX - minX), Double(maxY - minY)))
        }
        return best
    }

    // MARK: - Specular

    struct SpecularMeasure {
        /// Share of the region carrying a specular highlight, 0..1.
        var coverage: Double
        /// Mean excess brightness of those highlights over the region's own skin.
        var intensity: Double
        /// How spread out the highlight is — oil sheets, a lamp is a dot.
        var spread: Double

        static let none = SpecularMeasure(coverage: 0, intensity: 0, spread: 0)
    }

    /// Specular highlights, by the minimum-channel method.
    ///
    /// The minimum channel is smoothed before thresholding, and that step is
    /// the whole measurement. Sebum is a *film*: it covers a patch, so it lifts
    /// the minimum channel over an area. Skin grain lifts it too, one pixel at
    /// a time, and on an unsmoothed image the two are indistinguishable — a
    /// matte but textured face reads as oily, which is the single most
    /// consequential thing this could get wrong.
    static func measureSpecular(
        minimumChannel: [Double],
        luma: [Double],
        mask: [UInt8],
        width: Int,
        height: Int,
        unit: Double,
        smoothedMinimum: [Double]? = nil
    ) -> SpecularMeasure {
        let smoothed = smoothedMinimum ?? gaussianBlur(minimumChannel, width: width, height: height, sigma: max(1, unit / 30))

        var minima: [Double] = []
        var lumas: [Double] = []
        var indices: [Int] = []
        for index in 0..<mask.count where mask[index] == 1 {
            minima.append(smoothed[index])
            lumas.append(luma[index])
            indices.append(index)
        }
        guard minima.count >= 16 else { return .none }

        let base = percentile(minima, 0.5)
        let upper = percentile(minima, 0.95)
        // A face with no shine has a narrow minimum-channel distribution, so
        // the gap between median and 95th is small and the threshold lands
        // above everything.
        let threshold = base + max(6, (upper - base) * 0.55)
        let meanLuma = lumas.reduce(0, +) / Double(lumas.count)

        var highlight = [UInt8](repeating: 0, count: mask.count)
        var count = 0
        var excess = 0.0
        for k in minima.indices where minima[k] >= threshold {
            highlight[indices[k]] = 1
            count += 1
            excess += max(0, lumas[k] - meanLuma)
        }
        guard count > 0 else { return .none }

        return SpecularMeasure(
            coverage: Double(count) / Double(minima.count),
            intensity: excess / Double(count),
            spread: clumpiness(highlight, mask: mask, width: width)
        )
    }

    /// How much of the highlight sits in one patch rather than scattered.
    ///
    /// Sebum covers a zone; a ring light leaves a small bright disc. Both raise
    /// coverage and only the second is concentrated, so this is what keeps a
    /// lamp reflection from being reported as an oily T-zone.
    private static func clumpiness(_ highlight: [UInt8], mask: [UInt8], width: Int) -> Double {
        guard let highlightRadius = meanRadius(highlight, width: width),
              let regionRadius = meanRadius(mask, width: width),
              regionRadius > 0 else { return 0 }
        return min(1, highlightRadius / regionRadius)
    }

    private static func meanRadius(_ mask: [UInt8], width: Int) -> Double? {
        var sumX = 0.0
        var sumY = 0.0
        var count = 0
        for index in 0..<mask.count where mask[index] == 1 {
            sumX += Double(index % width)
            sumY += Double(index / width)
            count += 1
        }
        guard count > 0 else { return nil }
        let cx = sumX / Double(count)
        let cy = sumY / Double(count)

        var spread = 0.0
        for index in 0..<mask.count where mask[index] == 1 {
            spread += hypot(Double(index % width) - cx, Double(index / width) - cy)
        }
        return spread / Double(count)
    }

    // MARK: - Pores

    struct PoreMeasure {
        /// Pores per square interocular unit.
        var density: Double
        /// Mean size inside the gate's own range, 0..1.
        var size: Double
        /// Share of region area taken up by pores.
        var coverage: Double

        static let none = PoreMeasure(density: 0, size: 0, coverage: 0)
    }

    /// Minimum band-pass contrast, in luma units, for a pore to be counted.
    static let poreFloor = 1.6

    /// Pores, as small dark round spots at a known scale.
    ///
    /// The percentile alone would always fire: it selects the top few per cent
    /// of whatever is there, noise included. Requiring the response to also
    /// clear five times the region's own noise floor — its median absolute
    /// response — is what makes a smooth surface return nothing instead of
    /// returning its own grain.
    /// What each gate inside `measurePores` did, for diagnosis against real
    /// faces. Populated by `measurePoresDiagnostic`; nothing in the app reads
    /// it.
    struct PoreDiagnostic {
        var regionPixels = 0
        var sigma = 0.0
        var noiseMedian = 0.0
        var darknessP965 = 0.0
        var threshold = 0.0
        var thresholdSetBy = ""
        var spotsAboveThreshold = 0
        var minArea = 0
        var maxArea = 0
        var blobsBeforeGates = 0
        var blobsAfterGates = 0
        var density = 0.0
    }

    /// `measurePores` with its working shown.
    ///
    /// A duplicate of the real function rather than an instrumented version of
    /// it, so the shipped path carries no diagnostic cost and cannot drift into
    /// depending on one. `VerifyAgainstPhotographs` asserts the two agree on
    /// the density they return.
    static func measurePoresDiagnostic(
        _ grey: [Double],
        mask: [UInt8],
        width: Int,
        height: Int,
        unit: Double
    ) -> PoreDiagnostic {
        var out = PoreDiagnostic()
        let sigma = max(0.7, unit / 55)
        out.sigma = sigma
        let response = bandPass(grey, width: width, height: height, sigma: sigma, ratio: 2.2)

        var darkness: [Double] = []
        var magnitudes: [Double] = []
        for index in 0..<mask.count where mask[index] == 1 {
            darkness.append(-response[index])
            magnitudes.append(abs(response[index]))
        }
        out.regionPixels = darkness.count
        guard darkness.count >= 32 else { return out }

        let noise = percentile(magnitudes, 0.25)
        let p965 = percentile(darkness, 0.965)
        let threshold = max(p965, poreFloor, noise * 5)
        out.noiseMedian = noise
        out.darknessP965 = p965
        out.threshold = threshold
        out.thresholdSetBy = threshold == p965
            ? "p96.5" : (threshold == poreFloor ? "poreFloor" : "noise*5")

        var spots = [UInt8](repeating: 0, count: mask.count)
        for index in 0..<mask.count where mask[index] == 1 && -response[index] >= threshold {
            spots[index] = 1
        }
        out.spotsAboveThreshold = SkinMorphology.count(of: spots)

        let maxArea = max(4, Int((Double.pi * (unit / 18) * (unit / 18)).rounded()))
        out.minArea = 3
        out.maxArea = maxArea
        out.blobsBeforeGates = SkinMorphology.labelBlobs(
            spots, width: width, height: height,
            minArea: 1, maxArea: Int.max, maxElongation: .infinity, minFill: 0
        ).count
        let blobs = SkinMorphology.labelBlobs(
            spots, width: width, height: height,
            minArea: 3, maxArea: maxArea, maxElongation: 2.2, minFill: 0.5
        )
        out.blobsAfterGates = blobs.count

        let regionArea = SkinMorphology.count(of: mask)
        let unitArea = max(1, unit * unit)
        out.density = Double(blobs.count) / Double(max(1, regionArea)) * unitArea
        return out
    }

    static func measurePores(
        _ grey: [Double],
        mask: [UInt8],
        width: Int,
        height: Int,
        unit: Double,
        poreResponse: [Double]? = nil
    ) -> PoreMeasure {
        let sigma = max(0.7, unit / 55)
        let response = poreResponse ?? bandPass(grey, width: width, height: height, sigma: sigma, ratio: 2.2)

        var darkness: [Double] = []
        var magnitudes: [Double] = []
        for index in 0..<mask.count where mask[index] == 1 {
            darkness.append(-response[index])
            magnitudes.append(abs(response[index]))
        }
        guard darkness.count >= 32 else { return .none }

        // The noise estimate is taken low in the distribution, not at the
        // middle.
        //
        // It was `percentile(magnitudes, 0.5)` — the median magnitude of the
        // band-pass response *over the same region the pores are in*. So the
        // pores contributed to the estimate of the noise they were being
        // measured against, and the threshold rose with the signal. Measured on
        // the fixture, drawing more pores raised the median from 0.95 to 1.53
        // and the threshold from 4.74 to 7.65, and the reported density went
        // 3.94, 3.94, 7.88, **3.94** — non-monotonic, with the most porous nose
        // scoring the same as a clear one.
        //
        // A quarter-percentile is dominated by ordinary skin between the pores,
        // which is what a noise floor is supposed to describe. The guard still
        // exists for its original purpose — a flat, grainy region where the
        // darkest pixels are only noise — but it no longer chases what it is
        // guarding against. On every face measured it now sits below `p96.5`
        // and does not bind, which is the correct behaviour when there is
        // structure to find.
        let noise = percentile(magnitudes, 0.25)
        let threshold = max(percentile(darkness, 0.965), poreFloor, noise * 5)

        var spots = [UInt8](repeating: 0, count: mask.count)
        for index in 0..<mask.count where mask[index] == 1 && -response[index] >= threshold {
            spots[index] = 1
        }

        let maxArea = max(4, Int((Double.pi * (unit / 18) * (unit / 18)).rounded()))
        // Three pixels, not two: a two-pixel blob is a pair of adjacent noise
        // peaks at any realistic grain, and counting those is how a matte cheek
        // acquires a hundred pores.
        let minArea = 3
        let blobs = SkinMorphology.labelBlobs(
            spots, width: width, height: height,
            minArea: minArea, maxArea: maxArea, maxElongation: 2.2, minFill: 0.5
        )
        guard !blobs.isEmpty else { return .none }

        let regionArea = SkinMorphology.count(of: mask)
        let area = blobs.reduce(0) { $0 + $1.area }
        let unitArea = max(1, unit * unit)

        return PoreMeasure(
            density: Double(blobs.count) / Double(max(1, regionArea)) * unitArea,
            size: clamp01(
                (Double(area) / Double(blobs.count) - Double(minArea))
                    / Double(max(1, maxArea - minArea))
            ),
            coverage: regionArea == 0 ? 0 : Double(area) / Double(regionArea)
        )
    }

    // MARK: - Flaking and roughness

    /// Flaking: small bright scales with no colour of their own.
    ///
    /// Dry skin lifts at the edges and catches light, which reads as a positive
    /// high-frequency excursion in luma. Requiring the excursion to be
    /// achromatic is what separates a scale from a raised inflamed papule,
    /// which is bright *and* red.
    static func measureFlaking(
        grey: [Double],
        saturation: [Double],
        mask: [UInt8],
        width: Int,
        height: Int,
        unit: Double,
        flakingDetail: [Double]? = nil
    ) -> Double {
        let detail = flakingDetail ?? bandPass(grey, width: width, height: height, sigma: max(0.8, unit / 70), ratio: 2.0)

        var positives: [Double] = []
        for index in 0..<mask.count where mask[index] == 1 {
            positives.append(max(0, detail[index]))
        }
        guard positives.count >= 32 else { return 0 }

        let threshold = max(1.5, percentile(positives, 0.94))
        var scales = 0
        var region = 0
        for index in 0..<mask.count where mask[index] == 1 {
            region += 1
            guard detail[index] >= threshold else { continue }
            // Skin sits around 0.25-0.4 saturation; a scale reflects white and
            // drops well below it.
            if saturation[index] < 0.26 { scales += 1 }
        }
        return region == 0 ? 0 : Double(scales) / Double(region)
    }

    /// Standard deviation of the band-passed luma — "how rough is this surface".
    ///
    /// The scale matters more than anything else here. Much above a hundredth
    /// of the interocular distance and the measurement is dominated by the
    /// shading of the face itself — the curve of a cheek — and stops
    /// discriminating between a smooth surface and a rough one at all. The band
    /// has to sit at the scale of skin relief, not at the scale of a face.
    static func roughness(
        _ grey: [Double],
        mask: [UInt8],
        width: Int,
        height: Int,
        unit: Double,
        roughnessDetail: [Double]? = nil
    ) -> Double {
        let detail = roughnessDetail ?? bandPass(grey, width: width, height: height, sigma: max(0.8, unit / 100), ratio: 2.0)
        var values: [Double] = []
        for index in 0..<mask.count where mask[index] == 1 { values.append(detail[index]) }
        guard !values.isEmpty else { return 0 }
        let mean = values.reduce(0, +) / Double(values.count)
        let variance = values.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(values.count)
        return variance.squareRoot()
    }

    // MARK: - Small helpers

    static func percentile(_ values: [Double], _ fraction: Double) -> Double {
        guard !values.isEmpty else { return 0 }
        let sorted = values.sorted()
        let index = min(sorted.count - 1, max(0, Int((fraction * Double(sorted.count - 1)).rounded())))
        return sorted[index]
    }

    /// Smallest angle between two undirected orientations, in radians.
    static func angleDifference(_ a: Double, _ b: Double) -> Double {
        var delta = abs(wrap(a) - wrap(b))
        if delta > .pi / 2 { delta = .pi - delta }
        return delta
    }

    /// Nearest-neighbour sample, nil outside the frame.
    private static func sample(
        _ values: [Double], _ width: Int, _ height: Int, _ x: Double, _ y: Double
    ) -> Double? {
        let ix = Int(x.rounded())
        let iy = Int(y.rounded())
        guard ix >= 0, iy >= 0, ix < width, iy < height else { return nil }
        return values[iy * width + ix]
    }

    private static func wrap(_ angle: Double) -> Double {
        var value = angle.truncatingRemainder(dividingBy: .pi)
        if value < 0 { value += .pi }
        return value
    }
}
