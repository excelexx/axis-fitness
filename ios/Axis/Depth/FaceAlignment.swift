import Foundation
import simd

/// Rigid alignment of one point set onto another.
///
/// ## Why a measurement module needs this at all
///
/// Two captures of the same face are never in the same place. ARKit's anchor
/// frame removes most of that — it is head-relative, not world-relative — but
/// not all of it: the origin is fitted per frame, so two meshes of one
/// unchanging face still differ by a small rotation and translation. Differing
/// them vertex-by-vertex without removing that first measures where the person
/// was standing.
///
/// Kabsch removes exactly the rigid part and nothing else. That is the property
/// that matters: **it cannot absorb a real change.** A face that has genuinely
/// changed shape still differs after alignment, because no rotation or
/// translation can turn one shape into another. A method that also fitted scale
/// would quietly absorb the one thing this product exists to detect, which is
/// why `align` does not fit scale and why `AlignmentTests` asserts that a
/// uniformly scaled mesh does *not* align to zero residual.
///
/// ## Why it is written out rather than pulled in
///
/// This is roughly forty lines of arithmetic over a 3x3 matrix. The research
/// corpus notes that there is no maintained Procrustes package worth taking a
/// dependency on for it, and a dependency here would have to be audited for the
/// reflection case below anyway — which is the part everyone gets wrong.
enum FaceAlignment {

    /// A rigid transform: rotation about the centroid, then translation.
    struct Rigid: Equatable, Sendable {
        let rotation: simd_float3x3
        let translation: SIMD3<Float>

        static let identity = Rigid(rotation: matrix_identity_float3x3, translation: .zero)

        func apply(to point: SIMD3<Float>) -> SIMD3<Float> {
            rotation * point + translation
        }

        func apply(to points: [SIMD3<Float>]) -> [SIMD3<Float>] {
            points.map(apply(to:))
        }

        /// Rotation magnitude in degrees, from the trace.
        ///
        /// Reported so an alignment that had to rotate a long way can be
        /// treated with suspicion: two captures of one face seconds apart
        /// should need almost none, and a large correction usually means the
        /// correspondence is wrong rather than the head moved.
        var rotationDegrees: Double {
            let trace = Double(rotation[0][0] + rotation[1][1] + rotation[2][2])
            let cosine = max(-1, min(1, (trace - 1) / 2))
            return acos(cosine) * 180 / .pi
        }
    }

    enum Failure: String, Error, Equatable, Sendable {
        /// The two sets are not the same length, so there is no correspondence.
        case mismatchedCounts
        /// Too few points to determine a rotation.
        case tooFewPoints
        /// A NaN or infinity in the input.
        case nonFinite
        /// The points are collinear or coincident, so the rotation about the
        /// degenerate axis is unconstrained. Returning one anyway would be
        /// returning an arbitrary choice as a measurement.
        case degenerateConfiguration
    }

    /// Three non-collinear points is the theoretical minimum for a rotation.
    ///
    /// The practical floor is far higher and the caller supplies whole meshes;
    /// this exists so the failure is named rather than producing a rotation
    /// fitted to noise.
    static let minimumPoints = 3

    /// Kabsch: the rotation and translation carrying `moving` onto `fixed`.
    ///
    /// Both arrays must be in correspondence — element *i* of one is the same
    /// physical point as element *i* of the other. For two ARKit meshes with
    /// identical topology that is true by construction, which is why
    /// `FaceMesh.Topology` is checked before this is ever called.
    static func align(
        moving: [SIMD3<Float>],
        to fixed: [SIMD3<Float>]
    ) -> Result<Rigid, Failure> {
        guard moving.count == fixed.count else { return .failure(.mismatchedCounts) }
        guard moving.count >= minimumPoints else { return .failure(.tooFewPoints) }

        let finite = moving.allSatisfy { $0.x.isFinite && $0.y.isFinite && $0.z.isFinite }
            && fixed.allSatisfy { $0.x.isFinite && $0.y.isFinite && $0.z.isFinite }
        guard finite else { return .failure(.nonFinite) }

        let movingCentre = centroid(moving)
        let fixedCentre = centroid(fixed)

        // Cross-covariance of the centred sets, accumulated in Double. Float
        // loses meaningful precision over a thousand vertices whose
        // coordinates are ~0.1 and whose differences are ~0.0001 — which is
        // the entire signal this module reports.
        var covariance = [[Double]](repeating: [Double](repeating: 0, count: 3), count: 3)
        for index in moving.indices {
            let m = moving[index] - movingCentre
            let f = fixed[index] - fixedCentre
            let mv = [Double(m.x), Double(m.y), Double(m.z)]
            let fv = [Double(f.x), Double(f.y), Double(f.z)]
            for row in 0..<3 {
                for column in 0..<3 {
                    covariance[row][column] += mv[row] * fv[column]
                }
            }
        }

        guard let svd = SymmetricEigen.singularValueDecomposition3x3(covariance) else {
            return .failure(.degenerateConfiguration)
        }

        // R = V * Uᵀ, with the middle term correcting a reflection.
        //
        // Without the correction, a set that is best fitted by a mirror gets
        // one: determinant −1, a rotation matrix that turns a left cheek into a
        // right one. It produces a *smaller* residual than the true rotation,
        // so it is chosen preferentially and is invisible in the error. On a
        // face, whose two halves nearly match, this is not a remote hazard.
        var rotation = multiply(svd.v, transpose(svd.u))
        if determinant(rotation) < 0 {
            var v = svd.v
            for row in 0..<3 { v[row][2] = -v[row][2] }
            rotation = multiply(v, transpose(svd.u))
        }

        let r = simd_float3x3(
            SIMD3<Float>(Float(rotation[0][0]), Float(rotation[1][0]), Float(rotation[2][0])),
            SIMD3<Float>(Float(rotation[0][1]), Float(rotation[1][1]), Float(rotation[2][1])),
            SIMD3<Float>(Float(rotation[0][2]), Float(rotation[1][2]), Float(rotation[2][2])))

        let translation = fixedCentre - r * movingCentre
        guard translation.x.isFinite, translation.y.isFinite, translation.z.isFinite else {
            return .failure(.degenerateConfiguration)
        }
        return .success(Rigid(rotation: r, translation: translation))
    }

    /// Per-point distance after alignment, millimetres.
    ///
    /// Returned per point rather than summarised, because where a face differs
    /// is the interesting half and a single RMS number throws it away.
    static func residualsMillimetres(
        moving: [SIMD3<Float>],
        fixed: [SIMD3<Float>],
        transform: Rigid
    ) -> [Double]? {
        guard moving.count == fixed.count else { return nil }
        return moving.indices.map { index in
            FaceMesh.distanceMillimetres(transform.apply(to: moving[index]), fixed[index])
        }
    }

    static func centroid(_ points: [SIMD3<Float>]) -> SIMD3<Float> {
        guard !points.isEmpty else { return .zero }
        var sum = SIMD3<Double>.zero
        for point in points {
            sum += SIMD3<Double>(Double(point.x), Double(point.y), Double(point.z))
        }
        let mean = sum / Double(points.count)
        return SIMD3<Float>(Float(mean.x), Float(mean.y), Float(mean.z))
    }

    // MARK: - Small dense linear algebra

    private static func transpose(_ m: [[Double]]) -> [[Double]] {
        (0..<3).map { row in (0..<3).map { column in m[column][row] } }
    }

    /// Written as explicit loops rather than nested `map`/`reduce`.
    ///
    /// The functional form is three lines and the type checker times out on it:
    /// each closure's element type is inferred through two more closures, and
    /// the numeric literal in `reduce` has to be resolved against every
    /// `ExpressibleByIntegerLiteral` in scope. Nothing is gained by the shorter
    /// version and a build that fails after ten seconds of inference is worse
    /// than a loop.
    private static func multiply(_ a: [[Double]], _ b: [[Double]]) -> [[Double]] {
        var out = [[Double]](repeating: [Double](repeating: 0, count: 3), count: 3)
        for row in 0..<3 {
            for column in 0..<3 {
                var sum = 0.0
                for k in 0..<3 { sum += a[row][k] * b[k][column] }
                out[row][column] = sum
            }
        }
        return out
    }

    /// Written with named cofactors rather than as one expression: Swift's type
    /// checker times out on the single-expression form, and the diagnostic it
    /// emits points at the line rather than at the reason.
    private static func determinant(_ m: [[Double]]) -> Double {
        let a: Double = m[1][1] * m[2][2] - m[1][2] * m[2][1]
        let b: Double = m[1][0] * m[2][2] - m[1][2] * m[2][0]
        let c: Double = m[1][0] * m[2][1] - m[1][1] * m[2][0]
        return m[0][0] * a - m[0][1] * b + m[0][2] * c
    }
}
