import Foundation
import simd

/// Head pose, read from the capture's own transform rather than inferred.
///
/// ## Why this file is not a refinement of what already exists
///
/// The 2D pipeline derives pose from landmark geometry, and it has been wrong
/// twice, both times silently and both times only visible against real
/// photographs:
///
/// - `estimateYaw` used the nose tip's horizontal offset as a midline
///   reference. Measured against nine real faces, the nose tip sits a mean of
///   0.551 face-widths off the true midline (worst case 1.653), because a nose
///   is not a midline feature. Every one of six frontal faces was told "head
///   turned".
/// - Roll was converted from radians to degrees twice. Nine faces out of nine
///   were disqualified for a roll they did not have.
///
/// Neither defect was a bug in the arithmetic. Both were the same category
/// error: recovering a 3D rotation from a 2D projection by picking features and
/// hoping. A face anchor carries the rotation as a matrix, measured by the
/// sensor. This file reads it. There is nothing to estimate.
///
/// ## The convention, stated once
///
/// ARKit face-anchor space is right-handed with +x toward the subject's own
/// left, +y up, and +z out of the face toward the camera. The angles below are
/// intrinsic Tait-Bryan angles in that frame, and their **signs are stated
/// rather than left to the reader**:
///
/// - `yawDegrees` positive when the subject turns toward their own left.
/// - `pitchDegrees` positive when the chin rises.
/// - `rollDegrees` positive when the subject's head tips toward their own right
///   shoulder.
///
/// The gate that consumes these takes absolute values, so a sign error would be
/// invisible there. That is precisely why the convention is written down and
/// asserted in `DepthFacePoseTests` rather than inferred from behaviour.
struct FacePose: Equatable, Sendable {

    let yawDegrees: Double
    let pitchDegrees: Double
    let rollDegrees: Double

    /// Distance from the camera to the face anchor's origin, millimetres.
    ///
    /// A covariate, not metadata. Perspective changes apparent facial
    /// proportions with distance, which is a published effect
    /// (PMID 37543968, "Quantifying Facial Distortion in Modern Digital
    /// Photography"). A metric mesh is far less exposed to it than a
    /// photograph, but the depth sensor's own noise grows with range, so the
    /// number is kept and gated rather than discarded.
    let distanceMillimetres: Double

    /// The largest absolute rotation on any axis.
    var largestRotationDegrees: Double {
        max(abs(yawDegrees), max(abs(pitchDegrees), abs(rollDegrees)))
    }

    // MARK: - Reading a pose

    /// Decompose a face-anchor transform.
    ///
    /// Returns nil for a transform that is not a rigid motion. A non-rigid or
    /// singular transform means tracking has failed, and a pose read out of one
    /// is a plausible-looking triple of angles describing nothing.
    static func from(transform: simd_float4x4) -> FacePose? {
        let determinant = simd_determinant(transform)
        guard determinant.isFinite, determinant > 0 else { return nil }

        // Columns of the upper-left 3x3 are the rotated basis vectors. Their
        // lengths are the scale on each axis; a rigid motion has all three at
        // one. ARKit's anchor transform is rigid, so a length far from one
        // means the matrix is not what we think it is and the angles below
        // would be meaningless.
        let xAxis = SIMD3<Float>(transform.columns.0.x, transform.columns.0.y, transform.columns.0.z)
        let yAxis = SIMD3<Float>(transform.columns.1.x, transform.columns.1.y, transform.columns.1.z)
        let zAxis = SIMD3<Float>(transform.columns.2.x, transform.columns.2.y, transform.columns.2.z)
        let scales = [simd_length(xAxis), simd_length(yAxis), simd_length(zAxis)]
        guard scales.allSatisfy({ $0.isFinite && abs($0 - 1) < Self.rigidScaleTolerance }) else {
            return nil
        }

        // Normalised so a small tracking-induced scale drift does not leak into
        // the angles through the asin below, whose domain is [-1, 1] and which
        // returns NaN a hair outside it.
        let r = simd_float3x3(
            simd_normalize(xAxis), simd_normalize(yAxis), simd_normalize(zAxis))

        // Intrinsic y-x-z (yaw, then pitch, then roll). Written out rather than
        // taken from a quaternion helper because the axis order is the part
        // that is easy to get wrong and impossible to notice: a transposed
        // convention still produces three plausible angles.
        let sinPitch = -r[2][1]
        let pitch: Float
        let yaw: Float
        let roll: Float
        if abs(sinPitch) >= Self.gimbalThreshold {
            // Looking almost straight up or down: yaw and roll describe the
            // same rotation and cannot be separated. Rather than return an
            // arbitrary split, roll is pinned to zero and the whole rotation is
            // attributed to yaw. The gate rejects this pose either way, and the
            // comment is here so the next reader does not "fix" a case that is
            // genuinely degenerate.
            pitch = (sinPitch > 0 ? 1 : -1) * Float.pi / 2
            yaw = atan2(-r[0][2], r[0][0])
            roll = 0
        } else {
            pitch = asin(max(-1, min(1, sinPitch)))
            yaw = atan2(r[2][0], r[2][2])
            roll = atan2(r[0][1], r[1][1])
        }

        let translation = SIMD3<Float>(
            transform.columns.3.x, transform.columns.3.y, transform.columns.3.z)
        let distance = Double(simd_length(translation)) * 1000
        guard distance.isFinite else { return nil }

        return FacePose(
            // Converted exactly once. The 2D path did this twice and
            // disqualified nine faces out of nine for a roll they did not have.
            yawDegrees: Double(yaw) * 180 / .pi,
            pitchDegrees: Double(pitch) * 180 / .pi,
            rollDegrees: Double(roll) * 180 / .pi,
            distanceMillimetres: distance)
    }

    /// How far a basis vector's length may sit from one and still be called rigid.
    ///
    /// Loose enough to absorb float round-trip through a 4x4, tight enough that
    /// an actual scale factor — which would silently rescale every millimetre
    /// this module reports — cannot pass.
    static let rigidScaleTolerance: Float = 1e-3

    /// |sin(pitch)| above which yaw and roll stop being separable.
    ///
    /// cos(pitch) is about 0.0316 here, so the atan2 arguments are still far
    /// from the noise floor. Chosen to be conservative: the gate rejects long
    /// before this, so anything reaching the branch is already a refused
    /// capture and the only job left is to not produce a NaN.
    static let gimbalThreshold: Float = 0.9995
}

/// What counts as a comparable head position, and what to say when it is not.
///
/// Thresholds are in degrees of true rotation, which is a different and much
/// more meaningful quantity than the 2D pipeline's estimates were. They are
/// deliberately tighter than the photographic gate: a depth capture that has to
/// be repeated costs the person two seconds, and a measurement taken at 12° of
/// yaw and compared against one at 2° is a difference in posture reported as a
/// difference in a face.
enum FacePoseGate {

    /// Maximum absolute yaw for a frontal capture.
    static let maximumYawDegrees = 8.0
    /// Maximum absolute pitch.
    ///
    /// Tighter than yaw. Pitch foreshortens the vertical facial thirds
    /// directly, and those are among the few measurements here with a real
    /// clinical literature behind them.
    static let maximumPitchDegrees = 6.0
    /// Maximum absolute roll.
    ///
    /// Loosest of the three, because roll is a rotation in the image plane: it
    /// moves every landmark together and cancels out of any distance measured
    /// between two of them. It is gated at all because a rolled head is usually
    /// a moving head.
    static let maximumRollDegrees = 10.0

    /// Working range for the TrueDepth sensor, millimetres.
    ///
    /// The near bound is where the face stops fitting in the sensor's field of
    /// view; the far bound is where its depth noise grows enough to matter at
    /// the millimetre scale this module reports in. Both are ordinary operating
    /// guidance rather than measured limits of this app's accuracy, and that
    /// distinction is the reason they are named here rather than presented to
    /// anyone as a specification.
    static let minimumDistanceMillimetres = 200.0
    static let maximumDistanceMillimetres = 700.0

    enum Refusal: String, Equatable, Sendable {
        case turned
        case tilted
        case rolled
        case tooClose
        case tooFar

        /// What to say, in the person's terms and as an instruction.
        ///
        /// Never "yaw exceeds 8 degrees". A refusal that names the measurement
        /// tells someone they failed a test they cannot see; a refusal that
        /// names the fix tells them what to do next.
        var message: String {
            switch self {
            case .turned: return "Face the camera straight on."
            case .tilted: return "Level your chin — a little less up or down."
            case .rolled: return "Straighten your head, ears level."
            case .tooClose: return "Move the phone a little further away."
            case .tooFar: return "Bring the phone closer."
            }
        }
    }

    /// Every reason this pose is not comparable, in the order worth fixing.
    ///
    /// All of them, not the first. Someone holding the phone too close *and*
    /// turned should not have to discover the second problem after fixing the
    /// first, which is what a single-reason gate produces.
    static func refusals(for pose: FacePose) -> [Refusal] {
        var found: [Refusal] = []
        if pose.distanceMillimetres < minimumDistanceMillimetres { found.append(.tooClose) }
        if pose.distanceMillimetres > maximumDistanceMillimetres { found.append(.tooFar) }
        if abs(pose.yawDegrees) > maximumYawDegrees { found.append(.turned) }
        if abs(pose.pitchDegrees) > maximumPitchDegrees { found.append(.tilted) }
        if abs(pose.rollDegrees) > maximumRollDegrees { found.append(.rolled) }
        return found
    }

    static func accepts(_ pose: FacePose) -> Bool { refusals(for: pose).isEmpty }
}
