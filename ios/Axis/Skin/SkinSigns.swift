import Foundation

/// The individual readings a person recognises.
///
/// The classifier answers four broad questions. These answer the fourteen
/// specific ones — "are my pores worse", "is that a shadow or a bag", "is the
/// redness spreading" — with explicit weighted combinations of named features
/// rather than with a model.
///
/// That split is deliberate. A sign is something the user can check against the
/// mirror, so it has to be explainable in one sentence and it has to move for a
/// reason. Every score below can be read off its weights, and every score
/// carries the features that drove it so the readout can say which.
///
/// Three distinctions here are worth more than the arithmetic:
///
///   dryness vs dehydration  dryness is missing lipid — it flakes, and it is a
///                           property of the skin. Dehydration is missing water
///                           — it shows as fine crepe texture and it happens to
///                           oily skin too. They take opposite products, and
///                           conflating them is the most common mistake in
///                           consumer skin advice.
///   circles vs bags         a bag is a convexity and a circle is a colour. One
///                           is structural and the other is not, and no eye
///                           cream moves the first.
///   redness vs reactivity   a flushed face is not necessarily a reactive one.
///                           Reactivity is scored from patchiness, vessels and
///                           barrier texture, not from how red the skin is.
///
/// Severity is 0..100 and comparable across days for one person, not between
/// two people.
enum SkinSign: String, CaseIterable, Codable, Sendable {
    case oiliness
    case dryness
    case dehydration
    case redness
    case sensitivity
    case breakouts
    case pores
    case unevenTone
    case darkCircles
    case eyeBags
    case foreheadLines
    case crowsFeet
    case smileLines
    case firmness

    var label: String {
        switch self {
        case .oiliness: return "Oiliness"
        case .dryness: return "Dryness"
        case .dehydration: return "Dehydration"
        case .redness: return "Redness"
        case .sensitivity: return "Reactivity"
        case .breakouts: return "Breakouts"
        case .pores: return "Pore visibility"
        case .unevenTone: return "Uneven tone"
        case .darkCircles: return "Dark circles"
        case .eyeBags: return "Under-eye puffiness"
        case .foreheadLines: return "Forehead lines"
        case .crowsFeet: return "Crow's feet"
        case .smileLines: return "Smile lines"
        case .firmness: return "Loss of definition"
        }
    }

    /// Where this sign is measured, for the face map.
    var regions: [SkinRegion] {
        switch self {
        case .oiliness: return [.forehead, .nose, .glabella]
        case .dryness: return [.cheekLeft, .cheekRight, .jawLeft, .jawRight]
        case .dehydration: return [.cheekLeft, .cheekRight, .periorbitalLeft, .periorbitalRight]
        case .redness: return [.cheekLeft, .cheekRight, .nose]
        case .sensitivity: return [.cheekLeft, .cheekRight, .nose]
        case .breakouts: return [.forehead, .cheekLeft, .cheekRight, .chin, .jawLeft, .jawRight]
        case .pores: return [.nose, .cheekLeft, .cheekRight]
        case .unevenTone: return [.cheekLeft, .cheekRight, .forehead]
        case .darkCircles: return [.periorbitalLeft, .periorbitalRight]
        case .eyeBags: return [.periorbitalLeft, .periorbitalRight]
        case .foreheadLines: return [.forehead, .glabella]
        case .crowsFeet: return [.crowsFeetLeft, .crowsFeetRight]
        case .smileLines: return [.nasolabialLeft, .nasolabialRight, .perioral]
        case .firmness: return [.jawLeft, .jawRight, .chin]
        }
    }

    /// Feature weights. Positive raises severity, negative lowers it.
    var weights: [SkinFeature: Double] {
        switch self {
        case .oiliness:
            // Weighted towards the T-zone because that is where sebum is, and
            // towards diffuseness because a tight highlight is a lamp, not oil.
            return [
                .shineTZone: 0.34, .shineNose: 0.16, .shineForehead: 0.14,
                .shineIntensity: 0.12, .shineDiffuseness: 0.10,
                .poreCoverageTZone: 0.08, .shineChin: 0.06,
                // A frame under a hard cast over-reads shine, so it is discounted.
                .colourCast: -0.10
            ]
        case .dryness:
            return [
                .flakeUZone: 0.34, .flakeCheek: 0.24, .flakeTZone: 0.12,
                .roughnessCheek: 0.16, .roughnessGlobal: 0.10,
                // Oil and flaking rarely coexist; measured shine argues against.
                .shineUZone: -0.14
            ]
        case .dehydration:
            // Fine crepe texture without flaking, and without it being lines.
            // This is the one that goes with oily skin, so shine is not deducted.
            return [
                .microtextureU: 0.40, .roughnessGlobal: 0.22, .lineUnderEye: 0.16,
                .underEyeLineDensity: 0.12, .flakeUZone: -0.08, .lineForeheadLongest: -0.10
            ]
        case .redness:
            return [
                .erythemaGlobal: 0.34, .erythemaCheek: 0.24, .erythemaNose: 0.14,
                .erythemaCentralBias: 0.14, .vesselDensity: 0.14
            ]
        case .sensitivity:
            // Deliberately not driven by how red the skin is: a permanently
            // flushed complexion is not the same as one that reacts.
            return [
                .erythemaPatchiness: 0.30, .vesselDensity: 0.22, .erythemaSpread: 0.18,
                .roughnessCheek: 0.14, .flakeCheek: 0.12, .erythemaCentralBias: 0.10,
                .evenness: -0.08
            ]
        case .breakouts:
            return [
                .lesionDensityTZone: 0.36, .lesionDensityUZone: 0.26, .lesionSizeMean: 0.18,
                .erythemaPatchiness: 0.12, .shineTZone: 0.08
            ]
        case .pores:
            return [
                .poreDensityNose: 0.32, .poreSizeNose: 0.24, .poreDensityCheek: 0.22,
                .poreCoverageTZone: 0.16, .shineTZone: 0.06
            ]
        case .unevenTone:
            return [
                .spotDensity: 0.30, .spotContrast: 0.22, .lightnessSpread: 0.20,
                .melaninSpreadCheek: 0.16, .spotSizeMean: 0.12, .evenness: -0.20
            ]
        case .darkCircles:
            // Colour, not shape. The shape half is `eyeBags`, and keeping them
            // apart is what lets the routine recommend something for one and
            // nothing at all for the other.
            return [
                .underEyeDarkness: 0.42, .underEyePigment: 0.22, .underEyeVascular: 0.22,
                .underEyeAsymmetry: 0.08, .eyeBagShadow: 0.06
            ]
        case .eyeBags:
            return [
                .eyeBagShadow: 0.40, .eyeBagSharpness: 0.30,
                .underEyeLineDensity: 0.14, .underEyeDarkness: 0.16
            ]
        case .foreheadLines:
            return [
                .lineForeheadDensity: 0.34, .lineForeheadLongest: 0.26,
                // Alignment is the check on the other two: real forehead lines
                // run across.
                .lineForeheadAlignment: 0.22, .lineGlabella: 0.18
            ]
        case .crowsFeet:
            return [
                .lineCrowsFeet: 0.44, .lineCrowsFeetLongest: 0.32,
                .underEyeLineDensity: 0.14, .lineUnderEye: 0.10
            ]
        case .smileLines:
            return [.lineNasolabial: 0.46, .nasolabialDepth: 0.34, .linePerioral: 0.20]
        case .firmness:
            // Inverted: a crisp jawline scores low. Flagged everywhere as a
            // proxy — it moves with head angle, so only the trend under a fixed
            // protocol means anything.
            return [
                .jawlineDefinition: -0.50, .nasolabialDepth: 0.28,
                .lineNasolabial: 0.14, .linePerioral: 0.08
            ]
        }
    }

    /// Added before scaling — sets where "nothing to report" sits.
    var offset: Double {
        switch self {
        case .oiliness: return -0.05
        case .dryness: return 0
        case .dehydration: return 0.02
        case .redness: return -0.08
        case .sensitivity: return -0.02
        case .breakouts: return 0
        case .pores: return -0.04
        case .unevenTone: return 0.02
        case .darkCircles: return -0.04
        case .eyeBags: return -0.06
        case .foreheadLines: return -0.05
        case .crowsFeet: return -0.05
        case .smileLines: return -0.08
        case .firmness: return 0.50
        }
    }
}

enum SkinBand: String, Codable, Sendable {
    case clear, mild, moderate, marked

    var label: String { rawValue }

    static func of(severity: Int) -> SkinBand {
        if severity < 18 { return .clear }
        if severity < 38 { return .mild }
        if severity < 62 { return .moderate }
        return .marked
    }
}

struct SkinSignScore: Identifiable, Sendable {
    let sign: SkinSign
    /// 0..100. Comparable across days for one person, not between people.
    let severity: Int
    let band: SkinBand
    /// 0..1 — how much the frame supported this particular reading.
    let confidence: Double
    /// One sentence saying what was measured, for the readout row.
    let detail: String
    /// Features that contributed most, largest first.
    let drivers: [SkinFeature]

    var id: String { sign.rawValue }
    var label: String { sign.label }
}

enum SkinSigns {

    /// The lowest confidence a reading can have and still be offered as
    /// something to act on.
    ///
    /// The floor exists because some signs invert their driver — "loss of
    /// definition" is high when jawline contrast is low — so a frame that could
    /// not measure the driver produces a mid-range severity out of no
    /// information at all. Severity alone would then rank that above a real
    /// finding. Below this it is still shown with its confidence, but it is not
    /// offered as a priority and nothing is recommended for it.
    static let minimumActionableConfidence = 0.35

    /// Score every sign.
    ///
    /// Confidence is the part that earns its keep: a sign whose features were
    /// mostly unmeasurable in this frame comes back with a low confidence rather
    /// than a confident middling number, and the readout shows the difference.
    static func score(
        vector: SkinFeatureVector,
        frameQuality: Double
    ) -> [SkinSignScore] {
        SkinSign.allCases.map { sign in
            var total = sign.offset
            var weightPresent = 0.0
            var weightTotal = 0.0
            var contributions: [(feature: SkinFeature, amount: Double)] = []

            for (feature, weight) in sign.weights {
                let value = vector[feature]
                total += weight * value
                weightTotal += abs(weight)
                if !vector.isMissing(feature) { weightPresent += abs(weight) }
                contributions.append((feature, abs(weight * value)))
            }

            contributions.sort { $0.amount > $1.amount }
            let severity = Int((clamp01(total) * 100).rounded())

            let coverage = weightTotal == 0 ? 0 : weightPresent / weightTotal
            // Landmark quality only matters for signs positioned off the eyes.
            let needsLandmarks = sign.regions.contains { SkinRegion.periorbital.contains($0) }
            let landmark = needsLandmarks ? vector[.landmarkConfidence] : 1
            let cast = 1 - vector[.colourCast] * 0.4

            /*
             * Coverage multiplies the rest rather than being one term among
             * four, and the difference is not cosmetic.
             *
             * As a sum, the frame and landmark terms contributed a quarter of
             * the total unconditionally — so a sign whose features were almost
             * entirely unmeasurable still scored 0.38 and cleared the
             * actionable floor. `firmness` with both its drivers missing did
             * exactly that on a frame with 0.1 sharpness, which is the precise
             * failure the floor exists to prevent: a mid-range severity
             * derived from no information, offered as a priority above a real
             * finding.
             *
             * Multiplied, the two halves say what they should. Coverage is
             * whether there was a measurement at all; the rest is how good it
             * was. Nothing measured is zero confidence, however sharp the
             * photograph.
             */
            let quality = frameQuality * 0.55 + landmark * 0.25 + cast * 0.20
            let confidence = clamp01(coverage * quality)

            return SkinSignScore(
                sign: sign,
                severity: severity,
                band: SkinBand.of(severity: severity),
                confidence: (confidence * 1000).rounded() / 1000,
                detail: detail(for: sign, vector: vector),
                drivers: contributions.prefix(3).map(\.feature)
            )
        }
    }

    /// The signs worth showing first: severity weighted by confidence, so a
    /// marked reading from a frame that could barely see the region does not
    /// outrank a moderate one that was measured cleanly.
    static func ranked(_ scores: [SkinSignScore], limit: Int = 5) -> [SkinSignScore] {
        scores
            .filter { $0.band != .clear && $0.confidence >= minimumActionableConfidence }
            .sorted {
                Double($0.severity) * $0.confidence > Double($1.severity) * $1.confidence
            }
            .prefix(limit)
            .map { $0 }
    }

    static func severity(_ scores: [SkinSignScore], _ sign: SkinSign) -> Int {
        scores.first { $0.sign == sign }?.severity ?? 0
    }

    static func score(_ scores: [SkinSignScore], _ sign: SkinSign) -> SkinSignScore? {
        scores.first { $0.sign == sign }
    }

    private static func detail(for sign: SkinSign, vector: SkinFeatureVector) -> String {
        switch sign {
        case .oiliness:
            let share = Int((clamp01(vector[.shineTZone] * 0.35) * 100).rounded())
            return "Specular highlight over \(share)% of the T-zone."
        case .dryness:
            let share = Int((clamp01(vector[.flakeUZone] * 0.06) * 100).rounded())
            return "\(share)% of the outer face reads as light-scattering scale."
        case .dehydration:
            return "Fine surface texture without flaking — a water deficit rather than a lipid one."
        case .redness:
            return vector[.erythemaCentralBias] > 0.55
                ? "Redness concentrated over the cheeks and nose rather than spread evenly."
                : "Redness measured on the haemoglobin channel, corrected for skin tone."
        case .sensitivity:
            return "Patchy redness, visible fine vessels and barrier texture, taken together."
        case .breakouts:
            return "Discrete inflamed spots, size-gated so pores and marks are excluded."
        case .pores:
            return "Small dark openings at pore scale, counted per unit of face."
        case .unevenTone:
            return "Discrete marks plus overall lightness spread across the face."
        case .darkCircles:
            let pigment = vector[.underEyePigment]
            let vascular = vector[.underEyeVascular]
            if pigment > vascular * 1.3 { return "Mostly pigment: the darkness holds its colour." }
            if vascular > pigment * 1.3 { return "Mostly vascular: blue-toned, and it moves with sleep." }
            return "Mixed pigment and vascular, measured against the cheek below."
        case .eyeBags:
            return "A luminance dip with a defined lower edge — the shadow a convexity casts."
        case .foreheadLines:
            return vector[.lineForeheadAlignment] > 0.55
                ? "Horizontal lines running across the forehead."
                : "Some line structure, but not running the way forehead lines run."
        case .crowsFeet:
            return "Radiating lines at the outer eye corner."
        case .smileLines:
            return "Depth and reach of the fold from the nose to the mouth corner."
        case .firmness:
            return "Edge contrast along the jaw. A proxy, and sensitive to head angle."
        }
    }
}
