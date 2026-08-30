@preconcurrency import CoreMotion
import CoreVideo
import Foundation
import ImageIO
import Vision

enum BodyLiveFramingState: String, Codable, Hashable, Sendable {
    case scanning
    case ready
    case noBody
    case moveBack
    case moveCloser
    case keepOnePerson
}

struct BodyLiveFramingAssessment: Equatable, Sendable {
    let state: BodyLiveFramingState
    let personCount: Int
    let confidentJointCount: Int
    let checkedAt: Date

    static let scanning = BodyLiveFramingAssessment(
        state: .scanning,
        personCount: 0,
        confidentJointCount: 0,
        checkedAt: .distantPast
    )

    var instruction: String {
        switch state {
        case .scanning: "finding body"
        case .ready: "full body ✓"
        case .noBody: "step into guide"
        case .moveBack: "move back"
        case .moveCloser: "move closer"
        case .keepOnePerson: "one person only"
        }
    }
}

/// Throttled Vision work shared by AVCapture and ARKit live previews. Live
/// results guide framing but the saved post-capture quality gate remains the
/// authoritative accept/retake decision.
final class BodyLivePoseAnalyzer: @unchecked Sendable {
    private let queue = DispatchQueue(label: "axis.body.live-pose", qos: .userInitiated)
    private let lock = NSLock()
    private var isAnalyzing = false
    private var lastSubmission = Date.distantPast

    func submit(
        pixelBuffer: CVPixelBuffer,
        orientation: CGImagePropertyOrientation = .right,
        completion: @escaping @Sendable (BodyLiveFramingAssessment) -> Void
    ) {
        lock.lock()
        let now = Date()
        guard !isAnalyzing, now.timeIntervalSince(lastSubmission) >= 0.65 else {
            lock.unlock()
            return
        }
        isAnalyzing = true
        lastSubmission = now
        lock.unlock()

        queue.async { [weak self] in
            let result = Self.analyze(pixelBuffer: pixelBuffer, orientation: orientation)
            self?.lock.lock()
            self?.isAnalyzing = false
            self?.lock.unlock()
            completion(result)
        }
    }

    private static func analyze(
        pixelBuffer: CVPixelBuffer,
        orientation: CGImagePropertyOrientation
    ) -> BodyLiveFramingAssessment {
        let request = VNDetectHumanBodyPoseRequest()
        do {
            try VNImageRequestHandler(
                cvPixelBuffer: pixelBuffer,
                orientation: orientation,
                options: [:]
            ).perform([request])
        } catch {
            return .scanning
        }

        let observations = request.results ?? []
        guard let primary = observations.max(by: { $0.confidence < $1.confidence }) else {
            return BodyLiveFramingAssessment(
                state: .noBody,
                personCount: 0,
                confidentJointCount: 0,
                checkedAt: Date()
            )
        }
        let points = primary.availableJointNames.compactMap { name -> VNRecognizedPoint? in
            guard let point = try? primary.recognizedPoint(name),
                  point.confidence >= 0.18 else { return nil }
            return point
        }
        let head = (try? primary.recognizedPoint(.nose)).flatMap {
            $0.confidence >= 0.18 ? $0 : nil
        }
        let ankleNames: [VNHumanBodyPoseObservation.JointName] = [.leftAnkle, .rightAnkle]
        let ankles = ankleNames.compactMap { name -> VNRecognizedPoint? in
            guard let point = try? primary.recognizedPoint(name),
                  point.confidence >= 0.18 else { return nil }
            return point
        }

        let state: BodyLiveFramingState
        if observations.count > 1 {
            state = .keepOnePerson
        } else if head == nil || ankles.isEmpty
                    || (head?.location.y ?? 1) > 0.975
                    || (ankles.map(\.location.y).min() ?? 0) < 0.018 {
            state = .moveBack
        } else if let minY = points.map(\.location.y).min(),
                  let maxY = points.map(\.location.y).max(),
                  maxY - minY < 0.40 {
            state = .moveCloser
        } else {
            state = .ready
        }
        return BodyLiveFramingAssessment(
            state: state,
            personCount: observations.count,
            confidentJointCount: points.count,
            checkedAt: Date()
        )
    }
}

struct BodyCaptureSensorEvidence: Codable, Hashable, Sendable {
    var deviceRollDegrees: Double?
    var deviceMotionScore: Double?
    var depthFiniteFraction: Double?
    var depthMediumOrHighConfidenceFraction: Double?
    var trackingState: String?
    var liveFramingState: BodyLiveFramingState?

    static let unavailable = BodyCaptureSensorEvidence()
}

@MainActor
final class BodyCaptureMotionMonitor: ObservableObject {
    @Published private(set) var deviceRollDegrees: Double?
    @Published private(set) var motionScore: Double?

    private let manager = CMMotionManager()
    private let queue: OperationQueue = {
        let queue = OperationQueue()
        queue.name = "axis.body.motion"
        queue.qualityOfService = .userInitiated
        queue.maxConcurrentOperationCount = 1
        return queue
    }()

    var isLevel: Bool {
        guard let deviceRollDegrees else { return true }
        return abs(deviceRollDegrees) <= 5
    }

    var isStill: Bool {
        guard let motionScore else { return true }
        return motionScore <= 0.24
    }

    func start() {
        guard manager.isDeviceMotionAvailable, !manager.isDeviceMotionActive else { return }
        manager.deviceMotionUpdateInterval = 0.1
        manager.startDeviceMotionUpdates(
            using: .xArbitraryCorrectedZVertical,
            to: queue
        ) { [weak self] motion, _ in
            guard let motion else { return }
            let roll = atan2(motion.gravity.x, -motion.gravity.y) * 180 / .pi
            let rotation = hypot(
                hypot(motion.rotationRate.x, motion.rotationRate.y),
                motion.rotationRate.z
            )
            let acceleration = hypot(
                hypot(motion.userAcceleration.x, motion.userAcceleration.y),
                motion.userAcceleration.z
            )
            let score = min(1, rotation / 1.2 + acceleration * 2.5)
            Task { @MainActor in
                self?.deviceRollDegrees = roll
                self?.motionScore = score
            }
        }
    }

    func stop() {
        manager.stopDeviceMotionUpdates()
        deviceRollDegrees = nil
        motionScore = nil
    }
}
