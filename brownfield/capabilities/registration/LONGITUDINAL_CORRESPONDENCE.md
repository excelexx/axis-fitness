# Capability dossier — REGISTRATION: longitudinal correspondence and canonicalisation


> **Added 2026-08-31, and not folded into the text below.** **12 repositories** and **4 papers** were catalogued against this capability and are *not* discussed anywhere in this dossier. They are in [`../../reports/SOURCE_CATALOG.json`](../../reports/SOURCE_CATALOG.json) (filter on `capability`), tabulated in `reports/CAPABILITY_MATRIX.md` §19, and synthesised in [`../../reports/BROWNFIELD_EXPANSION_2026-08-31.md`](../../reports/BROWNFIELD_EXPANSION_2026-08-31.md).
>
> Every one carries `NOT MEASURED` for repeatability, and the paper rows record that the full text was not read. Treat them as a verified reading list, not as evidence.
>
> Worth looking at first: `zju3dv/LoFTR`, `matejak/imreg_dft`.

- **Area:** `registration`
- **Compiled:** 2026-08-28
- **Status:** mapping pass complete. No repos cloned, no weights downloaded.
- **Formal problem:** convert observation `I_t` into a canonicalised physical state `Z_t`
  such that `Z_t2 − Z_t1` is REAL change and not nuisance variation.

> **Read this first.** The single most important finding in this dossier is negative
> and it is in §5.1. Every headline "longitudinal lesion tracking" number in the
> computer-vision literature — 89.9% at 10 mm, 4.8 mm mean geodesic error, 98.2%
> matching accuracy — is measured on **two scans of the same person taken in the same
> session, minutes apart, on the same 46-camera rig, differing only in pose.** The
> authors of both leading papers say so themselves, in print. The genuine
> across-weeks evidence base for putting the same physical point back in the same
> place is **34 lesions in 3 subjects**. That is the entire published record.

---

## 1. Scope

This dossier covers the machinery that makes a longitudinal comparison *valid*:
establishing that a measurement at t2 refers to the same physical target as the
measurement at t1, and removing nuisance variation before differencing. Concretely:
rigid/affine/deformable image registration; unbiased within-subject (personalised)
template estimation and the statistical reason it matters; mesh and surface
correspondence (template fitting, non-rigid ICP, functional maps, dense surface
embeddings, UV canonical coordinate systems); the dermatology lesion-correspondence
literature, which is the closest existing analogue to "track this exact patch of my
left forearm"; expression/pose neutralisation for faces; and cross-device
normalisation. It also enumerates the physiological and instrumental nuisance
variables and classifies each as *factorable*, *protocol-controlled*, or
*statistically modelled* (§5.2).

**Explicitly NOT covered here**, to avoid duplicating neighbouring dossiers:

- How to *acquire* geometry at all (monocular depth, photogrammetry, sparse-view
  reconstruction, LiDAR/TrueDepth) → `capabilities/depth`, `capabilities/capture`.
- Foreground/subject extraction → `capabilities/segmentation`.
- Body shape/measurement estimation itself (SMPL fitting for *measurement*, as
  opposed to SMPL UV as a *coordinate system*) → `capabilities/body`.
- Face landmarking as a *metric* source → `capabilities/face`. I cover MediaPipe and
  FLAME here only in their role as canonical coordinate frames.
- Lesion *detection* and *classification* → `capabilities/skin`. I cover lesion
  *correspondence* only.
- The statistics of trend estimation once `Z_t` exists (change-point detection,
  mixed models, smallest detectable change arithmetic) → `capabilities/statistics`.
  I supply the *inputs* to that dossier (measured LoA, TEM, ICC) but do not model.

One deliberate overlap: the SMPL/SMPL-X licence trap is restated here in full even
though `capabilities/body` will also hit it, because the registration surface is
where it does the most damage — SMPL is not merely a shape model here, it is the
*canonical coordinate system* that four separate candidates silently depend on.

---

## 2. Candidate table

| Name | Kind | Input | Output | Platform | License (code / weights) | Maintained | Verdict |
|---|---|---|---|---|---|---|---|
| Unbiased within-subject template (FreeSurfer longitudinal design) | paper-only (pattern) | ≥2 observations of one subject | bias-free per-timepoint estimates | any | n/a (method) / n/a | canonical since 2012, still standard | **ADOPT** (as architecture) |
| MediaPipe Face Landmarker + Face Geometry | os-api / oss-model | 1 RGB frame | 478 landmarks, canonical-face-model pose + metric mesh | browser, ios, android | Apache-2.0 / Apache-2.0 | active (push 2026-08-28) | **TRIAL** |
| FLAME 2023 **Open** | oss-model | fitted params | canonical head topology + UV | any | code varies / **CC-BY-4.0** | released 2025-11 | **TRIAL** |
| elastix (+ ITK / SimpleITK) | oss-repo | 2 images | rigid/affine/B-spline FFD deformation field | server-cpu, wasm-possible | Apache-2.0 / n/a | active (push 2026-08-24) | **TRIAL** |
| ANTs / ANTsPy (SyN) | oss-repo | 2 images | diffeomorphic deformation field | server-cpu | Apache-2.0 / n/a | active (push 2026-08-28, v2.6.5) | **TRIAL** |
| Template flow-field lesion correspondence (Huang et al.) | paper-only | 2 textured meshes | dense surface correspondence | server-gpu | n/a / n/a | 2026 MedIA | **ASSESS** |
| VoxelMorph | oss-repo + oss-model | 2 volumes | learned deformation field | server-gpu | Apache-2.0 / brain-MRI weights, not ours | active (push 2026-08-17) | **ASSESS** |
| DensePose CSE (detectron2) | oss-model | 1 RGB frame | per-pixel embedding → SMPL vertex | server-gpu | Apache-2.0 / **weights fine, mesh asset is SMPL-derived** | active (push 2026-08-19) | **ASSESS** |
| Skin3D annotations + 3DBodyTex | dataset | — | 25k lesion annotations | — | CC-BY-NC-ND (manuscript) / 3DBodyTex **research-only, signed agreement** | 2025-08 | **ASSESS** (eval only) |
| SMPL / SMPL-X / SMPL+H UV space | oss-model | — | canonical body surface parameterisation | any | code MIT-ish / **non-commercial, viral training clause** | model stable; licensing in flux | **HOLD** |
| NICP / NSR | oss-repo | point cloud | SMPL-registered mesh | server-gpu | **no LICENSE file** / requires SMPL+H | stale (push 2024-12-12, 47★) | **HOLD** |
| DiffusionNet / functional maps | oss-repo | 2 meshes | canonical embedding correspondence | server-gpu | MIT / n/a | **stale (push 2022-08-08)** | **HOLD** |
| Canfield VECTRA WB360 | commercial-sdk | patient in a 46-pod booth | 3D mesh + lesion map + markerless tracking | clinic hardware | proprietary / proprietary | active commercial | **REJECT** |
| Naive 3D Euclidean nearest-vertex matching | paper-only (baseline) | 2 meshes | point pairs | any | n/a | n/a | **REJECT** |

---

## 3. Per-candidate detail

### 3.1 Unbiased within-subject template — the FreeSurfer longitudinal design — **ADOPT**

This is not a package to install. It is a *processing architecture*, and it is the
single most transferable thing in this entire dossier. I am ranking it ADOPT because
the pattern is free, proven, and directly addresses the failure mode the product
brief names as fatal.

- Canonical source: Reuter M, Schmansky NJ, Rosas HD, Fischl B. "Within-subject
  template estimation for unbiased longitudinal image analysis." *NeuroImage*
  61(4):1402–1418, 2012. PDF at
  `https://ftp.nmr.mgh.harvard.edu/pub/articles/2012/2012_-_Reuter_et_al._-_NeuroImage.pdf`
- Accessed 2026-08-28. ~1,950 citations.
- Implementation reference: FreeSurfer `recon-all -base` / `-long`,
  `https://surfer.nmr.mgh.harvard.edu/fswiki/LongitudinalProcessing`, accessed 2026-08-28.

**What it does and why.** Three stages. (1) Process every timepoint independently.
(2) Build an *unbiased within-subject template* — a robust median image formed by
iteratively co-registering **all** timepoints to their own running median, using only
rigid transforms, with symmetric resampling so no timepoint is privileged. (3)
Re-process every timepoint, each one initialised from the *template*, never from
another timepoint and never from the baseline.

**The bias it exists to kill.** The paper's core empirical result: initialising
timepoint 2 from timepoint 1 (`[BASE1]`) and vice-versa (`[BASE2]`) produces
*systematically different* symmetrised percent volume change, significant at p<0.001
in a Wilcoxon signed-rank test on several structures — whereas their symmetric method
run in forward and reverse order shows no such bias [paper, Reuter 2012 Fig. 4]. The
paper is blunt that the obvious partial fix is insufficient: *removing only
interpolation asymmetries is not enough to remove processing bias — all inputs must
be treated identically* [paper]. It also names the reason this is so dangerous:
bias "often goes unnoticed, due to large measurement noise, imprecise methods, small
sample sizes", and *absence of bias cannot be proven by failing to find it* [paper].

**Quantified payoff (this is the number that justifies the architecture):**

- REPEATABILITY: test–retest ICC across 16 subcortical structures rose from mean
  **0.853 (SD 0.062)** with independent cross-sectional processing to mean **0.927
  (SD 0.034)** with longitudinal processing; a second column of the same table gives
  0.859 → 0.942 [paper, Reuter 2012 Table]. Same scanner, same subjects, same
  acquisition variability — the *only* thing that changed is the processing
  architecture.
- Sample-size consequence: to reach the same statistical power at the same p for the
  same effect size, the longitudinal stream needs **under 40% of the subjects** in
  most regions [paper, Reuter 2012 Fig. 10]. Equivalently — and this is the framing
  that matters for us — **the same reduction applies to the number of timepoints**
  when subject count and within-subject variance are held constant.

**What portion of OUR product this eliminates.** It eliminates the entire class of
"the app told me my waist shrank but actually the segmentation initialised
differently today". Restated for Axis: *never* register scan N to scan N−1, and
*never* treat the first scan as the reference. Maintain a per-user, per-target
canonical template, rebuild it as observations accumulate, and register every
observation — including the ones already processed — to the current template. This
also means a new observation can *retroactively improve* old estimates, which is a
genuine product feature ("your history got sharper") and not just hygiene.

**What remains unsolved after it.** Reuter's setting is 1 mm isotropic 3D MRI of a
rigid skull with a fixed head size. We have monocular RGB of a deformable body with a
free camera. The *pattern* transfers; none of the *numbers* do. Also note the
sharpest warning: over-regularisation toward the template can bias change toward
zero, i.e. suppress the very signal we sell. Reuter chose to accept slightly more
variance rather than risk underestimating change — we should copy that preference.
And FreeSurfer explicitly warns: *do not compare against the template itself*, it is
"merely a blurry guess" used only for initialisation [FreeSurfer wiki].

- Capture friction added: **zero** — it is a change in how observations are combined.
- Cost: recomputation. Rebuilding a template on each new scan is O(N) per scan,
  O(N²) over a history. Cheap for N≈100 daily scans; needs care at N≈1000.
- Licence: the method is a published algorithm, not a licensed artefact. Separately,
  the FreeSurfer *implementation* licence (v1.0, Feb 2011) is unusually permissive
  for an academic package — it grants a royalty-free, non-exclusive licence **with
  right to sublicense**, and expressly includes the right to "incorporate the
  Software into proprietary programs" [verified from
  `raw.githubusercontent.com/freesurfer/freesurfer/dev/LICENSE.txt`, accessed
  2026-08-28]. We would not ship FreeSurfer (it is brain MRI, Linux/macOS, huge), but
  it is worth recording that reading its source is not a contamination risk.

---

### 3.2 MediaPipe Face Landmarker + Face Geometry — **TRIAL**

- `https://developers.google.com/edge/mediapipe/solutions/vision/face_landmarker`,
  accessed 2026-08-28. Repo `google-ai-edge/mediapipe`, 36,759★, last push
  2026-08-28, 549 open issues, **Apache-2.0** (code and published task bundles).
  PyPI `mediapipe` 1.0.1, licence "Apache 2.0" (accessed 2026-08-28).
- Outputs **478** 3D landmarks, **52** blendshape scores, and a facial transformation
  matrix, toggled by `output_face_blendshapes` / `output_facial_transformation_matrixes`.
  Web/JS, Android, Python all documented.

**Why it belongs in a *registration* dossier and not just `capabilities/face`.** The
Face Geometry module is a canonicalisation engine, not just a landmarker. Per the
MediaPipe docs (`docs/solutions/face_mesh.md`, read from the repo raw file,
accessed 2026-08-28): it "establishes a metric 3D space", defines a static
**Canonical Face Model**, and estimates a transform that is "a linear map from the
canonical face model into the runtime" landmark set. That is exactly a Procrustes
alignment to a fixed template — a per-frame rigid+scale canonicalisation, free, on
device, in the browser, under Apache-2.0. Our prototype currently has nothing of the
kind.

**The critical caveat, and it cuts both ways.** The docs state that "the scale of the
canonical face model defines the metric units". So MediaPipe's metric space is metric
*only up to the assumption that the user's head is the canonical size*. Consequences:

- Cross-person absolute millimetres are wrong by whatever that person's head-size
  ratio is. Irrelevant to us — we never compare across people.
- Within one person the assumption is **constant**, so it is exactly the "estimate =
  truth + 2 cm, stable" case the brief blesses. Good.
- **But**: if the fitted similarity transform is free to absorb scale, then any real
  change that looks like uniform scale (facial swelling, weight change in the cheeks)
  can be silently soaked up by the scale parameter and cancelled. [inference] This is
  a concrete design hazard: for face metrics we should estimate the canonicalising
  transform from a *rigid subset* of landmarks that we believe does not change
  (inner canthi, nasion, tragion) and then measure the soft-tissue landmarks in that
  fixed frame — rather than letting a whole-face Procrustes fit absorb the signal.

- REPEATABILITY: **no published data found.** MediaPipe publishes no landmark
  repeatability, no test-retest, no jitter figure, and the Face Landmarker guide
  contains no accuracy numbers at all (verified against the live doc, 2026-08-28).
  This absence is itself a finding: the most widely deployed face-landmark system in
  the world ships without a stability spec. We would have to measure it ourselves
  (§7, gap G4).
- Model size / latency: not stated in the guide. [inference] From the on-device Web
  deployment target, expect single-digit-MB bundles and real-time performance on a
  mid-range phone; must be measured, not assumed.
- Known failure modes: expression is not removed — blendshapes *describe* expression
  but the landmark positions still move with it; occlusion by hair/glasses; extreme
  yaw; and the perioral region is the least reliable area across every 3D facial
  modality studied (§5.1).
- Capture friction: **one frame, no hardware, passive.** Best friction profile of any
  candidate in this dossier.
- Eliminates for us: per-frame face canonicalisation and a stable ROI definition for
  "eye bags", "jawline swelling", "hairline". Our current `src/analysis/face.ts`
  gates on YCbCr skin and counts blobs in a high-passed redness image with **no face
  frame at all** — meaning a 5° head turn changes which pixels are in the zone.
- Remains unsolved: expression neutralisation, metric scale, and cross-session
  colour.

---

### 3.3 FLAME 2023 **Open** — **TRIAL** — *the licence-clean canonical head*

- `https://flame.is.tue.mpg.de/`, accessed 2026-08-28.
- The site records a released "FLAME 2023 Open Model" carrying an **Open Source
  License (CC-BY-4.0)**, and states that previous versions are available only for
  non-commercial research purposes [verified on the FLAME landing page,
  2026-08-28].

**Why this matters disproportionately.** Every other statistical human model from
this lab — SMPL, SMPL-X, SMPL+H, STAR, and earlier FLAME — is non-commercial (§3.8).
FLAME 2023 Open is the one member of the family that appears to have been released
under a genuinely permissive licence. If that holds, it gives us a commercially
usable **canonical head topology and UV parameterisation**: a fixed surface
coordinate system in which "the patch under my left eye" has a stable address across
sessions, independent of pose and camera.

- **UNVERIFIED / verify before building on it:** I confirmed the CC-BY-4.0 statement
  on the model landing page but did **not** complete the gated download flow, so I
  have not read the licence text that actually ships with the FLAME 2023 Open file.
  The site separately notes the FLAME **texture space** is CC BY-NC-SA 4.0 and much
  of the surrounding *code* is non-commercial. Do not assume the open licence extends
  past the 2023 Open geometry model itself. This is the highest-value licence
  verification task in the whole dossier (§7, gap G6).
- REPEATABILITY: **no published data found** for session-to-session stability of
  fitted FLAME identity parameters.
- Capture friction: none of its own; it is a target topology, fitted from whatever
  the face pipeline produces.

**Expression-invariant identity — the honest state of play.** 3DMMs including FLAME
factor shape into identity and expression subspaces, and a body of recent work exists
specifically because identity and expression coefficients *leak into each other*,
producing unstable identity estimates. One study reports that reconstruction was
closest to the input in identity space in 77.2% of cases — a similarity-preservation
statistic, not a repeatability one [paper; note this is a weak proxy and I am
labelling it as such]. I found **no study that fits a 3DMM to the same person on two
occasions weeks apart and reports the mm or parameter-space drift of the identity
subspace.** For a product whose thesis is "neutralise the expression, measure the
face underneath", that is a load-bearing hole (§7, gap G3).

---

### 3.4 elastix (+ ITK / SimpleITK) — **TRIAL**

- `SuperElastix/elastix`: 582★, last push **2026-08-24**, 88 open issues,
  **Apache-2.0**. `InsightSoftwareConsortium/ITK`: 1,648★, last push 2026-08-28,
  Apache-2.0. PyPI `SimpleITK` 2.5.6, Apache. (All via GitHub/PyPI API, 2026-08-28.)
- Note elastix's release *tags* are stale-looking (`version-WBIR2014@…`) while the
  default branch is committed to weekly — judge it by push date, not tags.

Twenty-plus years of production intensity-based registration: rigid, affine,
B-spline free-form deformation, with a mature multi-resolution/multi-metric parameter
system (mutual information, normalised correlation) and a large public parameter-file
database. Apache-2.0 all the way down, no weights, no model licence, no trap.

**Our actual use case for it is smaller and better than "register two bodies".** For
the "track this exact patch of my left forearm" question, the honest pipeline is: get
approximately the same framing (pose-guided capture), then run a **2D deformable
registration of the skin texture itself** — the patch has its own moles, freckles and
pores, which is a far richer and more person-specific signal than body silhouette.
Registering a 400×400 skin crop with an affine + coarse B-spline model is cheap,
deterministic, needs no learned weights, and is exactly what elastix is built for.

- REPEATABILITY: no published data found *for skin texture patches*. The medical
  literature reports registration accuracy on CT/MRI, which does not transfer.
- Latency: [inference] a 2D affine + B-spline on a 400×400 crop is tens of
  milliseconds on CPU. The real question for Axis is whether we can compile a
  sufficient subset to WASM to stay inside the no-egress guard; ITK has WASM support
  but I did not verify the elastix subset builds. UNVERIFIED.
- Known failure modes: intensity-based metrics are defeated by illumination change —
  which is precisely our worst nuisance. Mitigation is to register on an
  illumination-invariant channel (gradient orientation, or a log-chromaticity
  representation), not raw luma.
- Capture friction: none beyond re-framing.
- Eliminates: within-patch correspondence for the skin/lesion questions. Does **not**
  solve *finding* the patch again on the body — that is the coarse stage (§3.6/§3.8).

### 3.5 ANTs / ANTsPy (SyN) — **TRIAL**

- `ANTsX/ANTs`: 1,497★, last push **2026-08-28**, 90 open issues, **Apache-2.0**,
  latest tag **v2.6.5**. `ANTsX/ANTsPy`: 881★, push 2026-08-19, Apache-2.0. PyPI
  `antspyx` 0.6.3, Apache-2.0. (GitHub/PyPI API, 2026-08-28.)

SyN (symmetric normalisation) is the diffeomorphic workhorse of medical imaging and,
importantly for us, ANTs is where much of the *unbiased template construction*
tooling lives (`antsMultivariateTemplateConstruction`). Reuter's paper explicitly
situates Avants et al.'s within-template work alongside its own, noting that related
efforts "aim primarily at removing only interpolation bias" [paper, Reuter 2012] —
i.e. ANTs gives us template machinery but Reuter gives us the stricter bias
discipline. Use both: ANTs' algorithms, Reuter's protocol.

- Verdict TRIAL rather than ADOPT purely on deployment: it is a heavyweight C++/Python
  stack aimed at server-side volumetric data, which is a poor fit for a browser-only,
  no-egress product. Value it as a **reference implementation and offline validation
  harness**, not as a shipping dependency.
- REPEATABILITY: extensive in the neuroimaging literature; none of it transfers to
  RGB skin/body. Recorded as `no published data found` *for our modality*.

### 3.6 Template flow-field lesion correspondence (Huang et al.) — **ASSESS**

This is the current state of the art for "same physical skin point, different scan",
and it is the source of the headline numbers in §5.1.

- Huang W-L, Xue M, Liu Z, Tashayyod D, Kang J, Gandjbakhche A, Kazhdan M, Armand M.
  "Revisiting Lesion Tracking in 3D Total Body Photography." arXiv:2412.07132v2
  (submitted 2024-12-10, rev. 2024-12-24); published *Medical Image Analysis*, 2026
  (PMID 41650794). Full PDF read 2026-08-28.
- Predecessor: Huang et al., "Skin Lesion Correspondence Localization in Total Body
  Photography", MICCAI 2023, arXiv:2307.09642.

**Method.** Map source and target textured meshes onto a shared **template** mesh
(not to each other), define source/target signals over the template domain, then
refine with a **surface optical flow** — a vector field advected over the template —
regularised to small magnitude. Lesion assignment is then a linear assignment problem
(Kuhn–Munkres) on the template. Lesions are represented in **barycentric coordinates**
rather than as nearest vertices, which is what makes it resolution-independent.

**Results — the numbers we actually care about (all [paper]):**

| Metric | DiffusionNet init | SMPL-NICP init | + their flow refinement |
|---|---|---|---|
| D_LP mean geodesic error, all lesion pairs (mm) | 31.6 (σ 28.5) | 16.2 (σ 12.2) | **4.9 (σ 8.4)** |
| D_SW subject-wise mean (mm) | 32 (σ 8.8) | 15.9 (σ 4) | **4.8 (σ 1.4)** |
| Success rate @10 mm (%) | 12 (σ 7) | 30.9 (σ 13.9) | **89.9 (σ 4.7)** |

Prior SOTA (their own MICCAI 2023 method) reached only **57% (σ 14)** at 10 mm.
Lesion *assignment* accuracy: 98.9% (entire), 98.2% (subjects with >200 lesions),
but only **80.4% on a "challenging-pose" subset**.

**Ablations worth stealing:**
- Texture signal alone → 14.4 mm. Lesion signal alone, or lesion+texture → 4.8 mm.
  *Sparse distinctive keypoints beat dense appearance.* Directly relevant: for a
  forearm patch, match the moles, don't match the pixels.
- Without small-magnitude regularisation → 15.84 mm; with → 4.8 mm. **The
  regulariser is worth 11 mm.** Trusting the coarse correspondence and only
  permitting a small correction is most of the win.
- Refinement helps a *good* initialisation far more than a bad one (+11.3 mm for
  SMPL-NICP vs +4.2 mm for DiffusionNet). Coarse-stage quality compounds.

**Failure modes (from the paper's own §5.4):** large non-isometric deformation around
chest/belly leaves pairs >50 mm apart; template registration can **flip left and
right legs**, destroying correspondence on whole limbs; distal extremities
(fingers/toes) are under-annotated and expected to degrade.

**Cost:** ~7 minutes per subject on a GPU workstation (4 min coarse correspondence,
20 s signal construction, 150 s surface optical flow, 1 s assignment). Not a
real-time on-device method as published.

**THE CAVEAT THAT DOMINATES EVERYTHING.** The evaluation is on 3DBodyTex, which
contains 200 subjects **in two poses**. The paper's own annotation description says
it takes an annotator ~15 minutes to label "one subject with 100 lesion pairs in two
poses (meshes)". And the conclusion states plainly that the method "needs to be
evaluated on longitudinal data with a longer duration that may include more
significant changes in skin conditions" [paper]. **4.8 mm is a pose-invariance
number measured within a single session on studio hardware. It is not a longitudinal
number.** Anyone citing it as "SOTA longitudinal correspondence error" is wrong.

- Licence: paper-only, no code release located as of 2026-08-28. Reimplementable, but
  the coarse stage as evaluated is SMPL-NICP → inherits §3.8/§3.9 licence problems
  unless we substitute a clean template.
- Capture friction: **studio 3D textured mesh.** Fails our friction test outright as
  an end-to-end system; adopt the *ideas* (template domain, barycentric coords,
  regularised flow, sparse-signal-over-dense-appearance), not the pipeline.

### 3.7 VoxelMorph — **ASSESS**

- `voxelmorph/voxelmorph`: 2,748★, last push **2026-08-17**, 156 open issues.
  Repo `LICENSE.md` is **Apache-2.0** (read directly, 2026-08-28). PyPI `voxelmorph`
  0.3.3 declares **MIT** — a metadata inconsistency; trust the repo file, and flag it
  if we ever vendor the package.
- Learned registration: a CNN predicts a dense deformation field in one forward pass
  instead of per-pair optimisation. The relevant property for us is speed
  (milliseconds vs minutes), which would make register-to-personal-template feasible
  on device.
- Published weights are 3D brain MRI. **Useless to us directly** — there is no
  pretrained RGB-skin or RGB-body equivalent. We would be training from scratch with
  no dataset (§7, gap G2).
- REPEATABILITY: no published test-retest data found for the property we need
  (stability of the predicted field across two acquisitions of the same subject).
  Learned registration has a specific hazard here: the network is a deterministic
  function of the input pair, so it is *repeatable given identical inputs* but has no
  guarantee of *smooth* behaviour as inputs vary — small illumination change can move
  the field discontinuously. Untested. [inference]
- Verdict ASSESS: right architecture, wrong weights, no data.

### 3.8 SMPL / SMPL-X UV space, and DensePose CSE — **HOLD / ASSESS** — *the trap*

**This is the canonical licence trap and it is worse than it looks.** Read the
verified terms before anyone designs around SMPL.

Verified from `raw.githubusercontent.com/vchoutas/smplx/main/LICENSE` and
`https://smpl-x.is.tue.mpg.de/modellicense.html`, both accessed 2026-08-28:

- Grant is "for the sole purpose of performing non-commercial scientific research,
  non-commercial education, or non-commercial artistic projects".
- "Any other use, in particular any use for commercial, pornographic, military, or
  surveillance, purposes is prohibited. This includes, without limitation,
  incorporation in a commercial product, use in a commercial service".
- **The viral clause:** the licence "also prohibits the use of the Software to train
  methods/algorithms/neural networks/etc. for commercial … use of any kind."
  So a model we train *using* SMPL is itself encumbered. This is the clause that
  kills the obvious workaround.
- "No Distribution … shall not be copied, shared, distributed, re-sold … except that
  you may make one copy for archive purposes only."
- Commercial contact: `smpl@max-planck-innovation.de`.
- Repo `vchoutas/smplx`: 2,686★, last push **2024-08-12** (stale), 134 open issues,
  GitHub reports licence as `NOASSERTION` — correctly, because it is a bespoke
  non-OSI licence.

**Licensing is in active flux — verify before relying on any 2025-era guidance.**
Epic Games announced acquisition of Meshcapade on 2026-02-18, with Meshcapade closing
in April 2026 and its team joining Epic's AI Research group. Reporting indicates
**Max Planck Innovation is now taking over SMPL commercial licensing directly**
[secondary sources: Max Planck Society / EurekAlert press releases and trade
coverage, accessed 2026-08-28 — labelled as press-release-and-trade-press, not
primary licence text]. The SMPL-X model licence page itself still names
Meshcapade.com as the commercial route, i.e. **the published licence text is stale
relative to the corporate reality.** Anyone negotiating should go to Max Planck
Innovation, not Meshcapade.

**The contamination surface is wider than the SMPL repo.** DensePose CSE looks clean
— `facebookresearch/detectron2` is 34,692★, pushed 2026-08-19, **Apache-2.0**, and
the CSE model zoo reports box AP 60.8–62.3, dp. AP GPS 64.3–65.6, and inference at
**0.051–0.074 s/image**. But I read
`projects/DensePose/densepose/data/meshes/builtin.py` directly (2026-08-28) and the
human mesh asset registered there is **`smpl_27554`**, downloaded from
`dl.fbaipublicfiles.com/densepose/meshes/`. The canonical surface that CSE embeds
into is SMPL-derived. Apache-2.0 code, SMPL-shaped canonical space. There is no
DensePose-specific LICENSE file in that project directory (404 at
`projects/DensePose/LICENSE`, checked 2026-08-28), so the asset's terms are
undocumented in-repo. **Treat any SMPL-topology UV space as encumbered until counsel
says otherwise.**

- Verdict: SMPL/SMPL-X **HOLD** (licence). DensePose CSE **ASSESS** — the *method*
  (per-pixel continuous embedding into a canonical surface, D=16, trained with
  single-vertex supervision rather than (i,u,v)) is exactly the right primitive, and
  it is reproducible on a **non-SMPL** template. That is the escape route.
- Capture friction: one RGB frame. Excellent. This is why the trap is painful — CSE
  is otherwise the best-fitting body-canonicalisation primitive in existence.
- REPEATABILITY: no published test-retest for CSE embeddings across sessions.

### 3.9 NICP / NSR — **HOLD**

- Paper: Marin R, Corona E, Pons-Moll G. "NICP: Neural ICP for 3D Human Registration
  at Scale." ECCV 2024, arXiv:2312.14024v3. Read 2026-08-28.
- Repo `riccardomarin/NICP`: **47★**, last push **2024-12-12**, 4 open issues,
  **no LICENSE file at all** (GitHub API reports licence `None`, 2026-08-28). Absent
  a licence, default copyright applies: no grant to use.
- The README instructs the user to register at `mano.is.tue.mpg.de` and download the
  **Extended SMPL+H model** into `support_data` — so it is doubly blocked (§3.8).
- Technically strong: self-supervised test-time refinement of a neural field,
  **3–4 s for NICP**, ~60 s for the full NSR pipeline on an RTX 3080 Ti; 20%/12%
  improvement on FAUST INTRA/INTER; +53% on SHREC19; works out of the box on Kinect,
  4D-scanner, RGB-D dome, static-booth, and even NeRF-from-phone-video inputs.
- Independently corroborated as a *good* coarse stage: Huang et al. measured
  SMPL-NICP at 16.2 mm mean geodesic error, the best initialisation they tested
  (§3.6).
- Verdict HOLD purely on licence + staleness. If we ever build a clean-room
  canonical body template, this is the algorithm to reimplement against it.

### 3.10 Skin3D annotations + 3DBodyTex — **ASSESS (evaluation only)**

- Zhao M, Kawahara J, Abhishek K, Shamanian S, Hamarneh G. "Skin3D: Detection and
  longitudinal tracking of pigmented skin lesions in 3D total-body textured meshes."
  *Medical Image Analysis* 77:102329, 2022. arXiv:2105.00374, read 2026-08-28.
  Repo `jeremykawahara/skin3d`: 13★, last push 2025-08-31, licence `NOASSERTION`.
  The manuscript version carries **CC-BY-NC-ND 4.0**.
- Underlying data: 3DBodyTex (Saint et al., 3DV 2018) — 400 scans, 200 subjects, two
  poses each. `https://cvi2.uni.lu/3dbodytexv1/` (accessed 2026-08-28) states access
  requires a **signed licence agreement** from the recipient *and* their institution's
  research administration director, and is **restricted to research purposes**. Not
  usable for commercial training. Usable as an internal benchmark only if we sign.

**Results [paper]:** matching accuracy 0.83 (σ 0.38) over the full longitudinal test
partition, longitudinal accuracy 0.50 (σ 0.38); on "prominent" lesion pairs, 0.88 and
0.71 with detection recall 0.96.

**The most useful single row in the paper** — geodesic vs Euclidean:

| α | Distance | Match Acc. | Long. Acc. |
|---|---|---|---|
| 1 | Euclidean | 0.44 | 0.27 |
| 0.5 | Euclidean | 0.31 | 0.19 |
| 1 | Geodesic | 0.75 | 0.45 |
| 0.5 | Geodesic | **0.83** | **0.50** |

Naive 3D Euclidean nearest-point matching **fails outright** (0.44) the moment pose
changes, because a point on the inner thigh is Euclidean-near a point on the other
thigh. Anatomical/geodesic correspondence is not an optimisation, it is a
prerequisite. This is why "naive Euclidean matching" is on the kill list.

**Same caveat as §3.6, stated by these authors too:** "the time between scans for each
subject was relatively short, whereas in clinical practice, there would likely be
months to years between scans, which would introduce further challenges such as
changing body types and skin appearances that are not expressed in this dataset"
[paper]. Two independent groups, same admission.

### 3.11 Canfield VECTRA WB360 — **REJECT** (documented for the competitive picture)

- `https://www.canfieldsci.com/imaging-systems/vectra-wb360-imaging-system/`,
  accessed 2026-08-28. **All figures below are [vendor].**
- Vendor claims: **46 stereo vision pods**; "instantaneously records the patient's
  entire exposed skin surface and body shape with a single capture"; "macro quality
  resolution"; "Markerless Tracking allows clinicians to more easily review changes
  between timepoints"; "Smart automation ensures standardization and
  reproducibility". **No numerical accuracy or repeatability figure is published on
  the product page.** No price disclosed.
- Independent counterweight — a 2025 JMIR Dermatology scoping review of the VECTRA
  WB360 literature (PMC12710984, read via Europe PMC full text, 2026-08-28):
  - The lesion visualiser and DEXI score "pose risks, including a significant increase
    in unnecessary excisions due to lower specificity", and dermatologists "remained
    superior" on specificity.
  - Nevus-count and DEXI tools "can only be used in clinical trials and are not yet
    validated for clinical application".
  - Practical cost: "The system takes up a great amount of space and needs specialized
    information technology management and maintenance, leading to a high cost."
  - 50% (74/149) of surveyed participants raised obstacles — privacy, cost, and lack
    of trust in detecting small lesions.
  - **Most telling for us:** apart from one 6-monthly 3-year study and one case
    report, "all other studies employed one-time imaging using the VECTRA WB360."
    Even the flagship commercial 3D TBP system has a mostly *cross-sectional*
    published record.
  - Declared conflict: the reviewing clinic owns and commercially uses the device.
- Verdict REJECT on friction, hardware and price. Recorded because it establishes the
  ceiling: a room-sized 46-camera rig, and *still* nobody has published a mm-level
  longitudinal correspondence error.

---

## 4. Compositions

- **BEST MONOLITHIC** — none exists, and that is the finding. There is no single
  system, open or commercial, that takes casual monocular photos weeks apart and
  returns a canonicalised, correspondence-verified state with an uncertainty
  estimate. The nearest monolith (VECTRA WB360) needs a room.
- **BEST COMPOSED** — *pose-guided recapture* → MediaPipe/segmentation coarse
  anatomical frame → **per-user unbiased template (Reuter architecture)** →
  regularised local refinement over the template domain (elastix 2D on skin texture;
  Huang-style small-magnitude flow for surfaces) → per-target uncertainty propagated
  into the trend. This is the recommended build.
- **BEST COMMERCIAL MVP** — MediaPipe Face Landmarker (Apache-2.0) for face targets +
  strict protocol control for body targets, shipping *ratios and relative change with
  explicit uncertainty* rather than absolute millimetres. Everything else in the
  commercial-clean set is either studio hardware or licence-blocked.
- **BEST OPEN SELF-HOSTED** — elastix/ITK + ANTs + the FreeSurfer template pattern.
  Fully Apache-2.0, no model weights, no non-commercial contamination anywhere. Slow
  and server-side, but this is the stack to build the *offline validation harness*
  on, which is what we actually need first.
- **BEST MOBILE** — MediaPipe (browser/iOS/Android, Apache-2.0) is the only candidate
  here that genuinely runs on device today. DensePose CSE at 0.051–0.074 s/image is
  server-GPU. Everything else is minutes per subject.

---

## 5. Longitudinal verdict

### 5.1 THE HEADLINE NUMBER — state-of-the-art error for "same physical point", weeks apart, from ordinary photos

Asked directly, the answer for all three regions is a variant of *nobody has
published this*. Here is the honest breakdown, with what does exist.

**(a) FACE**

| Setting | Error | Tag |
|---|---|---|
| Stereophotogrammetry, 2 images **within 10 minutes**, involuntary expression | mean variation **0.38–0.88 mm** (worse in nasolabial region) | [paper] Kuijpers et al., *Clin Oral Investig* 2019, PMID 29943366 |
| Lab/smartphone scanners vs CBCT, repeat scans same session | trueness up to **0.85 mm**, precision sub-mm, ~80% of surface within 0.5 mm | [paper] *PLOS ONE* 2025, PMC12101780 |
| **Consumer smartphone photogrammetry (Qlone3D), repeat scans** | **precision 2.97 ± 3.15 mm (pre-op), 1.89 ± 1.51 mm (post-op)**; trueness ~2.0 mm | [paper] *J Oral Biol Craniofac Res* 2026, PMID 42255023 |
| Handheld scanner, same subjects at **3-month intervals** (n=30) | RMS not significantly different (p>0.05); reliability r = **0.47 to 0.98** depending on expression | [paper] *J Craniomaxillofac Surg* 2019, PMID 30975563 |
| **Casual monocular photos, weeks apart** | **no published mm figure found** | — |

Note the two consumer numbers **disagree by 3×** and I am keeping both, as required.
The Qlone3D study is the more honest one for our regime: its *precision* (repeat-scan
agreement) is **worse than its trueness**, with an SD of 3.15 mm. A method whose
scan-to-scan spread exceeds its bias is a method that cannot see small change. The
3-month study is the closest thing to a genuine longitudinal face number in the
literature and it reports a *correlation range*, not a repositioning error in mm —
and r=0.47 at the bad end is very poor.

**(b) TORSO**

| Setting | Error | Tag |
|---|---|---|
| 46-pod studio rig, two poses, **same session**, template flow refinement | **D_LP 4.9 mm (σ 8.4)**, D_SW 4.8 mm (σ 1.4), 89.9% within 10 mm | [paper] Huang et al. 2026 (§3.6) |
| Same, SMPL-NICP coarse only | 16.2 mm (σ 12.2); only **30.9%** within 10 mm | [paper] ibid. |
| Same, functional-map/DiffusionNet embedding | 31.6 mm (σ 28.5); **12%** within 10 mm | [paper] ibid. |
| 60-camera rig, **genuine 15-day intervals**, n=3 subjects, 34 lesions | longitudinal accuracy **94% (32/34)** t1→t2, **70% (24/34)** t2→t3. No mm distribution published. | [paper] Ahmedt-Aristizabal et al., *CMPB* 232:107451, 2023 |
| **Casual monocular photos, weeks apart** | **no published mm figure found** | — |

The 94%→70% collapse between two *consecutive 15-day intervals on the same three
people* is the most important single data point in this dossier. Nothing about the
subjects changed materially in 15 days. What changed was reflections in the images
and an "unusual body pose" causing occlusion. That is `epsilon(t)` moving with
nuisance — the exact failure the brief calls fatal — observed in the wild, on studio
hardware, at 15-day spacing.

**(c) LIMB**

No published point-correspondence error in mm exists at all. The best available proxy
is limb *volume* repeatability with a €20k-class handheld structured-light scanner
(Artec Leo), n=15 (30 legs) [paper, Ashby et al., *Sensors* 23:9177, 2023,
PMC10674972, full text read 2026-08-28]:

| Comparison | Systematic bias | 95% limits of agreement |
|---|---|---|
| Test–retest (consecutive scans) | ±1% | **3–5%** |
| Intra-day (baseline vs +1 h) | up to +2% (+52 mL lower leg) | **4–7%** |
| Inter-day (baseline vs +24 h) | ±1% | **5–6%** |

And the authors' own smallest-detectable-change verdict, which we should treat as a
hard design constraint: 3D scanning "may not be appropriate to determine leg volume
changes following eccentric exercise as although the systematic bias was below the
3% threshold, **the limits of agreement were greater than the ~3% volume change**"
[paper]. A studio-grade handheld scanner **cannot resolve a 3% limb volume change.**
They also observed test-retest bias of 14 mL on a *static model* versus up to 55 mL on
*live humans*, attributing the gap to postural sway.

**Synthesis.** Ordered best-to-worst by evidential quality: same-session face surface
repeatability is genuinely sub-millimetre on good hardware; same-session cross-pose
body-surface correspondence is ~5 mm on studio hardware; across-weeks anything is
essentially unmeasured, and where measured at all (n=3, 34 lesions) it degrades
sharply. **For casual monocular phone photos weeks apart, the state-of-the-art error
is unknown — not "large", literally unpublished.** Measuring it would be a novel
contribution, and it is the cheapest high-value experiment available to us (§7, G1).

### 5.2 THE NUISANCE VARIABLE TABLE

Disposition codes: **F** = existing technology can factor it out; **P** = must be
protocol-controlled at capture; **S** = must be statistically modelled / carried as
uncertainty; combinations mean all are needed.

| # | Nuisance | Magnitude (measured where available) | Disposition | Notes and the specific mechanism |
|---|---|---|---|---|
| 1 | **Body pose** (limb angle, stance) | Degrades naive Euclidean matching to 0.44 match acc.; costs ~11 mm of geodesic error even with SMPL-NICP | **F** | Solved in principle: template/geodesic correspondence recovers it (0.83 vs 0.44). But requires a canonical surface — the SMPL licence problem. Cheapest partial fix is pose-guided recapture (**P**). |
| 2 | **Camera pose / focal length / distance** | Not quantified for our regime | **F+P** | Perspective and roll are recoverable per-frame (Procrustes to a canonical model; MediaPipe does this for faces). Distance↔focal ambiguity is *not* resolvable monocularly without a scale reference — hence **P**: fix the framing, or **S**: report ratios only. Our prototype currently does neither. |
| 3 | **Facial expression** | Dominant term; reliability across 3-month interval varied r = 0.47–0.98 *by expression*; nasolabial region worst | **P+S** | 3DMM identity/expression factorisation exists but its session-stability is **unpublished** (§3.3). Do **not** trust automatic neutralisation yet. Protocol: explicit "relaxed face, lips together, eyes open" prompt. Model the residual. |
| 4 | **Breathing phase** | Not quantified in any source found | **P** | Affects chest/waist circumference directly. Cheap protocol fix: capture at end-tidal expiration, cue the user. No technology factors this out. |
| 5 | **Muscle contraction / pump** | Acute post-exercise limb volume change ~3%, i.e. **larger than the 3–5% LoA** of a studio scanner — genuinely confoundable | **P** | Must be protocol-controlled: no measurement within N hours of training. There is no method that separates transient pump from hypertrophy in a single observation. This alone can fabricate a "gains" trend. |
| 6 | **Circadian spinal height / disc hydration** | **17.6–17.9 mm** trough-to-peak stature loss over 24 h; **31–45% of it in the first hour after rising** | **P+F** | [paper] Healey et al., *Clin Biomech* 2011, PMID 21183260. Protocol: same time of day, never within ~1 h of waking. **F** partially: if bands are defined from *anatomical landmarks* rather than as fractions of overall height, this is largely factored out. See §5.3 — our prototype is maximally exposed to this. |
| 7 | **Heel pad compression** | mean **4.4 mm** (range 0.8–8.9 mm), equilibrating over ~82 s of standing | **P** | [paper] PMID 15676749. Contaminates any height-derived scale. Same fix as #6: stop deriving anatomy from total height. |
| 8 | **Postural sway during capture** | Raised test-retest bias from 14 mL (static model) to up to 55 mL (live human), same scanner | **P+S** | Shorter capture; multi-frame median rather than single frame. Irreducible floor for live subjects. |
| 9 | **Menstrual cycle fluid** | Body weight **+0.45 kg** at menstruation vs week 1, attributable to **+0.474 kg extracellular water**; circumferences and other composition measures **not** significantly changed | **S** | [paper] *Am J Hum Biol* 2023, PMID 37395124. Useful nuance: the effect is real in *mass* but did not reach significance in *circumference* in that study. Model as a periodic term where cycle phase is known; otherwise widen uncertainty. Never protocol-control this — it is user-hostile. |
| 9b | **Diurnal / postural limb oedema** | +2% (+52 mL) lower-leg volume after just **1 hour** upright | **P** | [paper] Ashby et al. 2023. Same-time-of-day protocol, same recent-posture history. |
| 10 | **Food / gastric filling / bloating** | No quantified source found in this pass | **P** | Fasted-morning protocol is the only lever. Flagged as an evidence gap. |
| 11 | **Hydration status (systemic)** | No quantified source found for its effect on *surface* measures | **S** | Not separable from real change by any imaging method. Carry as uncertainty. |
| 12 | **Weight-independent posture** (slouch, shoulder roll, pelvic tilt) | Not quantified | **F+P** | Partially factorable via articulated template fitting (pose parameters absorb it). Without a template, it is pure error. Pose-guided capture is the practical fix. |
| 13 | **Lighting / illumination** | Directly caused the 94%→70% longitudinal collapse via reflections | **F+P** | Intensity-based registration is defeated by it; register on illumination-invariant channels (gradient orientation, log-chromaticity). Protocol: consistent, diffuse, no direct flash. Our prototype's `lightDelta` detects it but cannot correct it. |
| 14 | **Camera / sensor / colour pipeline** (device change, auto-WB, HDR, tone mapping) | Unquantified; **no DICOM standard exists for camera-acquired dermatologic images** | **P+S** | [paper] Quigley et al., *JAMA Dermatol* 2015, PMID 25970844 — the standards vacuum is documented. Without a physical colour target in frame, absolute colour is not recoverable. Options: (a) require an in-frame reference, high friction; (b) ambient-subtraction tricks as in neoSCB jaundice screening (PMID 32119664), which explicitly avoids calibration cards; (c) restrict colour claims to same-device comparisons. **A device change should invalidate the colour series, not silently continue it.** |
| 15 | **Clothing / hair / occlusion** | Skin3D notes texture-seam and hair artefacts; Huang notes distal-extremity failure | **P** | Protocol only. |
| 16 | **Skin tone** | Huang et al. tested only **5 dark-skinned subjects** (mean 26.6 lesions each); Skin3D flags "limited number of subjects showing a variety of skin tones" | **S** | An equity gap, not just a technical one. Any confidence figure we ship is unvalidated outside light skin. |
| 17 | **Processing / initialisation bias** | Asymmetric initialisation produced significant spurious change at **p<0.001**; symmetric processing removed it. ICC 0.853→0.927 | **F** | **Fully solvable, for free, by architecture** (§3.1). This is the one nuisance where existing technology gives a complete answer. Not fixing it is indefensible. |
| 18 | **Segmentation instability** | Not quantified for our pipeline | **F+S** | Mitigated by the template architecture (#17): initialise segmentation from the personal template rather than de novo per scan. |

**Reading of the table.** Only two rows (#1 pose, #17 processing bias) are cleanly
factorable with existing technology, and one of those two (#1) is licence-blocked in
its best form. Six rows are pure protocol control. Four are irreducible statistical
uncertainty. **Registration technology solves less of this problem than a good
capture protocol does** — which is an uncomfortable finding for a capability dossier,
but it is what the evidence says. The corollary is strategic: *the protocol is part
of the product*, and the compiler should emit a capture protocol as a first-class
output alongside the metric.

### 5.3 What this means for the Axis prototype specifically

Reading `src/analysis/`, there is currently **no registration of any kind**. Two
concrete consequences:

1. `src/analysis/quality.ts` computes `alignment` as silhouette IoU against a
   reference frame. That is a *quality gate*, not a correspondence — it can tell you
   the framing changed, it cannot undo it.
2. `src/analysis/body.ts` defines `DEFAULT_BANDS` as fractions of **subject height in
   pixels** (`waist: [0.4, 0.5]`). This makes every band position a function of total
   measured height, which couples the measurement directly to nuisance #6, #7 and #2.
   [inference] Concretely: diurnal stature loss of 17.9 mm on a 1,750 mm subject is
   ~1.02% of height; the waist band therefore migrates ~1% of body height ≈ 17 mm
   along the torso between morning and evening. On the torso taper that is a real
   circumference change injected purely by time of day, with no bodily change
   whatsoever. Add heel-pad compression (#7, up to 8.9 mm) and any camera-distance
   change (#2) and the band position is the dominant error term, not the width
   measurement itself.

The highest-value registration change available to this codebase is therefore not a
neural model. It is: **define bands from anatomical landmarks rather than from height
fractions, and register every scan to a per-user template rather than to the previous
scan.** Both are cheap, both are Apache-2.0-clean, and together they attack nuisances
#2, #6, #7, #17 and #18 at once.

### 5.4 Verdict on detecting small within-person change

**Would the current state of the art detect a small within-person change over weeks
from casual photos? Unproven, and the honest prior is no.**

- The dominant error term is **not** the measurement — it is *where the measurement
  is taken*, i.e. correspondence, compounded by initialisation asymmetry.
- Is the bias stable (fine) or drifting (fatal)? **Mixed, and the drifting components
  dominate.** Stable-bias components: MediaPipe's canonical head-size assumption
  (constant per user); a fixed systematic offset from silhouette-to-circumference
  modelling. Drifting components: illumination (#13), expression (#3), pose (#1, #12),
  circadian stature and oedema (#6, #9b), muscle pump (#5), device change (#14), and —
  entirely avoidably — processing/initialisation bias (#17). The single documented
  longitudinal experiment in this literature saw accuracy fall 94%→70% across two
  15-day intervals from drift alone.
- Practical implication: **ship uncertainty, and ship a smallest-detectable-change
  threshold, before shipping a trend line.** The Tinsley et al. smartphone
  body-composition study is the model to imitate — it reports TEM 0.50–0.66%,
  ICC 0.996–0.997, and an explicit **least significant change of 1.39–1.82%**
  [paper, *Front Med* 11:1485450, 2024]. Note its friction cost though: ~150 images
  over a full 360° rotation at 1.7 m in A-pose. That is the friction price of those
  numbers, and we are not willing to pay it — so our numbers will be worse and we must
  say so.

---

## 6. Kill list

- **Naive 3D/2D Euclidean nearest-point matching** — temporal instability. Collapses to
  0.44 match accuracy / 0.27 longitudinal accuracy the moment pose changes [Skin3D].
  Anatomical or geodesic correspondence is a prerequisite, not an optimisation.
- **Pairwise scan-to-previous-scan registration** — temporal instability / processing
  bias. Demonstrably manufactures significant spurious change (p<0.001) [Reuter 2012].
  Never ship this.
- **Baseline-scan-as-template** — same reason. The first scan is not privileged and
  treating it as such biases every subsequent delta.
- **SMPL / SMPL-X / SMPL+H / STAR model files** — research-only weights, plus a viral
  clause prohibiting *training* anything for commercial use. Blocks the whole family.
- **NICP / NSR repo** — no LICENSE file (default copyright) + requires SMPL+H +
  stale (last push 2024-12-12, 47★).
- **DiffusionNet / functional-map canonical embeddings** — abandoned (last push
  2022-08-08) *and* worse than useless here: 31.6 mm mean error, 12% success at 10 mm,
  and it barely improves under refinement (+4.2 mm vs +11.3 mm for a better init).
- **3DBodyTex for training** — research-only licence requiring institutional signature.
  Benchmark only, never a training set.
- **Canfield VECTRA WB360** — studio hardware, 46 pods, room-sized, unpriced,
  IT-managed. Fails friction absolutely.
- **DermSpectra / booth-based 2D total-body photography** — studio hardware, fixed
  installation. Same rejection as VECTRA. (Not separately investigated in depth; the
  friction verdict is determined by form factor alone.)
- **Turntable / 360°-rotation capture protocols** — friction. The 150-image A-pose
  rotation that buys TEM 0.5% is not a daily behaviour. Cite it as an upper bound on
  achievable precision, do not adopt it.
- **VoxelMorph pretrained weights** — wrong domain (brain MRI volumes). The *code* is
  fine (Apache-2.0) and stays on the ASSESS list; only the weights are killed.
- **Vendor "reproducibility" claims without numbers** — Canfield's "Smart automation
  ensures standardization and reproducibility" carries no figure and cannot be
  entered into any error budget.

---

## 7. Open gaps

Genuinely unsolved after brownfielding everything above.

- **G1 — The central missing number.** Nobody has published the mm error of relocating
  the same physical point on a face, torso or limb from *ordinary monocular photos
  taken weeks apart*. Every number in §5.1 is either same-session, or studio hardware,
  or n=3. **This is simultaneously our biggest risk and our clearest opportunity**: a
  well-run within-person test-retest study (same user, ~20 sessions, controlled and
  uncontrolled arms, reporting TEM/ICC/LoA/smallest-detectable-change) would be a
  novel contribution *and* the only honest basis for the uncertainty we display.
  It needs no new algorithm — just discipline and a phone.
- **G2 — No RGB skin/body registration dataset.** VoxelMorph-style learned
  registration is the right architecture for on-device speed, but there is no
  pretrained model and no public dataset of the same person's skin/body photographed
  repeatedly under realistic consumer variation. Building one is expensive and
  privacy-fraught given our no-egress commitment.
- **G3 — 3DMM identity-subspace session stability is unmeasured.** The entire
  "neutralise expression, measure the face underneath" thesis rests on the identity
  subspace being session-stable, and no one has published that it is. Until measured,
  automatic expression neutralisation must be treated as unvalidated.
- **G4 — MediaPipe has no published landmark repeatability.** The most-deployed face
  landmarker on earth ships without a stability spec. Must be measured in-house before
  we build metrics on it.
- **G5 — A licence-clean canonical body surface does not exist.** SMPL topology is the
  de facto standard *and* it is non-commercial with a viral training clause. Options:
  (a) licence from Max Planck Innovation — note the contact has effectively changed
  post-Epic; (b) build a clean-room template from permissively-licensed scan data;
  (c) avoid a global body template entirely and use per-target local
  landmark-anchored patches. **(c) is the low-friction, licence-clean path and I
  recommend it be costed first** — it aligns with the product's per-question,
  per-target framing anyway.
- **G6 — FLAME 2023 Open licence needs confirming end-to-end.** The landing page says
  CC-BY-4.0; I did not complete the gated download and read the shipped licence file.
  Highest value-per-hour verification task in this dossier.
- **G7 — Cross-device colour has no solution without either a physical reference or a
  same-device constraint.** There is still no DICOM standard for camera-acquired
  dermatologic images (documented gap since 2015). Any redness/pigmentation trend
  crossing a phone upgrade is currently indefensible.
- **G8 — Nuisance rows #10 (food/bloating) and #11 (systemic hydration) have no
  quantified magnitude** in anything I found. They are currently protocol-controlled on
  intuition, not evidence.
- **G9 — Skin-tone coverage.** Every correspondence result cited rests on
  overwhelmingly light-skinned cohorts (5 dark-skinned subjects in the largest study).
  Our confidence figures are unvalidated across Fitzpatrick types.
- **G10 — Personalised-template registration is unproven outside neuroimaging.** The
  architecture is validated for rigid skulls in 1 mm isotropic MRI. Whether an unbiased
  within-subject template converges usefully for a *deformable* body observed by a
  *free* camera is an open empirical question — and it is the core of our moat, so it
  should be the first thing we prototype after G1.

---

## 8. Sources

All accessed **2026-08-28**.

**Longitudinal design / medical registration**
1. Reuter M, Schmansky NJ, Rosas HD, Fischl B. Within-subject template estimation for unbiased longitudinal image analysis. *NeuroImage* 61(4):1402–1418, 2012. https://ftp.nmr.mgh.harvard.edu/pub/articles/2012/2012_-_Reuter_et_al._-_NeuroImage.pdf
2. FreeSurfer Longitudinal Processing wiki. https://surfer.nmr.mgh.harvard.edu/fswiki/LongitudinalProcessing
3. FreeSurfer Software License Agreement v1.0. https://raw.githubusercontent.com/freesurfer/freesurfer/dev/LICENSE.txt
4. ANTsX/ANTs (Apache-2.0, v2.6.5). https://github.com/ANTsX/ANTs
5. ANTsX/ANTsPy. https://github.com/ANTsX/ANTsPy ; PyPI `antspyx` 0.6.3.
6. SuperElastix/elastix (Apache-2.0). https://github.com/SuperElastix/elastix
7. InsightSoftwareConsortium/ITK (Apache-2.0). https://github.com/InsightSoftwareConsortium/ITK ; PyPI `SimpleITK` 2.5.6.
8. KCL-BMEIS/niftyreg (BSD-3-Clause). https://github.com/KCL-BMEIS/niftyreg
9. Balakrishnan G et al. VoxelMorph. arXiv:1809.05231 ; repo https://github.com/voxelmorph/voxelmorph ; LICENSE.md (Apache-2.0) ; PyPI `voxelmorph` 0.3.3 (declares MIT — inconsistent).
10. Kim H, Sabuncu MR. Learning to Compare Longitudinal Images (PaIRNet). MIDL 2023. arXiv:2304.02531

**Lesion correspondence / dermatology**
11. Huang W-L et al. Revisiting Lesion Tracking in 3D Total Body Photography. arXiv:2412.07132v2 ; *Medical Image Analysis* 2026, PMID 41650794. Full PDF read.
12. Huang W-L et al. Skin Lesion Correspondence Localization in Total Body Photography. MICCAI 2023. arXiv:2307.09642
13. Zhao M, Kawahara J, Abhishek K, Shamanian S, Hamarneh G. Skin3D. *Medical Image Analysis* 77:102329, 2022. arXiv:2105.00374 ; repo https://github.com/jeremykawahara/skin3d
14. Ahmedt-Aristizabal D et al. Monitoring of pigmented skin lesions using 3D whole body imaging. *Comput Methods Programs Biomed* 232:107451, 2023. arXiv:2205.07085
15. Saint A et al. 3DBodyTex. 3DV 2018 ; dataset terms https://cvi2.uni.lu/3dbodytexv1/
16. 3D Total Body Photography scoping review. *JMIR Dermatology* 2025. https://pmc.ncbi.nlm.nih.gov/articles/PMC12710984/
17. Canfield Scientific, VECTRA WB360 product page [vendor]. https://www.canfieldsci.com/imaging-systems/vectra-wb360-imaging-system/
18. Quigley EA et al. Technology and technique standards for camera-acquired digital dermatologic images: a systematic review. *JAMA Dermatol* 2015. PMID 25970844

**Shape / surface correspondence**
19. Marin R, Corona E, Pons-Moll G. NICP: Neural ICP for 3D Human Registration at Scale. ECCV 2024. arXiv:2312.14024v3 ; repo https://github.com/riccardomarin/NICP (no LICENSE)
20. Neverova N, Novotny D, Khalidov V et al. Continuous Surface Embeddings. NeurIPS 2020. arXiv:2011.12438
21. detectron2 DensePose CSE docs. https://github.com/facebookresearch/detectron2/blob/main/projects/DensePose/doc/DENSEPOSE_CSE.md
22. detectron2 DensePose builtin mesh registry (confirms `smpl_27554`). https://raw.githubusercontent.com/facebookresearch/detectron2/main/projects/DensePose/densepose/data/meshes/builtin.py
23. Sharp N et al. DiffusionNet. *ACM TOG* 41(3), 2022 ; repo https://github.com/nmwsharp/diffusion-net (MIT, stale)

**Model licences**
24. SMPL-X Model License, Max-Planck-Gesellschaft. https://smpl-x.is.tue.mpg.de/modellicense.html
25. smplx repo LICENSE (full text read). https://raw.githubusercontent.com/vchoutas/smplx/main/LICENSE
26. FLAME project page and model licence statements. https://flame.is.tue.mpg.de/
27. Max Planck Society / Max Planck Innovation press releases on the Epic Games–Meshcapade acquisition, Feb 2026 [press release / trade press — secondary]. https://www.mpg.de/26082348/max-planck-spin-off-meshcapade-draws-epic-games-to-tuebingen

**Face canonicalisation and repeatability**
28. MediaPipe Face Landmarker guide. https://developers.google.com/edge/mediapipe/solutions/vision/face_landmarker
29. MediaPipe Face Mesh / Face Geometry documentation (canonical face model, metric 3D space). https://raw.githubusercontent.com/google-ai-edge/mediapipe/master/docs/solutions/face_mesh.md
30. Kuijpers MAR et al. Influence of involuntary facial expressions on reproducibility of 3D stereophotogrammetry. *Clin Oral Investig* 2019. PMID 29943366
31. Assessment of reproducibility and reliability of facial expressions using 3D handheld scanner (3-month interval). *J Craniomaxillofac Surg* 2019. PMID 30975563
32. Accuracy of three-dimensional facial scan obtained from three different 3D scanners. *PLOS ONE* 2025. PMC12101780
33. Trueness and precision of smartphone-based 3D scan in the assessment of facial edema. *J Oral Biol Craniofac Res* 2026. PMID 42255023
34. Smartphone-based photogrammetry and videogrammetry versus structured light scanning. *Int J Legal Med* 2026. PMID 42432388
35. Evaluation of reproducibility and accuracy of facial soft tissue landmarks across 3D face scanning modalities: systematic review. *Cureus* 2026. PMID 42153083 / PMC13180338 (abstract only — full text not retrievable in this pass)

**Body / limb repeatability and nuisance magnitudes**
36. Tinsley GM et al. Smartphone three-dimensional imaging for body composition assessment using non-rigid avatar reconstruction. *Front Med* 11:1485450, 2024. https://doi.org/10.3389/fmed.2024.1485450
37. Ashby J, Lewis M, Sunderland C, Barrett LA, Morris JG. Reliability and validity of a portable 3D scanning system to measure leg volume. *Sensors* 23:9177, 2023. PMC10674972
38. Healey EL et al. Diurnal variation in stature: do those with chronic low-back pain differ from asymptomatic controls? *Clin Biomech* 2011. PMID 21183260
39. The importance of heel compression in the measurement of diurnal stature variation. *Appl Ergon* 1989. PMID 15676749
40. Changes in body weight and body composition during the menstrual cycle. *Am J Hum Biol* 2023. PMID 37395124
41. Smartphone screening for neonatal jaundice via ambient-subtracted sclera chromaticity (calibration-card-free colour approach). *PLOS ONE* 2020. PMID 32119664

**Internal**
42. `src/analysis/body.ts`, `src/analysis/quality.ts`, `src/analysis/scan.ts`, `src/analysis/face.ts` in this repository, read 2026-08-28.
