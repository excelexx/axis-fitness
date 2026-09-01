@preconcurrency import CoreMotion
import CoreGraphics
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
    case centerBody
    case matchGuide
    case holdStill
    case improveFocus
    case keepOnePerson
}

/// A confidence-filtered Vision joint in the upright preview coordinate space.
/// Vision's origin is at the lower-left; projection into SwiftUI happens at
/// render time so the same pose follows both aspect-fit and aspect-fill camera
/// previews without carrying view dimensions through the analysis pipeline.
struct BodyLivePosePoint: Equatable, Sendable {
    let landmark: BodyPoseLandmarkID
    let normalizedX: Double
    let normalizedY: Double
    let confidence: Double

    var normalizedLocation: CGPoint {
        CGPoint(x: normalizedX, y: normalizedY)
    }
}

struct BodyLivePoseSnapshot: Equatable, Sendable {
    static let minimumDisplayConfidence = 0.30

    let points: [BodyLivePosePoint]
    /// Width divided by height after applying the Vision image orientation.
    let orientedImageAspectRatio: Double

    func point(
        for landmark: BodyPoseLandmarkID,
        minimumConfidence: Double = minimumDisplayConfidence
    ) -> BodyLivePosePoint? {
        points.first {
            $0.landmark == landmark && $0.confidence >= minimumConfidence
        }
    }

    /// Whether the overlay has a complete top-to-bottom chain. A handful of
    /// upper-body joints is enough to draw useful feedback, but not enough to
    /// fade the full-body positioning target away.
    func hasCompleteDisplayPose(for orientation: BodyOrientation) -> Bool {
        let visible = Set(points.lazy.filter {
            $0.confidence >= Self.minimumDisplayConfidence
        }.map(\.landmark))
        guard visible.contains(.nose),
              visible.contains(.neck),
              visible.contains(.root) else { return false }

        switch orientation {
        case .front, .back:
            return visible.isSuperset(of: [
                .leftShoulder, .rightShoulder,
                .leftHip, .rightHip,
                .leftKnee, .rightKnee,
                .leftAnkle, .rightAnkle,
            ])
        case .side:
            let hasShoulder = visible.contains(.leftShoulder)
                || visible.contains(.rightShoulder)
            let hasHip = visible.contains(.leftHip) || visible.contains(.rightHip)
            let hasKnee = visible.contains(.leftKnee) || visible.contains(.rightKnee)
            let hasAnkle = visible.contains(.leftAnkle) || visible.contains(.rightAnkle)
            return hasShoulder && hasHip && hasKnee && hasAnkle
        }
    }
}

enum BodyLivePoseProjectionMode: Equatable, Sendable {
    case aspectFit
    case aspectFill
}

/// Projects upright Vision coordinates into the same visible rectangle used
/// by the camera preview. Progress Photos preserve the complete camera image
/// with aspect-fit; ARKit fills the viewport and crops equally around center.
enum BodyLivePoseProjection {
    static func renderedRect(
        imageAspectRatio: Double,
        viewportSize: CGSize,
        mode: BodyLivePoseProjectionMode
    ) -> CGRect? {
        guard imageAspectRatio.isFinite,
              imageAspectRatio > 0,
              viewportSize.width > 0,
              viewportSize.height > 0 else { return nil }

        let sourceWidth = CGFloat(imageAspectRatio)
        let fitScale = min(viewportSize.width / sourceWidth, viewportSize.height)
        let fillScale = max(viewportSize.width / sourceWidth, viewportSize.height)
        let scale = mode == .aspectFit ? fitScale : fillScale
        let renderedSize = CGSize(width: sourceWidth * scale, height: scale)
        return CGRect(
            x: (viewportSize.width - renderedSize.width) / 2,
            y: (viewportSize.height - renderedSize.height) / 2,
            width: renderedSize.width,
            height: renderedSize.height
        )
    }

    static func point(
        _ point: BodyLivePosePoint,
        imageAspectRatio: Double,
        viewportSize: CGSize,
        mode: BodyLivePoseProjectionMode
    ) -> CGPoint? {
        guard point.normalizedX.isFinite,
              point.normalizedY.isFinite,
              (0 ... 1).contains(point.normalizedX),
              (0 ... 1).contains(point.normalizedY),
              let renderedRect = renderedRect(
                imageAspectRatio: imageAspectRatio,
                viewportSize: viewportSize,
                mode: mode
              ) else { return nil }

        return CGPoint(
            x: renderedRect.minX + CGFloat(point.normalizedX) * renderedRect.width,
            // Vision is lower-left based; SwiftUI is upper-left based.
            y: renderedRect.minY + CGFloat(1 - point.normalizedY) * renderedRect.height
        )
    }
}

struct BodyLiveFramingAssessment: Equatable, Sendable {
    let state: BodyLiveFramingState
    let personCount: Int
    let confidentJointCount: Int
    let alignmentScore: Double
    let sharpnessScore: Double?
    let stableSampleCount: Int
    let expectedOrientation: BodyOrientation?
    let checkedAt: Date
    /// The exact live pose used to produce this framing assessment. Keeping it
    /// on the assessment prevents a second Vision request just for decoration.
    let pose: BodyLivePoseSnapshot?

    init(
        state: BodyLiveFramingState,
        personCount: Int,
        confidentJointCount: Int,
        alignmentScore: Double,
        sharpnessScore: Double?,
        stableSampleCount: Int,
        expectedOrientation: BodyOrientation?,
        checkedAt: Date,
        pose: BodyLivePoseSnapshot? = nil
    ) {
        self.state = state
        self.personCount = personCount
        self.confidentJointCount = confidentJointCount
        self.alignmentScore = alignmentScore
        self.sharpnessScore = sharpnessScore
        self.stableSampleCount = stableSampleCount
        self.expectedOrientation = expectedOrientation
        self.checkedAt = checkedAt
        self.pose = pose
    }

    static let scanning = BodyLiveFramingAssessment(
        state: .scanning,
        personCount: 0,
        confidentJointCount: 0,
        alignmentScore: 0,
        sharpnessScore: nil,
        stableSampleCount: 0,
        expectedOrientation: nil,
        checkedAt: .distantPast
    )

    var instruction: String {
        switch state {
        case .scanning: "finding body"
        case .ready: "full body ✓"
        case .noBody: "step into guide"
        case .moveBack: "move back"
        case .moveCloser: "move closer"
        case .centerBody: "center in outline"
        case .matchGuide: "match the outline"
        case .holdStill: "hold still"
        case .improveFocus: "hold still · focusing"
        case .keepOnePerson: "one person only"
        }
    }

    var isCaptureConfirmed: Bool { state == .ready }
}

/// Vision's anatomical left/right labels provide affirmative front-vs-back
/// evidence: when facing the camera, a person's anatomical left appears on the
/// viewer's right; from behind it appears on the viewer's left.
enum BodyLiveOrientationGate {
    static func matches(
        requested: BodyOrientation,
        axialWidth: Double,
        leftShoulderX: Double?,
        rightShoulderX: Double?,
        leftHipX: Double?,
        rightHipX: Double?,
        frontalFaceVisible: Bool
    ) -> Bool {
        guard axialWidth.isFinite else { return false }
        switch requested {
        case .side:
            return axialWidth <= 0.155
        case .front:
            guard axialWidth >= 0.155, frontalFaceVisible,
                  let leftShoulderX, let rightShoulderX,
                  let leftHipX, let rightHipX else { return false }
            return leftShoulderX > rightShoulderX
                && leftHipX > rightHipX
        case .back:
            guard axialWidth >= 0.155, !frontalFaceVisible,
                  let leftShoulderX, let rightShoulderX,
                  let leftHipX, let rightHipX else { return false }
            return leftShoulderX < rightShoulderX
                && leftHipX < rightHipX
        }
    }
}

/// Pure policy boundary used by the Body UI before either the manual or
/// automatic shutter can fire. Keeping every required signal here prevents a
/// future UI refactor from accidentally checking pose but ignoring motion,
/// level, focus/sharpness, or required LiDAR readiness.
enum BodyAutomaticShutterEligibility {
    /// Live Vision runs roughly every 280 ms. A result older than this no
    /// longer describes the frame at the shutter, even if its prior state was
    /// ready. This also makes the three-second manual countdown fail closed if
    /// video delivery stalls.
    static let maximumAssessmentAge: TimeInterval = 0.8

    static func isEligible(
        assessment: BodyLiveFramingAssessment,
        cameraReady: Bool,
        trackingIsNormal: Bool,
        deviceIsLevel: Bool,
        deviceIsStill: Bool,
        depthIsRequired: Bool,
        depthIsReady: Bool,
        now: Date = Date()
    ) -> Bool {
        let assessmentAge = now.timeIntervalSince(assessment.checkedAt)
        return cameraReady
            && trackingIsNormal
            && assessmentAge >= 0
            && assessmentAge <= maximumAssessmentAge
            && assessment.isCaptureConfirmed
            && assessment.alignmentScore >= BodyLiveGeometryGate.minimumAlignmentScore
            && (assessment.sharpnessScore ?? 0) >= 0.014
            && assessment.stableSampleCount >= 4
            && deviceIsLevel
            && deviceIsStill
            && (!depthIsRequired || depthIsReady)
    }
}

/// One policy for both the live LiDAR indicator and saved-frame acceptance.
/// Confidence maps are optional in ARKit; when one is supplied it must meet
/// the same medium/high-coverage floor used by the post-capture quality gate.
enum BodyDepthCaptureReadinessGate {
    static let minimumFiniteDepthFraction = 0.55
    static let minimumMediumOrHighConfidenceFraction = 0.35

    static func isReady(
        finiteDepthFraction: Double?,
        mediumOrHighConfidenceFraction: Double?
    ) -> Bool {
        guard let finiteDepthFraction,
              finiteDepthFraction.isFinite,
              finiteDepthFraction >= minimumFiniteDepthFraction else { return false }
        guard let mediumOrHighConfidenceFraction else { return true }
        return mediumOrHighConfidenceFraction.isFinite
            && mediumOrHighConfidenceFraction >= minimumMediumOrHighConfidenceFraction
    }
}

/// Geometry thresholds shared by the green outline and the shutter. The state
/// can never say "ready" for a pose that the shutter policy will reject.
enum BodyLiveGeometryGate {
    // Keep the person close to the repeatable guide without requiring
    // pixel-perfect placement. The wider scales below add a small amount of
    // hand-held tolerance while this score keeps pose completeness strict.
    // Blur, motion, orientation, and saved-frame quality remain unchanged.
    static let minimumAlignmentScore = 0.72
    private static let targetBodyHeight = 0.78
    private static let bodyHeightScale = 0.16
    private static let targetCenterX = 0.5
    private static let centerScale = 0.10

    static func score(
        bodyHeight: Double?,
        centerX: Double?,
        completenessScore: Double,
        orientationMatches: Bool
    ) -> Double {
        let scaleScore = bodyHeight.map {
            max(0, 1 - abs($0 - targetBodyHeight) / bodyHeightScale)
        } ?? 0
        let centerScore = centerX.map {
            max(0, 1 - abs($0 - targetCenterX) / centerScale)
        } ?? 0
        return min(
            scaleScore,
            centerScore,
            min(max(completenessScore, 0), 1),
            orientationMatches ? 1 : 0
        )
    }

    static func state(
        bodyHeight: Double?,
        centerX: Double?,
        completenessScore: Double,
        orientationMatches: Bool
    ) -> BodyLiveFramingState {
        guard let bodyHeight else { return .matchGuide }
        let allowedHeightDelta = bodyHeightScale * (1 - minimumAlignmentScore)
        if bodyHeight < targetBodyHeight - allowedHeightDelta { return .moveCloser }
        if bodyHeight > targetBodyHeight + allowedHeightDelta { return .moveBack }

        guard let centerX else { return .matchGuide }
        let allowedCenterDelta = centerScale * (1 - minimumAlignmentScore)
        if abs(centerX - targetCenterX) > allowedCenterDelta { return .centerBody }
        guard completenessScore >= minimumAlignmentScore,
              orientationMatches else { return .matchGuide }
        return .holdStill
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
    private var previousPoints: [BodyPoseLandmarkID: CGPoint] = [:]
    private var previousSampleUptime: TimeInterval?
    private var consecutiveStableSamples = 0
    private var expectedOrientation: BodyOrientation = .front
    private var lastAnalyzedOrientation: BodyOrientation?
    private var generation: UInt64 = 0

    private static let minimumSharpness = 0.014
    private static let maximumJointMovement = 0.012
    private static let requiredStableSamples = 4

    @discardableResult
    func setExpectedOrientation(_ orientation: BodyOrientation) -> UInt64 {
        lock.lock()
        generation &+= 1
        expectedOrientation = orientation
        let currentGeneration = generation
        // Enqueue while holding the same lock submit() must acquire. Once a
        // submit can observe this generation, the serialized reset is already
        // ahead of its analysis block on `queue`.
        scheduleStabilityReset()
        lock.unlock()
        return currentGeneration
    }

    /// Invalidates any Vision result still in flight during a camera
    /// stop/restart, even when the next view has the same orientation.
    @discardableResult
    func invalidate() -> UInt64 {
        lock.lock()
        generation &+= 1
        let currentGeneration = generation
        scheduleStabilityReset()
        lock.unlock()
        return currentGeneration
    }

    private func scheduleStabilityReset() {
        queue.async { [weak self] in
            guard let self else { return }
            self.previousPoints = [:]
            self.previousSampleUptime = nil
            self.consecutiveStableSamples = 0
            self.lastAnalyzedOrientation = nil
        }
    }

    func submit(
        pixelBuffer: CVPixelBuffer,
        orientation: CGImagePropertyOrientation = .right,
        completion: @escaping @Sendable (BodyLiveFramingAssessment, UInt64) -> Void
    ) {
        lock.lock()
        let now = Date()
        guard !isAnalyzing, now.timeIntervalSince(lastSubmission) >= 0.28 else {
            lock.unlock()
            return
        }
        isAnalyzing = true
        lastSubmission = now
        let requestedOrientation = expectedOrientation
        let requestedGeneration = generation
        lock.unlock()

        queue.async { [weak self] in
            guard let self else { return }
            let result = self.analyze(
                pixelBuffer: pixelBuffer,
                orientation: orientation,
                expectedOrientation: requestedOrientation
            )
            self.lock.lock()
            self.isAnalyzing = false
            self.lock.unlock()
            completion(result, requestedGeneration)
        }
    }

    private func analyze(
        pixelBuffer: CVPixelBuffer,
        orientation: CGImagePropertyOrientation,
        expectedOrientation: BodyOrientation
    ) -> BodyLiveFramingAssessment {
        if lastAnalyzedOrientation != expectedOrientation {
            lastAnalyzedOrientation = expectedOrientation
            previousPoints = [:]
            previousSampleUptime = nil
            consecutiveStableSamples = 0
        }
        let request = VNDetectHumanBodyPoseRequest()
        let faceRequest = VNDetectFaceRectanglesRequest()
        do {
            try VNImageRequestHandler(
                cvPixelBuffer: pixelBuffer,
                orientation: orientation,
                options: [:]
            ).perform([request, faceRequest])
        } catch {
            consecutiveStableSamples = 0
            return BodyLiveFramingAssessment(
                state: .scanning,
                personCount: 0,
                confidentJointCount: 0,
                alignmentScore: 0,
                sharpnessScore: nil,
                stableSampleCount: 0,
                expectedOrientation: expectedOrientation,
                checkedAt: Date()
            )
        }

        let observations = request.results ?? []
        guard let primary = observations.max(by: { $0.confidence < $1.confidence }) else {
            consecutiveStableSamples = 0
            previousPoints = [:]
            previousSampleUptime = nil
            return BodyLiveFramingAssessment(
                state: .noBody,
                personCount: 0,
                confidentJointCount: 0,
                alignmentScore: 0,
                sharpnessScore: nil,
                stableSampleCount: 0,
                expectedOrientation: expectedOrientation,
                checkedAt: Date()
            )
        }
        let points = primary.availableJointNames.compactMap { name -> VNRecognizedPoint? in
            guard let point = try? primary.recognizedPoint(name),
                  point.confidence >= 0.30 else { return nil }
            return point
        }
        func recognized(_ name: VNHumanBodyPoseObservation.JointName) -> VNRecognizedPoint? {
            guard let point = try? primary.recognizedPoint(name),
                  Double(point.confidence) >= BodyLivePoseSnapshot.minimumDisplayConfidence else {
                return nil
            }
            return point
        }
        // Neck is not a safe stand-in for the top of a full-height capture;
        // requiring the pose nose prevents a cropped head from passing scale.
        let head = recognized(.nose)
        let leftAnkle = recognized(.leftAnkle)
        let rightAnkle = recognized(.rightAnkle)
        let ankles = [leftAnkle, rightAnkle].compactMap { $0 }
        let leftShoulder = recognized(.leftShoulder)
        let rightShoulder = recognized(.rightShoulder)
        let leftHip = recognized(.leftHip)
        let rightHip = recognized(.rightHip)
        let shoulderPoints = [leftShoulder, rightShoulder]
            .compactMap { $0 }
        let hipPoints = [leftHip, rightHip]
            .compactMap { $0 }
        let kneePoints = [recognized(.leftKnee), recognized(.rightKnee)]
            .compactMap { $0 }
        let elbowPoints = [recognized(.leftElbow), recognized(.rightElbow)]
            .compactMap { $0 }

        let livePosePoints = Self.displayedJoints.compactMap { landmark, joint in
            recognized(joint).map {
                BodyLivePosePoint(
                    landmark: landmark,
                    normalizedX: Double($0.location.x),
                    normalizedY: Double($0.location.y),
                    confidence: Double($0.confidence)
                )
            }
        }
        let currentPoints = Dictionary(
            uniqueKeysWithValues: Self.trackedJoints.compactMap { landmark, joint in
                recognized(joint).map { (landmark, $0.location) }
            }
        )
        let pose = BodyLivePoseSnapshot(
            points: livePosePoints,
            orientedImageAspectRatio: Self.orientedImageAspectRatio(
                pixelBuffer: pixelBuffer,
                orientation: orientation
            )
        )
        let bodyRegion = Self.bodyRegion(for: currentPoints.values)
        let sharpness = Self.sharpness(
            of: pixelBuffer,
            visionRegion: bodyRegion,
            orientation: orientation
        )
        let uptime = ProcessInfo.processInfo.systemUptime
        let movement = jointMovement(
            current: currentPoints,
            at: uptime
        )

        let lowestFootY = ankles.map(\.location.y).min()
        let bodyHeight: CGFloat?
        if let head, let lowestFootY {
            bodyHeight = head.location.y - lowestFootY
        } else {
            bodyHeight = nil
        }
        let torsoCenters = shoulderPoints + hipPoints
        let centerX = torsoCenters.isEmpty
            ? nil
            : torsoCenters.map(\.location.x).reduce(0, +) / CGFloat(torsoCenters.count)
        let shoulderWidth = shoulderPoints.count == 2
            ? abs(shoulderPoints[0].location.x - shoulderPoints[1].location.x)
            : nil
        let hipWidth = hipPoints.count == 2
            ? abs(hipPoints[0].location.x - hipPoints[1].location.x)
            : nil
        let axialWidth = max(shoulderWidth ?? 0, hipWidth ?? 0)
        let frontalFaceVisible = (faceRequest.results ?? []).contains {
            $0.confidence >= 0.35 && $0.boundingBox.width >= 0.018
        }

        let completePose: Bool
        switch expectedOrientation {
        case .front, .back:
            completePose = head != nil
                && leftAnkle != nil && rightAnkle != nil
                && shoulderPoints.count == 2
                && hipPoints.count == 2
                && kneePoints.count == 2
                && elbowPoints.count == 2
                && points.count >= 12
        case .side:
            completePose = head != nil
                && !ankles.isEmpty
                && shoulderPoints.count == 2
                && hipPoints.count == 2
                && !kneePoints.isEmpty
                && !elbowPoints.isEmpty
                && points.count >= 8
        }

        let orientationMatches = BodyLiveOrientationGate.matches(
            requested: expectedOrientation,
            axialWidth: Double(axialWidth),
            leftShoulderX: leftShoulder.map { Double($0.location.x) },
            rightShoulderX: rightShoulder.map { Double($0.location.x) },
            leftHipX: leftHip.map { Double($0.location.x) },
            rightHipX: rightHip.map { Double($0.location.x) },
            frontalFaceVisible: frontalFaceVisible
        )

        let completenessScore = min(1, Double(points.count) / (expectedOrientation == .side ? 10 : 14))
        let alignmentScore = BodyLiveGeometryGate.score(
            bodyHeight: bodyHeight.map(Double.init),
            centerX: centerX.map(Double.init),
            completenessScore: completenessScore,
            orientationMatches: orientationMatches
        )

        let preliminaryState: BodyLiveFramingState
        if observations.count > 1 {
            preliminaryState = .keepOnePerson
        } else if head == nil || ankles.isEmpty || !completePose {
            preliminaryState = .matchGuide
        } else if (head?.location.y ?? 1) > 0.955
                    || (lowestFootY ?? 0) < 0.035 {
            preliminaryState = .moveBack
        } else {
            preliminaryState = BodyLiveGeometryGate.state(
                bodyHeight: bodyHeight.map(Double.init),
                centerX: centerX.map(Double.init),
                completenessScore: completenessScore,
                orientationMatches: orientationMatches
            )
        }

        let state: BodyLiveFramingState
        if preliminaryState != .holdStill {
            consecutiveStableSamples = 0
            state = preliminaryState
        } else if (sharpness ?? 0) < Self.minimumSharpness {
            consecutiveStableSamples = 0
            state = .improveFocus
        } else if movement > Self.maximumJointMovement {
            consecutiveStableSamples = 0
            state = .holdStill
        } else {
            consecutiveStableSamples += 1
            state = consecutiveStableSamples >= Self.requiredStableSamples
                ? .ready
                : .holdStill
        }
        return BodyLiveFramingAssessment(
            state: state,
            personCount: observations.count,
            confidentJointCount: points.count,
            alignmentScore: alignmentScore,
            sharpnessScore: sharpness,
            stableSampleCount: consecutiveStableSamples,
            expectedOrientation: expectedOrientation,
            checkedAt: Date(),
            pose: pose
        )
    }

    private func jointMovement(
        current: [BodyPoseLandmarkID: CGPoint],
        at uptime: TimeInterval
    ) -> Double {
        defer {
            previousPoints = current
            previousSampleUptime = uptime
        }
        guard let previousSampleUptime,
              uptime >= previousSampleUptime,
              uptime - previousSampleUptime <= 0.9 else { return .infinity }
        let distances = current.compactMap { landmark, point -> Double? in
            guard let previous = previousPoints[landmark] else { return nil }
            return hypot(Double(point.x - previous.x), Double(point.y - previous.y))
        }
        guard distances.count >= 6 else { return .infinity }
        return distances.reduce(0, +) / Double(distances.count)
    }

    private static let trackedJoints: [(
        BodyPoseLandmarkID,
        VNHumanBodyPoseObservation.JointName
    )] = [
        (.nose, .nose), (.neck, .neck),
        (.leftShoulder, .leftShoulder), (.rightShoulder, .rightShoulder),
        (.leftElbow, .leftElbow), (.rightElbow, .rightElbow),
        (.leftHip, .leftHip), (.rightHip, .rightHip),
        (.leftKnee, .leftKnee), (.rightKnee, .rightKnee),
        (.leftAnkle, .leftAnkle), (.rightAnkle, .rightAnkle)
    ]

    /// Display-only joints may be more expressive than the stable subset used
    /// by the shutter's movement calculation. Adding wrists to the animation
    /// must not make the existing capture policy stricter.
    private static let displayedJoints: [(
        BodyPoseLandmarkID,
        VNHumanBodyPoseObservation.JointName
    )] = [
        (.nose, .nose), (.neck, .neck), (.root, .root),
        (.leftShoulder, .leftShoulder), (.rightShoulder, .rightShoulder),
        (.leftElbow, .leftElbow), (.rightElbow, .rightElbow),
        (.leftWrist, .leftWrist), (.rightWrist, .rightWrist),
        (.leftHip, .leftHip), (.rightHip, .rightHip),
        (.leftKnee, .leftKnee), (.rightKnee, .rightKnee),
        (.leftAnkle, .leftAnkle), (.rightAnkle, .rightAnkle)
    ]

    private static func orientedImageAspectRatio(
        pixelBuffer: CVPixelBuffer,
        orientation: CGImagePropertyOrientation
    ) -> Double {
        let width = Double(CVPixelBufferGetWidth(pixelBuffer))
        let height = Double(CVPixelBufferGetHeight(pixelBuffer))
        guard width > 0, height > 0 else { return 1 }
        switch orientation {
        case .left, .leftMirrored, .right, .rightMirrored:
            return height / width
        case .up, .upMirrored, .down, .downMirrored:
            return width / height
        }
    }

    private static func bodyRegion<S: Sequence>(for points: S) -> CGRect?
    where S.Element == CGPoint {
        let points = Array(points)
        guard points.count >= 6,
              let minimumX = points.map(\.x).min(),
              let maximumX = points.map(\.x).max(),
              let minimumY = points.map(\.y).min(),
              let maximumY = points.map(\.y).max() else { return nil }
        return CGRect(
            x: max(0, minimumX - 0.10),
            y: max(0, minimumY - 0.06),
            width: min(1, maximumX + 0.10) - max(0, minimumX - 0.10),
            height: min(1, maximumY + 0.06) - max(0, minimumY - 0.06)
        )
    }

    private static func sharpness(
        of pixelBuffer: CVPixelBuffer,
        visionRegion: CGRect?,
        orientation: CGImagePropertyOrientation
    ) -> Double? {
        guard let visionRegion else { return nil }
        CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }
        let planeCount = CVPixelBufferGetPlaneCount(pixelBuffer)
        let width = planeCount > 0
            ? CVPixelBufferGetWidthOfPlane(pixelBuffer, 0)
            : CVPixelBufferGetWidth(pixelBuffer)
        let height = planeCount > 0
            ? CVPixelBufferGetHeightOfPlane(pixelBuffer, 0)
            : CVPixelBufferGetHeight(pixelBuffer)
        let rowBytes = planeCount > 0
            ? CVPixelBufferGetBytesPerRowOfPlane(pixelBuffer, 0)
            : CVPixelBufferGetBytesPerRow(pixelBuffer)
        let rawBase = planeCount > 0
            ? CVPixelBufferGetBaseAddressOfPlane(pixelBuffer, 0)
            : CVPixelBufferGetBaseAddress(pixelBuffer)
        guard let rawBase, width > 12, height > 12 else { return nil }
        let base = rawBase.assumingMemoryBound(to: UInt8.self)
        let step = 6
        var sum = 0.0
        var count = 0

        let rawRegion: CGRect
        switch orientation {
        case .right:
            rawRegion = CGRect(
                x: 1 - visionRegion.maxY,
                y: 1 - visionRegion.maxX,
                width: visionRegion.height,
                height: visionRegion.width
            )
        case .left:
            rawRegion = CGRect(
                x: visionRegion.minY,
                y: visionRegion.minX,
                width: visionRegion.height,
                height: visionRegion.width
            )
        case .down:
            rawRegion = CGRect(
                x: 1 - visionRegion.maxX,
                y: visionRegion.minY,
                width: visionRegion.width,
                height: visionRegion.height
            )
        default:
            rawRegion = CGRect(
                x: visionRegion.minX,
                y: 1 - visionRegion.maxY,
                width: visionRegion.width,
                height: visionRegion.height
            )
        }
        let minimumX = max(step, Int(rawRegion.minX * CGFloat(width)))
        let maximumX = min(width - 1, Int(rawRegion.maxX * CGFloat(width)))
        let minimumY = max(step, Int(rawRegion.minY * CGFloat(height)))
        let maximumY = min(height - 1, Int(rawRegion.maxY * CGFloat(height)))
        guard maximumX > minimumX, maximumY > minimumY else { return nil }

        func luminance(x: Int, y: Int) -> Double {
            let row = base.advanced(by: y * rowBytes)
            if planeCount > 0 { return Double(row[x]) / 255 }
            let offset = x * 4
            return (
                0.0722 * Double(row[offset])
                    + 0.7152 * Double(row[offset + 1])
                    + 0.2126 * Double(row[offset + 2])
            ) / 255
        }
        for y in stride(from: minimumY, through: maximumY, by: step) {
            for x in stride(from: minimumX, through: maximumX, by: step) {
                let value = luminance(x: x, y: y)
                sum += abs(value - luminance(x: x - step, y: y))
                sum += abs(value - luminance(x: x, y: y - step))
                count += 2
            }
        }
        return count > 0 ? sum / Double(count) : nil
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
        guard let deviceRollDegrees else { return false }
        return abs(deviceRollDegrees) <= 5
    }

    var isStill: Bool {
        guard let motionScore else { return false }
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
