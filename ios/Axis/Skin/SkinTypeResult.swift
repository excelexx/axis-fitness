import Foundation

/// Skin type, on four axes.
///
/// The single word — "oily", "dry" — is what people ask for and almost useless
/// on its own: two people with oily skin, one of whom flushes at everything and
/// marks for months afterwards, need entirely different routines. Baumann's
/// framework splits the question into four near-independent axes and names the
/// sixteen combinations, and that is what the model's four heads are.
///
///   O / D   oily or dry
///   S / R   sensitive or resistant
///   P / N   pigmenting or non-pigmenting
///   W / T   wrinkle-prone or tight
///
/// Two departures, both deliberate:
///
///   Combination skin is reported as its own primary type rather than folded
///   into O, because it is the most common answer and the routine that follows
///   is genuinely different — different products on different parts of one
///   face. The Baumann letter is still O, and the card says why, because a name
///   reading "oily" above an axis reading "combination, 99%" is a contradiction
///   on its face.
///
///   An axis the model would not commit to shows as "?" rather than as a guess.
///   A four-letter code with a question mark in it is more useful than a
///   confident wrong letter, because the routine builder can then avoid
///   recommending anything that hinges on that axis.
enum SkinAxis: String, CaseIterable, Codable, Sendable {
    case hydration, sensitivity, pigment, ageing

    var label: String {
        switch self {
        case .hydration: return "Oil and moisture"
        case .sensitivity: return "Reactivity"
        case .pigment: return "Pigment response"
        case .ageing: return "Line structure"
        }
    }

    var head: SkinHead {
        switch self {
        case .hydration: return .type
        case .sensitivity: return .sensitivity
        case .pigment: return .pigment
        case .ageing: return .ageing
        }
    }
}

enum SkinPrimaryType: String, Codable, Sendable {
    case oily, dry, combination, normal

    var label: String {
        switch self {
        case .oily: return "Oily"
        case .dry: return "Dry"
        case .combination: return "Combination"
        case .normal: return "Balanced"
        }
    }

    var blurb: String {
        switch self {
        case .oily: return "Sebum across the whole face, not only the centre."
        case .dry: return "Not enough lipid: the surface scatters light and flakes."
        case .combination: return "An oily centre and a drier outer face — two problems on one face."
        case .normal: return "Neither end. Sebum and barrier both sit in the middle of the range."
        }
    }

    static func from(index: Int) -> SkinPrimaryType {
        switch index {
        case 0: return .oily
        case 1: return .dry
        case 2: return .combination
        default: return .normal
        }
    }
}

struct SkinAxisReading: Identifiable, Sendable {
    let axis: SkinAxis
    /// 'O','D','S','R','P','N','W','T', or "?" when the model abstained.
    let letter: String
    /// The word form the readout shows.
    let value: String
    let confidence: Double
    let abstained: Bool
    /// Why, in one sentence, referring to what was measured.
    let rationale: String

    var id: String { axis.rawValue }
    var label: String { axis.label }
}

struct SkinTypeResult: Sendable {
    let primary: SkinPrimaryType
    let primaryConfidence: Double
    let primaryAbstained: Bool
    /// Four letters, e.g. "OSPW". Contains "?" for any axis that abstained.
    let code: String
    /// The named type, when all four axes committed.
    let name: String?
    let description: String
    let axes: [SkinAxisReading]
    /// Probability over the four primary types, for the readout's bar.
    let primaryProbabilities: [Double]

    func letter(_ axis: SkinAxis) -> String {
        axes.first { $0.axis == axis }?.letter ?? "?"
    }

    /// True when the axis committed to its first class (O, S, P or W).
    func isPositive(_ axis: SkinAxis, _ letter: String) -> Bool {
        self.letter(axis) == letter
    }

    var settledAxes: [SkinAxis] { axes.filter { !$0.abstained }.map(\.axis) }
}

enum SkinTypes {

    /// The sixteen types.
    ///
    /// Each description says what the combination means in practice and what it
    /// implies for a routine, in the app's own voice — measured, and never
    /// diagnostic. These describe a measurement, not a person.
    static let named: [String: (name: String, description: String)] = [
        "OSPW": ("Oily, sensitive, pigmenting, wrinkle-prone",
                 "The most demanding combination: everything that inflames leaves a mark, and the marks sit on skin that is also showing line structure. Ordering matters more than ingredients here — one active at a time, introduced slowly."),
        "OSPT": ("Oily, sensitive, pigmenting, tight",
                 "Breakouts and the marks they leave are the whole story. Structure is holding, so effort belongs on calming inflammation early rather than on anything anti-ageing."),
        "OSNW": ("Oily, sensitive, non-pigmenting, wrinkle-prone",
                 "Reactive and lined, but marks fade on their own. The tension is between actives that address lines and a barrier that objects to them."),
        "OSNT": ("Oily, sensitive, non-pigmenting, tight",
                 "Reactive but resilient. Redness and breakouts come and go without leaving much behind, so a simple routine held consistently does most of the work."),
        "ORPW": ("Oily, resistant, pigmenting, wrinkle-prone",
                 "Tolerates strong actives well, and needs them: pigment and line structure both respond to the same retinoid, and this skin can take one."),
        "ORPT": ("Oily, resistant, pigmenting, tight",
                 "Uneven tone on skin that puts up with almost anything. Pigment is the target, sun protection is the lever, and the barrier will not fight you."),
        "ORNW": ("Oily, resistant, non-pigmenting, wrinkle-prone",
                 "Robust skin showing line structure. Well suited to the actives that address it, with little of the irritation that usually limits them."),
        "ORNT": ("Oily, resistant, non-pigmenting, tight",
                 "The least demanding type. Oil control and sun protection cover nearly all of it."),
        "DSPW": ("Dry, sensitive, pigmenting, wrinkle-prone",
                 "A compromised barrier that also marks and lines. Barrier repair comes first and everything else waits for it — actives on unrepaired skin here make all three problems worse."),
        "DSPT": ("Dry, sensitive, pigmenting, tight",
                 "Reactive, marking, structurally sound. Inflammation is the thing to prevent, because on this skin it is what creates the pigment."),
        "DSNW": ("Dry, sensitive, non-pigmenting, wrinkle-prone",
                 "Dryness reads as lines on this skin, and a good part of what looks like ageing is dehydration. Fix the barrier before drawing conclusions about the rest."),
        "DSNT": ("Dry, sensitive, non-pigmenting, tight",
                 "Straightforward: the barrier is the only real problem. A short routine, chosen for what it leaves out."),
        "DRPW": ("Dry, resistant, pigmenting, wrinkle-prone",
                 "Dry but tolerant, with pigment and lines to address. Actives are viable; they just need to be delivered in something rich enough."),
        "DRPT": ("Dry, resistant, pigmenting, tight",
                 "Uneven tone on dry, unreactive skin. Hydration plus a pigment active, and consistent sun protection."),
        "DRNW": ("Dry, resistant, non-pigmenting, wrinkle-prone",
                 "Line structure on skin that will tolerate what addresses it. Moisture first, then a retinoid at whatever pace stays comfortable."),
        "DRNT": ("Dry, resistant, non-pigmenting, tight",
                 "Undemanding, apart from moisture. Keep it simple and keep it up.")
    ]

    /// Assemble the type from the model's four heads and the measured signs.
    ///
    /// The signs are used for the rationale sentences only — never to override
    /// the model. Two systems disagreeing in one readout would be worse than
    /// either, so the model owns the answer and the signs explain it.
    static func resolve(
        prediction: [SkinHead: SkinPrediction],
        signs: [SkinSignScore]
    ) -> SkinTypeResult {
        guard let type = prediction[.type] else {
            return unmeasured()
        }
        let primary = SkinPrimaryType.from(index: type.index)

        var axes: [SkinAxisReading] = [hydrationAxis(type: type, primary: primary, signs: signs)]
        axes.append(binaryAxis(
            .sensitivity, prediction[.sensitivity],
            positive: "S", negative: "R",
            positiveLabel: "Sensitive", negativeLabel: "Resistant",
            rationale: reactivityRationale(prediction[.sensitivity], signs)
        ))
        axes.append(binaryAxis(
            .pigment, prediction[.pigment],
            positive: "P", negative: "N",
            positiveLabel: "Pigmenting", negativeLabel: "Non-pigmenting",
            rationale: pigmentRationale(prediction[.pigment], signs)
        ))
        axes.append(binaryAxis(
            .ageing, prediction[.ageing],
            positive: "W", negative: "T",
            positiveLabel: "Wrinkle-prone", negativeLabel: "Tight",
            rationale: ageingRationale(prediction[.ageing], signs)
        ))

        let code = axes.map(\.letter).joined()
        let entry = named[code]

        return SkinTypeResult(
            primary: primary,
            primaryConfidence: type.confidence,
            primaryAbstained: type.abstained,
            code: code,
            name: entry.map { name(for: $0.name, primary: primary) },
            description: entry.map { describe($0.description, primary: primary) }
                ?? partialDescription(primary: primary, axes: axes),
            axes: axes,
            primaryProbabilities: type.probabilities
        )
    }

    /// The framework has no letter for combination skin, so it codes as O. The
    /// code stays O, because that is what the framework says and what its
    /// published descriptions are written against; the name says what was
    /// actually measured.
    private static func name(for baumannName: String, primary: SkinPrimaryType) -> String {
        guard primary == .combination else { return baumannName }
        return baumannName.replacingOccurrences(
            of: "Oily", with: "Combination", options: [.anchored]
        )
    }

    private static func describe(_ description: String, primary: SkinPrimaryType) -> String {
        guard primary == .combination else { return description }
        return description
            + " The code reads O because combination skin behaves as oily skin does where the oil is;"
            + " the routine treats the two halves of the face differently."
    }

    private static func hydrationAxis(
        type: SkinPrediction,
        primary: SkinPrimaryType,
        signs: [SkinSignScore]
    ) -> SkinAxisReading {
        // Combination maps to O in the code, because its centre behaves as oily
        // skin does. Balanced takes whichever of oily/dry the model leaned
        // towards, which is the honest reading of a distribution that did not
        // pick an end.
        let letter: String
        if type.abstained {
            letter = "?"
        } else if primary == .oily || primary == .combination {
            letter = "O"
        } else if primary == .dry {
            letter = "D"
        } else {
            let oily = type.probabilities.indices.contains(0) ? type.probabilities[0] : 0
            let dry = type.probabilities.indices.contains(1) ? type.probabilities[1] : 0
            letter = oily >= dry ? "O" : "D"
        }

        let oiliness = SkinSigns.severity(signs, .oiliness)
        let dryness = SkinSigns.severity(signs, .dryness)
        let rationale: String
        switch primary {
        case .combination:
            rationale = "T-zone shine at \(oiliness)/100 with the outer face at \(dryness)/100 for dryness."
        case .oily:
            rationale = "Shine across the face, \(oiliness)/100, without the flaking that would argue against it."
        case .dry:
            rationale = "Flaking and roughness at \(dryness)/100, with little measurable sebum."
        case .normal:
            rationale = "Neither shine (\(oiliness)/100) nor flaking (\(dryness)/100) is doing much."
        }

        return SkinAxisReading(
            axis: .hydration,
            letter: letter,
            value: type.abstained ? "Not clear from this photograph" : primary.label,
            confidence: type.confidence,
            abstained: type.abstained,
            rationale: type.abstained
                ? "Shine and dryness both read mid-range — a frame under makeup or fresh moisturiser will do this."
                : rationale
        )
    }

    private static func binaryAxis(
        _ axis: SkinAxis,
        _ prediction: SkinPrediction?,
        positive: String,
        negative: String,
        positiveLabel: String,
        negativeLabel: String,
        rationale: String
    ) -> SkinAxisReading {
        guard let prediction else {
            return SkinAxisReading(
                axis: axis, letter: "?", value: "Not measured",
                confidence: 0, abstained: true, rationale: rationale
            )
        }
        let isPositive = prediction.index == 0
        return SkinAxisReading(
            axis: axis,
            letter: prediction.abstained ? "?" : (isPositive ? positive : negative),
            value: prediction.abstained
                ? "Not clear from this photograph"
                : (isPositive ? positiveLabel : negativeLabel),
            confidence: prediction.confidence,
            abstained: prediction.abstained,
            rationale: rationale
        )
    }

    private static func reactivityRationale(_ prediction: SkinPrediction?, _ signs: [SkinSignScore]) -> String {
        guard let prediction, !prediction.abstained else {
            return "Not enough separation between even colour and patchy colour to call it."
        }
        let reactivity = SkinSigns.severity(signs, .sensitivity)
        let redness = SkinSigns.severity(signs, .redness)
        return prediction.index == 0
            ? "Patchy redness and visible fine vessels: reactivity \(reactivity)/100 against overall redness \(redness)/100."
            : "Colour is even rather than patchy — reactivity reads \(reactivity)/100."
    }

    private static func pigmentRationale(_ prediction: SkinPrediction?, _ signs: [SkinSignScore]) -> String {
        guard let prediction, !prediction.abstained else {
            return "Marks and shadow were hard to separate in this frame."
        }
        let uneven = SkinSigns.severity(signs, .unevenTone)
        return prediction.index == 0
            ? "Discrete marks and lightness spread put unevenness at \(uneven)/100 — this skin holds a mark after it heals."
            : "Tone is even at \(uneven)/100: marks are unlikely to outlast what caused them."
    }

    private static func ageingRationale(_ prediction: SkinPrediction?, _ signs: [SkinSignScore]) -> String {
        guard let prediction, !prediction.abstained else {
            return "Line structure was ambiguous — a soft frame flattens it."
        }
        let forehead = SkinSigns.severity(signs, .foreheadLines)
        let crows = SkinSigns.severity(signs, .crowsFeet)
        return prediction.index == 0
            ? "Established lines: forehead \(forehead)/100, eye corners \(crows)/100, running the way real lines run."
            : "Little established line structure — forehead \(forehead)/100, eye corners \(crows)/100."
    }

    /// When one or more axes abstained, describe what is known and say plainly
    /// what is not.
    private static func partialDescription(primary: SkinPrimaryType, axes: [SkinAxisReading]) -> String {
        let unknown = axes.filter(\.abstained).map { $0.label.lowercased() }
        guard !unknown.isEmpty else { return primary.blurb }
        let list = unknown.count == 1
            ? unknown[0]
            : unknown.dropLast().joined(separator: ", ") + " and " + (unknown.last ?? "")
        let pronoun = unknown.count == 1 ? "it" : "them"
        return "\(primary.blurb) The reading could not settle \(list) from this photograph, so nothing below depends on \(pronoun)."
    }

    private static func unmeasured() -> SkinTypeResult {
        SkinTypeResult(
            primary: .normal,
            primaryConfidence: 0,
            primaryAbstained: true,
            code: "????",
            name: nil,
            description: "No reading.",
            axes: [],
            primaryProbabilities: []
        )
    }
}
