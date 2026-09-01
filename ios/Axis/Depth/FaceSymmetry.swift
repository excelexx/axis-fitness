import Foundation
import simd

/// Left-right asymmetry, measured from geometry.
///
/// ## Why this is the measurement depth was worth adding for
///
/// `Axis/Bilateral` compares a left side against a right side in one
/// photograph, and its whole appeal is that the control sits in the same frame
/// as the target: same instant, same camera, same person. It cancels every
/// drift term the rest of the codebase spends effort on.
///
/// It does not cancel the one that matters most for a photograph. A face lit
/// from one side is brighter on that side, and a brightness difference is
/// exactly what a colour comparison measures. The bilateral probe recorded this
/// plainly: an injected flush of −2.32 index points read as −0.14 at +6%
/// exposure and −3.30 at −6%. The comparison survived nothing.
///
/// Geometry has no such term. A surface's shape does not depend on how it is
/// lit, so a left-right *shape* comparison cancels illumination completely
/// rather than approximately. That is a categorical improvement, not an
/// incremental one, and it is the single strongest argument for the sensor.
///
/// ## How correspondence is established without trusting an index map
///
/// Mirroring a mesh across its midline produces a point cloud with no index
/// relationship to the original — vertex 40 of the mirror is not the partner of
/// vertex 40 of the source unless ARKit's topology happens to be
/// index-symmetric, which is undocumented and unverifiable here. Assuming it
/// would be inventing a correspondence and every number downstream would
/// inherit the assumption silently.
///
/// So correspondence is *found*, by iterated closest point: mirror, match each
/// mirrored vertex to its nearest original, fit the rigid transform, repeat.
/// The rigid fit absorbs any error in where ARKit put the midline, which is the
/// second thing this module must not trust. What survives is asymmetry, because
/// no rotation or translation can turn a left cheek into a different-shaped
/// right one.
enum FaceSymmetry {

    /// The result of asking how symmetric a face is.
    struct Assessment: Equatable, Sendable {
        /// Root-mean-square left-right difference, millimetres.
        let rmsMillimetres: Double
        /// The largest single difference, millimetres.
        let maximumMillimetres: Double
        /// The 95th percentile, millimetres.
        ///
        /// Reported alongside the maximum because a single vertex at a mesh
        /// boundary is a common artefact and makes the maximum jumpy, while the
        /// 95th moves only when a region genuinely differs.
        let percentile95Millimetres: Double
        /// Per-vertex differences in the source mesh's own vertex order.
        ///
        /// Kept so a caller can map differences back onto regions. A single
        /// summary number for a whole face answers no question anyone asks.
        let perVertexMillimetres: [Double]
        /// How far the fit had to rotate to establish correspondence.
        ///
        /// A large value means the midline estimate was poor, or the matching
        /// found a wrong correspondence. Either way the result is suspect and
        /// this is how a caller can tell.
        let fitRotationDegrees: Double
        /// Iterations the matching took. At the cap, it had not converged.
        let iterations: Int
        let converged: Bool
    }

    enum Failure: String, Error, Equatable, Sendable {
        case meshUnusable
        case alignmentFailed
        case tooFewVertices
    }

    /// Stop when the mean correspondence distance improves by less than this
    /// fraction of the previous iteration.
    static let convergenceImprovement = 1e-4
    static let maximumIterations = 24

    /// Measure left-right difference for one mesh.
    ///
    /// The mirror is taken across the anchor frame's x = 0 plane, which is
    /// ARKit's own midsagittal estimate. That estimate is not trusted: the ICP
    /// step below re-fits it. Mirroring across it rather than across a plane
    /// fitted from scratch simply gives the iteration a good starting point.
    static func assess(_ mesh: FaceMesh) -> Result<Assessment, Failure> {
        guard mesh.isUsable else { return .failure(.meshUnusable) }
        guard mesh.vertices.count >= FaceMesh.minimumVertexCount else {
            return .failure(.tooFewVertices)
        }

        let source = mesh.vertices
        let mirrored = source.map { SIMD3<Float>(-$0.x, $0.y, $0.z) }

        var current = mirrored
        var transformSoFar = FaceAlignment.Rigid.identity
        var previousMean = Double.greatestFiniteMagnitude
        var iterations = 0
        var converged = false

        while iterations < maximumIterations {
            iterations += 1
            let matches = nearestNeighbours(of: current, in: source)
            let targets = matches.map { source[$0.index] }
            let mean = matches.reduce(0.0) { $0 + Double($1.distance) } / Double(matches.count)

            guard case .success(let step) = FaceAlignment.align(moving: current, to: targets) else {
                return .failure(.alignmentFailed)
            }
            current = step.apply(to: current)
            transformSoFar = FaceAlignment.Rigid(
                rotation: step.rotation * transformSoFar.rotation,
                translation: step.rotation * transformSoFar.translation + step.translation)

            // Relative improvement, so the test does not depend on the units or
            // on how asymmetric the face happens to be.
            if previousMean.isFinite, previousMean > 0,
               (previousMean - mean) / previousMean < convergenceImprovement {
                converged = true
                break
            }
            previousMean = mean
        }

        // Final correspondence, measured in the source's vertex order so a
        // caller can attribute a difference to a place on the face.
        let finalMatches = nearestNeighbours(of: source, in: current)
        let perVertex = finalMatches.map { Double($0.distance) * 1000 }
        guard !perVertex.isEmpty else { return .failure(.tooFewVertices) }

        let sorted = perVertex.sorted()
        let rms = (perVertex.reduce(0) { $0 + $1 * $1 } / Double(perVertex.count)).squareRoot()
        let index95 = min(sorted.count - 1, Int((Double(sorted.count) * 0.95).rounded(.down)))

        return .success(Assessment(
            rmsMillimetres: rms,
            maximumMillimetres: sorted[sorted.count - 1],
            percentile95Millimetres: sorted[index95],
            perVertexMillimetres: perVertex,
            fitRotationDegrees: transformSoFar.rotationDegrees,
            iterations: iterations,
            converged: converged))
    }

    /// Nearest neighbour of every point in `cloud`, searched in `target`.
    ///
    /// Brute force. A face mesh is on the order of a thousand vertices, so this
    /// is about a million distance evaluations per iteration and finishes in
    /// milliseconds — a spatial index would be faster and would be a second
    /// data structure to get wrong for no benefit anyone could perceive. If the
    /// mesh ever grows by an order of magnitude this is the first thing to
    /// revisit, and the comment is here so that decision is re-made rather than
    /// inherited.
    static func nearestNeighbours(
        of cloud: [SIMD3<Float>],
        in target: [SIMD3<Float>]
    ) -> [(index: Int, distance: Float)] {
        cloud.map { point in
            var bestIndex = 0
            var bestDistance = Float.greatestFiniteMagnitude
            for (index, candidate) in target.enumerated() {
                let delta = candidate - point
                // Squared distance in the loop; the square root is taken once
                // at the end. Over a million iterations that is the difference
                // between milliseconds and tens of milliseconds.
                let squared = simd_length_squared(delta)
                if squared < bestDistance {
                    bestDistance = squared
                    bestIndex = index
                }
            }
            return (bestIndex, bestDistance.squareRoot())
        }
    }
}
