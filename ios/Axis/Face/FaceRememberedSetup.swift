import Foundation

enum FaceRememberedSetup {
    /// Broad tolerances intentionally avoid asking for a pixel-perfect match.
    static let distanceRatio = 1.18
    static let sideAngleTolerance = 15.0

    static func angle(from sample: FaceCaptureFrameSample) -> SkinCaptureSetup.Angle? {
        guard sample.position?.faceCount == 1,
              sample.landmarkOverlay != nil, sample.quality.isSharp, sample.quality.isStable,
              let box = sample.position?.boundingBox,
              let yaw = sample.position?.yawDegrees, let roll = sample.position?.rollDegrees else { return nil }
        let angle = SkinCaptureSetup.Angle(centerX: Double(box.midX), centerY: Double(box.midY),
                                          faceHeight: Double(box.height), yawDegrees: yaw,
                                          rollDegrees: roll, brightness: sample.faceBrightness)
        return angle.isValid ? angle : nil
    }

    /// Generic safe framing runs first. Remembered targets then nudge relative
    /// size/height and side angle, but never tighten focus or stillness checks.
    static func correction(for position: FacePositionObservation?, pose: FaceCapturePose,
                           target: SkinCaptureSetup.Angle?) -> FaceCaptureInstruction? {
        guard let target, target.isValid, let box = position?.boundingBox,
              let yaw = position?.yawDegrees else { return nil }
        let dx = Double(box.midX) - target.centerX
        let dy = Double(box.midY) - target.centerY
        if abs(dx) > 0.08 { return dx > 0 ? .moveRight : .moveLeft }
        if abs(dy) > 0.10 { return dy > 0 ? .raisePhone : .lowerPhone }
        let ratio = Double(box.height) / target.faceHeight
        if ratio < 1 / distanceRatio { return .closer }
        if ratio > distanceRatio { return .back }
        // Vision yaw may be quantized. Front remains the normal ±10° gate;
        // side views get a generous ±15° band around their remembered turn.
        if pose != .front {
            let turn = pose == .left ? yaw : -yaw
            let reference = abs(target.yawDegrees)
            if turn < reference - sideAngleTolerance { return pose == .left ? .turnLeft : .turnRight }
            if turn > reference + sideAngleTolerance { return pose == .left ? .easeLeft : .easeRight }
        }
        return nil
    }

    static func lightingReminder(current: Double?, target: SkinCaptureSetup.Angle?) -> String? {
        guard let current, current.isFinite, let baseline = target?.brightness,
              baseline.isFinite, abs(current - baseline) > 0.16 else { return nil }
        return "Lighting looks different. Try your usual spot and light source; auto-capture is still available."
    }
}
