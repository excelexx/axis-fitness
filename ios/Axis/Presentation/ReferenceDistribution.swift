import Foundation

/// Where a person sits against a reference — and what reference that could
/// honestly be.
///
/// ## The output STATE.md asks for, and the trap in it
///
/// `STATE.md` next action 4: *"Widen to the 84 MVP-filter questions with bucket
/// + direction + percentile outputs."* Buckets and directions are handled by
/// `MeasurementPlan.Output`. This file is the percentile, and it is the one of
/// the three that can be quietly dishonest.
///
/// The temptation is obvious: compare a person against other users of the app.
/// It is free, it is available, and it is wrong. Users of a skin-tracking app
/// are not a sample of people — they are a sample of people who downloaded a
/// skin-tracking app, which selects hard on exactly the thing being measured.
/// A percentile against that population tells someone how they compare to
/// people worried about the same thing, while reading as how they compare to
/// people.
///
/// So `Reference` carries what it is a distribution *of*, and
/// `isSelfSelected` is a field rather than a footnote. A screen showing a
/// percentile from a self-selected reference must say so.
///
/// ## What references actually exist
///
/// Almost none. That is the honest finding, and `Reference.available` is nearly
/// empty on purpose: the corpus catalogued no population distributions for any
/// of its measurands, and inventing one would be worse than showing nothing.
/// What *is* available is a person's own history, which is a legitimate and
/// often more useful reference — "higher than it usually is for you" answers
/// the question people are actually asking.
enum ReferenceDistribution {

    /// A distribution to compare against.
    struct Reference: Sendable, Equatable {
        /// What population this describes.
        let label: String
        /// Sorted values.
        let values: [Double]
        let unit: MeasurandUnit
        /// Whether the population selects on the thing being measured.
        ///
        /// True for anything drawn from app users. A percentile against a
        /// self-selected reference is a real number about the wrong population,
        /// and the distinction cannot be recovered downstream.
        let isSelfSelected: Bool
        /// Where it came from.
        let source: String

        init(
            label: String,
            values: [Double],
            unit: MeasurandUnit,
            isSelfSelected: Bool,
            source: String
        ) {
            self.label = label
            self.values = values.sorted()
            self.unit = unit
            self.isSelfSelected = isSelfSelected
            self.source = source
        }

        /// Fewest values before a percentile means anything.
        ///
        /// Twenty. Below that the percentile granularity is coarser than the
        /// claim — with ten values, every answer is a multiple of ten percent
        /// and "you are in the 70th percentile" is one observation wide.
        static let minimumSize = 20

        var isUsable: Bool { values.count >= Reference.minimumSize }
    }

    /// A person's own history as the reference.
    ///
    /// Often the *better* answer, and always an honest one: it selects on
    /// nothing, because it is one person. "Higher than it usually is for you"
    /// is what people are asking when they ask how they compare.
    static func personalReference(
        _ observations: [Observation],
        unit: MeasurandUnit
    ) -> Reference? {
        let values = observations
            .filter { $0.quantity.unit == unit }
            .map(\.quantity.value)
        guard values.count >= Reference.minimumSize else { return nil }
        return Reference(
            label: "your own readings",
            values: values,
            unit: unit,
            isSelfSelected: false,
            source: "your last \(values.count) readings")
    }

    /// Population references this build has.
    ///
    /// Empty, and that is the finding rather than an omission. The brownfield
    /// corpus catalogued no population distribution for any measurand in this
    /// product, and a fabricated one would be worse than none — it would be
    /// indistinguishable from a real one on screen.
    static let available: [Reference] = []

    enum Verdict: Sendable, Equatable {
        /// Where the value falls, 0...1.
        case percentile(Double, reference: String, selfSelected: Bool)
        /// The reference is too small to say.
        case referenceTooSmall(have: Int, need: Int)
        /// There is no reference at all.
        case noReference
        /// The value and the reference are in different units.
        case incommensurable

        /// Plain language. Deliberately coarse: a percentile to the unit is a
        /// precision claim the underlying sample rarely supports.
        var sentence: String? {
            switch self {
            case .percentile(let p, let reference, let selfSelected):
                let band: String
                switch p {
                case ..<0.10:  band = "lower than almost all"
                case ..<0.30:  band = "lower than most"
                case ..<0.70:  band = "about the same as most"
                case ..<0.90:  band = "higher than most"
                default:       band = "higher than almost all"
                }
                let caveat = selfSelected
                    ? " (compared with other Axis users, who are not a "
                        + "cross-section of people)"
                    : ""
                return "This is \(band) of \(reference)\(caveat)."
            case .referenceTooSmall, .noReference, .incommensurable:
                // Nothing is shown. A percentile that cannot be computed is not
                // a zero and not a midpoint, and saying "we do not have enough
                // to compare" on a results screen is noise.
                return nil
            }
        }
    }

    /// Where a value falls in a reference.
    static func percentile(
        of quantity: Quantity,
        in reference: Reference?
    ) -> Verdict {
        guard let reference else { return .noReference }
        guard reference.unit == quantity.unit else { return .incommensurable }
        guard reference.isUsable else {
            return .referenceTooSmall(
                have: reference.values.count, need: Reference.minimumSize)
        }

        // Fraction strictly below, plus half the ties — the mid-rank
        // definition, which is the one that puts the median at 0.5 rather than
        // somewhere above it when values repeat.
        var below = 0
        var equal = 0
        for value in reference.values {
            if value < quantity.value { below += 1 }
            else if value == quantity.value { equal += 1 }
        }
        let p = (Double(below) + Double(equal) / 2) / Double(reference.values.count)

        return .percentile(
            min(1, max(0, p)),
            reference: reference.label,
            selfSelected: reference.isSelfSelected)
    }

    /// Bucket a value into named bands.
    ///
    /// The `bucket` half of "bucket + direction + percentile". Bands are given
    /// as upper bounds so the caller states them explicitly rather than the
    /// arithmetic implying them, and the last label catches everything above.
    static func bucket(
        _ value: Double,
        bounds: [Double],
        labels: [String]
    ) -> String? {
        guard labels.count == bounds.count + 1, !labels.isEmpty else { return nil }
        for (index, bound) in bounds.enumerated() where value < bound {
            return labels[index]
        }
        return labels[labels.count - 1]
    }

    /// The five-point photonumeric bands the ordinal-only questions use.
    static let photonumericLabels = ["none", "slight", "mild", "moderate", "marked"]

    static func photonumericBucket(_ grade: Double) -> String? {
        bucket(grade, bounds: [0.5, 1.5, 2.5, 3.5], labels: photonumericLabels)
    }
}
