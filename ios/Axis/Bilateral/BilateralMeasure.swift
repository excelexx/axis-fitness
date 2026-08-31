import Foundation

/// The kinds of paired measurement a bilateral comparison can be made of, and
/// what each one has to survive before it may be reported.
///
/// ## Why the gates are a property of the measurement
///
/// A single frame can be good enough for one bilateral question and useless for
/// another, and the difference is not a matter of degree.
///
/// A head turned eight degrees manufactures several percent of apparent width
/// asymmetry, which ruins a contour comparison — but it barely touches a colour
/// comparison, because a slightly rotated cheek is still the same cheek under
/// the same light. A key light two stops brighter on one side ruins every
/// colour reading and leaves a landmark distance completely untouched, because
/// where a pupil is does not depend on how brightly it is lit.
///
/// Applying one combined gate to both would therefore be wrong in both
/// directions at once: it would throw away good colour data from turned heads
/// and pass bad colour data from evenly-posed ones. So each measurement kind
/// declares which confounds actually reach it, and `BilateralGate` applies only
/// those.
///
/// ## The four questions this answers per measurement
///
///  - Does pose reach it? (Geometry: yes. Colour: barely.)
///  - Does lighting reach it? (Colour and texture: yes. Geometry: no.)
///  - Is there a threshold for "a person would notice"?
///  - May a magnitude be reported, or only a direction?
enum BilateralMeasure: String, CaseIterable, Identifiable, Sendable {

    /// A distance between paired landmarks, in interocular units — eyelid
    /// crease height, palpebral fissure height, the angle of a digit.
    ///
    /// The cleanest bilateral measurement Axis has: illumination-independent,
    /// and both sides come from one landmark pass, so a systematic landmark
    /// error largely cancels.
    case landmarkDistance

    /// Half-width of the silhouette at a stated height, in interocular units.
    ///
    /// The measurement most exposed to pose, because a turned head changes
    /// exactly this quantity and changes it asymmetrically.
    case contourWidth

    /// Redness inside a region pair, as an erythema index.
    ///
    /// The channel three of the eighteen bilateral questions are about:
    /// redness after wine, dermatitis under a watch strap, and the inflamed
    /// half of an asymmetric flare.
    case regionColour

    /// Pigment inside a region pair, as a melanin index.
    ///
    /// A separate measurement from redness rather than a second reading of it,
    /// because the questions differ. *Am I more sun-damaged on my driving
    /// side* is a pigment question, and answering it with an erythema index
    /// would report inflammation and call it sun damage — a confident answer
    /// to a question nobody asked.
    ///
    /// The two also move independently: a flush raises erythema and leaves
    /// melanin alone, and a tan does the reverse. Reporting whichever happens
    /// to be larger would let one masquerade as the other.
    case regionPigment

    /// A texture statistic inside a region pair — roughness, pore density.
    ///
    /// Shares the illumination gate with colour and adds the specular one:
    /// raking light across one cheek creates shadow structure that a texture
    /// statistic cannot distinguish from real relief, and a highlight erases
    /// the relief that is there.
    case regionTexture

    /// The share of a region pair covered by something — a lesion, a patch.
    case regionArea

    /// An ordinal grade assigned to each side on a photonumeric scale.
    case ordinalGrade

    var id: String { rawValue }

    /// What the person is told is being compared.
    var plainName: String {
        switch self {
        case .landmarkDistance: return "a distance between features"
        case .contourWidth: return "how wide each side sits"
        case .regionColour: return "redness"
        case .regionPigment: return "pigment"
        case .regionTexture: return "surface texture"
        case .regionArea: return "how much of the area it covers"
        case .ordinalGrade: return "a grade on a scale"
        }
    }

    /// Whether head turn materially reaches this measurement.
    ///
    /// Geometry: yes, through the perspective term in `BilateralPose`.
    /// Colour and grading: no. A cheek rotated a few degrees presents very
    /// nearly the same surface to the same light, and the region mask follows
    /// the landmarks rather than sitting at a fixed pixel position, so what is
    /// sampled is still the cheek.
    var sensitiveToPose: Bool {
        switch self {
        case .landmarkDistance, .contourWidth, .regionArea: return true
        case .regionColour, .regionPigment, .regionTexture, .ordinalGrade: return false
        }
    }

    /// Whether uneven lighting materially reaches this measurement.
    var sensitiveToIllumination: Bool {
        switch self {
        case .regionColour, .regionPigment, .regionTexture, .ordinalGrade: return true
        case .landmarkDistance, .contourWidth, .regionArea: return false
        }
    }

    /// Whether a highlight on one side invalidates it specifically.
    var sensitiveToSpecular: Bool {
        switch self {
        case .regionTexture, .regionColour, .regionPigment: return true
        case .landmarkDistance, .contourWidth, .regionArea, .ordinalGrade: return false
        }
    }

    /// Whether head *nod* reaches it — the confound Axis does not measure.
    ///
    /// Projected area depends on the angle between a surface and the sensor, so
    /// a nod changes the apparent area of anything not facing the camera
    /// squarely. The corpus flags the nostril question as extremely sensitive
    /// to exactly this. Since `BilateralPose` deliberately does not estimate
    /// pitch, a measurement that answers `true` here can never be reported as
    /// more than a lean.
    var sensitiveToUnmeasuredPitch: Bool {
        switch self {
        case .regionArea: return true
        case .landmarkDistance, .contourWidth, .regionColour, .regionPigment,
             .regionTexture, .ordinalGrade:
            return false
        }
    }

    /// Whether this measurement is taken once per region pair, or once for the
    /// whole face.
    ///
    /// Decides whether a `BilateralControl` is even possible. A per-pair
    /// measurement has four siblings in the same frame to be judged against; a
    /// whole-face one — the silhouette, the eye positions — has none, and its
    /// floor has to come from the pose model instead.
    var isPerRegionPair: Bool {
        switch self {
        case .regionColour, .regionPigment, .regionTexture, .regionArea,
             .ordinalGrade:
            return true
        case .landmarkDistance, .contourWidth: return false
        }
    }

    /// ## Why redness is not compared either, which leaves nothing
    ///
    /// Redness was the last measurement standing and it went the same way as
    /// the others, for a reason that took a positive control to find.
    ///
    /// Every negative control passed: a symmetric fixture produced nothing,
    /// uneven light was refused, findings flipped correctly under a mirror. But
    /// a negative control is satisfied perfectly by a pipeline that reports
    /// nothing, so the question it cannot answer is whether the thing works at
    /// all. Injecting a known flush into one cheek of a real photograph — 12 of
    /// 255 on the red channel, inside the skin gate, a visible change — answers
    /// it:
    ///
    ///  - the flush is found, and on the correct side;
    ///  - it clears its floor by about **1.2×**;
    ///  - it **disappears when the exposure is raised by six percent**.
    ///
    /// Two mechanisms, both measured, neither fixable by a constant:
    ///
    ///  1. **Clipping.** Comparing optical densities by subtraction rather than
    ///     by ratio removes exposure dependence exactly — until a highlight
    ///     clips, and then it does not. The signature is unmistakable: raising
    ///     exposure 6% drifts a regional erythema difference by 0.14 index
    ///     points at the median and 0.59 at worst, while *lowering* it by the
    ///     same 6% drifts only 0.03 and 0.07.
    ///  2. **Regions overlap.** `SkinRegions` assigns a pixel to every region
    ///     whose ellipse contains it, so a change confined to one cheek also
    ///     lands in the smile line and the jaw. The control assumes the other
    ///     pairs share the frame but not the condition, and near a boundary
    ///     they share both. Injecting into one cheek raised the leave-one-out
    ///     spread from 0.55 to 2.20 index points — the effect inflating the
    ///     very floor it then had to clear, even with the pair excluded.
    ///
    /// So the honest position is that the noise is comparable to the effect,
    /// and an answer that changes with the exposure of the same scene is
    /// arbitrary rather than wrong-sometimes. Nothing is compared.
    ///
    /// What would change it, in order of tractability: non-overlapping region
    /// masks; a clipping detector that refuses frames with saturated skin; and
    /// then a real test-retest figure from prompted duplicate captures.
    ///
    /// ## Why pigment is measured and not compared
    ///
    /// `regionPigment` was added to answer the driving-side photodamage
    /// question, which is a pigment question that redness cannot answer. It was
    /// then withdrawn the same day, by measurement.
    ///
    /// Re-measuring the same faces from their mirrors — an independent
    /// landmark detection under identical light — put the melanin channel's own
    /// drift at **median 0.102, p90 0.177** as a fraction, against **0.021 and
    /// 0.040** for erythema over the same photographs and the same masks. Of
    /// the four pigment differences large enough to be reported, three were
    /// 0.125 to 0.209: at or below the channel's own noise.
    ///
    /// The mechanism is clear. `SkinColor.erythemaIndex` is a ratio between
    /// channels, so overall illumination largely cancels; `melaninIndex` is
    /// closer to an absolute reflectance and does not. Moving the mask onto
    /// slightly differently-lit skin moves melanin with it.
    ///
    /// So the reading is still taken — it costs nothing and a future
    /// illumination-invariant pigment statistic would want the same plumbing —
    /// and it is never compared. What would change this is a pigment measure
    /// that cancels illumination the way erythema does, not more data.
    ///
    /// Whether the floor for this measurement rests on anything real.
    ///
    /// ## Why texture is not offered, when the code to measure it exists
    ///
    /// `BilateralControl` judges a pair against the spread of the same
    /// statistic across the other pairs, and scales that spread by each pair's
    /// pixel count, because sampling error falls as `1/√n`. For a regional mean
    /// — colour — that works: on a face drawn symmetric, the residuals come out
    /// near `1e-5` against a floor of `0.01`, three orders of magnitude clear.
    ///
    /// For roughness it does not, and the verifier said so: two of five pairs
    /// on a perfectly symmetric fixture read as findings, at 4% and 9%.
    ///
    /// The mechanism is understood. Roughness is the standard deviation of a
    /// **band-passed** field, and band-passing correlates neighbouring pixels
    /// over the filter's width. The effective number of independent samples is
    /// therefore far below the pixel count — by a factor set by the filter
    /// kernel and the region's shape — so scaling the floor by `n` overstates
    /// the information by that same factor and the floor comes out far too
    /// tight.
    ///
    /// Knowing the mechanism is not the same as having the number. Fitting a
    /// correlation factor until this one synthetic fixture goes quiet would be
    /// fitting the model to the fixture, and the resulting floor would be
    /// calibrated to a drawing rather than to skin.
    ///
    /// So bilateral texture is withheld. What would unlock it is
    /// `BilateralNorms.bilateralTestRetest` — prompted duplicate captures,
    /// harvested through `Repeatability/NoiseHarvest`, giving a measured figure
    /// for how much this statistic moves when nothing has. That is a data
    /// collection task, not a modelling one, and the rule in
    /// `brownfield/STATE.md` applies unchanged: a pair only counts if the app
    /// asked for it.
    ///
    /// The cost is one corpus question — `G04`, the driving-side photodamage
    /// question, which needs texture alongside colour. It is a real cost and it
    /// is smaller than the alternative, which is telling people with symmetric
    /// faces that one side is rougher than the other.
    ///
    /// ## Why shape is not compared either
    ///
    /// `landmarkDistance` and `contourWidth` are withheld for a different
    /// reason, and it is not that the measurements are bad — it is that the
    /// pose gate they depend on could not be validated.
    ///
    /// `BilateralPose` estimated head yaw two ways and required them to agree.
    /// Run over the nine faces Vision could locate in a real photo library,
    /// **they agreed on none of them**, and the nose-based estimator returned
    /// 34°, 43° and 60° for photographs that are plainly front-on. The cause is
    /// upstream: on those same frames the brow, mouth and chin centres sit
    /// within 0.02 interocular units of the midline while the `noseTip`
    /// landmark sits 0.18 to 0.34 off it, so the lever arm the estimator
    /// divides by is measuring the landmark's own error.
    ///
    /// The synthetic fixture could not have caught this — it draws the nose
    /// exactly on the midline by construction — which is worth recording as a
    /// limit of testing against drawings.
    ///
    /// Without a working pose gate there is no floor for a shape comparison
    /// that rests on anything, and the confound it would need to clear is large:
    /// a ten-degree turn manufactures about 6% of apparent asymmetry, more than
    /// the smallest asymmetry a person can see. So shape is withheld until the
    /// midline reference is fixed, and colour — which barely depends on pose at
    /// all — carries the feature on its own.
    var hasGroundedNoiseModel: Bool {
        switch self {
        case .regionColour, .regionPigment, .landmarkDistance, .contourWidth,
             .regionTexture, .regionArea, .ordinalGrade:
            return false
        }
    }

    /// Whether a published perceptual threshold applies.
    ///
    /// Only the millimetre-scale geometric ones. The perceptual figure in the
    /// corpus is for facial asymmetry as a distance, and stretching it to cover
    /// "how much redder is redder enough to notice" would be inventing a number
    /// by analogy — the thing `brownfield/README.md` exists to prevent.
    var hasPerceptualThreshold: Bool {
        switch self {
        case .landmarkDistance, .contourWidth: return true
        case .regionColour, .regionPigment, .regionTexture, .regionArea,
             .ordinalGrade:
            return false
        }
    }

    /// Whether a size may be put on the difference, or only a direction.
    ///
    /// Grading may not: the corpus puts inter-rater kappa for photonumeric
    /// photodamage at 0.77–0.83, so a one-grade gap between two sides sits
    /// inside the range two trained raters disagree over. A direction survives
    /// that; a magnitude does not.
    ///
    /// Area may not either, for the pitch reason above.
    var admitsMagnitude: Bool {
        switch self {
        case .landmarkDistance, .contourWidth, .regionColour, .regionPigment,
             .regionTexture:
            return true
        case .ordinalGrade, .regionArea:
            return false
        }
    }

    /// How two sides of this measurement should be compared.
    ///
    /// ## Why this is not always a fraction
    ///
    /// Everything here was originally compared as a fraction of the pair's
    /// mean, which is the right scale-free form for a *geometric* quantity: a
    /// width twice as far from the camera is twice as small, and the ratio
    /// cancels it.
    ///
    /// It is the wrong form for an **optical density**, and using it cost the
    /// feature its exposure invariance. `SkinColor.erythemaIndex` is
    ///
    ///     100 · (1.335·log₁₀(Rᵣ) − log₁₀(R_g))
    ///
    /// so scaling both channels by an exposure factor `k` shifts the index by
    /// `33.5·log₁₀(k)` — **the same shift on both sides**. The difference
    /// between the sides is therefore exactly invariant, and the *fraction* is
    /// not, because the mean in its denominator moves with the exposure.
    ///
    /// Measured: a six percent exposure change moved a regional erythema index
    /// of about 8.9 by roughly 0.85, which shrank every fractional difference
    /// by around nine percent, which was enough to make a deliberately injected
    /// flush disappear. Comparing the difference directly removes the whole
    /// effect by construction rather than by tuning a threshold against it.
    ///
    /// The rule generalises: a measurement already in a logarithmic domain is
    /// compared by subtraction, one in a linear domain by ratio.
    enum ComparisonBasis {
        /// Difference in the measurement's own units. For log-domain indices,
        /// where a difference is already a ratio of the underlying quantity.
        case difference
        /// Difference as a fraction of the pair's mean. For linear quantities,
        /// where the ratio is what cancels distance and scale.
        case fraction
    }

    var comparisonBasis: ComparisonBasis {
        switch self {
        case .regionColour, .regionPigment:
            // Optical densities. Already logarithmic; see above.
            return .difference
        case .landmarkDistance, .contourWidth, .regionArea, .regionTexture,
             .ordinalGrade:
            return .fraction
        }
    }

    /// The smallest difference this measurement will ever call real, in
    /// whatever units `comparisonBasis` implies.
    ///
    /// Measured for erythema, reasoned for the rest. See
    /// `BilateralNorms.bilateralTestRetest` for how the erythema figure was
    /// obtained and why it is a lower bound.
    var irreducibleFloor: Double {
        switch comparisonBasis {
        case .difference:
            // Index units, set to the worst re-measurement observed across
            // both the mirror run and five perturbations. See
            // `BilateralNorms.bilateralTestRetest`.
            return 0.60
        case .fraction:
            return 0.040
        }
    }

    /// The unit a difference in this measurement is expressed in.
    var unit: String {
        switch self {
        case .landmarkDistance, .contourWidth: return "interocular units"
        case .regionColour, .regionPigment: return "index points"
        case .regionTexture: return "index"
        case .regionArea: return "share of region"
        case .ordinalGrade: return "grades"
        }
    }
}

/// One paired reading, before any judgement is made about it.
///
/// Deliberately dumb: two numbers, what they are, and where they came from.
/// Everything that decides what the pair *means* lives in `BilateralComparison`
/// and reads this, so that the extraction and the judgement can be tested
/// against each other rather than as one step.
struct BilateralReading: Equatable, Sendable {
    let measure: BilateralMeasure
    /// What was compared — "cheek", "eyelid crease".
    let label: String
    /// The value on the `u < 0` side.
    let negative: Double
    /// The value on the `u > 0` side.
    let positive: Double
    /// How many pixels, or landmark points, each side rested on. A pair where
    /// one side is a tenth the size of the other is not a fair comparison
    /// however close the two numbers are.
    let negativeSupport: Int
    let positiveSupport: Int

    /// Signed difference, positive side minus negative side.
    var difference: Double { positive - negative }

    /// Difference as a fraction of the pair's mean.
    ///
    /// Returns `nil` rather than zero when the mean is at or below zero: a
    /// fraction of nothing is not zero difference, it is no answer, and the two
    /// must not arrive at the verdict looking alike.
    var fractionalDifference: Double? {
        let mean = (positive + negative) / 2
        guard mean > 1e-9 else { return nil }
        return difference / mean
    }

    /// The difference in whatever form this measurement should be compared in.
    ///
    /// See `BilateralMeasure.ComparisonBasis`: a log-domain index is compared
    /// by subtraction, because a difference of densities is already a ratio of
    /// reflectances and is therefore invariant to exposure. A linear quantity
    /// is compared as a fraction, because the ratio is what cancels distance.
    ///
    /// Every threshold, floor and control in this module works in this
    /// quantity, so the units differ per measurement and are named by
    /// `BilateralMeasure.unit`.
    var comparableDifference: Double? {
        switch measure.comparisonBasis {
        case .difference:
            return difference
        case .fraction:
            return fractionalDifference
        }
    }

    /// Whether the two sides rest on comparable amounts of evidence.
    ///
    /// A three-quarter view keeps one cheek and loses most of the other, and
    /// the surviving sliver of the far cheek is both small and drawn from the
    /// part nearest the midline — which is systematically different skin. The
    /// ratio floor catches that before the numbers get compared.
    var supportIsBalanced: Bool {
        let low = Double(min(negativeSupport, positiveSupport))
        let high = Double(max(negativeSupport, positiveSupport))
        guard high > 0 else { return false }
        return low / high >= 0.55 && low >= 24
    }
}
