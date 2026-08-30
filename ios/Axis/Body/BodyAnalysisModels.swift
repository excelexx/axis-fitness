import Foundation

/// Bytes loaded from a saved Body frame. The store remains responsible for
/// file access; the analysis engine receives an explicit, auditable payload.
struct BodySavedFrameAnalysisPayload: Codable, Hashable {
    let frameID: UUID
    let jpegData: Data
    let depthData: Data?
    let depthConfidenceData: Data?
}

/// A complete saved session plus the source bytes selected for analysis.
struct BodySavedSessionAnalysisPayload: Codable, Hashable {
    let session: BodyScanSession
    let frames: [BodySavedFrameAnalysisPayload]
    /// Capture-time hardware identifier when it is known. `nil` is preserved
    /// rather than guessed from the device performing a later reanalysis.
    let captureDeviceIdentifier: String?
}

enum BodyAnalysisMetricID: String, CaseIterable, Codable, Hashable {
    /// A 2D Vision-landmark observation. This is not a circumference or a body
    /// composition measurement.
    case observedShoulderToHipWidthRatio2D
    /// A 2D Vision-landmark observation. Perspective and pose can affect it.
    case observedTorsoToLegLengthRatio2D

    // Planned anthropometric outputs. The foundation emits these as withheld
    // until an extractor and route-specific validation evidence exist.
    case neckCircumference
    case chestCircumference
    case waistCircumference
    case hipCircumference
    case leftUpperArmCircumference
    case rightUpperArmCircumference
    case leftThighCircumference
    case rightThighCircumference
    case leftCalfCircumference
    case rightCalfCircumference
}

enum BodyAnalysisUnit: String, Codable, Hashable {
    case ratio
    case centimeters
}

enum BodyAnalysisEstimateKind: String, Codable, Hashable {
    /// Directly calculated in normalized image coordinates.
    case observed2DGeometry
    /// Reserved for a future height-scaled, explicitly estimated output.
    case heightScaledEstimate
    /// Reserved for a future depth-assisted, explicitly estimated output.
    case depthAssistedEstimate
}

/// This confidence describes the quality of the input signals used by an
/// algorithm. It is deliberately not labeled as measurement accuracy.
struct BodyAnalysisConfidence: Codable, Hashable {
    enum Basis: String, Codable, Hashable {
        case minimumVisionLandmarkConfidence
        case captureQualityGate
        case depthCoverage
    }

    let value: Double
    let basis: Basis

    init(value: Double, basis: Basis) {
        self.value = min(max(value, 0), 1)
        self.basis = basis
    }
}

struct BodyMetricCandidateEstimate: Codable, Hashable {
    let value: Double
    let unit: BodyAnalysisUnit
    let estimateKind: BodyAnalysisEstimateKind
    let methodIdentifier: String
    let sourceFrameIDs: [UUID]
    let inputConfidence: BodyAnalysisConfidence
    /// Remains nil until an uncertainty method is implemented and validated.
    let uncertaintyLowerBound: Double?
    let uncertaintyUpperBound: Double?
}

enum BodyMetricValidationOutcome: String, Codable, Hashable {
    case passed
    case failed
}

/// A validation claim must be added from a documented study. The engine ships
/// with no claims; constructing a candidate alone never unlocks presentation.
struct BodyMetricValidationClaim: Codable, Hashable {
    let metricID: BodyAnalysisMetricID
    let metricDefinitionVersion: Int
    let algorithmIdentifier: String
    let algorithmVersion: String
    let supportedRoutes: [BodyCaptureRoute]
    let outcome: BodyMetricValidationOutcome
    let evidenceReference: String
    let evaluatedAt: Date
    let minimumInputConfidence: Double
}

struct BodyAnalysisValidationRegistry: Codable, Hashable {
    let claims: [BodyMetricValidationClaim]

    static let empty = BodyAnalysisValidationRegistry(claims: [])
}

enum BodyMetricValidationGateStatus: String, Codable, Hashable {
    case notValidated
    case failedValidation
    case passedForSourceRoute
}

struct BodyMetricValidationGate: Codable, Hashable {
    let status: BodyMetricValidationGateStatus
    let evidenceReference: String?
    let minimumInputConfidence: Double?
}

enum BodyMetricReleaseState: String, Codable, Hashable {
    case eligibleEstimate
    case withheld
}

enum BodyMetricWithheldReason: String, Codable, Hashable {
    case sourcePayloadIncomplete
    case captureQualityRejected
    case captureQualityUnavailable
    case missingRequiredView
    case missingRequiredLandmarks
    case analysisNotImplemented
    case algorithmNotValidated
    case algorithmFailedValidation
    case sourceRouteNotValidated
    case belowValidatedInputConfidence
}

struct BodyAnalyzedMetric: Codable, Hashable, Identifiable {
    let metricID: BodyAnalysisMetricID
    let metricDefinitionVersion: Int
    /// Candidates may be retained locally for engineering evaluation even when
    /// releaseState is withheld. UI code must honor releaseState.
    let candidate: BodyMetricCandidateEstimate?
    let releaseState: BodyMetricReleaseState
    let validationGate: BodyMetricValidationGate
    let withheldReasons: [BodyMetricWithheldReason]

    var id: String { metricID.rawValue }

    /// Defense in depth for decoded/on-disk records. A forged or stale
    /// `releaseState` alone can never make an estimate presentable.
    var isEligibleForPresentation: Bool {
        releaseState == .eligibleEstimate
            && candidate != nil
            && validationGate.status == .passedForSourceRoute
            && validationGate.evidenceReference?.trimmingCharacters(
                in: .whitespacesAndNewlines
            ).isEmpty == false
            && withheldReasons.isEmpty
    }
}

enum BodyPoseLandmarkID: String, CaseIterable, Codable, Hashable {
    case nose
    case neck
    case root
    case leftShoulder
    case rightShoulder
    case leftHip
    case rightHip
    case leftAnkle
    case rightAnkle
}

struct BodyPoseLandmarkEvidence: Codable, Hashable {
    let landmark: BodyPoseLandmarkID
    let normalizedX: Double
    let normalizedY: Double
    let confidence: Double
}

enum BodyDepthPayloadState: String, Codable, Hashable {
    case notExpected
    case missing
    case malformed
    case present
}

/// Coverage is whole-frame sensor coverage, not body-surface coverage and not a
/// statement of metric accuracy.
struct BodyDepthPayloadEvidence: Codable, Hashable {
    let state: BodyDepthPayloadState
    let width: Int?
    let height: Int?
    let depthSHA256: String?
    let confidenceSHA256: String?
    let finitePositiveDepthFraction: Double?
    let mediumOrHighConfidenceFraction: Double?
    let highConfidenceFraction: Double?
}

enum BodyFrameAnalysisIssue: String, Codable, Hashable {
    case invalidJPEG
    case poseRequestFailed
    case noPoseDetected
    case savedQualityRejected
    case savedQualityUnavailable
    case depthMissing
    case depthMalformed
}

struct BodyAnalyzedFrameEvidence: Codable, Hashable, Identifiable {
    let frameID: UUID
    let orientation: BodyOrientation
    let imageSHA256: String
    let imageByteCount: Int
    let visionObservationCount: Int
    let primaryObservationConfidence: Double?
    let landmarks: [BodyPoseLandmarkEvidence]
    let savedCaptureQuality: BodyCaptureQualityResult?
    let depth: BodyDepthPayloadEvidence
    let issues: [BodyFrameAnalysisIssue]

    var id: UUID { frameID }
}

enum BodyAnalysisInputGateState: String, Codable, Hashable {
    case acceptedForCandidateAnalysis
    case rejected
}

struct BodyAnalysisInputQuality: Codable, Hashable {
    let gateState: BodyAnalysisInputGateState
    let requiredOrientations: [BodyOrientation]
    let presentOrientations: [BodyOrientation]
    let missingOrientations: [BodyOrientation]
    let frameCount: Int
    let framesWithAcceptedSavedQuality: Int
    let framesWithUnavailableSavedQuality: Int
    let framesWithRejectedSavedQuality: Int
}

struct BodyAnalysisProvenance: Codable, Hashable {
    let resultSchemaVersion: Int
    let algorithmIdentifier: String
    let algorithmVersion: String
    let visionRequestRevision: Int
    let analyzedAt: Date
    let analysisOSVersion: String
    let sourceSessionID: UUID
    let sourceKind: BodyCaptureKind
    let sourceRoute: BodyCaptureRoute
    let captureDeviceIdentifier: String?
    let sourceHeightPriorCentimeters: Double?
    /// Version 0.1 does not consume a height prior in any candidate.
    let heightPriorWasUsed: Bool
}

enum BodyAnalysisCompletionState: String, Codable, Hashable {
    case inputRejected
    case completedWithAllMetricsWithheld
    case completedWithEligibleEstimates
}

struct BodySessionAnalysisResult: Codable, Hashable, Identifiable {
    let sessionID: UUID
    let completionState: BodyAnalysisCompletionState
    let provenance: BodyAnalysisProvenance
    let inputQuality: BodyAnalysisInputQuality
    let frames: [BodyAnalyzedFrameEvidence]
    let metrics: [BodyAnalyzedMetric]

    var id: UUID { sessionID }

    /// The only values a production dashboard may consider displaying.
    var eligibleEstimates: [BodyAnalyzedMetric] {
        metrics.filter(\.isEligibleForPresentation)
    }
}
