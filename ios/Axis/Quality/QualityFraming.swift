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
        /// Yaw as Vision reports it, degrees, when it reports one.
        ///
        /// `nil` means the detector gave no pose estimate, and the yaw half of
        /// the pose check is then skipped rather than guessed. The previous
        /// version guessed, from the nose, and was wrong on every frontal face
        /// — see `estimateYaw`.
        let visionYawDegrees: Double?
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
            visionYawDegrees: Double?,
            leftPupil: CGPoint,
            rightPupil: CGPoint,
            faceCount: Int = 1
        ) {
            self.box = box
            self.frameWidth = frameWidth
            self.frameHeight = frameHeight
            self.interocular = interocular
            self.rollDegrees = rollDegrees
            self.visionYawDegrees = visionYawDegrees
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
        /// Absolute yaw in degrees, or `nil` where the detector reported none.
        /// See `estimateYaw` for why this is no longer computed here.
        let yawDegrees: Double?
        /// Absolute roll, degrees.
        let rollDegrees: Double
        let faceCount: Int
    }

    /// Yaw, taken from Vision rather than inferred from the nose.
    ///
    /// ## What this used to do, and why it was wrong
    ///
    /// This measured how far the nose tip sat from the midpoint between the
    /// pupils, normalised by interocular distance and multiplied by 78 to get
    /// degrees. It was documented as a proxy — *"monotonic in real yaw and
    /// roughly correct near frontal, which is all the gate needs"* — and marked
    /// `PROVENANCE: [inference]`, never validated against a measured pose.
    ///
    /// It was measured, and it was not roughly correct. Over the nine faces
    /// Vision located in a real photo library, on the six it independently
    /// classified as frontal, this returned **15.7, 24.6, 15.7, 18.0, 22.6 and
    /// 16.5 degrees**. The thresholds are 12 marginal and 24 disqualifying, so
    /// every one of those front-on photographs was flagged `.posed` — *"Head
    /// turned. Look straight at the camera."* — and one was disqualified
    /// outright.
    ///
    /// The cause is in the landmark, not the arithmetic: `SkinGeometry.noseTip`
    /// is not on the facial midline and is out by up to a third of an
    /// interocular distance, with a consistent sign. See its documentation for
    /// the measurements. No constant in front of that offset fixes it.
    ///
    /// **The synthetic fixture could not have caught this.** `SkinFixture`
    /// draws the nose exactly on the midline, so the estimator returned zero
    /// there and every test agreed with it.
    ///
    /// ## What it does now
    ///
    /// Asks Vision, which has had a pose estimate all along —
    /// `FaceAutoCapture` already uses it. It is coarsely quantised: the
    /// observed values are 0, ±45 and ±90, nothing between. That makes it
    /// useless for a fine angle and exactly right for this gate, whose own
    /// documentation says the decision is "near frontal or not". Against the
    /// existing thresholds, 0 passes cleanly and 45 disqualifies; there is no
    /// longer a marginal band, which is honest rather than unfortunate.
    ///
    /// Returns `nil` when Vision reported no yaw. The pose check then rests on
    /// roll alone, and says nothing about turn, rather than inventing one.
    ///
    /// PROVENANCE: `[vendor]` — Vision's own classifier. Its accuracy is
    /// Apple's claim, not this repository's, and it has not been independently
    /// checked here. What *has* been checked is that it agrees with a human
    /// reading of nine photographs where the previous estimator did not.
    static func estimateYaw(_ input: Input) -> Double? {
        input.visionYawDegrees.map(abs)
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
        if let yaw = reading.yawDegrees {
            if yaw >= QualityThresholds.yawDegreesDisqualifying {
                yawSeverity = .disqualifying
            } else if yaw >= QualityThresholds.yawDegreesMarginal {
                yawSeverity = .marginal
            } else {
                yawSeverity = .none
            }
        } else {
            // No pose estimate is not the same as a frontal pose, but it is
            // also not evidence of a turn. The roll check below still applies.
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
            let useYaw = yawSeverity >= rollSeverity && reading.yawDegrees != nil
            out.append(QualityMeasure.Finding(
                defect: .posed,
                severity: poseSeverity,
                value: useYaw ? (reading.yawDegrees ?? 0) : reading.rollDegrees,
                threshold: useYaw
                    ? QualityThresholds.yawDegreesMarginal
                    : QualityThresholds.rollDegreesMarginal,
                metric: useYaw ? "yawDegrees" : "rollDegrees"))
        }

        return out
    }
}
