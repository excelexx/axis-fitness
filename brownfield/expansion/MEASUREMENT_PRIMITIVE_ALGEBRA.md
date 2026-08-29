# Expansion pass — THE MEASUREMENT PRIMITIVE ALGEBRA

Axis: **algebra** — derive the minimal measurement instruction set.
Author: brownfield expansion agent (breadth mandate)
Researched / accessed: **2026-08-28** unless a different date is stamped inline.
Repo state: `main` @ `c1942fe`.
Sibling dossier not to be duplicated: `capabilities/compiler/MEASUREMENT_COMPILER.md`
(that one covers *how the sentence becomes a plan*; this one covers *what the plan
is allowed to say*).

Provenance tags used throughout: `[vendor]` `[paper]` `[independent]` `[anecdotal]`
`[inference]`. A fourth tag `[UNVERIFIED-THIS-PASS]` marks claims I believe from
training data but **could not confirm against a primary source in this session**
because the source was paywalled, 403/404, or the web-search budget was exhausted
(see §12 SATURATION for the honest accounting). Treat `[UNVERIFIED-THIS-PASS]` as a
research task, not as evidence.

---

## 0. The one-paragraph answer

**The thesis is true, but it is true about the wrong half of the problem.** Three
independent fields — bioimage analysis, radiomics, and geometric morphometrics —
independently converged on a *closed* measurement vocabulary of roughly 20
parameterised generators, and they did it decades apart without talking to each
other. That convergence is strong evidence that "no bespoke model per trait" is
achievable for the **measure** step. But every one of those fields ships that
closed vocabulary alongside an **open, hand-tuned, per-assay addressing step**
(CellProfiler's `Identify*` modules, PlantCV's per-species segmentation, QuPath's
per-stain cell detection). The measurement algebra is small; the *addressing*
algebra is where the combinatorics actually live, and none of the seed operations
in the brief name it correctly. The seed list is also missing the entire
uncertainty/provenance sublanguage that makes a measurement longitudinal rather
than merely repeated. My derived instruction set is **43 instructions over 13
types, factored into 6 groups**, of which only **14 are measurement verbs**. The
other 29 are addressing, canonicalisation, qualification and comparison — and
that ratio is the finding.

---

## 1. Method

I mined seven bodies of prior art that have already shipped a "measurement
compiler", extracted their primitive taxonomies verbatim where I could reach the
primary source, then looked for the operations that appear in **more than one**
field under **different names**. Cross-field recurrence is the selection
criterion: an operation that bioimage analysis, industrial metrology and
geomorphology all independently invented is almost certainly a genuine primitive;
an operation only one field has is probably domain-specific packaging.

Then I ran two self-interrogation passes (§10) asking what field I had not
touched, and searched those. The second pass is where DICOM SR, FHIR/UCUM,
digital image correlation, geomorphic change detection and psychophysics entered
— i.e. the second pass produced more novel value than the first, which is a
signal that a third pass would still be paying.

---

## 2. Prior art, extracted verbatim

### 2.1 CellProfiler — a shipped measurement compiler for cells

Primary source: CellProfiler 4.2.4 manual,
`https://cellprofiler-manual.s3.amazonaws.com/CellProfiler-4.2.4/modules/` —
accessed 2026-08-28. Code licence **BSD-3-Clause**; no model weights in the core
(the deep-learning segmenters are plugins with their own licences).

This is the single most directly transferable artefact in the whole survey,
because it is *architecturally* what we are building: a pipeline of typed modules
where measurement modules are generic and identification modules are per-assay.

**Measurement module taxonomy (verbatim from the Measurement page):**

| Module | Features produced (verbatim) |
|---|---|
| `MeasureObjectSizeShape` | Area, Volume, Perimeter, SurfaceArea, FormFactor, Convex Area, Solidity, Extent, EulerNumber, Center_X/Y/Z, BoundingBoxMinimum_X/Y/Z, BoundingBoxMaximum_X/Y/Z, BoundingBoxArea, BoundingBoxVolume, Eccentricity, MajorAxisLength, MinorAxisLength, EquivalentDiameter, Orientation, Compactness, MaximumRadius, MedianRadius, MeanRadius, MinFeretDiameter, MaxFeretDiameter, **Zernike shape features (30 measurements, orders 0–9)**, Spatial Moments, Central Moments, Normalized Moments, **Hu Moments**, Inertia Tensor, Inertia Tensor Eigenvalues |
| `MeasureObjectIntensity` | IntegratedIntensity, MeanIntensity, StdIntensity, MaxIntensity, MinIntensity, IntegratedIntensityEdge, MeanIntensityEdge, StdIntensityEdge, MaxIntensityEdge, MinIntensityEdge, **MassDisplacement**, LowerQuartileIntensity, MedianIntensity, MADIntensity, UpperQuartileIntensity, Location_CenterMassIntensity_X/Y, Location_MaxIntensity_X/Y |
| `MeasureObjectIntensityDistribution` | **FracAtD, MeanFrac, RadialCV**, Zernike (magnitude + phase) |
| `MeasureTexture` | Haralick: AngularSecondMoment, Contrast, Correlation, Variance, InverseDifferenceMoment, SumAverage, SumVariance, SumEntropy, Entropy, DifferenceVariance, DifferenceEntropy, InfoMeas1, InfoMeas2 — each per direction (`_00,_01,_02,_03` in 2D; 13 vectors in 3D) |
| `MeasureGranularity` | Granularity (one per spectrum instance) |
| `MeasureObjectNeighbors` | NumberOfNeighbors, PercentTouching, FirstClosestObjectNumber, FirstClosestDistance, SecondClosestObjectNumber, SecondClosestDistance, AngleBetweenNeighbors, Object relationships |
| `MeasureObjectSkeleton` | NumberTrunks, NumberNonTrunkBranches, NumberBranchEnds, TotalObjectSkeletonLength |
| `MeasureColocalization` | Correlation, Slope, Overlap coefficient, Manders coefficient, Manders (Costes Automated Threshold), Rank Weighted Colocalization |
| `MeasureImageQuality` | **FocusScore, LocalFocusScore, Correlation, PowerLogLogSlope**, PercentMaximal, PercentMinimal, intensity stats, Scaling, Threshold |
| `MeasureImageOverlap` / `MeasureObjectOverlap` | TPR, FPR, TNR, FNR, Precision, Recall, F-factor, **Earth mover's distance**, Rand index, Adjusted Rand index |
| `MeasureImageAreaOccupied` | AreaOccupied/VolumeOccupied, Perimeter/SurfaceArea, TotalArea/TotalVolume |

**Non-measurement modules (the half the seed list forgets).** Object Processing
(verbatim descriptions): `IdentifyPrimaryObjects` ("identifies biological objects
of interest"), `IdentifySecondaryObjects` ("using objects identified by another
module as a starting point"), `IdentifyTertiaryObjects` ("by removing smaller
primary objects from larger secondary objects"), `RelateObjects` ("assigns
relationships; all objects within a parent object become its children"),
`FilterObjects` ("eliminates objects based on their measurements"),
`ClassifyObjects`, `MaskObjects`, `SplitOrMergeObjects`, `ExpandOrShrinkObjects`,
`ResizeObjects`, `CombineObjects`, `ConvertObjectsToImage`,
`ConvertImageToObjects`, `IdentifyObjectsManually`, `EditObjectsManually`,
`IdentifyObjectsInGrid`, **`TrackObjects`** ("allows tracking objects throughout
sequential frames" — produces distance traveled, displacement, lifetime,
linearity; supports LAP linking).

Image Processing (verbatim): **`Align`** ("aligns images relative to each other,
for example, to correct shifts in the optical path"), **`CorrectIlluminationCalculate`**
/ **`CorrectIlluminationApply`** ("corrects uneven illumination/lighting/shading"),
`Crop`, `Resize`, `RescaleIntensity`, `Smooth`, `Threshold`, `Morph`,
`EnhanceEdges`, `EnhanceOrSuppressFeatures`, `ColorToGray`, `GrayToColor`,
`ImageMath`, `MakeProjection`, `MaskImage`, `FlipAndRotate`, `Tile`,
`UnmixColors`, `OverlayOutlines`, `InvertForPrinting`.

**Three transferable design decisions, and one warning.**

1. *Measurement names are compound and self-describing*:
   `Category_Feature_Image_Scale` (e.g. `Texture_Contrast_DNA_3_00`). The scale
   and the source image are **part of the identity of the measurement**, not
   metadata. Two contrasts at different scales are different measurands. Our
   `MetricId` union (`src/domain/types.ts`) is a flat enum of 13 strings and
   cannot express this. **This is a concrete schema defect in the prototype.**
2. *`RelateObjects` is a first-class operation*, not a query. Containment
   (lesion-in-cheek-zone, pore-in-patch) is structural, and it is what lets a
   generic `COUNT` answer "how many spots on my left cheek" without a cheek-spot
   model.
3. *`TrackObjects` is separate from `Identify*`*. Finding a thing and finding
   *that same thing again* are different operations with different failure modes.
   The seed list's `track` conflates intra-sequence tracking with cross-session
   re-acquisition; those are not the same problem and only the second one matters
   to us.
4. **Warning.** A CellProfiler pipeline is a per-assay artefact. The measurement
   modules generalise; the identification modules are hand-tuned per experiment
   and are the reason CellProfiler needs a GUI and a human. Twenty years of the
   most successful measurement compiler in existence did **not** make the
   addressing step generic. `[independent, inference from the module taxonomy and
   documented workflow]`

### 2.2 ImageJ / Fiji — the Set Measurements set

Primary source: `https://imagej.net/ij/docs/guide/146-30.html` — accessed
2026-08-28. Licence: ImageJ is public domain; Fiji is GPL-mixed.

Measurements: Area; Mean gray value; Standard deviation; Modal gray value; Min &
max gray level; Centroid; **Center of mass** ("brightness-weighted average of the
x and y coordinates"); Perimeter; Bounding rectangle; Fit ellipse (major, minor,
angle); Shape descriptors; **Feret's diameter** ("longest distance between any two
points along the selection boundary, also known as maximum caliper"); Integrated
density; Median; Skewness ("third order moment about the mean"); Kurtosis ("fourth
order moment about the mean"); Area fraction; Stack position.

Shape descriptor formulas, verbatim:
- Circularity `4π × (Area)/(Perimeter²)`
- Aspect ratio `(Major Axis)/(Minor Axis)`
- Roundness `4 × (Area)/(π × Major axis²)`
- Solidity `(Area)/(Convex area)`

Options that are secretly algebra: **`Limit to threshold`** (measure only admitted
pixels), **`Redirect to`** ("measurements on one image using selections from
another" — i.e. *the region and the field it is measured on are separate
arguments*), `Invert Y coordinates` (datum handedness), and the explicit NaN /
Infinity contract for measurements that do not apply to a selection type. That
last one is a typed-failure convention we should copy: **an inapplicable
measurement returns a typed absence, not a zero.**

**MorphoLibJ** (Fiji plugin, **GPLv2**, doi:10.1093/bioinformatics/btw413,
`https://imagej.net/plugins/morpholibj` accessed 2026-08-28) extends this with
the operations classical ImageJ lacks and which we specifically need:
Crofton-formula perimeter and surface area; sphericity `36π·V²/S³`; inertia
ellipse/ellipsoid (centroid, radii, orientation angles); **geodesic diameter**;
**largest inscribed circle/sphere radius**; per-region intensity statistics. The
geodesic diameter and inscribed-sphere radius are exactly the "measure a thing
that is not convex" operations that Feret diameters get wrong on body surfaces.

### 2.3 scikit-image `regionprops` — the complete property list

Primary source: `https://scikit-image.org/docs/stable/api/skimage.measure.html`,
version shown **0.26.0**, accessed 2026-08-28. Licence **BSD-3-Clause**.

Complete list (nD unless noted): `area`, `area_bbox`, `area_convex`,
`area_filled`, `axis_major_length`, `axis_minor_length`, `bbox`, `centroid`,
`centroid_local`, `centroid_weighted`, `centroid_weighted_local`, `coords`,
`coords_scaled`, `eccentricity` *(2D only)*, `equivalent_diameter_area`,
`euler_number`, `extent`, `feret_diameter_max`, `image`, `image_convex`,
`image_filled`, `image_intensity`, `inertia_tensor`, `inertia_tensor_eigvals`,
`intensity_max`, `intensity_mean`, `intensity_median`, `intensity_min`,
`intensity_std`, `label`, `moments`, `moments_central`, `moments_hu` *(2D only)*,
`moments_normalized`, `moments_weighted`, `moments_weighted_central`,
`moments_weighted_hu` *(2D only)*, `moments_weighted_normalized`, `num_pixels`,
`orientation`, `perimeter`, `perimeter_crofton`, `slice`, `solidity`.

Two structural lessons:
- **`spacing` and `coords_scaled`.** Physical scale is an argument to the
  measurement function, not a post-hoc multiplication. Scale provenance lives with
  the measurement.
- **`extra_properties`.** The library ships an escape hatch: a user function that
  receives the mask and optionally the intensity image. Any real instruction set
  needs one closed core plus a *typed* extension point, or it will be extended by
  forking. Our equivalent must be a sandboxed, versioned, pinned expression — not
  arbitrary code — or historical measurements stop reproducing.

Collapse count: **44 properties reduce to ~11 generators** (region mass, bounding
geometry, moment tensor at order n, convex hull, filled hull, boundary length,
caliper extremum, Euler characteristic, intensity distribution statistic,
weighted moment, coordinate export). That 4:1 collapse ratio is the first hard
evidence for the thesis.

### 2.4 IBSI and PyRadiomics — the closed, code-numbered feature set

**This is the most important prior art in the report and it is absent from the
brief's taxonomy.** See §3.1 for why it is a new category; here is the extraction.

Primary sources: `https://theibsi.github.io/` and
`https://ibsi.readthedocs.io/en/latest/03_Image_features.html`, accessed
2026-08-28. IBSI-1 completed March 2020 (published *Radiology*), establishing
**169 reference feature values**, a standardised processing workflow and
reporting guidelines. IBSI-2 (filters: wavelets, Laplacian of Gaussian) completed
February 2024, published *Radiology*. `[vendor/consortium]`

Every feature has a **four-character code**. Verbatim samples:

- Morphology (family): Volume (mesh) `RNU0`, Volume (voxel counting) `YEKZ`,
  Surface area (mesh) `C0JK`, Surface to volume ratio `2PR5`, Compactness 1
  `SKGS`, Compactness 2 `BQWJ`, Spherical disproportion `KRCK`, Sphericity
  `QCFX`, Asphericity `25C7`, **Centre of mass shift `KLMA`**, Maximum 3D
  diameter `L0JK`, Major axis length `TDIC`, Minor axis length `P9VJ`, Least axis
  length `7J51`, Elongation `Q3CK`, Flatness `N17B`, Volume density (AABB) `PBX1`,
  Area density (AABB) `R59B`, Volume density (AEE) `6BDE`, Area density (AEE)
  `RDD2`, Volume density (convex hull) `R3ER`, Area density (convex hull) `7T7F`,
  Integrated intensity `99N0`, **Moran's I index `N365`**, **Geary's C measure
  `NPT7`**.
- Local intensity `9ST6`: Local intensity peak `VJGA`, Global intensity peak `0F91`.
- Intensity-based statistical `UHIW`: 18 features (`Q4LE` mean … `5ZWQ` RMS).
- Intensity histogram `ZVCW`: 23 features including **Maximum histogram gradient
  `12CE`** and its intensity `8E6O`.
- Intensity-volume histogram `P88C`: 5 features.
- GLCM 25, GLRLM 16, GLSZM 16, GLDZM 16, NGTDM 5, NGLDM 17.

**PyRadiomics** (`https://pyradiomics.readthedocs.io/en/latest/features.html`,
accessed 2026-08-28; code licence **BSD-3-Clause**) is the reference
implementation and, critically, **documents its own deviations from IBSI**:
`Total Energy` is not in IBSI; `Standard Deviation` is not in IBSI (correlated
with variance); **kurtosis is uncorrected in PyRadiomics while IBSI uses excess
kurtosis (−3)**; `Dissimilarity`, `Homogeneity 1/2`, `Sum Variance` are deprecated
as mathematically identical to other features; `Compactness 1/2` and `Spherical
Disproportion` disabled by default as correlated.

**What this buys us.** Four things no other source in the survey provides:

1. **Proof that a closed feature catalogue is achievable** — 169 features, frozen,
   with reference values.
2. **Proof that it is expensive** — it took an international consortium roughly a
   decade to make *definitions that look trivial* produce the same number in two
   implementations. Anyone who thinks `perimeter` is unambiguous should read the
   Crofton-vs-boundary-pixel discrepancy between ImageJ, MorphoLibJ and
   scikit-image (`perimeter` vs `perimeter_crofton` are both shipped in
   scikit-image *because they disagree*).
3. **Aggressive de-duplication as policy.** PyRadiomics deprecates features that
   are mathematically identical to others. Our catalogue must do the same, and
   must record correlations, or the dashboard shows the user six views of one
   number and calls it six pieces of evidence.
4. **Stable identifiers.** Four-character codes decouple the measurand's identity
   from its display name. Rename freely; never re-key. Our `MetricId` strings are
   display-coupled and will break history on the first rename.

### 2.5 Geometric morphometrics — the century-old longitudinal shape field

**geomorph** — `https://cran.r-project.org/web/packages/geomorph/index.html`,
accessed 2026-08-28. **Version 4.1.1, dated 2026-07-05, licence GPL (≥3)**,
maintainer Dean Adams, depends on `RRPP (≥2.1.0)`, R ≥ 4.4.0. Description
verbatim: *"Read and manipulate landmark data, generate shape variables via
Procrustes analysis for points, curves and surfaces, perform shape analyses, and
provide graphical depictions of shapes and patterns of shape variation."*

Operations of interest:
- `gpagen` — generalized Procrustes analysis over points, curves, surfaces.
  Semilandmarks on curves are declared via a `curves=` matrix "which specifies the
  semilandmarks and two neighboring landmarks to specify the tangent direction for
  sliding". Two sliding criteria: **minimum bending energy** (default,
  `ProcD=FALSE`) or **Procrustes distance** (`ProcD=TRUE`). `[vendor/docs,
  rdrr.io/cran/geomorph/man/gpagen.html, accessed 2026-08-28]`
- `bilat.symmetry` — Procrustes ANOVA decomposition of symmetry, distinguishing
  **matching symmetry** ("each object contains mirrored pairs of structures, e.g.
  right and left hands") from **object symmetry** ("a single object is symmetric
  about a midline, e.g. right and left sides of human faces"). Significance by
  permutation.

Procrustes mechanics (`https://en.wikipedia.org/wiki/Procrustes_analysis`,
accessed 2026-08-28): translation removed by centring on the centroid; scale
removed by dividing by RMS distance to origin (**centroid size**); rotation by
minimising summed squared distances (SVD in 3D). GPA iterates: superimpose to a
reference, compute the mean, re-reference until convergence.

**Why this field matters more than the brief implies.** `bilat.symmetry` is not
just a symmetry metric — the standard design includes **replicate digitisations**,
and the ANOVA decomposition then yields a *measurement-error variance component*
alongside the biological components. Geometric morphometrics has, since the
1990s, treated "how much of this apparent shape difference is my digitiser
shaking" as a mandatory term in the model. That is precisely the discipline our
product needs and it is available as an off-the-shelf statistical design, not a
research project.

**And the field's own documented failure mode, which attacks our architecture
directly:** the **"Pinocchio effect"** — because GPA distributes residuals to
minimise total squared distance, a large *localised* shape change is smeared
across *all* landmarks, so a real change at one location appears as small changes
everywhere. `[UNVERIFIED-THIS-PASS — well-established in the morphometrics
literature (Chapman 1990; von Cramon-Taubadel et al. 2007) but I could not fetch a
primary source this session; verify before relying on it]`. If true as I recall
it, **"align then measure" is actively wrong for every local question in our
product** — eye bags, a forearm patch, one knuckle — and the correct pattern is
*align on a stable subset, measure in the residual*, i.e. our `DATUM` instruction
must take an explicit stable-landmark subset rather than "all landmarks".

**Momocs** (outline morphometrics: elliptic Fourier, radii variation, tangent
angle, discrete cosine) — `https://cran.r-project.org/web/packages/Momocs/`
accessed 2026-08-28: **REMOVED FROM CRAN 2026-03-18** because "issues were not
corrected despite reminders". Archived versions only. **This is a live
dependency-rot finding**: elliptic Fourier descriptors remain a good primitive but
the leading R implementation is now unmaintained. Do not plan around it.

**Elastic shape analysis / SRVF** — `fdasrvf`,
`https://cran.r-project.org/web/packages/fdasrvf/`, accessed 2026-08-28:
**version 2.4.4, dated 2026-05-07, licence GPL-3**. Description verbatim:
alignment, PCA and modelling "using the square-root velocity framework" enabling
"elastic analysis of functional data through phase and amplitude separation"
(Srivastava et al. 2011; Tucker et al. 2014). **Amplitude/phase separation is the
correct formalism for a problem we will hit constantly**: when a jawline contour
changes, part of the change is the contour's *shape* and part is *where along the
contour we started sampling*. Procrustes cannot separate those; SRVF can.

### 2.6 Statistical shape modelling — licence audit

| Toolkit | Code licence | Weights | Repo signals | Note |
|---|---|---|---|---|
| **ShapeWorks** (SCI Institute, Utah) | **MIT** — confirmed from `raw.githubusercontent.com/SCIInstitute/ShapeWorks/master/LICENSE.txt`, accessed 2026-08-28, header "ShapeWorks: Particle-based Shape Correspondence and Visualization Software … The MIT License … Copyright (c) 2009 Scientific Computing and Imaging Institute, University of Utah" | none shipped (optimisation, not learned weights) | 133★, v6.6 visible | "learns population-specific shape parameterization directly from user data"; "automated placement of dense corresponding landmarks" |
| **Deformetrica** | **MIT** (LICENSE.txt on GitLab) | none | GitLab `icm-institute/aramislab/deformetrica`, 1,598 commits, 1 release; GitHub mirror **404s** | Tagline "learn from shapes". Registration/atlas/geodesic-regression/longitudinal-atlas/parallel-transport claims **UNVERIFIED-THIS-PASS** — the GitLab landing page did not render the README |
| **Scalismo** (Basel) | **Apache-2.0** | not specified | 268★, 66 forks, **7 open issues**, 1,839 commits; maintained by Univ. Basel + Shapemeans GmbH | Scala. Gaussian-process morphable models claim **UNVERIFIED-THIS-PASS** |
| **SlicerMorph** | **BSD-2-Clause** | n/a | 118★, 1,450 commits | Modules: **ALPACA, MALPACA**, CreateSemiLMPatches, **GPA**, MarkupEditor, PlaceLandmarkGrid, PlaceSemiLMPatches, ProjectSemiLM, PseudoLMGenerator, FastModelAlign, QuickAlign, MergeMarkups, Animator |

**ALPACA is the most under-rated item in this table.** Verbatim: *"Automated
Landmarking through Pointcloud Alignment and Correspondence Analysis. ALPACA
provides fast landmark transfer from a 3D model and its associated landmark set
to target 3D model(s) through pointcloud alignment and deformable model
registration."* Publication Porto et al. 2021. This is **exactly our `REACQUIRE`
instruction**: you landmark once, and every subsequent session's landmarks are
*transferred*, not *re-detected*. Transfer has a completely different (and
better) error structure than independent re-detection, because the systematic
component of the landmarking error is shared between sessions and cancels in the
difference. **REPEATABILITY: no published test-retest number found on the repo
page** — the docs describe it as "fast and accurate" without figures. This is a
priority probe.

**MALPACA** (multi-template ALPACA) exists precisely because single-template
transfer has template-dependent bias — an admission that the method has a bias
term worth averaging out. `[inference from the module's existence]`

### 2.7 Metrology, GD&T and the GUM — the output *type*

**GUM / VIM.** `https://jcgm.bipm.org/vim/en/2.33.html` and
`https://www.iso.org/sites/JCGM/VIM/JCGM_200e_FILES/MAIN_JCGM_200e/02_e.html`,
JCGM 100:2008 PDF, accessed 2026-08-28.

- **Measurand** = "the quantity intended to be measured".
- **Measurement uncertainty** = "a parameter, associated with the result of a
  measurement, that characterizes the dispersion of the values that could
  reasonably be attributed to the measurand".
- **Definitional uncertainty** — verbatim paraphrase from VIM: owing to the
  inherently incomplete detail in the definition of a quantity, *there is not a
  single true quantity value but a set of true values consistent with the
  definition*. When definitional uncertainty is negligible relative to other
  components, the measurand may be treated as having an "essentially unique" true
  value.
- **Uncertainty budget** (VIM 2.33) = "a statement of a measurement uncertainty,
  of the components of that measurement uncertainty, and of their calculation and
  combination", and *should include*: the measurement model, estimates and
  uncertainties for each input quantity, **covariances**, the type of probability
  density function assumed, degrees of freedom, Type A/Type B classification, and
  the coverage factor.

**This is the correct output type of the compiler.** Not "a metric id and a
number" — a measurand definition plus an uncertainty budget. And
**definitional uncertainty is the concept our product is missing entirely**:
"eye bags" is a definition with enormous definitional uncertainty, and no amount
of imaging precision reduces it. The compiler's job is largely to *drive
definitional uncertainty down by adding conditions* (which eye, what gaze, what
time of day, what hydration state) until the residual is smaller than the
instrument's.

**GD&T datum reference frame.** `https://en.wikipedia.org/wiki/Datum_reference`,
accessed 2026-08-28. A datum is "some geometrically important part of an object,
such as a point, line, plane, hole, set of holes, or pair of surfaces". Datum
reference frames "are typically 3D" with primary/secondary/tertiary datums A/B/C.
The **3-2-1 principle**, verbatim: "datum A (the face) controls 3 degrees of
freedom, B (first edge) controls 2 degrees of freedom, and C (second edge)
controls 1 degree of freedom. 3+2+1 = 6, all 6 degrees of freedom are considered."

Transfer: **every longitudinal body measurement needs an explicit, declared,
degree-of-freedom-accounting datum**, and the datum must be built from features
that are *stable in the presence of the change being measured*. Measuring jawline
definition off a datum that includes the jawline is circular. GD&T has a
vocabulary for exactly this (datum feature vs toleranced feature) and we should
adopt the distinction verbatim: **`DATUM` takes a stable feature set; the
measurand is defined on a different, non-overlapping feature set.** This
constraint is checkable statically and would catch a large class of compiler
bugs.

Note the profile-tolerance-for-freeform-surfaces question was **not answered** by
the Wikipedia source; ASME Y14.5 / ISO 5459 are paywalled. `[UNVERIFIED-THIS-PASS]`

### 2.8 Mesh / point-cloud property libraries and geodesics

**trimesh** (`https://trimesh.org/trimesh.html`, accessed 2026-08-28; repo
`github.com/mikedh/trimesh`; licence not stated on the docs page — MIT per repo,
**UNVERIFIED-THIS-PASS**): `volume`, `area`, `area_faces`, `center_mass`,
`moment_inertia`, `principal_inertia_components`, `bounding_box_oriented`,
`bounding_sphere`, `bounding_cylinder`, `convex_hull`, `is_watertight`,
`euler_number`, curvature functions, `section()` / `slice_plane()`,
`nearest.on_surface`, `proximity.signed_distance`, geodesic/graph utilities.

**The heat method for geodesic distance** (Crane et al.,
`https://www.cs.cmu.edu/~kmcrane/Projects/HeatMethod/`, accessed 2026-08-28).
Three steps: brief heat diffusion; normalise and negate the temperature gradient
to get a unit vector field aligned with geodesics; recover the distance function
whose gradient matches that field. Key property: the sparse system is
**prefactored once** and subsequent source points cost only forward/backward
substitution — "an order of magnitude faster than state-of-the-art methods"
`[paper/author page]`. Converges to exact distance under refinement; is an
approximation, producing "smoothed approximations of distance suitable for
applications where greater regularity is desired". Implementations:
geometry-central (C++ + Python), libigl (header-only), CGAL, potpourri3d.

**Why geodesic vs euclidean is a real instruction and not a footnote.** Tape-measure
anthropometry is geodesic (the tape lies on the skin); every point-to-point
landmark distance from a mesh is euclidean; the two differ by an amount that
*varies with the body's curvature*, which varies with the very thing being
measured. A waist "circumference" measured euclidean-on-a-convex-hull and one
measured geodesic-on-the-surface are different measurands with different
longitudinal behaviour. `[inference, high confidence]` The prefactorisation
property makes geodesics cheap enough to be the default rather than the exotic
option — you factor once per registered body model and query per session.

---

## 3. NEW CATEGORIES THIS PASS SURFACED

These are absent from the brief's stated capability taxonomy *and* from the
axis's own seed list. Ordered by my estimate of leverage.

### 3.1 Radiomics feature standardisation (IBSI) and feature-stability literature
**Field:** quantitative medical imaging.
Covered in §2.4. The reason it is a *category* and not just a source: radiomics
spent a decade discovering that its features were **not reproducible**, and the
literature that resulted — feature stability under acquisition perturbation,
test-retest ICC of imaging features, harmonisation methods — is the only large
body of published work on exactly our problem shape ("an image-derived scalar
whose error term moves with acquisition conditions"). The RIDER test-retest
datasets and the practice of *screening features by ICC before use* are directly
importable. `[UNVERIFIED-THIS-PASS for the specific RIDER/ICC-screening claims —
search budget exhausted before I could pull primaries; the IBSI facts in §2.4 are
verified]`
**Leverage: transformative.** It gives us both a catalogue and a methodology for
culling it.

### 3.2 QIBA Profiles — the compiler's output artefact, already designed
**Field:** RSNA quantitative imaging.
`https://qibawiki.rsna.org/index.php/Profiles`, accessed 2026-08-28. A Profile is
a document with a fixed structure: Executive Summary; **Clinical Context and
Claims**; Profile Activities / **Actors** and **Requirements**; Assessment
Procedures; **Conformance**. An "Actor" is "any entity (device, software, person)
whose performance must meet certain specifications in order for the claim to be
met". The claim template, verbatim from the search-result summary: *"For a
[measurement] of X, a 95% confidence interval for the true [measurand] is
[X ± q%]"*, and the statistical metric behind the claim is the **repeatability
coefficient (RC)**. Profiles are staged: Public Comment → Consensus →
Technically Confirmed → Clinically Confirmed. Stage-3 profiles today include CT
Small Lung Nodule Volume, CT Tumor Volume Change, MR DWI (ADC), MR Elastography of
the Liver, PET/CT FDG SUV, US Shear Wave Speed.

**Why this is the find.** We have been treating the compiler's output as a *plan*.
QIBA says it should be a **claim plus the conformance conditions under which the
claim holds**, with the *user* (the person holding the phone) explicitly modelled
as an Actor with Requirements. That reframing solves a product problem we have not
solved: how to tell the user their capture was non-conforming without it feeling
like a scolding. It is a conformance failure of a declared Actor, and the app can
say which requirement was missed.
**Leverage: transformative.**

### 3.3 DICOM SR TID 1500 / 1410 / 1411 — longitudinal target identity, standardised
**Field:** medical imaging informatics.
`https://dicom.nema.org/medical/dicom/current/output/chtml/part16/chapter_A.html`,
accessed 2026-08-28. TID 1500 "Measurement Report"; TID 1410 "Planar ROI
Measurements and Qualitative Evaluations"; TID 1411 volumetric. Mandatory content
items include **Tracking Identifier** (Row 2, human-readable text "for tracking
findings across multiple reports over time") and **Tracking Unique Identifier**
(Row 3, a UID, machine-readable, same purpose); Finding Category; Finding Type;
measurement concept and units; **Measurement Method**; **Derivation**;
**Algorithm Identification**.

**This is the single most transferable schema in the report.** DICOM solved
"follow the same physical thing across sessions and keep the measurements
attributable to it" by minting a UID for the *target*, separate from the
measurement, separate from the image. Our `Scan.values: Partial<Record<MetricId,
number>>` has no target identity at all — it can only express "the waist metric of
this person", never "this specific patch of forearm, the one we anchored on
2026-03-04". **"Track this exact patch of my left forearm" is literally
unrepresentable in the current schema.** Also note `Algorithm Identification` is
mandatory: the model version is part of the measurement's identity, which means
**upgrading a segmentation model creates a new measurand, not a better one**, and
the series must be broken or bridged explicitly.
**Leverage: transformative.**

### 3.4 HL7 FHIR `Observation` + UCUM + LOINC + SNOMED body site — the record type
**Field:** health interoperability.
`https://www.hl7.org/fhir/observation.html` and `https://ucum.org/ucum` (spec
**v2.2, 2024-06-17**, "Copyright © 1998-2024, Regenstrief Institute, Inc. and the
UCUM Organization"), both accessed 2026-08-28.

FHIR `Observation` elements relevant to us: `code` (what was observed, LOINC-bound),
`subject`, `effectiveDateTime` ("physiologically relevant time" — note: *not* the
capture time), `valueQuantity` (value + unit + system + code, **UCUM required**),
**`bodySite`** (SNOMED CT coded), **`method`**, **`device`**, `referenceRange`
(with population qualifiers), `component` (multi-part observations),
**`derivedFrom`** and `hasMember` (provenance and grouping), `dataAbsentReason`,
`interpretation`.

UCUM grammar: 7-bit ASCII 33–126; `.` multiplication, `/` division (binary or
unary), integer exponents suffixed (`m3`), parentheses, and **`{}` annotations
that carry meaning for humans and none for the machine** (`kg.m/s2` = newton).
The annotation braces are exactly what we need for units like `mm{geodesic}` vs
`mm{euclidean}`, or `count{lesions}/cm2` — *unit-level* disambiguation of
measurand semantics, without inventing a private notation.

Our `Unit = 'cm' | 'percent' | 'count' | 'index' | 'ratio'` is not a unit system.
`'index'` and `'ratio'` are not units at all; they are admissions that the
measurand was never defined. UCUM would force that admission at compile time.
**Leverage: high.** Note SNOMED CT licensing is already flagged HOLD in the
compiler dossier (Affiliate licence with extra fees for browsers/web apps); UBERON
(CC-BY) remains the right substitute for `bodySite`, and UCUM's own licence terms
were **not reproduced in the page excerpt — verify before shipping**.

### 3.5 M3C2 and geomorphic change detection — per-point change with per-point detection limit
**Field:** geomorphology / terrestrial laser scanning.
Lague, Brodu & Leroux, arXiv:1302.1183, accessed 2026-08-28. Abstract verbatim
fragments: *"We introduce a new algorithm performing a direct comparison of point
clouds in 3D"*; *"Surface normals are first estimated in 3D at a scale consistent
with the local surface roughness"*; measurement of *"the mean change along the
normal direction… with an explicit calculation of a confidence interval"*; no
meshing or DEM required; handles "flat and vertical surfaces"; *"levels of
detection down to 6 mm can be routinely attained in situ over ranges of 50 m"*
when combined with mm-range local georeferencing.

**Geomorphic Change Detection** (`gcd.riverscapes.net`, accessed 2026-08-28) is
the raster sibling: a **DEM of Difference** is "the result of DEM differencing…
subtracting the elevations of an older DEM from the elevations of a newer DEM on a
cell by cell basis", and the propagated error is, verbatim,
`PropError = √((ErrorDEM New)^2 + (ErrorDEM Old)^2)`, cited to **Wheaton, Brasington,
Darby & Sear 2010, *ESPL* 35(2):136–156, doi:10.1002/esp.1886**. GCD notes that
"when using a minimum level of detection that is spatially uniform, the MinLoD is
effectively the propagated error so it is not calculated separately" — i.e. the
whole point of the framework is that it *isn't* spatially uniform. The t-score
thresholding and Bayesian spatial-coherence details were **not on the pages I
could reach; UNVERIFIED-THIS-PASS**.

**Why this is a category and not a technique.** This field's entire professional
practice is: two scans of the same surface, some of the difference is real change
and some is noise, decide which per-location, and never report a change map
without a detection-limit map. That is *our product*, with rocks instead of skin.
They also solved the pathologies we will hit: comparing surfaces without
correspondence, normals at the right scale, and change *along the local normal*
rather than along an arbitrary axis. **A signed change map with a co-registered
per-point LoD95 map is the correct 3D output of our system**, and it is nowhere in
the seed list. `[paper]`
**Leverage: transformative.**

### 3.6 Digital Image Correlation — full-field 2D change without any 3D
**Field:** experimental mechanics.
`https://en.wikipedia.org/wiki/Digital_image_correlation_and_tracking`, accessed
2026-08-28. Subsets tracked between images by maximising a correlation criterion;
sub-pixel registration by interpolation and non-linear optimisation; deformation
mapped by affine transforms carrying displacement gradients ∂u/∂x, ∂u/∂y, ∂v/∂x,
∂v/∂y for full-field strain. The **International Digital Image Correlation Society
(iDICs)**, founded 2015, publishes a *Good Practices Guide*. **I could not fetch
idics.org — the TLS certificate has expired** (2026-08-28), so the guide's
uncertainty-quantification protocol (static image pair test / noise floor) is
`[UNVERIFIED-THIS-PASS]`.

**Transfer.** DIC's canonical requirement is a high-contrast speckle pattern —
which we cannot paint on a user. **But skin has one.** Pores, freckles, fine
lines and hair follicles constitute a natural, dense, high-contrast, *personally
unique* speckle field. For "track this exact patch of my left forearm", DIC on the
natural skin texture would give a dense displacement field, a strain field, *and*
a measured noise floor from a same-session static pair — with no 3D, no depth, no
landmarks, and no model of what a forearm is. **This is the strongest composition
in the report (see §7.2).** The known failure mode is equally clear: skin texture
decorrelates over weeks as the pattern itself changes, so DIC's assumption of a
*persistent* pattern degrades with exactly the interval we care about. That
decorrelation rate is a measurable quantity and an excellent early probe.
**Leverage: high.**

### 3.7 Generalizability theory (G-study / D-study) — the right error budget
**Field:** psychometrics / educational measurement.
`https://en.wikipedia.org/wiki/Generalizability_theory`, accessed 2026-08-28.
G-theory replaces classical reliability's single error term with **variance
components per facet** (persons, raters, items, **time**, settings), an explicit
**universe of admissible observations**, a **G-study** that estimates the
components empirically, and a **D-study** that answers *"what if"* — e.g. how
reliability changes if you take 3 captures instead of 1. Verbatim: "researchers
can estimate what proportion of the total variance in the results is due to the
individual factors that often vary in assessment".

**Why this beats ICC for us.** ICC gives one number. Our error sources are
*named and different*: time-of-day, illuminant, pose, distance/focal length,
expression, hydration, device. A G-study over facets {day, session-within-day,
pose-replicate, illuminant} tells us which facet dominates — and the D-study then
answers the *product* question directly: **"how many captures, under what
constraint, to detect a 2 mm change?"** That is the number that decides the
capture UX. And it maps one-to-one onto the GUM uncertainty budget (§2.7), which
also demands per-component variance and covariance. Two fields, same object.
**Leverage: transformative.**

### 3.8 Biological variation and the Reference Change Value — clinical chemistry
**Field:** laboratory medicine.
Lab medicine has, for forty years, answered the exact question "this person's
value changed — is that real?" with the **Reference Change Value**, combining
analytical imprecision CV_a and **within-subject biological variation CV_i**, and
maintains the **EFLM Biological Variation Database** of per-analyte CV_i / CV_g
with quality-graded studies. It also formalises the **index of individuality**
(CV_i / CV_g), which decides whether a *population* reference range is even
meaningful for an individual — when individuality is high, population norms are
useless and only the person's own baseline matters.

**`biologicalvariation.eu` returned HTTP 403 on 2026-08-28 and the web-search
budget was exhausted, so the RCV formula, the database's licensing, and the
index-of-individuality thresholds are `[UNVERIFIED-THIS-PASS]`.** I am confident
the framework exists and is standard; I am not willing to write its formula as
fact here without the source. **This is the highest-priority follow-up fetch in
the report.**

**Why it is a category.** It is the only field that has industrialised the
distinction between *analytical* variation and *biological* variation in the
subject. Our whole product sits on that distinction: a waist that changes 1.5 cm
between morning and evening is not measurement error and not progress. Without a
CV_i estimate per measurand, every trend we show is uninterpretable.
**Leverage: transformative.**

### 3.9 COSMIN — a taxonomy of measurement *properties* (not measurements)
**Field:** clinical outcome measurement / health research methodology.
`https://www.cosmin.nl/tools/cosmin-taxonomy-measurement-properties/`, accessed
2026-08-28. Three domains, verbatim definitions from the page:
**Reliability** — "the degree to which the measurement is free from measurement
error" (containing internal consistency, reliability, measurement error);
**Validity** — "the degree to which an outcome measure measures the construct it
purports to measure" (content validity incl. face validity; construct validity
incl. structural validity, hypotheses testing, cross-cultural validity; criterion
validity); **Responsiveness** — "the ability of an outcome measure to detect change
over time in the construct to be measured". Each property "requires its own type
of study to assess it". The full verbatim definition table is in a downloadable
PDF that the page does not inline.

**Transfer.** This gives us a *checklist schema for a metric's dossier*. Every
measurand in our catalogue should carry a COSMIN-shaped status block, most of
which will honestly read "not assessed". That is far more useful than a
confidence score, because it says *which* study is missing. And **responsiveness**
is the property our product actually sells and the one nobody in the CV literature
reports.
**Leverage: high.**

### 3.10 PlantCV — a shipped question→trait compiler outside biomedicine
**Field:** plant phenotyping.
`https://docs.plantcv.org/en/stable/analysis_approach/`, accessed 2026-08-28.
Two-stage architecture, verbatim: object segmentation then object analysis.
Analysis functions: `analyze.size`, `analyze.bound_horizontal`,
`analyze.bound_vertical`, `analyze.color`, `analyze.grayscale`, `analyze.thermal`,
`analyze.yii`, `analyze.spectral_reflectance`, `analyze.spectral_index`, plus
morphological stem height / leaf length / leaf angle. Workflows are developed in
notebooks then parallelised across image sets. Per-function trait lists, the
`Outputs`/observations JSON schema, and the licence were **not on the page I
fetched — UNVERIFIED-THIS-PASS**.

**Why it earns a place next to CellProfiler.** It is an *independent*
reinvention of the same architecture for a different organism, which strengthens
the structural claim. `analyze.bound_horizontal` is notable: it measures relative
to a **declared reference line** — a datum instruction hiding inside a measurement
function, and evidence that datum declaration keeps re-emerging as a primitive.
**Leverage: moderate.**

### 3.11 "Elements of Morphology" — controlled terminology for human morphology
**Field:** clinical dysmorphology / medical genetics.
`https://elementsofmorphology.nih.gov`, accessed 2026-08-28. An international
consensus project to "standardize these terms and reach consensus regarding their
definitions", published as six peer-reviewed articles in 2009 covering the
craniofacies, periorbital region, ears, nose and philtrum, lips/mouth/oral region,
and hands and feet. I could not retrieve an individual term entry
(`UNVERIFIED-THIS-PASS` for the per-entry structure and for whether entries
distinguish objectively-measured from subjectively-assessed features).

**Why it matters.** This is a ready-made, expert-consensus **address space for
human surface morphology** — the exact vocabulary layer between "eye bags" and a
metric. It is human-anatomy-specific in a way UBERON (which is species-general and
organ-centric) is not. If entries do carry landmark-based measurement rules, it is
a direct seed for the measurand catalogue. If they carry the objective/subjective
distinction, it is a direct seed for **which user questions are answerable at
all**.
**Leverage: high (contingent on verification).**

### 3.12 Psychophysics — the just-noticeable difference as a reporting threshold
**Field:** experimental psychology.
`https://en.wikipedia.org/wiki/Just-noticeable_difference`, accessed 2026-08-28.
JND = "the amount something must be changed in order for a difference to be
noticeable, detectable at least half the time". Weber's law: **ΔI/I = k**, the
Weber fraction constant across intensity. "A statistical, rather than an exact
quantity"; conventional threshold is detection on 50% of trials, sometimes 75%.
Holds for brightness and sound intensity; **does not hold for light wavelength**.

**Transfer, and it is a product decision not a technical one.** There are *two*
thresholds, and conflating them is a product failure mode: the **statistical**
detection limit (can the instrument see it) and the **perceptual** JND (would the
user or anyone else see it). A system that reliably detects a 0.4 mm reduction in
under-eye shadow and reports it as improvement is technically correct and
experientially a lie. `SIGNIFICANT` and `PERCEPTIBLE` must be separate
instructions with separate thresholds, and the headline answer should be gated on
the *perceptual* one with the statistical one available underneath.
**Leverage: high.**

### 3.13 Geodetic deformation analysis — datum defect and congruence testing
**Field:** surveying / geodesy.
`https://en.wikipedia.org/wiki/Deformation_monitoring`, accessed 2026-08-28: the
article is introductory and **does not** cover reference-vs-object points,
congruence tests, free network adjustment, S-transformation or datum defect. It
says only that analysis involves determining "if a measured displacement is
significant enough to warrant a response" via "statistical significance" and
"specified limits". `[UNVERIFIED-THIS-PASS for everything beyond that]`

I am keeping the entry despite the thin evidence because the *problem statement*
is uniquely ours: geodesy is the field that formalised **"the reference frame
itself may have moved"**, which is precisely the body-measurement problem (you
align to landmarks that are themselves part of the changing body). Whatever the
congruence-test machinery turns out to be, the question "which of my datum
features are still congruent with their previous configuration?" is the right
question and I have not seen it asked anywhere else.
**Leverage: speculative — verify before investing.**

### 3.14 Industrial inspection software as an instruction-set exemplar
**Field:** coordinate metrology.
Not fetched this pass (`UNVERIFIED-THIS-PASS`, budget). Recorded because the
inspection primitives exposed by GOM Inspect / PolyWorks / Zeiss Calypso —
surface comparison to nominal, section/cross-section plane construction,
constructed geometry (best-fit plane/cylinder/circle from selected surface),
RPS/local best-fit alignment vs datum alignment, GD&T evaluation, trend/deviation
labelling — form an already-productised instruction set for "compare this scanned
surface to a reference, on a declared datum, with tolerances". Their **UI verbs**
are a better guide to a *usable* algebra than any paper, because they survived
contact with machinists. Priority follow-up.
**Leverage: moderate.**

### 3.15 Compositional data analysis and allometry — ratios done correctly
**Field:** statistics / evolutionary biology.
Not fetched this pass (`UNVERIFIED-THIS-PASS`). Recorded because the seed list
contains `ratio` as a bare primitive and that is a trap: ratios of body dimensions
are **compositional** (constrained, non-Euclidean), their variances are not
additive, and correlations between ratios sharing a denominator are spurious.
Aitchison geometry (log-ratio transforms) is the standard fix. Separately,
**allometry** — the observation that body proportions scale as power laws with
size, not linearly — means "normalise by height" is usually the *wrong*
normalisation and a fitted allometric exponent is the right one. Our
`calfWaistIndex` and `shoulderWaistIndex` metrics are exposed to both problems.
**Leverage: moderate.**

---

## 4. Does the thesis hold? The evidence, for and against

**For.**
- Independent convergence. Bioimage analysis (1997→), radiomics (2014→) and
  geometric morphometrics (1980s→) built closed measurement vocabularies of
  comparable size and *substantially overlapping content* without coordination.
  Compare CellProfiler `MeasureObjectSizeShape` to IBSI morphology to
  `regionprops`: volume/area, surface/perimeter, sphericity/compactness/form
  factor, major-minor-least axis, elongation/flatness/eccentricity, convex-hull
  density/solidity, Feret/maximum diameter, moments. Three fields, one list.
- High collapse ratios. 44 `regionprops` properties → ~11 generators. 169 IBSI
  features → 11 families, and PyRadiomics *deletes* several as mathematically
  identical. Apparent breadth is mostly parameterisation.
- Texture, which looks like the most bespoke area, is the most systematised:
  GLCM/GLRLM/GLSZM/GLDZM/NGTDM/NGLDM is **one operation with a family parameter
  and a quantisation parameter**.

**Against.**
- **The addressing step never generalised.** In every shipped system the
  identification modules are per-assay and human-tuned. This is the strongest
  evidence against the product thesis and it is empirical, not theoretical.
- **Reproducibility of "trivial" definitions is not free.** scikit-image ships
  `perimeter` *and* `perimeter_crofton` because they disagree. IBSI needed a
  decade and 169 reference values. PyRadiomics documents its own IBSI deviations
  (uncorrected kurtosis, extra features). Our compiler must pin *definitions*, not
  just names.
- **The seeds are missing the longitudinal half.** Of my 43 instructions, only 14
  are measurement verbs. `locate/segment/track/align/distance/width/angle/area/
  surface area/volume/curvature/ratio/symmetry/colour/texture/density/count/
  compare-to-baseline/aggregate` contains **no** instruction for: minting a target
  identity, re-acquiring it, declaring a datum with degree-of-freedom accounting,
  establishing scale with provenance, gating on capture quality, attaching
  uncertainty, computing a detection limit, checking protocol conformance,
  distinguishing "no change" from "insufficient data", or freezing a plan so it
  replays instead of recompiling. **Every one of those is load-bearing for
  longitudinal sensitivity and none of them is a measurement.**

**Verdict: the algebra is real and small, but the brief has drawn its boundary in
the wrong place.** A useful instruction set is not "the set of things you can
measure"; it is "the set of things you must declare before a measurement means
anything, plus the small set of things you can then measure, plus the set of
things you must attach afterwards".

---

## 5. THE INSTRUCTION SET

### 5.1 Types

```
Unit          = UCUM expression, with {annotation} permitted for measurand
                semantics. e.g. mm, mm{geodesic}, cd/m2, 1{ratio}, {count}/cm2.
                No bare 'index'. No bare 'ratio' without a declared denominator.

Provenance    = { pipelineVersion, modelIds[], paramHash, protocolId,
                  captureSessionId, deviceProfile, softwareVersion }
                -- DICOM SR 'Algorithm Identification' analogue. Part of identity.

Scalar        = { value: number, unit: Unit, u: Uncertainty, prov: Provenance }
                -- the ONLY type that may cross the boundary into storage or UI.

Uncertainty   = { uStd: number, dof: number|Inf, k: number,
                  budget: Component[], typeA: number, typeB: number }
Component     = { source: FacetName, u: number, distribution, sensitivity }
                -- GUM/VIM 2.33 uncertainty budget; FacetName from the G-theory
                   facet set {day, session, pose, illuminant, device, operator,
                   algorithm, definitional}.

Measurand     = { id: Code4,            // IBSI-style stable 4-char key
                  quantity: QuantityKind,
                  target: TargetRef,
                  datum: DatumSpec,
                  scale: ScaleSpec,
                  conditions: Condition[],   // time-of-day, gaze, expression,
                                             // hydration, garment, posture
                  unit: Unit,
                  definitionalU: number }    // VIM: irreducible ambiguity of the
                                             // definition itself
                -- the compiler's real output. NOT a metric id.

Protocol      = { measurand: Measurand, captureSpec: CaptureSpec,
                  actors: ActorRequirement[],   // QIBA Actors
                  claim: Claim, frozenAt, version }
Claim         = { form: "for a measurement of X, a 95% CI for the true measurand
                        is X ± q", q: number, evidence: EvidenceGrade }

Target        = { uid: UUID,            // DICOM Tracking Unique Identifier
                  label: string,        // Tracking Identifier
                  anchor: AnchorSpec,   // how to find it again
                  bodySite: UberonRef,
                  mintedAt, mintedFrom: FrameRef }

Frame         = { image: Raster, ctx: CaptureContext }
CaptureContext= { t, deviceProfile, intrinsics?, illuminantEstimate,
                  poseEstimate, qualityScalars }
Region        = 2D mask | ROI, in the coordinate system of a Frame
Surface       = mesh | oriented point cloud
PointSet      = ordered landmarks with correspondence ids + semilandmark flags
Curve         = open|closed parameterised curve (arc-length or SRVF domain)
Datum         = { origin, basis, dofAccounting: [3,2,1], builtFrom: FeatureRef[] }
ScaleSpec     = { pxPerMm, source: 'iris'|'fiducial'|'depth'|'stereo'|'known-length',
                  u: Uncertainty }
Field         = per-pixel / per-vertex scalar or vector map (+ optional per-element u)
Series        = Scalar[] indexed by time, keyed by (Target.uid, Measurand.id)
Verdict       = 'improving' | 'worsening' | 'no detectable change'
              | 'insufficient data' | 'non-conforming capture'
```

Two type-level rules that do most of the work:

- **R1. `Scalar` cannot be constructed without an `Uncertainty` and a
  `Provenance`.** No naked numbers, anywhere, ever. This is enforceable in
  TypeScript today and would be the single highest-value refactor of
  `src/domain/types.ts`.
- **R2. `Datum.builtFrom` and `Measurand.target` must be disjoint.** The GD&T
  datum-feature / toleranced-feature separation, as a static check. Catches
  circular measurements (measuring jaw definition off a jaw-derived datum) at
  compile time.

### 5.2 The kernel — 7 operations

If forced to seven, these are the ones from which the rest are derivable:

```
DECLARE   : Question           -> Measurand ⊕ Clarification
ANCHOR    : Region × Frame     -> Target                    (mint identity)
REACQUIRE : Target × Frame     -> Region ⊕ Failure          (find it again)
CANONICAL : X × DatumSpec × ScaleSpec × AppearanceModel -> X'
MEASURE   : X' × MeasureKind   -> Scalar                    (closed kind set)
QUALIFY   : Scalar × Protocol × History -> Scalar-with-budget ⊕ Rejected
COMPARE   : Series × Baseline  -> Verdict × Effect × DetectionLimit
```

Everything else is a parameterisation, a composition, or a convenience. Note that
**two of the seven are identity operations and two are uncertainty operations** —
only one is a measurement.

### 5.3 The concrete ISA — 43 instructions in 6 groups

Notation: `NAME(args) -> ret`. `⊕` = sum type (may fail with a typed reason).

**Group 0 — DECLARE (3).** *Turn a question into a measurand and freeze it.*

| # | Instruction | Signature | Prior art |
|---|---|---|---|
| 0.1 | `DEFINE_MEASURAND` | `Question × Catalogue -> Measurand ⊕ Clarification[]` | GUM measurand; QIBA claim |
| 0.2 | `BIND_PROTOCOL` | `Measurand × DeviceProfile -> Protocol` | QIBA Actors/Requirements |
| 0.3 | `FREEZE` | `Protocol -> ProtocolVersion` | DICOM Algorithm Identification |

`FREEZE` is the most important instruction in the set and appears in no seed
list. **A plan must be compiled once and replayed thereafter, never recompiled.**
A compiler that re-reads the question each session produces a time series whose
variance includes compiler variance. Consequence: the question is an input to
`DEFINE_MEASURAND` exactly once; every subsequent session executes a
`ProtocolVersion`. Changing the plan mints a **new** series, linked to the old by
a declared bridge, never silently continuing it.

**Group 1 — ADDRESS (8).** *Establish and re-establish what is being measured.*

| # | Instruction | Signature | Prior art |
|---|---|---|---|
| 1.1 | `LOCATE` | `Frame × (Phrase\|Prior) -> Region ⊕ PointSet ⊕ NotFound` | CellProfiler `Identify*` |
| 1.2 | `SEGMENT` | `Frame × Seed × Params -> Region` | `IdentifyPrimary/Secondary` |
| 1.3 | `LANDMARK` | `Frame\|Surface × Scheme -> PointSet` | morphometrics; MediaPipe |
| 1.4 | `SEMILANDMARK` | `Curve\|Surface × Anchors × SlideCriterion -> PointSet` | geomorph `gpagen curves=`; bending-energy vs Procrustes-distance sliding |
| 1.5 | `RELATE` | `Region[] × Region -> Parented[]` | CellProfiler `RelateObjects` |
| 1.6 | `PARTITION` | `Region × ZoneScheme -> Region[]` | face thirds; `IdentifyObjectsInGrid` |
| 1.7 | `ANCHOR` | `Region × Frame × Datum -> Target` | **DICOM Tracking UID** |
| 1.8 | `REACQUIRE` | `Target × Frame -> Region ⊕ Lost` | **ALPACA landmark transfer**; `TrackObjects` |

`ANCHOR`/`REACQUIRE` is the split the seed word `track` hides. `LOCATE` answers
"where is a forearm patch"; `REACQUIRE` answers "where is *the* patch, the one
from March". Only the second supports "track this exact patch of my left forearm",
and only the second has an error term that partially cancels across sessions
(because the same template is transferred each time). `Lost` is a first-class
outcome: refusing to measure beats measuring the wrong patch.

**Group 2 — CANONICALISE (6).** *Remove everything that is not the body.*

| # | Instruction | Signature | Prior art |
|---|---|---|---|
| 2.1 | `DATUM` | `FeatureRef[] × DofSpec -> Datum` | GD&T 3-2-1; Frankfort horizontal |
| 2.2 | `ALIGN` | `X × Datum × Transform{rigid\|similarity\|Procrustes\|ICP\|deformable} -> X'` | GPA; ICP; `Align` |
| 2.3 | `SCALE_FROM` | `ScaleSource -> ScaleSpec` | `regionprops(spacing=)`; photogrammetric scale bar |
| 2.4 | `NORMALISE_APPEARANCE` | `Frame × Model -> Frame'` | `CorrectIlluminationCalculate/Apply`; colour constancy |
| 2.5 | `REPARAMETERISE` | `Curve × {arclength\|SRVF} -> Curve'` | fdasrvf amplitude/phase separation |
| 2.6 | `SECTION` | `Surface × PlaneSpec -> Curve` | trimesh `section`/`slice_plane`; CMM cross-sections |

`SECTION` is absent from the seeds and is how circumferences are actually
defined. "Waist circumference" is *a plane specification plus a curve length* —
and the plane specification (which landmarks, which normal, iliac crest vs
narrowest vs umbilicus) carries far more longitudinal variance than the length
measurement does. Making the plane an explicit, frozen argument is most of the
repeatability win.

`ALIGN` must accept a **stable-subset** argument (see the Pinocchio effect,
§2.5). Default "align on everything" is a defect.

**Group 3 — MEASURE (14).** *The closed set. Every one is parameterised, not
enumerated.*

| # | Instruction | Kinds | Prior art |
|---|---|---|---|
| 3.1 | `EXTENT` | `euclidean \| geodesic \| feret_max \| feret_min \| caliper(dir) \| arclength \| axis(major\|minor\|least) \| inscribed_radius` | ImageJ Feret; MorphoLibJ geodesic diameter + inscribed sphere; heat method |
| 3.2 | `AREA` | `pixel \| filled \| convex \| bbox \| surface \| projected` | regionprops; IBSI |
| 3.3 | `VOLUME` | `mesh \| voxel \| convex \| bbox \| ellipsoid` | IBSI `RNU0`/`YEKZ` |
| 3.4 | `ANGLE` | `three_point \| to_datum \| dihedral \| joint_coordinate_system` | ISB JCS convention `[UNVERIFIED-THIS-PASS]`; `orientation` |
| 3.5 | `CURVATURE` | `mean \| gaussian \| principal \| profile \| tortuosity` | trimesh; MorphoLibJ |
| 3.6 | `MOMENT` | `centroid \| inertia_tensor \| eigvals \| hu \| zernike(order) \| spharm(order) \| efd(harmonics)` | regionprops; CellProfiler Zernike; SPHARM; elliptic Fourier |
| 3.7 | `DISTRIBUTION` | `mean \| median \| pctile(p) \| iqr \| sd \| mad \| skew \| kurtosis \| entropy \| uniformity \| energy` over **any** `Field` | IBSI intensity-statistical + histogram families |
| 3.8 | `COOCCURRENCE` | `glcm \| glrlm \| glszm \| gldzm \| ngtdm \| ngldm \| lbp` × feature × scale × direction × quantisation | IBSI; CellProfiler `MeasureTexture` |
| 3.9 | `COLOUR` | `lab \| ita \| erythema \| melanin \| deltaE00 \| chroma \| hue_angle` | CIELAB/CIEDE2000; ITA° `[UNVERIFIED-THIS-PASS]` |
| 3.10 | `COUNT` | `Region[] × Predicate -> Scalar` | `FilterObjects` + count |
| 3.11 | `TOPOLOGY` | `euler \| skeleton_length \| branches \| endpoints \| trunks` | `MeasureObjectSkeleton`; MorphoLibJ |
| 3.12 | `SPATIAL_AUTOCORR` | `morans_i \| gearys_c \| radial_cv \| frac_at_d` | IBSI `N365`/`NPT7`; `MeasureObjectIntensityDistribution` |
| 3.13 | `SYMMETRY` | `procrustes_object \| procrustes_matching \| plane_reflection_rms \| paired_difference` | geomorph `bilat.symmetry` |
| 3.14 | `FIELD` | `signed_distance \| m3c2 \| dic_displacement \| strain \| dod` between two geometries/frames `-> Field × Field_u` | **M3C2**; GCD DoD; DIC |

`3.14 FIELD` is the instruction the seed list most conspicuously lacks. It is
*comparison as a measurement*: it does not reduce two surfaces to two scalars and
subtract, it produces a **dense change map with a co-registered per-element
uncertainty map**. Everything about longitudinal 3D — and, via DIC, longitudinal
2D patches — routes through it. `EXTENT/AREA/VOLUME` on the difference are then
*reductions of a Field*, not independent operations.

`3.7 DISTRIBUTION` over "any Field" is the deliberate generalisation that kills
a large family of would-be bespoke metrics: redness statistics, curvature
statistics, displacement statistics and thickness statistics are one operation.

**Group 4 — QUALIFY (7).** *Attach the truth about how well we know it.*

| # | Instruction | Signature | Prior art |
|---|---|---|---|
| 4.1 | `QUALITY` | `Frame -> Scalar[]` (focus score, power-log-log slope, saturation, exposure, pose deviation) | `MeasureImageQuality` |
| 4.2 | `ADMIT` | `Frame × Protocol -> Frame ⊕ NonConforming(reason)` | QIBA conformance |
| 4.3 | `REPLICATE` | `CaptureSpec × n -> Frame[]` | G-theory D-study; DIC static-pair noise floor |
| 4.4 | `BUDGET` | `Measurand × Replicates × History -> Uncertainty` | GUM 2.33; G-study variance components |
| 4.5 | `ATTACH_U` | `RawValue × Uncertainty × Provenance -> Scalar` | GUM; R1 above |
| 4.6 | `DETECTION_LIMIT` | `Measurand × Uncertainty -> Scalar` (RC / MDC / minLoD / LoD95) | QIBA RC; GCD minLoD; M3C2 LoD |
| 4.7 | `PROPAGATE` | `Scalar[] × Model -> Scalar` (derived quantities, **with covariance**) | GUM law of propagation |

`4.6 DETECTION_LIMIT` must be computable **before** the second capture exists, so
the app can tell the user *"at your current capture consistency, this question
needs about 6 weeks before an answer is possible"* — which is both honest and the
best retention mechanic available.

`4.7 PROPAGATE` with covariance is why `Unit='ratio'` is dangerous today: the
prototype's `calfWaistIndex` divides two correlated measurements and the naive
error propagation over-states precision unless the covariance term is carried.

**Group 5 — COMPARE (5).** *Turn a series into an answer.*

| # | Instruction | Signature | Prior art |
|---|---|---|---|
| 5.1 | `SERIES` | `Target × Measurand -> Series` | DICOM Tracking UID keying |
| 5.2 | `DELTA` | `Series × Baseline × Window -> Scalar` | RECIST-style baseline rules |
| 5.3 | `TREND` | `Series × Model{theil-sen \| state-space \| mixed} -> Slope × Uncertainty` | robust regression; errors-in-variables attenuation |
| 5.4 | `DECIDE` | `Delta × DetectionLimit -> Verdict` (5-valued, incl. `insufficient data`) | QIBA claim; GCD thresholding |
| 5.5 | `REFERENCE` | `Scalar × (Population \| SelfBaseline) -> ZScore \| Centile` | growth-chart centiles; index of individuality |

Plus one presentation-layer instruction that belongs in the ISA because it changes
the answer:

| 5.6 | `PERCEPTIBLE` | `Delta × JND -> bool` | Weber fraction / JND (§3.12) |

That makes **43** (0.1–0.3, 1.1–1.8, 2.1–2.6, 3.1–3.14, 4.1–4.7, 5.1–5.6).

### 5.4 The typed-absence contract

Borrowed from ImageJ's NaN/Infinity convention and generalised. Every instruction
that can fail returns a *reason*, and reasons propagate:

```
NotFound | Lost | NonConforming(requirement) | BelowDetectionLimit
| InsufficientData(nNeeded) | ScaleUnknown | DatumDegenerate
| DefinitionAmbiguous(missingCondition[]) | AlgorithmChanged(bridgeRequired)
```

`DefinitionAmbiguous` is the compiler's clarification channel, and it is
*typed by which condition is missing* — laterality, gaze, time-of-day — so the app
asks one specific question rather than a generic "can you be more specific?".

---

## 6. Compiling ~35 user questions

Legend: **✓** compiles; **◐** compiles with a named, load-bearing caveat; **✗**
does not compile — real gap. Programs are abbreviated; `CANON` = `NORMALISE_APPEARANCE ∘ ALIGN ∘ SCALE_FROM`.

| # | Question | Program | |
|---|---|---|---|
| 1 | Are my eye bags improving? | `DEFINE(measurand: infraorbital shadow area+depth, conditions{gaze,time-of-day,hydration}) → LANDMARK(face) → DATUM(interocular+nasion, stable-subset) → PARTITION(infraorbital) → CANON → FIELD(dic\|shading) → DISTRIBUTION(mean) + AREA(pixel) → BUDGET → DETECTION_LIMIT → DECIDE → PERCEPTIBLE` | ◐ definitional uncertainty is the dominant term; "eye bags" needs ≥3 conditions pinned |
| 2 | Track this exact patch of my left forearm. | `ANCHOR(user ROI) → [each session] REACQUIRE → CANON → FIELD(dic_displacement + colour ΔE00) → DISTRIBUTION → DECIDE` | ✓ **the cleanest compile in the set** — no anatomy model needed at all |
| 3 | Is my rib flare improving? | `LANDMARK(torso) → DATUM(sternum+ASIS) → SECTION(transverse at xiphoid) → CURVATURE(profile) or ANGLE(three_point, infrasternal) → SERIES → DECIDE` | ◐ needs consistent breath phase as a `condition`; otherwise CV_i swamps it |
| 4 | Are my knuckles more swollen than last month? | `LANDMARK(hand) → DATUM(3rd metacarpal axis) → SECTION(per-MCP) → EXTENT(arclength) → **SYMMETRY(paired_difference vs contralateral)** → DECIDE` | ✓ contralateral pairing removes most session variance |
| 5 | Are my calves getting bigger? | `LANDMARK(leg) → DATUM(malleolus+tibial plateau) → SECTION(max girth plane, frozen) → EXTENT(arclength, geodesic) → BUDGET → DECIDE` | ✓ existing `calfLeft/calfRight` |
| 6 | Is my waist smaller than in January? | `SECTION(waist plane, frozen definition) → EXTENT(arclength) → DELTA(baseline=Jan) → DETECTION_LIMIT → DECIDE` | ◐ diurnal + postprandial CV_i is large and unquantified for us |
| 7 | Is my acne clearing up? | `PARTITION(face zones) → LOCATE(lesions) → RELATE(lesion→zone) → COUNT(predicate: area>t) + AREA(sum) + COLOUR(erythema) → DECIDE` | ✓ maps to `lesionCount` |
| 8 | Are my dark spots fading? | `ANCHOR(each spot) → REACQUIRE → CANON(illuminant) → COLOUR(deltaE00 vs adjacent skin) → AREA → DECIDE` | ◐ requires within-frame adjacent-skin reference; absolute L* is not usable |
| 9 | Is my hairline receding? | `LANDMARK(face) → DATUM(glabella+canthi) → LOCATE(hairline curve) → REPARAMETERISE(arclength) → EXTENT(trichion–glabella) + AREA(forehead) → DECIDE` | ◐ hairstyle is an uncontrolled condition; must be pinned |
| 10 | Is my hair thinning on the crown? | `ANCHOR(crown patch) → REACQUIRE → COOCCURRENCE(lbp) + DISTRIBUTION(scalp-visible fraction) → DECIDE` | ◐ parting position dominates; needs a physical parting protocol |
| 11 | Is my posture getting better? | `LANDMARK(sagittal) → DATUM(vertical plumb, gravity from IMU) → ANGLE(to_datum: craniovertebral) → DECIDE` | ◐ posture is voluntarily modifiable; measurement reactivity is a validity threat, not a precision one |
| 12 | Is my shoulder-to-waist ratio improving? | `EXTENT(shoulder) , EXTENT(waist) → PROPAGATE(ratio, **with covariance**) → DECIDE` | ◐ compositional; see §3.15 |
| 13 | Is this mole changing? | `ANCHOR(mole) → REACQUIRE → AREA + MOMENT(efd) + COLOUR(distribution) + EXTENT(feret_max) → DECIDE` | ✓ but see §8.5 (regulatory) |
| 14 | Are my under-eye circles darker in the morning? | `DEFINE(conditions{time-of-day ∈ {am,pm}}) → paired capture → COLOUR(ita, ΔE00 vs cheek) → SYMMETRY? no → paired DELTA within day` | ✓ **a within-day paired design; the strongest statistical design available to us** |
| 15 | Is my jawline more defined? | `LANDMARK(face) → DATUM(**excluding jaw**, R2 check) → SECTION(sagittal+oblique) → CURVATURE(profile at gonion) → DECIDE` | ◐ R2 makes this compile only with a non-jaw datum; naive implementations are circular |
| 16 | Is my face less puffy than last week? | `LANDMARK → CANON → FIELD(m3c2 vs baseline surface) → DISTRIBUTION(mean signed) over malar region → DECIDE` | ◐ needs 3D or shading-based surface; monocular ambiguity is the risk |
| 17 | Am I less bloated in the evening than the morning? | `same-day paired: SECTION(abdominal) → AREA(projected) + EXTENT → paired DELTA` | ✓ paired-within-day again |
| 18 | Is my scar flattening? | `ANCHOR(scar) → REACQUIRE → FIELD(m3c2\|shape-from-shading) → DISTRIBUTION(max height) + COLOUR(erythema) → DECIDE` | ◐ height needs 3D; colour alone compiles |
| 19 | Is my nose crooked? | `LANDMARK(face) → DATUM(midsagittal from stable landmarks) → SYMMETRY(procrustes_object) → REFERENCE(population)` | ✓ single-timepoint; note this is a *cross-sectional* question and needs `REFERENCE`, not `COMPARE` |
| 20 | Are my feet flatter than they used to be? | `LANDMARK(foot) → DATUM(support plane) → SECTION(medial arch) → EXTENT(navicular height) or AREA(footprint contact) → DECIDE` | ◐ loading state is a condition (weight-bearing vs not) and dominates |
| 21 | Is my psoriasis patch shrinking? | `ANCHOR(plaque) → REACQUIRE → AREA + COLOUR(erythema) + COOCCURRENCE(scale texture) → DECIDE` | ✓ (§8.5 regulatory) |
| 22 | Has my tan faded? | `COLOUR(ita) on a fixed anchored patch, **with an in-frame colour reference**` | ◐→✗ without a physical colour reference this does not compile; illuminant metamerism is unbounded |
| 23 | Are my lips thinner than 5 years ago? | — | ✗ **no baseline in protocol.** Old photos have unknown scale, datum, illuminant, lens. `InsufficientData` |
| 24 | Are my nails growing faster now? | `ANCHOR(cuticle-to-a-mark) → REACQUIRE → EXTENT → TREND(slope) → compare slopes` | ◐ needs a physical fiducial on the nail; the measurand is a *rate*, so `TREND` output becomes the `SERIES` input — the ISA supports this by composition |
| 25 | Is my left calf bigger than my right? | `SECTION(both, mirrored plane spec) → EXTENT → SYMMETRY(paired_difference)` | ✓ within-frame, near-zero session variance |
| 26 | Is my skin texture smoother? | `ANCHOR(patch) → CANON(illuminant + **incident angle**) → COOCCURRENCE(glcm contrast, lbp) → DECIDE` | ◐ texture features are notoriously illumination-*direction* dependent; needs a lighting-direction condition, not just white balance |
| 27 | Is my double chin reducing? | `LANDMARK → DATUM(Frankfort horizontal) → SECTION(midsagittal) → ANGLE(cervicomental) + AREA(submental profile) → DECIDE` | ◐ head pitch is the dominant confound; Frankfort datum is mandatory not optional |
| 28 | Am I gaining muscle or just fat? | — | ✗ **internal composition. Surface-only system.** Requires BIA/DXA/US. Best honest compile: report girth + a *disclaimed* girth-change-with-stable-waist heuristic, flagged as not a composition measure |
| 29 | Is my knee swelling going down? | `SECTION(knee, patella-referenced) → EXTENT(arclength) → SYMMETRY(paired vs contralateral) → DECIDE` | ✓ contralateral control |
| 30 | Are my teeth getting whiter? | `ANCHOR(central incisor) → REACQUIRE → COLOUR(lab, **with shade reference in frame**)` | ◐→✗ same illuminant problem as #22, worse because enamel is translucent and specular |
| 31 | Is my forehead vein more visible? | `ANCHOR(region) → CANON → COOCCURRENCE + DISTRIBUTION(local contrast) → DECIDE` | ◐ vasodilation is state-dependent (temperature, exertion) — a condition, and a large one |
| 32 | Do I look more tired than usual? | `AGGREGATE(infraorbital shadow, lid aperture, periorbital colour, skin uniformity)` | ◐→✗ the *measurand is a percept*. The ISA can compute a composite, but COSMIN content/construct validity is entirely unestablished. Compiles syntactically, not semantically |
| 33 | Is my finger circumference bigger in hot weather? | `DEFINE(conditions{ambient temp}) → SECTION → EXTENT → REFERENCE(self, stratified by covariate)` | ✓ good example of a covariate-conditioned measurand |
| 34 | Is my scoliosis curve worse? | — | ✗ **Cobb angle is radiographic.** Surface topography (ISIS/Formetric-class) correlates but is a different measurand; claiming otherwise is a regulatory and clinical error |
| 35 | Is my bruise healing? | `ANCHOR → REACQUIRE → COLOUR(hue trajectory) + AREA → TREND` | ✓ colour *trajectory* (red→purple→green→yellow) is a known ordered path; hue angle over time is a good measurand |

**Compile statistics: 12 ✓, 17 ◐, 6 ✗ (incl. 3 that degrade from ◐).**

### 6.1 What the failures have in common

Four clusters, and they are not random:

1. **Internal structure** (#28 body composition, #34 Cobb angle). The system
   measures surfaces. No instruction set fixes this; it is a sensing boundary.
   The correct product behaviour is a hard refusal with an explanation, not a
   proxy.
2. **Absolute colour without a physical reference** (#22 tan, #30 teeth, and
   partially #8). The illuminant is an unbounded nuisance parameter. **The fix is
   not an algorithm, it is an object**: a cheap printed colour reference, or —
   better, zero friction — using the *subject's own* stable tissue as the
   reference (sclera, inner upper arm, adjacent unaffected skin) and measuring
   ΔE00 to it rather than absolute L\*a\*b\*.
3. **No baseline within the protocol** (#23). Retrospective questions about
   pre-enrolment photos cannot be answered because none of `Datum`, `ScaleSpec`,
   `CaptureContext` exist for them. This should return `InsufficientData` with the
   date from which an answer *will* become possible.
4. **Percept-valued measurands** (#32, and the soft edge of #1, #15). The ISA can
   compute a composite index but cannot establish that the index means what the
   user's word means. This is COSMIN **content validity**, and it needs human
   rating studies, not code. It is the honest boundary of the whole product.

A fifth, quieter failure runs through most of the ◐ rows: **the dominant error
term is almost always a *condition* (breath phase, loading, head pitch, hydration,
lighting direction, hairstyle), not the algorithm.** That is the empirical
vindication of the brief's Principle 1, and it says the engineering effort belongs
in `ADMIT`/`REPLICATE`/capture guidance far more than in better measurement code.

---

## 7. Compositions that make a hard capability unnecessary

### 7.1 Contralateral pairing replaces longitudinal registration
For any bilateral structure — knuckles, calves, ankles, eyes, jaw angles, knees —
`SYMMETRY(paired_difference)` within a single frame cancels illuminant, focal
length, distance, pose, time-of-day, hydration and device *simultaneously and
exactly*, because both sides share them. It converts a hard longitudinal problem
into an easy within-frame differential one, and it needs no scale at all if the
output is a ratio. **Replaces:** cross-session registration, metric scale
recovery, illumination normalisation, for that question class.
**Risk:** only valid when the condition is unilateral. "Are my knuckles swollen"
compiles beautifully if one hand is affected and silently fails if both are. The
compiler must ask.

### 7.2 DIC on natural skin texture replaces 3D reconstruction for patch questions
See §3.6. Skin's own pores/freckles/lines are a dense speckle pattern.
Full-field 2D correlation on an anchored patch yields displacement, strain, a
noise floor from a same-session static pair, and per-element uncertainty — with a
monocular camera and no depth, no mesh, no landmarks and no anatomy model.
**Replaces:** monocular metric depth, surface reconstruction, and the entire
landmark stack, for "track this exact patch". **Risk:** the speckle pattern is
itself the biology, so it decorrelates over the interval of interest. Measure the
decorrelation half-life first; it is a one-week probe.

### 7.3 Within-subject reference length replaces metric scale estimation
If the question is comparative ("improving?") rather than absolute ("how many
cm?"), normalising by a stable within-subject length removes the metric-scale
capability entirely. Candidates ordered by stability: **horizontal iris diameter**
(anatomically near-constant across adults and unaffected by expression, weight,
or hydration), inter-canthal distance, a knuckle span.
**Replaces:** depth sensing, stereo, reference cards, focal-length calibration.
**Risk:** you lose absolute units; the answer must be phrased as change, and
`Unit` becomes `1{ratio to iris diameter}` — which UCUM can express honestly.

### 7.4 A within-frame tissue reference replaces colour calibration
As §6.1 cluster 2. Measure ΔE00 from lesion to *adjacent unaffected skin in the
same frame*, never absolute L\*a\*b\*. **Replaces:** colour-constancy models,
physical colour targets, device colour profiling. **Risk:** the reference tissue
must be unaffected — false for diffuse conditions (generalised erythema, overall
tan).

### 7.5 Duplicate capture replaces uncertainty modelling
A same-session replicate (put the phone down, pick it up, recapture) yields a
Type A uncertainty estimate directly, with no model, no priors, and no
literature. Two captures on enrolment day plus one periodic replicate gives the
per-user, per-measurand SEM that `DETECTION_LIMIT` needs.
**Replaces:** the entire error-modelling research programme, at the cost of ~15
extra seconds occasionally. **Risk:** an immediate replicate under-estimates
between-day variance (it shares pose, lighting and hydration). The honest design
is a G-theory-shaped schedule: replicate *within* session and *across* days, and
report which facet you have actually estimated.

### 7.6 A frozen measurand catalogue replaces plan synthesis
Following IBSI and DICOM: a closed, code-keyed catalogue of measurands turns the
compiler from a *synthesiser* into a *retriever*. Retrieval is reproducible;
synthesis is not. New questions map to existing entries or return
`DefinitionAmbiguous`, and catalogue growth is a reviewed, versioned, offline
activity. **Replaces:** on-device LLM plan generation as the load-bearing path,
along with its entire reproducibility risk. **Risk:** coverage. Mitigation is that
the catalogue is *measurand*-keyed, not *question*-keyed, and one measurand serves
many phrasings — the parametrisation of §5.3 means a few hundred entries plausibly
covers the space.

### 7.7 `FIELD`-then-reduce replaces most bespoke metrics
Compute the dense change field once (M3C2 / DIC / DoD), then every scalar the user
asked for is a reduction of it (`DISTRIBUTION`, `AREA` of supra-threshold region,
`EXTENT` of the changed region's extent). **Replaces:** per-trait metric
implementations. **Risk:** dense fields are expensive on-device and need a
registration good enough to be meaningful — the cost moves to §7.2/§7.3, it does
not vanish.

### 7.8 Paired within-day designs replace long baselines for state questions
Questions about *state* rather than *trend* — puffiness, bloating, under-eye
darkness — are answerable in one day with a morning/evening pair, where the
subject is their own control. This is the fastest possible time-to-first-answer
in the product and it uses no new technology.
**Risk:** it answers a different question than the user may have meant; the
compiler must confirm ("compare morning to evening today, or this month to last?").

---

## 8. Contradictions and negative results

1. **"No bespoke model per trait" is contradicted by every shipped analogue's
   addressing layer.** CellProfiler (20+ years), QuPath, PlantCV: generic
   measurement library, bespoke per-assay identification. The measurement algebra
   generalised; segmentation never did.
2. **"Capture friction is a first-class cost" is in direct tension with
   longitudinal rigour.** Detection limits require variance estimates require
   replicate captures. The brief wants seconds-not-minutes; correct statistics
   want duplicates. §7.5 is the compromise but it *does* add friction, and any
   plan that claims otherwise is claiming an uncertainty estimate it did not earn.
3. **Procrustes alignment is not neutral — the Pinocchio effect.** GPA smears
   localised change across all landmarks. "Align then measure" is therefore wrong
   for exactly the local questions the product leads with.
   `[UNVERIFIED-THIS-PASS — verify, then treat as a hard architectural
   constraint on `ALIGN`.]`
4. **A single CV per metric is a lie.** M3C2 and GCD both make the detection limit
   *spatially variable* by design; GCD explicitly notes that a spatially uniform
   minLoD collapses to the propagated error and is therefore not worth computing
   separately. A per-metric scalar CV will over-claim in smooth, well-lit,
   low-curvature regions and under-claim at silhouettes and creases — which is
   where change usually is.
5. **Feature de-duplication is mandatory, and we are not doing it.** PyRadiomics
   deprecates `Dissimilarity`, `Homogeneity 1/2`, `Sum Variance` as mathematically
   identical to other features, and disables `Compactness 1/2` and `Spherical
   Disproportion` as correlated. A dashboard showing six correlated views of one
   underlying change reads as six pieces of converging evidence and is one. Our
   `inflammationIndex` alongside `rednessIndex` and `lesionCount` needs a
   correlation audit.
6. **Statistical significance ≠ perceptibility.** Weber/JND says the user's
   threshold is proportional, not absolute, and typically far above our detection
   limit. Reporting statistically detectable but imperceptible change is a
   trust-destroying behaviour with an easy fix (§5.3 op 5.6).
7. **Model upgrades break series.** DICOM makes `Algorithm Identification` part of
   the measurement's identity for a reason. Silently improving a segmenter changes
   the measurand. Our roadmap assumes model improvement is monotonically good; it
   is monotonically good *for new series* and destructive for old ones without an
   explicit bridge study.
8. **Momocs' removal from CRAN (2026-03-18)** is a live reminder that "there is a
   good open implementation" is a time-varying claim. Verify maintenance at
   selection time, not from memory.
9. **Not a contradiction but a scoping correction:** the prototype's
   `Unit = 'cm'|'percent'|'count'|'index'|'ratio'` and flat `MetricId` enum cannot
   express a target-anchored, scale-provenanced, uncertainty-bearing measurand.
   The schema, not the CV, is currently the binding constraint on question #2 —
   the product's own headline example.

---

## 9. Concrete recommendations to the prototype

Ordered by ratio of impact to effort.

1. **Add `Target` with a UID** (DICOM Tracking Unique Identifier pattern) and key
   `Scan.values` by `(Target.uid, Measurand.id)` rather than by `MetricId`.
   Unblocks "track this exact patch", which is currently unrepresentable.
2. **Make `Scalar` a record, not a number** — enforce R1 (`value + unit + u +
   provenance`) in `src/domain/types.ts`. This is a mechanical refactor with a
   large downstream payoff and it makes every subsequent uncertainty feature
   cheap.
3. **Adopt UCUM strings for `Unit`**, with `{}` annotations for measurand
   semantics. Delete `'index'`. Every current `'index'` metric is an undeclared
   measurand.
4. **Re-key metrics to opaque stable codes** (IBSI four-character pattern) with
   display names as separate data. Renaming must never break history.
5. **Split `LOCATE` from `REACQUIRE`** in the analysis layer, and give
   `REACQUIRE` a `Lost` return that the UI surfaces as "I could not find the same
   spot" rather than a silently wrong number.
6. **Add `DATUM` as an explicit object with `builtFrom`, and enforce R2**
   (datum features disjoint from measured features) as a unit-testable invariant.
7. **Ship `REPLICATE` in the capture flow** — an occasional duplicate capture —
   and compute a real per-user SEM. Without it, every trend in the product is
   currently an assertion.
8. **Freeze plans (`FREEZE`)**: the goal parser should run once per goal, and its
   output should be persisted as a versioned protocol that later sessions replay.
   Today `parser.ts` is deterministic so this is nearly free; the moment an LLM
   enters the path it becomes essential.
9. **Add the 5-valued `Verdict`.** "No detectable change" and "insufficient data"
   must be visibly different states in the UI. Conflating them is the most likely
   source of user distrust in the whole product.

---

## 10. Self-interrogation passes (as run)

**Pass 1 asked:** what have I not considered beyond the brief's list? Produced:
radiomics/IBSI, QIBA, DICOM SR, FHIR/UCUM, geomorphic change detection,
generalizability theory, clinical-chemistry biological variation, COSMIN,
PlantCV, Elements of Morphology, digital image correlation. All were then
searched/fetched; the verified ones are in §3.

**Pass 2 asked:** what field owns the problem "the reference frame itself moved"
and what field owns "how big must a change be before a human notices"? Produced:
geodetic deformation analysis / congruence testing, and psychophysics / Weber
fractions. Both were searched; psychophysics verified, geodesy only partially
(§3.13).

**Pass 3 asked (and this is where the budget ran out):** what industry already
sells "compare a scanned surface to a reference on a declared datum"? Produced:
coordinate metrology software (§3.14), which I recorded but could not fetch. And:
what makes ratios of body dimensions statistically wrong? Produced: compositional
data analysis and allometry (§3.15), also unfetched. **These two are the top of
the follow-up queue, together with the biological-variation database (§3.8).**

---

## 11. STILL UNEXPLORED

1. **EFLM Biological Variation Database** — 403 this session. The single highest-value
   unfetched source; CV_i per measurand is what makes `DETECTION_LIMIT` honest.
2. **iDICs Good Practices Guide** — TLS certificate expired 2026-08-28. Contains
   the DIC uncertainty-quantification protocol we would copy directly.
3. **Measurement Systems Analysis / Gauge R&R (AIAG)** — the manufacturing sibling
   of G-theory; `%GRR` and `ndc` (number of distinct categories) are exactly
   "how many distinguishable levels can this measurement resolve", which is the
   number a user cares about.
4. **ISO 20685 / ISO 7250 / ISO 8559 / ISAK** — iso.org 403s; the standards are
   paywalled. ISO 20685's allowable-difference criteria between 3D-scan-derived
   and manual measurements would be a ready-made conformance spec.
5. **ISB recommendations on joint coordinate systems (Wu et al.; Grood & Suntay)**
   — the canonical datum standard for human joints; would fully specify `ANGLE`'s
   `joint_coordinate_system` kind.
6. **Coordinate metrology software verb inventories** (GOM Inspect, PolyWorks,
   Calypso).
7. **Compositional data analysis (Aitchison) and allometric scaling** for the
   `RATIO`/`REFERENCE` instructions.
8. **Elements of Morphology individual term entries** — need the per-entry
   structure to judge whether it seeds the measurand catalogue.
9. **Radiomics feature-stability literature** (test-retest ICC screening, RIDER)
   — the methodology for culling a catalogue by repeatability.
10. **Topological data analysis** — persistent homology on surfaces. Assessed as
    unlikely to earn its place but genuinely not investigated.

---

## 12. SATURATION

**High saturation — I stopped finding new things:**
- Bioimage-analysis measurement taxonomies. CellProfiler, ImageJ, MorphoLibJ,
  scikit-image and QuPath converge so heavily that the fifth source added almost
  nothing. I am confident the 2D region-measurement vocabulary is closed and
  fully mapped.
- Region/shape descriptors generally. IBSI's 169 features plus regionprops plus
  CellProfiler's Zernike/Hu/moment families exhaust the space; further searching
  returns re-packagings.
- Statistical shape modelling toolkits. ShapeWorks / Deformetrica / Scalismo /
  SlicerMorph / SPHARM-PDM is the field, and the licence picture is unusually
  clean (MIT, MIT, Apache-2.0, BSD-2 — **no research-only-weights trap in this
  corner**, because these are optimisation methods rather than learned models).

**Medium saturation — still finding things when I stopped:**
- Metrology and uncertainty formalisms. GUM/VIM verified; GD&T partially (the
  freeform-surface profile-tolerance question is open); MSA/Gauge R&R untouched.
  I expect one more good category here.
- Longitudinal-change statistics. G-theory and QIBA verified; biological
  variation, reliable-change indices and sequential designs not.

**Low saturation — I ran out of budget, not ideas:**
- Fields outside biomedicine and bioimaging that compare surfaces over time:
  geodesy, structural health monitoring, industrial inspection, cultural-heritage
  documentation. Geomorphology alone (M3C2 + GCD) produced the report's most
  valuable single technique, which strongly suggests its neighbours are worth the
  same effort. **This is where I would send the next agent.**
- Colour and appearance science for skin. ITA°, CIEDE2000 tolerancing, and
  cross-device colour management are named but unverified here.

**Budget note, for honesty:** the session's WebSearch allowance (200/200) was
exhausted partway through, after which only direct WebFetch by known URL was
possible. Several sources (biologicalvariation.eu 403, iso.org 403, idics.org
expired certificate, PMC cookie wall, Deformetrica GitHub 404, QuPath docs 404,
`Elliptic_Fourier_analysis` 404) failed on fetch and could not be re-found via
search. Every affected claim is tagged `[UNVERIFIED-THIS-PASS]` and appears in
§11. Nothing in this report is asserted as verified when it is not.
