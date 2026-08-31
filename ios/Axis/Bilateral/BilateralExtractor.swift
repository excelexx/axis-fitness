import Foundation

/// Measuring both sides of a face from one frame.
///
/// The join between the bilateral machinery and the skin pipeline that already
/// produces per-region readings. `SkinRegions` builds masks for
/// `cheekLeft`/`cheekRight`, `periorbitalLeft`/`Right`, `crowsFeetLeft`/`Right`,
/// `nasolabialLeft`/`Right` and `jawLeft`/`jawRight` — five paired regions that
/// already exist and have never been compared against each other.
///
/// ## What this file is careful about
///
/// **Image left is the person's right.** A selfie is mirrored by default and a
/// rear-camera photograph is not, so a module that reports "your left side"
/// without knowing which is which has a 50% chance of being wrong — and will be
/// consistently wrong, which is worse than randomly wrong because it looks
/// like a finding. `Orientation` makes the caller state it.
///
/// **The two regions must be measured identically.** Not merely by the same
/// code, but over comparable areas: a left cheek mask twice the size of the
/// right one produces a difference in every statistic that is about the masks
/// rather than the face. `coverageRatio` is checked before any comparison.
enum BilateralExtractor {

    /// Which way round the image is.
    ///
    /// No default. A default would be silently wrong for half the callers, and
    /// the failure is invisible: the numbers are right and the labels are
    /// swapped.
    enum Orientation: String, Sendable, Equatable {
        /// Front camera, mirrored — image left is the person's right.
        case mirrored
        /// Rear camera or a photo of someone else — image left is their left.
        case direct

        /// The person's side, for a region on the given image side.
        func personSide(imageSide: TargetIdentity.Laterality) -> TargetIdentity.Laterality {
            switch self {
            case .direct:   return imageSide
            case .mirrored: return imageSide.opposite ?? imageSide
            }
        }
    }

    /// The paired regions the skin pipeline already builds.
    static let pairs: [(left: SkinRegion, right: SkinRegion, anatomy: TargetIdentity.Anatomy)] = [
        (.cheekLeft, .cheekRight, .cheek),
        (.periorbitalLeft, .periorbitalRight, .infraorbital),
        (.crowsFeetLeft, .crowsFeetRight, .crowsFeet),
        (.nasolabialLeft, .nasolabialRight, .nasolabial),
        (.jawLeft, .jawRight, .jawline),
    ]

    /// What can be compared between two regions.
    ///
    /// Restricted to the readings the pipeline actually produces per region.
    /// Adding a property here without a corresponding reading would produce a
    /// zero on both sides and a confident "perfectly symmetric".
    enum Comparable: String, Sendable, CaseIterable, Equatable {
        case erythema, melanin, shine, roughness, poreDensity, lightness

        var property: Measurand.Property {
            switch self {
            case .erythema, .melanin, .lightness: return .colour
            case .shine, .roughness:              return .texture
            case .poreDensity:                    return .density
            }
        }

        var unit: MeasurandUnit {
            switch self {
            case .poreDensity: return .perSquareMillimetre
            default:           return .ratio
            }
        }

        func value(in reading: SkinRegionReading) -> Double {
            switch self {
            case .erythema:     return reading.erythema
            case .melanin:      return reading.melanin
            case .shine:        return reading.shine
            case .roughness:    return reading.roughness
            case .poreDensity:  return reading.poreDensity
            case .lightness:    return reading.relativeLightness
            }
        }

        var label: String {
            switch self {
            case .erythema:     return "redness"
            case .melanin:      return "pigmentation"
            case .shine:        return "shine"
            case .roughness:    return "texture"
            case .poreDensity:  return "pores"
            case .lightness:    return "brightness"
            }
        }
    }

    /// How different the two masks may be in size before a comparison between
    /// them is meaningless.
    ///
    /// A left cheek mask twice the size of the right samples different skin,
    /// and any difference it finds is about the mask. Twenty-five percent is
    /// loose enough to survive an ordinary few degrees of head turn and tight
    /// enough to catch a mask that has gone wrong.
    ///
    /// PROVENANCE: chosen, NOT validated.
    static let maximumCoverageMismatch = 0.25

    /// Extract a comparable pair from a completed extraction.
    ///
    /// - Returns: nil when either region was not measured at all, which is a
    ///   different outcome from measuring it as zero and must not be conflated.
    static func extract(
        _ comparable: Comparable,
        pair: (left: SkinRegion, right: SkinRegion, anatomy: TargetIdentity.Anatomy),
        readings: [SkinRegion: SkinRegionReading],
        regionMap: SkinRegionMap,
        raster: SkinRaster,
        orientation: Orientation,
        uncertainty: Quantity.Uncertainty = .unknown
    ) -> (left: BilateralComparison.Side, right: BilateralComparison.Side)? {
        guard let leftReading = readings[pair.left],
              let rightReading = readings[pair.right] else { return nil }

        let leftMask = regionMap.mask(pair.left)
        let rightMask = regionMap.mask(pair.right)
        let leftCount = leftMask.reduce(0) { $0 + ($1 > 0 ? 1 : 0) }
        let rightCount = rightMask.reduce(0) { $0 + ($1 > 0 ? 1 : 0) }
        guard leftCount > 0, rightCount > 0 else { return nil }

        let luma = raster.luma()
        let leftLuma = meanLuma(luma, mask: leftMask, count: leftCount)
        let rightLuma = meanLuma(luma, mask: rightMask, count: rightCount)

        // Image side to person side. This is the line that would be silently
        // wrong without `Orientation`.
        let leftSide = orientation.personSide(imageSide: .left)
        let rightSide = orientation.personSide(imageSide: .right)

        return (
            BilateralComparison.Side(
                laterality: leftSide,
                quantity: Quantity(
                    comparable.value(in: leftReading), comparable.unit,
                    uncertainty: uncertainty),
                sampleCount: leftCount,
                meanLuma: leftLuma),
            BilateralComparison.Side(
                laterality: rightSide,
                quantity: Quantity(
                    comparable.value(in: rightReading), comparable.unit,
                    uncertainty: uncertainty),
                sampleCount: rightCount,
                meanLuma: rightLuma)
        )
    }

    /// Whether two masks cover comparable areas.
    static func coverageIsComparable(leftCount: Int, rightCount: Int) -> Bool {
        let mean = Double(leftCount + rightCount) / 2
        guard mean > 0 else { return false }
        return abs(Double(leftCount - rightCount)) / mean <= maximumCoverageMismatch
    }

    /// Compare one property across every paired region a frame supports.
    ///
    /// The end-to-end entry point: a frame in, a set of left-right verdicts out,
    /// with no history and no second capture.
    static func compareAll(
        _ comparable: Comparable,
        readings: [SkinRegion: SkinRegionReading],
        regionMap: SkinRegionMap,
        raster: SkinRaster,
        quality: QualityReport,
        orientation: Orientation,
        uncertainty: Quantity.Uncertainty = .unknown,
        affectedBoth: Bool = false
    ) -> [BilateralComparison.Result] {
        pairs.compactMap { pair in
            guard let sides = extract(
                comparable, pair: pair, readings: readings, regionMap: regionMap,
                raster: raster, orientation: orientation, uncertainty: uncertainty)
            else { return nil }

            guard coverageIsComparable(
                leftCount: sides.left.sampleCount,
                rightCount: sides.right.sampleCount) else {
                // Reported as insufficient coverage on the smaller side rather
                // than dropped, so the person learns their head was turned.
                let smaller = sides.left.sampleCount < sides.right.sampleCount
                    ? sides.left.laterality : sides.right.laterality
                return BilateralComparison.Result(
                    measurand: measurand(for: comparable, anatomy: pair.anatomy,
                                         laterality: sides.left.laterality),
                    left: sides.left, right: sides.right,
                    verdict: .insufficientCoverage(side: smaller),
                    difference: nil, reference: nil)
            }

            let target = measurand(
                for: comparable, anatomy: pair.anatomy, laterality: sides.left.laterality)
            return BilateralComparison.compare(
                measurand: target,
                left: sides.left,
                right: sides.right,
                quality: quality,
                reference: AsymmetryReference.reference(for: target),
                affectedBoth: affectedBoth)
        }
    }

    static func measurand(
        for comparable: Comparable,
        anatomy: TargetIdentity.Anatomy,
        laterality: TargetIdentity.Laterality
    ) -> Measurand {
        Measurand(
            property: comparable.property,
            target: TargetIdentity(anatomy: anatomy, laterality: laterality),
            unit: comparable.unit,
            // A bilateral comparison is of a region's overall state, which has
            // no individual identity — the same class the corpus assigns to
            // every contour and region question.
            stationarity: .globalShape,
            captureProtocol: .singleFrontalSelfie)
    }

    private static func meanLuma(_ luma: [Double], mask: [UInt8], count: Int) -> Double {
        guard count > 0 else { return 0 }
        var total = 0.0
        for index in 0..<min(luma.count, mask.count) where mask[index] > 0 {
            total += luma[index]
        }
        return total / Double(count)
    }
}


// MARK: - Convenience on an analysis

/// Running a bilateral comparison straight from a completed skin analysis.
///
/// Lives here rather than on `SkinAnalysisResult` deliberately, and the reason
/// is the same one that put `SkinQualityBridge` in `Skin/`: the dependency
/// should point from the module that owns the vocabulary to the one that does
/// not. `Bilateral/` already knows about `SkinRegionMap` and `SkinRaster`;
/// putting this method on the result would make `Skin/` depend on `Measurand`,
/// `Stats` and `Quality` in turn, and every skin gate would have to compile the
/// whole measurement stack to typecheck a colour function.
///
/// `SkinAnalysisResult` carries `bilateralSource` — plain data, no new
/// dependency — and this extension does the rest.
extension SkinAnalysisResult {

    /// Compare one property left against right, from the frame this analysis
    /// came from.
    ///
    /// Returns an empty array when the frame was not kept or when nothing
    /// paired could be measured — never a fabricated symmetry.
    func bilateral(
        _ comparable: BilateralExtractor.Comparable,
        orientation: BilateralExtractor.Orientation,
        uncertainty: Quantity.Uncertainty = .unknown,
        affectedBoth: Bool = false
    ) -> [BilateralComparison.Result] {
        guard let source = bilateralSource, let report = quality.first else { return [] }
        return BilateralExtractor.compareAll(
            comparable,
            readings: regions,
            regionMap: source.regionMap,
            raster: source.raster,
            quality: report,
            orientation: orientation,
            uncertainty: uncertainty,
            affectedBoth: affectedBoth)
    }
}
