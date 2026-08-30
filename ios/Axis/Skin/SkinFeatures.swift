import CoreGraphics
import Foundation

/// The feature contract between pixels and the model.
///
/// Everything above this is pixels; everything below is fifty-seven named
/// numbers, each normalised to roughly 0..1 against a documented anchor, so
/// that the model's weights are comparable to one another and readable as
/// "what is this decision actually resting on".
///
/// The order of `allCases` is the order of the model's input vector. Changing
/// it invalidates the shipped weights, so `SkinWeights` records the width it
/// was trained against and `SkinAnalysis` refuses a mismatch rather than
/// silently reading the wrong column.
///
/// The anchors in the comments are the value that maps to 1.0. They are the
/// single place to adjust if a feature saturates in practice.
enum SkinFeature: String, CaseIterable, Codable, Sendable {
    // Tone and global colour
    case toneITA
    case melaninGlobal
    case erythemaGlobal
    case lightnessSpread
    case erythemaSpread
    // Shine
    case shineTZone
    case shineUZone
    case shineRatio
    case shineIntensity
    case shineDiffuseness
    case shineForehead
    case shineNose
    case shineCheek
    case shineChin
    // Pores
    case poreDensityNose
    case poreDensityCheek
    case poreSizeNose
    case poreCoverageTZone
    // Dryness
    case flakeUZone
    case flakeTZone
    case flakeCheek
    case microtextureU
    case roughnessGlobal
    case roughnessCheek
    // Lines
    case lineForeheadDensity
    case lineForeheadAlignment
    case lineForeheadLongest
    case lineGlabella
    case lineCrowsFeet
    case lineCrowsFeetLongest
    case lineNasolabial
    case linePerioral
    case lineUnderEye
    // Periorbital
    case underEyeDarkness
    case underEyeVascular
    case underEyePigment
    case underEyeAsymmetry
    case eyeBagShadow
    case eyeBagSharpness
    case underEyeLineDensity
    // Pigment
    case spotDensity
    case spotContrast
    case spotSizeMean
    case melaninSpreadCheek
    case evenness
    // Vascular
    case erythemaCheek
    case erythemaNose
    case erythemaCentralBias
    case erythemaPatchiness
    case vesselDensity
    // Lesions
    case lesionDensityTZone
    case lesionDensityUZone
    case lesionSizeMean
    // Structure
    case jawlineDefinition
    case nasolabialDepth
    // Capture quality — used to gate, never to diagnose
    case colourCast
    case landmarkConfidence

    /// Index into the model's input vector.
    var offset: Int { SkinFeature.offsets[self] ?? 0 }

    private static let offsets: [SkinFeature: Int] = {
        var map: [SkinFeature: Int] = [:]
        for (index, feature) in SkinFeature.allCases.enumerated() { map[feature] = index }
        return map
    }()

    static let count = SkinFeature.allCases.count
}

/// What each feature means in words, for the readout's explanation panel.
///
/// A model that cannot say why it decided something has no business telling
/// anyone what to buy.
extension SkinFeature {
    enum Group: String, CaseIterable {
        case tone, shine, pores, dryness, lines, periorbital, pigment, vascular, lesions, structure, capture
    }

    var group: Group {
        switch self {
        case .toneITA, .melaninGlobal, .erythemaGlobal, .lightnessSpread, .erythemaSpread:
            return .tone
        case .shineTZone, .shineUZone, .shineRatio, .shineIntensity, .shineDiffuseness,
             .shineForehead, .shineNose, .shineCheek, .shineChin:
            return .shine
        case .poreDensityNose, .poreDensityCheek, .poreSizeNose, .poreCoverageTZone:
            return .pores
        case .flakeUZone, .flakeTZone, .flakeCheek, .microtextureU, .roughnessGlobal, .roughnessCheek:
            return .dryness
        case .lineForeheadDensity, .lineForeheadAlignment, .lineForeheadLongest, .lineGlabella,
             .lineCrowsFeet, .lineCrowsFeetLongest, .lineNasolabial, .linePerioral, .lineUnderEye:
            return .lines
        case .underEyeDarkness, .underEyeVascular, .underEyePigment, .underEyeAsymmetry,
             .eyeBagShadow, .eyeBagSharpness, .underEyeLineDensity:
            return .periorbital
        case .spotDensity, .spotContrast, .spotSizeMean, .melaninSpreadCheek, .evenness:
            return .pigment
        case .erythemaCheek, .erythemaNose, .erythemaCentralBias, .erythemaPatchiness, .vesselDensity:
            return .vascular
        case .lesionDensityTZone, .lesionDensityUZone, .lesionSizeMean:
            return .lesions
        case .jawlineDefinition, .nasolabialDepth:
            return .structure
        case .colourCast, .landmarkConfidence:
            return .capture
        }
    }

    var label: String {
        switch self {
        case .toneITA: return "Skin tone"
        case .melaninGlobal: return "Melanin index"
        case .erythemaGlobal: return "Overall redness"
        case .lightnessSpread: return "Tone variation"
        case .erythemaSpread: return "Redness variation"
        case .shineTZone: return "T-zone shine"
        case .shineUZone: return "Cheek and jaw shine"
        case .shineRatio: return "T-zone vs cheeks"
        case .shineIntensity: return "Shine intensity"
        case .shineDiffuseness: return "Shine spread"
        case .shineForehead: return "Forehead shine"
        case .shineNose: return "Nose shine"
        case .shineCheek: return "Cheek shine"
        case .shineChin: return "Chin shine"
        case .poreDensityNose: return "Pores · nose"
        case .poreDensityCheek: return "Pores · cheeks"
        case .poreSizeNose: return "Pore size"
        case .poreCoverageTZone: return "Pore coverage"
        case .flakeUZone: return "Flaking · cheeks and jaw"
        case .flakeTZone: return "Flaking · T-zone"
        case .flakeCheek: return "Flaking · cheeks"
        case .microtextureU: return "Fine texture · outer face"
        case .roughnessGlobal: return "Surface roughness"
        case .roughnessCheek: return "Cheek roughness"
        case .lineForeheadDensity: return "Forehead lines"
        case .lineForeheadAlignment: return "Forehead line direction"
        case .lineForeheadLongest: return "Longest forehead line"
        case .lineGlabella: return "Lines between brows"
        case .lineCrowsFeet: return "Crow's feet"
        case .lineCrowsFeetLongest: return "Crow's feet reach"
        case .lineNasolabial: return "Smile lines"
        case .linePerioral: return "Lines around the mouth"
        case .lineUnderEye: return "Under-eye lines"
        case .underEyeDarkness: return "Under-eye darkness"
        case .underEyeVascular: return "Under-eye · vascular"
        case .underEyePigment: return "Under-eye · pigment"
        case .underEyeAsymmetry: return "Left / right difference"
        case .eyeBagShadow: return "Eye bag shadow"
        case .eyeBagSharpness: return "Eye bag edge"
        case .underEyeLineDensity: return "Under-eye creping"
        case .spotDensity: return "Marks and spots"
        case .spotContrast: return "Mark contrast"
        case .spotSizeMean: return "Mark size"
        case .melaninSpreadCheek: return "Cheek pigment spread"
        case .evenness: return "Tone evenness"
        case .erythemaCheek: return "Cheek redness"
        case .erythemaNose: return "Nose redness"
        case .erythemaCentralBias: return "Central redness pattern"
        case .erythemaPatchiness: return "Redness patchiness"
        case .vesselDensity: return "Fine vessels"
        case .lesionDensityTZone: return "Breakouts · T-zone"
        case .lesionDensityUZone: return "Breakouts · cheeks and jaw"
        case .lesionSizeMean: return "Breakout size"
        case .jawlineDefinition: return "Jawline definition"
        case .nasolabialDepth: return "Smile line depth"
        case .colourCast: return "Colour cast"
        case .landmarkConfidence: return "Landmark confidence"
        }
    }
}

/// A measured feature vector, plus the features this frame could not support.
struct SkinFeatureVector {
    private(set) var values: [Double]
    /// Features no frame could measure. The model is told, rather than reading
    /// a fallback as a confident low reading.
    private(set) var missing: Set<SkinFeature>

    init() {
        values = [Double](repeating: 0, count: SkinFeature.count)
        missing = []
    }

    init(values: [Double], missing: Set<SkinFeature> = []) {
        self.values = values.count == SkinFeature.count
            ? values
            : [Double](repeating: 0.5, count: SkinFeature.count)
        self.missing = missing
    }

    subscript(feature: SkinFeature) -> Double {
        get { values[feature.offset] }
        set { values[feature.offset] = clamp01(newValue.isFinite ? newValue : 0) }
    }

    /// Record a feature this frame could not measure.
    ///
    /// It takes the midpoint rather than zero, because the model reads the
    /// midpoint as "no information" and zero as "confidently at the low end" —
    /// and a cheek that was turned away is not a cheek with no shine on it.
    mutating func markMissing(_ feature: SkinFeature) {
        missing.insert(feature)
        values[feature.offset] = 0.5
    }

    func isMissing(_ feature: SkinFeature) -> Bool { missing.contains(feature) }
}

/// Per-region readings, kept for the readout's face map.
///
/// The model does not see these — it sees the assembled vector — but a person
/// looking at their own face wants to know *where*, and "shine 0.7 on the nose,
/// 0.2 on the cheeks" is the answer to that question.
struct SkinRegionReading: Equatable, Codable, Sendable {
    var shine: Double
    var roughness: Double
    var flaking: Double
    var erythema: Double
    var melanin: Double
    var poreDensity: Double
    /// Lightness relative to the whole face; negative where it is darker.
    var relativeLightness: Double
}

struct SkinFeatureExtraction {
    var vector: SkinFeatureVector
    var regionsUsed: [SkinRegion]
    var readings: [SkinRegion: SkinRegionReading]
    /// Interocular distance in working pixels — the scale everything is in.
    var unit: Double
}
