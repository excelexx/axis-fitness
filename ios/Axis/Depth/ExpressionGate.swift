import Foundation

/// Whether two captures show the same face doing the same thing.
///
/// ## The confound a depth sensor finally makes visible
///
/// Expression is the largest uncontrolled variable in facial measurement and
/// the one this app has never been able to see. A smile moves the cheek surface
/// by several millimetres; an open jaw moves the chin by centimetres. Both are
/// an order of magnitude larger than any change a person is asking about, and
/// in a photograph they are nearly invisible to us — the 2D pipeline has no
/// representation of them at all.
///
/// ARKit reports expression directly, as coefficients. So for the first time
/// the app can decline a comparison for the right reason: *you were smiling in
/// one of these.*
///
/// ## Refuse, never correct
///
/// It is tempting to subtract the expression — to model how much `jawOpen`
/// moves the chin and take it back out. This module does not, and should not
/// without a validation study, because the correction would be a model of the
/// confound fitted to nobody, and its error would land in the measurement
/// looking exactly like signal. Declining to compare two captures costs a
/// person one retake. A wrong correction costs them a false trend they will
/// act on.
///
/// ## What is NOT MEASURED here
///
/// **The weights below are structural judgement, not measurement.** No study in
/// this project's corpus reports how many millimetres a unit of `jawOpen` moves
/// a chin, so nothing here converts a coefficient to a distance and nothing
/// presents one. The weights rank shapes by how much surface they plausibly
/// move, and the thresholds are set to be conservative — they refuse more than
/// a calibrated gate would. That is the correct direction to be wrong in, and
/// it is recorded as a gap rather than hidden by the fact that the gate works.
enum ExpressionGate {

    /// Blend-shape coefficients that move measurable surface, and how much
    /// weight to give a difference in each.
    ///
    /// Ordinal, not metric. `jawOpen` outranks `browInnerUp` because a jaw
    /// carries the whole lower face and a brow carries skin above the eyes;
    /// the ratio 1.0 to 0.35 is a judgement about that ordering and not a
    /// measured displacement ratio. Names are `ARFaceAnchor.BlendShapeLocation`
    /// raw values; a name absent from a capture is treated as absent, never as
    /// zero — see `coefficient(_:in:)`.
    static let weights: [String: Double] = [
        // Lower face. The largest movers by a wide margin.
        "jawOpen": 1.0,
        "jawForward": 0.7,
        "jawLeft": 0.6,
        "jawRight": 0.6,
        "mouthClose": 0.6,
        // Mid face. A smile reshapes the cheeks, which is where several skin
        // measurements are taken.
        "mouthSmileLeft": 0.8,
        "mouthSmileRight": 0.8,
        "mouthFrownLeft": 0.6,
        "mouthFrownRight": 0.6,
        "mouthPucker": 0.6,
        "mouthFunnel": 0.6,
        "cheekPuff": 0.8,
        "cheekSquintLeft": 0.4,
        "cheekSquintRight": 0.4,
        "mouthStretchLeft": 0.5,
        "mouthStretchRight": 0.5,
        // Eye and brow. Small absolute movement, but the periorbital region is
        // exactly where this product is asked about most.
        "eyeBlinkLeft": 0.5,
        "eyeBlinkRight": 0.5,
        "eyeSquintLeft": 0.4,
        "eyeSquintRight": 0.4,
        "eyeWideLeft": 0.35,
        "eyeWideRight": 0.35,
        "browDownLeft": 0.35,
        "browDownRight": 0.35,
        "browInnerUp": 0.35,
        "browOuterUpLeft": 0.3,
        "browOuterUpRight": 0.3,
        "noseSneerLeft": 0.3,
        "noseSneerRight": 0.3,
    ]

    /// A coefficient, or nil when the capture did not report that shape.
    ///
    /// Absent is not zero. A capture from a build or device that does not
    /// report `cheekPuff` has an unknown cheek, and scoring it as a perfectly
    /// neutral cheek would make an unmeasured face look like a well-behaved
    /// one — the exact substitution `CLAUDE.md` forbids.
    static func coefficient(_ name: String, in shapes: [String: Float]) -> Double? {
        guard let value = shapes[name], value.isFinite else { return nil }
        return Double(value)
    }

    // MARK: - Is one capture neutral?

    /// Weighted distance from a neutral face, and what drove it.
    struct Neutrality: Equatable, Sendable {
        /// 0 is neutral. The scale is the weight scale above and has no unit.
        let score: Double
        /// The shapes that contributed most, largest first, at most three.
        let leadingShapes: [String]
        /// Weighted shapes the capture did not report at all.
        ///
        /// Non-empty means the score is computed over less than the whole face
        /// and is therefore a lower bound on how expressive the capture was.
        let unreportedShapes: [String]

        /// A lower bound is only safe to act on when little is missing.
        ///
        /// Half the weight is an arbitrary line and is named as one; the point
        /// is that a score computed from a fraction of the face is not the same
        /// claim as one computed from all of it.
        var isTrustworthy: Bool { unreportedCoverageFraction <= 0.5 }
        let unreportedCoverageFraction: Double
    }

    /// Above this, a capture is not a neutral face.
    ///
    /// Roughly "one strong shape at half strength, or several weak ones".
    /// Conservative by intent — see the NOT MEASURED note above.
    static let neutralityLimit = 0.5

    static func neutrality(of shapes: [String: Float]) -> Neutrality {
        var score = 0.0
        var contributions: [(String, Double)] = []
        var unreported: [String] = []
        var unreportedWeight = 0.0
        let totalWeight = weights.values.reduce(0, +)

        for (name, weight) in weights {
            guard let value = coefficient(name, in: shapes) else {
                unreported.append(name)
                unreportedWeight += weight
                continue
            }
            let contribution = weight * value
            score += contribution
            contributions.append((name, contribution))
        }

        let leading = contributions
            .filter { $0.1 > 0 }
            .sorted { $0.1 > $1.1 }
            .prefix(3)
            .map(\.0)

        return Neutrality(
            score: score,
            leadingShapes: Array(leading),
            unreportedShapes: unreported.sorted(),
            unreportedCoverageFraction: totalWeight > 0 ? unreportedWeight / totalWeight : 1)
    }

    // MARK: - Are two captures comparable?

    enum Verdict: Equatable, Sendable {
        /// Same expression, within tolerance.
        case comparable(difference: Double)
        /// The expressions differ enough that a surface difference cannot be
        /// attributed to the face.
        case expressionsDiffer(difference: Double, leadingShapes: [String])
        /// One or both captures reported no expression data at all, so the
        /// question cannot be answered.
        ///
        /// Distinct from `comparable`. "We could not check" and "we checked and
        /// it is fine" are different claims and this codebase does not collapse
        /// them.
        case unknown(reason: String)
    }

    /// Weighted difference above which two captures are not comparable.
    ///
    /// Half the single-capture limit: a difference between two captures is a
    /// tighter constraint than either being neutral, because two identically
    /// non-neutral captures are still comparable to each other while a neutral
    /// and a smiling one are not.
    static let differenceLimit = 0.25

    static func compare(_ a: [String: Float], _ b: [String: Float]) -> Verdict {
        var difference = 0.0
        var contributions: [(String, Double)] = []
        var shared = 0.0
        let totalWeight = weights.values.reduce(0, +)

        for (name, weight) in weights {
            guard let first = coefficient(name, in: a),
                  let second = coefficient(name, in: b) else { continue }
            shared += weight
            let contribution = weight * abs(first - second)
            difference += contribution
            contributions.append((name, contribution))
        }

        guard totalWeight > 0, shared / totalWeight > 0.5 else {
            return .unknown(reason:
                "These captures do not report enough expression data to tell "
                + "whether your face was doing the same thing in both.")
        }

        if difference > differenceLimit {
            let leading = contributions.sorted { $0.1 > $1.1 }.prefix(3).map(\.0)
            return .expressionsDiffer(difference: difference, leadingShapes: Array(leading))
        }
        return .comparable(difference: difference)
    }

    /// What to tell someone whose two captures are not comparable.
    ///
    /// Names the expression, not the coefficient. "Your jaw was open in one of
    /// these" is actionable; "expression delta 0.41" is a test score.
    static func explanation(for shapes: [String]) -> String {
        let plain = shapes.compactMap(plainName(for:))
        guard let first = plain.first else {
            return "Your expression was different between these two photos."
        }
        if plain.count == 1 {
            return "Your expression was different between these two photos — \(first)."
        }
        return "Your expression was different between these two photos — "
            + plain.dropLast().joined(separator: ", ")
            + " and \(plain[plain.count - 1])."
    }

    private static func plainName(for shape: String) -> String? {
        switch shape {
        case "jawOpen", "mouthClose": return "your jaw was more open in one"
        case "jawForward", "jawLeft", "jawRight": return "your jaw was shifted in one"
        case "mouthSmileLeft", "mouthSmileRight": return "you were smiling in one"
        case "mouthFrownLeft", "mouthFrownRight": return "your mouth was turned down in one"
        case "mouthPucker", "mouthFunnel", "mouthStretchLeft", "mouthStretchRight":
            return "your mouth was held differently"
        case "cheekPuff": return "your cheeks were fuller in one"
        case "cheekSquintLeft", "cheekSquintRight": return "your cheeks were raised in one"
        case "eyeBlinkLeft", "eyeBlinkRight": return "your eyes were more closed in one"
        case "eyeSquintLeft", "eyeSquintRight": return "you were squinting in one"
        case "eyeWideLeft", "eyeWideRight": return "your eyes were wider in one"
        case "browDownLeft", "browDownRight", "browInnerUp",
             "browOuterUpLeft", "browOuterUpRight":
            return "your brows were raised in one"
        case "noseSneerLeft", "noseSneerRight": return "your nose was wrinkled in one"
        default: return nil
        }
    }
}
