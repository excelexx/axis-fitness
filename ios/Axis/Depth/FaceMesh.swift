import Foundation
import simd

/// A face captured as geometry, in metres, independent of what captured it.
///
/// ## Why this type exists rather than passing `ARFaceAnchor` around
///
/// ARKit does not run in the simulator and does not compile without Xcode, and
/// this repository's fastest and most honest checks are the ones that need
/// neither. Everything downstream of this type is arithmetic on a point cloud,
/// so it lives behind a value type that ARKit fills in and nothing else depends
/// on. The same split is why `Axis/Skin` can be checked in 1.8 seconds while
/// the Vision call it sits under cannot be checked at all outside a device.
///
/// ## What is actually being claimed by a "metre" here
///
/// ARKit's face geometry is metrically scaled: the TrueDepth camera measures
/// absolute distance, so a vertex coordinate is a real length rather than a
/// number that happens to be proportional to one. That is the entire reason
/// this module exists. Every pixel-based measurement in this app is a ratio
/// dressed up as a quantity — `SkinFeatureExtractor`'s outputs are unitless by
/// construction and only comparable to the same person's own history — whereas
/// a distance across a mesh is in millimetres and means the same thing on two
/// different phones.
///
/// The trueness of that claim is the strongest published number in this
/// project's research corpus:
///
/// > RMS 0.86 ± 0.31 mm against a 3dMDface reference, 97% of landmarks under
/// > 2 mm — [independent], PMID 37180897
///
/// and it is the only capability in the corpus with a *measured* repeatability
/// attached (within-session ICC 0.96 intra-operator, 0.84 inter-operator, same
/// paper). Both numbers are within-session. **No cross-day repeatability for
/// this sensor exists anywhere in the corpus**, which is exactly the number
/// this product needs, so nothing here may present a between-session change as
/// established. See `DepthValidation` for how that is enforced rather than
/// remembered.
///
/// ## Topology is recorded, not assumed
///
/// ARKit's face mesh has a fixed topology, and the temptation is to hard-code
/// "vertex 1084 is the nose tip". This module never does that, for two reasons.
/// The mapping is undocumented and unverifiable without a device, so writing
/// one down would be inventing evidence; and it is Apple's to change, silently,
/// in an OS update that would leave every stored measurement meaning something
/// different with no error anywhere.
///
/// Instead `FaceLandmarks` derives every landmark geometrically, and this type
/// records the topology it was captured under so a change is detectable. A mesh
/// whose `topology` differs from another's is not comparable to it, and
/// `Comparability` says so rather than differencing them anyway.
struct FaceMesh: Equatable, Sendable {

    /// The mesh's shape contract: how many vertices, and how they are wired.
    ///
    /// Two meshes are only comparable when these match. The vertex count is
    /// the cheap half of that check; `triangleHash` catches a re-wiring that
    /// preserves the count, which a pure count check would miss.
    struct Topology: Equatable, Sendable, Codable {
        let vertexCount: Int
        let triangleCount: Int
        /// Order-sensitive digest of the index buffer.
        ///
        /// Not cryptographic and not meant to be. It exists to answer one
        /// question — "is this the same wiring as last time" — and a cheap
        /// rolling digest answers it. A collision here would mean two genuinely
        /// different topologies with identical counts *and* an identical
        /// digest, which is not a failure mode worth a hash function for.
        let triangleHash: UInt64

        init(vertexCount: Int, triangleCount: Int, triangleHash: UInt64) {
            self.vertexCount = vertexCount
            self.triangleCount = triangleCount
            self.triangleHash = triangleHash
        }

        init(vertexCount: Int, triangleIndices: [Int32]) {
            self.vertexCount = vertexCount
            self.triangleCount = triangleIndices.count / 3
            var hash: UInt64 = 0xcbf2_9ce4_8422_2325
            for index in triangleIndices {
                hash = (hash ^ UInt64(UInt32(bitPattern: index))) &* 0x1000_0000_01b3
            }
            self.triangleHash = hash
        }
    }

    /// Vertices in the face's own space, metres.
    ///
    /// "The face's own space" is ARKit's face-anchor space: origin behind the
    /// nose, +x toward the face's own left, +y up, +z forward out of the face.
    /// Storing them in this frame rather than world space is what makes two
    /// captures comparable at all — world space carries where the person was
    /// standing, which is not a fact about their face.
    let vertices: [SIMD3<Float>]

    /// Triangle indices, three per triangle, into `vertices`.
    let triangleIndices: [Int32]

    /// Face-anchor → world transform at the moment of capture.
    ///
    /// Kept because it carries the head pose, which is a covariate rather than
    /// metadata: a measurement taken with the head turned 20° is not the same
    /// measurement, and `FacePose` reads this to say so. It is deliberately not
    /// applied to `vertices`.
    let transform: simd_float4x4

    /// ARKit blend-shape coefficients, 0...1, keyed by their raw location name.
    ///
    /// These are the confound, not the signal. A jaw opening or a smile moves
    /// real vertices by millimetres — far more than any change this product
    /// tries to detect — so two captures with different expressions are not
    /// comparable however good the sensor was. `ExpressionGate` uses these to
    /// refuse rather than to correct: there is no honest way to subtract an
    /// expression from a measurement.
    let blendShapes: [String: Float]

    /// When the capture was taken.
    let capturedAt: Date

    let topology: Topology

    init(
        vertices: [SIMD3<Float>],
        triangleIndices: [Int32],
        transform: simd_float4x4,
        blendShapes: [String: Float],
        capturedAt: Date
    ) {
        self.vertices = vertices
        self.triangleIndices = triangleIndices
        self.transform = transform
        self.blendShapes = blendShapes
        self.capturedAt = capturedAt
        self.topology = Topology(vertexCount: vertices.count, triangleIndices: triangleIndices)
    }

    // MARK: - Wellformedness

    /// Why a mesh cannot be used at all.
    ///
    /// Separate from quality: these are structural faults, not poor captures.
    /// A mesh that fails one of these is not a bad measurement, it is not a
    /// measurement.
    enum Defect: String, Equatable, Sendable {
        /// No vertices, or too few for any derived landmark to mean anything.
        case tooFewVertices
        /// An index buffer that is not a whole number of triangles.
        case raggedTriangleBuffer
        /// An index pointing outside the vertex array.
        case indexOutOfRange
        /// A coordinate that is NaN or infinite.
        ///
        /// ARKit produces these when tracking degrades. Left in, they
        /// propagate silently through a mean into a plausible-looking number,
        /// which is the failure this whole codebase is arranged against.
        case nonFiniteVertex
        /// A transform that cannot be inverted, so pose cannot be recovered.
        case singularTransform
    }

    /// The smallest mesh from which any landmark could be derived.
    ///
    /// Not a guess at ARKit's count. Deriving a symmetry plane needs a spread
    /// of points in three dimensions, and below roughly a hundred the extremal
    /// searches in `FaceLandmarks` start returning single noisy vertices rather
    /// than stable features. This is a floor, not a target — a real ARKit mesh
    /// is an order of magnitude above it.
    static let minimumVertexCount = 96

    var defects: [Defect] {
        var found: [Defect] = []
        if vertices.count < Self.minimumVertexCount { found.append(.tooFewVertices) }
        if !triangleIndices.count.isMultiple(of: 3) { found.append(.raggedTriangleBuffer) }
        if triangleIndices.contains(where: { $0 < 0 || Int($0) >= vertices.count }) {
            found.append(.indexOutOfRange)
        }
        if vertices.contains(where: { !$0.x.isFinite || !$0.y.isFinite || !$0.z.isFinite }) {
            found.append(.nonFiniteVertex)
        }
        if !simd_determinant(transform).isFinite || abs(simd_determinant(transform)) < 1e-12 {
            found.append(.singularTransform)
        }
        return found
    }

    var isUsable: Bool { defects.isEmpty }

    // MARK: - Derived geometry

    /// Centroid of the vertices, metres.
    var centroid: SIMD3<Float> {
        guard !vertices.isEmpty else { return .zero }
        var sum = SIMD3<Float>.zero
        for vertex in vertices { sum += vertex }
        return sum / Float(vertices.count)
    }

    /// Axis-aligned bounds in face space, metres.
    ///
    /// Returns nil rather than a zero box for an empty mesh. A zero-size box is
    /// a number, and a number here would be read as a measurement of a very
    /// small face.
    var bounds: (min: SIMD3<Float>, max: SIMD3<Float>)? {
        guard let first = vertices.first else { return nil }
        var low = first
        var high = first
        for vertex in vertices.dropFirst() {
            low = simd_min(low, vertex)
            high = simd_max(high, vertex)
        }
        return (low, high)
    }

    /// Straight-line distance between two vertices, in millimetres.
    ///
    /// Millimetres rather than metres at every boundary this module presents,
    /// because a face measurement in metres is a number with four leading
    /// zeroes and those get misread.
    static func distanceMillimetres(_ a: SIMD3<Float>, _ b: SIMD3<Float>) -> Double {
        Double(simd_distance(a, b)) * 1000
    }
}
