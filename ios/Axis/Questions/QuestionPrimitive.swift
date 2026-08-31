import Foundation

/// The measurement primitives the 84 answerable questions decompose into, and
/// which of them Axis actually has.
///
/// ## Why this file exists before the catalogue does
///
/// `brownfield/expansion/question_corpus.py` tags every question with the
/// primitives it needs — `P1`…`P14` — and eighty-four of the 172 pass the MVP
/// filter: detectable or marginal at the horizon asked about, scale-free or
/// self-normalisable, 2D, capturable in one or two casual frames by the person
/// alone or with a mirror, and short of a medical-device claim.
///
/// Passing that filter means the *question* is tractable. It says nothing about
/// whether *this app* can do it, and those are the two claims easiest to
/// conflate. A catalogue of eighty-four questions with no capability layer under
/// it is a list of eighty-four promises, and roughly half of them would be
/// false: `P12` — contemporaneous bilateral comparison — is needed by eighteen
/// of the eighty-four and is open item 3 in `brownfield/STATE.md`, not code.
///
/// So the primitive is the unit of honesty. Each one records what Axis has,
/// names the type that has it, and — where the implementation is narrower than
/// the primitive as the corpus defines it — says exactly how it is narrower.
/// `QuestionAnswerability` is then computed rather than asserted, and no
/// question can claim more than the weakest primitive under it.
///
/// ## The witness
///
/// `witness` names a Swift declaration under `ios/Axis/`.
/// `Tools/check-questions.sh` greps for it and fails if it is not there, which
/// is the same weak-but-sufficient claim `check-reachable-ui.sh` makes about
/// screens: it cannot prove the type does what the primitive says, but it can
/// prove the app is not citing a capability that does not exist. A primitive
/// that gets deleted or renamed out from under the catalogue currently produces
/// no signal at all; this is that signal.
enum QuestionPrimitive: String, CaseIterable, Identifiable, Sendable {
    case p1 = "P1"
    case p2 = "P2"
    case p3 = "P3"
    case p4 = "P4"
    case p5 = "P5"
    case p6 = "P6"
    case p7 = "P7"
    case p8 = "P8"
    case p9 = "P9"
    case p10 = "P10"
    case p11 = "P11"
    case p12 = "P12"
    case p13 = "P13"
    case p14 = "P14"

    var id: String { rawValue }

    /// The corpus's own name for the primitive, verbatim from `PRIM_NAMES`.
    ///
    /// Verbatim on purpose: this is the join back to the research, and a
    /// rephrasing here would make the two drift in a way no gate could see.
    var name: String {
        switch self {
        case .p1: return "ROI re-localisation (find the same patch again)"
        case .p2: return "Silhouette / contour extraction and shape descriptors"
        case .p3: return "Landmark set -> angles and ratios (scale-free morphometry)"
        case .p4: return "Regional colour statistics under illumination normalisation"
        case .p5: return "Blob / lesion detection and counting inside a registered ROI"
        case .p6: return "Area planimetry inside a registered ROI"
        case .p7: return "Texture / spatial-frequency statistics inside a registered ROI"
        case .p8: return "Density per unit area (hair, follicles, pores)"
        case .p9: return "Girth / circumference at a landmark-defined height"
        case .p10: return "Volume or 3D surface differencing"
        case .p11: return "Ordinal photonumeric grading onto a validated clinical scale"
        case .p12: return "Contemporaneous bilateral / split-body comparison"
        case .p13: return "Temporal change-detection statistic with a negative-control region"
        case .p14: return "Non-imaging modality (audio F0, video ROM, rPPG, user counts)"
        }
    }

    /// What the person is told this step does, in one clause and their words.
    ///
    /// The corpus name above is written for whoever is building the thing. This
    /// is written for whoever is deciding whether to trust it, which is a
    /// different reader with a different question.
    var plainName: String {
        switch self {
        case .p1: return "finding the same spot again in a later photo"
        case .p2: return "tracing your outline and measuring its shape"
        case .p3: return "measuring angles and ratios between facial landmarks"
        case .p4: return "measuring colour in one area, corrected for the light"
        case .p5: return "finding and counting marks inside one area"
        case .p6: return "measuring how much of an area something covers"
        case .p7: return "measuring how fine or coarse the surface looks"
        case .p8: return "counting how many there are per unit of area"
        case .p9: return "measuring a circumference at a fixed height"
        case .p10: return "measuring volume, or how a 3D surface has moved"
        case .p11: return "grading against a published clinical scale"
        case .p12: return "comparing your left against your right in one photo"
        case .p13: return "deciding whether a change is bigger than your own noise"
        case .p14: return "measuring something that is not a photograph"
        }
    }

    /// How much of this primitive Axis has today.
    enum Availability: String, Sendable {
        /// A shipped type does this, as the corpus defines it.
        case present
        /// A shipped type does a strictly narrower version. The narrowing is
        /// stated in `restriction` and is carried through to every question
        /// that depends on it.
        case restricted
        /// Nothing in the app does this. Questions needing it are not offered.
        case absent
    }

    var availability: Availability {
        switch self {
        case .p3, .p4, .p5, .p7, .p13: return .present
        case .p1, .p2, .p6, .p8, .p11: return .restricted
        case .p9, .p10, .p12, .p14: return .absent
        }
    }

    /// The Swift declaration that carries this primitive, checked to exist by
    /// `Tools/check-questions.sh`. `nil` only where nothing implements it.
    var witness: String? {
        switch self {
        case .p1: return "SkinRegions"
        case .p2: return "BodyAnalysisEngine"
        case .p3: return "SkinLandmarks"
        case .p4: return "SkinColor"
        case .p5: return "SkinMorphology"
        case .p6: return "SkinMorphology"
        case .p7: return "SkinTexture"
        case .p8: return "SkinTexture"
        case .p9: return nil
        case .p10: return nil
        case .p11: return "SkinSigns"
        case .p12: return nil
        case .p13: return "ChangeReport"
        case .p14: return nil
        }
    }

    /// Exactly how the implementation is narrower than the primitive.
    ///
    /// Non-`nil` for every `.restricted` primitive and `nil` otherwise, which
    /// `QuestionCatalogueTests` asserts in both directions. A restriction that
    /// goes unstated is worse than an absence: the question still gets offered,
    /// and the person has no way to know which half of it is being answered.
    var restriction: String? {
        switch self {
        case .p1:
            return "Axis re-finds named anatomical regions from facial "
                + "landmarks. It cannot re-find a patch you point at yourself, "
                + "so anything phrased as \"track this exact spot\" is out."
        case .p2:
            return "Body outlines yield two released 2D landmark ratios. Every "
                + "circumference the engine declares is withheld until an "
                + "extractor and route-specific validation exist."
        case .p6:
            return "Area is reported as a share of the region it sits in, never "
                + "in square centimetres, because nothing in a casual photo "
                + "establishes scale."
        case .p8:
            return "Density works for pores, which sit inside a landmark-defined "
                + "region. Hair and follicle density have no extractor."
        case .p11:
            return "Grading is onto Axis's own ordinal bands, not onto a "
                + "published photonumeric scale. The bands are internally "
                + "consistent; they are not the clinical instrument."
        case .p3, .p4, .p5, .p7, .p9, .p10, .p12, .p13, .p14:
            return nil
        }
    }

    /// Why an absent primitive is absent, and what would close it.
    ///
    /// Present so that the app's answer to "why not?" is a fact about this
    /// repository rather than a shrug. `P12` in particular is not a hard
    /// problem — it is open item 3 in `brownfield/STATE.md`, unblocked and not
    /// started — and saying so is more useful than "unsupported".
    var absenceReason: String? {
        switch self {
        case .p9:
            return "BodyAnalysisMetricID declares ten circumferences and "
                + "withholds all ten: there is no extractor, and a "
                + "circumference from a single casual photo has no validation "
                + "evidence behind it."
        case .p10:
            return "Volume differencing needs true depth across sessions. Axis "
                + "records whether a depth payload was present but does not "
                + "measure from it."
        case .p12:
            return "Comparing your left against your right inside one "
                + "photograph is built and does not report anything yet. Every "
                + "measurement it could compare — shape, colour, texture, area "
                + "— moves as much when the same photograph is taken slightly "
                + "differently as it does between two sides of a real face. A "
                + "deliberately reddened cheek is found and then vanishes when "
                + "the exposure is raised six percent, so an answer would be "
                + "arbitrary rather than merely uncertain."
        case .p14:
            return "Axis measures photographs. Audio, video range-of-motion and "
                + "pulse from video are all outside what it captures."
        case .p1, .p2, .p3, .p4, .p5, .p6, .p7, .p8, .p11, .p13:
            return nil
        }
    }
}
