import CoreGraphics
import Foundation

/// How far the head is turned, and how much asymmetry that turn manufactures.
///
/// ## Why a bilateral comparison needs this more than a longitudinal one does
///
/// The appeal of comparing a person's left against their right *within one
/// photograph* is that it needs no registration between sessions: both sides
/// were lit by the same light, through the same lens, at the same instant, on
/// the same day. `brownfield/STATE.md` calls it the cheapest accurate thing
/// Axis could add, and the corpus agrees — all eighteen bilateral questions
/// that pass the MVP filter carry `snr = "D"`, the strongest class in the set.
///
/// The catch is one confound, and it is large enough to swallow the effect.
///
/// ## Yaw is not the problem. Perspective is.
///
/// Turning the head by θ about the vertical axis is, under an orthographic
/// camera, harmless to a left/right *ratio*. A point at face-local `u` projects
/// to `u·cos θ`, and it does so on both sides equally, so the ratio between a
/// paired measurement is preserved to first order. This is worth stating
/// because the intuition — "the far side looks smaller, so a turned head
/// invalidates everything" — points at the wrong term.
///
/// What does not cancel is that a real camera is a finite distance away. At
/// yaw θ, with a half-face width `w` and a camera distance `D`, the near side
/// sits at `D - w·sin θ` and the far side at `D + w·sin θ`. Magnification goes
/// as `1/distance`, so the near side is enlarged relative to the far side by
///
///     ratio = (D + w·sin θ) / (D - w·sin θ)  ≈  1 + 2·(w/D)·sin θ
///
/// For an arm's-length selfie — `w ≈ 7 cm`, `D ≈ 40 cm`, so `w/D ≈ 0.18` — a
/// **10° turn manufactures about 6% of apparent asymmetry.** Published
/// perceptual thresholds for facial asymmetry sit near 3 mm on an interocular
/// distance of about 63 mm, which is under 5%. So a barely-noticeable head turn
/// produces more apparent asymmetry than the smallest real asymmetry anyone can
/// see, and it produces it in a consistent direction that looks exactly like a
/// finding.
///
/// That is the whole reason this file exists. The gate is not a formality on
/// the way to the measurement; it is the measurement's precondition.
///
/// ## What is estimated and what is not
///
/// Yaw is estimated twice, independently, and the two have to agree:
///
///  - from the nose tip's offset from the midline, since the nose protrudes and
///    therefore swings out of plane under rotation while flat midline features
///    do not;
///  - from the face contour's half-widths either side of the midline.
///
/// Agreement is the confidence. Two estimators that disagree mean the head is
/// doing something other than turning — the face is genuinely asymmetric, or
/// the landmarks are wrong — and either way a yaw correction would be applied
/// to the wrong quantity.
///
/// **Pitch is not estimated.** Nodding changes the projected area of anything
/// whose surface is not parallel to the sensor, which is why the corpus flags
/// the nostril question as extremely pitch-sensitive. Axis has no independent
/// reference for pitch — the vertical landmark spans it would be estimated from
/// are the same spans that vary between faces — so it is reported as an
/// unmeasured confound rather than given a number. A named gap is worth more
/// than a fabricated correction.
enum BilateralPose {

    /// Nasal projection as a fraction of interocular distance.
    ///
    /// The lever arm the nose-tip yaw estimator divides by, so it sets that
    /// estimator's scale. Anthropometric nasal projection runs roughly 0.28 to
    /// 0.36 of interocular distance across adult populations; the midpoint is
    /// used and the spread is carried into `yawUncertainty` rather than
    /// pretended away.
    ///
    /// It is a population mean applied to an individual, which is exactly the
    /// kind of assumption that should be visible. It is why yaw is reported
    /// with an interval and why the gate uses the interval's pessimistic end.
    static let nasalProjection = 0.32
    static let nasalProjectionSpread = 0.04

    /// Plausible half-face-width over camera distance, for the perspective term.
    ///
    /// Axis cannot measure camera distance from an uncalibrated frame, so the
    /// bias is computed at the pessimistic end of a plausible range rather than
    /// at a guess. `0.25` corresponds to a face about 7 cm half-width at about
    /// 28 cm — closer than most people hold a phone, which is the point: the
    /// gate should not pass a frame it would have failed had the person held
    /// the phone nearer than assumed.
    static let widthOverDistanceWorstCase = 0.25

    /// A single frame's pose.
    struct Reading: Equatable, Sendable {
        /// Degrees of head turn, unsigned, as Vision reports it. `nil` when the
        /// detector gave no estimate.
        ///
        /// Direction is deliberately dropped: it would name a side, and this
        /// module does not.
        let yawDegrees: Double?
        /// Roll, in degrees, carried from the frame. Cancelled by the
        /// face-local coordinate system rather than gated on — a rotation in
        /// the sensor plane maps both sides identically, so it costs nothing.
        let rollDegrees: Double
        /// Residual of the midline fit, in interocular units. Large means the
        /// landmarks do not describe one coherent midline.
        let midlineResidual: Double

        var yawIsKnown: Bool { yawDegrees != nil }

        /// The fraction of apparent left/right difference this pose could
        /// manufacture, taking the worst case inside Vision's bucket.
        ///
        /// `nil` when the yaw is unknown. Even when it is known this is only a
        /// bound, and a loose one: Vision quantises to 0, ±45 and ±90, so a
        /// reported 0 covers everything up to about ±22 degrees, and 22 degrees
        /// manufactures roughly 19% of apparent asymmetry. That is larger than
        /// any finding worth reporting, which is precisely why shape
        /// comparison stays withheld — see
        /// `BilateralMeasure.hasGroundedNoiseModel`.
        var perspectiveBias: Double? {
            yawDegrees.map { BilateralPose.perspectiveBias(yawDegrees: $0 + bucketHalfWidth) }
        }

        /// Half the width of Vision's coarsest yaw bucket, in degrees.
        ///
        /// Observed values are 0, ±45 and ±90 with nothing between, so a
        /// reported value stands for everything within about 22 degrees of it.
        var bucketHalfWidth: Double { 22.0 }
    }

    /// The apparent left/right difference a given yaw manufactures, as a
    /// fraction of the measurement.
    ///
    /// `2·(w/D)·sin θ`, from the near/far magnification ratio in this file's
    /// header. Returned as a positive fraction: `0.06` is six percent of
    /// spurious asymmetry.
    static func perspectiveBias(
        yawDegrees: Double,
        widthOverDistance: Double = widthOverDistanceWorstCase
    ) -> Double {
        let radians = abs(yawDegrees) * .pi / 180
        return 2 * widthOverDistance * sin(radians)
    }

    /// How far the midline landmarks are from describing one straight midline.
    ///
    /// Brow centre, mouth centre and chin all sit at `u = 0` on an unturned,
    /// symmetric face. Their root-mean-square offset is a single number for
    /// "these landmarks do not agree about where the middle is", which happens
    /// when Vision has misplaced one, when the expression is strongly
    /// asymmetric, or when the face is partly out of frame.
    ///
    /// The nose tip is excluded on purpose: it is *supposed* to move off the
    /// midline under yaw, and including it would make the residual rise with
    /// the very quantity the residual is meant to be independent of.
    static func midlineResidual(offsets: [Double]) -> Double {
        guard !offsets.isEmpty else { return 0 }
        let sumOfSquares = offsets.reduce(0) { $0 + $1 * $1 }
        return (sumOfSquares / Double(offsets.count)).squareRoot()
    }

    /// Assemble a pose reading.
    ///
    /// ## Why there is no estimator here any more
    ///
    /// This used to estimate yaw twice from landmarks — from the nose tip's
    /// offset off the midline, and from the face contour's half-widths — and
    /// require the two to agree. Over the nine faces Vision located in a real
    /// photo library **they agreed on none**, and the nose-based estimator
    /// returned 34, 43 and 60 degrees for photographs Vision independently
    /// classified as frontal.
    ///
    /// The premise was wrong rather than the arithmetic. The estimator assumed
    /// `SkinGeometry.noseTip` sits on the facial midline, so that its offset is
    /// all yaw. It does not: measured against a midline the brow, mouth and
    /// chin find to within 0.02 interocular units, the nose tip is out by 0.18
    /// to 0.34, because Vision's `noseCrest` drifts steadily off-centre as it
    /// descends. Dividing that by a nasal-projection lever arm measures the
    /// landmark's own error.
    ///
    /// Vision has had a pose estimate the whole time, and `FaceAutoCapture`
    /// was already using it. So this asks, and reports "unknown" when there is
    /// no answer rather than manufacturing one.
    static func read(
        visionYaw: Double?,
        midlineOffsets: [Double],
        rollDegrees: Double
    ) -> Reading {
        Reading(
            yawDegrees: visionYaw.map(abs),
            rollDegrees: rollDegrees,
            midlineResidual: midlineResidual(offsets: midlineOffsets))
    }
}
