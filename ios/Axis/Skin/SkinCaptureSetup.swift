import Foundation

/// Small, account-private capture metadata, not a face template or a physical
/// distance measurement. Version 1 describes the portrait 3:4 front camera.
struct SkinCaptureSetup: Codable, Equatable, Sendable {
    static let currentVersion = 1
    let version: Int
    let id: UUID
    let createdAt: Date
    let deviceModel: String
    let cameraPosition: String
    let angles: [String: Angle]

    struct Angle: Codable, Equatable, Sendable {
        let centerX: Double
        let centerY: Double
        let faceHeight: Double
        let yawDegrees: Double
        let rollDegrees: Double
        /// Mean face-region luminance in 0...1. Advisory only: exposure,
        /// complexion and actual skin changes can all affect this value.
        let brightness: Double?

        var isValid: Bool {
            [centerX, centerY, faceHeight, yawDegrees, rollDegrees].allSatisfy(\.isFinite)
                && (0.35...0.65).contains(centerX) && (0.3...0.7).contains(centerY)
                && (0.2...0.9).contains(faceHeight) && abs(rollDegrees) <= 8
                && (brightness.map { $0.isFinite && (0...1).contains($0) } ?? true)
        }
    }

    init(deviceModel: String, cameraPosition: String, angles: [String: Angle],
         id: UUID = UUID(), createdAt: Date = Date()) {
        version = Self.currentVersion
        self.id = id
        // The account's ISO-8601 encoding stores whole seconds. Normalize now
        // so the in-memory value is identical after a disk/backup round trip.
        self.createdAt = Date(timeIntervalSince1970: createdAt.timeIntervalSince1970.rounded(.down))
        self.deviceModel = deviceModel
        self.cameraPosition = cameraPosition
        self.angles = angles
    }

    var isValid: Bool {
        guard version == Self.currentVersion, !deviceModel.isEmpty, !cameraPosition.isEmpty,
              angles.count == 3,
              let front = angles["front"], let left = angles["left"], let right = angles["right"],
              angles.values.allSatisfy(\.isValid) else { return false }
        return abs(front.yawDegrees) <= 10 && (12...60).contains(left.yawDegrees)
            && (-60 ... -12).contains(right.yawDegrees)
            && abs(left.yawDegrees + right.yawDegrees) <= 20
    }

    func isCompatible(deviceModel: String, cameraPosition: String) -> Bool {
        isValid && self.deviceModel == deviceModel && self.cameraPosition == cameraPosition
    }
}

/// Compare-and-set avoids a stale scan replacing a setup changed elsewhere.
/// A replacement is committed with the successful reading, never on opening
/// the camera, importing a photo, or requesting a retake.
struct SkinCaptureSetupUpdate: Sendable {
    let setup: SkinCaptureSetup
    let replacingID: UUID?

    static func proposal(existing: SkinCaptureSetup?, deviceModel: String, cameraPosition: String,
                         cameraAngles: [String: SkinCaptureSetup.Angle], relearn: Bool,
                         enabled: Bool) -> Self? {
        guard enabled,
              relearn || existing?.isCompatible(deviceModel: deviceModel, cameraPosition: cameraPosition) != true else { return nil }
        // A missing angle means an import, incomplete scan, or unusable frame.
        let setup = SkinCaptureSetup(deviceModel: deviceModel, cameraPosition: cameraPosition, angles: cameraAngles)
        guard setup.isValid else { return nil }
        return Self(setup: setup, replacingID: existing?.id)
    }

    func applying(to existing: SkinCaptureSetup?) -> SkinCaptureSetup? {
        guard setup.isValid, existing?.id == replacingID else { return existing }
        return setup
    }
}
