import Foundation

/// One question from the corpus that survives the MVP filter, and what Axis is
/// allowed to say about it.
///
/// ## What "survives the MVP filter" means
///
/// `brownfield/expansion/question_corpus.py` classifies 172 questions people
/// actually ask about their own appearance and defines one predicate over them:
///
/// ```python
/// mvp = lambda d: (d["snr"] in ("D","M") and d["scale"] in ("SF","SN")
///                  and d["dim"]=="2D" and d["cap"]<=2
///                  and d["reach"] in ("S","M") and d["metric"] in ("E","O","C")
///                  and d["reg"]<2)
/// ```
///
/// Eighty-four rows pass. Read out, the predicate says: the effect is at least
/// marginal against measurement error at the horizon asked about; the metric is
/// scale-free or normalisable against something inside the body, so no ruler is
/// needed in frame; one or two casual 2D frames suffice; the person can take
/// them alone or with a mirror; some defensible metric exists; and answering it
/// is not a medical-device claim.
///
/// `RefusalCatalogue` is the other end of the same corpus — the twenty-six rows
/// carrying `snr = "U"`, which no camera answers. Between them they are the
/// product's actual claim about itself, and `Tools/check-questions.sh` asserts
/// they never overlap.
///
/// ## The filter is about the question, not about Axis
///
/// Nothing in that predicate mentions this app. A question can be perfectly
/// tractable and still be one Axis cannot do today, and the failure mode of
/// forgetting that is the one this codebase is arranged against: a list of
/// eighty-four questions presented as eighty-four answers.
///
/// So `answerability` is computed from `QuestionPrimitive.availability` over
/// the primitives the corpus says the question needs, and it is not settable.
/// A question is offered only as strongly as the weakest thing under it.
struct Question: Identifiable, Equatable, Sendable {

    /// The area of life the question comes from. All twenty corpus domains,
    /// including the three with no MVP-passing member, so that a row moving
    /// across the filter cannot land on a domain this app has never heard of.
    enum Domain: String, CaseIterable, Sendable {
        case aesthetics = "AES"
        case fitness = "FIT"
        case weight = "WGT"
        case skin = "SKN"
        case hair = "HAIR"
        case ageing = "AGE"
        case symmetry = "SYM"
        case swelling = "OED"
        case postSurgical = "PSX"
        case injury = "INJ"
        case posture = "POS"
        case chronic = "CHR"
        case genderAffirming = "GAC"
        case pregnancy = "PRG"
        case paediatric = "PED"
        case sleep = "SLP"
        case hydration = "HYD"
        case allergy = "ALG"
        case dental = "DEN"
        case pointed = "ARB"

        /// The heading a person sees. Written as the thing they are asking
        /// about, not as the clinical category it belongs to.
        var title: String {
            switch self {
            case .aesthetics: return "Face and features"
            case .fitness: return "Training"
            case .weight: return "Weight and shape"
            case .skin: return "Skin"
            case .hair: return "Hair"
            case .ageing: return "Ageing"
            case .symmetry: return "Symmetry"
            case .swelling: return "Swelling"
            case .postSurgical: return "After a procedure"
            case .injury: return "Injury and rehab"
            case .posture: return "Posture"
            case .chronic: return "Long-term conditions"
            case .genderAffirming: return "Gender-affirming care"
            case .pregnancy: return "Pregnancy and postpartum"
            case .paediatric: return "Children's growth"
            case .sleep: return "Sleep and fatigue"
            case .hydration: return "Hydration"
            case .allergy: return "Allergy and irritation"
            case .dental: return "Teeth and smile"
            case .pointed: return "Something you point at"
            }
        }
    }

    /// How far the effect sits above measurement error, from the corpus `snr`
    /// column restricted to its two answerable values.
    ///
    /// This is not confidence in an individual reading. It is a prior about the
    /// question itself: whether the thing being asked about moves further, over
    /// the horizon asked about, than the act of measuring it does.
    enum Evidence: String, Sendable {
        /// `snr = "D"`. The effect exceeds measurement error at this horizon.
        case detectable = "D"
        /// `snr = "M"`. The effect and the error are the same size. Real
        /// changes are visible only when they are large, and a null result
        /// means nothing.
        case marginal = "M"

        /// What Axis may claim for a question with this evidence.
        ///
        /// The two sentences differ in what they permit, not in how strongly
        /// they are hedged. A marginal question can support a direction over a
        /// full horizon and cannot support a magnitude at any horizon, and
        /// saying so is more useful than attaching a lower number to the same
        /// claim.
        var claim: String {
            switch self {
            case .detectable:
                return "Axis can say which way this moved and roughly how far, "
                    + "measured against how much your own readings wobble when "
                    + "nothing has changed."
            case .marginal:
                return "Axis can say which way this moved, over the full "
                    + "window and not before. It cannot put a size on it, and "
                    + "\"no change\" here means \"nothing large enough to see\", "
                    + "not \"nothing happened\"."
            }
        }
    }

    /// What kind of metric exists, from the corpus `metric` column restricted
    /// to its three answerable values.
    enum MetricBasis: String, Sendable {
        /// `E`. A validated metric exists in the literature.
        case validated = "E"
        /// `O`. Only an ordinal photonumeric or rater scale is defensible.
        case ordinal = "O"
        /// `C`. No metric exists; one has to be constructed, and it carries
        /// whatever validation its construction earns and no more.
        case constructed = "C"

        var summary: String {
            switch self {
            case .validated:
                return "measured a published way"
            case .ordinal:
                return "graded on a scale, not measured in units"
            case .constructed:
                return "measured a way Axis had to invent"
            }
        }
    }

    /// How the measurement escapes needing a ruler in frame, from `scale`.
    enum ScaleBasis: String, Sendable {
        /// `SF`. A ratio, angle, colour, count or fraction. Scale-free.
        case free = "SF"
        /// `SN`. Normalised against something inside the body that does not
        /// change — an internal biological ruler.
        case selfNormalised = "SN"

        var summary: String {
            switch self {
            case .free:
                return "a ratio or an angle, so distance from the camera "
                    + "does not change it"
            case .selfNormalised:
                return "measured against a fixed part of you, so distance from "
                    + "the camera does not change it"
            }
        }
    }

    /// Whether the person can take the photograph alone, from `reach`.
    enum Reach: String, Sendable {
        /// `S`. A phone at arm's length.
        case selfCapture = "S"
        /// `M`. Needs a mirror.
        case mirror = "M"

        var summary: String {
            switch self {
            case .selfCapture: return "You can take this one yourself."
            case .mirror: return "You will need a mirror for this one."
            }
        }
    }

    /// Where the question sits against a medical claim, from `reg`. The MVP
    /// filter already excludes `reg = 2`, so only these two occur.
    enum Regulatory: String, Sendable {
        /// `reg = 0`. Wellness.
        case wellness
        /// `reg = 1`. The phrasing decides. The same underlying measurement is
        /// a wellness observation or a diagnostic claim depending on the words
        /// around it, so these get a visible boundary rather than a silent one.
        case boundary
    }

    /// How much of the question Axis can do today, computed from the primitives
    /// it needs.
    enum Answerability: String, Sendable {
        /// Every primitive is present.
        case ready
        /// No primitive is missing, but at least one is narrower here than the
        /// corpus defines it. Part of the question is answerable and part is not.
        case limited
        /// At least one primitive is absent. Axis does not offer this.
        case blocked

        var label: String {
            switch self {
            case .ready: return "Axis can do this"
            case .limited: return "Partly"
            case .blocked: return "Not yet"
            }
        }
    }

    /// The corpus id, e.g. `F02`. The join back to the research.
    let id: String
    let domain: Domain
    /// The question in the words people actually use, verbatim from the corpus.
    let question: String
    /// What would actually be measured, verbatim from the corpus `target`.
    let target: String
    let evidence: Evidence
    let metricBasis: MetricBasis
    let scaleBasis: ScaleBasis
    let reach: Reach
    let regulatory: Regulatory
    /// The horizon the evidence class is judged at — "12 wk", "same day".
    let horizon: String
    /// Capture friction, 1 (one casual selfie) or 2. The MVP filter caps it.
    let captureFriction: Int
    /// `safe = 1` in the corpus: appearance-anxiety exposure.
    let appearanceRisk: Bool
    /// `safe = 2`: body-image, disordered-eating or paediatric-imaging risk.
    /// A superset relationship does not hold — these are distinct corpus
    /// values — so both flags are carried and `highRisk` implies nothing about
    /// `appearanceRisk`.
    let highRisk: Bool
    /// `clar = 1`: the question is ambiguous enough that guessing which reading
    /// was meant would answer a different question than the one asked.
    let needsClarification: Bool
    /// The primitives the corpus says this decomposes into.
    let primitives: [QuestionPrimitive]
    /// What part of a person the question is about.
    ///
    /// A second axis of availability, and the one that was missing. A
    /// primitive is only ever available *for some anatomy*: landmark geometry
    /// finds faces, so it cannot answer a question about a shoulder however
    /// present the primitive is. See `QuestionSite`.
    let site: QuestionSite
    /// The corpus's own note. Empty where it had none.
    let note: String

    // MARK: - Derived

    /// The weakest primitive under this question decides what it can claim.
    ///
    /// Computed, never stored. The whole point of the capability layer is that
    /// a question cannot be marked answerable by anyone editing this catalogue;
    /// it becomes answerable when the primitive under it does.
    var answerability: Answerability {
        let states = primitives.map(\.availability) + [site.availability]
        if states.contains(.absent) { return .blocked }
        if states.contains(.restricted) { return .limited }
        return .ready
    }

    /// Whether what stands in the way is the *subject* rather than the
    /// measurement.
    ///
    /// Worth separating on the screen: "Axis has no way to measure this" and
    /// "Axis cannot see the part of you this is about" send a person somewhere
    /// different, and the second is the more surprising of the two.
    var isBlockedBySite: Bool {
        site.availability == .absent
    }

    /// The primitives standing between this question and an answer.
    var missingPrimitives: [QuestionPrimitive] {
        primitives.filter { $0.availability == .absent }
    }

    /// Everything standing in the way, measurement and subject together, as
    /// sentences a person can read.
    var obstacles: [String] {
        var out = missingPrimitives.compactMap(\.absenceReason)
        if let reason = site.absenceReason { out.append(reason) }
        return out
    }

    /// Everything narrowed rather than absent.
    var narrowings: [String] {
        var out = restrictedPrimitives.compactMap(\.restriction)
        if let restriction = site.restriction, site.availability == .restricted {
            out.append(restriction)
        }
        return out
    }

    /// The primitives Axis has only a narrower version of.
    var restrictedPrimitives: [QuestionPrimitive] {
        primitives.filter { $0.availability == .restricted }
    }

    /// Whether this question needs a mirror or a second capture beyond the
    /// single casual frame the app already asks for.
    var needsExtraCapture: Bool {
        reach == .mirror || captureFriction > 1
    }

    /// The corpus phrasing, capitalised, with a question mark where it is
    /// actually a question.
    ///
    /// The punctuation is conditional because the corpus is not all questions.
    /// The `ARB` rows are instructions — *track this exact patch of my left
    /// forearm* — and putting a question mark on an imperative makes the
    /// catalogue read as though it were paraphrasing people rather than
    /// quoting them. The phrasings are the one part of this corpus that came
    /// from real users, and they are worth keeping intact.
    var prompt: String {
        guard let first = question.first else { return question }
        let opened = first.uppercased() + question.dropFirst()
        guard let word = question.split(separator: " ").first else { return opened }
        return Self.interrogatives.contains(String(word).lowercased()) ? opened + "?" : opened
    }

    /// Openers that make the rest of the line a question. Deliberately a short
    /// closed set: guessing wrong in the other direction — a question with no
    /// mark — is the cheaper mistake.
    ///
    /// `my`, `i` and `the` are here because three of the eighty-four bury the
    /// interrogative mid-sentence — *the scale hasn't moved but do I look
    /// different* — and they are questions. Matched case-insensitively for the
    /// one row that opens on a capital `I`.
    private static let interrogatives: Set<String> = [
        "is", "are", "am", "do", "does", "did", "has", "have", "was", "were",
        "will", "can", "should", "why", "how", "what", "which", "where",
        "when", "who", "my", "i", "the",
    ]
}
