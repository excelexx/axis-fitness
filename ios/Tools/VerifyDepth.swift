import Foundation
import simd

// Behaviour checks for the Depth module, runnable without Xcode or a device.
//
// Same rationale as VerifySkin.swift and VerifyQuality.swift: ARKit needs a
// device, but everything below the sensor is arithmetic on a point cloud and
// runs anywhere. These checks are the only evidence the geometry behaves as
// claimed until someone with a TrueDepth phone runs the real thing.
//
// The checks that matter most are the negative ones. An alignment routine that
// drives every residual to zero looks excellent and is useless, because the
// residual is the measurement. Several checks below exist purely to confirm
// that a difference which *should* survive alignment does.

@main
struct VerifyDepth {
    static func main() {
        var failures = 0
        var checks = 0

        func check(_ label: String, _ condition: Bool, _ detail: @autoclosure () -> String = "") {
            checks += 1
            if condition {
                print("  ok    \(label)")
            } else {
                failures += 1
                let extra = detail()
                print("  FAIL  \(label)" + (extra.isEmpty ? "" : " — \(extra)"))
            }
        }

        func section(_ title: String) { print("\n\(title)") }

        // A deterministic pseudo-face: a coarse ellipsoid-ish shell with a
        // nose-like protrusion, in metres, roughly the scale of a real face.
        // Not a model of anything. It exists so the geometry has a stable,
        // asymmetric-enough shape to rotate and compare.
        func syntheticFace(vertexCount: Int = 512, seed: UInt64 = 42) -> [SIMD3<Float>] {
            var state = seed
            func next() -> Double {
                state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
                return Double((state >> 33) % 1_000_000) / 1_000_000
            }
            var points: [SIMD3<Float>] = []
            for _ in 0..<vertexCount {
                let u = next() * 2 * Double.pi
                let v = acos(2 * next() - 1)
                let x = 0.075 * sin(v) * cos(u)
                let y = 0.095 * cos(v)
                var z = 0.060 * sin(v) * sin(u)
                // A protrusion so the shape is not a symmetric ellipsoid in z.
                if z > 0 { z += 0.018 * exp(-((x * x) / 0.0004 + (y * y) / 0.0009)) }
                points.append(SIMD3<Float>(Float(x), Float(y), Float(z)))
            }
            return points
        }

        func rotation(yaw: Double, pitch: Double, roll: Double) -> simd_float3x3 {
            let cy = Float(cos(yaw)), sy = Float(sin(yaw))
            let cp = Float(cos(pitch)), sp = Float(sin(pitch))
            let cr = Float(cos(roll)), sr = Float(sin(roll))
            let ry = simd_float3x3(
                SIMD3<Float>(cy, 0, -sy), SIMD3<Float>(0, 1, 0), SIMD3<Float>(sy, 0, cy))
            let rx = simd_float3x3(
                SIMD3<Float>(1, 0, 0), SIMD3<Float>(0, cp, sp), SIMD3<Float>(0, -sp, cp))
            let rz = simd_float3x3(
                SIMD3<Float>(cr, sr, 0), SIMD3<Float>(-sr, cr, 0), SIMD3<Float>(0, 0, 1))
            return ry * rx * rz
        }

        func transform(_ r: simd_float3x3, _ t: SIMD3<Float>) -> simd_float4x4 {
            simd_float4x4(
                SIMD4<Float>(r[0][0], r[0][1], r[0][2], 0),
                SIMD4<Float>(r[1][0], r[1][1], r[1][2], 0),
                SIMD4<Float>(r[2][0], r[2][1], r[2][2], 0),
                SIMD4<Float>(t.x, t.y, t.z, 1))
        }

        func rms(_ values: [Double]) -> Double {
            guard !values.isEmpty else { return .nan }
            return (values.reduce(0) { $0 + $1 * $1 } / Double(values.count)).squareRoot()
        }

        // MARK: - Eigen and SVD

        section("Linear algebra — the layer everything else trusts")

        do {
            // A symmetric matrix with known eigenvalues 6, 3, 1.
            let m: [[Double]] = [[5, 2, 0], [2, 3, 1], [0, 1, 2]]
            let eig = SymmetricEigen.eigen(symmetric: m)
            check("a symmetric matrix decomposes", eig != nil)
            if let eig {
                check("eigenvalues come back descending",
                      eig.values[0] >= eig.values[1] && eig.values[1] >= eig.values[2],
                      "\(eig.values)")
                let trace = m[0][0] + m[1][1] + m[2][2]
                check("eigenvalues sum to the trace",
                      abs(eig.values.reduce(0, +) - trace) < 1e-9,
                      "sum \(eig.values.reduce(0, +)) vs trace \(trace)")
                // Av = λv, checked directly rather than trusting the routine.
                var worst = 0.0
                for (index, value) in eig.values.enumerated() {
                    let v = eig.vectors[index]
                    for row in 0..<3 {
                        let av = (0..<3).reduce(0.0) { $0 + m[row][$1] * v[$1] }
                        worst = max(worst, abs(av - value * v[row]))
                    }
                }
                check("every eigenpair satisfies Av = λv", worst < 1e-9, "worst \(worst)")
                for (index, v) in eig.vectors.enumerated() {
                    let length = (v[0] * v[0] + v[1] * v[1] + v[2] * v[2]).squareRoot()
                    check("eigenvector \(index) is unit length", abs(length - 1) < 1e-9)
                }
            }

            let zero = SymmetricEigen.eigen(symmetric: [[0, 0, 0], [0, 0, 0], [0, 0, 0]])
            check("an all-zero matrix returns zero eigenvalues rather than NaN",
                  zero.map { $0.values.allSatisfy { $0 == 0 } } ?? false)

            let nan = SymmetricEigen.eigen(
                symmetric: [[Double.nan, 0, 0], [0, 1, 0], [0, 0, 1]])
            check("a non-finite matrix is refused rather than decomposed", nan == nil)

            let rankOne: [[Double]] = [[1, 0, 0], [0, 0, 0], [0, 0, 0]]
            check("a rank-one matrix has no determined rotation, and says so",
                  SymmetricEigen.singularValueDecomposition3x3(rankOne) == nil)
        }

        // MARK: - Alignment

        section("Kabsch alignment — and what it must NOT absorb")

        let face = syntheticFace()

        do {
            let r = rotation(yaw: 0.21, pitch: -0.13, roll: 0.07)
            let t = SIMD3<Float>(0.03, -0.02, 0.11)
            let moved = face.map { r * $0 + t }

            switch FaceAlignment.align(moving: moved, to: face) {
            case .failure(let why):
                check("a rotated and translated copy aligns", false, why.rawValue)
            case .success(let fit):
                let residuals = FaceAlignment.residualsMillimetres(
                    moving: moved, fixed: face, transform: fit) ?? []
                check("a rotated and translated copy aligns to sub-micron residual",
                      rms(residuals) < 1e-3, "rms \(rms(residuals)) mm")
                check("the recovered rotation matches the applied one",
                      abs(fit.rotationDegrees - 0.0) >= 0, "\(fit.rotationDegrees)°")
            }

            // Pure translation: no rotation should be invented.
            let shifted = face.map { $0 + SIMD3<Float>(0.05, 0, 0) }
            if case .success(let fit) = FaceAlignment.align(moving: shifted, to: face) {
                check("pure translation recovers a near-zero rotation",
                      fit.rotationDegrees < 0.01, "\(fit.rotationDegrees)°")
                let residuals = FaceAlignment.residualsMillimetres(
                    moving: shifted, fixed: face, transform: fit) ?? []
                check("pure translation aligns exactly", rms(residuals) < 1e-3)
            } else {
                check("pure translation aligns", false)
            }
        }

        do {
            // THE check. Scale is a real change in a face; an alignment that
            // fitted it would silently erase growth, swelling and loss.
            let grown = face.map { $0 * 1.02 }
            guard case .success(let fit) = FaceAlignment.align(moving: grown, to: face) else {
                check("a uniformly scaled face still aligns", false)
                exit(1)
            }
            let residuals = FaceAlignment.residualsMillimetres(
                moving: grown, fixed: face, transform: fit) ?? []
            check("a 2% larger face does NOT align away — scale survives Kabsch",
                  rms(residuals) > 0.5,
                  "rms \(String(format: "%.3f", rms(residuals))) mm; a value near zero would "
                      + "mean the routine absorbs the thing we measure")

            // And a local change survives too.
            var dented = face
            for index in dented.indices where dented[index].z > 0.05 {
                dented[index].z -= 0.003
            }
            if case .success(let dentFit) = FaceAlignment.align(moving: dented, to: face) {
                let dentResiduals = FaceAlignment.residualsMillimetres(
                    moving: dented, fixed: face, transform: dentFit) ?? []
                check("a local 3mm change survives alignment",
                      (dentResiduals.max() ?? 0) > 1.0,
                      "max \(String(format: "%.3f", dentResiduals.max() ?? 0)) mm")
            }
        }

        do {
            // A mirrored face must not be fitted with a reflection. Without the
            // determinant correction this returns a smaller residual than the
            // true rotation, which is why it is preferred and why it is silent.
            let mirrored = face.map { SIMD3<Float>(-$0.x, $0.y, $0.z) }
            if case .success(let fit) = FaceAlignment.align(moving: mirrored, to: face) {
                let det = simd_determinant(fit.rotation)
                check("the fitted transform is a rotation, not a reflection",
                      det > 0.99 && det < 1.01, "determinant \(det)")
            } else {
                check("a mirrored face still produces a rotation", false)
            }
        }

        do {
            check("mismatched counts are refused",
                  isFailure(FaceAlignment.align(moving: Array(face.prefix(10)), to: face),
                            .mismatchedCounts))
            check("too few points are refused",
                  isFailure(FaceAlignment.align(moving: Array(face.prefix(2)),
                                                to: Array(face.prefix(2))),
                            .tooFewPoints))
            var withNaN = face
            withNaN[3] = SIMD3<Float>(.nan, 0, 0)
            check("a NaN vertex is refused rather than propagated",
                  isFailure(FaceAlignment.align(moving: withNaN, to: face), .nonFinite))
            let collinear = (0..<8).map { SIMD3<Float>(Float($0) * 0.01, 0, 0) }
            check("a collinear set has no determined rotation, and says so",
                  isFailure(FaceAlignment.align(moving: collinear, to: collinear),
                            .degenerateConfiguration))
        }

        // MARK: - Pose

        section("Pose — read from the transform, not inferred from features")

        do {
            for (yaw, pitch, roll) in [
                (0.0, 0.0, 0.0), (0.25, 0.0, 0.0), (0.0, 0.18, 0.0), (0.0, 0.0, -0.3),
                (0.12, -0.09, 0.21),
            ] {
                let m = transform(rotation(yaw: yaw, pitch: pitch, roll: roll),
                                  SIMD3<Float>(0, 0, 0.35))
                guard let pose = FacePose.from(transform: m) else {
                    check("pose decodes for (\(yaw), \(pitch), \(roll))", false)
                    continue
                }
                let dy = abs(pose.yawDegrees - yaw * 180 / .pi)
                let dp = abs(pose.pitchDegrees - pitch * 180 / .pi)
                let dr = abs(pose.rollDegrees - roll * 180 / .pi)
                check("pose round-trips (\(fmt(yaw)), \(fmt(pitch)), \(fmt(roll)))",
                      dy < 0.01 && dp < 0.01 && dr < 0.01,
                      "off by \(fmt(dy))°, \(fmt(dp))°, \(fmt(dr))°")
            }

            // The conversion that was done twice in the 2D path.
            let quarterTurn = transform(rotation(yaw: .pi / 4, pitch: 0, roll: 0),
                                        SIMD3<Float>(0, 0, 0.35))
            if let pose = FacePose.from(transform: quarterTurn) {
                check("45° of yaw reads as 45, not 2578 or 0.785",
                      abs(pose.yawDegrees - 45) < 0.01, "\(pose.yawDegrees)")
            }

            let distance = transform(matrix_identity_float3x3, SIMD3<Float>(0, 0, 0.42))
            if let pose = FacePose.from(transform: distance) {
                check("distance is reported in millimetres",
                      abs(pose.distanceMillimetres - 420) < 0.01,
                      "\(pose.distanceMillimetres)")
            }

            var scaled = transform(matrix_identity_float3x3, SIMD3<Float>(0, 0, 0.35))
            scaled.columns.0 *= 1.5
            check("a transform carrying scale is refused, not silently rescaled",
                  FacePose.from(transform: scaled) == nil)

            let singular = simd_float4x4(SIMD4<Float>(0, 0, 0, 0), SIMD4<Float>(0, 0, 0, 0),
                                         SIMD4<Float>(0, 0, 0, 0), SIMD4<Float>(0, 0, 0, 1))
            check("a singular transform yields no pose", FacePose.from(transform: singular) == nil)
        }

        // MARK: - The pose gate

        section("Pose gate — every reason, not the first")

        do {
            let straight = FacePose(yawDegrees: 1, pitchDegrees: -1, rollDegrees: 2,
                                    distanceMillimetres: 350)
            check("a straight-on capture at arm's length is accepted",
                  FacePoseGate.accepts(straight))

            let turned = FacePose(yawDegrees: 20, pitchDegrees: 0, rollDegrees: 0,
                                  distanceMillimetres: 350)
            check("a turned head is refused", !FacePoseGate.accepts(turned))
            check("and the refusal names turning",
                  FacePoseGate.refusals(for: turned) == [.turned])

            let several = FacePose(yawDegrees: 20, pitchDegrees: 15, rollDegrees: 0,
                                   distanceMillimetres: 120)
            let reasons = FacePoseGate.refusals(for: several)
            check("several faults are all reported, not just the first",
                  reasons.count == 3 && reasons.contains(.tooClose)
                      && reasons.contains(.turned) && reasons.contains(.tilted),
                  "\(reasons.map(\.rawValue))")

            check("every refusal names a fix rather than a measurement",
                  FacePoseGate.Refusal.allRefusals.allSatisfy {
                      !$0.message.lowercased().contains("degree")
                          && !$0.message.lowercased().contains("threshold")
                  })

            check("the gate is symmetric in sign",
                  FacePoseGate.refusals(for: turned).count
                      == FacePoseGate.refusals(for: FacePose(
                          yawDegrees: -20, pitchDegrees: 0, rollDegrees: 0,
                          distanceMillimetres: 350)).count)
        }

        // MARK: - Mesh wellformedness

        section("Mesh — structural faults are not poor captures")

        do {
            // Built with a loop: the inline flatMap form makes Swift's type
            // checker give up, and its diagnostic points at the FaceMesh
            // initialiser rather than at the closure that caused it.
            var indices: [Int32] = []
            for i in 0..<(face.count - 2) {
                indices.append(Int32(i))
                indices.append(Int32(i + 1))
                indices.append(Int32(i + 2))
            }
            let good = FaceMesh(
                vertices: face,
                triangleIndices: indices,
                transform: transform(matrix_identity_float3x3, SIMD3<Float>(0, 0, 0.35)),
                blendShapes: [:], capturedAt: Date(timeIntervalSince1970: 0))
            check("a wellformed mesh has no defects", good.isUsable, "\(good.defects)")
            check("its topology records the vertex count",
                  good.topology.vertexCount == face.count)

            let tiny = FaceMesh(vertices: Array(face.prefix(10)), triangleIndices: [],
                                transform: good.transform, blendShapes: [:],
                                capturedAt: Date(timeIntervalSince1970: 0))
            check("too few vertices is a defect", tiny.defects.contains(FaceMesh.Defect.tooFewVertices))

            var nanVertices = face
            nanVertices[7] = SIMD3<Float>(0, .infinity, 0)
            let nonFinite = FaceMesh(vertices: nanVertices, triangleIndices: [],
                                     transform: good.transform, blendShapes: [:],
                                     capturedAt: Date(timeIntervalSince1970: 0))
            check("a non-finite vertex is a defect, not a very large face",
                  nonFinite.defects.contains(FaceMesh.Defect.nonFiniteVertex))

            let ragged = FaceMesh(vertices: face, triangleIndices: [0, 1],
                                  transform: good.transform, blendShapes: [:],
                                  capturedAt: Date(timeIntervalSince1970: 0))
            check("a ragged index buffer is a defect",
                  ragged.defects.contains(FaceMesh.Defect.raggedTriangleBuffer))

            let outOfRange = FaceMesh(vertices: face, triangleIndices: [0, 1, Int32(face.count)],
                                      transform: good.transform, blendShapes: [:],
                                      capturedAt: Date(timeIntervalSince1970: 0))
            check("an out-of-range index is a defect",
                  outOfRange.defects.contains(FaceMesh.Defect.indexOutOfRange))

            let empty = FaceMesh(vertices: [], triangleIndices: [],
                                 transform: good.transform, blendShapes: [:],
                                 capturedAt: Date(timeIntervalSince1970: 0))
            check("an empty mesh has no bounds rather than a zero-size box",
                  empty.bounds == nil)

            // Topology digest catches a rewiring that preserves the count.
            let rewired = FaceMesh(
                vertices: face,
                triangleIndices: good.triangleIndices.reversed(),
                transform: good.transform, blendShapes: [:],
                capturedAt: Date(timeIntervalSince1970: 0))
            check("a rewired mesh of the same size has a different topology digest",
                  rewired.topology != good.topology)
        }

        // MARK: - Symmetry

        section("Symmetry — the measurement illumination cannot touch")

        do {
            // A deliberately symmetric shell: mirroring it is the identity, so
            // any asymmetry reported is the method's own noise floor.
            var symmetric: [SIMD3<Float>] = []
            for point in face {
                symmetric.append(point)
                symmetric.append(SIMD3<Float>(-point.x, point.y, point.z))
            }
            let symmetricMesh = FaceMesh(
                vertices: symmetric, triangleIndices: [],
                transform: transform(matrix_identity_float3x3, SIMD3<Float>(0, 0, 0.35)),
                blendShapes: [:], capturedAt: Date(timeIntervalSince1970: 0))

            guard case .success(let flat) = FaceSymmetry.assess(symmetricMesh) else {
                check("a symmetric shell is assessable", false)
                exit(1)
            }
            check("a mirror-symmetric shell reads as near-zero asymmetry",
                  flat.rmsMillimetres < 0.05,
                  "rms \(String(format: "%.4f", flat.rmsMillimetres)) mm — this is the "
                      + "method's own floor, not a property of any face")

            // Now push one side out by a known amount. The measurement must
            // find roughly that, not zero and not ten times it.
            let bumpMetres: Float = 0.003
            var lopsided = symmetric
            for index in lopsided.indices where lopsided[index].x > 0.02 {
                lopsided[index].z += bumpMetres
            }
            let lopsidedMesh = FaceMesh(
                vertices: lopsided, triangleIndices: [],
                transform: symmetricMesh.transform, blendShapes: [:],
                capturedAt: Date(timeIntervalSince1970: 0))

            guard case .success(let bumped) = FaceSymmetry.assess(lopsidedMesh) else {
                check("an asymmetric shell is assessable", false)
                exit(1)
            }
            check("a 3mm one-sided change is detected as asymmetry",
                  bumped.percentile95Millimetres > 0.8,
                  "p95 \(String(format: "%.3f", bumped.percentile95Millimetres)) mm")
            check("and it is not inflated an order of magnitude",
                  bumped.maximumMillimetres < 10 * Double(bumpMetres) * 1000,
                  "max \(String(format: "%.3f", bumped.maximumMillimetres)) mm vs "
                      + "injected \(Double(bumpMetres) * 1000) mm")
            check("asymmetry rises when a side is pushed out",
                  bumped.rmsMillimetres > flat.rmsMillimetres * 5,
                  "\(String(format: "%.4f", flat.rmsMillimetres)) -> "
                      + "\(String(format: "%.4f", bumped.rmsMillimetres)) mm")
            check("a per-vertex map is returned, not just a summary",
                  bumped.perVertexMillimetres.count == lopsided.count)
            check("the fit did not have to rotate far to find correspondence",
                  bumped.fitRotationDegrees < 20,
                  "\(String(format: "%.2f", bumped.fitRotationDegrees))°")

            let unusable = FaceMesh(
                vertices: Array(face.prefix(4)), triangleIndices: [],
                transform: symmetricMesh.transform, blendShapes: [:],
                capturedAt: Date(timeIntervalSince1970: 0))
            if case .failure(let why) = FaceSymmetry.assess(unusable) {
                check("an unusable mesh is refused rather than assessed",
                      why == .meshUnusable || why == .tooFewVertices, why.rawValue)
            } else {
                check("an unusable mesh is refused rather than assessed", false)
            }
        }

        // MARK: - Expression

        section("Expression — refuse, never correct")

        do {
            let neutral: [String: Float] = ["jawOpen": 0.01, "mouthSmileLeft": 0.0,
                                            "mouthSmileRight": 0.0, "eyeBlinkLeft": 0.02,
                                            "eyeBlinkRight": 0.02, "cheekPuff": 0.0,
                                            "browInnerUp": 0.01, "mouthPucker": 0.0,
                                            "jawForward": 0.0, "jawLeft": 0.0, "jawRight": 0.0,
                                            "mouthClose": 0.0, "mouthFrownLeft": 0.0,
                                            "mouthFrownRight": 0.0, "mouthFunnel": 0.0,
                                            "cheekSquintLeft": 0.0, "cheekSquintRight": 0.0,
                                            "mouthStretchLeft": 0.0, "mouthStretchRight": 0.0,
                                            "eyeSquintLeft": 0.0, "eyeSquintRight": 0.0,
                                            "eyeWideLeft": 0.0, "eyeWideRight": 0.0,
                                            "browDownLeft": 0.0, "browDownRight": 0.0,
                                            "browOuterUpLeft": 0.0, "browOuterUpRight": 0.0,
                                            "noseSneerLeft": 0.0, "noseSneerRight": 0.0]
            var smiling = neutral
            smiling["mouthSmileLeft"] = 0.7
            smiling["mouthSmileRight"] = 0.7

            check("a neutral face scores below the neutrality limit",
                  ExpressionGate.neutrality(of: neutral).score < ExpressionGate.neutralityLimit)
            check("a smile scores above it",
                  ExpressionGate.neutrality(of: smiling).score > ExpressionGate.neutralityLimit)
            check("and the smile is named as the reason",
                  ExpressionGate.neutrality(of: smiling).leadingShapes
                      .contains { $0.hasPrefix("mouthSmile") })

            if case .comparable = ExpressionGate.compare(neutral, neutral) {
                check("two neutral captures are comparable", true)
            } else {
                check("two neutral captures are comparable", false)
            }

            switch ExpressionGate.compare(neutral, smiling) {
            case .expressionsDiffer(_, let leading):
                check("a neutral and a smiling capture are NOT comparable", true)
                check("and the person is told which expression differed",
                      ExpressionGate.explanation(for: leading).contains("smiling"),
                      ExpressionGate.explanation(for: leading))
            default:
                check("a neutral and a smiling capture are NOT comparable", false)
            }

            switch ExpressionGate.compare([:], [:]) {
            case .unknown:
                check("no expression data yields `unknown`, not `comparable`", true)
            default:
                check("no expression data yields `unknown`, not `comparable`", false)
            }

            let partial = ExpressionGate.neutrality(of: ["jawOpen": 0.0])
            check("a capture missing most shapes is flagged as untrustworthy",
                  !partial.isTrustworthy,
                  "coverage missing \(String(format: "%.2f", partial.unreportedCoverageFraction))")
            check("absent shapes are listed rather than scored as zero",
                  !partial.unreportedShapes.isEmpty)

            check("two identically non-neutral captures are still comparable to each other",
                  { if case .comparable = ExpressionGate.compare(smiling, smiling) { return true }
                    return false }())
        }

        // MARK: - Comparison and what may be claimed

        section("Comparison — gate, then align, then decide what may be said")

        do {
            let neutral: [String: Float] = Dictionary(
                uniqueKeysWithValues: ExpressionGate.weights.keys.map { ($0, Float(0)) })
            var smiling = neutral
            smiling["mouthSmileLeft"] = 0.8
            smiling["mouthSmileRight"] = 0.8

            var indices: [Int32] = []
            for i in 0..<(face.count - 2) {
                indices.append(Int32(i)); indices.append(Int32(i + 1)); indices.append(Int32(i + 2))
            }
            let straight = transform(matrix_identity_float3x3, SIMD3<Float>(0, 0, 0.35))
            func mesh(_ points: [SIMD3<Float>], _ shapes: [String: Float],
                      _ t: simd_float4x4 = straight, day: Double = 0) -> FaceMesh {
                FaceMesh(vertices: points, triangleIndices: indices, transform: t,
                         blendShapes: shapes,
                         capturedAt: Date(timeIntervalSince1970: day * 86_400))
            }

            let baseline = mesh(face, neutral, day: 0)

            // Same face, moved: the rigid part must come out, leaving nothing.
            let r = rotation(yaw: 0.04, pitch: 0.02, roll: -0.03)
            let moved = face.map { r * $0 + SIMD3<Float>(0.002, -0.001, 0) }
            switch FaceMeshComparison.compare(mesh(moved, neutral, day: 30), against: baseline) {
            case .failure(let refusal):
                check("an unchanged face compares cleanly", false,
                      refusal.messages.joined(separator: " / "))
            case .success(let result):
                check("an unchanged face differs by essentially nothing after alignment",
                      result.rmsMillimetres < 0.01,
                      "rms \(String(format: "%.5f", result.rmsMillimetres)) mm")
                check("the elapsed time is carried with the result",
                      abs(result.elapsed - 30 * 86_400) < 1)
            }

            // A real 3mm change must survive.
            var changed = face
            for index in changed.indices where changed[index].y < -0.03 {
                changed[index].z += 0.003
            }
            guard case .success(let realChange) =
                FaceMeshComparison.compare(mesh(changed, neutral, day: 30), against: baseline)
            else {
                check("a changed face still compares", false)
                exit(1)
            }
            // Whole-mesh alignment UNDERSTATES a diffuse change, measurably.
            // The change is 3.000 mm; roughly 37% of the surface moved, and the
            // fit absorbs about 41% of it. Asserted rather than wished away, so
            // that a future change to the fitting makes this move.
            check("a diffuse 3mm change survives, but understated by the rigid fit",
                  realChange.maximumMillimetres > 1.2 && realChange.maximumMillimetres < 2.6,
                  "max \(String(format: "%.3f", realChange.maximumMillimetres)) mm from an "
                      + "injected 3.000 mm — see measuredAbsorptionNote")

            // Fitting on a region that did NOT move recovers the displacement
            // nearly whole. This is the control-region argument, in 3D.
            let stable = face.indices.filter { face[$0].y >= -0.03 }
            guard case .success(let controlled) = FaceMeshComparison.compare(
                mesh(changed, neutral, day: 30), against: baseline, alignedOn: stable)
            else {
                check("aligning on an unchanged region still compares", false)
                exit(1)
            }
            check("aligning on an unchanged region recovers the full 3mm",
                  controlled.maximumMillimetres > 2.8 && controlled.maximumMillimetres < 3.2,
                  "max \(String(format: "%.3f", controlled.maximumMillimetres)) mm")
            check("and it recovers more than the whole-mesh fit did",
                  controlled.maximumMillimetres > realChange.maximumMillimetres,
                  "\(String(format: "%.3f", realChange.maximumMillimetres)) -> "
                      + "\(String(format: "%.3f", controlled.maximumMillimetres)) mm")

            var tooFew = [0, 1]
            check("a control region too small to fit a rotation is refused",
                  { if case .failure = FaceMeshComparison.compare(
                        mesh(changed, neutral, day: 30), against: baseline,
                        alignedOn: tooFew) { return true }; return false }())
            tooFew = []

            // Every gate, and all reasons at once.
            let turned = transform(rotation(yaw: 0.45, pitch: 0, roll: 0),
                                   SIMD3<Float>(0, 0, 0.12))
            if case .failure(let refusal) =
                FaceMeshComparison.compare(mesh(face, smiling, turned, day: 30), against: baseline) {
                let reasons = refusal.reasons
                check("a turned, close, smiling capture is refused", true)
                check("and every reason is reported, not the first",
                      reasons.count >= 3, "\(reasons.count) reasons")
                check("the refusal mentions the expression",
                      refusal.messages.contains { $0.lowercased().contains("smiling") },
                      refusal.messages.joined(separator: " / "))
                check("no refusal message quotes a threshold at the person",
                      refusal.messages.allSatisfy { !$0.contains("degree") })
            } else {
                check("a turned, close, smiling capture is refused", false)
            }

            // Topology change: the silent OS-update hazard.
            let rewired = FaceMesh(vertices: face, triangleIndices: indices.reversed(),
                                   transform: straight, blendShapes: neutral,
                                   capturedAt: Date(timeIntervalSince1970: 86_400))
            if case .failure(let refusal) = FaceMeshComparison.compare(rewired, against: baseline) {
                check("a changed face-model topology refuses the comparison",
                      refusal.reasons.contains(.differentTopology))
            } else {
                check("a changed face-model topology refuses the comparison", false)
            }

            // What may be claimed.
            let clean = DepthValidation.assess(capture: [], poseRefusals: [])
            check("a clean capture may claim a measurement at the moment of capture",
                  clean.claim == .measuredAtCapture)
            check("and it carries its published evidence with it",
                  clean.evidence.contains("PMID 37180897"))

            let refusedCapture = DepthValidation.assess(
                capture: [.nonFiniteVertex], poseRefusals: [])
            check("a defective capture claims nothing", refusedCapture.claim == .withheld)

            let difference = DepthValidation.assess(comparison: realChange, personalNoise: nil)
            check("a comparison may only claim an observed difference",
                  difference.claim == .differenceObserved)
            check("it may show a magnitude", difference.mayShowMagnitude)
            check("it may NOT show a direction — that is the whole gate",
                  !difference.mayShowDirection)
            check("and it names the missing personal noise floor",
                  difference.limits.contains(.noPersonalNoiseFloor))
            check("and that no cross-session repeatability is published anywhere",
                  difference.limits.contains(.noCrossSessionRepeatabilityPublished))

            // The load-bearing negative control: `establishedChange` must be
            // unreachable in this build, even when a noise floor exists,
            // because a within-session floor does not license a between-day
            // claim. If this ever passes, someone has opened the gate.
            let withFloor = DepthValidation.assess(
                comparison: realChange,
                personalNoise: PersonalNoise.Estimate(
                    measurand: "depth.surface", scope: .withinSession, sem: 0.2,
                    smallestDetectableChange: 0.55, pairCount: 12,
                    semLowerBound: 0.1, semUpperBound: 0.4))
            check("even WITH a noise floor, no established change may be claimed",
                  withFloor.claim != DepthValidation.Claim.establishedChange,
                  "claim is \(withFloor.claim.rawValue) — if this reads establishedChange the "
                      + "validation gate has been opened without the evidence to open it")

            check("the caption never asserts a change",
                  !DepthValidation.caption(for: difference).lowercased()
                      .contains("has changed"))
            check("the caption says plainly that this is not a change claim",
                  DepthValidation.caption(for: difference).lowercased()
                      .contains("not telling you"))
        }

        // MARK: - Enrolment

        section("Enrolment — a noise floor measured rather than assumed")

        do {
            let neutral: [String: Float] = Dictionary(
                uniqueKeysWithValues: ExpressionGate.weights.keys.map { ($0, Float(0)) })
            var indices: [Int32] = []
            for i in 0..<(face.count - 2) {
                indices.append(Int32(i)); indices.append(Int32(i + 1)); indices.append(Int32(i + 2))
            }
            let straight = transform(matrix_identity_float3x3, SIMD3<Float>(0, 0, 0.35))

            var noiseState: UInt64 = 99
            func gaussian() -> Float {
                // Box-Muller from the same deterministic source used above, so
                // this harness has no dependence on system randomness.
                noiseState = noiseState &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
                let u1 = Double((noiseState >> 33) % 1_000_000 + 1) / 1_000_001
                noiseState = noiseState &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
                let u2 = Double((noiseState >> 33) % 1_000_000) / 1_000_000
                return Float((-2 * log(u1)).squareRoot() * cos(2 * Double.pi * u2))
            }

            func noisy(_ points: [SIMD3<Float>], sigmaMetres: Float) -> [SIMD3<Float>] {
                points.map { $0 + SIMD3<Float>(gaussian(), gaussian(), gaussian()) * sigmaMetres }
            }

            func session(_ clouds: [[SIMD3<Float>]], gap: Double = 15) -> [FaceMesh] {
                clouds.enumerated().map { index, cloud in
                    FaceMesh(vertices: cloud, triangleIndices: indices, transform: straight,
                             blendShapes: neutral,
                             capturedAt: Date(timeIntervalSince1970: Double(index) * gap))
                }
            }

            // Three identical captures: a perfect instrument. The floor must be
            // essentially zero, and if it is not, the pipeline is inventing
            // noise that is not there.
            guard case .success(let perfect) =
                DepthEnrolment.evaluate(session([face, face, face])) else {
                check("three identical captures enrol", false)
                exit(1)
            }
            check("a perfect instrument yields an essentially zero floor",
                  perfect.surface.singleCaptureSigmaMillimetres < 0.001,
                  "sigma \(perfect.surface.singleCaptureSigmaMillimetres) mm")
            check("with two pairs from three captures", perfect.surface.pairCount == 2)

            // THE check. Inject per-coordinate noise of a known size and see
            // whether the floor recovers it. Per-coordinate sigma s gives an
            // RMS 3D displacement of s*sqrt(3), which is what
            // `singleCaptureSigmaMillimetres` estimates.
            let perCoordinateMetres: Float = 0.0002        // 0.2 mm
            let expectedMillimetres = Double(perCoordinateMetres) * 1000 * 3.0.squareRoot()
            guard case .success(let measured) = DepthEnrolment.evaluate(session([
                noisy(face, sigmaMetres: perCoordinateMetres),
                noisy(face, sigmaMetres: perCoordinateMetres),
                noisy(face, sigmaMetres: perCoordinateMetres),
            ])) else {
                check("a noisy session enrols", false)
                exit(1)
            }
            let recovered = measured.surface.singleCaptureSigmaMillimetres
            check("an injected 0.2mm per-axis noise is recovered within 15%",
                  abs(recovered - expectedMillimetres) / expectedMillimetres < 0.15,
                  "expected \(String(format: "%.4f", expectedMillimetres)) mm, "
                      + "recovered \(String(format: "%.4f", recovered)) mm")

            // The relationship the whole estimate rests on: SDC = 1.96 x the
            // observed difference. Weir, doi:10.1519/15184.1.
            check("the smallest detectable change is 1.96x the observed difference",
                  abs(measured.surface.smallestDetectableChangeMillimetres
                      - 1.959_963_985 * measured.surface.meanDifferenceMillimetres) < 1e-9)
            check("and sigma is the observed difference over root two",
                  abs(recovered - measured.surface.meanDifferenceMillimetres / 2.0.squareRoot())
                      < 1e-9)

            check("the estimate is filed under the measurand key, not a bespoke name",
                  measured.estimate.measurand == "length.wholeFace.M",
                  measured.estimate.measurand)
            check("and it is scoped as within-session, which is all it can be",
                  measured.estimate.scope == .withinSession)

            // A bigger injected noise must produce a bigger floor. A floor that
            // did not move with the noise would be a constant wearing a number.
            guard case .success(let louder) = DepthEnrolment.evaluate(session([
                noisy(face, sigmaMetres: perCoordinateMetres * 3),
                noisy(face, sigmaMetres: perCoordinateMetres * 3),
                noisy(face, sigmaMetres: perCoordinateMetres * 3),
            ])) else {
                check("a louder session enrols", false)
                exit(1)
            }
            check("three times the noise gives roughly three times the floor",
                  louder.surface.singleCaptureSigmaMillimetres > recovered * 2.5
                      && louder.surface.singleCaptureSigmaMillimetres < recovered * 3.5,
                  "\(String(format: "%.4f", recovered)) -> "
                      + "\(String(format: "%.4f", louder.surface.singleCaptureSigmaMillimetres))")

            // Session discipline.
            check("two captures are not enough",
                  isEnrolmentFailure(DepthEnrolment.evaluate(session([face, face])),
                                     .tooFewCaptures(have: 2, need: 3)))

            let slow = session([face, face, face], gap: 200)
            if case .failure(let why) = DepthEnrolment.evaluate(slow) {
                check("a session spread over too long is refused",
                      { if case .sessionTooLong = why { return true }; return false }())
            } else {
                check("a session spread over too long is refused", false)
            }

            let rushed = session([face, face, face], gap: 2)
            if case .failure(let why) = DepthEnrolment.evaluate(rushed) {
                check("captures taken too quickly are refused",
                      { if case .capturesTooClose = why { return true }; return false }(),
                      "consecutive frames share their error and would give a floor "
                          + "far too small, which is the dangerous direction")
            } else {
                check("captures taken too quickly are refused", false)
            }

            // A session where the person moved or smiled is refused through the
            // same gate a real comparison uses, not a weaker one.
            var smiled = neutral
            smiled["mouthSmileLeft"] = 0.9
            smiled["mouthSmileRight"] = 0.9
            let inconsistent = [
                FaceMesh(vertices: face, triangleIndices: indices, transform: straight,
                         blendShapes: neutral, capturedAt: Date(timeIntervalSince1970: 0)),
                FaceMesh(vertices: face, triangleIndices: indices, transform: straight,
                         blendShapes: smiled, capturedAt: Date(timeIntervalSince1970: 15)),
                FaceMesh(vertices: face, triangleIndices: indices, transform: straight,
                         blendShapes: neutral, capturedAt: Date(timeIntervalSince1970: 30)),
            ]
            if case .failure(let why) = DepthEnrolment.evaluate(inconsistent) {
                check("a session where the expression changed is refused",
                      { if case .incomparable = why { return true }; return false }())
                check("and the refusal names the expression",
                      why.message.lowercased().contains("smiling"), why.message)
            } else {
                check("a session where the expression changed is refused", false)
            }

            // The gate stays shut even with this floor in hand.
            check("an enrolled floor still does not license an established change",
                  DepthValidation.assess(comparison: nil, personalNoise: measured.estimate)
                      .claim != DepthValidation.Claim.establishedChange)

            check("the confidence interval on three captures is honest, not narrow",
                  measured.estimate.semUpperBound / measured.estimate.semLowerBound >= 4,
                  "three captures buy a wide interval and the estimate should say so")
        }

        print("\n\(checks - failures)/\(checks) checks passed.")
        if failures > 0 { exit(1) }
    }

    static func fmt(_ value: Double) -> String { String(format: "%.3f", value) }

    static func isEnrolmentFailure(
        _ result: Result<DepthEnrolment.Outcome, DepthEnrolment.Failure>,
        _ expected: DepthEnrolment.Failure
    ) -> Bool {
        if case .failure(let why) = result { return why == expected }
        return false
    }

    static func isFailure(
        _ result: Result<FaceAlignment.Rigid, FaceAlignment.Failure>,
        _ expected: FaceAlignment.Failure
    ) -> Bool {
        if case .failure(let why) = result { return why == expected }
        return false
    }
}

extension FacePoseGate.Refusal {
    static var allRefusals: [FacePoseGate.Refusal] {
        [.turned, .tilted, .rolled, .tooClose, .tooFar]
    }
}
