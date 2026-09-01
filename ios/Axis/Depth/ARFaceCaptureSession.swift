#if canImport(ARKit)
import ARKit
import Combine
import Foundation
import simd

/// The TrueDepth camera, behind the value type everything else uses.
///
/// ## Why this file is as thin as it is
///
/// Everything interesting about depth measurement in this app is in the files
/// beside this one, and all of them compile and run without Xcode, without a
/// simulator, and without a phone. This file is the only part that cannot be
/// checked that way, so it is kept to the smallest thing that turns an
/// `ARFaceAnchor` into a `FaceMesh` and stops.
///
/// Nothing here decides anything. No gating, no measurement, no interpretation
/// — those live in `FacePoseGate`, `ExpressionGate`, `FaceMeshComparison` and
/// `DepthValidation`, where they are covered by 83 executed checks. If logic
/// starts accumulating in this file, it has been put in the one place nobody
/// can test it.
///
/// ## What ARKit gives, and what it does not
///
/// `ARFaceAnchor` carries a metrically-scaled mesh, a rigid transform, and
/// blend-shape coefficients. It does not carry a per-vertex confidence, which
/// is the thing this module would most like: a vertex at the silhouette edge is
/// interpolated and a vertex on the cheek is measured, and nothing in the API
/// distinguishes them. `trackingQuality` below is the best available proxy and
/// it is a coarse one, so it gates rather than weights.
@MainActor
final class ARFaceCaptureSession: NSObject, ObservableObject {

    /// Whether this device can do any of this at all.
    ///
    /// False on every iPad without TrueDepth, every simulator, and the entire
    /// rear-camera path. A depth feature that silently degrades to nothing on
    /// unsupported hardware is worse than one that says it is unavailable, so
    /// this is published and the UI reads it before offering anything.
    static var isSupported: Bool { ARFaceTrackingConfiguration.isSupported }

    enum State: Equatable {
        case idle
        /// The device cannot do face tracking at all.
        case unsupported
        /// The person has not granted camera access.
        case unauthorised
        case starting
        /// Running, with the most recent pose if a face is being tracked.
        case tracking(FacePose?)
        case failed(String)
    }

    @Published private(set) var state: State = .idle
    /// The most recent usable mesh, or nil when no face is tracked.
    @Published private(set) var latest: FaceMesh?
    /// Live pose refusals, so capture guidance can be shown before the shutter
    /// rather than as a rejection afterwards.
    @Published private(set) var liveRefusals: [FacePoseGate.Refusal] = []

    private let session = ARSession()

    override init() {
        super.init()
        session.delegate = self
    }

    func start() {
        guard Self.isSupported else {
            state = .unsupported
            return
        }
        state = .starting
        let configuration = ARFaceTrackingConfiguration()
        // One face. `maximumNumberOfTrackedFaces` above one splits the depth
        // budget and there is no version of this product that measures two
        // people at once.
        configuration.maximumNumberOfTrackedFaces = 1
        configuration.isLightEstimationEnabled = false
        session.run(configuration, options: [.resetTracking, .removeExistingAnchors])
    }

    func stop() {
        session.pause()
        state = .idle
        latest = nil
        liveRefusals = []
    }

    /// The mesh to keep, or nil if the current frame is not usable.
    ///
    /// Deliberately a pull rather than a push: the person presses a button and
    /// this returns what was on screen at that moment. Auto-capturing "the best
    /// recent frame" sounds better and quietly selects for whichever frame the
    /// tracker was most confident about, which is not the same as the frame the
    /// person intended and is a selection effect nobody would see.
    func capture() -> FaceMesh? {
        guard let mesh = latest, mesh.isUsable else { return nil }
        guard let pose = FacePose.from(transform: mesh.transform),
              FacePoseGate.accepts(pose) else { return nil }
        return mesh
    }
}

extension ARFaceCaptureSession: ARSessionDelegate {

    nonisolated func session(_ session: ARSession, didUpdate frame: ARFrame) {}

    nonisolated func session(_ session: ARSession, didUpdate anchors: [ARAnchor]) {
        guard let anchor = anchors.compactMap({ $0 as? ARFaceAnchor }).first else { return }
        // `isTracked` false means ARKit is extrapolating a face it can no
        // longer see. The geometry it returns is a prediction, and a prediction
        // measured in millimetres is exactly the kind of confident wrong answer
        // this codebase exists to refuse.
        guard anchor.isTracked else {
            Task { @MainActor in
                self.latest = nil
                self.liveRefusals = []
                self.state = .tracking(nil)
            }
            return
        }
        let mesh = Self.mesh(from: anchor)
        Task { @MainActor in
            self.latest = mesh
            let pose = FacePose.from(transform: mesh.transform)
            self.liveRefusals = pose.map(FacePoseGate.refusals(for:)) ?? []
            self.state = .tracking(pose)
        }
    }

    nonisolated func session(_ session: ARSession, didFailWithError error: Error) {
        let message = (error as? ARError)?.localizedDescription ?? error.localizedDescription
        Task { @MainActor in self.state = .failed(message) }
    }

    nonisolated func sessionWasInterrupted(_ session: ARSession) {
        Task { @MainActor in
            self.latest = nil
            self.state = .starting
        }
    }

    /// `ARFaceAnchor` → `FaceMesh`. The whole bridge.
    ///
    /// Vertices are copied rather than retained: `ARFaceGeometry`'s buffers are
    /// owned by the frame and are recycled, so holding them means holding a
    /// view of whatever the sensor writes next.
    nonisolated static func mesh(from anchor: ARFaceAnchor) -> FaceMesh {
        let geometry = anchor.geometry
        let vertices = Array(UnsafeBufferPointer(
            start: geometry.vertices.withUnsafeBufferPointer { $0.baseAddress },
            count: geometry.vertices.count))
        let indices = geometry.triangleIndices.map(Int32.init)
        var shapes: [String: Float] = [:]
        for (location, value) in anchor.blendShapes {
            shapes[location.rawValue] = value.floatValue
        }
        return FaceMesh(
            vertices: vertices,
            triangleIndices: indices,
            transform: anchor.transform,
            blendShapes: shapes,
            capturedAt: Date())
    }
}
#endif
