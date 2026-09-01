import CoreImage
import Foundation
import ImageIO
import Vision

enum BodyCaptureQualityIssueCode: String, Codable, Hashable, Sendable {
    case noBody
    case multiplePeople
    case headNotVisible
    case feetNotVisible
    case torsoUnclear
    case nearFrameEdge
    case tooFarAway
    case tooDark
    case tooBright
    case tooBlurry
    case wrongOrientation
    case notLevel
    case deviceMoving
    case depthCoverageLow
    case trackingLimited

    var guidance: String {
        switch self {
        case .noBody:
            "Step fully into the guide, then retake."
        case .multiplePeople:
            "Keep only one person in the frame."
        case .headNotVisible:
            "Move back until your full head is visible."
        case .feetNotVisible:
            "Move back until both feet are inside the frame."
        case .torsoUnclear:
            "Keep your torso clear and your arms slightly away from it."
        case .nearFrameEdge:
            "Leave a little space above your head and below your feet."
        case .tooFarAway:
            "Move a little closer while keeping your whole body visible."
        case .tooDark:
            "Add more even light before retaking."
        case .tooBright:
            "Move away from harsh light before retaking."
        case .tooBlurry:
            "Hold still and clean the lens before retaking."
        case .wrongOrientation:
            "Match the requested front, side, or back guide."
        case .notLevel:
            "Hold the phone upright and level the horizon before retaking."
        case .deviceMoving:
            "Keep the phone still through the countdown."
        case .depthCoverageLow:
            "Hold still and wait for depth to settle before retaking."
        case .trackingLimited:
            "Point at a well-lit, detailed area and wait for tracking."
        }
    }
}

enum BodyCaptureQualitySeverity: String, Codable, Hashable, Sendable {
    case advisory
    case blocking
}

struct BodyCaptureQualityIssue: Codable, Hashable, Identifiable, Sendable {
    let code: BodyCaptureQualityIssueCode
    let severity: BodyCaptureQualitySeverity

    var id: String { code.rawValue }
    var guidance: String { code.guidance }
}

/// A conservative framing check, not a measurement or a claim that the pose is
/// anatomically correct. Analyzer versions are stored with each accepted frame
/// so future capture rules can be compared without silently changing history.
struct BodyCaptureQualityResult: Codable, Hashable, Sendable {
    static let analyzerVersion = 3

    let version: Int
    let checkedAt: Date
    let analysisSucceeded: Bool
    let detectedPersonCount: Int
    let detectedJointCount: Int
    let meanLuminance: Double?
    let issues: [BodyCaptureQualityIssue]
    let sharpnessScore: Double?
    let shadowClippingFraction: Double?
    let highlightClippingFraction: Double?
    let personMaskCoverage: Double?
    let requestedOrientationMatched: Bool?
    /// Input quality only; never measurement confidence or accuracy.
    let qualityScore: Double?
    let sensorEvidence: BodyCaptureSensorEvidence?

    var blocksAcceptance: Bool {
        issues.contains { $0.severity == .blocking }
    }

    var isCurrentAnalyzerEvidence: Bool {
        version == Self.analyzerVersion && analysisSucceeded
    }

    var primaryIssue: BodyCaptureQualityIssue? {
        issues.first { $0.severity == .blocking } ?? issues.first
    }

    var statusText: String {
        if !analysisSucceeded {
            return "Quality check unavailable · review this view manually"
        }
        return primaryIssue?.guidance ?? "Whole body detected · ready to save"
    }
}

enum BodyCaptureQualityAnalyzer {
    static func analyze(
        jpegData: Data,
        orientation: BodyOrientation,
        sensorEvidence: BodyCaptureSensorEvidence = .unavailable
    ) async -> BodyCaptureQualityResult {
        await Task.detached(priority: .userInitiated) {
            analyzeSynchronously(
                jpegData: jpegData,
                orientation: orientation,
                sensorEvidence: sensorEvidence
            )
        }.value
    }

    private static func analyzeSynchronously(
        jpegData: Data,
        orientation: BodyOrientation,
        sensorEvidence: BodyCaptureSensorEvidence
    ) -> BodyCaptureQualityResult {
        let imageStatistics = imageStatistics(of: jpegData)
        let luminance = imageStatistics?.meanLuminance
        let request = VNDetectHumanBodyPoseRequest()
        let faceRequest = VNDetectFaceRectanglesRequest()
        let segmentationRequest = VNGeneratePersonSegmentationRequest()
        segmentationRequest.qualityLevel = .balanced
        segmentationRequest.outputPixelFormat = kCVPixelFormatType_OneComponent8

        do {
            guard let source = CGImageSourceCreateWithData(jpegData as CFData, nil),
                  let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
                throw BodyCaptureQualityAnalyzerError.invalidImage
            }
            let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil)
                as? [CFString: Any]
            let rawOrientation = (properties?[kCGImagePropertyOrientation] as? NSNumber)?.uint32Value ?? 1
            let imageOrientation = CGImagePropertyOrientation(rawValue: rawOrientation) ?? .up
            let handler = VNImageRequestHandler(
                cgImage: image,
                orientation: imageOrientation,
                options: [:]
            )
            try handler.perform([request, segmentationRequest, faceRequest])
            let observations = request.results ?? []
            let maskCoverage = segmentationRequest.results?.first.flatMap {
                personMaskCoverage(pixelBuffer: $0.pixelBuffer)
            }
            guard let observation = observations.max(by: { $0.confidence < $1.confidence }) else {
                return result(
                    analysisSucceeded: true,
                    people: 0,
                    joints: 0,
                    luminance: luminance,
                    issues: [blocking(.noBody)]
                        + imageIssues(for: imageStatistics)
                        + sensorIssues(for: sensorEvidence),
                    statistics: imageStatistics,
                    maskCoverage: maskCoverage,
                    orientationMatched: nil,
                    sensorEvidence: sensorEvidence
                )
            }

            let confidentPoints = observation.availableJointNames.compactMap { name -> VNRecognizedPoint? in
                guard let point = try? observation.recognizedPoint(name),
                      point.confidence >= 0.18 else { return nil }
                return point
            }
            // Re-evaluate sharpness over the detected person rather than the
            // whole still. A crisp wall or floor must not hide motion blur on
            // the subject Axis will actually measure.
            let bodyImageStatistics = Self.imageStatistics(
                of: jpegData,
                sharpnessRegion: bodyRegion(for: confidentPoints.map(\.location))
            ) ?? imageStatistics

            func has(_ name: VNHumanBodyPoseObservation.JointName) -> Bool {
                guard let point = try? observation.recognizedPoint(name) else { return false }
                return point.confidence >= 0.18
            }

            func point(_ name: VNHumanBodyPoseObservation.JointName) -> VNRecognizedPoint? {
                guard let recognized = try? observation.recognizedPoint(name),
                      recognized.confidence >= 0.18 else { return nil }
                return recognized
            }

            var issues: [BodyCaptureQualityIssue] = []
            if observations.count > 1 {
                issues.append(blocking(.multiplePeople))
            }

            // A visible neck cannot prove that the top of the head is inside
            // the image. The exact saved frame must contain the pose nose.
            let headPoint = point(.nose)
            if headPoint == nil {
                issues.append(blocking(.headNotVisible))
            }

            let leftAnkle = point(.leftAnkle)
            let rightAnkle = point(.rightAnkle)
            let feetAreVisible = orientation == .side
                ? (leftAnkle != nil || rightAnkle != nil)
                : (leftAnkle != nil && rightAnkle != nil)
            if !feetAreVisible {
                issues.append(blocking(.feetNotVisible))
            }

            let torsoJointCount = [
                VNHumanBodyPoseObservation.JointName.root,
                .leftShoulder,
                .rightShoulder,
                .leftHip,
                .rightHip
            ].filter(has).count
            if torsoJointCount < 4 {
                issues.append(blocking(.torsoUnclear))
            }
            let limbJointCount = [
                VNHumanBodyPoseObservation.JointName.leftElbow,
                .rightElbow,
                .leftKnee,
                .rightKnee
            ].filter(has).count
            let minimumLimbJoints = orientation == .side ? 2 : 4
            if limbJointCount < minimumLimbJoints {
                issues.append(blocking(.torsoUnclear))
            }

            if let headPoint {
                let lowestVisibleFoot = [leftAnkle, rightAnkle]
                    .compactMap { $0?.location.y }
                    .min()
                if headPoint.location.y > 0.965 || (lowestVisibleFoot ?? 1) < 0.025 {
                    issues.append(blocking(.nearFrameEdge))
                }
            }

            if confidentPoints.count >= 5 {
                let ys = confidentPoints.map(\.location.y)
                if let minimumY = ys.min(), let maximumY = ys.max(), maximumY - minimumY < 0.42 {
                    issues.append(blocking(.tooFarAway))
                }
            }

            let orientationMatched = requestedOrientationMatch(
                requested: orientation,
                points: observation,
                frontalFaceVisible: (faceRequest.results ?? []).contains {
                    $0.confidence >= 0.35 && $0.boundingBox.width >= 0.018
                }
            )
            if orientationMatched != true {
                issues.append(blocking(.wrongOrientation))
            }

            issues.append(contentsOf: imageIssues(for: bodyImageStatistics))
            issues.append(contentsOf: sensorIssues(for: sensorEvidence))
            issues = deduplicated(issues)

            return result(
                analysisSucceeded: true,
                people: observations.count,
                joints: confidentPoints.count,
                luminance: luminance,
                issues: issues,
                statistics: bodyImageStatistics,
                maskCoverage: maskCoverage,
                orientationMatched: orientationMatched,
                sensorEvidence: sensorEvidence
            )
        } catch {
            // Vision being temporarily unavailable should not trap a person in
            // capture. The absence of issues means "not blocked"; the zero
            // counts in the manifest make the unavailable check auditable.
            return result(
                analysisSucceeded: false,
                people: 0,
                joints: 0,
                luminance: luminance,
                issues: imageIssues(for: imageStatistics)
                    + sensorIssues(for: sensorEvidence),
                statistics: imageStatistics,
                maskCoverage: nil,
                orientationMatched: nil,
                sensorEvidence: sensorEvidence
            )
        }
    }

    private static func result(
        analysisSucceeded: Bool,
        people: Int,
        joints: Int,
        luminance: Double?,
        issues: [BodyCaptureQualityIssue],
        statistics: BodyImageStatistics?,
        maskCoverage: Double?,
        orientationMatched: Bool?,
        sensorEvidence: BodyCaptureSensorEvidence
    ) -> BodyCaptureQualityResult {
        let blockingCount = issues.filter { $0.severity == .blocking }.count
        let advisoryCount = issues.count - blockingCount
        let base = analysisSucceeded ? 1.0 : 0.5
        let score = max(
            0,
            min(1, base - Double(blockingCount) * 0.22 - Double(advisoryCount) * 0.07)
        )
        return BodyCaptureQualityResult(
            version: BodyCaptureQualityResult.analyzerVersion,
            checkedAt: Date(),
            analysisSucceeded: analysisSucceeded,
            detectedPersonCount: people,
            detectedJointCount: joints,
            meanLuminance: luminance,
            issues: deduplicated(issues),
            sharpnessScore: statistics?.sharpnessScore,
            shadowClippingFraction: statistics?.shadowClippingFraction,
            highlightClippingFraction: statistics?.highlightClippingFraction,
            personMaskCoverage: maskCoverage,
            requestedOrientationMatched: orientationMatched,
            qualityScore: score,
            sensorEvidence: sensorEvidence
        )
    }

    private static func blocking(_ code: BodyCaptureQualityIssueCode) -> BodyCaptureQualityIssue {
        BodyCaptureQualityIssue(code: code, severity: .blocking)
    }

    private static func advisory(_ code: BodyCaptureQualityIssueCode) -> BodyCaptureQualityIssue {
        BodyCaptureQualityIssue(code: code, severity: .advisory)
    }

    private static func imageIssues(
        for statistics: BodyImageStatistics?
    ) -> [BodyCaptureQualityIssue] {
        guard let statistics else { return [] }
        var issues: [BodyCaptureQualityIssue] = []
        if statistics.meanLuminance < 0.075
            || statistics.shadowClippingFraction > 0.42 {
            issues.append(advisory(.tooDark))
        }
        if statistics.meanLuminance > 0.94
            || statistics.highlightClippingFraction > 0.36 {
            issues.append(advisory(.tooBright))
        }
        if statistics.sharpnessScore < 0.017 {
            issues.append(blocking(.tooBlurry))
        }
        return issues
    }

    private static func sensorIssues(
        for evidence: BodyCaptureSensorEvidence
    ) -> [BodyCaptureQualityIssue] {
        var issues: [BodyCaptureQualityIssue] = []
        if let roll = evidence.deviceRollDegrees, abs(roll) > 8 {
            issues.append(blocking(.notLevel))
        }
        if let motion = evidence.deviceMotionScore, motion > 0.45 {
            issues.append(blocking(.deviceMoving))
        }
        if let tracking = evidence.trackingState,
           tracking != "normal" {
            issues.append(blocking(.trackingLimited))
        }
        if evidence.depthFiniteFraction != nil,
           !BodyDepthCaptureReadinessGate.isReady(
               finiteDepthFraction: evidence.depthFiniteFraction,
               mediumOrHighConfidenceFraction: evidence.depthMediumOrHighConfidenceFraction
           ) {
            issues.append(blocking(.depthCoverageLow))
        }
        return issues
    }

    private static func requestedOrientationMatch(
        requested: BodyOrientation,
        points: VNHumanBodyPoseObservation,
        frontalFaceVisible: Bool
    ) -> Bool? {
        guard let leftShoulder = try? points.recognizedPoint(.leftShoulder),
              let rightShoulder = try? points.recognizedPoint(.rightShoulder),
              let leftHip = try? points.recognizedPoint(.leftHip),
              let rightHip = try? points.recognizedPoint(.rightHip),
              [leftShoulder, rightShoulder, leftHip, rightHip]
                .allSatisfy({ $0.confidence >= 0.18 }) else { return nil }

        let shoulderWidth = abs(leftShoulder.location.x - rightShoulder.location.x)
        let hipWidth = abs(leftHip.location.x - rightHip.location.x)
        let axialWidth = max(shoulderWidth, hipWidth)
        return BodyLiveOrientationGate.matches(
            requested: requested,
            axialWidth: Double(axialWidth),
            leftShoulderX: Double(leftShoulder.location.x),
            rightShoulderX: Double(rightShoulder.location.x),
            leftHipX: Double(leftHip.location.x),
            rightHipX: Double(rightHip.location.x),
            frontalFaceVisible: frontalFaceVisible
        )
    }

    private static func personMaskCoverage(pixelBuffer: CVPixelBuffer) -> Double? {
        CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(pixelBuffer) else { return nil }
        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)
        let rowBytes = CVPixelBufferGetBytesPerRow(pixelBuffer)
        guard width > 0, height > 0 else { return nil }

        var personPixels = 0
        for row in 0..<height {
            let bytes = base.advanced(by: row * rowBytes).assumingMemoryBound(to: UInt8.self)
            for column in 0..<width where bytes[column] >= 128 {
                personPixels += 1
            }
        }
        return Double(personPixels) / Double(width * height)
    }

    private static func deduplicated(
        _ issues: [BodyCaptureQualityIssue]
    ) -> [BodyCaptureQualityIssue] {
        var seen: Set<BodyCaptureQualityIssueCode> = []
        return issues.filter { seen.insert($0.code).inserted }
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

    private static func imageStatistics(
        of data: Data,
        sharpnessRegion: CGRect? = nil
    ) -> BodyImageStatistics? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 160
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(
            source,
            0,
            options as CFDictionary
        ) else { return nil }

        let width = image.width
        let height = image.height
        let rowBytes = width * 4
        var pixels = [UInt8](repeating: 0, count: rowBytes * height)
        guard let context = CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: rowBytes,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))

        var luminance = [Double](repeating: 0, count: width * height)
        var sum = 0.0
        var shadows = 0
        var highlights = 0
        for index in 0..<(width * height) {
            let offset = index * 4
            let value = (
                0.2126 * Double(pixels[offset])
                    + 0.7152 * Double(pixels[offset + 1])
                    + 0.0722 * Double(pixels[offset + 2])
            ) / 255
            luminance[index] = value
            sum += value
            if value <= 0.035 { shadows += 1 }
            if value >= 0.965 { highlights += 1 }
        }

        var gradientSum = 0.0
        var gradientCount = 0
        if width > 1, height > 1 {
            let minimumX = max(1, Int((sharpnessRegion?.minX ?? 0) * CGFloat(width)))
            let maximumX = min(
                width - 1,
                Int((sharpnessRegion?.maxX ?? 1) * CGFloat(width))
            )
            // Vision uses a lower-left origin; the transformed thumbnail rows
            // are top-to-bottom.
            let minimumY = max(
                1,
                Int((1 - (sharpnessRegion?.maxY ?? 1)) * CGFloat(height))
            )
            let maximumY = min(
                height - 1,
                Int((1 - (sharpnessRegion?.minY ?? 0)) * CGFloat(height))
            )
            if maximumX >= minimumX, maximumY >= minimumY {
                for y in minimumY...maximumY {
                    for x in minimumX...maximumX {
                        let index = y * width + x
                        gradientSum += abs(luminance[index] - luminance[index - 1])
                        gradientSum += abs(luminance[index] - luminance[index - width])
                        gradientCount += 2
                    }
                }
            }
        }
        let count = max(width * height, 1)
        return BodyImageStatistics(
            meanLuminance: sum / Double(count),
            shadowClippingFraction: Double(shadows) / Double(count),
            highlightClippingFraction: Double(highlights) / Double(count),
            sharpnessScore: gradientCount > 0
                ? gradientSum / Double(gradientCount)
                : 0
        )
    }
}

private struct BodyImageStatistics {
    let meanLuminance: Double
    let shadowClippingFraction: Double
    let highlightClippingFraction: Double
    let sharpnessScore: Double
}

private enum BodyCaptureQualityAnalyzerError: Error {
    case invalidImage
}
