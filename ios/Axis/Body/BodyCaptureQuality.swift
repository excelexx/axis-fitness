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
    static let analyzerVersion = 1

    let version: Int
    let checkedAt: Date
    let analysisSucceeded: Bool
    let detectedPersonCount: Int
    let detectedJointCount: Int
    let meanLuminance: Double?
    let issues: [BodyCaptureQualityIssue]

    var blocksAcceptance: Bool {
        issues.contains { $0.severity == .blocking }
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
        orientation: BodyOrientation
    ) async -> BodyCaptureQualityResult {
        await Task.detached(priority: .userInitiated) {
            analyzeSynchronously(jpegData: jpegData, orientation: orientation)
        }.value
    }

    private static func analyzeSynchronously(
        jpegData: Data,
        orientation: BodyOrientation
    ) -> BodyCaptureQualityResult {
        let luminance = meanLuminance(of: jpegData)
        let request = VNDetectHumanBodyPoseRequest()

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
            try handler.perform([request])
            let observations = request.results ?? []
            guard let observation = observations.max(by: { $0.confidence < $1.confidence }) else {
                return result(
                    analysisSucceeded: true,
                    people: 0,
                    joints: 0,
                    luminance: luminance,
                    issues: [blocking(.noBody)] + lightingIssues(for: luminance)
                )
            }

            let confidentPoints = observation.availableJointNames.compactMap { name -> VNRecognizedPoint? in
                guard let point = try? observation.recognizedPoint(name),
                      point.confidence >= 0.18 else { return nil }
                return point
            }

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
                issues.append(advisory(.multiplePeople))
            }

            let headPoint = point(.nose) ?? point(.neck)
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
            if torsoJointCount < 3 {
                issues.append(advisory(.torsoUnclear))
            }

            if let headPoint {
                let lowestVisibleFoot = [leftAnkle, rightAnkle]
                    .compactMap { $0?.location.y }
                    .min()
                if headPoint.location.y > 0.965 || (lowestVisibleFoot ?? 1) < 0.025 {
                    issues.append(advisory(.nearFrameEdge))
                }
            }

            if confidentPoints.count >= 5 {
                let ys = confidentPoints.map(\.location.y)
                if let minimumY = ys.min(), let maximumY = ys.max(), maximumY - minimumY < 0.42 {
                    issues.append(advisory(.tooFarAway))
                }
            }

            issues.append(contentsOf: lightingIssues(for: luminance))
            issues = deduplicated(issues)

            return result(
                analysisSucceeded: true,
                people: observations.count,
                joints: confidentPoints.count,
                luminance: luminance,
                issues: issues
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
                issues: lightingIssues(for: luminance)
            )
        }
    }

    private static func result(
        analysisSucceeded: Bool,
        people: Int,
        joints: Int,
        luminance: Double?,
        issues: [BodyCaptureQualityIssue]
    ) -> BodyCaptureQualityResult {
        BodyCaptureQualityResult(
            version: BodyCaptureQualityResult.analyzerVersion,
            checkedAt: Date(),
            analysisSucceeded: analysisSucceeded,
            detectedPersonCount: people,
            detectedJointCount: joints,
            meanLuminance: luminance,
            issues: issues
        )
    }

    private static func blocking(_ code: BodyCaptureQualityIssueCode) -> BodyCaptureQualityIssue {
        BodyCaptureQualityIssue(code: code, severity: .blocking)
    }

    private static func advisory(_ code: BodyCaptureQualityIssueCode) -> BodyCaptureQualityIssue {
        BodyCaptureQualityIssue(code: code, severity: .advisory)
    }

    private static func lightingIssues(for luminance: Double?) -> [BodyCaptureQualityIssue] {
        guard let luminance else { return [] }
        if luminance < 0.075 { return [advisory(.tooDark)] }
        if luminance > 0.94 { return [advisory(.tooBright)] }
        return []
    }

    private static func deduplicated(
        _ issues: [BodyCaptureQualityIssue]
    ) -> [BodyCaptureQualityIssue] {
        var seen: Set<BodyCaptureQualityIssueCode> = []
        return issues.filter { seen.insert($0.code).inserted }
    }

    private static func meanLuminance(of data: Data) -> Double? {
        guard let image = CIImage(data: data),
              let filter = CIFilter(name: "CIAreaAverage") else { return nil }
        filter.setValue(image, forKey: kCIInputImageKey)
        filter.setValue(CIVector(cgRect: image.extent), forKey: kCIInputExtentKey)
        guard let output = filter.outputImage else { return nil }

        var pixel = [UInt8](repeating: 0, count: 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        CIContext(options: [.cacheIntermediates: false]).render(
            output,
            toBitmap: &pixel,
            rowBytes: 4,
            bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
            format: .RGBA8,
            colorSpace: colorSpace
        )
        return (
            0.2126 * Double(pixel[0])
                + 0.7152 * Double(pixel[1])
                + 0.0722 * Double(pixel[2])
        ) / 255.0
    }
}

private enum BodyCaptureQualityAnalyzerError: Error {
    case invalidImage
}
