import CoreGraphics
import CryptoKit
import Foundation
import ImageIO
import Vision

/// On-device analysis for saved Body captures. Version 0.2 combines Vision
/// joints, a person silhouette, the entered height, and the front/side views.
/// Circumferences remain estimates for personal wellness tracking: the engine
/// does not reconstruct a mesh, infer body composition, or make a clinical
/// accuracy claim.
enum BodyAnalysisEngine {
    static let algorithmIdentifier = "com.festyve.axis.body.analysis"
    static let algorithmVersion = "0.2.0"
    static let resultSchemaVersion = 2

    static func analyze(
        payload: BodySavedSessionAnalysisPayload,
        validationRegistry: BodyAnalysisValidationRegistry = .empty
    ) async -> BodySessionAnalysisResult {
        await Task.detached(priority: .userInitiated) {
            analyzeSynchronously(
                payload: payload,
                validationRegistry: validationRegistry
            )
        }.value
    }

    private static func analyzeSynchronously(
        payload: BodySavedSessionAnalysisPayload,
        validationRegistry: BodyAnalysisValidationRegistry
    ) -> BodySessionAnalysisResult {
        let payloadsByID = Dictionary(
            payload.frames.map { ($0.frameID, $0) },
            uniquingKeysWith: { first, _ in first }
        )

        let analyzedFrames = payload.session.frames.map { storedFrame in
            analyzeFrame(
                storedFrame,
                payload: payloadsByID[storedFrame.id],
                route: payload.session.route
            )
        }

        let requiredOrientations = payload.session.kind.orientations
        let presentOrientations = requiredOrientations.filter { required in
            analyzedFrames.contains { $0.orientation == required && !$0.imageSHA256.isEmpty }
        }
        let missingOrientations = requiredOrientations.filter { !presentOrientations.contains($0) }

        let rejectedQualityCount = analyzedFrames.filter {
            $0.savedCaptureQuality?.isCurrentAnalyzerEvidence == true
                && $0.savedCaptureQuality?.blocksAcceptance == true
        }.count
        let unavailableQualityCount = analyzedFrames.filter {
            guard let quality = $0.savedCaptureQuality else { return true }
            return !quality.isCurrentAnalyzerEvidence
        }.count
        let acceptedQualityCount = analyzedFrames.count
            - rejectedQualityCount
            - unavailableQualityCount

        let hasSourcePayloadFailure = analyzedFrames.contains { frame in
            frame.issues.contains(.invalidJPEG) || frame.issues.contains(.poseRequestFailed)
        }
        let inputAccepted = missingOrientations.isEmpty
            && !hasSourcePayloadFailure
            && rejectedQualityCount == 0
            && unavailableQualityCount == 0

        let inputQuality = BodyAnalysisInputQuality(
            gateState: inputAccepted ? .acceptedForCandidateAnalysis : .rejected,
            requiredOrientations: requiredOrientations,
            presentOrientations: presentOrientations,
            missingOrientations: missingOrientations,
            frameCount: analyzedFrames.count,
            framesWithAcceptedSavedQuality: max(acceptedQualityCount, 0),
            framesWithUnavailableSavedQuality: unavailableQualityCount,
            framesWithRejectedSavedQuality: rejectedQualityCount
        )

        let candidates = candidateEstimates(
            from: analyzedFrames,
            heightCentimeters: payload.session.heightCentimeters
        )
        let metrics = BodyAnalysisMetricID.allCases.map { metricID in
            makeMetric(
                metricID: metricID,
                candidate: candidates[metricID],
                sourceRoute: payload.session.route,
                inputQuality: inputQuality,
                sourcePayloadIncomplete: hasSourcePayloadFailure
                    || analyzedFrames.count < requiredOrientations.count,
                heightPriorAvailable: payload.session.heightCentimeters != nil,
                validationRegistry: validationRegistry
            )
        }

        let completionState: BodyAnalysisCompletionState
        if !inputAccepted {
            completionState = .inputRejected
        } else if metrics.contains(where: { $0.releaseState == .eligibleEstimate }) {
            completionState = .completedWithEligibleEstimates
        } else {
            completionState = .completedWithAllMetricsWithheld
        }

        let request = VNDetectHumanBodyPoseRequest()
        let provenance = BodyAnalysisProvenance(
            resultSchemaVersion: resultSchemaVersion,
            algorithmIdentifier: algorithmIdentifier,
            algorithmVersion: algorithmVersion,
            visionRequestRevision: request.revision,
            analyzedAt: Date(),
            analysisOSVersion: ProcessInfo.processInfo.operatingSystemVersionString,
            sourceSessionID: payload.session.id,
            sourceKind: payload.session.kind,
            sourceRoute: payload.session.route,
            captureDeviceIdentifier: payload.captureDeviceIdentifier,
            sourceHeightPriorCentimeters: payload.session.heightCentimeters,
            heightPriorWasUsed: candidates.values.contains {
                $0.estimateKind == .heightScaledEstimate
            }
        )

        return BodySessionAnalysisResult(
            sessionID: payload.session.id,
            completionState: completionState,
            provenance: provenance,
            inputQuality: inputQuality,
            frames: analyzedFrames,
            metrics: metrics
        )
    }

    private static func analyzeFrame(
        _ frame: BodyStoredFrame,
        payload: BodySavedFrameAnalysisPayload?,
        route: BodyCaptureRoute
    ) -> BodyAnalyzedFrameEvidence {
        guard let payload else {
            return BodyAnalyzedFrameEvidence(
                frameID: frame.id,
                orientation: frame.orientation,
                imageSHA256: "",
                imageByteCount: 0,
                visionObservationCount: 0,
                primaryObservationConfidence: nil,
                landmarks: [],
                silhouette: nil,
                savedCaptureQuality: frame.quality,
                depth: depthEvidence(frame: frame, payload: nil, route: route),
                issues: [.invalidJPEG]
            )
        }

        var issues: [BodyFrameAnalysisIssue] = []
        if frame.quality?.isCurrentAnalyzerEvidence != true {
            issues.append(.savedQualityUnavailable)
        } else if frame.quality?.blocksAcceptance == true {
            issues.append(.savedQualityRejected)
        }

        let pose = poseEvidence(from: payload.jpegData)
        switch pose.state {
        case .invalidJPEG:
            issues.append(.invalidJPEG)
        case .requestFailed:
            issues.append(.poseRequestFailed)
        case .noPose:
            issues.append(.noPoseDetected)
        case .success:
            break
        }

        let depth = depthEvidence(frame: frame, payload: payload, route: route)
        if depth.state == .missing { issues.append(.depthMissing) }
        if depth.state == .malformed { issues.append(.depthMalformed) }

        return BodyAnalyzedFrameEvidence(
            frameID: frame.id,
            orientation: frame.orientation,
            imageSHA256: sha256(payload.jpegData),
            imageByteCount: payload.jpegData.count,
            visionObservationCount: pose.observationCount,
            primaryObservationConfidence: pose.primaryConfidence,
            landmarks: pose.landmarks,
            silhouette: pose.silhouette,
            savedCaptureQuality: frame.quality,
            depth: depth,
            issues: Array(Set(issues)).sorted { $0.rawValue < $1.rawValue }
        )
    }

    private enum PoseState {
        case success
        case invalidJPEG
        case requestFailed
        case noPose
    }

    private struct PoseResult {
        let state: PoseState
        let observationCount: Int
        let primaryConfidence: Double?
        let landmarks: [BodyPoseLandmarkEvidence]
        let silhouette: BodySilhouetteEvidence?
    }

    private static func poseEvidence(from data: Data) -> PoseResult {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            return PoseResult(
                state: .invalidJPEG,
                observationCount: 0,
                primaryConfidence: nil,
                landmarks: [],
                silhouette: nil
            )
        }

        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil)
            as? [CFString: Any]
        let rawOrientation = (properties?[kCGImagePropertyOrientation] as? NSNumber)?.uint32Value ?? 1
        let orientation = CGImagePropertyOrientation(rawValue: rawOrientation) ?? .up
        let request = VNDetectHumanBodyPoseRequest()

        do {
            try VNImageRequestHandler(
                cgImage: image,
                orientation: orientation,
                options: [:]
            ).perform([request])
        } catch {
            return PoseResult(
                state: .requestFailed,
                observationCount: 0,
                primaryConfidence: nil,
                landmarks: [],
                silhouette: nil
            )
        }

        let observations = request.results ?? []
        guard let primary = observations.max(by: { $0.confidence < $1.confidence }) else {
            return PoseResult(
                state: .noPose,
                observationCount: 0,
                primaryConfidence: nil,
                landmarks: [],
                silhouette: silhouetteEvidence(image: image, orientation: orientation)
            )
        }

        let landmarks = landmarkMap.compactMap { landmarkID, visionName -> BodyPoseLandmarkEvidence? in
            guard let point = try? primary.recognizedPoint(visionName),
                  point.confidence >= 0.18 else { return nil }
            return BodyPoseLandmarkEvidence(
                landmark: landmarkID,
                normalizedX: Double(point.location.x),
                normalizedY: Double(point.location.y),
                confidence: Double(point.confidence)
            )
        }.sorted { $0.landmark.rawValue < $1.landmark.rawValue }

        return PoseResult(
            state: .success,
            observationCount: observations.count,
            primaryConfidence: Double(primary.confidence),
            landmarks: landmarks,
            silhouette: silhouetteEvidence(image: image, orientation: orientation)
        )
    }

    private static let landmarkMap: [(BodyPoseLandmarkID, VNHumanBodyPoseObservation.JointName)] = [
        (.nose, .nose),
        (.neck, .neck),
        (.root, .root),
        (.leftShoulder, .leftShoulder),
        (.rightShoulder, .rightShoulder),
        (.leftHip, .leftHip),
        (.rightHip, .rightHip),
        (.leftElbow, .leftElbow),
        (.rightElbow, .rightElbow),
        (.leftWrist, .leftWrist),
        (.rightWrist, .rightWrist),
        (.leftKnee, .leftKnee),
        (.rightKnee, .rightKnee),
        (.leftAnkle, .leftAnkle),
        (.rightAnkle, .rightAnkle)
    ]

    private static func silhouetteEvidence(
        image: CGImage,
        orientation: CGImagePropertyOrientation
    ) -> BodySilhouetteEvidence? {
        let request = VNGeneratePersonSegmentationRequest()
        request.qualityLevel = .accurate
        request.outputPixelFormat = kCVPixelFormatType_OneComponent8
        do {
            try VNImageRequestHandler(
                cgImage: image,
                orientation: orientation,
                options: [:]
            ).perform([request])
        } catch {
            return nil
        }
        guard let mask = request.results?.first?.pixelBuffer else { return nil }

        CVPixelBufferLockBaseAddress(mask, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(mask, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(mask) else { return nil }
        let width = CVPixelBufferGetWidth(mask)
        let height = CVPixelBufferGetHeight(mask)
        let rowBytes = CVPixelBufferGetBytesPerRow(mask)
        guard width > 8, height > 8 else { return nil }

        var maskBytes = [UInt8](repeating: 0, count: width * height)
        for row in 0..<height {
            let bytes = base.advanced(by: row * rowBytes)
                .assumingMemoryBound(to: UInt8.self)
            for column in 0..<width {
                maskBytes[row * width + column] = bytes[column]
            }
        }

        return silhouetteEvidence(mask: maskBytes, width: width, height: height)
    }

    /// Builds auditable silhouette evidence from only the largest connected
    /// foreground component. Person segmentation occasionally emits isolated
    /// foreground specks; including them would corrupt standing height and all
    /// height-scaled measurements derived from it.
    static func silhouetteEvidence(
        mask: [UInt8],
        width: Int,
        height: Int,
        threshold: UInt8 = 128
    ) -> BodySilhouetteEvidence? {
        guard width > 8,
              height > 8,
              width <= Int.max / height,
              mask.count >= width * height else { return nil }

        let pixelCount = width * height
        var visited = [Bool](repeating: false, count: pixelCount)
        var primaryComponent: [Int] = []

        for seed in 0..<pixelCount where !visited[seed] && mask[seed] >= threshold {
            visited[seed] = true
            var component = [seed]
            var cursor = 0

            while cursor < component.count {
                let index = component[cursor]
                cursor += 1
                let row = index / width
                let column = index % width

                for neighborRow in max(0, row - 1)...min(height - 1, row + 1) {
                    for neighborColumn in max(0, column - 1)...min(width - 1, column + 1) {
                        let neighbor = neighborRow * width + neighborColumn
                        guard !visited[neighbor], mask[neighbor] >= threshold else { continue }
                        visited[neighbor] = true
                        component.append(neighbor)
                    }
                }
            }

            // A strict greater-than comparison makes equal-size ties resolve
            // deterministically to the first component in row-major order.
            if component.count > primaryComponent.count {
                primaryComponent = component
            }
        }

        guard !primaryComponent.isEmpty else { return nil }

        var primaryMask = [Bool](repeating: false, count: pixelCount)
        var personTop = height
        var personBottom = -1
        for index in primaryComponent {
            primaryMask[index] = true
            let row = index / width
            personTop = min(personTop, row)
            personBottom = max(personBottom, row)
        }

        let stride = max(1, height / 120)
        var rows: [BodySilhouetteRowSpan] = []
        for row in Swift.stride(from: 0, to: height, by: stride) {
            var segments: [BodySilhouetteSegment] = []
            var start: Int?
            for column in 0...width {
                let isPerson = column < width && primaryMask[row * width + column]
                if isPerson, start == nil {
                    start = column
                } else if !isPerson, let segmentStart = start {
                    let end = column - 1
                    if end - segmentStart >= 1 {
                        segments.append(BodySilhouetteSegment(
                            minimumX: segmentStart,
                            maximumX: end
                        ))
                    }
                    start = nil
                }
            }
            guard !segments.isEmpty else { continue }
            rows.append(BodySilhouetteRowSpan(
                normalizedY: 1 - (Double(row) + 0.5) / Double(height),
                segments: segments
            ))
        }
        return BodySilhouetteEvidence(
            maskWidth: width,
            maskHeight: height,
            personTopRow: personTop,
            personBottomRow: personBottom,
            rowSpans: rows
        )
    }

    private static func candidateEstimates(
        from frames: [BodyAnalyzedFrameEvidence],
        heightCentimeters: Double?
    ) -> [BodyAnalysisMetricID: BodyMetricCandidateEstimate] {
        guard let front = frames.first(where: { $0.orientation == .front })
            ?? frames.first(where: { $0.orientation == .back }) else {
            return [:]
        }

        let frontPoints = Dictionary(
            front.landmarks.map { ($0.landmark, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        var results: [BodyAnalysisMetricID: BodyMetricCandidateEstimate] = [:]

        if let leftShoulder = frontPoints[.leftShoulder],
           let rightShoulder = frontPoints[.rightShoulder],
           let leftHip = frontPoints[.leftHip],
           let rightHip = frontPoints[.rightHip] {
            let shoulderWidth = distance(leftShoulder, rightShoulder)
            let hipWidth = distance(leftHip, rightHip)
            if shoulderWidth.isFinite, hipWidth > 0.01 {
                let confidence = [leftShoulder, rightShoulder, leftHip, rightHip]
                    .map(\.confidence).min() ?? 0
                results[.observedShoulderToHipWidthRatio2D] = BodyMetricCandidateEstimate(
                    value: shoulderWidth / hipWidth,
                    unit: .ratio,
                    estimateKind: .observed2DGeometry,
                    methodIdentifier: "vision.landmark-width-ratio.v2",
                    sourceFrameIDs: [front.frameID],
                    inputConfidence: BodyAnalysisConfidence(
                        value: adjustedConfidence(confidence, frames: [front]),
                        basis: .minimumVisionLandmarkConfidence
                    ),
                    uncertaintyLowerBound: nil,
                    uncertaintyUpperBound: nil
                )
            }
        }

        if let neck = frontPoints[.neck],
           let root = frontPoints[.root],
           let leftAnkle = frontPoints[.leftAnkle],
           let rightAnkle = frontPoints[.rightAnkle] {
            let ankleMidpoint = BodyPoseLandmarkEvidence(
                landmark: .leftAnkle,
                normalizedX: (leftAnkle.normalizedX + rightAnkle.normalizedX) / 2,
                normalizedY: (leftAnkle.normalizedY + rightAnkle.normalizedY) / 2,
                confidence: min(leftAnkle.confidence, rightAnkle.confidence)
            )
            let torsoLength = distance(neck, root)
            let legLength = distance(root, ankleMidpoint)
            if torsoLength.isFinite, legLength > 0.01 {
                let confidence = [neck, root, leftAnkle, rightAnkle]
                    .map(\.confidence).min() ?? 0
                results[.observedTorsoToLegLengthRatio2D] = BodyMetricCandidateEstimate(
                    value: torsoLength / legLength,
                    unit: .ratio,
                    estimateKind: .observed2DGeometry,
                    methodIdentifier: "vision.landmark-length-ratio.v2",
                    sourceFrameIDs: [front.frameID],
                    inputConfidence: BodyAnalysisConfidence(
                        value: adjustedConfidence(confidence, frames: [front]),
                        basis: .minimumVisionLandmarkConfidence
                    ),
                    uncertaintyLowerBound: nil,
                    uncertaintyUpperBound: nil
                )
            }
        }

        // Posture is a full-scan result. Requiring the side view here keeps
        // ordinary front/back Progress Photos from being presented as a
        // posture assessment and gives every posture session the intended
        // two-view evidence.
        guard let side = frames.first(where: { $0.orientation == .side }) else {
            return results
        }
        let sidePoints = Dictionary(
            side.landmarks.map { ($0.landmark, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        addFrontPostureCandidates(
            frame: front,
            points: frontPoints,
            to: &results
        )
        addSidePostureCandidates(
            frame: side,
            points: sidePoints,
            to: &results
        )

        guard let heightCentimeters,
              heightCentimeters.isFinite,
              (80...250).contains(heightCentimeters),
              front.silhouette != nil,
              side.silhouette != nil else {
            return results
        }

        addTorsoCircumferenceCandidates(
            front: front,
            frontPoints: frontPoints,
            side: side,
            sidePoints: sidePoints,
            heightCentimeters: heightCentimeters,
            to: &results
        )
        addLimbCircumferenceCandidates(
            frame: front,
            points: frontPoints,
            heightCentimeters: heightCentimeters,
            to: &results
        )

        return results
    }

    private struct AnalysisPoint {
        let x: Double
        let y: Double
        let confidence: Double
    }

    private static func midpoint(
        _ first: BodyPoseLandmarkEvidence,
        _ second: BodyPoseLandmarkEvidence
    ) -> AnalysisPoint {
        AnalysisPoint(
            x: (first.normalizedX + second.normalizedX) / 2,
            y: (first.normalizedY + second.normalizedY) / 2,
            confidence: min(first.confidence, second.confidence)
        )
    }

    private static func pairMidpoint(
        _ first: BodyPoseLandmarkID,
        _ second: BodyPoseLandmarkID,
        in points: [BodyPoseLandmarkID: BodyPoseLandmarkEvidence],
        allowSingle: Bool = false
    ) -> AnalysisPoint? {
        if let firstPoint = points[first], let secondPoint = points[second] {
            return midpoint(firstPoint, secondPoint)
        }
        guard allowSingle, let point = points[first] ?? points[second] else { return nil }
        return AnalysisPoint(
            x: point.normalizedX,
            y: point.normalizedY,
            confidence: point.confidence * 0.85
        )
    }

    private static func addFrontPostureCandidates(
        frame: BodyAnalyzedFrameEvidence,
        points: [BodyPoseLandmarkID: BodyPoseLandmarkEvidence],
        to results: inout [BodyAnalysisMetricID: BodyMetricCandidateEstimate]
    ) {
        guard let silhouette = frame.silhouette else { return }
        if let left = points[.leftShoulder], let right = points[.rightShoulder] {
            let tilt = lineTiltDegrees(left, right, silhouette: silhouette)
            results[.shoulderTiltMagnitudeDegrees] = postureCandidate(
                value: tilt,
                method: "vision.shoulder-line-tilt.v2",
                frame: frame,
                confidence: min(left.confidence, right.confidence)
            )
        }
        if let left = points[.leftHip], let right = points[.rightHip] {
            let tilt = lineTiltDegrees(left, right, silhouette: silhouette)
            results[.hipTiltMagnitudeDegrees] = postureCandidate(
                value: tilt,
                method: "vision.hip-line-tilt.v2",
                frame: frame,
                confidence: min(left.confidence, right.confidence)
            )
        }
        if let shoulders = pairMidpoint(.leftShoulder, .rightShoulder, in: points),
           let hips = pairMidpoint(.leftHip, .rightHip, in: points) {
            let lean = verticalLeanDegrees(
                upper: shoulders,
                lower: hips,
                silhouette: silhouette
            )
            results[.frontalTrunkLeanMagnitudeDegrees] = postureCandidate(
                value: lean,
                method: "vision.frontal-trunk-lean.v2",
                frame: frame,
                confidence: min(shoulders.confidence, hips.confidence)
            )
        }
    }

    private static func addSidePostureCandidates(
        frame: BodyAnalyzedFrameEvidence,
        points: [BodyPoseLandmarkID: BodyPoseLandmarkEvidence],
        to results: inout [BodyAnalysisMetricID: BodyMetricCandidateEstimate]
    ) {
        guard let silhouette = frame.silhouette else { return }
        let shoulders = pairMidpoint(
            .leftShoulder,
            .rightShoulder,
            in: points,
            allowSingle: true
        )
        let hips = pairMidpoint(.leftHip, .rightHip, in: points, allowSingle: true)
        if let nose = points[.nose], let shoulders, silhouette.standingHeightPixels > 1 {
            let offsetPixels = abs(nose.normalizedX - shoulders.x)
                * Double(silhouette.maskWidth)
            let percent = offsetPixels / silhouette.standingHeightPixels * 100
            results[.headOffsetMagnitudePercent] = BodyMetricCandidateEstimate(
                value: percent,
                unit: .percentBodyHeight,
                estimateKind: .postureObservation2D,
                methodIdentifier: "vision.side-head-offset-magnitude.v2",
                sourceFrameIDs: [frame.frameID],
                inputConfidence: BodyAnalysisConfidence(
                    value: adjustedConfidence(
                        min(nose.confidence, shoulders.confidence),
                        frames: [frame]
                    ),
                    basis: .minimumVisionLandmarkConfidence
                ),
                uncertaintyLowerBound: nil,
                uncertaintyUpperBound: nil
            )
        }
        if let shoulders, let hips {
            let lean = verticalLeanDegrees(
                upper: shoulders,
                lower: hips,
                silhouette: silhouette
            )
            results[.sideTrunkLeanMagnitudeDegrees] = postureCandidate(
                value: lean,
                method: "vision.side-trunk-lean.v2",
                frame: frame,
                confidence: min(shoulders.confidence, hips.confidence)
            )
        }
    }

    private static func addTorsoCircumferenceCandidates(
        front: BodyAnalyzedFrameEvidence,
        frontPoints: [BodyPoseLandmarkID: BodyPoseLandmarkEvidence],
        side: BodyAnalyzedFrameEvidence,
        sidePoints: [BodyPoseLandmarkID: BodyPoseLandmarkEvidence],
        heightCentimeters: Double,
        to results: inout [BodyAnalysisMetricID: BodyMetricCandidateEstimate]
    ) {
        guard let frontShoulders = pairMidpoint(.leftShoulder, .rightShoulder, in: frontPoints),
              let frontHips = pairMidpoint(.leftHip, .rightHip, in: frontPoints),
              let sideShoulders = pairMidpoint(
                .leftShoulder,
                .rightShoulder,
                in: sidePoints,
                allowSingle: true
              ),
              let sideHips = pairMidpoint(
                .leftHip,
                .rightHip,
                in: sidePoints,
                allowSingle: true
              ) else { return }

        let frontCenterX = (frontShoulders.x + frontHips.x) / 2
        let sideCenterX = (sideShoulders.x + sideHips.x) / 2
        let levels: [(BodyAnalysisMetricID, Double, Double)] = [
            (
                .chestCircumference,
                frontShoulders.y * 0.72 + frontHips.y * 0.28,
                sideShoulders.y * 0.72 + sideHips.y * 0.28
            ),
            (
                .waistCircumference,
                frontShoulders.y * 0.30 + frontHips.y * 0.70,
                sideShoulders.y * 0.30 + sideHips.y * 0.70
            ),
            (
                .hipCircumference,
                frontHips.y - 0.012,
                sideHips.y - 0.012
            )
        ]
        let confidence = adjustedConfidence(
            min(
                min(frontShoulders.confidence, frontHips.confidence),
                min(sideShoulders.confidence, sideHips.confidence)
            ),
            frames: [front, side]
        )
        for (metric, frontY, sideY) in levels {
            addEllipseCircumference(
                metric: metric,
                front: front,
                frontY: frontY,
                frontX: frontCenterX,
                side: side,
                sideY: sideY,
                sideX: sideCenterX,
                heightCentimeters: heightCentimeters,
                confidence: confidence,
                to: &results
            )
        }

        if let frontNeck = frontPoints[.neck], let sideNeck = sidePoints[.neck] {
            addEllipseCircumference(
                metric: .neckCircumference,
                front: front,
                frontY: frontNeck.normalizedY,
                frontX: frontNeck.normalizedX,
                side: side,
                sideY: sideNeck.normalizedY,
                sideX: sideNeck.normalizedX,
                heightCentimeters: heightCentimeters,
                confidence: adjustedConfidence(
                    min(frontNeck.confidence, sideNeck.confidence),
                    frames: [front, side]
                ),
                to: &results
            )
        }
    }

    private static func addEllipseCircumference(
        metric: BodyAnalysisMetricID,
        front: BodyAnalyzedFrameEvidence,
        frontY: Double,
        frontX: Double,
        side: BodyAnalyzedFrameEvidence,
        sideY: Double,
        sideX: Double,
        heightCentimeters: Double,
        confidence: Double,
        to results: inout [BodyAnalysisMetricID: BodyMetricCandidateEstimate]
    ) {
        guard let width = silhouetteDiameterCentimeters(
            frame: front,
            normalizedY: frontY,
            expectedX: frontX,
            heightCentimeters: heightCentimeters,
            maximumWidthToHeight: 0.55
        ),
        let depth = silhouetteDiameterCentimeters(
            frame: side,
            normalizedY: sideY,
            expectedX: sideX,
            heightCentimeters: heightCentimeters,
            maximumWidthToHeight: 0.48
        ) else { return }
        let value = ellipseCircumference(diameterA: width, diameterB: depth)
        guard plausibleCircumference(value, metric: metric) else { return }
        results[metric] = BodyMetricCandidateEstimate(
            value: value,
            unit: .centimeters,
            estimateKind: .heightScaledEstimate,
            methodIdentifier: "vision.front-side-silhouette-ellipse.v2",
            sourceFrameIDs: [front.frameID, side.frameID],
            inputConfidence: BodyAnalysisConfidence(
                value: confidence,
                basis: .minimumVisionLandmarkConfidence
            ),
            uncertaintyLowerBound: nil,
            uncertaintyUpperBound: nil
        )
    }

    private static func addLimbCircumferenceCandidates(
        frame: BodyAnalyzedFrameEvidence,
        points: [BodyPoseLandmarkID: BodyPoseLandmarkEvidence],
        heightCentimeters: Double,
        to results: inout [BodyAnalysisMetricID: BodyMetricCandidateEstimate]
    ) {
        let definitions: [(
            metric: BodyAnalysisMetricID,
            upper: BodyPoseLandmarkID,
            lower: BodyPoseLandmarkID,
            fraction: Double
        )] = [
            (.leftUpperArmCircumference, .leftShoulder, .leftElbow, 0.58),
            (.rightUpperArmCircumference, .rightShoulder, .rightElbow, 0.58),
            (.leftThighCircumference, .leftHip, .leftKnee, 0.52),
            (.rightThighCircumference, .rightHip, .rightKnee, 0.52),
            (.leftCalfCircumference, .leftKnee, .leftAnkle, 0.52),
            (.rightCalfCircumference, .rightKnee, .rightAnkle, 0.52)
        ]
        for definition in definitions {
            guard let upper = points[definition.upper], let lower = points[definition.lower] else {
                continue
            }
            let x = upper.normalizedX
                + (lower.normalizedX - upper.normalizedX) * definition.fraction
            let y = upper.normalizedY
                + (lower.normalizedY - upper.normalizedY) * definition.fraction
            guard let diameter = silhouetteDiameterCentimeters(
                frame: frame,
                normalizedY: y,
                expectedX: x,
                heightCentimeters: heightCentimeters,
                maximumWidthToHeight: 0.18
            ) else { continue }
            let value = Double.pi * diameter
            guard plausibleCircumference(value, metric: definition.metric) else { continue }
            let confidence = adjustedConfidence(
                min(upper.confidence, lower.confidence),
                frames: [frame]
            )
            results[definition.metric] = BodyMetricCandidateEstimate(
                value: value,
                unit: .centimeters,
                estimateKind: .heightScaledEstimate,
                methodIdentifier: "vision.front-silhouette-circular-limb.v2",
                sourceFrameIDs: [frame.frameID],
                inputConfidence: BodyAnalysisConfidence(
                    value: confidence,
                    basis: .minimumVisionLandmarkConfidence
                ),
                uncertaintyLowerBound: nil,
                uncertaintyUpperBound: nil
            )
        }
    }

    private static func silhouetteDiameterCentimeters(
        frame: BodyAnalyzedFrameEvidence,
        normalizedY: Double,
        expectedX: Double,
        heightCentimeters: Double,
        maximumWidthToHeight: Double
    ) -> Double? {
        guard let silhouette = frame.silhouette,
              silhouette.standingHeightPixels > 1,
              normalizedY.isFinite,
              expectedX.isFinite else { return nil }
        let expectedPixelX = expectedX * Double(silhouette.maskWidth)
        let nearbyRows = silhouette.rowSpans
            .filter { abs($0.normalizedY - normalizedY) <= 0.025 }
            .sorted { abs($0.normalizedY - normalizedY) < abs($1.normalizedY - normalizedY) }
            .prefix(7)
        var widths: [Double] = []
        for row in nearbyRows {
            let segment = row.segments.min { lhs, rhs in
                segmentDistance(lhs, from: expectedPixelX)
                    < segmentDistance(rhs, from: expectedPixelX)
            }
            guard let segment,
                  segmentDistance(segment, from: expectedPixelX)
                    <= Double(silhouette.maskWidth) * 0.07,
                  segment.widthPixels / silhouette.standingHeightPixels
                    <= maximumWidthToHeight else { continue }
            widths.append(segment.widthPixels)
        }
        guard !widths.isEmpty else { return nil }
        widths.sort()
        let median = widths[widths.count / 2]
        let centimeters = median / silhouette.standingHeightPixels * heightCentimeters
        guard centimeters.isFinite, centimeters > 1 else { return nil }
        return centimeters
    }

    private static func segmentDistance(
        _ segment: BodySilhouetteSegment,
        from x: Double
    ) -> Double {
        if x < Double(segment.minimumX) { return Double(segment.minimumX) - x }
        if x > Double(segment.maximumX) { return x - Double(segment.maximumX) }
        return 0
    }

    private static func ellipseCircumference(
        diameterA: Double,
        diameterB: Double
    ) -> Double {
        let a = diameterA / 2
        let b = diameterB / 2
        return Double.pi * (
            3 * (a + b) - sqrt(max((3 * a + b) * (a + 3 * b), 0))
        )
    }

    private static func plausibleCircumference(
        _ value: Double,
        metric: BodyAnalysisMetricID
    ) -> Bool {
        guard value.isFinite else { return false }
        switch metric {
        case .neckCircumference:
            return (15...80).contains(value)
        case .chestCircumference, .waistCircumference, .hipCircumference:
            return (35...250).contains(value)
        case .leftUpperArmCircumference, .rightUpperArmCircumference,
             .leftThighCircumference, .rightThighCircumference,
             .leftCalfCircumference, .rightCalfCircumference:
            return (8...110).contains(value)
        default:
            return false
        }
    }

    private static func metricRequiresHeight(_ metric: BodyAnalysisMetricID) -> Bool {
        switch metric {
        case .neckCircumference, .chestCircumference, .waistCircumference,
             .hipCircumference, .leftUpperArmCircumference,
             .rightUpperArmCircumference, .leftThighCircumference,
             .rightThighCircumference, .leftCalfCircumference,
             .rightCalfCircumference:
            return true
        default:
            return false
        }
    }

    private static func postureCandidate(
        value: Double,
        method: String,
        frame: BodyAnalyzedFrameEvidence,
        confidence: Double
    ) -> BodyMetricCandidateEstimate {
        BodyMetricCandidateEstimate(
            value: value,
            unit: .degrees,
            estimateKind: .postureObservation2D,
            methodIdentifier: method,
            sourceFrameIDs: [frame.frameID],
            inputConfidence: BodyAnalysisConfidence(
                value: adjustedConfidence(confidence, frames: [frame]),
                basis: .minimumVisionLandmarkConfidence
            ),
            uncertaintyLowerBound: nil,
            uncertaintyUpperBound: nil
        )
    }

    private static func lineTiltDegrees(
        _ first: BodyPoseLandmarkEvidence,
        _ second: BodyPoseLandmarkEvidence,
        silhouette: BodySilhouetteEvidence
    ) -> Double {
        let dx = abs(second.normalizedX - first.normalizedX)
            * Double(silhouette.maskWidth)
        let dy = abs(second.normalizedY - first.normalizedY)
            * Double(silhouette.maskHeight)
        return atan2(dy, max(dx, 0.0001)) * 180 / .pi
    }

    private static func verticalLeanDegrees(
        upper: AnalysisPoint,
        lower: AnalysisPoint,
        silhouette: BodySilhouetteEvidence
    ) -> Double {
        let dx = abs(upper.x - lower.x) * Double(silhouette.maskWidth)
        let dy = abs(upper.y - lower.y) * Double(silhouette.maskHeight)
        return atan2(dx, max(dy, 0.0001)) * 180 / .pi
    }

    private static func adjustedConfidence(
        _ landmarkConfidence: Double,
        frames: [BodyAnalyzedFrameEvidence]
    ) -> Double {
        let quality = frames.compactMap { $0.savedCaptureQuality?.qualityScore }.min() ?? 0.5
        return min(landmarkConfidence, quality)
    }

    private static func makeMetric(
        metricID: BodyAnalysisMetricID,
        candidate: BodyMetricCandidateEstimate?,
        sourceRoute: BodyCaptureRoute,
        inputQuality: BodyAnalysisInputQuality,
        sourcePayloadIncomplete: Bool,
        heightPriorAvailable: Bool,
        validationRegistry: BodyAnalysisValidationRegistry
    ) -> BodyAnalyzedMetric {
        let definitionVersion = 1
        var reasons: [BodyMetricWithheldReason] = []

        if inputQuality.gateState == .rejected {
            if !inputQuality.missingOrientations.isEmpty {
                reasons.append(.missingRequiredView)
            }
            if inputQuality.framesWithRejectedSavedQuality > 0 {
                reasons.append(.captureQualityRejected)
            }
            if inputQuality.framesWithUnavailableSavedQuality > 0 {
                reasons.append(.captureQualityUnavailable)
            }
            if sourcePayloadIncomplete {
                reasons.append(.sourcePayloadIncomplete)
            }
        }

        if candidate == nil {
            if metricRequiresHeight(metricID), !heightPriorAvailable {
                reasons.append(.missingHeightPrior)
            } else {
                reasons.append(.missingRequiredLandmarks)
            }
        }

        let matchingAlgorithmClaims = validationRegistry.claims.filter {
            $0.metricID == metricID
                && $0.metricDefinitionVersion == definitionVersion
                && $0.algorithmIdentifier == algorithmIdentifier
                && $0.algorithmVersion == algorithmVersion
        }
        let routeClaim = matchingAlgorithmClaims.first {
            $0.supportedRoutes.contains(sourceRoute)
        }

        let gate: BodyMetricValidationGate
        if let routeClaim, !routeClaim.evidenceReference.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            switch routeClaim.outcome {
            case .failed:
                gate = BodyMetricValidationGate(
                    status: .failedValidation,
                    evidenceReference: routeClaim.evidenceReference,
                    minimumInputConfidence: routeClaim.minimumInputConfidence
                )
                reasons.append(.algorithmFailedValidation)
            case .passed:
                gate = BodyMetricValidationGate(
                    status: .passedForSourceRoute,
                    evidenceReference: routeClaim.evidenceReference,
                    minimumInputConfidence: routeClaim.minimumInputConfidence
                )
                if let candidate,
                   candidate.inputConfidence.value < routeClaim.minimumInputConfidence {
                    reasons.append(.belowValidatedInputConfidence)
                }
            }
        } else {
            gate = BodyMetricValidationGate(
                status: .notValidated,
                evidenceReference: nil,
                minimumInputConfidence: nil
            )
            reasons.append(
                matchingAlgorithmClaims.isEmpty
                    ? .algorithmNotValidated
                    : .sourceRouteNotValidated
            )
        }

        reasons = Array(Set(reasons)).sorted { $0.rawValue < $1.rawValue }
        let canRelease = candidate != nil
            && inputQuality.gateState == .acceptedForCandidateAnalysis
            && gate.status == .passedForSourceRoute
            && reasons.isEmpty

        return BodyAnalyzedMetric(
            metricID: metricID,
            metricDefinitionVersion: definitionVersion,
            candidate: candidate,
            releaseState: canRelease ? .eligibleEstimate : .withheld,
            validationGate: gate,
            withheldReasons: canRelease ? [] : reasons
        )
    }

    private static func depthEvidence(
        frame: BodyStoredFrame,
        payload: BodySavedFrameAnalysisPayload?,
        route: BodyCaptureRoute
    ) -> BodyDepthPayloadEvidence {
        guard route == .lidarDepth else {
            return BodyDepthPayloadEvidence(
                state: .notExpected,
                width: frame.depthWidth,
                height: frame.depthHeight,
                depthSHA256: nil,
                confidenceSHA256: nil,
                finitePositiveDepthFraction: nil,
                mediumOrHighConfidenceFraction: nil,
                highConfidenceFraction: nil
            )
        }

        guard let width = frame.depthWidth,
              let height = frame.depthHeight,
              width > 0,
              height > 0,
              let depthData = payload?.depthData else {
            return BodyDepthPayloadEvidence(
                state: .missing,
                width: frame.depthWidth,
                height: frame.depthHeight,
                depthSHA256: payload?.depthData.map(sha256),
                confidenceSHA256: payload?.depthConfidenceData.map(sha256),
                finitePositiveDepthFraction: nil,
                mediumOrHighConfidenceFraction: nil,
                highConfidenceFraction: nil
            )
        }

        let sampleCount = width * height
        guard sampleCount > 0,
              sampleCount <= Int.max / MemoryLayout<Float32>.size,
              depthData.count == sampleCount * MemoryLayout<Float32>.size,
              payload?.depthConfidenceData == nil
                || payload?.depthConfidenceData?.count == sampleCount else {
            return BodyDepthPayloadEvidence(
                state: .malformed,
                width: width,
                height: height,
                depthSHA256: sha256(depthData),
                confidenceSHA256: payload?.depthConfidenceData.map(sha256),
                finitePositiveDepthFraction: nil,
                mediumOrHighConfidenceFraction: nil,
                highConfidenceFraction: nil
            )
        }

        var finitePositiveCount = 0
        depthData.withUnsafeBytes { bytes in
            for index in 0..<sampleCount {
                let offset = index * 4
                let byte0 = UInt32(bytes[offset])
                let byte1 = UInt32(bytes[offset + 1]) << 8
                let byte2 = UInt32(bytes[offset + 2]) << 16
                let byte3 = UInt32(bytes[offset + 3]) << 24
                let bits = byte0 | byte1 | byte2 | byte3
                let value = Float32(bitPattern: bits)
                if value.isFinite && value > 0 { finitePositiveCount += 1 }
            }
        }

        var mediumOrHighFraction: Double?
        var highFraction: Double?
        if let confidence = payload?.depthConfidenceData {
            let mediumOrHigh = confidence.reduce(into: 0) { count, value in
                if value >= 1 { count += 1 }
            }
            let high = confidence.reduce(into: 0) { count, value in
                if value >= 2 { count += 1 }
            }
            mediumOrHighFraction = Double(mediumOrHigh) / Double(sampleCount)
            highFraction = Double(high) / Double(sampleCount)
        }

        return BodyDepthPayloadEvidence(
            state: .present,
            width: width,
            height: height,
            depthSHA256: sha256(depthData),
            confidenceSHA256: payload?.depthConfidenceData.map(sha256),
            finitePositiveDepthFraction: Double(finitePositiveCount) / Double(sampleCount),
            mediumOrHighConfidenceFraction: mediumOrHighFraction,
            highConfidenceFraction: highFraction
        )
    }

    private static func distance(
        _ lhs: BodyPoseLandmarkEvidence,
        _ rhs: BodyPoseLandmarkEvidence
    ) -> Double {
        hypot(lhs.normalizedX - rhs.normalizedX, lhs.normalizedY - rhs.normalizedY)
    }

    private static func sha256(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}
