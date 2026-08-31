import Foundation

/// The questions Axis will not answer, and what it offers instead.
///
/// ## Why this is a shipped feature and not a disclaimer
///
/// `brownfield/STATE.md`, current next actions, item 5:
///
/// > Refusal list for the ~15% undetectable set, phrased as redirect not
/// > rejection.
///
/// `brownfield/expansion/question_corpus.py` classifies 172 real questions
/// people ask about their own appearance. Twenty-six of them — 15.1% — carry
/// `snr = "U"`: the effect is smaller than the measurement error at the horizon
/// the person cares about, or there is no optical observable at all. Those are
/// not questions Axis answers badly. They are questions no camera answers, and
/// `brownfield/reports/CONSUMER_REFRAME.md` §2.1 is explicit about what
/// answering them anyway produces:
///
/// > Answering these produces confident noise that users will read as progress.
///
/// A confident wrong answer is the failure this whole product is arranged
/// against, so the refusal is a feature with a screen, not a line in a
/// disclaimer nobody reads.
///
/// ## Redirect, not rejection
///
/// Every entry carries a `redirect`. "We can't tell you that" is a dead end and
/// reads as the app being broken; it also leaves the person to go and find a
/// worse app that will happily answer. Each refusal names something real that
/// is adjacent to what they asked and that Axis or an ordinary bathroom scale
/// or a doctor can actually do.
///
/// The redirect for an entry with `appearanceRisk` never points at more
/// measurement. `Z07` — *just tell me if anything about me is changing* — and
/// `G01` — *am I ageing faster than my friends* — are answered by declining to
/// have the problem, not by offering a smaller version of it.
///
/// ## Provenance
///
/// Every entry names its corpus id. `Tools/check-refusals.sh` reads
/// `question_corpus.py` and fails if this catalogue and the `snr = "U"` set
/// have drifted apart in either direction, so a question that becomes
/// detectable — or a new one that does not — cannot silently diverge from the
/// research that justified the list.
struct Refusal: Identifiable, Equatable, Sendable {

    /// Why the question cannot be answered from a photograph.
    ///
    /// These are genuinely different failures and the wording has to differ:
    /// "the camera cannot see this at all" and "the change is real but smaller
    /// than our error" invite different next steps, and collapsing them into
    /// one polite refusal would make the honest cases sound like hedging.
    enum Ground: String, Sendable {
        /// No optical observable exists. The instrument that measures this is
        /// not a camera and never will be.
        case notOptical
        /// Real, but smaller than measurement error at the horizon asked about.
        case belowNoise
        /// What visibly changes is a state of the day, not the thing asked
        /// about. The reading would move; the answer would still be wrong.
        case confounded
        /// The referent is other people, and Axis only ever compares a person
        /// against their own history.
        case needsOtherPeople
        /// A preference, not a quantity. There is nothing to measure.
        case notAMeasurement
        /// Asking about everything at once guarantees a false positive.
        case unbounded

        /// The sentence shown to the person, in their terms.
        var summary: String {
            switch self {
            case .notOptical:
                return "A camera cannot see this one at all."
            case .belowNoise:
                return "The change is real, but it is smaller than the error in "
                    + "measuring it."
            case .confounded:
                return "What moves in the photo is the day, not the thing you "
                    + "asked about."
            case .needsOtherPeople:
                return "Answering this needs other people, and Axis only "
                    + "compares you against you."
            case .notAMeasurement:
                return "This is a preference, not a measurement."
            case .unbounded:
                return "Asked of everything at once, this always finds "
                    + "something — whether or not anything happened."
            }
        }
    }

    /// The corpus id, e.g. `A04`. The join back to the research.
    let id: String
    /// The question in the words people actually use.
    let question: String
    let ground: Ground
    /// The specific evidence, in one sentence. Not a citation — the reason.
    let because: String
    /// Something real and adjacent, that someone can actually do.
    let redirect: String
    /// Whether this question carries appearance-anxiety or body-image risk
    /// (`safe = 2` in the corpus). Redirects for these never offer a smaller
    /// version of the same measurement.
    let appearanceRisk: Bool
    /// Whether answering it would be a medical claim (`reg = 2`).
    let medical: Bool

    init(
        id: String,
        question: String,
        ground: Ground,
        because: String,
        redirect: String,
        appearanceRisk: Bool = false,
        medical: Bool = false
    ) {
        self.id = id
        self.question = question
        self.ground = ground
        self.because = because
        self.redirect = redirect
        self.appearanceRisk = appearanceRisk
        self.medical = medical
    }
}
