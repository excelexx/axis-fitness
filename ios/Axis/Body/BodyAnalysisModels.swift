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

    // Height-scaled silhouette estimates. They may be shown only with explicit
    // approximate-wellness language; validation remains required for an exact,
    // tape-equivalent, or longitudinal-change claim.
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

    // Repeatable posture observations. These describe alignment in the saved
    // 2D views; they are not diagnoses of a musculoskeletal condition.
    case shoulderTiltMagnitudeDegrees
    case hipTiltMagnitudeDegrees
    case frontalTrunkLeanMagnitudeDegrees
    case headOffsetMagnitudePercent
    case sideTrunkLeanMagnitudeDegrees
}

enum BodyAnalysisUnit: String, Codable, Hashable {
    case ratio
    case centimeters
    case degrees
    /// Percentage of the detected standing body height in the source image.
    case percentBodyHeight
}

enum BodyAnalysisEstimateKind: String, Codable, Hashable {
    /// Directly calculated in normalized image coordinates.
    case observed2DGeometry
    /// Height-scaled silhouette output, explicitly presented as approximate.
    case heightScaledEstimate
    /// Reserved for a future depth-assisted, explicitly estimated output.
    case depthAssistedEstimate
    /// A pose-alignment observation calculated directly from Vision joints.
    case postureObservation2D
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
/// with no claims; constructing a candidate alone never unlocks validated or
/// exact presentation.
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
    case missingHeightPrior
    case analysisNotImplemented
    case algorithmNotValidated
    case algorithmFailedValidation
    case sourceRouteNotValidated
    case belowValidatedInputConfidence
}

struct BodyAnalyzedMetric: Codable, Hashable, Identifiable {
    let metricID: BodyAnalysisMetricID
    let metricDefinitionVersion: Int
    /// `releaseState` governs validated presentation. A candidate may separately
    /// qualify for clearly labelled approximate wellness presentation through
    /// `isWellnessEstimatePresentable` when every input-quality gate passed.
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

    /// A clearly labelled wellness estimate may be shown before a formal
    /// agreement study is complete, but only when the capture itself passed.
    /// Validation-related reasons are preserved and visible in the UI; input
    /// failures, missing views, and missing landmarks always suppress values.
    var isWellnessEstimatePresentable: Bool {
        guard let candidate,
              candidate.value.isFinite,
              candidate.inputConfidence.value >= 0.45 else { return false }
        let blockingReasons: Set<BodyMetricWithheldReason> = [
            .sourcePayloadIncomplete,
            .captureQualityRejected,
            .captureQualityUnavailable,
            .missingRequiredView,
            .missingRequiredLandmarks,
            .missingHeightPrior,
            .analysisNotImplemented,
            .algorithmFailedValidation,
            .belowValidatedInputConfidence
        ]
        return blockingReasons.isDisjoint(with: withheldReasons)
    }
}

enum BodyPoseLandmarkID: String, CaseIterable, Codable, Hashable, Sendable {
    case nose
    case neck
    case root
    case leftShoulder
    case rightShoulder
    case leftHip
    case rightHip
    case leftElbow
    case rightElbow
    case leftWrist
    case rightWrist
    case leftKnee
    case rightKnee
    case leftAnkle
    case rightAnkle
}


/// Compact, orientation-normalized person-mask evidence retained with the
/// analysis. Each row stores the central connected silhouette span at one
/// percent of image height, which is enough to audit circumference estimates
/// without retaining another bitmap.
struct BodySilhouetteEvidence: Codable, Hashable {
    let maskWidth: Int
    let maskHeight: Int
    let personTopRow: Int
    let personBottomRow: Int
    let rowSpans: [BodySilhouetteRowSpan]

    var standingHeightPixels: Double {
        Double(max(personBottomRow - personTopRow + 1, 0))
    }
}

struct BodySilhouetteRowSpan: Codable, Hashable {
    /// Vision normalized Y, where zero is the bottom of the upright image.
    let normalizedY: Double
    let segments: [BodySilhouetteSegment]
}

struct BodySilhouetteSegment: Codable, Hashable {
    let minimumX: Int
    let maximumX: Int

    var widthPixels: Double { Double(max(maximumX - minimumX + 1, 0)) }
    var midpointX: Double { Double(minimumX + maximumX) / 2 }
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
    let silhouette: BodySilhouetteEvidence?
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
