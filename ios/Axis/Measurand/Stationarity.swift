import Foundation

/// How a target behaves over time — and therefore how, or whether, it can be
/// found again.
///
/// ## Why this is a first-class axis
///
/// From `brownfield/expansion/QUESTION_SPACE_STRESS_TEST.md` §2, introducing it:
///
/// > **New axis. Registration strategy is fully determined by this and nothing
/// > else.** A mole is re-findable; a hive is not; hair density has no
/// > individual identity.
///
/// And from `MISSING_CATEGORIES_AND_SATURATION.md`, which ranks adding it to
/// the schema as the single highest-leverage change available:
///
/// > registration strategy is *fully determined* by a target's stationarity
/// > class and nothing else
///
/// That is a strong claim and it is the reason this is an enum rather than a
/// comment. The product has one registration problem — *is this the same
/// physical thing I measured last time?* — and six different correct answers to
/// it, and picking the wrong one does not fail loudly. Trying to match an
/// individual hair follicle across two captures produces a match. It is just
/// not the same follicle.
///
/// ## The classes
///
/// Six, from the corpus. The distribution across its 172 questions is recorded
/// on each case, because it says where the engineering effort actually goes:
/// GLB and PER together are 69% of demand, and MIG — the hardest — is 2%.
enum Stationarity: String, Codable, Sendable, CaseIterable, Equatable {

    /// **PER — persistent.** A specific physical feature that stays put.
    ///
    /// A mole, a scar, a tattoo, a specific pore. It has individual identity:
    /// the thing measured in March is the *same thing* measured in June, and
    /// asking whether it changed is a well-posed question.
    ///
    /// 47 of 172 corpus questions.
    case persistent = "PER"

    /// **REC — recurrent at site.** Lesions that come back in the same place.
    ///
    /// Acne at a particular spot, a cold sore. The *site* persists; the lesion
    /// does not. Measuring "has this spot got better" is well-posed only if the
    /// question is about the site's history rather than about one lesion, and
    /// conflating them produces a change every time a lesion resolves.
    ///
    /// 6 of 172.
    case recurrentAtSite = "REC"

    /// **MIG — migratory.** Appears in different places each time.
    ///
    /// Hives, transient rashes. There is no "same lesion" to find. Any
    /// individual-feature matching here is a category error, and the only
    /// well-posed questions are distributional — how many, over how much area.
    ///
    /// 3 of 172, and the hardest. Worth knowing that the product's demand for
    /// it is almost nil before building anything for it.
    case migratory = "MIG"

    /// **DIS — distributional.** The population has no individual identity.
    ///
    /// Hair density, pore count, freckle coverage. There is no "this follicle";
    /// there is a count per unit area. Registration is to a *region*, never to
    /// a feature, and a metric that tracks individuals is meaningless however
    /// well it is implemented.
    ///
    /// 14 of 172, and it is the whole hair-loss market.
    case distributional = "DIS"

    /// **GLB — global shape.** A contour or region of the whole body part.
    ///
    /// Jawline, silhouette, calf girth, abdominal relief. There is no feature to
    /// find — the target is the shape itself — so registration is pose and
    /// framing rather than landmark matching.
    ///
    /// 71 of 172, the largest class by some way. This is what most people are
    /// actually asking about.
    case globalShape = "GLB"

    /// **EPH — ephemeral.** Changes faster than the measurement interval.
    ///
    /// Sebum (diurnal), vascularity (minutes), post-exercise pump, morning
    /// oedema. The target is real and measurable; it is simply not the same an
    /// hour later, so a single capture measures the hour rather than the person.
    ///
    /// 31 of 172, and the most common reason a plausible question is
    /// unanswerable. Handling this well is mostly refusing gracefully.
    case ephemeral = "EPH"

    // MARK: - What each one implies

    /// How to find this target again in a later capture.
    ///
    /// The claim the corpus makes is that this mapping is total — that nothing
    /// *except* stationarity is needed to choose. Written as a switch so that
    /// claim is testable rather than aspirational.
    var registration: RegistrationStrategy {
        switch self {
        case .persistent:       return .featureMatch
        case .recurrentAtSite:  return .siteMatch
        case .migratory:        return .none
        case .distributional:   return .regionMatch
        case .globalShape:      return .poseNormalise
        case .ephemeral:        return .stateGated
        }
    }

    enum RegistrationStrategy: String, Codable, Sendable, Equatable {
        /// Match the individual feature between captures. Only valid for PER.
        case featureMatch
        /// Match the anatomical site, not the lesion occupying it.
        case siteMatch
        /// Match a region and compare distributions inside it.
        case regionMatch
        /// Normalise pose and framing; there is no feature to match.
        case poseNormalise
        /// The state must be controlled before the measurement means anything.
        case stateGated
        /// No registration is possible. Only distributional questions are
        /// well-posed, and only within one capture.
        case none

        var explanation: String {
            switch self {
            case .featureMatch:
                return "The same physical feature is found again in each capture."
            case .siteMatch:
                return "The same area is found again; what is in it may differ."
            case .regionMatch:
                return "A region is matched and its overall makeup compared."
            case .poseNormalise:
                return "There is no single feature to find, so pose and framing "
                    + "are matched instead."
            case .stateGated:
                return "This changes within a day, so captures are only "
                    + "comparable under matched conditions."
            case .none:
                return "This appears somewhere different each time, so there is "
                    + "nothing to find again."
            }
        }
    }

    /// Whether asking "did *this one* change?" is a well-posed question.
    ///
    /// False for MIG and DIS, and that is not a limitation of the
    /// implementation — there is no individual to ask about. A product that
    /// answers anyway is answering a different question than the one asked.
    var supportsIndividualIdentity: Bool {
        switch self {
        case .persistent, .recurrentAtSite: return true
        case .migratory, .distributional, .globalShape, .ephemeral: return false
        }
    }

    /// Whether a comparison across days is meaningful at all.
    ///
    /// False for EPH: the target genuinely differs between two captures because
    /// of the hour, not the person. Answering anyway is how a product reports
    /// that someone's forehead got oilier when they photographed it after lunch
    /// instead of before breakfast.
    var supportsLongitudinalComparison: Bool {
        self != .ephemeral
    }

    /// The shortest interval over which a change could be real.
    ///
    /// Nil where no interval helps. For EPH the answer is *not longer* — a
    /// year of daily sebum readings is a year of readings of the time of day —
    /// so it returns nil rather than a large number, which would imply patience
    /// is the fix.
    var minimumMeaningfulInterval: TimeInterval? {
        switch self {
        case .persistent:       return 14 * 86_400
        case .recurrentAtSite:  return 28 * 86_400
        case .distributional:   return 56 * 86_400
        case .globalShape:      return 28 * 86_400
        case .migratory:        return nil
        case .ephemeral:        return nil
        }
    }

    var label: String {
        switch self {
        case .persistent:       return "a fixed feature"
        case .recurrentAtSite:  return "a spot that recurs"
        case .migratory:        return "something that moves"
        case .distributional:   return "an overall amount"
        case .globalShape:      return "an overall shape"
        case .ephemeral:        return "something that changes hourly"
        }
    }

    /// Plain-language explanation shown when a question is refused or narrowed
    /// because of its stationarity class.
    var userExplanation: String {
        switch self {
        case .persistent:
            return "This is a specific spot that stays in one place, so it can "
                + "be found and re-measured."
        case .recurrentAtSite:
            return "Spots come and go here. Axis can track the area over time, "
                + "but not one individual blemish."
        case .migratory:
            return "This shows up somewhere different every time, so there is "
                + "no single thing to follow."
        case .distributional:
            return "There is no individual one of these to track — only how "
                + "many there are across an area."
        case .globalShape:
            return "This is an overall shape rather than one spot, so what "
                + "matters is standing the same way each time."
        case .ephemeral:
            return "This changes over hours, so two photos taken at different "
                + "times of day are not comparable."
        }
    }
}
