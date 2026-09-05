import CoreGraphics
import Foundation

/// The small, normalized piece of Vision output needed to decide whether the
/// subject is actually in a repeatable selfie position.
///
/// Keeping this independent of Vision makes the thresholds deterministic and
/// unit-testable. `CameraController` is the adapter that turns a camera frame
/// into this value.
struct FacePositionObservation: Equatable, Sendable {
    let faceCount: Int
    let boundingBox: CGRect?
    let yawDegrees: Double?
    let rollDegrees: Double?
}

/// The four semantic landmarks used by the capture guide.
///
/// Semantic keys matter here: Vision can return pupils on one frame and omit
/// them on the next. A positional array would then compare an eye to a nose and
/// could approve a visibly misaligned capture. A quarter profile may expose
/// only one eye, so side-only callers can work with three of these four keys.
enum FaceLandmarkAnchor: String, CaseIterable, Hashable, Sendable {
    case leftEye
    case rightEye
    case nose
    case mouth
}

/// Normalized Vision landmarks for the live face capture guide.
///
/// Points remain in Vision's lower-left coordinate system here. Keeping the
/// detector output independent of SwiftUI lets the preview apply its actual
/// aspect-fill crop and selfie mirroring in one tested conversion rather than
/// baking display assumptions into the camera pipeline.
struct FaceLandmarkOverlay: Equatable, Sendable {
    /// Low-confidence landmarks flicker and can appear attached to the wrong
    /// feature. The face rectangle still drives guidance below this threshold;
    /// only the decorative overlay is suppressed.
    static let minimumObservationConfidence = 0.55

    /// A side view can legitimately hide the far eye from Vision. Nose,
    /// mouth, and either eye still provide a stable three-point guide; frontal
    /// capture paths explicitly require all four anchors before they approve a
    /// photograph.
    static let minimumVisibleAnchorCount = 3

    let anchors: [FaceLandmarkAnchor: CGPoint]
    let boundingBox: CGRect
    let sourceAspectRatio: Double
    let observationConfidence: Double

    var keyPoints: [CGPoint] {
        FaceLandmarkAnchor.allCases.compactMap { anchors[$0] }
    }

    var hasAllAnchors: Bool {
        FaceLandmarkAnchor.allCases.allSatisfy { anchors[$0] != nil }
    }

    /// Vision landmark regions are normalized inside the detected face box,
    /// while preview projection expects full-image normalized coordinates.
    /// Keeping this conversion pure makes the riskiest part of overlay
    /// alignment directly testable.
    static func imagePoint(
        fromFaceLocalPoint point: CGPoint,
        boundingBox: CGRect
    ) -> CGPoint {
        CGPoint(
            x: boundingBox.minX + point.x * boundingBox.width,
            y: boundingBox.minY + point.y * boundingBox.height
        )
    }

    init?(
        anchors: [FaceLandmarkAnchor: CGPoint],
        boundingBox: CGRect,
        sourceAspectRatio: Double,
        observationConfidence: Double
    ) {
        guard observationConfidence.isFinite,
              observationConfidence >= Self.minimumObservationConfidence,
              sourceAspectRatio.isFinite,
              sourceAspectRatio > 0,
              boundingBox.width > 0,
              boundingBox.height > 0,
              anchors.count >= Self.minimumVisibleAnchorCount,
              anchors[.nose] != nil,
              anchors[.mouth] != nil,
              anchors[.leftEye] != nil || anchors[.rightEye] != nil else { return nil }

        self.anchors = anchors
        self.boundingBox = boundingBox
        self.sourceAspectRatio = sourceAspectRatio
        self.observationConfidence = observationConfidence
    }

    /// Converts one full-image Vision point into an aspect-filled preview.
    /// The live front-camera preview is mirrored, while Vision analyses the
    /// unmirrored buffer, so x is reflected only at this final display step.
    func previewPoint(
        for visionPoint: CGPoint,
        in previewSize: CGSize,
        mirrored: Bool = true
    ) -> CGPoint {
        Self.previewPoint(
            visionPoint,
            sourceAspectRatio: sourceAspectRatio,
            in: previewSize,
            mirrored: mirrored
        )
    }

    static func previewPoint(
        _ visionPoint: CGPoint,
        sourceAspectRatio: Double,
        in previewSize: CGSize,
        mirrored: Bool = true
    ) -> CGPoint {
        guard previewSize.width > 0, previewSize.height > 0 else { return .zero }

        let previewAspect = Double(previewSize.width / previewSize.height)
        let renderedWidth: Double
        let renderedHeight: Double
        if sourceAspectRatio > previewAspect {
            renderedHeight = Double(previewSize.height)
            renderedWidth = renderedHeight * sourceAspectRatio
        } else {
            renderedWidth = Double(previewSize.width)
            renderedHeight = renderedWidth / sourceAspectRatio
        }

        let horizontalCrop = (renderedWidth - Double(previewSize.width)) / 2
        let verticalCrop = (renderedHeight - Double(previewSize.height)) / 2
        var x = Double(visionPoint.x) * renderedWidth - horizontalCrop
        if mirrored { x = Double(previewSize.width) - x }
        let y = (1 - Double(visionPoint.y)) * renderedHeight - verticalCrop
        return CGPoint(x: x, y: y)
    }
}

/// Fixed hollow rings shown behind the available live face dots.
///
/// A repeat check-in uses landmarks from the saved reference photograph. A
/// first baseline freezes the person's own facial proportions into an ideal
/// centered face box, so the guide asks for repeatable positioning without
/// penalizing natural differences in eye or mouth spacing.
struct FaceDotTarget: Equatable, Sendable {
    /// Every live Face check-in is rendered in this fixed 3:4 guide space.
    /// Reference photographs can be square, landscape, or carry a different
    /// crop, so their full-image normalized coordinates must not leak into the
    /// rings shown over the portrait camera preview.
    static let guideAspectRatio = 3.0 / 4.0
    static let guideFaceWidth = CGFloat(0.47)
    static let maximumGuideFaceHeight = CGFloat(0.72)

    let anchors: [FaceLandmarkAnchor: CGPoint]
    let boundingBox: CGRect
    let sourceAspectRatio: Double

    init(_ overlay: FaceLandmarkOverlay) {
        let source = overlay.boundingBox

        // A normalized face-box height/width ratio contains the source image's
        // aspect ratio. Remove that contribution before expressing the same
        // physical face proportions in the portrait guide coordinate system.
        let sourceAspect = CGFloat(overlay.sourceAspectRatio)
        let guideAspect = CGFloat(Self.guideAspectRatio)
        let physicalFaceAspect = (source.height / source.width) / sourceAspect
        let targetHeight = min(
            Self.maximumGuideFaceHeight,
            Self.guideFaceWidth * physicalFaceAspect * guideAspect
        )
        let targetBox = CGRect(
            x: 0.5 - Self.guideFaceWidth / 2,
            y: 0.5 - targetHeight / 2,
            width: Self.guideFaceWidth,
            height: targetHeight
        )

        var mapped: [FaceLandmarkAnchor: CGPoint] = [:]
        for anchor in FaceLandmarkAnchor.allCases {
            guard let point = overlay.anchors[anchor] else { continue }
            let u = (point.x - source.minX) / source.width
            let v = (point.y - source.minY) / source.height
            mapped[anchor] = CGPoint(
                x: targetBox.minX + u * targetBox.width,
                y: targetBox.minY + v * targetBox.height
            )
        }

        anchors = mapped
        boundingBox = targetBox
        sourceAspectRatio = Self.guideAspectRatio
    }

    static func baseline(from overlay: FaceLandmarkOverlay) -> FaceDotTarget? {
        guard overlay.boundingBox.width > 0,
              overlay.boundingBox.height > 0,
              overlay.hasAllAnchors else { return nil }
        return FaceDotTarget(overlay)
    }

    /// Side profiles frequently hide one eye. The three remaining semantic
    /// anchors are enough for the skin scan's short-lived per-angle target,
    /// while the frontal Face workflow continues to use `baseline(from:)` and
    /// therefore remains four-dot strict.
    static func sideBaseline(from overlay: FaceLandmarkOverlay) -> FaceDotTarget? {
        guard overlay.boundingBox.width > 0,
              overlay.boundingBox.height > 0,
              overlay.anchors.count >= FaceLandmarkOverlay.minimumVisibleAnchorCount,
              overlay.anchors[.nose] != nil,
              overlay.anchors[.mouth] != nil,
              overlay.anchors[.leftEye] != nil || overlay.anchors[.rightEye] != nil else {
            return nil
        }
        return FaceDotTarget(overlay)
    }

    /// A first-session guide is frozen only from a repeatable frame. Freezing
    /// the very first landmark detection can preserve a turned or transitioning
    /// face shape that a later straight-on capture can never match.
    static func baselineCandidate(from sample: FaceCaptureFrameSample) -> FaceDotTarget? {
        guard FaceCaptureFraming.hint(
            position: sample.position,
            referenceHint: nil,
            referenceMatchRequired: false
        ) == .good,
        sample.quality.isStable,
        sample.quality.isSharp,
        let landmarks = sample.landmarkOverlay,
        landmarks.hasAllAnchors else { return nil }
        return baseline(from: landmarks)
    }

    /// Uses the same canonical box for the reference distance gate and the dot
    /// rings. Otherwise a square baseline can ask the live camera to satisfy a
    /// raw normalized face width from one crop while its dots target a different
    /// aspect-filled width on screen.
    func referencePosition(
        preserving pose: FacePositionObservation
    ) -> FacePositionObservation {
        FacePositionObservation(
            faceCount: pose.faceCount,
            boundingBox: boundingBox,
            yawDegrees: pose.yawDegrees,
            rollDegrees: pose.rollDegrees
        )
    }

    func previewPoint(
        for point: CGPoint,
        in previewSize: CGSize,
        mirrored: Bool = true
    ) -> CGPoint {
        FaceLandmarkOverlay.previewPoint(
            point,
            sourceAspectRatio: sourceAspectRatio,
            in: previewSize,
            mirrored: mirrored
        )
    }
}

enum FaceDotAdjustment: Equatable, Sendable {
    case moveLeft
    case moveRight
    case raisePhone
    case lowerPhone
    case align

    var framingHint: FaceCaptureFramingHint {
        switch self {
        case .moveLeft: return .moveLeft
        case .moveRight: return .moveRight
        case .raisePhone: return .raisePhone
        case .lowerPhone: return .lowerPhone
        case .align: return .matchDots
        }
    }
}

/// Pure dot-to-ring alignment result. Errors are normalized by inter-eye
/// distance (or its face-width equivalent when a side view hides one eye),
/// which keeps the threshold stable across screen sizes and camera resolutions.
struct FaceDotAlignmentAssessment: Equatable, Sendable {
    // Hand-held landmark jitter made the original 0.075 / 0.10 limits feel
    // like pixel-perfect aiming. These limits are 60% more forgiving: at the
    // normal 50–70 point inter-eye span, a whole-face drift of roughly 6–8
    // points passes while a visibly misplaced point around 8–11 points does
    // not. The rings use the same visual allowance.
    static let maximumRMSError = 0.12
    static let maximumPointError = 0.16
    private static let estimatedInterEyeToFaceWidthRatio = 0.43

    let matches: Bool
    let rmsError: Double
    let maximumError: Double
    let adjustment: FaceDotAdjustment

    static func assess(
        live: FaceLandmarkOverlay?,
        target: FaceDotTarget?,
        previewSize: CGSize = CGSize(width: 300, height: 400),
        minimumMatchedAnchors: Int = FaceLandmarkAnchor.allCases.count
    ) -> FaceDotAlignmentAssessment? {
        guard let live, let target,
              previewSize.width > 0, previewSize.height > 0 else { return nil }

        let requiredCount = min(
            FaceLandmarkAnchor.allCases.count,
            max(FaceLandmarkOverlay.minimumVisibleAnchorCount, minimumMatchedAnchors)
        )
        let matchedAnchors = FaceLandmarkAnchor.allCases.filter {
            live.anchors[$0] != nil && target.anchors[$0] != nil
        }
        guard matchedAnchors.count >= requiredCount,
              matchedAnchors.contains(.nose),
              matchedAnchors.contains(.mouth),
              matchedAnchors.contains(.leftEye) || matchedAnchors.contains(.rightEye) else {
            return nil
        }

        let interEye: Double
        if let targetLeft = target.anchors[.leftEye],
           let targetRight = target.anchors[.rightEye] {
            let targetLeftDisplay = target.previewPoint(for: targetLeft, in: previewSize)
            let targetRightDisplay = target.previewPoint(for: targetRight, in: previewSize)
            interEye = hypot(
                Double(targetRightDisplay.x - targetLeftDisplay.x),
                Double(targetRightDisplay.y - targetLeftDisplay.y)
            )
        } else {
            // A quarter profile may have no far-eye landmark. Normalising by a
            // conservative fraction of the target face-box width preserves the
            // same scale as an inter-eye measurement without inventing a dot.
            let boxLeft = target.previewPoint(
                for: CGPoint(x: target.boundingBox.minX, y: target.boundingBox.midY),
                in: previewSize
            )
            let boxRight = target.previewPoint(
                for: CGPoint(x: target.boundingBox.maxX, y: target.boundingBox.midY),
                in: previewSize
            )
            interEye = hypot(
                Double(boxRight.x - boxLeft.x),
                Double(boxRight.y - boxLeft.y)
            ) * estimatedInterEyeToFaceWidthRatio
        }
        guard interEye.isFinite, interEye > 1 else { return nil }

        var squaredErrors: [Double] = []
        var liveCentroid = CGPoint.zero
        var targetCentroid = CGPoint.zero
        for anchor in matchedAnchors {
            guard let livePoint = live.anchors[anchor],
                  let targetPoint = target.anchors[anchor] else { continue }
            let liveDisplay = live.previewPoint(for: livePoint, in: previewSize)
            let targetDisplay = target.previewPoint(for: targetPoint, in: previewSize)
            let dx = Double(liveDisplay.x - targetDisplay.x) / interEye
            let dy = Double(liveDisplay.y - targetDisplay.y) / interEye
            squaredErrors.append(dx * dx + dy * dy)
            liveCentroid.x += liveDisplay.x
            liveCentroid.y += liveDisplay.y
            targetCentroid.x += targetDisplay.x
            targetCentroid.y += targetDisplay.y
        }

        let count = CGFloat(matchedAnchors.count)
        liveCentroid.x /= count
        liveCentroid.y /= count
        targetCentroid.x /= count
        targetCentroid.y /= count
        let rms = sqrt(squaredErrors.reduce(0, +) / Double(squaredErrors.count))
        let maximum = sqrt(squaredErrors.max() ?? 0)
        let matches = rms <= maximumRMSError && maximum <= maximumPointError

        let horizontal = Double(liveCentroid.x - targetCentroid.x) / interEye
        let vertical = Double(liveCentroid.y - targetCentroid.y) / interEye
        let adjustment: FaceDotAdjustment
        if abs(horizontal) > 0.10, abs(horizontal) >= abs(vertical) {
            adjustment = horizontal > 0 ? .moveLeft : .moveRight
        } else if abs(vertical) > 0.10 {
            // Display y grows downward. If the face dots sit below their rings,
            // lowering the phone makes the face rise in frame (and vice versa).
            adjustment = vertical > 0 ? .lowerPhone : .raisePhone
        } else {
            adjustment = .align
        }

        return FaceDotAlignmentAssessment(
            matches: matches,
            rmsError: rms,
            maximumError: maximum,
            adjustment: adjustment
        )
    }
}

/// Pixel and inter-frame evidence used by the automatic shutter.
///
/// A correct face rectangle is not enough to approve a photograph: a moving
/// phone can produce the same rectangle immediately before and after a blurry
/// exposure. Sharpness is therefore measured on the face pixels themselves,
/// while movement compares consecutive Vision observations.
struct FaceCaptureFrameQuality: Equatable, Sendable {
    /// Variance of the four-neighbour Laplacian over the face crop. This is the
    /// same physical focus signal used by the measurement quality pipeline.
    let laplacianVariance: Double
    /// 0 means no detectable movement. 1 is the largest movement an automatic
    /// capture may accept; values above 1 require the user to hold still.
    let movementScore: Double?

    // At the measurement pipeline's 448-pixel working edge, an in-focus phone
    // photograph normally clears this by a wide margin. Keeping it above the
    // hard floor prevents the automatic shutter from feeding it a visibly soft
    // frame.
    static let minimumLaplacianVariance = 70.0
    static let maximumMovementScore = 1.0

    var isSharp: Bool {
        laplacianVariance.isFinite
            && laplacianVariance >= Self.minimumLaplacianVariance
    }

    var isStable: Bool {
        guard let movementScore, movementScore.isFinite else { return false }
        return movementScore <= Self.maximumMovementScore
    }

    /// Normalises changes by the amount of jitter a still, hand-held front
    /// camera normally produces. The strictest changed component wins so a
    /// stable centre cannot hide a scale or head-angle jump.
    static func movement(
        from previous: FacePositionObservation?,
        to current: FacePositionObservation?
    ) -> Double? {
        guard let previous,
              let current,
              previous.faceCount == 1,
              current.faceCount == 1,
              let oldBox = previous.boundingBox,
              let newBox = current.boundingBox else { return nil }

        let horizontal = Double(abs(newBox.midX - oldBox.midX)) / 0.012
        let vertical = Double(abs(newBox.midY - oldBox.midY)) / 0.015
        let width = Double(abs(newBox.width - oldBox.width)) / 0.016
        let height = Double(abs(newBox.height - oldBox.height)) / 0.020
        let yaw = angleMovement(previous.yawDegrees, current.yawDegrees, tolerance: 4)
        let roll = angleMovement(previous.rollDegrees, current.rollDegrees, tolerance: 3)
        return [horizontal, vertical, width, height, yaw, roll].max()
    }

    private static func angleMovement(
        _ previous: Double?,
        _ current: Double?,
        tolerance: Double
    ) -> Double {
        guard let previous, let current,
              previous.isFinite, current.isFinite else { return 0 }
        return abs(current - previous) / tolerance
    }
}

/// One analysed preview frame. The identifier lets `CameraController` return
/// the exact pixels that produced this result instead of a newer, possibly
/// shaky frame that arrived between approval and the shutter callback.
struct FaceCaptureFrameSample: Equatable, Sendable {
    let id: Int
    let position: FacePositionObservation?
    let skinFraction: Double
    let quality: FaceCaptureFrameQuality
    let landmarkOverlay: FaceLandmarkOverlay?
    let faceBrightness: Double?

    init(
        id: Int,
        position: FacePositionObservation?,
        skinFraction: Double,
        quality: FaceCaptureFrameQuality,
        landmarkOverlay: FaceLandmarkOverlay? = nil,
        faceBrightness: Double? = nil
    ) {
        self.id = id
        self.position = position
        self.skinFraction = skinFraction
        self.quality = quality
        self.landmarkOverlay = landmarkOverlay
        self.faceBrightness = faceBrightness
    }
}

/// One user-facing framing instruction. `.good` is the only state that may
/// advance the automatic shutter. The viewfinder's green alignment state is
/// deliberately computed before focus/stillness so green means exactly what
/// its caption says: the dots and camera distance match.
enum FaceCaptureFramingHint: Equatable, Sendable {
    case noFace
    case multipleFaces
    case center
    case closer
    case back
    case moveLeft
    case moveRight
    case raisePhone
    case lowerPhone
    case matchDots
    case faceForward
    case improveLighting
    case holdStill
    case focus
    case good

    var instruction: String {
        switch self {
        case .noFace: return "Place your face in the frame"
        case .multipleFaces: return "Only one face in the frame"
        case .center: return "Center your face"
        case .closer: return "Move a little closer"
        case .back: return "Move back a little"
        case .moveLeft: return "Move your face slightly left"
        case .moveRight: return "Move your face slightly right"
        case .raisePhone: return "Raise the phone slightly"
        case .lowerPhone: return "Lower the phone slightly"
        case .matchDots: return "Tilt or turn until each dot sits in its ring"
        case .faceForward: return "Face the camera straight on"
        case .improveLighting: return "Use clear, even light on your face"
        case .holdStill: return "Hold still"
        case .focus: return "Hold still — letting the camera focus"
        case .good: return "Dots aligned — hold still"
        }
    }
}

/// Composes the two conditions represented by the sparse green overlay:
/// repeatable framing/distance and all four live dots inside their target
/// rings. Focus and hand-held stability are intentionally handled afterwards
/// by `FaceCaptureFraming.readinessHint` and never change what green means.
enum FaceOverlayReadiness {
    static func alignmentHint(
        framing: FaceCaptureFramingHint,
        dots: FaceDotAlignmentAssessment?
    ) -> FaceCaptureFramingHint {
        guard framing == .good else { return framing }
        guard let dots else { return .improveLighting }
        return dots.matches ? .good : dots.adjustment.framingHint
    }

    static func isGreen(alignmentHint: FaceCaptureFramingHint) -> Bool {
        alignmentHint == .good
    }
}

/// Combines real face position with the repeatability signal from the saved
/// reference. A first-ever photo can therefore become ready without inventing
/// a reference, while later photos must satisfy both checks.
enum FaceCaptureFraming {
    static let minimumFaceWidth = 0.38
    static let maximumFaceWidth = 0.56
    static let minimumEdgeMargin = 0.035
    static let maximumHorizontalOffset = 0.055
    static let maximumVerticalOffset = 0.075
    static let maximumYawDegrees = 8.0
    static let maximumRollDegrees = 6.0
    // Reference matching should be repeatable without demanding a
    // pixel-perfect recreation of the baseline. These remain inside the
    // absolute face-position gate; sharpness and stillness are separate and
    // intentionally unchanged.
    static let maximumReferenceScaleRatio = 1.10
    static let maximumReferenceHorizontalOffset = 0.05
    static let maximumReferenceVerticalOffset = 0.06
    static let maximumReferenceYawDifference = 8.0
    static let maximumReferenceRollDifference = 6.0

    /// Position and camera distance without requiring a straight-on head pose.
    /// Skin's left and right captures intentionally turn the face, but still
    /// need the same repeatable scale and centering as a front capture.
    static func distanceHint(
        position: FacePositionObservation?
    ) -> FaceCaptureFramingHint {
        guard let position, position.faceCount > 0 else { return .noFace }
        guard position.faceCount == 1 else { return .multipleFaces }
        guard let box = position.boundingBox,
              box.width.isFinite, box.height.isFinite,
              box.minX.isFinite, box.minY.isFinite else { return .noFace }

        let edgeMargin = Double(min(box.minX, 1 - box.maxX, box.minY, 1 - box.maxY))
        if edgeMargin < minimumEdgeMargin || Double(box.width) > maximumFaceWidth {
            return .back
        }
        if Double(box.width) < minimumFaceWidth { return .closer }
        if Double(abs(box.midX - 0.5)) > maximumHorizontalOffset
            || Double(abs(box.midY - 0.5)) > maximumVerticalOffset {
            return .center
        }
        return .good
    }

    static func referenceHint(
        referenceFaceWidth: Double,
        currentFaceWidth: Double
    ) -> Comparability.FramingHint? {
        guard referenceFaceWidth.isFinite,
              currentFaceWidth.isFinite,
              referenceFaceWidth >= minimumFaceWidth,
              referenceFaceWidth <= maximumFaceWidth,
              currentFaceWidth > 0 else { return nil }
        let ratio = currentFaceWidth / referenceFaceWidth
        if ratio > maximumReferenceScaleRatio { return .back }
        if ratio < 1 / maximumReferenceScaleRatio { return .closer }
        return .good
    }

    /// Matches the complete live face geometry to a saved reference. The old
    /// gate compared width alone, so a face could be far above, below, or to
    /// one side of the guide and still auto-capture. Scale, centre, and pose
    /// now all have to reproduce the baseline closely.
    static func referenceHint(
        reference: FacePositionObservation,
        current: FacePositionObservation
    ) -> FaceCaptureFramingHint? {
        // A deliberately accepted off-position manual baseline must not create
        // an impossible future automatic gate. Such references fall back to
        // the strict absolute target instead.
        guard absoluteHint(position: reference) == .good,
              reference.faceCount == 1,
              current.faceCount == 1,
              let referenceBox = reference.boundingBox,
              let currentBox = current.boundingBox else { return nil }

        let widthRatio = Double(currentBox.width / referenceBox.width)
        let heightRatio = Double(currentBox.height / referenceBox.height)
        guard widthRatio.isFinite, heightRatio.isFinite else { return nil }
        if widthRatio > maximumReferenceScaleRatio
            || heightRatio > maximumReferenceScaleRatio {
            return .back
        }
        if widthRatio < 1 / maximumReferenceScaleRatio
            || heightRatio < 1 / maximumReferenceScaleRatio {
            return .closer
        }

        if Double(abs(currentBox.midX - referenceBox.midX)) > maximumReferenceHorizontalOffset
            || Double(abs(currentBox.midY - referenceBox.midY)) > maximumReferenceVerticalOffset {
            return .center
        }

        if angleDifference(reference.yawDegrees, current.yawDegrees)
            > maximumReferenceYawDifference
            || angleDifference(reference.rollDegrees, current.rollDegrees)
            > maximumReferenceRollDifference {
            return .faceForward
        }
        return .good
    }

    static func hint(
        position: FacePositionObservation?,
        referenceHint: FaceCaptureFramingHint?,
        referenceMatchRequired: Bool
    ) -> FaceCaptureFramingHint {
        let absolute = absoluteHint(position: position)
        guard absolute == .good else { return absolute }

        if referenceMatchRequired {
            guard let referenceHint else { return .improveLighting }
            return referenceHint
        }
        return .good
    }

    /// Adds focus and hand-held stability to the geometric hint. Geometry is
    /// reported first so the user can line up before being asked to hold still.
    static func readinessHint(
        framing: FaceCaptureFramingHint,
        quality: FaceCaptureFrameQuality?
    ) -> FaceCaptureFramingHint {
        guard framing == .good else { return framing }
        guard let quality else { return .holdStill }
        guard quality.isStable else { return .holdStill }
        guard quality.isSharp else { return .focus }
        return .good
    }

    private static func absoluteHint(
        position: FacePositionObservation?
    ) -> FaceCaptureFramingHint {
        guard let position, position.faceCount > 0 else { return .noFace }
        guard position.faceCount == 1 else { return .multipleFaces }
        guard let box = position.boundingBox,
              box.width.isFinite, box.height.isFinite,
              box.minX.isFinite, box.minY.isFinite else { return .noFace }

        if abs(position.yawDegrees ?? 0) > maximumYawDegrees
            || abs(position.rollDegrees ?? 0) > maximumRollDegrees {
            return .faceForward
        }

        return distanceHint(position: position)
    }

    private static func angleDifference(_ lhs: Double?, _ rhs: Double?) -> Double {
        guard let lhs, let rhs, lhs.isFinite, rhs.isFinite else { return 0 }
        return abs(lhs - rhs)
    }
}

/// The persistence boundary for the review screen, expressed without SwiftUI
/// or image data so its one-save invariant can be tested directly.
///
/// Staging and Retry never emit permission to save. Only the first Submit from
/// a reviewing state returns `true`; further taps are ignored until that save
/// finishes. A failed save returns to review, while a successful one closes the
/// candidate.
struct FaceCaptureReviewFlow: Equatable, Sendable {
    enum State: Equatable, Sendable {
        case camera
        case reviewing
        case submitting
    }

    private(set) var state: State = .camera

    var isSubmitting: Bool { state == .submitting }

    mutating func stage() -> Bool {
        guard state == .camera else { return false }
        state = .reviewing
        return true
    }

    mutating func retry() -> Bool {
        guard state == .reviewing else { return false }
        state = .camera
        return true
    }

    /// `true` is the single permission for the caller to persist the candidate.
    mutating func requestSubmit() -> Bool {
        guard state == .reviewing else { return false }
        state = .submitting
        return true
    }

    mutating func completeSubmit(succeeded: Bool) {
        // A save can finish after navigation has canceled the UI task. Success
        // is authoritative even then: the candidate no longer exists, so the
        // state must return to camera rather than strand a retained view in
        // `.reviewing` with nothing to review.
        if succeeded {
            state = .camera
        } else if state == .submitting {
            state = .reviewing
        }
    }

    mutating func cancelSubmit() {
        guard state == .submitting else { return }
        state = .reviewing
    }
}

/// Debounces the live framing signal before the camera takes a photograph.
///
/// `CameraController` samples the preview periodically, so a single `.good`
/// reading can be a transient frame on the way through the target position.
/// This value type keeps the timing policy independent of AVFoundation and
/// SwiftUI: callers supply a monotonic timestamp and act only on `.capture`.
///
/// After emitting `.capture`, the gate stays latched until `reset()` is called.
/// This prevents a delayed preview sample and a manual shutter tap from
/// producing two review candidates.
struct FaceAutoCaptureGate: Equatable, Sendable {
    enum Update: Equatable, Sendable {
        case notReady
        case stabilizing(goodSamples: Int, requiredSamples: Int)
        case capture
        case latched
    }

    let requiredGoodSamples: Int
    let requiredStableDuration: TimeInterval
    let maximumSampleGap: TimeInterval

    private(set) var isLatched = false
    private(set) var consecutiveGoodSamples = 0

    private var firstGoodSampleAt: TimeInterval?
    private var lastGoodSampleAt: TimeInterval?

    init(
        requiredGoodSamples: Int = 6,
        requiredStableDuration: TimeInterval = 1.25,
        // Live Vision work normally arrives every 0.25s. Allow one delayed
        // sample on a warm/slower phone without turning a continuously green
        // viewfinder into a streak that can never complete.
        maximumSampleGap: TimeInterval = 0.65
    ) {
        precondition(requiredGoodSamples > 0)
        precondition(requiredStableDuration >= 0)
        precondition(maximumSampleGap >= 0)
        self.requiredGoodSamples = requiredGoodSamples
        self.requiredStableDuration = requiredStableDuration
        self.maximumSampleGap = maximumSampleGap
    }

    /// Consumes one preview result.
    ///
    /// `timestamp` must use a monotonic clock, such as
    /// `ProcessInfo.processInfo.systemUptime`; wall-clock changes must not make
    /// a framing streak appear longer or shorter than it was.
    mutating func sample(
        _ hint: FaceCaptureFramingHint?,
        at timestamp: TimeInterval
    ) -> Update {
        guard !isLatched else { return .latched }
        guard timestamp.isFinite else {
            clearStreak()
            return .notReady
        }
        guard case .some(.good) = hint else {
            clearStreak()
            return .notReady
        }

        let continuesStreak: Bool
        if let lastGoodSampleAt {
            let gap = timestamp - lastGoodSampleAt
            continuesStreak = gap >= 0 && gap <= maximumSampleGap
        } else {
            continuesStreak = false
        }

        if continuesStreak {
            consecutiveGoodSamples += 1
        } else {
            consecutiveGoodSamples = 1
            firstGoodSampleAt = timestamp
        }
        lastGoodSampleAt = timestamp

        let stableDuration = timestamp - (firstGoodSampleAt ?? timestamp)
        guard consecutiveGoodSamples >= requiredGoodSamples,
              stableDuration >= requiredStableDuration else {
            return .stabilizing(
                goodSamples: consecutiveGoodSamples,
                requiredSamples: requiredGoodSamples
            )
        }

        isLatched = true
        return .capture
    }

    /// Progress reflects both elapsed good observations and the sample count;
    /// an animation or a stalled camera can never finish the shutter alone.
    var progress: Double {
        if isLatched { return 1 }
        guard let firstGoodSampleAt, let lastGoodSampleAt else { return 0 }
        let timeFraction = requiredStableDuration > 0
            ? (lastGoodSampleAt - firstGoodSampleAt) / requiredStableDuration : 1
        let sampleFraction = Double(consecutiveGoodSamples) / Double(requiredGoodSamples)
        return min(1, max(0, min(timeFraction, sampleFraction)))
    }

    /// Starts a fresh readiness window, normally after Retry or dismissal.
    mutating func reset() {
        isLatched = false
        clearStreak()
    }

    private mutating func clearStreak() {
        consecutiveGoodSamples = 0
        firstGoodSampleAt = nil
        lastGoodSampleAt = nil
    }
}

/// Whether Axis verified the framing of the exact frame being reviewed.
///
/// This is intentionally separate from `FaceAutoCaptureGate`: the gate works
/// from sampled preview frames, while confirmation must be recomputed from the
/// captured `UIImage` so a stale preview sample cannot approve a moved frame.
enum FaceCaptureReviewConfidence: Equatable, Sendable {
    case confirmed
    case unconfirmed

    init(
        capturedFrameHint: FaceCaptureFramingHint?,
        readinessWasVisible: Bool,
        capturedFrameWasSharp: Bool = true
    ) {
        // The warning answers the user's actual question: “Did Axis show me
        // that this was ready when I took it?” The captured frame is checked
        // again as a stale-sample safeguard, but that private recheck must not
        // silently erase the warning if no green confirmation was on screen.
        if readinessWasVisible,
           capturedFrameWasSharp,
           case .some(.good) = capturedFrameHint {
            self = .confirmed
        } else {
            self = .unconfirmed
        }
    }

    var requiresFramingWarning: Bool {
        self == .unconfirmed
    }

    var warningText: String? {
        guard requiresFramingWarning else { return nil }
        return "Axis couldn't confirm the pose, framing, and sharpness before this photo was taken. Are you sure you want to use it?"
    }
}
