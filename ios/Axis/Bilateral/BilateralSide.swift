import CoreGraphics
import Foundation

/// Which side of the midline a measurement was taken on.
///
/// ## Why this is not called left and right
///
/// A bilateral comparison exists to say "this side differs from that one", and
/// the moment it names a side it is making an anatomical claim. Axis cannot
/// currently support that claim.
///
/// The face-local frame in `SkinFrame` puts its origin at the pupil midpoint
/// and runs its `u` axis from `leftPupil` toward `rightPupil`, so `u > 0` is
/// unambiguously "the side the frame calls right". What that corresponds to on
/// the actual person depends on whether Vision's `VNFaceLandmarks2D.leftEye`
/// names the subject's left eye or the left of the image, and this repository
/// does not currently settle it: `SkinLandmarks.geometry(in:points:)` clamps the
/// roll denominator with `max(1, rightPupil.x - leftPupil.x)`, which is only
/// safe under the image-side reading, while Apple documents the landmarks
/// anatomically.
///
/// Getting that backwards would mean telling someone their left cheek is
/// inflamed when it is their right. That is a confident wrong answer about
/// their body, which is the one failure this product is arranged against, so
/// the module works in frame terms and never infers the anatomical side.
///
/// ## What is done instead
///
/// Two things, and between them they cover all eighteen questions:
///
///  - Most bilateral questions do not need a side at all. *Is my face
///    asymmetric*, *are my nostrils uneven*, *are my implants dropping evenly*
///    ask whether a difference exists, not which way it points. Those are
///    answered with `BilateralComparison` alone.
///  - The rest — *is my redness worse on my driving side*, *are my lashes
///    longer on the eye I treat* — are questions where the person already knows
///    which side they mean. They mark it, through `BilateralSubject`, and the
///    app carries their label rather than deriving one.
///
/// When the handedness is settled, `BilateralSubject.anatomical` becomes
/// derivable and this hedge can be deleted. Until then it is the honest
/// arrangement, and it is also the better product: a person pointing at the
/// side that itches is more reliable than any inference from a landmark.
enum BilateralSide: String, CaseIterable, Identifiable, Codable, Sendable {
    /// The half of the frame at `u < 0`, on the `leftPupil` side.
    case negativeU
    /// The half of the frame at `u > 0`, on the `rightPupil` side.
    case positiveU

    var id: String { rawValue }

    var opposite: BilateralSide {
        self == .negativeU ? .positiveU : .negativeU
    }

    /// The sign this side occupies on the frame's `u` axis.
    var sign: Double { self == .negativeU ? -1 : 1 }

    /// Whether a face-local `u` falls on this side. The midline itself belongs
    /// to neither: a pixel at exactly `u = 0` is shared, and counting it twice
    /// would put the same evidence on both arms of a paired difference.
    func contains(u: Double) -> Bool {
        self == .negativeU ? u < 0 : u > 0
    }
}

/// How a person has told Axis to read the two sides.
///
/// A comparison is reported one of two ways, and which one is a property of the
/// question rather than of the measurement:
///
///  - `.unlabelled` — the finding is "these two differ by this much". Correct
///    for every question that asks whether an asymmetry exists.
///  - `.marked` — the person has named one side, so the finding can be "the
///    side you marked differs from the other by this much". Their words are
///    carried through verbatim, because the whole point is that Axis is not
///    the one deciding which side is which.
enum BilateralSubject: Equatable, Sendable {
    case unlabelled
    case marked(side: BilateralSide, label: String)

    /// How to refer to `side` in a sentence.
    func name(for side: BilateralSide) -> String {
        switch self {
        case .unlabelled:
            return "one side"
        case let .marked(marked, label):
            // Only the marked side gets the person's word. "The other side" is
            // deliberately not inferred: if someone marks "the eye I treat",
            // the complement is "the eye you don't", not a second guess about
            // anatomy.
            return side == marked ? label : "the other side"
        }
    }

    var isMarked: Bool {
        if case .marked = self { return true }
        return false
    }
}

/// A pair of regions that mirror each other across the midline.
///
/// Built from `SkinRegion`'s own left/right pairs rather than by reflecting a
/// mask, because those regions are already placed at mirrored `u` in the
/// face-local frame — `periorbitalLeft` at `u = -0.50` and `periorbitalRight`
/// at `u = +0.50` — and are already intersected with the measured skin mask.
/// Reflecting one mask onto the other side would throw that intersection away
/// and sample hair, background or the far ear wherever the reflection
/// overhangs the face.
struct BilateralRegionPair: Equatable, Identifiable, Sendable {
    /// The region on the `u < 0` side.
    let negative: SkinRegion
    /// Its mirror on the `u > 0` side.
    let positive: SkinRegion
    /// What the pair is called with no side attached — "cheek", not
    /// "cheek · left".
    let label: String

    var id: String { label }

    func region(on side: BilateralSide) -> SkinRegion {
        side == .negativeU ? negative : positive
    }

    /// Every mirrored region pair the face map defines.
    ///
    /// The unpaired regions — forehead, glabella, nose, perioral, chin — are
    /// deliberately absent. They straddle the midline, so a left/right split of
    /// one of them is a split of a single anatomical structure rather than a
    /// comparison of two, and the halves are not independent. Splitting them
    /// would produce five more pairs and five more chances to report a
    /// difference that is an artefact of where the midline landed.
    static let all: [BilateralRegionPair] = [
        BilateralRegionPair(
            negative: .periorbitalLeft, positive: .periorbitalRight,
            label: "under the eye"),
        BilateralRegionPair(
            negative: .crowsFeetLeft, positive: .crowsFeetRight,
            label: "eye corner"),
        BilateralRegionPair(
            negative: .cheekLeft, positive: .cheekRight,
            label: "cheek"),
        BilateralRegionPair(
            negative: .nasolabialLeft, positive: .nasolabialRight,
            label: "smile line"),
        BilateralRegionPair(
            negative: .jawLeft, positive: .jawRight,
            label: "jaw"),
    ]

    /// The regions that straddle the midline and therefore have no pair.
    ///
    /// Named rather than implied so that a region added to `SkinRegion` has to
    /// be classified deliberately. `BilateralTests` asserts these two lists
    /// together account for every case, which is what makes a new region a
    /// compile-time-adjacent decision rather than a silent omission.
    static let midline: [SkinRegion] = [
        .forehead, .glabella, .nose, .perioral, .chin,
    ]
}
