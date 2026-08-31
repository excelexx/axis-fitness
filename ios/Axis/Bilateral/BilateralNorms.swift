import Foundation

/// The reference values a bilateral finding is judged against, and where each
/// one comes from.
///
/// ## Why a difference is not a finding
///
/// Nobody is symmetric. Measure any paired structure precisely enough and the
/// two sides differ, so "the two sides differ" is true of every person and every
/// measurement and carries no information at all. A bilateral comparison only
/// says something when the difference is put against a number that means
/// *enough to matter*, and there are three such numbers, which answer three
/// different questions:
///
///  1. **Could the capture have manufactured it?** `BilateralPose` and
///     `BilateralIllumination` answer this, per frame.
///  2. **Would anyone notice?** The perceptual threshold. This is the one that
///     stops Axis reporting a 0.4 mm eyelid difference as an asymmetry, which
///     is real, measurable, and invisible to every human who will ever look at
///     that face.
///  3. **Is it bigger than the measurement's own wobble?** Test-retest
///     repeatability. Axis does not have this for bilateral measurements and
///     the entries below say so.
///
/// ## Provenance, per `brownfield/README.md`
///
/// Every value carries where it came from, and the only accepted sources are
/// rows of `brownfield/expansion/question_corpus.py` that state the number
/// themselves. Nothing here is a remembered figure. Where a reference is
/// genuinely needed and does not exist, the entry is `.notMeasured` and the
/// code paths that would have used it withhold instead — the same arrangement
/// `ENSEMBLE_ADJUDICATION.md` uses for the disagreement rate.
enum BilateralNorms {

    /// How much a reference value can be relied on.
    enum Standing: String, Sendable {
        /// Stated in a corpus row, which names its own basis.
        case fromCorpus
        /// Arithmetic on a `fromCorpus` value — a unit conversion, not new
        /// evidence. Carries exactly the standing of what it was derived from.
        case derived
        /// Needed, and absent. Nothing may be reported that depends on it.
        case notMeasured
        /// Measured here, and known to understate the quantity it bounds.
        ///
        /// Distinct from `.fromCorpus` because it is this repository's own
        /// number rather than published evidence, and distinct from
        /// `.notMeasured` because it is real. It may be used to *refuse* a
        /// finding and never to support one: a difference below a lower bound
        /// on the noise is certainly not resolvable, while a difference above
        /// it is merely not ruled out.
        case measuredLowerBound
    }

    struct Reference: Equatable, Sendable {
        let name: String
        /// `nil` when `standing` is `.notMeasured`, and the two are kept
        /// consistent by `BilateralTests`. An absent number must not be able to
        /// arrive as a zero, which would read as "no threshold to clear".
        let value: Double?
        let unit: String
        let standing: Standing
        /// The corpus id, or a sentence saying what would establish it.
        let source: String

        var isUsable: Bool { value != nil && standing != .notMeasured }
    }

    /// Mean adult interocular distance, the unit every face-local measurement
    /// is in.
    ///
    /// Used only to convert the millimetre thresholds below into the frame's
    /// units. It is a population mean standing in for an individual, so a
    /// person with unusually close-set or wide-set eyes has their thresholds
    /// scaled wrongly by the ratio. That error is bounded — adult interocular
    /// distance varies by roughly ±10% — and it is the reason the perceptual
    /// threshold is applied as a band rather than as a line.
    static let interocularMillimetres = 63.0
    static let interocularSpreadFraction = 0.10

    /// The smallest facial asymmetry an ordinary person notices.
    ///
    /// From `Y01` and `A11` in the corpus, both of which give the same pair of
    /// figures. The lay threshold is used for anything reported to the person
    /// about their own appearance: the question being asked is "would this be
    /// visible", and the clinician figure answers a different question.
    static let perceptibleAsymmetryLay = Reference(
        name: "Perceptible facial asymmetry, lay observer",
        value: 3.4,
        unit: "mm",
        standing: .fromCorpus,
        source: "question_corpus.py Y01 / A11 — \"Perceptual threshold ~3.4 mm "
            + "lay / 2.5 mm clinician\"")

    static let perceptibleAsymmetryClinician = Reference(
        name: "Perceptible facial asymmetry, clinician",
        value: 2.5,
        unit: "mm",
        standing: .fromCorpus,
        source: "question_corpus.py Y01 / A11")

    /// Agreement for a single eyelid measurement taken from a phone.
    ///
    /// From `X07`. The limits of agreement are the useful half: a measurement
    /// whose 95% limits are ±0.5 mm cannot resolve a 0.3 mm difference between
    /// two sides however good its ICC looks, and the ICC is the number people
    /// quote.
    static let eyelidLimitsOfAgreement = Reference(
        name: "Eyelid margin-to-reflex distance, phone camera, 95% limits",
        value: 0.5,
        unit: "mm",
        standing: .fromCorpus,
        source: "question_corpus.py X07 — \"MRD1 from iPhone: ICC 0.968, LoA "
            + "+/-0.5 mm\"")

    /// Rater agreement for photonumeric photodamage grading.
    ///
    /// From `G04`. Bounds what an ordinal photodamage comparison can claim:
    /// kappa in that range means two trained raters disagree on a meaningful
    /// share of faces, so a one-grade difference between two sides is inside
    /// what two people would disagree about.
    static let photodamageGradingKappa = Reference(
        name: "Photonumeric photodamage scale, inter-rater kappa",
        value: 0.80,
        unit: "kappa",
        standing: .fromCorpus,
        source: "question_corpus.py G04 — \"photonumeric photodamage scales "
            + "reach kappa 0.77-0.83\"")

    /// Re-measurement drift of a bilateral erythema difference — a **lower
    /// bound** on test-retest noise.
    ///
    /// ## How it was obtained, and what it is not
    ///
    /// This was `.notMeasured` until `Tools/VerifyAgainstPhotographs.swift`
    /// produced a way to measure part of it without waiting for the app to be
    /// in people's hands.
    ///
    /// Mirroring a photograph mirrors the subject, the lighting and the lens
    /// together. Vision then re-detects the face on the flipped buffer and
    /// places its landmarks independently, the region masks are rebuilt from
    /// those landmarks, and every regional statistic is recomputed over a
    /// different set of pixels. Measured over the six paired erythema readings
    /// available in a nine-face sample, the spread between a measurement and
    /// its mirror was **median 0.021, p90 0.040** as a fraction.
    ///
    /// **It is a lower bound, and a loose one.** It contains landmark
    /// placement and resampling. It excludes everything a person does between
    /// two photographs — moving, breathing, changing expression, standing
    /// somewhere else in the room — which is most of what real test-retest
    /// noise is. A true figure will be larger, possibly by a lot.
    ///
    /// So it is used the one way a lower bound safely can: as a floor that is
    /// certainly not too *large*. `BilateralControl.irreducibleFloor` is set
    /// from the p90 here. It must not be used to claim a difference is real
    /// because it exceeds this, only to refuse one that does not.
    ///
    /// The real figure still needs prompted duplicate captures through
    /// `Repeatability/NoiseHarvest`, and the prompted-rescan rule in
    /// `brownfield/STATE.md` applies unchanged: a pair only counts if the app
    /// asked for it.
    ///
    /// PROVENANCE: `[measured]` — nine photographs, six paired readings, this
    /// repository, `make photos`. Small, and reproducible.
    static let bilateralTestRetest = Reference(
        name: "Axis bilateral erythema difference, re-measurement drift (p90)",
        value: 0.040,
        unit: "fraction",
        standing: .measuredLowerBound,
        source: "Tools/VerifyAgainstPhotographs.swift, mirror re-measurement "
            + "over 9 faces / 6 paired readings: median 0.021, p90 0.040. A "
            + "lower bound — pose and expression are held fixed.")

    /// The same drift for the melanin channel, which is why pigment is not
    /// compared.
    ///
    /// **Median 0.102, p90 0.177** — five times the erythema figure, over the
    /// same photographs and the same masks. Of the four pigment differences
    /// large enough to be called findings under the old floor, three were 0.125
    /// to 0.209: at or below the channel's own re-measurement noise.
    ///
    /// The mechanism is straightforward. `SkinColor.erythemaIndex` is a ratio
    /// between channels, so a change in overall illumination largely cancels;
    /// `melaninIndex` is closer to an absolute reflectance and does not
    /// cancel. Re-detecting the landmarks moves the mask onto slightly
    /// differently-lit skin, and melanin follows.
    static let bilateralPigmentDrift = Reference(
        name: "Axis bilateral melanin difference, re-measurement drift (p90)",
        value: 0.177,
        unit: "fraction",
        standing: .measuredLowerBound,
        source: "Tools/VerifyAgainstPhotographs.swift, same run: median 0.102, "
            + "p90 0.177. Comparable to the differences it would report.")

    static let all: [Reference] = [
        perceptibleAsymmetryLay,
        perceptibleAsymmetryClinician,
        eyelidLimitsOfAgreement,
        photodamageGradingKappa,
        bilateralTestRetest,
        bilateralPigmentDrift,
    ]

    /// The lay perceptual threshold in interocular units, as a band.
    ///
    /// A band rather than a value because the conversion divides by a
    /// population mean interocular distance that is not this person's. The
    /// wider end is used wherever a single number is required, so that the
    /// spread costs sensitivity rather than buying false findings.
    static var perceptibleBandInInterocularUnits: (low: Double, high: Double) {
        guard let millimetres = perceptibleAsymmetryLay.value else { return (0, 0) }
        let low = millimetres / (interocularMillimetres * (1 + interocularSpreadFraction))
        let high = millimetres / (interocularMillimetres * (1 - interocularSpreadFraction))
        return (low, high)
    }

    /// The threshold a finding has to clear to be called visible.
    static var perceptibleInInterocularUnits: Double {
        perceptibleBandInInterocularUnits.high
    }
}
