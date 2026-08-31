import Foundation

/// Whether a frame supports a given bilateral measurement, and how large a
/// difference it could have manufactured on its own.
///
/// ## The two outputs, and why they are not the same thing
///
/// A gate that only answers yes or no throws away most of what it knows. This
/// one returns both:
///
///  - **admission** — whether the frame supports this measurement at all;
///  - **floor** — the fractional difference the capture could produce between
///    two identical sides, given what was measured about the pose and the
///    light.
///
/// The floor is what makes the verdict honest. Without it, a passed gate reads
/// as "this frame is fine" and every difference above zero becomes a finding.
/// With it, a frame that passed at eight degrees of yaw still says *and
/// anything under four percent here is me, not you*.
///
/// This mirrors `StatsRepeatability.classify`, which refuses to call a change
/// detected unless it clears the smallest detectable change — and which returns
/// `unknown` rather than `unchanged` when there is no repeatability figure at
/// all. The same three-way distinction is kept here.
enum BilateralGate {

    /// Yaw beyond which no pose-sensitive comparison is offered.
    ///
    /// Set from the consequence rather than from the angle. At the pessimistic
    /// `w/D` in `BilateralPose`, twelve degrees manufactures about ten percent
    /// of apparent asymmetry — roughly twice the lay perceptual threshold — so
    /// past here the confound is reliably larger than the largest finding worth
    /// reporting, and no floor could rescue it.
    static let refusePoseAboveYawDegrees = 12.0

    /// Midline residual beyond which the landmarks do not describe one face.
    ///
    /// In interocular units. At 0.09 the brow, mouth and chin centres disagree
    /// about where the middle is by about 6 mm on a typical adult, which is
    /// well past expression asymmetry and into a misplaced landmark.
    static let refuseAboveMidlineResidual = 0.09

    /// Why a comparison was not offered.
    ///
    /// Each case is a different thing for the person to do about it, which is
    /// the reason they are not one `unavailable`. Someone whose light is uneven
    /// can move; someone whose head is turned can straighten; someone whose far
    /// cheek is out of frame needs to re-frame. Collapsing those into one
    /// message would leave all three with nothing to try.
    enum Refusal: String, Equatable, Sendable {
        case headTurned
        case poseUnverifiable
        case midlineIncoherent
        case unevenLight
        case overexposed
        case highlight
        case unbalancedSupport
        case pitchUnknown
        case noReference

        /// What is shown, in the person's terms and pointing at an action.
        var summary: String {
            switch self {
            case .headTurned:
                return "Your head is turned too far. At this angle the side "
                    + "nearer the camera is genuinely larger in the picture, "
                    + "and that looks exactly like the thing you are asking "
                    + "about."
            case .poseUnverifiable:
                return "Axis could not confirm how your head was angled. It "
                    + "checks that two different ways and they disagreed, so "
                    + "it is not relying on either."
            case .midlineIncoherent:
                return "The features Axis uses to find the middle of your face "
                    + "did not agree with each other. Comparing two halves "
                    + "needs a line between them it can trust."
            case .unevenLight:
                return "One side of your face is lit much more brightly than "
                    + "the other, which changes the colour reading by more "
                    + "than anything it is trying to measure."
            case .overexposed:
                return "Part of your skin is bright enough that the camera ran "
                    + "out of range and stopped recording differences there. "
                    + "Comparing colour needs the two sides to be measured on "
                    + "the same scale, and a clipped patch is not on any scale."
            case .highlight:
                return "One side is catching a highlight. That is the light "
                    + "source reflected off the surface, and it hides what is "
                    + "underneath it."
            case .unbalancedSupport:
                return "One side is much more visible than the other in this "
                    + "photo, so the two are not being measured on equal terms."
            case .pitchUnknown:
                return "This measurement depends on how far your head is "
                    + "tilted up or down, and Axis has no way to check that "
                    + "from a single photo."
            case .noReference:
                return "Axis has no figure for how much this measurement "
                    + "moves on its own, so it cannot say whether a difference "
                    + "this size means anything."
            }
        }
    }

    struct Decision: Equatable, Sendable {
        let admits: Bool
        let refusal: Refusal?
        /// The fractional difference the capture alone could account for.
        let floor: Double
        /// Whether the floor rests on anything measured, or is a guess.
        let floorIsGrounded: Bool

        static func refused(_ refusal: Refusal) -> Decision {
            // A refused comparison gets an infinite floor rather than zero.
            // Anything that reads the floor without checking `admits` then
            // fails closed, which is the direction a mistake here should fail.
            Decision(admits: false, refusal: refusal, floor: .infinity,
                     floorIsGrounded: false)
        }
    }

    /// Decide whether one measurement survives this frame.
    ///
    /// `control` is the spread of *this same measurement* across the other
    /// region pairs — see `BilateralControl` for why it has to be the same
    /// statistic and not a brightness proxy, and for the symmetric-fixture
    /// failure that established it. It is `nil` for whole-face measurements,
    /// which have no siblings to be judged against and take their floor from
    /// the pose model instead.
    static func decide(
        measure: BilateralMeasure,
        pose: BilateralPose.Reading,
        illumination: BilateralIllumination.Field,
        control: BilateralControl?,
        supportIsBalanced: Bool,
        support: Int = 0,
        label: String = ""
    ) -> Decision {
        guard supportIsBalanced else { return .refused(.unbalancedSupport) }

        if pose.midlineResidual > refuseAboveMidlineResidual {
            return .refused(.midlineIncoherent)
        }

        if measure.sensitiveToUnmeasuredPitch {
            // Not a refusal of the measurement, but it cannot ever be more
            // than a lean, which `BilateralComparison` enforces by never
            // reporting a magnitude for it. The gate records the reason so the
            // report can say it out loud.
            //
            // Deliberately not an early return: an area comparison still has
            // to pass the pose and lighting checks below.
        }

        if measure.sensitiveToPose {
            guard let yaw = pose.yawDegrees else { return .refused(.poseUnverifiable) }
            guard yaw <= refusePoseAboveYawDegrees else {
                return .refused(.headTurned)
            }
        }

        if measure.sensitiveToSpecular,
           illumination.specularShare > BilateralIllumination.refuseAboveSpecularShare {
            return .refused(.highlight)
        }

        if measure.sensitiveToIllumination, !illumination.admitsColour {
            // Distinguished, because they are different things to do about it.
            // A person told "one side is brighter" moves; a person told
            // "you are overexposed" reduces the light. Reporting the first for
            // the second sends them to do the wrong thing.
            if illumination.clippedShare > BilateralIllumination.refuseAboveClippedShare {
                return .refused(.overexposed)
            }
            if illumination.specularShare > BilateralIllumination.refuseAboveSpecularShare {
                return .refused(.highlight)
            }
            return .refused(.unevenLight)
        }

        // A measurement whose noise model is not grounded is not compared at
        // all, however good the frame is. See
        // `BilateralMeasure.hasGroundedNoiseModel` for the one that fails this
        // and the symmetric-fixture evidence behind it.
        guard measure.hasGroundedNoiseModel else { return .refused(.noReference) }

        // A per-pair measurement with no usable control has no floor that
        // rests on anything, and an ungrounded floor is how a symmetric face
        // acquires five findings. Refuse rather than compare.
        if measure.isPerRegionPair {
            guard let control, control.available else { return .refused(.noReference) }
            _ = control
        }

        // The floor is whichever confounds actually reach this measurement,
        // added in quadrature: they are independent mechanisms — geometry from
        // the camera's position, sampling noise from the statistic itself — so
        // summing them linearly would double-count a coincidence.
        var terms: [Double] = []
        var grounded = false

        if measure.sensitiveToPose {
            // Unreachable today — every pose-sensitive measure is refused
            // above for want of a grounded noise model — and kept correct so
            // that fixing the midline landmark restores shape by relaxing one
            // switch rather than by rebuilding this.
            guard let bias = pose.perspectiveBias else { return .refused(.poseUnverifiable) }
            terms.append(bias)
            grounded = true
        }
        if let control, control.available {
            // Scaled to this pair's own sample size, and computed without
            // this pair. The pairs are not interchangeable — treating them as
            // such put two findings on a symmetric face — and a pair that
            // contributes to its own floor inflates it, which nearly hid a
            // deliberately injected flush. See BilateralControl.
            terms.append(label.isEmpty
                ? (support > 0 ? control.floor(forSupport: support) : control.floor)
                : control.floor(for: label, support: support))
            grounded = true
        }

        let floor = terms.reduce(0) { $0 + $1 * $1 }.squareRoot()

        return Decision(
            admits: true,
            refusal: measure.sensitiveToUnmeasuredPitch ? .pitchUnknown : nil,
            floor: floor,
            floorIsGrounded: grounded)
    }
}
