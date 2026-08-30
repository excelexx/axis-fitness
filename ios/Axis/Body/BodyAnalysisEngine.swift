import CoreGraphics
import CryptoKit
import Foundation
import ImageIO
import Vision

/// On-device analysis foundation for saved Body captures. Version 0.1 produces
/// two scale-independent 2D landmark candidates for evaluation and explicitly
/// withholds planned anthropometric metrics. It does not reconstruct a mesh,
/// infer body composition, or claim medical/clinical accuracy.
enum BodyAnalysisEngine {
    static let algorithmIdentifier = "com.festyve.axis.body.analysis"
    static let algorithmVersion = "0.1.0"
    static let resultSchemaVersion = 1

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
            $0.savedCaptureQuality?.blocksAcceptance == true
        }.count
        let unavailableQualityCount = analyzedFrames.filter {
            guard let quality = $0.savedCaptureQuality else { return true }
            return !quality.analysisSucceeded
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

        let candidates = candidateEstimates(from: analyzedFrames)
        let metrics = BodyAnalysisMetricID.allCases.map { metricID in
            makeMetric(
                metricID: metricID,
                candidate: candidates[metricID],
                sourceRoute: payload.session.route,
                inputQuality: inputQuality,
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
            heightPriorWasUsed: false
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
                savedCaptureQuality: frame.quality,
                depth: depthEvidence(frame: frame, payload: nil, route: route),
                issues: [.invalidJPEG]
            )
        }

        var issues: [BodyFrameAnalysisIssue] = []
        if frame.quality == nil || frame.quality?.analysisSucceeded == false {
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
    }

    private static func poseEvidence(from data: Data) -> PoseResult {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            return PoseResult(
                state: .invalidJPEG,
                observationCount: 0,
                primaryConfidence: nil,
                landmarks: []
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
                landmarks: []
            )
        }

        let observations = request.results ?? []
        guard let primary = observations.max(by: { $0.confidence < $1.confidence }) else {
            return PoseResult(
                state: .noPose,
                observationCount: 0,
                primaryConfidence: nil,
                landmarks: []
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
            landmarks: landmarks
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
        (.leftAnkle, .leftAnkle),
        (.rightAnkle, .rightAnkle)
    ]

    private static func candidateEstimates(
        from frames: [BodyAnalyzedFrameEvidence]
    ) -> [BodyAnalysisMetricID: BodyMetricCandidateEstimate] {
        guard let frame = frames.first(where: { $0.orientation == .front })
            ?? frames.first(where: { $0.orientation == .back }) else {
            return [:]
        }

        let points = Dictionary(
            frame.landmarks.map { ($0.landmark, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        var results: [BodyAnalysisMetricID: BodyMetricCandidateEstimate] = [:]

        if let leftShoulder = points[.leftShoulder],
           let rightShoulder = points[.rightShoulder],
           let leftHip = points[.leftHip],
           let rightHip = points[.rightHip] {
            let shoulderWidth = distance(leftShoulder, rightShoulder)
            let hipWidth = distance(leftHip, rightHip)
            if shoulderWidth.isFinite, hipWidth > 0.01 {
                let confidence = [leftShoulder, rightShoulder, leftHip, rightHip]
                    .map(\.confidence).min() ?? 0
                results[.observedShoulderToHipWidthRatio2D] = BodyMetricCandidateEstimate(
                    value: shoulderWidth / hipWidth,
                    unit: .ratio,
                    estimateKind: .observed2DGeometry,
                    methodIdentifier: "vision.landmark-width-ratio.v1",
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

        if let neck = points[.neck],
           let root = points[.root],
           let leftAnkle = points[.leftAnkle],
           let rightAnkle = points[.rightAnkle] {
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
                    methodIdentifier: "vision.landmark-length-ratio.v1",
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

        return results
    }

    private static func makeMetric(
        metricID: BodyAnalysisMetricID,
        candidate: BodyMetricCandidateEstimate?,
        sourceRoute: BodyCaptureRoute,
        inputQuality: BodyAnalysisInputQuality,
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
            if inputQuality.frameCount < inputQuality.requiredOrientations.count {
                reasons.append(.sourcePayloadIncomplete)
            }
        }

        if candidate == nil {
            if metricID == .observedShoulderToHipWidthRatio2D
                || metricID == .observedTorsoToLegLengthRatio2D {
                reasons.append(.missingRequiredLandmarks)
            } else {
                reasons.append(.analysisNotImplemented)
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
