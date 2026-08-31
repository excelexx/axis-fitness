import Foundation
import CryptoKit

/// What, exactly, is being measured — and whether two measurements are of the
/// same thing.
///
/// ## Why an identity type rather than a string
///
/// `brownfield/STATE.md`, uncontested next action 1:
///
/// > Add target identity (DICOM Tracking UID pattern) … to `src/domain/types.ts`.
/// > … the flagship feature is unrepresentable without it. Do it *before* there
/// > is history to migrate.
///
/// The DICOM pattern being borrowed is `TrackingUID` from SR TID 1500: a lesion
/// followed across studies carries an identifier that is stable across time and
/// *independent of the coordinates it was found at*. That separation is the
/// whole idea. "The mole 3 cm below my left collarbone" is a description that
/// stops being true when the person gains weight; a tracking identifier does
/// not.
///
/// The metrology persona's audit found `types.ts` could not represent a
/// target-anchored measurand at all, which is why a jawline measurement and a
/// mole measurement were the same shape of record and neither could say which
/// jawline or which mole.
///
/// ## The three parts
///
/// - **What kind of thing** — `Anatomy`, the body site.
/// - **Which side**, where sides exist. The flagship contralateral question is
///   unrepresentable without this: "is my left arm smaller than my right" is
///   two targets that differ *only* in laterality.
/// - **Which individual**, for targets that have individual identity — which
///   `Stationarity.supportsIndividualIdentity` decides, not this file.
struct TargetIdentity: Codable, Sendable, Equatable, Hashable {

    /// Body site.
    ///
    /// Deliberately coarse. A finer ontology exists — UBERON, FMA and SNOMED CT
    /// body site are all catalogued in `MEASUREMENT_PRIMITIVE_ALGEBRA.md` §3.4 —
    /// and adopting one is the right long-term answer. What is here is the set
    /// the 172-question corpus actually names, so that the identity type can
    /// exist now rather than after an ontology decision.
    enum Anatomy: String, Codable, Sendable, CaseIterable, Equatable {
        // Face
        case forehead, glabella, temple, eyebrow, upperEyelid, lowerEyelid
        case infraorbital, crowsFeet, cheek, malar, nose, nasolabial
        case perioral, lip, chin, jawline, submental, ear, wholeFace

        // Scalp and hair
        case scalpVertex, hairline, templeRecession, beard

        // Torso
        case neck, shoulder, chest, abdomen, waist, back, lat, trap
        case ribcage, breast, umbilicus, pelvis, trunk, spine

        // Limbs
        case upperArm, forearm, wrist, hand, nail, elbow, knuckle, digit
        case hip, glute, thigh, knee, calf, ankle, foot, achilles

        // Head, eye and mouth structures the corpus names explicitly.
        case cranium, sclera, palpebralFissure, nostril
        case tooth, gingiva, smile

        // Whole
        case wholeBody, silhouette

        /// Whether this site exists in a left/right pair.
        ///
        /// Drives the contralateral flagship: a bilateral question is only
        /// well-posed for a paired site, and `TargetIdentity.contralateral`
        /// returns nil otherwise rather than inventing a mirror for a nose.
        var isPaired: Bool {
            switch self {
            // Note jawline is NOT here. It reads as a single midline contour,
            // and VerifyBilateral caught that: SkinRegions builds `jawLeft` and
            // `jawRight`, mandibular asymmetry is a commonly asked question,
            // and calling the jaw unpaired made every jaw comparison an invalid
            // measurand. A contour can span the midline and still have two
            // sides.
            case .forehead, .glabella, .nose, .perioral, .lip, .chin,
                 .submental, .wholeFace, .scalpVertex, .hairline, .beard,
                 .neck, .chest, .abdomen, .waist, .back, .wholeBody, .silhouette,
                 .ribcage, .umbilicus, .pelvis, .trunk, .spine, .cranium,
                 .smile, .gingiva:
                return false
            default:
                return true
            }
        }

        /// Can a person photograph this themselves?
        ///
        /// The reachability atlas from `QUESTION_SPACE_STRESS_TEST.md` §2. The
        /// scalp vertex is not self-photographable and is what the entire
        /// hair-loss market is about, which is the kind of thing that only
        /// becomes visible when reachability is a field rather than an
        /// assumption.
        var reachability: Reachability {
            switch self {
            case .scalpVertex, .back, .glute, .spine, .trunk:
                return .helper
            case .lat, .trap, .shoulder, .hip, .thigh, .calf, .foot, .ankle,
                 .achilles, .pelvis, .ribcage, .breast:
                return .mirror
            default:
                return .self_
            }
        }

        var label: String {
            switch self {
            case .forehead: return "forehead"
            case .glabella: return "between the brows"
            case .temple: return "temple"
            case .eyebrow: return "eyebrow"
            case .upperEyelid: return "upper eyelid"
            case .lowerEyelid: return "lower eyelid"
            case .infraorbital: return "under-eye"
            case .crowsFeet: return "eye corner"
            case .cheek: return "cheek"
            case .malar: return "cheekbone"
            case .nose: return "nose"
            case .nasolabial: return "smile line"
            case .perioral: return "around the mouth"
            case .lip: return "lip"
            case .chin: return "chin"
            case .jawline: return "jawline"
            case .submental: return "under the chin"
            case .ear: return "ear"
            case .wholeFace: return "face"
            case .scalpVertex: return "crown of the head"
            case .hairline: return "hairline"
            case .templeRecession: return "temple hairline"
            case .beard: return "beard"
            case .neck: return "neck"
            case .shoulder: return "shoulder"
            case .chest: return "chest"
            case .abdomen: return "abdomen"
            case .waist: return "waist"
            case .back: return "back"
            case .lat: return "lat"
            case .trap: return "trap"
            case .upperArm: return "upper arm"
            case .forearm: return "forearm"
            case .wrist: return "wrist"
            case .hand: return "hand"
            case .nail: return "nail"
            case .hip: return "hip"
            case .glute: return "glute"
            case .thigh: return "thigh"
            case .knee: return "knee"
            case .calf: return "calf"
            case .ankle: return "ankle"
            case .foot: return "foot"
            case .ribcage: return "ribcage"
            case .breast: return "chest"
            case .umbilicus: return "navel"
            case .pelvis: return "pelvis"
            case .trunk: return "trunk"
            case .spine: return "spine"
            case .elbow: return "elbow"
            case .knuckle: return "knuckle"
            case .digit: return "finger"
            case .achilles: return "Achilles tendon"
            case .cranium: return "head shape"
            case .sclera: return "white of the eye"
            case .palpebralFissure: return "eye opening"
            case .nostril: return "nostril"
            case .tooth: return "teeth"
            case .gingiva: return "gums"
            case .smile: return "smile"
            case .wholeBody: return "whole body"
            case .silhouette: return "silhouette"
            }
        }
    }

    enum Reachability: String, Codable, Sendable, Equatable {
        /// Photographable alone, front camera.
        case self_ = "S"
        /// Needs a mirror.
        case mirror = "M"
        /// Needs another person.
        case helper = "H"
        /// Not photographable at all.
        case impossible = "X"

        var label: String {
            switch self {
            case .self_:      return "on your own"
            case .mirror:     return "in a mirror"
            case .helper:     return "with someone's help"
            case .impossible: return "not photographable"
            }
        }
    }

    enum Laterality: String, Codable, Sendable, CaseIterable, Equatable {
        case left = "L"
        case right = "R"
        /// A midline structure, or both sides taken together.
        case midline = "M"

        var label: String {
            switch self {
            case .left: return "left"
            case .right: return "right"
            case .midline: return ""
            }
        }

        var opposite: Laterality? {
            switch self {
            case .left: return .right
            case .right: return .left
            case .midline: return nil
            }
        }
    }

    let anatomy: Anatomy
    let laterality: Laterality

    /// Stable identifier for one individual feature, where the target has
    /// individual identity.
    ///
    /// Nil for GLB, DIS, MIG and EPH targets — a jawline does not have one and
    /// inventing one would let the app claim to be following "the same"
    /// silhouette. Whether it *should* be set is `Stationarity`'s decision, and
    /// `Measurand.validate` checks the two agree.
    let trackingID: String?

    init(anatomy: Anatomy, laterality: Laterality = .midline, trackingID: String? = nil) {
        self.anatomy = anatomy
        self.laterality = laterality
        self.trackingID = trackingID
    }

    /// A new tracking identifier for an individual feature.
    ///
    /// Derived from the anatomy, the side and a caller-supplied seed rather
    /// than from a random UUID, so that the same feature registered twice from
    /// the same seed produces the same identifier. That matters for restore: a
    /// backup that reassigned identifiers would orphan every history it
    /// contained.
    static func trackingID(anatomy: Anatomy, laterality: Laterality, seed: String) -> String {
        let material = "\(anatomy.rawValue)|\(laterality.rawValue)|\(seed)"
        let digest = SHA256.hash(data: Data(material.utf8))
        return "axis." + digest.map { String(format: "%02x", $0) }.joined().prefix(24)
    }

    /// The same anatomy on the other side.
    ///
    /// The flagship contralateral question is exactly this: build the mirror
    /// target, measure both in one frame, compare. Nil for unpaired sites and
    /// for midline, because there is no other side.
    ///
    /// The tracking identifier is deliberately dropped — the mole on the left
    /// arm is not the mole on the right arm, and carrying the identifier across
    /// would claim they were the same feature.
    var contralateral: TargetIdentity? {
        guard anatomy.isPaired, let opposite = laterality.opposite else { return nil }
        return TargetIdentity(anatomy: anatomy, laterality: opposite)
    }

    /// Whether two identities refer to the same physical thing.
    ///
    /// Not `==`. Two records of the same jawline made in different sessions
    /// have equal identities and no tracking id; two records of *different*
    /// moles on the same cheek differ only in tracking id. This is the
    /// comparison every history query needs and it is spelled out because
    /// getting it wrong silently merges two people's worth of history for one
    /// target.
    func isSameTarget(as other: TargetIdentity) -> Bool {
        guard anatomy == other.anatomy, laterality == other.laterality else { return false }
        switch (trackingID, other.trackingID) {
        case (nil, nil):
            return true
        case (let mine?, let theirs?):
            return mine == theirs
        default:
            // One is an individual feature and the other is the whole site.
            // Those are different measurands, and treating them as the same is
            // how a mole's history absorbs a cheek's.
            return false
        }
    }

    var label: String {
        let side = laterality.label
        return side.isEmpty ? anatomy.label : "\(side) \(anatomy.label)"
    }
}
