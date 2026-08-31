import Foundation

/// Every boundary the gate compares against, in one file, each with the reason
/// it has the value it has.
///
/// ## Read this before trusting a number here
///
/// **None of these thresholds has been validated against measurement
/// repeatability.** The acceptance criterion this module is built to
/// (`STATE.md` item 3, OFIQ's) is that quality must *predict repeatability* —
/// that a frame the gate calls marginal really does produce a noisier reading
/// than one it calls clean. Establishing that needs the test-retest study that
/// `brownfield/STATE.md` says everything funnels into and that nobody has run.
///
/// So: `QualityCalibration` is the instrument for checking these, and its
/// reading is `NOT MEASURED`. What follows is a defensible starting set, chosen
/// from the physics and from the calibration resolution of the existing skin
/// pipeline, and every one of them is written here rather than inline
/// specifically so that the study can move them in one place.
///
/// The corpus's own recurring criticism is of instruments that ship without
/// readings. This is one of those. The difference is that it says so, it names
/// the study that would fix it, and `QualityCalibration` is written to be able
/// to return "these thresholds are not predictive" as an outcome.
///
/// ## The circularity, stated plainly
///
/// These numbers were **calibrated against the synthetic fixture in
/// `AxisTests/QualityFixtures.swift`**, by dumping every metric across a clean
/// face and fifteen single-property perturbations and choosing separation
/// points. That is the only calibration available on a machine with no camera,
/// and it is genuinely useful — it is what caught three design errors that no
/// amount of reasoning had — but it is circular in exactly the way
/// `RED_TEAM_REVIEW` flagged a circular benchmark elsewhere in this corpus.
///
/// **What that circularity does and does not buy.** The fixture cannot tell us
/// a threshold is right for photographs; the synthetic face is smooth,
/// evenly-toned and has no lashes, brows or nostrils. What it *can* tell us is
/// that a metric separates the defect it names from a clean frame, that it does
/// not fire on the other fifteen perturbations, and roughly where the boundary
/// sits in the metric's own units. Those are ordering and specificity claims,
/// and they transfer. The absolute values do not.
///
/// So: expect these to move once real captures exist, treat the *ratios*
/// between clean and defective as the durable part, and do not quote any number
/// here as a validated operating point.
///
/// ## Units
///
/// Everything is computed at `SkinRaster.workingEdge` (448 px) on 0...255
/// luma unless a doc comment says otherwise. That matters: a Laplacian variance
/// is a *scale-dependent* quantity, so a threshold calibrated at 448 px is
/// meaningless at 1024. `QualityAssessor` enforces the working resolution
/// rather than trusting callers.
enum QualityThresholds {

    // MARK: - Focus

    /// Variance of the Laplacian, below which the face is out of focus.
    ///
    /// The classic Pech-Pacheco focus measure. The value is anchored to this
    /// pipeline rather than to the literature, where published figures are not
    /// comparable across resolution and bit depth: the skin texture detector
    /// resolves relief in a band near unit/100 of the face width, and a frame
    /// whose Laplacian variance falls below this no longer carries usable
    /// energy in that band.
    ///
    /// Fixture separation: clean 29.2 (stable at 28.9-29.2 across seeds and
    /// across base luma 96-196), defocused at sigma 2 gives 1.15, at sigma 3
    /// gives 0.99. Three orders of margin, so the floor's exact position
    /// between them barely matters.
    ///
    /// PROVENANCE: calibrated against the synthetic fixture, NOT validated
    /// against photographs. See the circularity note at the top of this file.
    static let laplacianVarianceFloor = 12.0

    /// Below this, the frame is so soft that nothing textural is readable.
    static let laplacianVarianceHardFloor = 4.0

    /// Tenengrad (squared Sobel gradient) floor, as a cross-check on the
    /// Laplacian.
    ///
    /// Two focus measures rather than one because the Laplacian is a
    /// second-derivative operator and therefore noise-amplifying: a dark, noisy
    /// frame can score a *high* Laplacian variance purely from sensor noise.
    /// Requiring both to pass is what stops the gate from calling a noisy blur
    /// sharp. This is the same shape as the fix that stopped a highlight rim
    /// reading as a wrinkle valley — one operator is not enough to identify
    /// what produced a response.
    ///
    /// The fixture confirmed the noise concern quantitatively: 9-sigma noise
    /// on an otherwise clean frame drives Laplacian variance to **1533** —
    /// fifty times the clean value — while genuine defocus drives it to 1. A
    /// Laplacian-only focus gate would call the noisiest possible frame the
    /// sharpest one in the set.
    ///
    /// Fixture separation: clean 6.74, defocus 0.69-1.24.
    ///
    /// PROVENANCE: calibrated against the synthetic fixture, NOT validated.
    static let tenengradFloor = 2.5

    /// Anisotropy above which the blur is directional, i.e. motion rather than
    /// defocus.
    ///
    /// Defocus is isotropic: it removes high frequencies equally in every
    /// direction. Motion blur removes them along one axis only, so the ratio of
    /// gradient energy across the dominant direction to energy along it is the
    /// discriminator. 0...1, where 0 is perfectly isotropic.
    ///
    /// Fixture separation: clean 0.017, defocus 0.030-0.032, motion 0.42
    /// (extent 3) to 0.56 (extent 5). Defocus stays near zero exactly as the
    /// isotropy argument predicts, which is the clearest confirmation in the
    /// set that this metric measures what it claims to.
    ///
    /// PROVENANCE: calibrated against the synthetic fixture, NOT validated.
    static let motionAnisotropyCeiling = 0.25

    // MARK: - Exposure

    /// Fraction of face pixels allowed at 255 in any channel before highlights
    /// are called clipped.
    ///
    /// A clipped pixel is not a bright pixel — it is a pixel whose value is
    /// unknown, because everything above the sensor's ceiling maps to the same
    /// number. Sebum measurement is the first casualty: `SkinRaster.minimumChannel`
    /// separates specular film from pale skin by how much the *smallest*
    /// channel lifts, and once all three channels clip that difference is gone.
    ///
    /// 2% is tight. It is meant to be: a small specular highlight on the nose
    /// tip is normal and is well inside this, while a window reflection across
    /// the forehead is not.
    ///
    /// PROVENANCE: chosen from the sebum metric's failure mode, NOT validated.
    static let highlightClipFractionMarginal = 0.02
    static let highlightClipFractionDisqualifying = 0.08

    /// Fraction at 0 before shadows are called crushed.
    ///
    /// Slightly looser than the highlight bound because a crushed shadow
    /// removes signal without adding a false one, whereas a blown highlight
    /// actively fabricates apparent shine.
    ///
    /// PROVENANCE: chosen, NOT validated.
    static let shadowClipFractionMarginal = 0.04
    static let shadowClipFractionDisqualifying = 0.14

    /// The 5th-to-95th percentile luma spread across the face, below which the
    /// lighting is too flat to resolve relief.
    ///
    /// Wrinkle and pore detection are shading measurements: they read the
    /// micro-shadow a feature casts. Perfectly diffuse frontal light casts no
    /// micro-shadow, which is why ring-light selfies flatter — and why they
    /// cannot be measured for lines. This threshold is the quantitative form of
    /// the 2001 wrinkle survey's warning, catalogued at
    /// `skin.objective-wrinkle-assessment`.
    ///
    /// Fixture separation: clean 24-30, flat lighting 3.2. Side lighting and a
    /// hard shadow both push it *up* (65 and 81), which is the reminder that
    /// this metric is a floor and not a window — too much range is an
    /// illumination problem, and `illuminationAsymmetry` is what catches it.
    ///
    /// PROVENANCE: calibrated against the synthetic fixture, NOT validated.
    static let dynamicRangeFloor = 15.0

    /// Mean face luma bounds. Outside these the sensor is working in a part of
    /// its response curve where the colour maths is least trustworthy.
    ///
    /// PROVENANCE: chosen, NOT validated.
    static let meanLumaFloor = 52.0
    static let meanLumaCeiling = 208.0

    /// Beyond these the face is not merely badly exposed, it is unrecoverable.
    ///
    /// The fixture forced this distinction. A frame crushed to mean luma 25
    /// has a shadow *clip* fraction of exactly zero — nothing is literally at
    /// 0 — so the clipping test does not fire, and the mean-luma test alone was
    /// written as marginal. The result was that a face four times too dark to
    /// read under-eye tone from was reported as merely degraded, and the
    /// reading would have been published with widened error bars rather than
    /// withheld.
    ///
    /// Clipping and darkness are different failures and the gate needs both:
    /// clipping is information destroyed at the ends, darkness is information
    /// never captured in the middle.
    ///
    /// PROVENANCE: calibrated against the synthetic fixture, NOT validated.
    static let meanLumaHardFloor = 38.0
    static let meanLumaHardCeiling = 236.0

    // MARK: - Illumination

    /// Normalised low-frequency luma gradient across the face, above which the
    /// illumination is called uneven.
    ///
    /// Computed as the range of a heavily blurred luma across the face divided
    /// by its mean, so it is a *relative* asymmetry and does not fire on a
    /// uniformly dark or uniformly bright frame.
    ///
    /// This is the metric that protects symmetry claims. A left-vs-right
    /// comparison under side lighting measures the lamp, not the person.
    ///
    /// PROVENANCE: chosen, NOT validated.
    static let illuminationAsymmetryMarginal = 0.22
    static let illuminationAsymmetryDisqualifying = 0.40

    /// Strength of the strongest straight luminance step across the face,
    /// above which a hard shadow edge is called.
    ///
    /// Distinguished from `unevenIllumination` by edge sharpness: a window's
    /// falloff is smooth and broad, a nose or a blind's shadow has an edge. The
    /// second is far worse for measurement because it looks exactly like a
    /// pigment boundary.
    ///
    /// Fixture separation: clean 0.76, blown highlights 1.09, side lighting
    /// 0.95, hard shadow 3.48. The margin here is the thinnest in the module —
    /// a factor of three rather than the factor of thirty the focus metrics
    /// enjoy — so this is the threshold most likely to be wrong on real
    /// photographs, and the first to re-examine when captures exist.
    ///
    /// PROVENANCE: calibrated against the synthetic fixture, NOT validated.
    static let hardShadowEdgeStrength = 2.2

    // MARK: - Colour

    /// Deviation of the face's mean chromaticity from the skin locus, in
    /// normalised r-g space, above which the illuminant is called strongly
    /// coloured.
    ///
    /// The skin-locus correction in `SkinColor` assumes the true chromaticity
    /// lies inside a known region. Beyond this distance that assumption is
    /// doing more work than it can support, and Gijsenij et al. 2011 —
    /// catalogued at `skin.color-constancy-survey` — is the reason not to
    /// simply trust a stronger correction instead: no single algorithm wins
    /// across datasets, so the honest move is to decline the frame rather than
    /// to correct harder.
    ///
    /// Fixture separation: clean 0.000, a mild cast (R x0.92, B x1.10) 0.000 —
    /// absorbed by the locus disc, which is the intended behaviour — and a
    /// strong cast (R x0.75, B x1.40) 0.068. Flat lighting registers 0.030 as
    /// an artefact of compressing all three channels toward a common midpoint,
    /// which is a real chromaticity shift and correctly stays below the floor.
    ///
    /// PROVENANCE: calibrated against the synthetic fixture, NOT validated.
    static let colourCastMarginal = 0.040
    static let colourCastDisqualifying = 0.090

    // MARK: - Noise

    /// Estimated sigma in flat face regions, above which the frame is noisy.
    ///
    /// Estimated by MAD over the residual after a small blur, restricted to
    /// pixels whose local gradient is low — i.e. skin, not eyelashes. Pore and
    /// spot detection both threshold on multiples of local noise, so a noisy
    /// frame does not produce wrong counts so much as it produces *unstable*
    /// ones, which is precisely the repeatability failure this gate exists for.
    ///
    /// Fixture separation: clean 1.33, 4-sigma injected noise 4.09, 9-sigma
    /// 8.76. The estimator recovers the injected sigma to within about 3%,
    /// which is the one metric in this module with an actual accuracy claim
    /// attached — because the fixture knows the true answer.
    ///
    /// PROVENANCE: estimator accuracy verified against known injected noise;
    /// the *thresholds* are still calibrated to the fixture, NOT validated.
    static let noiseSigmaMarginal = 3.4
    static let noiseSigmaDisqualifying = 7.0

    // MARK: - Framing

    /// Minimum face width as a fraction of frame width.
    ///
    /// Every pixel-scale threshold in the skin pipeline assumes the face fills
    /// a known share of the working raster. A face at half that scale has half
    /// the samples across a pore and the detectors silently under-report.
    ///
    /// PROVENANCE: derived from the working resolution, NOT validated.
    static let faceWidthFractionFloor = 0.34
    static let faceWidthFractionHardFloor = 0.22

    /// Margin, as a fraction of frame width, that must exist between the face
    /// bounding box and the frame edge.
    static let faceEdgeMargin = 0.01

    /// Head rotation tolerated, in degrees, before the region geometry is
    /// considered invalid.
    ///
    /// `SkinRegions` builds its polygons from landmarks under a near-frontal
    /// assumption. Beyond roughly this, the cheek polygons start to include
    /// the side of the nose.
    ///
    /// PROVENANCE: chosen from the region construction, NOT validated.
    static let yawDegreesMarginal = 12.0
    static let yawDegreesDisqualifying = 24.0
    static let rollDegreesMarginal = 10.0
    static let rollDegreesDisqualifying = 22.0

    // MARK: - Screen capture

    /// Peak of the normalised high-frequency autocorrelation, above which the
    /// frame looks like a photograph of a display.
    ///
    /// A screen has a regular pixel grid, which shows up as a sharp periodic
    /// peak that skin — which has no periodic structure at all — never
    /// produces. Worth detecting because a photo of a photo passes every other
    /// check here and measures nothing about a person.
    ///
    /// PROVENANCE: chosen, NOT validated. This detector is the least tested in
    /// the module and is deliberately set to fire rarely.
    static let screenPeriodicityPeak = 0.42
}
