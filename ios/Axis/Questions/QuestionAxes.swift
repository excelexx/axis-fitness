import Foundation

/// The classification a question is scored on before the product decides
/// whether to answer it.
///
/// ## Where this comes from
///
/// `brownfield/expansion/QUESTION_SPACE_STRESS_TEST.md` §2 — a schema designed
/// for the question axis, whose fields are stated to be "the ones that actually
/// discriminate". Its 172-question corpus is encoded in `QuestionCorpus.swift`
/// with these values.
///
/// The dossier's own summary of what each axis is for is reproduced on each
/// type, because a classification whose purpose is not written down becomes a
/// set of tags nobody consults.
///
/// ## The one that decides everything
///
/// `SignalToNoise`. From the dossier: *"The only field that determines whether
/// the product should answer."* Everything else shapes **how** to answer;
/// `snr == .undetectable` is the 26 questions out of 172 where the honest
/// product says no. `Refusal` is what it says instead.
enum QuestionAxes {

    /// Whether the thing asked about is visible to a camera at all.
    enum Visibility: String, Codable, Sendable, CaseIterable {
        /// Externally visible.
        case visible = "Y"
        /// Only reachable through a proxy — lean mass from a silhouette.
        case proxyOnly = "P"
        /// Not visible. Imaging is categorically the wrong instrument:
        /// transepidermal water loss, skin elasticity, inter-recti distance.
        case notVisible = "N"
    }

    /// Whether a defensible metric exists, or must be invented, or cannot.
    ///
    /// Separates "pick a metric" from "invent a metric" from "refuse".
    enum MetricAvailability: String, Codable, Sendable, CaseIterable {
        /// A validated metric exists.
        case established = "E"
        /// Only an ordinal photonumeric scale is defensible.
        ///
        /// 20 of 172. These are the questions where a number to one decimal
        /// place would be a fabrication and a 5-point clinical grade is the
        /// truthful answer — which is why `MeasurandUnit.ordinal` refuses arithmetic.
        case ordinalOnly = "O"
        /// A metric must be constructed. 72 of 172, the largest class.
        case constructed = "C"
        /// No metric is possible. 12 of 172.
        case none = "X"
    }

    /// Whether the measurement needs true physical scale.
    ///
    /// The dossier calls this "the MVP-defining axis", and the distribution is
    /// the reason the metric-scale problem was deprioritised: 114 of 172
    /// questions are scale-free and only **4** need true metric scale.
    enum ScaleRequirement: String, Codable, Sendable, CaseIterable {
        /// Scale-free — a ratio or an angle.
        case scaleFree = "SF"
        /// Self-normalisable against an internal biological ruler.
        case selfNormalisable = "SN"
        /// Needs true metric scale.
        case metricScale = "MS"
    }

    /// What the measurement needs from the image.
    enum Dimensionality: String, Codable, Sendable, CaseIterable {
        case flat = "2D"
        /// Needs relief and shading, but not a mesh.
        ///
        /// The dossier calls this "a real and under-recognised middle tier —
        /// wrinkles, scar depth, pore relief, plaque scaling", and it is where
        /// this product's existing skin work already lives.
        case relief = "2.5D"
        case volumetric = "3D"

        /// Not an image at all.
        ///
        /// One question in the corpus, and it is the most interesting entry in
        /// it: *"is my voice dropping"* is detectable, cheap, precise, and
        /// entirely outside the imaging stack — speaking F0 falls about 33 Hz
        /// over three months on testosterone. A camera-shaped product will
        /// never think of it, which is the argument for keeping the axis honest
        /// rather than dropping the row that does not fit.
        case nonImaging = "audio"
    }

    /// Whether the product should answer at all.
    ///
    /// *The* axis. From the dossier: "The only field that determines whether
    /// the product should answer."
    enum SignalToNoise: String, Codable, Sendable, CaseIterable {
        /// The effect is larger than the noise at the stated horizon.
        case detectable = "D"
        /// Comparable to the noise. Answerable with caveats and a long horizon.
        case marginal = "M"
        /// Smaller than the noise. **The product must not answer.**
        ///
        /// 26 of 172. Answering these is not a stretch or a best effort — it is
        /// reporting a measurement that does not exist, and every one of them
        /// will read as a real trend to the person who sees it.
        case undetectable = "U"
    }

    /// Regulatory exposure.
    enum RegulatoryClass: Int, Codable, Sendable, CaseIterable {
        /// Wellness.
        case wellness = 0
        /// Boundary — the phrasing decides.
        ///
        /// "is my chest getting fuller" is wellness; "do I have gynecomastia"
        /// is not, and the underlying measurement is identical. This is why the
        /// class is on the question rather than on the measurand.
        case boundary = 1
        /// Medical device territory.
        case medicalDevice = 2
    }

    /// Psychological risk of asking, and of answering.
    ///
    /// The dossier flags this as a "**New axis, absent from every capability
    /// taxonomy**", which is worth sitting with: an entire technical survey of
    /// this product space had no field for whether answering a question harms
    /// the person who asked it.
    enum SafetyClass: Int, Codable, Sendable, CaseIterable {
        case none = 0
        /// Appearance-anxiety exposure.
        case appearanceAnxiety = 1
        /// High risk — body dysmorphia, eating disorder, paediatric imaging.
        ///
        /// 21 of 172. For these the right answer is often not a better
        /// measurement.
        case highRisk = 2
    }

    /// Where the question came from, so the demand estimate can be discounted.
    ///
    /// `STATE.md` is blunt that this matters: "The demand estimates are weak.
    /// The question corpus is 164/172 invented rather than sampled from real
    /// users, and the red team flagged the derived fractions accordingly."
    ///
    /// Carried per question so that anyone weighting a roadmap by this corpus
    /// inherits the caveat rather than the number.
    enum Provenance: String, Codable, Sendable, CaseIterable {
        /// Written by the survey agent from domain knowledge. The large
        /// majority, and the reason the fractions here are weak evidence.
        case idiom
        /// Observed phrasing from a public forum.
        case forum
        /// Observed phrasing on Reddit.
        case reddit
        /// Sampled from a real user of this product. Almost none.
        case observed

        var isObserved: Bool { self == .observed }
    }
}
