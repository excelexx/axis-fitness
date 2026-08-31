import Foundation
import CoreGraphics

/// Where the face sits in the frame, and how it is turned.
///
/// Deliberately takes a small value type rather than a `SkinGeometry`, so this
/// file has no dependency on Vision and stays testable with hand-written
/// numbers. `QualityAssessor` does the conversion.
///
/// ## Why framing is a measurement problem, not a composition one
///
/// Every threshold in the skin pipeline is calibrated in pixels at
/// `SkinRaster.workingEdge`. A face occupying half the expected width has half
/// the samples across a pore, and the pore detector does not report an error —
/// it reports a lower count. The reading is confidently wrong, which is the
/// failure mode the whole synthetic-fixture exercise was built to catch.
///
/// Head rotation is the same shape of problem one level up: `SkinRegions`
/// builds its polygons from landmarks under a near-frontal assumption, so past
/// some yaw the "cheek" polygon starts sampling the side of the nose. Again no
/// error, just a wrong number.
enum QualityFraming {

    /// The geometry this file needs, and nothing else.
    struct Input: Sendable, Equatable {
        /// Face bounding box in raster pixel coordinates.
        let box: CGRect
        /// Frame dimensions.
        let frameWidth: Int
        let frameHeight: Int
        /// Distance between pupils, pixels.
        let interocular: Double
        /// In-plane rotation, degrees. Positive is clockwise in image space.
        let rollDegrees: Double
        /// Nose tip, pixels.
        let noseTip: CGPoint
        /// Pupil positions, pixels.
        let leftPupil: CGPoint
        let rightPupil: CGPoint
        /// Number of faces the detector found in the frame.
        let faceCount: Int

        init(
            box: CGRect,
            frameWidth: Int,
            frameHeight: Int,
            interocular: Double,
            rollDegrees: Double,
            noseTip: CGPoint,
            leftPupil: CGPoint,
            rightPupil: CGPoint,
            faceCount: Int = 1
        ) {
            self.box = box
            self.frameWidth = frameWidth
            self.frameHeight = frameHeight
            self.interocular = interocular
            self.rollDegrees = rollDegrees
            self.noseTip = noseTip
            self.leftPupil = leftPupil
            self.rightPupil = rightPupil
            self.faceCount = faceCount
        }
    }

    struct Reading: Sendable, Equatable {
        /// Face box width as a fraction of frame width.
        let widthFraction: Double
        /// Smallest gap between the box and any frame edge, as a fraction of
        /// frame width. Negative if the box extends past the edge.
        let edgeMargin: Double
        /// Estimated yaw, degrees, absolute. See `estimateYaw` for the caveat.
        let yawDegrees: Double
        /// Absolute roll, degrees.
        let rollDegrees: Double
        let faceCount: Int
    }

    /// Yaw from the nose tip's offset within the inter-pupil segment.
    ///
    /// **This is a proxy, not a measurement.** A true yaw needs a 3D fit —
    /// `face.3ddfa-v2` in the catalogue does it properly and is marked ASSESS.
    /// What this computes is how far the nose tip sits from the midpoint
    /// between the pupils, normalised by the inter-pupil distance, mapped to
    /// degrees by a small-angle approximation.
    ///
    /// It is monotonic in real yaw and roughly correct near frontal, which is
    /// all the gate needs: the decision is "near frontal or not", not "what
    /// angle". It will read badly on a face with an unusually asymmetric nose,
    /// and it cannot distinguish yaw from a translated nose.
    ///
    /// PROVENANCE: `[inference]` — a geometric approximation, never validated
    /// against a measured pose.
    static func estimateYaw(_ input: Input) -> Double {
        guard input.interocular > 1e-6 else { return 0 }
        let midX = (input.leftPupil.x + input.rightPupil.x) / 2
        let midY = (input.leftPupil.y + input.rightPupil.y) / 2

        // Project the nose offset onto the inter-pupil axis, so in-plane roll
        // does not leak into the yaw estimate.
        let axisX = Double(input.rightPupil.x - input.leftPupil.x)
        let axisY = Double(input.rightPupil.y - input.leftPupil.y)
        let axisLength = sqrt(axisX * axisX + axisY * axisY)
        guard axisLength > 1e-6 else { return 0 }

        let offsetX = Double(input.noseTip.x - midX)
        let offsetY = Double(input.noseTip.y - midY)
        let along = (offsetX * axisX + offsetY * axisY) / axisLength

        let normalised = along / input.interocular
        // The 78 degree constant maps a full half-interocular displacement to
        // roughly a 39 degree turn, which matches the geometry of an average
        // head to within a few degrees over the near-frontal range this gate
        // cares about.
        return abs(normalised * 78.0)
    }

    static func measure(_ input: Input) -> Reading {
        let frameWidth = Double(max(input.frameWidth, 1))
        let frameHeight = Double(max(input.frameHeight, 1))

        let left = Double(input.box.minX)
        let right = frameWidth - Double(input.box.maxX)
        let top = Double(input.box.minY)
        let bottom = frameHeight - Double(input.box.maxY)

        return Reading(
            widthFraction: Double(input.box.width) / frameWidth,
            edgeMargin: min(min(left, right), min(top, bottom)) / frameWidth,
            yawDegrees: estimateYaw(input),
            rollDegrees: abs(input.rollDegrees),
            faceCount: input.faceCount
        )
    }

    static func findings(_ reading: Reading) -> [QualityMeasure.Finding] {
        var out: [QualityMeasure.Finding] = []

        if reading.faceCount == 0 {
            out.append(QualityMeasure.Finding(
                defect: .noFace, severity: .disqualifying,
                value: 0, threshold: 1, metric: "faceCount"))
            return out
        }
        if reading.faceCount > 1 {
            out.append(QualityMeasure.Finding(
                defect: .multipleFaces, severity: .disqualifying,
                value: Double(reading.faceCount), threshold: 1, metric: "faceCount"))
        }

        if reading.edgeMargin < QualityThresholds.faceEdgeMargin {
            out.append(QualityMeasure.Finding(
                defect: .faceCropped,
                severity: reading.edgeMargin < 0 ? .disqualifying : .marginal,
                value: reading.edgeMargin,
                threshold: QualityThresholds.faceEdgeMargin,
                metric: "faceEdgeMargin"))
        }

        if reading.widthFraction < QualityThresholds.faceWidthFractionFloor {
            out.append(QualityMeasure.Finding(
                defect: .faceTooSmall,
                severity: reading.widthFraction < QualityThresholds.faceWidthFractionHardFloor
                    ? .disqualifying : .marginal,
                value: reading.widthFraction,
                threshold: QualityThresholds.faceWidthFractionFloor,
                metric: "faceWidthFraction"))
        }

        // Yaw and roll collapse into one user-facing defect: the remedy for
        // both is "look straight at the camera", and reporting two separate
        // complaints about head position would be noise.
        let yawSeverity: QualityMeasure.Severity
        if reading.yawDegrees >= QualityThresholds.yawDegreesDisqualifying {
            yawSeverity = .disqualifying
        } else if reading.yawDegrees >= QualityThresholds.yawDegreesMarginal {
            yawSeverity = .marginal
        } else {
            yawSeverity = .none
        }

        let rollSeverity: QualityMeasure.Severity
        if reading.rollDegrees >= QualityThresholds.rollDegreesDisqualifying {
            rollSeverity = .disqualifying
        } else if reading.rollDegrees >= QualityThresholds.rollDegreesMarginal {
            rollSeverity = .marginal
        } else {
            rollSeverity = .none
        }

        let poseSeverity = max(yawSeverity, rollSeverity)
        if poseSeverity > .none {
            let useYaw = yawSeverity >= rollSeverity
            out.append(QualityMeasure.Finding(
                defect: .posed,
                severity: poseSeverity,
                value: useYaw ? reading.yawDegrees : reading.rollDegrees,
                threshold: useYaw
                    ? QualityThresholds.yawDegreesMarginal
                    : QualityThresholds.rollDegreesMarginal,
                metric: useYaw ? "yawDegrees" : "rollDegrees"))
        }

        return out
    }
}
