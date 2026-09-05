import Foundation
import CoreGraphics

enum FaceCapturePose: String, Equatable, Sendable {
    case front, left, right
}

/// A single actionable correction, shared by the visible coach and shutter.
enum FaceCaptureInstruction: Equatable, Sendable {
    case findFace, oneFace, moveLeft, moveRight, raisePhone, lowerPhone
    case closer, back, levelHead, faceForward, turnLeft, turnRight
    case easeLeft, easeRight, lighting, holdStill, focusing, ready

    var title: String {
        switch self {
        case .findFace: return "Place your face in the oval"
        case .oneFace: return "Keep only your face in view"
        case .moveLeft: return "Slide your face left"
        case .moveRight: return "Slide your face right"
        case .raisePhone: return "Raise your phone a little"
        case .lowerPhone: return "Lower your phone a little"
        case .closer: return "Bring your phone closer"
        case .back: return "Move your phone farther away"
        case .levelHead: return "Keep your eyes level"
        case .faceForward: return "Turn your nose toward the camera"
        case .turnLeft: return "Turn a little more to your left"
        case .turnRight: return "Turn a little more to your right"
        case .easeLeft, .easeRight: return "Come back slightly"
        case .lighting: return "Find brighter, even light"
        case .holdStill: return "That's the spot. Hold still"
        case .focusing: return "Hold there. Camera is focusing"
        case .ready: return "Perfect. Hold still"
        }
    }

    var detail: String {
        switch self {
        case .findFace, .oneFace: return "Keep your whole face visible inside the oval."
        case .moveLeft, .moveRight: return "Shift your head and shoulders together. Keep your nose pointing the same way and the phone still."
        case .raisePhone, .lowerPhone: return "Move the phone up or down; keep your head still."
        case .closer, .back: return "Keep your head still and adjust the phone's distance."
        case .levelHead: return "Gently straighten your head; don't tip it sideways."
        case .faceForward: return "Keep the phone in front of you, at eye level."
        case .turnLeft: return "Keep your shoulders and phone still. Turn your nose toward your LEFT shoulder; moving only your eyes does not count."
        case .turnRight: return "Keep your shoulders and phone still. Turn your nose toward your RIGHT shoulder; moving only your eyes does not count."
        case .easeLeft: return "You've turned too far left. Turn slightly toward the camera."
        case .easeRight: return "You've turned too far right. Turn slightly toward the camera."
        case .lighting: return "Face a light source so both cheeks are clearly visible."
        case .holdStill, .focusing: return "The photo will take automatically when you're ready."
        case .ready: return "Let the ring fill. We'll take the photo automatically."
        }
    }

    /// Position → distance → angle → hold. Only the current step asks for work.
    var step: Int {
        switch self {
        case .findFace, .oneFace, .moveLeft, .moveRight, .raisePhone, .lowerPhone: return 0
        case .closer, .back: return 1
        case .levelHead, .faceForward, .turnLeft, .turnRight, .easeLeft, .easeRight: return 2
        case .lighting, .holdStill, .focusing, .ready: return 3
        }
    }

    var framingHint: FaceCaptureFramingHint {
        switch self {
        case .findFace: return .noFace
        case .oneFace: return .multipleFaces
        case .moveLeft: return .moveLeft
        case .moveRight: return .moveRight
        case .raisePhone: return .raisePhone
        case .lowerPhone: return .lowerPhone
        case .closer: return .closer
        case .back: return .back
        case .levelHead, .faceForward, .turnLeft, .turnRight, .easeLeft, .easeRight: return .faceForward
        case .lighting: return .improveLighting
        case .holdStill: return .holdStill
        case .focusing: return .focus
        case .ready: return .good
        }
    }

    var isPositioned: Bool { self == .holdStill || self == .focusing || self == .ready }
}

enum FaceCaptureGuidance {
    static let minimumSideYaw = 12.0
    static let maximumSideYaw = 60.0
    static let maximumSideDifference = 20.0
    static let horizontalTolerance = 0.07
    static let verticalTolerance = 0.09

    /// Vision coordinates are unmirrored and have a bottom-left origin. The
    /// user sees a mirror: a high source x needs a visible move to the right.
    static func positioning(
        _ position: FacePositionObservation?,
        pose: FaceCapturePose,
        firstSideYaw: Double? = nil,
        frontFaceHeight: Double? = nil
    ) -> FaceCaptureInstruction {
        guard let position, position.faceCount > 0 else { return .findFace }
        guard position.faceCount == 1 else { return .oneFace }
        guard let box = position.boundingBox,
              [box.minX, box.minY, box.width, box.height].allSatisfy({ $0.isFinite }),
              box.width > 0, box.height > 0 else { return .findFace }

        // A very large face needs more room. A face clipped at only one edge
        // usually needs centering, otherwise "farther" and "closer" can loop.
        if box.width > 0.85 || box.height > 0.93 { return .back }
        let dx = Double(box.midX - 0.5)
        let dy = Double(box.midY - 0.5)
        if abs(dx) / horizontalTolerance >= abs(dy) / verticalTolerance,
           abs(dx) > horizontalTolerance {
            return dx > 0 ? .moveRight : .moveLeft
        }
        if abs(dy) > verticalTolerance { return dy > 0 ? .raisePhone : .lowerPhone }
        if abs(dx) > horizontalTolerance { return dx > 0 ? .moveRight : .moveLeft }

        if min(box.minX, 1 - box.maxX, box.minY, 1 - box.maxY) < 0.035 { return .back }

        if pose != .front, let frontFaceHeight, frontFaceHeight.isFinite,
           frontFaceHeight > 0, frontFaceHeight < 0.93 {
            // Yaw narrows the face without changing camera distance. Match
            // its height to the captured front frame instead of chasing width.
            let ratio = Double(box.height) / frontFaceHeight
            if ratio < 1 / 1.15 { return .closer }
            if ratio > 1.15 { return .back }
        } else {
            if box.width < 0.38 { return .closer }
            if box.width > 0.56 { return .back }
        }

        return angle(position, pose: pose, firstSideYaw: firstSideYaw)
    }

    static func angle(
        _ position: FacePositionObservation?,
        pose: FaceCapturePose,
        firstSideYaw: Double? = nil
    ) -> FaceCaptureInstruction {
        guard let position, position.faceCount == 1,
              let yaw = position.yawDegrees, let roll = position.rollDegrees,
              yaw.isFinite, roll.isFinite else { return .faceForward }
        guard abs(roll) <= 8 else { return .levelHead }
        if pose == .front { return abs(yaw) <= 10 ? .ready : .faceForward }

        var minimum = minimumSideYaw
        var maximum = maximumSideYaw
        if pose == .right {
            guard let firstSideYaw, firstSideYaw.isFinite,
                  (minimumSideYaw...maximumSideYaw).contains(firstSideYaw) else {
                return .faceForward
            }
            minimum = max(minimum, firstSideYaw - maximumSideDifference)
            maximum = min(maximum, firstSideYaw + maximumSideDifference)
        }
        // Positive yaw corresponds to the user's left in the unmirrored
        // camera buffer. Accept the ±45° buckets reported by Vision.
        let amount = pose == .left ? yaw : -yaw
        if amount < minimum { return pose == .left ? .turnLeft : .turnRight }
        if amount > maximum { return pose == .left ? .easeLeft : .easeRight }
        return .ready
    }

    static func instruction(
        for sample: FaceCaptureFrameSample?,
        pose: FaceCapturePose,
        firstSideYaw: Double? = nil,
        frontFaceHeight: Double? = nil,
        rememberedAngle: SkinCaptureSetup.Angle? = nil
    ) -> FaceCaptureInstruction {
        let correction = positioning(sample?.position, pose: pose,
                                     firstSideYaw: firstSideYaw, frontFaceHeight: frontFaceHeight)
        guard correction == .ready else { return correction }
        if let correction = FaceRememberedSetup.correction(for: sample?.position, pose: pose,
                                                           target: rememberedAngle) {
            return correction
        }
        // A confident face detection is still required, but the person no
        // longer has to match a frozen arrangement of eyes, nose, and mouth.
        guard let sample, sample.landmarkOverlay != nil else { return .lighting }
        guard sample.quality.isStable else { return .holdStill }
        guard sample.quality.isSharp else { return .focusing }
        return .ready
    }
}

/// Prevent text from bouncing between competing corrections every frame.
/// Readiness and loss of the face are immediate; movement instructions settle
/// over two observations. The shutter always consumes the raw instruction.
struct FaceGuidanceFeedback {
    private(set) var instruction: FaceCaptureInstruction = .findFace
    private var pending: FaceCaptureInstruction?

    mutating func update(_ next: FaceCaptureInstruction) {
        if next == .ready || next == .findFace || next == .oneFace
            || instruction == .ready || instruction == .findFace || pending == next {
            instruction = next
        }
        pending = next
    }
}
