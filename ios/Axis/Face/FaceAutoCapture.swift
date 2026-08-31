import CoreGraphics
import Foundation

/// The small, normalized piece of Vision output needed to decide whether the
/// subject is actually in a repeatable selfie position.
///
/// Keeping this independent of Vision makes the thresholds deterministic and
/// unit-testable. `CameraController` is the adapter that turns a camera frame
/// into this value.
struct FacePositionObservation: Equatable, Sendable {
    let faceCount: Int
    let boundingBox: CGRect?
    let yawDegrees: Double?
    let rollDegrees: Double?
}

/// One user-facing framing instruction. `.good` is the only state that may
/// turn the viewfinder green or advance the automatic shutter.
enum FaceCaptureFramingHint: Equatable, Sendable {
    case noFace
    case multipleFaces
    case center
    case closer
    case back
    case faceForward
    case improveLighting
    case good

    var instruction: String {
        switch self {
        case .noFace: return "Place your face in the frame"
        case .multipleFaces: return "Only one face in the frame"
        case .center: return "Center your face"
        case .closer: return "Move a little closer"
        case .back: return "Move back a little"
        case .faceForward: return "Face the camera straight on"
        case .improveLighting: return "Use clear, even light on your face"
        case .good: return "Position confirmed"
        }
    }
}

/// Combines real face position with the repeatability signal from the saved
/// reference. A first-ever photo can therefore become ready without inventing
/// a reference, while later photos must satisfy both checks.
enum FaceCaptureFraming {
    static let minimumFaceWidth = 0.34
    static let maximumFaceWidth = 0.68
    static let minimumEdgeMargin = 0.01
    static let maximumHorizontalOffset = 0.13
    static let maximumVerticalOffset = 0.16
    static let maximumYawDegrees = 12.0
    static let maximumRollDegrees = 10.0

    static func referenceHint(
        referenceFaceWidth: Double,
        currentFaceWidth: Double
    ) -> Comparability.FramingHint? {
        guard referenceFaceWidth.isFinite,
              currentFaceWidth.isFinite,
              referenceFaceWidth >= minimumFaceWidth,
              referenceFaceWidth <= maximumFaceWidth,
              currentFaceWidth > 0 else { return nil }
        let ratio = currentFaceWidth / referenceFaceWidth
        if ratio > Comparability.warnFramingRatio { return .back }
        if ratio < 1 / Comparability.warnFramingRatio { return .closer }
        return .good
    }

    static func hint(
        position: FacePositionObservation?,
        referenceHint: Comparability.FramingHint?,
        referenceMatchRequired: Bool
    ) -> FaceCaptureFramingHint {
        guard let position, position.faceCount > 0 else { return .noFace }
        guard position.faceCount == 1 else { return .multipleFaces }
        guard let box = position.boundingBox,
              box.width.isFinite, box.height.isFinite,
              box.minX.isFinite, box.minY.isFinite else { return .noFace }

        if abs(position.yawDegrees ?? 0) > maximumYawDegrees
            || abs(position.rollDegrees ?? 0) > maximumRollDegrees {
            return .faceForward
        }

        let edgeMargin = min(box.minX, 1 - box.maxX, box.minY, 1 - box.maxY)
        if edgeMargin < minimumEdgeMargin || box.width > maximumFaceWidth {
            return .back
        }
        if box.width < minimumFaceWidth {
            return .closer
        }

        if abs(box.midX - 0.5) > maximumHorizontalOffset
            || abs(box.midY - 0.5) > maximumVerticalOffset {
            return .center
        }

        if referenceMatchRequired {
            guard let referenceHint else { return .improveLighting }
            switch referenceHint {
            case .closer: return .closer
            case .back: return .back
            case .good: break
            }
        }
        return .good
    }
}

/// The persistence boundary for the review screen, expressed without SwiftUI
/// or image data so its one-save invariant can be tested directly.
///
/// Staging and Retry never emit permission to save. Only the first Submit from
/// a reviewing state returns `true`; further taps are ignored until that save
/// finishes. A failed save returns to review, while a successful one closes the
/// candidate.
struct FaceCaptureReviewFlow: Equatable, Sendable {
    enum State: Equatable, Sendable {
        case camera
        case reviewing
        case submitting
    }

    private(set) var state: State = .camera

    var isSubmitting: Bool { state == .submitting }

    mutating func stage() -> Bool {
        guard state == .camera else { return false }
        state = .reviewing
        return true
    }

    mutating func retry() -> Bool {
        guard state == .reviewing else { return false }
        state = .camera
        return true
    }

    /// `true` is the single permission for the caller to persist the candidate.
    mutating func requestSubmit() -> Bool {
        guard state == .reviewing else { return false }
        state = .submitting
        return true
    }

    mutating func completeSubmit(succeeded: Bool) {
        // A save can finish after navigation has canceled the UI task. Success
        // is authoritative even then: the candidate no longer exists, so the
        // state must return to camera rather than strand a retained view in
        // `.reviewing` with nothing to review.
        if succeeded {
            state = .camera
        } else if state == .submitting {
            state = .reviewing
        }
    }

    mutating func cancelSubmit() {
        guard state == .submitting else { return }
        state = .reviewing
    }
}

/// Debounces the live framing signal before the camera takes a photograph.
///
/// `CameraController` samples the preview periodically, so a single `.good`
/// reading can be a transient frame on the way through the target position.
/// This value type keeps the timing policy independent of AVFoundation and
/// SwiftUI: callers supply a monotonic timestamp and act only on `.capture`.
///
/// After emitting `.capture`, the gate stays latched until `reset()` is called.
/// This prevents a delayed preview sample and a manual shutter tap from
/// producing two review candidates.
struct FaceAutoCaptureGate: Equatable, Sendable {
    enum Update: Equatable, Sendable {
        case notReady
        case stabilizing(goodSamples: Int, requiredSamples: Int)
        case capture
        case latched
    }

    let requiredGoodSamples: Int
    let requiredStableDuration: TimeInterval
    let maximumSampleGap: TimeInterval

    private(set) var isLatched = false
    private(set) var consecutiveGoodSamples = 0

    private var firstGoodSampleAt: TimeInterval?
    private var lastGoodSampleAt: TimeInterval?

    init(
        requiredGoodSamples: Int = 3,
        requiredStableDuration: TimeInterval = 1.0,
        // Live Vision work normally arrives every 0.5s. Allow one delayed
        // sample on a warm/slower phone without turning a continuously green
        // viewfinder into a streak that can never complete.
        maximumSampleGap: TimeInterval = 1.25
    ) {
        precondition(requiredGoodSamples > 0)
        precondition(requiredStableDuration >= 0)
        precondition(maximumSampleGap >= 0)
        self.requiredGoodSamples = requiredGoodSamples
        self.requiredStableDuration = requiredStableDuration
        self.maximumSampleGap = maximumSampleGap
    }

    /// Consumes one preview result.
    ///
    /// `timestamp` must use a monotonic clock, such as
    /// `ProcessInfo.processInfo.systemUptime`; wall-clock changes must not make
    /// a framing streak appear longer or shorter than it was.
    mutating func sample(
        _ hint: FaceCaptureFramingHint?,
        at timestamp: TimeInterval
    ) -> Update {
        guard !isLatched else { return .latched }
        guard timestamp.isFinite else {
            clearStreak()
            return .notReady
        }
        guard case .some(.good) = hint else {
            clearStreak()
            return .notReady
        }

        let continuesStreak: Bool
        if let lastGoodSampleAt {
            let gap = timestamp - lastGoodSampleAt
            continuesStreak = gap >= 0 && gap <= maximumSampleGap
        } else {
            continuesStreak = false
        }

        if continuesStreak {
            consecutiveGoodSamples += 1
        } else {
            consecutiveGoodSamples = 1
            firstGoodSampleAt = timestamp
        }
        lastGoodSampleAt = timestamp

        let stableDuration = timestamp - (firstGoodSampleAt ?? timestamp)
        guard consecutiveGoodSamples >= requiredGoodSamples,
              stableDuration >= requiredStableDuration else {
            return .stabilizing(
                goodSamples: consecutiveGoodSamples,
                requiredSamples: requiredGoodSamples
            )
        }

        isLatched = true
        return .capture
    }

    /// Starts a fresh readiness window, normally after Retry or dismissal.
    mutating func reset() {
        isLatched = false
        clearStreak()
    }

    private mutating func clearStreak() {
        consecutiveGoodSamples = 0
        firstGoodSampleAt = nil
        lastGoodSampleAt = nil
    }
}

/// Whether Axis verified the framing of the exact frame being reviewed.
///
/// This is intentionally separate from `FaceAutoCaptureGate`: the gate works
/// from sampled preview frames, while confirmation must be recomputed from the
/// captured `UIImage` so a stale preview sample cannot approve a moved frame.
enum FaceCaptureReviewConfidence: Equatable, Sendable {
    case confirmed
    case unconfirmed

    init(
        capturedFrameHint: FaceCaptureFramingHint?,
        readinessWasVisible: Bool
    ) {
        // The warning answers the user's actual question: “Did Axis show me
        // that this was ready when I took it?” The captured frame is checked
        // again as a stale-sample safeguard, but that private recheck must not
        // silently erase the warning if no green confirmation was on screen.
        if readinessWasVisible, case .some(.good) = capturedFrameHint {
            self = .confirmed
        } else {
            self = .unconfirmed
        }
    }

    var requiresFramingWarning: Bool {
        self == .unconfirmed
    }

    var warningText: String? {
        guard requiresFramingWarning else { return nil }
        return "Axis couldn't confirm the framing before this photo was taken. Are you sure you want to use it?"
    }
}
