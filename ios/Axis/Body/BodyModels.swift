import ARKit
import Darwin
import Foundation

enum BodyCaptureKind: String, CaseIterable, Codable, Identifiable, Hashable {
    case photos
    case fullScan

    var id: String { rawValue }

    var title: String {
        switch self {
        case .photos: "Progress photos"
        case .fullScan: "Full body scan"
        }
    }

    var detail: String {
        switch self {
        case .photos:
            "A fast guided front and back photo set."
        case .fullScan:
            BodyCaptureCapabilities.supportsSceneDepth
                ? "LiDAR depth plus guided front, side, and back views."
                : "Camera-guided front, side, and back views."
        }
    }

    var icon: String {
        switch self {
        case .photos: "camera.fill"
        case .fullScan: "viewfinder"
        }
    }

    var orientations: [BodyOrientation] {
        switch self {
        case .photos: [.front, .back]
        case .fullScan: [.front, .side, .back]
        }
    }

    var preparationTitle: String {
        switch self {
        case .photos: "Prepare your photos"
        case .fullScan: "Prepare your scan"
        }
    }
}

enum BodyOrientation: CaseIterable, Codable, Identifiable, Hashable {
    case front
    case side
    case back

    var id: String { label }

    var label: String {
        switch self {
        case .front: "front"
        case .side: "side"
        case .back: "back"
        }
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let label = try? container.decode(String.self) {
            switch label {
            case "front": self = .front
            case "side": self = .side
            case "back": self = .back
            default:
                throw DecodingError.dataCorruptedError(
                    in: container,
                    debugDescription: "Unknown Body orientation: \(label)"
                )
            }
            return
        }

        // Schema v1 encoded the enum's declaration-order integer. Keep that
        // reader so captures made by early development builds still open.
        switch try container.decode(Int.self) {
        case 0: self = .front
        case 1: self = .side
        case 2: self = .back
        default:
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Unknown legacy Body orientation"
            )
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(label)
    }
}

/// Describes the data acquisition route, not a measurement-accuracy claim.
/// A saved LiDAR route contains a depth map for every held view.
enum BodyCaptureRoute: String, Codable, Hashable {
    case progressPhotos
    case cameraGuided
    case lidarDepth

    var title: String {
        switch self {
        case .progressPhotos: "Progress photos"
        case .cameraGuided: "Camera guided"
        case .lidarDepth: "LiDAR assisted"
        }
    }

    var detail: String {
        switch self {
        case .progressPhotos:
            "High-resolution front and back photos"
        case .cameraGuided:
            "RGB views with camera calibration"
        case .lidarDepth:
            "RGB, depth, confidence, and camera calibration"
        }
    }
}

enum BodyCaptureCapabilities {
    static var supportsSceneDepth: Bool {
        ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth)
    }

    static func intendedRoute(for kind: BodyCaptureKind) -> BodyCaptureRoute {
        switch kind {
        case .photos:
            .progressPhotos
        case .fullScan:
            supportsSceneDepth ? .lidarDepth : .cameraGuided
        }
    }
}

/// One frame waiting to be persisted. Depth samples are float32 metres in
/// image-aligned row-major order; confidence samples use ARKit's UInt8 levels.
struct BodyCapturedFrame {
    let orientation: BodyOrientation
    let jpegData: Data
    /// Dimensions of the encoded, portrait-oriented JPEG shown in the app.
    let pixelWidth: Int
    let pixelHeight: Int
    /// ARKit calibration refers to the unrotated sensor image. Preserve that
    /// geometry separately so future analysis never guesses how RGB and depth
    /// were aligned.
    var nativePixelWidth: Int?
    var nativePixelHeight: Int?
    var displayRotationDegreesClockwise: Int?
    var capturedAt: Date = Date()
    var arTimestamp: TimeInterval?
    var trackingState: String?
    var quality: BodyCaptureQualityResult?
    var cameraIntrinsics: [Float]?
    var cameraTransform: [Float]?
    var depthData: Data?
    var depthConfidenceData: Data?
    var depthWidth: Int?
    var depthHeight: Int?
    var depthFiniteFraction: Double?
    var depthMediumOrHighConfidenceFraction: Double?
}

struct BodyCaptureDraft {
    let kind: BodyCaptureKind
    let route: BodyCaptureRoute
    let heightCentimeters: Double?
    let frames: [BodyCapturedFrame]
}

struct BodyStoredFrame: Codable, Identifiable, Hashable {
    let id: UUID
    let orientation: BodyOrientation
    let imageFileName: String
    let thumbnailFileName: String
    let pixelWidth: Int
    let pixelHeight: Int
    let nativePixelWidth: Int?
    let nativePixelHeight: Int?
    let displayRotationDegreesClockwise: Int?
    let capturedAt: Date?
    let arTimestamp: TimeInterval?
    let trackingState: String?
    let quality: BodyCaptureQualityResult?
    let cameraIntrinsics: [Float]?
    let cameraTransform: [Float]?
    let depthFileName: String?
    let depthConfidenceFileName: String?
    let depthWidth: Int?
    let depthHeight: Int?
}

struct BodyScanSession: Codable, Identifiable, Hashable {
    let id: UUID
    let createdAt: Date
    let kind: BodyCaptureKind
    let route: BodyCaptureRoute
    let heightCentimeters: Double?
    let frames: [BodyStoredFrame]
    /// Hardware model captured with the source session (for example
    /// `iPhone14,7`). This is device-class provenance, not a personal device
    /// identifier. It remains optional for captures created before schema 4.
    var captureDeviceIdentifier: String?
    /// Versioned analysis evidence. UI code must only read
    /// `eligibleEstimates`; candidates remain private engineering evidence
    /// until an exact route/version validation claim exists.
    var analysis: BodySessionAnalysisResult?

    var hasDepth: Bool {
        !frames.isEmpty && frames.allSatisfy { $0.depthFileName != nil }
    }

    func frame(for orientation: BodyOrientation) -> BodyStoredFrame? {
        frames.first { $0.orientation == orientation }
    }
}

enum BodyCaptureDevice {
    /// Returns Apple's non-personal hardware class (for example `iPhone14,7`)
    /// so later comparisons never guess which sensor class produced a frame.
    static var hardwareIdentifier: String {
        var systemInfo = utsname()
        uname(&systemInfo)
        let mirror = Mirror(reflecting: systemInfo.machine)
        let bytes = mirror.children.compactMap { child -> UInt8? in
            guard let value = child.value as? Int8, value != 0 else { return nil }
            return UInt8(bitPattern: value)
        }
        return String(bytes: bytes, encoding: .utf8) ?? "unknown"
    }
}
