# Recommended Stack

**Written:** 2026-08-28
**Status:** decision document. Derived from the 30,000-line corpus in `brownfield/`; every
load-bearing claim is sourced to a dossier or a primary source.
**Companion:** [`BUILD_VS_BUY.md`](./BUILD_VS_BUY.md) — what to pay for, what to host, what
never to write ourselves.
**Siblings in this set:** [`BROWNFIELD_LEVERAGE_MAP.md`](./BROWNFIELD_LEVERAGE_MAP.md) ·
[`CAPABILITY_MATRIX.md`](./CAPABILITY_MATRIX.md) ·
[`LONGITUDINAL_MEASUREMENT.md`](./LONGITUDINAL_MEASUREMENT.md) ·
[`CAPTURE_FRICTION.md`](./CAPTURE_FRICTION.md) ·
[`LICENSE_AUDIT.md`](./LICENSE_AUDIT.md) ·
[`COMPETITOR_TECH_MAP.md`](./COMPETITOR_TECH_MAP.md) ·
[`BENCHMARKS.md`](./BENCHMARKS.md) ·
[`INTERFACE_SPEC.md`](./INTERFACE_SPEC.md)

> **If you read one section, read §0 and §12.** §0 states the four selections that
> contradict the original architecture sketch and why the evidence forces them. §12 states
> what runs where, and what the browser-PWA constraint makes structurally impossible rather
> than merely hard.

---

## 0. The four calls that change the architecture

**1. Delete the mesh stack. Regress the measurement, not the geometry.**
On the same test set, measuring a waist by reconstructing an SMPL mesh with a pose-trained
HMR network gives **77–108 mm MAE**; regressing the measurement directly from silhouettes
gives **31.93 mm** single-view and **15.44 mm** with a second view plus height and weight
`[paper]` arXiv:2210.05667 Tables 2 & 7, via [`../capabilities/body/BODY.md`](../capabilities/body/BODY.md) §3.8.
That is a 2–5× accuracy gap purchased purely by choosing the right output representation.
The independent critique of SAM 3D Body names the mechanism — *"regression to the mean"*
from the low-dimensional parametric representation `[paper]` arXiv:2601.06035v2 — and that
is not noise, it is **signal-dependent shrinkage that attenuates the trend toward zero as
the user succeeds**. Deprioritising the mesh simultaneously declines the SMPL licence trap,
defuses the graphics persona's unowned geometry-validity criticism, and moves us away from
Amazon's US11861860B2 claim 1, which requires a CNN, a personalised 3D body model, and a
refine-and-re-run loop `[independent]` [`../licenses/LICENSE_AND_PATENT_AUDIT.md`](../licenses/LICENSE_AND_PATENT_AUDIT.md) §3B.
**Our unfashionable classical pipeline is also our patent distance.**

**2. The four composition primitives are stack components, not techniques.**
In-frame relative reference, per-subject unbiased template, direct change estimation, and
pre-capture quality gating each converged from 4–5 independent fields
([`../expansion/MISSING_CATEGORIES_AND_SATURATION.md`](../expansion/MISSING_CATEGORIES_AND_SATURATION.md) §2.1, §2.2, §1 item 4, §2.4).
They are cheaper than every model in this document and they buy more. They get first-class
entries below (§6–§9) with the same fields as any model.

**3. The binding constraint is the schema, not the CV.**
`src/domain/types.ts` today has a flat 13-string `MetricId` enum and
`Unit = 'cm'|'percent'|'count'|'index'|'ratio'`. That cannot express a target-anchored,
scale-provenanced, uncertainty-bearing measurand, which makes the product's own flagship
example — *"track this exact patch of my left forearm"* — literally unrepresentable
([`../expansion/MEASUREMENT_PRIMITIVE_ALGEBRA.md`](../expansion/MEASUREMENT_PRIMITIVE_ALGEBRA.md) §8.9, §9). `'index'` and `'ratio'` are
not units; they are admissions that the measurand was never defined. §1 is therefore the
first row of the stack, above any model.

**4. Segmentation never generalises; the measurement algebra does.**
Three independent reinventions — CellProfiler (production since 2005), QuPath, PlantCV —
all pair a generic measurement library with per-assay hand-tuned identification
([`../expansion/MEASUREMENT_PRIMITIVE_ALGEBRA.md`](../expansion/MEASUREMENT_PRIMITIVE_ALGEBRA.md) §8.1). Budget accordingly: the
43-instruction ISA is a one-time build; the addressing layer is per-target work forever.

---

## 1. Schema and measurand identity — the bottom of the stack

| Field | Selection |
|---|---|
| **What we use** | In-repo TypeScript types: `Target` (DICOM Tracking-UID pattern), `Measurand` (quantity + target + **datum/S-basis** + scale + conditions + UCUM unit + definitional uncertainty), `Scalar` (value + unit + uncertainty + provenance), `Protocol` (frozen, versioned), 5-valued `Verdict`. Spec: [`../expansion/MEASUREMENT_PRIMITIVE_ALGEBRA.md`](../expansion/MEASUREMENT_PRIMITIVE_ALGEBRA.md) §5.1. |
| **Version / source** | DICOM SR TID 1500 (Tracking Unique Identifier, Algorithm Identification); UCUM for units; IBSI 4-character stable codes for metric keys; Velsink 2015 §4.3 for the S-basis field. |
| **Selected over** | The current flat `MetricId` enum; HL7 FHIR `Observation` as a runtime type (adopted as vocabulary, rejected as a schema — too heavy for on-device); SNOMED CT body site (licence: fees apply for "web applications and browsers", which is precisely and only what we are — [`../capabilities/compiler/MEASUREMENT_COMPILER.md`](../capabilities/compiler/MEASUREMENT_COMPILER.md) §6). UBERON (CC-BY) gives 90% of the value. |
| **Limits** | Two type-level rules do most of the work and both are enforceable in TypeScript today: **R1** a `Scalar` cannot be constructed without an `Uncertainty` and a `Provenance`; **R2** `Datum.builtFrom` and `Measurand.target` must be disjoint (catches measuring jaw definition off a jaw-derived datum at compile time). Neither is enforced today. |
| **Licence** | Ours. UBERON CC-BY. UCUM permissive. DICOM/IBSI are specifications, not code. |
| **Unsolved after adoption** | The measurand catalogue itself — the UBERON-noun × ISO-verb bridge — does not exist anywhere and must be authored: *"a few hundred rows, it is the product's actual IP"* ([`../capabilities/compiler/MEASUREMENT_COMPILER.md`](../capabilities/compiler/MEASUREMENT_COMPILER.md) §7.2 item 6). Nothing maps `UBERON:0001519` to "circumference at maximal girth, perpendicular to the long axis, from a frontal silhouette with a known scale." |

**The S-basis field is the cheapest fix in the corpus.** The four standard waist sites are
four S-bases for one quantity, and choosing between them shifts apparent abdominal-obesity
prevalence by 11–24 percentage points `[paper]` Mason & Katzmarzyk 2009, PMID 19343017. Geodesy
has formalised this as *datum defect* for a century. Recording the datum with every result
converts a 23–55% prevalence swing from a mystery into a schema field.

---

## 2. Client inference runtime

| Field | Selection |
|---|---|
| **What we use** | **ONNX Runtime Web `onnxruntime-web@1.29.0`** (published 2026-08-24, npm registry, checked 2026-08-28), **WASM execution provider as the default path**, WebGPU as an opportunistic upgrade behind a capability probe plus a health-check timeout. |
| **Licence** | MIT, code. No weights. Irrevocable by its own terms. |
| **Selected over** | **TensorFlow.js** — `@tensorflow/tfjs` npm latest is **4.22.0, published 2024-10-21**, ~22 months without a published release despite GitHub commits into 2026, and `tfjs-models`' BodyPix is in `README_Archive.md` ([`../expansion/PACKAGE_ECOSYSTEM_SWEEP.md`](../expansion/PACKAGE_ECOSYSTEM_SWEEP.md) §1.5). Google's browser-ML investment has moved to MediaPipe Tasks. **WebNN** — W3C Candidate Recommendation Jan 2026, no Safari support, not cross-browser viable. **Pyodide** — see §10. |
| **Limits** | ONNX Runtime Web GitHub issue #26827 (2026): JSEP/WebGPU on Safari/WebKit 26 shows severe CPU and memory blow-up *after* inference completes. This is a production landmine for an iOS-Safari-first PWA, which is why WASM is the floor, not the fallback. WebGPU global usage-weighted coverage ≈85.6% (caniuse, 2026-08-28) — but our demographic skews toward older/budget Android, exactly the devices on WASM-only paths. |
| **Unsolved** | **In-browser latency above ~50 M params is unmeasured.** transformers.js lists SAM3/DINOv3 support and ONNX exports exist on the Hub, but no published in-browser benchmark was found for any of them ([`../capabilities/segmentation/SEGMENTATION_AND_CORRESPONDENCE.md`](../capabilities/segmentation/SEGMENTATION_AND_CORRESPONDENCE.md) §7 item 6). The entire client-side thesis rests on an unbenchmarked assumption. Benchmark before committing to SAM 2.1-tiny over MobileSAM. |

Companion: **`@huggingface/transformers` (transformers.js)**, Apache-2.0 — used as a
*catalogue*, not necessarily a runtime. The `onnx-community` / `Xenova` orgs are
pre-converted, browser-tested checkpoints where someone has already solved the
opset/quantisation/shape-dynamism problems.

---

## 3. Classical CV substrate

| Field | Selection |
|---|---|
| **What we use** | **`@techstark/opencv-js@5.0.0-release.1`** (published 2026-06-24, npm registry, checked 2026-08-28), Apache-2.0, tracking upstream OpenCV 5.x. |
| **Selected over** | **`opencv-wasm`**, the official-sounding npm name, stuck at **v4.3.0-10, published 2021-01-15** — five years stale and unusable. This is the corpus's named "community-fork-supersedes-official-package" pattern ([`../expansion/PACKAGE_ECOSYSTEM_SWEEP.md`](../expansion/PACKAGE_ECOSYSTEM_SWEEP.md) §1.7, and NEW CATEGORIES item 2). Check the registry publish date, not the repo commit date. |
| **What it gives us** | Contour and moment analysis (reference-card detection, §6), Hough circles (coin fallback), `solvePnP` (pose from known geometry), `findChessboardCorners`/`calibrateCamera`, Laplacian for the blur gate (§9), and — since SIFT's patent expired March 2020 and OpenCV ≥4.4.0 ships SIFT in the main `features2d` module — SIFT/ORB/AKAZE/BRISK with **zero patent encumbrance**. Do **not** enable `xfeatures2d` (nonfree SURF). |
| **Limits** | WASM threading (`cv.parallel_pthreads_set_threads_num`) requires cross-origin isolation (`COOP`/`COEP`) headers the PWA must set on its own origin — a deployment requirement, not a code requirement. SIMD128 is broadly supported. |
| **Unsolved** | Classical keypoint density and match precision **on human skin specifically** has never been quantified — `REPEATABILITY / DENSITY ON SKIN: no published data found` ([`../capabilities/segmentation/SEGMENTATION_AND_CORRESPONDENCE.md`](../capabilities/segmentation/SEGMENTATION_AND_CORRESPONDENCE.md) §3.13). Skin is close to textureless; detectors fire on moles and hair and produce almost nothing in between. Plan for the anchor-when-present, degrade-honestly-when-absent design in §7. |

---

## 4. Segmentation and region addressing

| Field | Selection |
|---|---|
| **What we use** | **SAM 2.1 `hiera-tiny`** (38.9 M params) for point-prompted instance masks, plus **MediaPipe Image Segmenter `SelfieMulticlass`** (256×256, 6 classes incl. `body-skin`, `face-skin`, `hair`, `clothes`) as a coarse region gate. |
| **Version** | `facebookresearch/sam2`, repo pushed 2026-05-30, 19,776★, Apache-2.0. HF `facebook/sam2.1-hiera-large` weights tag `apache-2.0` (verified, [`../licenses/VERIFIED_LICENSES.md`](../licenses/VERIFIED_LICENSES.md)). MediaPipe: `@mediapipe/tasks-vision@1.0.1` (npm, 2026-07-31); `google-ai-edge/mediapipe` Apache-2.0. |
| **Licence** | **SAM 2.1 code *and* weights are Apache-2.0** — verbatim from the README, independently verified twice. This is the single most important licensing fact on this surface: **SAM 2.1's weights are freer than SAM 3's.** Newer is not freer here. |
| **Selected over** | **SAM 3 / 3.1** — 0.9 B params (not browser-viable today), custom SAM License, weights gated on Hugging Face behind contact-info sharing (an operational hurdle for a no-egress product's CI), and 54.1 cgF1 against human 72.8 on SA-Co/Gold, i.e. roughly **one concept prompt in three is materially wrong**. **Sapiens2** — technically the strongest human-vision model in existence (81.7% mIoU in the wild) and its LICENSE.md prohibits use *"for biometric processing"* with no qualifier; a reasonable reading makes it unusable for us, and Sapiens v1 weights are flatly CC-BY-NC-4.0. **RMBG-1.4/2.0/BiRefNet** — non-commercial, paid BRIA agreement required; the SMPL-pattern trap reproduced in matting. **FastSAM** (AGPL-3.0), **YOLO-World** (GPL-3.0), **Ultralytics anything** (AGPL-3.0 — §5(c) would force our entire browser bundle open). **SCHP** — MIT code, undocumented Google-Drive-hosted weights with research-dataset provenance. |
| **Limits** | SelfieMulticlass at 256×256 upsampled to a 1080-wide capture is ~4 input pixels per output pixel; **a one-output-pixel boundary flip is several millimetres of apparent limb width**, comparable to the entire effect size for "are my calves getting bigger." Higher-resolution masks buy longitudinal sensitivity directly — this is the clearest lever in that dossier. SAM 2.1's video propagation assumes temporal continuity a six-week gap does not provide. |
| **Unsolved** | **No test-retest data exists for any segmentation model in this dossier. Zero.** A systematic arXiv search for repeatability in body segmentation returned only medical imaging (CT/MRI) and one dairy-cattle paper. Also: the per-bundle MediaPipe `.task` model-card licence is **UNVERIFIED** — prefer in-repo model files until Google confirms, and close this before shipping. |

**BEST MOBILE for this row** is MediaPipe end-to-end (Interactive Segmenter `MagicTouch`,
768×768, int8, vendor-published **208.2 ms CPU on a Pixel 10** — note the GPU number in
Google's own table is *worse*, at 580.6 ms). **MobileSAM** (Apache-2.0 code and weights,
pushed 2026-05-05) is the escape hatch if SAM 2.1-tiny proves too heavy in-browser.

---

## 5. Landmarks, pose, and the body address space

| Field | Selection |
|---|---|
| **What we use** | **MediaPipe Face Landmarker** (478 landmarks + 52 blendshapes + canonical-face-model transform) and **Pose Landmarker** (BlazePose GHUM, 33 landmarks), via `@mediapipe/tasks-vision@1.0.1`, Apache-2.0 code and in-repo models. |
| **Role — read this carefully** | **Addressing, registration, capture gating, and pose-normalisation. Never metric.** GHUM's own model card explicitly lists *"applications requiring metric accurate depth"* as **out of scope** `[vendor]` ([`../expansion/PACKAGE_ECOSYSTEM_SWEEP.md`](../expansion/PACKAGE_ECOSYSTEM_SWEEP.md) §1.6 and CONTRADICTIONS). The vendor of the most convenient permissive 3D body prior in the browser says do not trust its scale. We honour that. |
| **Selected over** | **dlib 68-point** — Boost-1.0 code is clean, but the iBUG 300-W annotations behind the shipped predictor are research-only, and it is dominated on density, dimensionality and browser support. **Apple Vision `VNDetectFaceLandmarks`** — better on iOS, unavailable in the browser; kept as a native-tier cross-check. **Sapiens2 pose** (308 keypoints) — biometric clause. **RTMPose** — Apache-2.0 and genuinely good, but `open-mmlab/mmpose` last pushed 2025-08-04, a year stale; treat as a frozen snapshot, budget a fork if it breaks. **OpenPose** — CMU non-commercial for commercial entities, $25k/yr, excludes "Sports", reassigns derivative ownership. |
| **Limits** | The dominant face error term is **not** the landmarker. It is camera-to-face distance: the "selfie effect" literature reports **~30% apparent nasal-width increase at 12 inches vs essentially none at 5 feet** `[paper]` PMID 29494735, via [`../capabilities/face/FACE.md`](../capabilities/face/FACE.md) §5. A user holding the phone 5 cm closer on a retake sees a geometry change vastly larger than any plausible week-to-week biological one. MediaPipe's "metric 3D" transform corrects unknown *overall scale* against a canonical face model; it does **not** correct near-field perspective distortion. |
| **Unsolved** | **MediaPipe Face Landmarker has no published landmark-jitter or repeatability number from anyone, vendor or independent** — the most-deployed face landmarker on earth ships without a stability spec ([`../capabilities/registration/LONGITUDINAL_CORRESPONDENCE.md`](../capabilities/registration/LONGITUDINAL_CORRESPONDENCE.md) §7 G4). An in-house repeatability check is a prerequisite, not a nicety, before any raw landmark coordinate feeds a metric. |

**Consequence for the capture UI, and it outranks any model upgrade in this row:** use the
landmarks to *enforce* distance and pose — face must fill this outline, at this size, with
yaw/pitch/roll near zero, before the frame is accepted. That converts an uncontrolled selfie
into an approximation of the clinical standardised-distance protocol using only capabilities
already in the ADOPT tier.

---

## 6. Metric scale — in-frame reference, every session

This is a first-class stack component and the single highest-priority fix to the shipped
prototype.

| Field | Selection |
|---|---|
| **What we use** | **ISO/IEC 7810 ID-1 card in frame at every capture** (85.60 mm × 53.98 mm — the dimension of essentially every bank card, driver's licence and ID card worldwide), located by classical OpenCV.js contour detection + known aspect ratio. `pixelsPerCm` re-derived **fresh every single session**. Where the question is comparative rather than absolute, a **within-subject reference length** (horizontal iris diameter, verified at n=296,887) removes the need for metric scale entirely, with `Unit = 1{ratio to iris diameter}` — which UCUM can express honestly. |
| **Selected over** | **The shipped design — a one-off user-entered calibration cached as a fixed `pixelsPerCm` forever** (`calibrationFrom()` in `src/analysis/body.ts`). It is honest and it correctly withholds absolute numbers until calibrated, and it **drifts**: if session 40's camera distance differs from session 1's by 5%, every derived centimetre inherits a 5% scale error *that looks exactly like a 5% real body change*. The existing alignment score is silhouette-shape-based and structurally blind to this — a subject 5% further away aligns their silhouette shape near-perfectly while the value drifts by exactly the amount Principle 1 calls fatal ([`../capabilities/capture/CAPTURE.md`](../capabilities/capture/CAPTURE.md) §5). **EXIF focal length** — `rasterFromFile()` decodes straight to a canvas, which strips EXIF by design; and there is no browser path to intrinsics at all (§12). **Fixed-constant IPD** — tens-of-percent population variation by age, sex and ethnicity; acceptable only as an explicitly-labelled rough fallback. **ArUco/AprilTag** — `js-aruco2` is `NOASSERTION` on GitHub and last pushed 2023-08-10; a card plus contour detection removes the dependency *and* the "please print this" onboarding step for the scale-only case (full 6-DoF pose is a different requirement). **WebXR Depth Sensing** — see §12. |
| **Free technology worth knowing** | **US8428392B1** (reference object with non-negligible thickness; homography from four point-pairs) **lapsed for non-payment and is EXPIRED as of 2017-04-23** — directly applicable prior art we can use freely. |
| **Limits** | A card is real friction, and the mandate says to penalise friction. It is a *bounded, honest* cost against an *invisible, unbounded* accuracy cost. For curved regions, Foltynski & Ladyzynski's two-marker adaptive calibration achieved **0.60% median relative error vs 2.65% for ARANZ SilhouetteMobile** on cylinders `[independent]` PMID 33000645 — worth knowing, and worth *not* shipping until a user actually needs curvature correction, because it doubles the marker burden. |
| **Unsolved** | **No published method anywhere cross-checks a known-object reference against a depth sensor's scale.** Every source treats each as a standalone primitive. A product wanting genuinely robust scale would build that cross-validation itself, and no prior art was found ([`../capabilities/capture/CAPTURE.md`](../capabilities/capture/CAPTURE.md) §7). |

---

## 7. Longitudinal correspondence — the layer where the accuracy budget lives

`BODY.md` §7.4 says it outright: *"cross-session site localisation is unsolved and is the
dominant error term… this is the highest-value open problem."* Meißner 2023 measured the
coupling: ±1 cm of translational misalignment maps into circumference change with
**R² = 0.90–0.97**. Nearly perfectly linear. Get the plane within ±2 mm of the same anatomy
and most of the rest is detail.

| Field | Selection |
|---|---|
| **Architecture** | **Per-user unbiased within-subject template** (the FreeSurfer longitudinal design, Reuter et al. 2012, *NeuroImage* 61(4):1402–1418). Process every timepoint independently; build a robust median template by iteratively co-registering **all** timepoints to their own running median with symmetric resampling so no timepoint is privileged; re-process every timepoint initialised from the *template*. |
| **Why this and not something cheaper** | The paper's measured payoff: test–retest ICC across 16 subcortical structures rose from **0.853 (SD 0.062)** to **0.927 (SD 0.034)** — same scanner, same subjects, same acquisition variability, *only the processing architecture changed*. And the negative result that makes it non-optional: initialising timepoint 2 from timepoint 1 versus the reverse produces **systematically different** volume change, significant at **p<0.001**. Asymmetric processing manufactures change. Removing only interpolation asymmetries is explicitly not enough. |
| **Addressing method, in priority order** | (1) **Pigmented-lesion anchor** where a mole/scar/tattoo is in or near the patch — the only route with demonstrated millimetre-class performance. (2) **Semantic landmark + parametric interpolation** ("40% from elbow to wrist, 30° around the circumference") — unglamorous, fully deterministic, error dominated by landmark repeatability rather than unbounded matching failure, and **probably the best practical answer today**. Nobody publishes on it because it is not a paper. (3) **DINOv2 ViT-S/14 patch nearest-neighbour** as a *coarse prior only*. |
| **DINOv2 selection** | `facebookresearch/dinov2`, pushed 2026-06-03, 13,272★, **Apache-2.0 code and weights, ungated**. Selected over **DINOv3** (custom licence, gated download reportedly requiring date of birth, and its NAVI/DAVIS dense tables could not be extracted from the arXiv HTML — TRIAL, must earn the swap on *our* task). |
| **The number that bounds DINOv2's role** | Best zero-shot semantic correspondence is **PCK@0.10 = 65.4** on SPair-71k. PCK@0.1_bbox tolerates 10% of the bounding-box dimension: ~17 cm on a standing adult, **~3 cm on a cropped forearm**. So state-of-the-art zero-shot correspondence gets roughly two-thirds of points within about three centimetres on a cropped limb, and a third worse than that `[inference from the published PCK definition]`. **Adopt it and then trust it, and that is the failure mode.** |
| **Selected over** | **DensePose / CSE** — conceptually the single best fit in the corpus (pose-invariant canonical surface coordinate from one monocular frame), and: project functionally frozen since `RELEASE_2021_03.md`, its canonical surface **is the SMPL body surface** (permissive code, encumbered geometry), and its error has **never been expressed in centimetres** — GPS/GPSm are kernel-weighted similarity scores that do not convert to distance. **SuperPoint + SuperGlue** — both Magic Leap non-commercial, verified by reading the LICENSE files; SuperPoint is the less-obvious half of the trap and **LightGlue's Apache-2.0 does not launder it**. **CoTracker/CoTracker3** — CC-BY-NC-4.0 weights. **TAPIR** (Apache-2.0, no weights carve-out) is adopted, but *only for within-session variance estimation*, never cross-session: a six-week gap has none of the temporal continuity, small inter-frame motion, or constant appearance a point tracker assumes. **DiffusionNet / functional maps** — 12% success at 10 mm, abandoned since 2022-08-08. **Naive Euclidean nearest-vertex** — collapses to 0.44 match accuracy the moment pose changes. **Pairwise scan-to-previous registration** and **baseline-as-template** — both manufacture spurious change at p<0.001. |
| **Global registration stage** | **Landmark-based Umeyama + RANSAC / max-clique over MediaPipe landmarks (~100–200 lines, browser-capable)**, selected over **TEASER++/FGR** — those assume distinctive geometric keypoints that do not exist on bare skin, and TEASER's own authors name keypoint quality as the binding constraint even on textured indoor scenes. TEASER++'s WASM viability is unknown (Eigen is header-only so it is plausible; Boost and PMC are the friction; nobody has done it publicly). |
| **Deformable refinement, offline only** | **elastix via `@itk-wasm/elastix`** (Apache-2.0, `InsightSoftwareConsortium/ITKElastix` pushed 2026-08-24) — one of the very few serious registration toolkits with a confirmed browser WASM build and a working demo. Rigid alignment of "this month's patch photo" onto the template is squarely its sweet spot. **ANTs/ANTsPy** (Apache-2.0) stays server-side in the validation harness. **VoxelMorph** — code Apache-2.0 and fine; the pretrained weights are brain MRI and are killed. **Deformetrica — KILLED**: its `LICENSE.txt` is the INRIA Non-Commercial License (*"prohibits commercial uses"*) and **directly contradicts the MIT badge on its own GitLab page**; PyPI 4.3.0 last uploaded 2020-08-25. Sixth instance of the permissive-badge/restrictive-licence pattern, first where the badge itself is wrong. |
| **Unsolved — and this is the product's central hole** | **Nobody has published the millimetre error of relocating the same physical point on a face, torso or limb from ordinary monocular photos taken weeks apart.** Every number in the literature is same-session, studio hardware, or n=3. The single genuine across-weeks result in the entire published record is **34 lesions in 3 subjects on a 60-camera rig**, and its longitudinal accuracy fell **94% → 70%** between two consecutive 15-day intervals — from reflections and one unusual body pose, not from biology. That is ε(t) moving with nuisance, observed in the wild, on studio hardware. Measuring this on phones would be a novel contribution and it needs no new algorithm, just discipline and a phone. |

---

## 8. Photometry, colour and ISP provenance — the lowest-saturation area in the product

| Field | Selection |
|---|---|
| **What we use** | **`colorjs.io@0.7.1`** (MIT, published 2026-07-24, built by the CSS Color 4 spec editors) for ΔE00 / ΔE76 / CMC / Jz, gamut mapping that is not naive clipping, and chromatic adaptation (von Kries / Bradford / CAT02 / CAT16). Plus **`icc`** (lovell) to read the embedded profile before any ΔE math. Plus a **co-located, luminance-matched physical reference patch** — held against the cheek, on a strap, *not* lying in the frame corner. |
| **Why co-located and not a corner card** | Apple's ISP patents (US 9105078) specify **spatially varying tone-curve LUTs and spatially varying CCMs at ~128 px grid spacing**, and the under-display-camera literature states multi-frame fusion brightness changes *"cannot be predicted without a detailed model of the ISP algorithms."* There is no single global transform for a corner card to invert. Measured: region-specific CCM beat global CCM by a further **35–36%** (ΔE00 2.23/2.68 vs 3.46/4.14), and **anatomical region contributed more variance than source device** (η² 0.1772 vs 0.1165) `[paper]` arXiv:2512.21988v4, n=965. That is the corpus's site-localisation law reproducing independently in the photometric domain. |
| **Never** | **Never use skin, an intra-face ratio, sclera-as-rendered, or teeth as the white reference.** Three granted patents (US 9565410, USRE47960, US 6975759) describe AWB that uses facial skin, eyeball white and teeth as the illuminant reference, and Google states Pixel's *"Frequent Faces"* **learns auto-white-balance from the user's most-photographed faces** `[vendor]` — a per-user, time-varying transform that partially cancels the exact signal we measure. Use a physical patch, or a melanin-free site (nail bed, palmar crease). |
| **NOVEL, and the highest-value single idea on this surface** | **Use the reference patch's own trajectory as an ISP-change detector.** The patch is physically constant, so any unexplained step in its measured value is an OS update, a camera hand-off, or a new learned prior. Changepoint-detect on the *reference* series and **segment the user's trend at the step** rather than reporting through it. This is the only defence found against silent OS-update photometric drift, and **no published work does it.** |
| **Difference the change, not two absolutes** | Fit the transform mapping session N's reference patches onto session N−1's, apply it to the ROI, report the residual. Do not subtract two independently-absolutised L\* values. |
| **Selected over** | **Flash/no-flash ambient subtraction on browser JPEGs — theatre.** The neoSCB jaundice work that made it succeed (r 0.56→0.75) **required RAW DNG** and still had a **24% capture failure rate** (12 of 51). Browser JPEG data is non-linear and exposure is not locked. **Screen-as-illuminant** — OLED automatic brightness limiting makes full-white the *worst* case: 717 nits at 10% APL vs 152 nits at 100% APL; sustained full-screen brightness typically 30–60% below advertised peak. **`colour-checker-detection`** — BSD-3-Clause core is fine, but its bundled YOLOv8 mode triggers **AGPL-3.0** by the maintainers' own README admission; Python-only anyway. Use the classical/template detection mode or OpenCV.js contours. **Cross-polarising clip-on filters** — see the patent note below. |
| **The honest promise** | After a global in-frame CCM expect residual **ΔE00 ~3.5–4.1** on faces; **~2.2–2.7** with region-specific CCM; against a clinical acceptability line of **ΔE<2**. A linear in-frame CCM removes **61–74%** of photometric nuisance — two independent domains agree (skin n=965; chemistry 65–70%). **Budget two-thirds, not elimination.** Quote a change-detection floor; never claim absolute colorimetry. |
| **The free win we get by construction** | Personalised calibration: anemia estimation went from **±2.4 g/dL generic to ±0.92 g/dL** with per-user calibration (~2.6×) `[paper]` Nat Commun s41467-018-07262-2. Fit the transform per (user × device × reference card) continuously from the user's own history, not as a factory constant. A longitudinal product gets this for free. |
| **Provenance record, mandatory per capture** | device, OS build, app version, which *physical* camera, achieved control tier, locks **read back after capture rather than assumed**, actual exposure/ISO/WB gains, flash state and level, reference-patch values, and **file size** — some Android drivers silently degrade `takePhoto()` to a grabbed video frame (~30 KB vs >200 KB), silently mixing two ISP paths into one series. |
| **Unsolved** | **Session-to-session photometric repeatability of a fixed patch on a fixed phone in a real home over weeks: no published data found anywhere.** DXOMARK scores exposure repeatability and white-balance repeatability internally, shoots each scene ≥5 times, and **publishes no numbers**. Expect the answer between the dentistry floor (Optishade iOS, rigid flat target: ΔE00 **0.2** same-day, **0.5** across days) and uncontrolled inter-device (ΔE00 **10.63**, SD 2.85, n=965, where **no device pair achieved ΔE<2**). This is the single highest-value thing to measure ourselves. Also unknown: flash and screen output stability across sessions/temperature/battery; Camera2 capability distribution across the live Android population; any before/after measurement of an OS update changing photometric output (none found from any search vocabulary — it would fall out free from the reference-patch experiment and is publishable in its own right). |

---

## 9. Pre-capture quality gating

Four unrelated fields independently built this primitive — biometrics standards
(ISO/IEC 29794-5 with the MIT-licensed **OFIQ** reference implementation, ~20 named quality
components), classical signal processing, document-capture SDKs shipped to hundreds of
millions, and — from entirely outside measurement — **accessibility HCI**, where Hong et al.
engineered *"real-time descriptors indicating whether objects are cropped, too small, or if
hands/blur are present"* for blind users training object recognisers (ASSETS, PMID 36916963).
When four fields build the same thing, the thing is correct.

| Field | Selection |
|---|---|
| **What we use** | **Laplacian variance blur score + exposure histogram + landmark-derived pose deviation + reference-patch presence**, all on OpenCV.js primitives already in the stack. Adopt **OFIQ's component list as the checklist** and its validation contract as the acceptance criterion. |
| **The acceptance criterion, which is the whole point** | A quality score is meaningful **only if it predicts downstream measurement repeatability** — not image prettiness. Validate the gate against our own repeatability probe, or it is decoration. |
| **Selected over** | **BRISQUE / NIQE** — no maintained JS/WASM port exists in active use; both are Python/MATLAB-native. Note this is a live competitive gap: the Allergan Aesthetic mobile-capture study benchmarked against VISIA-CR **using BRISQUE**, so "no maintained JS/WASM BRISQUE port" is now a concrete, named gap between us and a shipped comparator's methodology. **Learned NR-IQA (NIMA/MUSIQ/MANIQA)** — browser-readiness never confirmed either way; and shipping a second neural network to decide whether the first one's input is usable is the wrong shape. Use forty-year-old signal processing that runs in microseconds. |
| **Capture protocol as a stack component** | **Gryphon**: take **five** consecutive captures, discard the two most extreme measurements, average the rest. This took a commercial 3D body scanner from meeting **1 of 121** ISO 20685 tolerances to **118 of 121** `[paper]` Parker et al. 2022, *Ergonomics* 65(1):39–59, PMID 34006206. It is the highest-leverage, lowest-cost finding in the entire corpus. The arithmetic: TEM 0.50 cm → SDC₉₅ 1.39 cm (cannot detect 1 cm); five trimmed captures → TEM 0.22 cm → **SDC₉₅ 0.62 cm** (detects it comfortably). Replicates are not fully independent — they share posture, hydration and breath — so real √n scaling will be worse. **Measure it, do not assume it.** |
| **Unsolved** | Whether an *ability*-conditioned protocol (tremor, low vision, limited range of motion, one usable hand) can hit the same gate. Precise camera aiming is a motor and visual skill; the corpus contains exactly one hit for "accessibility" and it is a false positive. The reachability atlas should be a **reachability-and-ability** atlas. |

---

## 10. Statistics and inference

| Field | Selection |
|---|---|
| **What we use** | **~400 lines of TypeScript in-repo (`src/domain/inference.ts`)**, on four permissive dependencies: `simple-statistics@7.10.2` (ISC), `@stdlib/stats-base-dists-t-quantile` + `@stdlib/stats-ttest` + `@stdlib/stats-anova1` (Apache-2.0), `ml-regression-theil-sen@3.0.0` (MIT) for a robustness cross-check, `d3-regression@2.2.0` (BSD-3) for the display LOESS only. |
| **Contents** | `weightedOLS` with `seSlope`/CI/df; lag-1 autocorrelation with a variance-inflation correction (**non-optional**); `withinSubjectSD` with its χ² CI; `mdc95(s_w) = 2.7718·s_w`; local-linear-trend Kalman with `sigmaObs` **fixed** from the repeatability probe rather than estimated; PELT-L2 changepoint; Hampel/MAD outliers; split conformal with an empirical-coverage diagnostic; and a discriminated-union `verdict()`. |
| **Why in-repo and not a package** | The JS numerical ecosystem gives descriptive statistics, distribution functions, matrix algebra and *point estimates* of regression lines. It will not give us **a single confidence interval, a single reliability index, a state-space filter worth trusting, or a changepoint detector worth installing.** Verified: `simple-statistics.linearRegression()` returns `{m, b}` and nothing else. `d3-regression` returns `rSquared` on all nine fits and no SE, CI or p-value on any of them. **There is no ICC implementation in JavaScript at all** — an npm search returns HTTP request-correlation-ID middleware. |
| **Selected over** | **Pyodide** — technically capable, architecturally disqualified: **~32 MB** of WASM + wheels (`pyodide.asm.wasm` 8.2 MB, numpy 3.0 MB, scipy **12.6 MB**, statsmodels 8.1 MB) to run one Kalman filter, loaded by default from `cdn.jsdelivr.net`, which `tools/check-no-egress.mjs` rejects outright and which breaks the offline PWA guarantee. Self-hosting means precaching 32 MB in the service worker against a few hundred lines of TypeScript. **`kalmanjs`** — LGPL-3.0; the relinking obligation is not cleanly satisfiable in a bundled, minified browser artefact. **`pingouin`** — GPL-3.0, and the only good Python ICC implementation, which is why ICC comes from a `statsmodels` ANOVA in the harness instead. **`bayesian-changepoint`** — its npm **description is literally copy-pasted from Material-UI's Grid component** while its repository field points elsewhere; metadata that does not describe its own code is disqualifying for a repo that runs `npm audit --audit-level=high`. **`conformal-js`** — 1 weekly download, v0.1.0, unknown publisher; conformal prediction is ~40 lines. **`regression`** (npm) — last published 2017-12-10 and still pulling 209 k weekly downloads, which is a warning about the ecosystem rather than a recommendation. **Prophet** — MIT and healthy, and heavily over-parameterised for n=40 daily measurements with no seasonality. |
| **Killed as headline metrics** | **ICC** — it is a ratio to between-subject variance, which is zero for a single user. eKare's intra-rater ICC of 0.997 was computed over lesions spanning **0.2–23 cm²**, a 100× range of between-subject variance, and the same paper still found a significant device difference (p=0.049) *inside* that 0.998. Only SEM, SDD/MDC, repeatability coefficient, TEM and LSC transfer. **"Global deviation after best-fit alignment"** (Dental Monitoring's statistic) — a best-fit transform absorbs rigid and uniform-scale error into itself, making it structurally blind to scale drift, our most likely failure mode. We will be tempted to report the identical number. Don't. **`deltaVsPrevious()` as user-facing evidence** — at any plausible σ a single day-over-day difference is entirely noise. |
| **Two additions the corpus's geodesy pass supplies and nothing else does** | (a) **Minimal detectable deformation at design time** (Velsink 2015 eq. 46, `\|∇₀\| = σ·√(λ₀/(c*·Q_r̂·c))`, λ₀ = 17.075 for q=1, α=0.1%, power 80%) — it yields a smallest-detectable-change from capture geometry alone, **before any capture exists, with no pilot data**. Days of code, plus weeks to build the landmark/segmentation noise model that feeds it. Highest-value single item on that surface. (b) A **variance-ratio F-test as an admission gate** between any two captures being compared, refusing the comparison if rejected — ~20 lines, and geodesy stops the whole analysis at this step where we currently have no equivalent. |
| **Spatially variable detection limit** | A single scalar CV per metric is a lie. M3C2 and GCD make the LoD spatially variable by design, and both failure directions have been observed on one dataset: a uniform survey-wide LoD95% of 78 mm **retained systematic false change**, while native M3C2's conservative additive registration term **masked true change**; only per-point precision maps were plausible `[paper]` James, Robson & Smith 2017, ESPL 42:1769–1788. Drive the registration term toward zero rather than inflating the threshold to cover it. And measure a *patch*, not a point: Lague's 1.41 mm per-point noise becomes a **0.33 mm** detection limit purely by averaging ~100 points in a normal-oriented cylinder. |
| **Unsolved** | **`s_w` for every Axis metric is unknown.** No σ in the corpus is measured on our pipeline. Also unknown: lag-1 autocorrelation of daily body-measurement residuals in a free-living adult (the answer changes the power calculation by 60% across ρ ∈ {0, 0.3, 0.6}, and nobody has measured it — potentially novel data); MCID for any Axis metric; and the fact that testing 12 metrics at α=0.05 gives a ~46% chance of at least one false "trend detected" per user per evaluation with **no correction applied anywhere today**. The metric the user *asked about* gets the uncorrected test; everything the app volunteers gets Benjamini–Hochberg. |

---

## 11. The measurement compiler

| Field | Selection |
|---|---|
| **What we use** | A **frozen, versioned, replayable measurement contract** over a **closed measurand catalogue**. The compiler is a **retriever, not a synthesiser**. Runtime tiers, in order: the existing deterministic `src/goals/parser.ts` extended with UBERON-derived synonyms → Chrome Prompt API `responseConstraint` (Gemini Nano, stable web platform API in Chrome 148) where available → WebLLM + XGrammar with a pinned quantised 1.5–3 B model at greedy decoding. |
| **The one instruction that matters** | **`FREEZE`.** A plan is compiled once and replayed thereafter, never recompiled. A compiler that re-reads the question each session produces a series whose variance includes *compiler* variance. If "are my eye bags improving?" compiles to `undereyeShadowArea` in March and `undereyePuffinessProtrusion` in May, the series is meaningless. This is a **self-inflicted** error term that exists in no sibling capability area, and this single design decision is worth more than any model upgrade. |
| **Selected over** | **A frontier cloud VLM as the whole product** — rejected on evidence, not taste: DiffSpot's best model reaches **40.7% recall** on a *single controlled visual change* and **<23%** on hard cases, with the damning property that change magnitude does not predict detection; VLM-SubtleBench puts humans at 95.5% against the best model's 77.8%. It also violates the egress guard outright. **VLM pixel grounding** — PointBench puts the best steerable pointing at **39.0 against human 86.3**; a wandering addressed region means the region's *content* changes even when the body does not. Mesh-index or UV addressing converts that from a drifting error into a stationary one, which Principle 1 accepts. **ViperGPT** — CC BY-NC 4.0, verbatim "NonCommercial purposes only". **CellProfiler** — BSD-3-Clause and copyable *as architecture*; Python desktop, cannot ship. **SNOMED CT** — fees apply specifically for "web applications and browsers". |
| **Limits, stated adversarially because the corpus does** | The mechanism is prior art with a **CVPR 2023 Best Paper** (VisProg, Nov 2022), a stable web platform API, and a 20-year production analogue. *"A competent team with a frontier API key and a copy of the ISO 7250-1 measurement list reproduces the demo in a fortnight."* That is not a straw man. What is defensible is the layer underneath: the **human-body address space** and the **frozen measurement contract**. Nothing in VisProg, ViperGPT, CellProfiler-driven-by-an-LLM, or any tool-calling API has a concept of *the same physical target across time*. |
| **Three falsifiable conditions** | (1) Re-address the same target across 20 re-captures; if the addressed region's centroid wanders more than the region's own extent, the moat is fake. (2) Run frozen-plan and recompiled-plan arms on the same image series; if the CV is identical, freezing bought nothing. (3) The compiler must refuse when a target's smallest detectable change exceeds the change a user could plausibly achieve. **Refusal is the hardest thing to copy in a fortnight, because it requires having measured your own repeatability** — the number absent from the entire literature. If any of the three fails, this layer is commodity and defensibility relocates to §7 and §10. |
| **Unsolved** | **No human-body-part grounding benchmark exists.** PACO excludes humans; Partonomy excludes humans; human-parsing datasets are ~20 coarse classes. **No plan-level test-retest number exists anywhere** — nobody publishes "same question, N re-asks, how many identical plans". Both probes are ~a day of work each and would, as far as the corpus can tell, produce novel data. **Refusal calibration is entirely unstudied**: every system surveyed is built to always emit output. |

---

## 12. What runs where — and what the browser forbids

### On-device, in the browser, today

Everything in the measurement path. §1–§11 above, with the sole exceptions noted below.
This is not a compromise: [`../licenses/LICENSE_AND_PATENT_AUDIT.md`](../licenses/LICENSE_AND_PATENT_AUDIT.md) §4 finds
that **BEST COMMERCIAL MVP and BEST OPEN SELF-HOSTED are the same stack**, because our
architecture is already self-hosted in the strongest possible sense — it runs in the user's
browser.

### Needs a server — and none of it ships

| Workload | Why it is off-device | Where it lives |
|---|---|---|
| Reference-implementation validation | Golden-file agreement between the in-repo TypeScript and a known-good reference is a CI artefact, not a runtime | `statsmodels` + `scipy` + `ruptures` + `MAPIE` + `pymannkendall` (all BSD/MIT); `py4dgeo` v1.2.0 (MIT, uploaded 2026-06-24 — the reference implementation of M3C2 / M3C2-EP / 4D-OBC / automatic stable-area registration; C++17, no WASM build) |
| Geometry-primitive oracles | trimesh/Open3D/libigl are Python-and-C++-native with no maintained WASM distribution; we reimplement the small primitive set in TS and validate against them offline | `trimesh` (MIT), `Open3D` (MIT), `libigl` MPL-2.0 modules only |
| Ground truth for our own repeatability probe | COLMAP's rigid-scene assumption disqualifies it from the live loop and qualifies it as ground truth | COLMAP (BSD) + Open3D (MIT) |
| Offline D-study and power curves | Produces the σ values and the `daysToDetect` curve the shipped app consumes as constants | Same harness |

**No user pixel ever reaches any of it.** The harness runs on our machines, on consenting
panel data collected for that purpose.

### The browser-PWA constraint — what is structurally impossible, not merely hard

| Capability | Status | Evidence |
|---|---|---|
| **Camera intrinsics / focal length** | **Impossible. A hole in the standard, not an implementation gap.** The strings `focalLength` and `intrinsic` do not appear anywhere in the Media Capture and Streams spec; the inherent-constrainable-property list is exactly `deviceId`, `facingMode`, `groupId` | Primary-source negative check, w3.org/TR/mediacapture-streams/, fetched and searched 2026-08-28 |
| **RAW** | Absent from the web platform entirely | [`../expansion/gapfill/ISP_RADIOMETRIC_PROVENANCE.md`](../expansion/gapfill/ISP_RADIOMETRIC_PROVENANCE.md) |
| **AE / AWB / AF lock** | Chromium: available via Image Capture API (Chrome 59+). **Safari: 18.4+ only, and constraint-level parity with Chrome is UNVERIFIED.** Firefox 35 behind a disabled-by-default pref. On iOS Safari, `getCapabilities` omits even zoom and torch | MDN `browser-compat-data/api/ImageCapture.json`, raw JSON, 2026-08-28 |
| **Depth** | WebXR Depth Sensing is `version_added: false` on Safari desktop, Safari iOS, Firefox, **and Android WebView** (crbug.com/40652382) — so an installed Android PWA does not get it either. Chrome-for-Android only, marked `experimental`, and it requires an exclusive `immersive-ar` session incompatible with a normal camera-preview screen | Raw compat-data JSON, 2026-08-28 |
| **Frame-synchronised IMU** | No standard way to know the phone's orientation at the instant a specific video frame was captured — forecloses browser-side VIO of ARKit/ARCore quality | [`../capabilities/capture/CAPTURE.md`](../capabilities/capture/CAPTURE.md) §3.20 |
| **Storage Buckets** | Chromium 122+, Chrome-only, experimental. No Safari/Firefox position found | [`../expansion/gapfill/DATA_DURABILITY_AND_RECOVERY.md`](../expansion/gapfill/DATA_DURABILITY_AND_RECOVERY.md) |
| **File System Access API** | Not supported on iOS Safari; only OPFS. Use `Blob` + `<a download>` + `<input type=file>` for export/import — works everywhere | MDN, caniuse |
| **OS keychain for an arbitrary secret** | No cross-browser API found outside the WebAuthn/passkey path; treated as absent on absence of evidence, not documented non-existence | Same |

### The honest platform-tier fork

**Say this out loud rather than papering over it.**

- **Tier 0 — browser PWA (today, everyone):** in-frame card + a *global* CCM, with an
  uncontrolled ISP in front of it and **zero photometric control on iOS Safari**. No
  intrinsics, no RAW, no depth. All geometric claims are ratio-first; absolute centimetres
  require the in-frame card and carry the residual honestly.
- **Tier 1 — native Android:** Camera2 with `MANUAL_SENSOR` + `MANUAL_POST_PROCESSING` +
  RAW where present (AE/AWB/AF off with explicit values, `TONEMAP_MODE=GAMMA_VALUE`,
  `EDGE_MODE=OFF`, `NOISE_REDUCTION_MODE=OFF`, `CONTROL_SCENE_MODE=DISABLED`). CameraX 1.5
  (13 Nov 2025) added `OUTPUT_FORMAT_RAW_JPEG` for paired linear+processed capture of the
  same photons — free per-device ISP self-characterisation. Note `LENS_INTRINSIC_CALIBRATION`
  is documented nullable on many devices: opportunistic bonus, never a required input.
- **Tier 2 — native iOS:** a **single physical** `AVCaptureDevice` (never
  `.builtInTripleCamera` — Apple documents that locks break on camera hand-off),
  `lockForConfiguration`, `.custom` exposure, and critically
  `photoQualityPrioritization = .speed`, which Apple's own header says is *required* for ISO
  and `exposureDuration` to be honoured. Then choose **Constant Color** (iOS 18+/iPhone 14+,
  ambient-independent flash colour with a per-pixel confidence map) **or** Bayer RAW — they
  are mutually exclusive. **Record which path produced each sample and never mix paths in one
  trend line.** LiDAR `sceneDepth` and `VNDetectHumanBodyPose3DRequest` become available; note
  the latter returns a fixed **1.8 m reference height** unless `heightEstimation == .measured`,
  which requires a LiDAR-backed capture session — on every non-Pro iPhone and every
  photo-library input, the absolute metres are fiction.

There is no honest way to present Tier 0 and Tier 2 numbers as the same instrument. Record
the achieved control tier in the provenance record and segment series at tier changes.

---

## 13. Data durability, crypto, storage

| Field | Selection |
|---|---|
| **What we use** | IndexedDB via a thin in-repo `idb`-shaped wrapper (or `idb@8.0.3`, ISC), WebCrypto `SubtleCrypto` (AES-GCM + PBKDF2/Argon2-shaped KDF) written in-repo, `navigator.storage.persist()` called on vault creation with the granted/denied result stored as **first-class app state**, `navigator.storage.estimate()` instrumented against quota, and encrypted export/import via `Blob` + `<a download>`. |
| **The hard gate** | **Home Screen / Add to Home Screen installation is an onboarding prerequisite, explained in durability terms, not engagement terms.** Safari deletes *all* script-writable storage after seven days of Safari use without interaction; Home-Screen web apps are exempt because they are "not part of Safari" `[vendor]` webkit.org/blog/10218/. But **WebKit bug 209563 (status NEW, last activity 2025-07-24) carries an open, unresolved report — comment 12, 2023-10-27 — that `persist()` does NOT reliably stop the 7-day wipe in a plain Safari tab.** So `persist()` is necessary and likely insufficient; installation is the only source-confirmed mitigation. |
| **Selected over** | Adding a crypto dependency at all. Every candidate wrapper (`web-crypto-storage`, `secure-webstore`, `keystore-idb`) is small enough to vendor and read fully, which for a no-egress product is the *correct* posture: smaller trusted computing base, no transitive supply-chain surface. The ecosystem sweep found nothing that improves on rolling a thin AES-GCM/IndexedDB wrapper ourselves. |
| **Recovery** | A locally-generated recovery code at vault creation with a **forced "where did you save it" acknowledgement**, not a bare checkbox — only **14.8%** of E2EE users save a second copy, and ~12% falsely believe the provider can restore access `[paper]` Höltervennhoff et al., USENIX Security 2024, n=281. **Do not wire recovery to biometrics**: the privacy persona's finding is that biometric unlock regresses legal defensibility against compelled access. WebAuthn PRF passkey unlock may be an *optional convenience layer over* the passphrase, never the sole key source — Apple does not pass PRF extension data to external authenticators on iOS/iPadOS Safari. **No Shamir/social recovery in v1**: Bitwarden's multi-year unshipped community proposal for the same feature is evidence of real implementation difficulty. |
| **Sizing** | ~3.9 GB for a 5-year weekly history at 3 photos/session × 5 MB; ~58 GB under heavy daily use. Both are arithmetic inferences from stated cadence, not measured from the pipeline's real output. Quota is not binding at weekly cadence and is currently unmonitored. |
| **Unsolved** | Whether WebKit 209563 was fixed after 2025-07-24 (no closing changelog found). Whether an installed-but-rarely-opened Home Screen app is truly immune — WebKit's own phrasing is *"we do not expect"*, which stops short of a guarantee. No population base rate exists anywhere for "what fraction of E2EE users eventually lose access." |

---

## 14. Patent-derived stack constraints

These are architecture constraints, not footnotes. Route the underlying dossier to counsel
on a privileged track — [`../patents/FREEDOM_TO_OPERATE_SURVEY.md`](../patents/FREEDOM_TO_OPERATE_SURVEY.md) — and note
that documented knowledge of patents is an element of willful and induced infringement, so
the file itself creates exposure.

| Constraint | Source |
|---|---|
| **Hold the line on single-modality RGB, ambient light.** Cross-polarised filters, flash/no-flash pairs, IR/UV channels, TrueDepth-alongside-RGB, or a lighting accessory each turn a dormant Canfield claim live. **This trades directly against the clinical finding that cross-polarisation is the standard — make that trade explicitly.** | Canfield EP3286695B1 claim 1 requires images that *"differ in imaging modality"*; US8218862B2 needs controlled illumination |
| **The escape hatch may already be gone in the US.** Canfield's US sibling **US9996923B2** replaces "differ in imaging modality" with *"differ in at least one of a time, a device, a field of view, a scale, an illumination and a modality"* — two RGB photos weeks apart satisfy it **by definition**. Expiry 2036-08-03, priority 2015-04-24, **active**. This is the broadest longitudinal skin-tracking claim in the thicket and it is live against us in the US. | patents.google.com/patent/US9996923B2, accessed 2026-08-28 |
| **Do not display feature correspondence to the user.** US9996923B2 claim 1 requires *displaying an indication of the correspondence*. Reporting only a scalar and its trend is the strongest remaining escape — and it is the one place the patent landscape argues for a worse UX. | Same |
| **No CNN + 3D-model + refine-and-re-run loop.** Adopting SMPL-style model fitting costs a Max Planck licence *and* our distance from Amazon's claim. | Amazon US11861860B2 claim 1 |
| **Stay a measurement instrument. No meal plans, calorie limits, exercise prescriptions.** Amazon's claims concentrate in the coaching elements, and the same restraint independently keeps us inside FDA's general-wellness policy. Two different kinds of safety from one boundary is a strong signal it is the right one. | Amazon US12004871B1, US12141924B1 |
| **Capture guidance = burst + retrospective best-frame selection + an un-retargeted overlay of the user's own prior contour.** Not retarget-and-auto-capture-on-alignment. Avoids two limitations of Adobe US11509819B2 (expiry 2041-01-19) and is independently better under both product principles. | patents.google.com |
| **Never ship cloud sync.** It is the single feature that moves us from categorically-outside to arguably-inside the entire ARANZ server-limitation genus — both US10013527B2 and US11923073B2 claim 1 require transmission to a remote server, remote storage, and a web-based interface. Record this as a **second, independent** cost alongside the privacy cost. | Same |
| **Prefer continuous area/intensity measures over lesion counts.** US11244456B2 pins a count-based severity score to a specific classical chain (hue normalisation → morphological open/close → iterative thresholding → averaged composite). Keep an engineering do-not-implement list seeded with that chain, next to the code. Counts are independently less longitudinally sensitive anyway — a lesion shrinking 30% does not change the count. | patents.google.com, expiry 2038-11-15 |
| **Corrections to the corpus** | **US 12,014,484 is Sandia thermographic-phosphor DIC (temperature measurement) — wrong field. Strike it from the watch list.** **US 10,555,697** (MIT, DIC for skin strain) claim 1 requires an applied *"unique surface pattern"*, 3D correlation, and lines-of-non-extension — 2D DIC on unmarked skin appears outside it. Downgrade. General lesson: every number on a watch list must be confirmed by reading its title and claim 1 once. |

---

## 15. Composition slots, filled

| Slot | Answer |
|---|---|
| **BEST MONOLITHIC** | **None exists that is licence-clean, and that is the finding.** Every single-model "photo in, measurements out" system — Sapiens, the SMPL-derived HMR family, DensePose — is non-commercial or SMPL-tainted. The monolithic option is foreclosed by *licensing*, not by technology. The closest technically-viable monolith, SAM 3D Body → MHR mesh → landmark-plane circumference, is defeated on the merits by §0 item 1 before licensing is even reached. |
| **BEST COMPOSED — the recommendation** | MediaPipe (landmarks + coarse segmentation) + SAM 2.1-tiny (point-prompted masks) + DINOv2 ViT-S/14 (coarse anchor, ±3 cm, honestly labelled) + OpenCV.js (reference-card detection, blur gate, classical measurement) + in-frame ID-1 card re-derived every session + per-user unbiased template + Gryphon N=5 trimmed capture + `FIELD`-then-reduce direct change estimation + in-repo TypeScript inference, all on ONNX Runtime Web WASM. **Every component Apache-2.0 or MIT, code and weights verified separately, no attribution strings in the UI, no gated downloads, no custom licence review, and express patent grants from Google and Meta via Apache-2.0 §3.** |
| **BEST COMMERCIAL MVP** | The identical stack. There is no commercial SDK worth buying that does not also import a patent relationship with a competitor and break zero-egress — the vendors with the best SDKs (Bodygram, 3DLOOK, Styku, ZOZO) are precisely the parties holding the patents. See [`BUILD_VS_BUY.md`](./BUILD_VS_BUY.md) §3. |
| **BEST OPEN SELF-HOSTED** | Also the identical stack — the architecture is already self-hosted in the strongest sense. The *separate* self-hosted artefact is the offline validation harness (§12), which never touches user data. |
| **BEST MOBILE** | Tier-forked, deliberately (§12). Browser: the composed stack, WASM-first. Native iOS: add a single physical `AVCaptureDevice` with locks and `.speed`, LiDAR `sceneDepth` where present, `VNGeneratePersonInstanceMaskRequest`, and Constant Color **or** RAW (never both, never mixed). Native Android: Camera2 `MANUAL_SENSOR`/`MANUAL_POST_PROCESSING`/RAW where present, ML Kit as the cross-platform pose/segmentation layer. **Do not build an abstraction that hides these platform differences from the uncertainty code — that code needs to know.** |

---

## 16. Adoption order

Ranked by leverage per unit of effort, not by novelty.

1. **Schema (§1).** Days. Gates registration, compiler, statistics and capture simultaneously. `Target` UID, `Scalar` as a record, UCUM units, `Datum` with `builtFrom` and the R2 check, the 5-valued `Verdict`.
2. **Provenance fields (§8).** Days, and it must happen **before there is history to migrate**. Without them, the corpus's own proposed drift detection is unimplementable.
3. **In-frame reference every session (§6)** and **`navigator.storage.persist()` + Home-Screen gate (§13).** Days each. One fixes the largest live measurement defect; the other fixes the only defect that can silently destroy the product.
4. **Gryphon N=5 trimmed capture + the quality gate (§9).** Days. Best information-per-friction trade in the corpus: 1/121 → 118/121 ISO tolerances.
5. **The repeatability probe.** Weeks of calendar time, days of code. **Everything downstream is an assertion until it runs.** Design already specified: ≥30 subjects × ≥5 within-session repeats × ≥2 same-day sessions with full repositioning ([`../datasets/DATASETS_AND_BENCHMARKS.md`](../datasets/DATASETS_AND_BENCHMARKS.md)). No public dataset supports it; nobody else has the number, including the $100k clinical booth.
6. **`src/domain/inference.ts` (§10)** and the readout rewrite so that **no template can fire without a CI that excludes zero.** This inverts the current failure mode: today the templates are constrained and the numbers are not.
7. **Per-user unbiased template (§7).** Weeks. The one nuisance where existing technology gives a complete answer, for free, by architecture. Not fixing it is indefensible.
8. **Anatomical-landmark bands replacing height-fraction bands.** `DEFAULT_BANDS = { waist: [0.4, 0.5] }` couples the measurement plane to total pixel height, so **17.9 mm of diurnal stature loss migrates the waist band ~17 mm along the torso between morning and evening**, with no bodily change whatsoever. Add heel-pad compression (up to 8.9 mm) and any camera-distance change and the band position is the dominant error term, not the width measurement.
9. **The measurand catalogue.** Quarters. This is the actual IP and no amount of LLM cleverness substitutes for writing it carefully.

---

## 17. Where this stack is weakest

Stated plainly, in order, because the corpus is emphatic that a good bibliography and a
product that lies about what it can see are compatible.

1. **Radiometric/ISP provenance (§8).** Lowest saturation in the corpus, opened by one persona, and a targeted search found no literature at all on HDR/fusion/auto-WB/beauty-mode bias in quantitative clinical imaging. It is also the mechanism most likely to produce a phantom trend, and it is invisible from every other layer.
2. **Cross-session correspondence (§7).** The accuracy budget lives here by the body dossier's own admission, and the state of the art on our flagship capability is an open 2026 research problem.
3. **Every σ in §10.** We have four axes' worth of framework and zero within-subject biological-variation coefficients. The EFLM/Westgard databases were confirmed to contain **zero** anthropometric or skin-colour measurands — a real negative, not a 403. For erythema/melanin index and acne lesion count, **no published day-to-day CV exists anywhere, clinical reference instruments included**, across five independent search angles.
4. **The absent gate.** There is no code and no CI check anywhere in this project that compares a user-facing sentence against the uncertainty its own dossier says is available. Building that gate is worth more than the next ten dossiers, and it is the natural home for the perceptibility threshold, the no-baseline-of-one invariant, the provenance fields, and the readout-encoding evidence. **It is the one piece of infrastructure that turns findings into commits.**
