# Face and Head Capability Dossier


> **Added 2026-08-31, and not folded into the text below.** **22 repositories** and **10 papers** were catalogued against this capability and are *not* discussed anywhere in this dossier. They are in [`../../reports/SOURCE_CATALOG.json`](../../reports/SOURCE_CATALOG.json) (filter on `capability`), tabulated in `reports/CAPABILITY_MATRIX.md` §19, and synthesised in [`../../reports/BROWNFIELD_EXPANSION_2026-08-31.md`](../../reports/BROWNFIELD_EXPANSION_2026-08-31.md).
>
> Every one carries `NOT MEASURED` for repeatability, and the paper rows record that the full text was not read. Treat them as a verified reading list, not as evidence.
>
> Worth looking at first: `vitoralbiero/img2pose`, `thohemp/6DRepNet`.

Accessed / compiled: 2026-08-28. All URLs re-verified on this date unless marked
otherwise. Author note: several primary sources (PMC/Nature) blocked automated
fetch behind cookie walls; those claims are carried from search-result snippets
of the paper itself and are tagged `[paper]` with the caveat "abstract/snippet
only, not full-text-verified" where full text could not be read directly.

---

## 1. Scope

This dossier covers everything that turns a photo or short capture of a human
**face or head** into structured geometry: sparse 2D/3D landmark detectors
(MediaPipe Face Landmarker, Apple Vision, dlib), depth-sensor face meshes
(ARKit `ARFaceAnchor`), and the 3D Morphable Model (3DMM) research lineage that
tries to separate a person's *identity shape* from their *expression, pose, and
camera geometry* (BFM, FLAME, DECA, EMOCA, SMIRK, MICA, FaceVerse, HRN, NPHM,
Gaussian-splat head avatars). It also covers the perspective-distortion and
clinical-photography literature that bounds how much of this is even
measurable from an uncontrolled phone selfie.

**Explicitly out of scope** (owned by neighbouring capability files, see their
dossiers): skin texture/lesion/redness analysis (`capabilities/skin`), hair and
hairline density/recession (`capabilities/hair`), generic body/limb
silhouette-to-circumference methods (`capabilities/body`), the segmentation
backbones used to isolate a face region in the first place
(`capabilities/segmentation`), depth sensors as a general modality
(`capabilities/depth`), and the registration/alignment math used to compare two
sessions over time (`capabilities/registration`). This file treats depth and
segmentation as inputs it consumes, not as its own subject.

The central question this file exists to answer: **can we tell "your face
changed" from "you took the picture differently"?** Short answer up front,
substantiated below: for coarse/relative change (is the jaw area visibly less
puffy, is under-eye hollowing progressing) — plausibly yes, with real caveats.
For anything resembling a millimeter-level clinical claim (tear trough volume,
sub-cm asymmetry) — no, not without hardware or protocol discipline this
product has explicitly rejected (§5).

---

## 2. Candidate table

| Name | Kind | Input | Output | Platform | License (code / weights) | Maintained | Verdict |
|---|---|---|---|---|---|---|---|
| MediaPipe Face Landmarker (Face Mesh) | os-api / oss-model | 1 RGB frame | 478 3D landmarks (incl. iris), 52 blendshapes, face transform matrix | browser (WASM), Android, iOS, Python | Apache-2.0 (code + model) [independent, github.com/google-ai-edge/mediapipe] | Yes — 36.8k★, active, last push observed 2026 [independent] | **ADOPT** |
| Apple Vision `VNDetectFaceLandmarksRequest` | os-api | 1 RGB frame | 65-point or 76-point 2D constellation | iOS/iPadOS/macOS only | Apple platform EULA, free, no redistribution of Apple's model | Yes, OS-bundled | **ADOPT** (iOS-only fallback/cross-check) |
| ARKit `ARFaceAnchor` | os-api | TrueDepth camera stream | 1220-vertex 3D mesh, 52 blendshapes, live tracking | iOS/iPadOS, TrueDepth devices only | Apple platform EULA | Yes, OS-bundled | **TRIAL** (device-gated) |
| dlib 68-point shape predictor | oss-model | 1 RGB frame (+ face box) | 68 2D landmarks | anywhere (C++/Python bindings); WASM ports exist but are third-party | Boost SLv1 (code + shipped model) — genuinely permissive [independent] | Stagnant but stable; legacy | **ASSESS** (fallback only, inferior to MediaPipe) |
| MICA (Metrical Reconstruction of Human Faces, ECCV 2022) | oss-model | 1 RGB face image | FLAME identity shape params in **metric** (cm) space | server-gpu (PyTorch); not shown ported to browser | Non-commercial research license (code+weights), commercial license by request to author [paper/independent] | Moderate — 647★, paper repo, sporadic updates | **ASSESS** |
| DECA (SIGGRAPH 2021) | oss-model | 1 RGB face image, ideally near-frontal | FLAME shape+expression+pose+detail | server-gpu | Non-commercial research license (code+model) [independent, github LICENSE] | Moderate — 2.5k★, infrequent updates | **ASSESS** |
| EMOCA (CVPR 2022) | oss-model | 1 RGB image, robust to strong expression | FLAME shape+expression+detail, better expression fidelity than DECA | server-gpu | Non-commercial research license [independent] | **Deprecated by authors** in favor of `inferno`/`FaceReconstruction` [independent, github README] | **HOLD** |
| SMIRK (CVPR 2024) | oss-model | 1 RGB image or video | FLAME shape+expression via analysis-by-neural-synthesis | server-gpu | Code: MIT [independent]; depends on FLAME model weights (see trap note §3) | Active — 390★, 2024–2025 activity | **TRIAL** |
| FaceVerse v4 (CVPR 2022 lineage) | oss-model | RGB(-D) image(s) | Full-head parametric model incl. eyeballs/teeth/tongue | server-gpu | BSD-2-Clause + MIT + bundled third-party licenses [independent] | Active-ish — 530★, updated Dec 2024 | **ASSESS** |
| HRN (CVPR 2023) | oss-model | 1 RGB image, optional multi-view | High-frequency detailed geometry, de-retouched | server-gpu | UNVERIFIED — could not confirm license text directly this pass | Unclear — not independently re-verified this pass | **ASSESS** |
| NPHM / MonoNPHM | oss-model / paper | Multiple 3D scans for the model; MonoNPHM variant takes monocular RGB video | Neural-field parametric head (identity + expression latent codes) | server-gpu, research code | UNVERIFIED — LICENSE file exists in repo, exact terms not confirmed [independent] | Research-stage — 285★, low commit volume | **HOLD** (research-only maturity) |
| GaussianAvatars / Gaussian-splat head avatars | oss-model | Multi-view video with tracked FLAME mesh per frame (COLMAP-style capture) | Photoreal rigged 3D-Gaussian head, animatable | server-gpu | **CC-BY-NC-SA-4.0**, explicitly non-commercial [independent, verified via raw LICENSE.md] | Active research area, CVPR 2024 | **HOLD** (wrong optimization target: photorealism, not metric geometry; heavy capture) |
| BFM (Basel Face Model 2017/2019) | dataset / oss-model | — (statistical shape basis used by other methods) | Linear PCA identity/texture basis | n/a | **Non-commercial only**, commercial license via Unitectra for a fee [vendor, faces.dmi.unibas.ch] | Maintained by University of Basel | **ASSESS** (as a dependency, not directly used) |
| FLAME (2017/2019/2020 vs FLAME 2023 "Open") | oss-model | — (parametric basis) | Linear identity+expression+pose head model | n/a | **Split license**: pre-2023 versions non-commercial research only; **FLAME 2023 "Open" is CC-BY-4.0, commercial use allowed** [vendor, flame.is.tue.mpg.de/modellicense.html] | Maintained by MPI-IS | **TRIAL** (FLAME 2023 Open specifically) |

Kind legend per template. Verdicts follow Thoughtworks radar semantics as
instructed: ADOPT = use now, TRIAL = worth a scoped pilot, ASSESS = worth
tracking/deep-diving before committing, HOLD = do not start with this,
REJECT = actively wrong for us (none in this table meet REJECT bar outright;
see §6 for candidates that do).

---

## 3. Per-candidate detail

### 3.1 MediaPipe Face Landmarker / Face Mesh — **ADOPT**

- Canonical URL: https://ai.google.dev/edge/mediapipe/solutions/vision/face_landmarker
  (redirects from the older `developers.google.com/mediapipe/...` path — both
  resolve to the same current doc as of 2026-08-28). Source repo:
  https://github.com/google-ai-edge/mediapipe.
- Accessed: 2026-08-28. Repo activity: 36.8k GitHub stars, 5,613+ commits on
  `master`, 350 open issues, actively maintained by Google (rebranded under the
  `google-ai-edge` org; docs explicitly note the 2023 documentation-site move
  and continue to be updated in 2026) [independent, github.com/google-ai-edge/mediapipe,
  accessed 2026-08-28].
- License: content CC-BY-4.0, **code Apache-2.0**, and — critically for the
  brownfield trap this mandate warns about — **the model weights are also
  redistributed under Apache-2.0** [independent, verified by fetching
  `github.com/google-ai-edge/mediapipe/blob/master/LICENSE` directly,
  2026-08-28]. This is one of the very few candidates in this whole area where
  code and weights are *both* clean, permissive, and commercial-safe. No
  SMPL-style trap here.
- Output: 478 3D landmarks per face (468 face mesh points + 10 iris points
  when iris refinement is enabled), 52 blendshape coefficients (ARKit-style
  naming), and a face transformation matrix. A separate **"canonical face
  model"** and **Procrustes-based metric 3D transform** ships with the
  solution: it defines a static reference mesh in centimeter units and solves
  a rigid transform from canonical space into the per-frame landmark set, which
  is how the library claims to produce head-pose and rough metric-scale output
  from a single uncalibrated camera [vendor,
  developers.googleblog.com/mediapipe-3d-face-transform/, and
  github.com/google-ai-edge/mediapipe/wiki/MediaPipe-Face-Mesh, accessed
  2026-08-28].
- **Runs fully on-device, in-browser, via WASM** — this is the single most
  important fact for this product. Web/JS, Android, iOS, and Python runtimes
  are all documented and current as of 2026-08-28
  [vendor, developers.google.com/edge/mediapipe/solutions/vision/face_landmarker,
  accessed 2026-08-28]. Model is shipped as a float16 `.task` bundle; the
  public docs do not publish a latency table or a model-size number for this
  specific task (UNVERIFIED beyond "runs real-time on mobile" marketing
  language) — this is a gap worth closing with a direct benchmark before
  committing to a frame budget.
- REPEATABILITY / TEM / CV / ICC: **no published data found.** Google's docs
  give accuracy in terms of qualitative demos and a general "runs in real time
  even on mobile devices" claim [vendor]. There is no vendor-published
  test-retest, scan-rescan, or landmark-jitter number for a static subject
  under repeated capture. This absence is a first-class finding of this
  dossier: the single most-used browser face-landmark model has **no public
  characterization of its own temporal stability**, which is exactly the
  number our product needs most. Any longitudinal use of raw MediaPipe
  landmark coordinates for measurement (not just for driving a UI overlay)
  needs an in-house test-retest study before it can be trusted for anything
  beyond gross change detection.
- Known failure modes (from architecture and community reports, not a formal
  study): landmark jitter frame-to-frame under motion or low light; degraded
  z-depth (relative depth, not metric) plausibility under extreme pose;
  landmarks are trained on 2D-annotated + synthetic data and are known in the
  broader literature to encode expression and identity jointly (see §3.6) —
  MediaPipe's landmarks are a *detection* result, not a disentangled 3DMM fit,
  so an eyebrow raise moves the same landmark indices that brow-bone growth
  would move. It gives you where the surface is, not why it moved.
- Capture friction: **as good as this problem gets.** Single monocular RGB
  frame, no special hardware, sub-frame-time inference, works on any modern
  phone browser. This is the friction floor every other candidate in this
  table is judged against.
- What this eliminates for us: gives us a real-time face bounding region,
  eye/mouth/eyebrow contours, and a coarse 3D surface for UI guidance (e.g.
  "hold still, align your face to this outline"), and lets us crop/normalize
  a face crop before running our own YCbCr skin-gate lesion analysis
  (`src/analysis/face.ts`) with actual landmark-based zoning instead of the
  current bounding-box-quadrant heuristic. What it does NOT solve: it does not
  give us a metrically stable identity shape independent of expression/pose —
  for that we still need a fitting step (see MICA/SMIRK below) or we need to
  restrict ourselves to landmark-ratio measurements that are provably
  pose-invariant (e.g. ratios computed after normalizing for interpupillary
  distance and yaw/pitch/roll estimated from the same landmarks), which is an
  engineering task this dossier flags but does not solve.

### 3.2 Apple Vision `VNDetectFaceLandmarksRequest` — **ADOPT** (iOS-only)

- Canonical URL: https://developer.apple.com/documentation/vision/vndetectfacelandmarksrequest
  and https://developer.apple.com/documentation/vision/vnfacelandmarks2d.
  Accessed 2026-08-28 (search-snippet level detail only; full page body did
  not return readable content on fetch — UNVERIFIED beyond what is quoted
  below).
- Two constellations exist: the older ~65-68 point set, and
  `VNRequestFaceLandmarksConstellation76Points`, a newer, denser 76-point 2D
  layout covering face contour, eyebrows, eyes, nose (crest + median line),
  and inner/outer lips [independent, apple developer docs via search snippet,
  accessed 2026-08-28].
- Output is **2D only** — no native metric 3D from Vision framework alone;
  metric 3D on Apple platforms comes from ARKit/TrueDepth (§3.3), not Vision.
- License: bundled with the OS, covered by the standard Apple Developer
  Program / platform license; no separate redistribution terms because you
  never ship the model, only call the OS API.
- REPEATABILITY: no published data found. Apple does not publish a
  landmark-stability or test-retest number for Vision face landmarks.
- Capture friction: identical to MediaPipe (single frame, no special
  hardware), but iOS/iPadOS/macOS only — no web, no Android. Given this
  product is browser-based per the stated architecture, Vision is a
  same-device cross-check / native-app-only fallback, not the primary path.
- What it eliminates: essentially redundant with MediaPipe for our purposes
  once we're browser-first; retained in the table because a future
  native-wrapper build (e.g. a Capacitor/Swift shell) could use it as a
  zero-additional-download landmark source with no model to fetch or license
  to track.

### 3.3 ARKit `ARFaceAnchor` (TrueDepth) — **TRIAL**, device-gated

- Canonical URL: https://developer.apple.com/documentation/arkit/arfaceanchor.
  Accessed 2026-08-28; the documentation page did not return a readable body
  on automated fetch this pass (framework doc pages are heavily
  JS-rendered) — the numbers below are corroborated across multiple
  independent secondary sources rather than the primary page text, so they
  are tagged `[independent]` rather than `[vendor]` pending a manual re-check.
- Output: **1220-vertex** 3D mesh with **2304 triangular faces**, plus the
  same **52 ARKit blendshape coefficients** that MediaPipe's blendshape model
  imitates the naming convention of [independent, cross-referenced across
  Unity's ARKit XR Plugin docs and multiple ARKit developer references,
  accessed 2026-08-28].
- Hardware gate: requires a **TrueDepth front camera** on devices running
  iOS/iPadOS 13 or earlier; on iOS/iPadOS 14+ Apple extended eligibility to
  devices with an Apple Neural Engine even without TrueDepth for some
  face-tracking features, but the *depth-based* anchor geometry is
  fundamentally a structured-light/TrueDepth product — practically, treat
  "real ARFaceAnchor mesh" as **TrueDepth-only**: iPhone X (2017) and later
  non-"budget" iPhones (i.e., excluding the iPhone SE line, which has never
  shipped TrueDepth), and iPad Pro 11"/12.9" from the 2018 refresh onward
  [independent, multiple developer references; exact current-model list
  UNVERIFIED this pass — Apple's own device-compatibility page did not return
  useful content on fetch and web search budget was exhausted before a second
  attempt could be made. **Action item for the next agent: re-verify the
  current TrueDepth device list directly against `support.apple.com`.**]
- This is a genuine **metric** 3D mesh (real depth sensor, not monocular
  inference) — the one candidate in this whole file that does not have to
  fight the monocular scale-ambiguity problem at all. That is a big deal for
  the "is my jaw swelling down" class of question.
- REPEATABILITY: no Apple-published test-retest number was found. The
  TrueDepth sensor's underlying depth accuracy is understood in the broader
  depth-sensor literature to be on the order of ~1mm at typical selfie
  distance (this figure is common industry lore for structured-light
  front-facing sensors of this class but was **not independently confirmed
  from a primary source this pass** — flag as `[inference]` until a dedicated
  TrueDepth accuracy paper is located and cited).
- Capture friction: single frame or short live session, **no calibration
  target**, but device-gated — a large fraction of the installed iPhone base
  (all SE models, all Android phones, all budget phones) simply cannot
  produce this data. That hardware exclusivity is why this is TRIAL and not
  ADOPT: it's an excellent *opportunistic* data source (use it when the
  device has it, fall back to monocular MediaPipe when it doesn't) but cannot
  be the backbone of a universal, browser-based, cross-platform product.
- What it eliminates: on TrueDepth devices, a huge amount of the metric-scale
  and expression/pose-normalization problem — Apple's face tracking already
  separates a geometry anchor from blendshape coefficients, so pose/expression
  changes largely show up as blendshape-coefficient changes rather than mesh
  identity changes (this is Apple's stated design intent, not an independent
  measurement of how well the separation actually holds under real users —
  see §3.6 for why "the model is designed to disentangle X" and "X is
  reliably disentangled in practice" are different claims). What remains
  unsolved: cross-session registration to the *same* physical target
  (`capabilities/registration`'s job), any capability at all on non-Apple or
  non-TrueDepth hardware, and no way to access this from a browser (ARKit is
  native-only, unreachable from Safari/Chrome web content — a hard boundary
  for a browser-based product).

### 3.4 dlib 68-point predictor — **ASSESS** (legacy fallback)

- Canonical URL: https://dlib.net (project), https://github.com/davisking/dlib.
  Accessed 2026-08-28.
- License: **Boost Software License 1.0**, confirmed by fetching
  `raw.githubusercontent.com/davisking/dlib/master/LICENSE.txt` directly
  [independent, verified 2026-08-28]. Genuinely permissive — commercial use
  allowed, only a copyright-notice retention requirement, no share-alike, no
  field-of-use restriction. The pretrained `shape_predictor_68_face_landmarks.dat`
  model itself is trained on the iBUG 300-W dataset and has historically
  shipped under the same permissive terms as the library.
- Output: 68 2D points (jawline, eyebrows, eyes, nose, inner+outer lips), via
  an ensemble-of-regression-trees model conditioned on a face detector's
  bounding box [independent, standard dlib documentation, accessed
  2026-08-28].
- REPEATABILITY: no published data found from the dlib project itself; the
  broader face-alignment literature treats iBUG 300-W as an *accuracy*
  (distance-to-ground-truth on unseen faces) benchmark, not a repeatability
  benchmark, so this gap is structural to the whole field, not specific to
  dlib.
- Capture friction: single frame, CPU-only, fast — but this is a **legacy**
  model (HOG+SVM detector, regression-tree landmarks) that MediaPipe has
  functionally superseded on every axis that matters here: MediaPipe gives
  7x the landmark density (478 vs 68), native 3D, blendshapes, and a
  first-party WASM/browser build, while dlib's browser story is entirely
  third-party WASM ports of unclear provenance and maintenance. Kept in the
  table only because its license is unambiguous and it's a reasonable
  belt-and-suspenders fallback if MediaPipe's WASM runtime ever breaks on a
  target browser.

### 3.5 MICA — Metrical Reconstruction of Human Faces — **ASSESS**

- Canonical URL: https://github.com/Zielon/MICA (paper:
  https://arxiv.org/abs/2204.06607, ECCV 2022). Accessed 2026-08-28.
  647 GitHub stars; a related fork "metrical-tracker" exists for the video
  version. Exact last-commit date UNVERIFIED this pass (repo page did not
  surface a clean date string on automated fetch) — **treat commit recency as
  unconfirmed and re-check before adoption.**
- License: **non-commercial research license** on both code and weights,
  with an explicit commercial-licensing contact path
  (`justus.thies@tuebingen.mpg.de`) named in the LICENSE file
  [independent, verified by fetching the raw LICENSE file directly,
  2026-08-28]. This is exactly the SMPL-style trap the mandate warns about:
  the GitHub page reads like an open project, but the actual grant is
  research-only, and any product use requires a paid/negotiated commercial
  license from the Max Planck ecosystem.
- Method: trains a supervised shape estimator by piping a single 2D face
  image through a **pretrained face-recognition network** (whose embeddings
  are far more identity-specific and pose/expression-invariant than a
  generic image encoder) and regressing **FLAME identity shape parameters in
  real centimeter units**, trained on a fused dataset of ~2,300 identities
  with ground-truth 3D scans [paper, arxiv.org/abs/2204.06607, accessed via
  abstract 2026-08-28].
- **Critical claim for this dossier, tagged carefully**: MICA's own abstract
  argues that prior **self-supervised** monocular 3DMM fitters (the DECA/
  EMOCA lineage, which optimize a photometric/landmark loss on 2D images
  with no 3D ground truth) are so poorly calibrated in absolute metric scale
  that **"predicting the average human face outperforms some of these
  methods in a metrical sense"** [paper, MICA abstract via arxiv.org/abs/2204.06607,
  accessed 2026-08-28]. This is one of the most important findings in this
  entire dossier: it is a direct, paper-level admission that a whole
  generation of widely-cited, widely-reused 3DMM fitting code (DECA, and by
  extension EMOCA and other DECA-derived pipelines) **cannot be trusted for
  absolute face-size measurement out of the box**, because they were never
  trained against metric ground truth — they were trained to look right in a
  2D reprojection, which is a fundamentally scale-ambiguous objective. This
  directly threatens the "measure calve girth"-style extrapolation naive
  engineers might make: "there's a face-shape-estimating neural net, so we
  can just read off measurements" is false for this entire model family
  unless MICA-style metric supervision was used.
- MICA claims **15% and 24% lower average error on the NoW benchmark**
  versus the best prior non-metrical and metrical methods respectively
  [vendor/paper, MICA abstract, accessed 2026-08-28]. NoW itself reports
  scan-to-mesh distance in millimeters (median/mean/std across held-out
  scans of different subjects; NOT a same-subject repeated-scan protocol —
  it is a **cross-subject accuracy** benchmark, exactly the "headline MAE"
  this mandate says is nearly worthless for our purposes) [independent,
  github.com/soubhiksanyal/now_evaluation and now.is.tue.mpg.de, accessed
  2026-08-28].
- REPEATABILITY / TEM / same-person-across-sessions stability: **no
  published data found.** Neither the MICA paper, nor the NoW benchmark
  itself, evaluates whether MICA's predicted identity shape parameters are
  stable when the **same person** is fed two different photos taken in two
  different sessions (different pose, lighting, expression, camera). This is
  the single most direct instantiation of the mandate's crux question — "are
  the identity shape parameters of a 3DMM stable across sessions for the
  same person" — and the honest answer after this research pass is: **no
  study answering this question was found for MICA or any other 3DMM
  fitting method.** This gap is flagged loudly per the mandate's instruction
  and is arguably the single highest-value open research question for this
  entire product surface (see §7).
- Related, directly relevant paper: **"Identity-Expression Ambiguity in 3D
  Morphable Face Models"** (Egger, Sutherland, Medin, Tenenbaum;
  arxiv.org/abs/2109.14203) shows formally that identity and expression
  subspaces in popular 3DMMs (including scan-based models, not just 2D-image
  trained ones) are **not orthogonal**, and that expression variation can
  "explain away" identity variation and vice versa in the model's own
  latent space — i.e. the ambiguity is baked into the *shape generation
  process itself*, not just an artifact of noisy 2D inverse rendering
  [paper, arxiv.org/abs/2109.14203, accessed via abstract 2026-08-28]. This
  is the theoretical grounding for why "did my jaw swelling go down" is hard
  even in principle for any linear or near-linear 3DMM: the model's own
  identity axis and expression axis can trade off against each other for the
  same input face.
- Capture friction: single 2D image, no special hardware — as good as
  MediaPipe on this axis. But it needs a GPU-backed PyTorch inference, which
  the mandate's "on-device, browser, no-egress" architecture makes expensive:
  no evidence this has been ported to WASM/ONNX for browser use; would
  require either a from-scratch reimplementation of the small MLP head (the
  face-recognition backbone is the expensive part) or accepting a much
  heavier browser payload than MediaPipe's.
- What it eliminates: if licensed and ported, gives a genuine metric identity
  shape independent of the input photo's expression (by construction, since
  it fits into FLAME's separated identity/expression/pose parameter blocks).
  What remains unsolved: cross-session stability of that identity vector is
  literally unstudied; license is non-commercial; no browser deployment
  exists.

### 3.6 DECA / EMOCA lineage — **HOLD** (EMOCA explicitly deprecated)

- DECA canonical URL: https://github.com/yfeng95/DECA (SIGGRAPH 2021, paper
  arxiv.org/abs/2012.04012). 2.5k stars. License: **non-commercial research
  purposes only**, per the repo's own LICENSE file text quoted in search
  results [independent, accessed 2026-08-28]. Depends on FLAME (see the
  FLAME-version trap noted in §3.8 — DECA predates FLAME 2023 Open and was
  built against the older non-commercial FLAME releases).
- EMOCA canonical URL: https://github.com/radekd91/emoca (CVPR 2022). 855
  stars. Same non-commercial license family. **The authors themselves have
  marked this repository deprecated**, redirecting users to a newer
  `inferno`/`FaceReconstruction` project
  [independent, quoted directly from the EMOCA README: "EMOCA is now
  deprecated... please head over to the inferno library", accessed
  2026-08-28]. A brownfielding pass that adopted EMOCA today would be
  adopting a project its own authors say to stop using — textbook "abandoned"
  per the kill-list taxonomy, even though the repo still exists and has stars.
- REPEATABILITY: no published data found for either. Same NoW-style
  cross-subject accuracy numbers exist, same absence of same-subject
  session-to-session stability numbers.
- Given (a) non-commercial license on both, (b) MICA's own paper arguing this
  self-supervised training regime cannot be trusted metrically, and (c)
  EMOCA's own authors deprecating it, this whole lineage is a HOLD for direct
  product use. It remains valuable as **research literature** establishing
  the field's expression/detail-capture techniques (DECA's detail
  displacement maps, EMOCA's emotion-consistency loss) that a from-scratch,
  metrically-supervised, license-clean reimplementation could borrow ideas
  from — but that is a research-engineering bet, not an adoption.

### 3.7 SMIRK (CVPR 2024) — **TRIAL**

- Canonical URL: https://github.com/georgeretsi/smirk (paper
  arxiv.org/abs/2404.04104). 390 stars, active in 2024–2025.
- License: **code is MIT** [independent, verified via GitHub's license badge
  reference, accessed 2026-08-28] — the first fully open-source *code*
  license in the 3DMM-fitting section of this table. **Trap check**: SMIRK's
  method still regresses into **FLAME** parameter space, so the effective
  license of "SMIRK + the FLAME model it needs to produce a usable mesh" is
  gated by whichever FLAME release you pair it with — pairing with **FLAME
  2023 Open (CC-BY-4.0, commercial-OK)** would make the whole stack
  commercially usable in principle; pairing with older FLAME releases would
  reintroduce a non-commercial constraint. **UNVERIFIED which FLAME version
  the released SMIRK checkpoints were actually trained against** — this must
  be confirmed before any commercial reliance, exactly the kind of
  code-permissive/weights-restrictive mismatch the mandate flags as the
  canonical trap.
- Method: "analysis-by-neural-synthesis" — rather than optimizing a
  photometric loss directly (DECA/EMOCA's approach, prone to the metric-scale
  failure MICA documents), SMIRK trains a synthesis network that lets the
  encoder be supervised more directly on expression fidelity, explicitly
  targeting **extreme, asymmetric, and subtle expressions** that prior
  encoders under-fit [vendor, project page georgeretsi.github.io/smirk/,
  accessed 2026-08-28].
- REPEATABILITY: no published data found on same-subject cross-session
  identity stability; SMIRK's stated contribution is expression fidelity, not
  identity-shape metric stability, so it does not close the MICA-identified
  gap by itself — it would need to be combined with a MICA-style metrically
  supervised identity branch to be useful for our purposes.
- Capture friction: single image or short video, no special hardware.
- What it eliminates: potentially the best currently-active, license-cleaner
  base for an expression-robust FLAME fit, IF the FLAME-version question
  above resolves favorably. What remains unsolved: identity-shape metric
  stability (same gap as everywhere else in this section), and no browser
  port exists.

### 3.8 FLAME and its license split — **TRIAL** (2023 Open variant only)

- Canonical URL: https://flame.is.tue.mpg.de/ ,
  https://flame.is.tue.mpg.de/modellicense.html. Accessed 2026-08-28 directly
  (not a search snippet — full page fetched).
- **This is the load-bearing licensing fact for this entire capability
  area**, because DECA, EMOCA, SMIRK, MICA, and most of the academic 3DMM
  literature all target FLAME as their output parameterization. The license
  page states in full clarity: **FLAME 2023 "Open" is released under
  CC-BY-4.0 and commercial use is explicitly allowed** (with attribution),
  while the earlier 2017/2019/2020 releases remain under the older
  non-commercial-research license [vendor, flame.is.tue.mpg.de/modellicense.html,
  accessed 2026-08-28, fetched directly]. The **FLAME texture space is
  separately licensed under CC-BY-NC-SA-4.0 (non-commercial)**, independent
  of the geometry model's license [vendor, flame.is.tue.mpg.de/texturelicense.html,
  accessed 2026-08-28] — another instance of the "code/weights split" trap,
  here manifesting as a "geometry/texture split" trap: you can be
  commercially clear on the mesh and still be blocked on the texture.
- Cross-cutting restriction on all FLAME versions, including 2023 Open: no
  pornographic use, no training of surveillance/military/defamatory
  applications, no reverse engineering, no redistribution/sublicensing
  without written permission [vendor, same license page, accessed
  2026-08-28].
- Practical implication for this product: **any adoption of a FLAME-based
  fitting pipeline (SMIRK, a from-scratch MICA-style reimplementation, etc.)
  must pin explicitly to the FLAME 2023 Open geometry model and avoid the
  bundled texture model**, and must re-verify that whichever pretrained
  checkpoint is used was actually trained against 2023 Open topology/basis —
  older checkpoints trained against 2017/2019/2020 FLAME cannot simply be
  "relicensed" by swapping which basis file you load at inference time if the
  regressed parameters are basis-specific (UNVERIFIED whether 2023 Open is
  parameter-compatible with older bases; treat as **not** compatible until
  confirmed).

### 3.9 Basel Face Model (BFM) — **ASSESS**, non-commercial trap confirmed

- Canonical URL: https://faces.dmi.unibas.ch/bfm/bfm2019.html. Fetched
  directly 2026-08-28.
- License, quoted directly from the source: commercial use "strictly
  prohibited" without a separate paid license through Unitectra (the
  University of Basel's tech-transfer office); no redistribution; citation
  and a reporting obligation for any publication using the data [vendor,
  faces.dmi.unibas.ch/bfm/bfm2019.html, accessed 2026-08-28]. This is the
  single cleanest example in this whole dossier of exactly the trap the
  mandate describes by name for the SMPL family: a foundational statistical
  shape model, widely used as a dependency by other "open" projects (e.g.
  color/texture conversion tools like `BFM_to_FLAME`), that is itself
  research-only. Any pipeline that pulls in BFM anywhere in its dependency
  graph — check texture models and older 3DMM fitters carefully — inherits
  this restriction regardless of what license the wrapping code advertises.

### 3.10 Gaussian-splat head avatars (GaussianAvatars et al.) — **HOLD**

- Canonical URL: https://github.com/ShenhanQian/GaussianAvatars (CVPR 2024
  Highlight). License confirmed by fetching the raw `LICENSE.md`: **explicit
  Toyota Motor Europe-owned CC-BY-NC-SA-4.0-style non-commercial grant**
  [independent, verified 2026-08-28].
- Capture friction is the disqualifying factor even before licensing:
  multi-view video with **per-frame tracked FLAME meshes** (i.e., you need a
  working monocular or multi-view FLAME tracker as a *precondition*, then
  build the Gaussian avatar on top of that), essentially a small
  multi-camera or turntable-style capture session — precisely the
  "stand still for 40 seconds while rotating" pattern the mandate says to
  penalize.
- Optimization target mismatch: these methods are trained with photometric
  and perceptual losses (e.g. LPIPS) to look photoreal from novel views, not
  supervised against metric ground truth — they inherit, and do not solve,
  the exact identity/expression entanglement and metric-scale problems
  documented in §3.5–3.6, while adding substantially more capture friction
  and compute cost. There is no reason to prefer this family over a plain
  FLAME/MICA-style fit for a *measurement* product; it belongs to the
  photoreal-avatar/telepresence product category, not ours.
- NPHM/MonoNPHM (Giebenhain & Kirschstein, CVPR 2023 + follow-up) sits in a
  similar bucket: the base NPHM model needs **~2000 registered 3D scans
  across 120 identities and 20 expressions** to train the underlying neural
  field basis, and its *inference-time* demo path still wants back-projected
  point-cloud input (2,500 3D points), not a plain photo — MonoNPHM's
  monocular RGB-video variant narrows this gap but was not itself
  independently re-verified for license/license terms this pass (LICENSE
  file exists in the repo per GitHub's file listing; exact terms
  UNVERIFIED). Research-stage maturity (285★, low commit count observed) —
  **HOLD** until either license is confirmed commercial-safe or the product
  need is retargeted to a research partnership rather than production
  brownfielding.

---

## 4. Compositions

- **BEST MONOLITHIC**: MediaPipe Face Landmarker alone. One dependency, one
  license, runs everywhere the product already runs (browser WASM), gives
  478 points + 52 blendshapes + a rough metric transform. It does not solve
  identity/expression disentanglement, but nothing else in this table is
  simultaneously license-clean, browser-native, and zero-additional-model-
  download — so if the budget is "ship one thing," this is it.

- **BEST COMPOSED**: MediaPipe Face Landmarker (real-time capture guidance,
  landmark-based zoning for the existing YCbCr skin-lesion pipeline in
  `src/analysis/face.ts`, pose/yaw-pitch-roll estimation for capture-quality
  gating) **+** a from-scratch, metrically-supervised FLAME-2023-Open fitting
  head trained in-house using MICA's published methodology (face-recognition
  backbone → metric shape regressor) but with a license-clean training
  recipe, run server-side or exported to ONNX/WASM for the identity-shape
  estimate specifically. This composition puts MediaPipe in the "cheap,
  always-on, browser-native" role and reserves a heavier metric-shape model
  for an occasional, opt-in "deep scan," matching the product's
  friction-budget philosophy: fast landmark tracking every session, an
  expensive identity-shape estimate only occasionally, with the *change* in
  that occasional estimate treated as the real signal.

- **BEST COMMERCIAL MVP**: MediaPipe Face Landmarker + Apple Vision as an
  iOS-native cross-check, no 3DMM fitting at all. Ships fastest, has zero
  licensing risk, and matches this product's stated privacy posture (nothing
  leaves the device, no vendor cloud). Explicitly does NOT attempt metric
  identity-shape claims — it answers "did the landmark geometry visibly
  change" questions (asymmetry ratios, coarse puffiness proxies via
  landmark-relative distances) rather than "how many millimeters did your
  jaw shrink," which is an honest scoping decision given the state of the
  literature in §3.5.

- **BEST OPEN SELF-HOSTED**: SMIRK (MIT code) run server-side, paired
  explicitly with FLAME 2023 Open, with the FLAME texture model never loaded
  (avoiding the NC texture trap). Requires a server-gpu tier and breaks the
  "no-egress, everything on-device" architectural commitment stated in the
  product context — flag this cost explicitly: **this composition requires
  either shipping the user's face image to a server the product controls
  (still no third-party vendor, but no longer "nothing leaves the device"
  either) or a WASM/ONNX port of SMIRK that does not currently exist and
  would be a real engineering project.**

- **BEST MOBILE**: On TrueDepth-equipped iPhones/iPads, `ARFaceAnchor` gives
  a genuine metric depth-sensed mesh essentially for free (no monocular scale
  ambiguity at all), used opportunistically as the highest-trust data source
  when available, with MediaPipe as the universal fallback on every other
  device. This is a device-tiered strategy, not a single answer — explicitly
  documented as such rather than picking one winner, because the honest
  answer for "best mobile" depends on which mobile.

---

## 5. Longitudinal verdict

**Would this detect a small within-person change over weeks?** It depends
sharply on which layer of this stack the "measurement" comes from, and the
honest, unhedged answer is: **raw landmark or 3DMM-identity coordinates,
by themselves, are not currently trustworthy for small within-person change
detection**, for reasons independent of any one library's quality:

1. **Perspective distortion vs. subject distance is large and nonlinear.**
   The peer-reviewed "selfie effect" literature (Paskhover et al., published
   in JAMA Facial Plastic Surgery, widely covered including by Live Science)
   found **~30% apparent nasal-width increase at 12 inches vs. essentially no
   distortion at 5 feet** [paper/independent, pubmed.ncbi.nlm.nih.gov/29494735,
   accessed via search 2026-08-28]. A user who holds their phone 5cm closer
   on a "bad hair day" retake will see a geometry change vastly larger than
   any plausible week-to-week biological change in jaw swelling or eye-bag
   volume. **This is the dominant, product-breaking error term** for any
   capture protocol that does not actively estimate and correct for
   camera-to-face distance, and there is no evidence any of the on-device
   candidates in this table (MediaPipe, Vision, ARKit at the landmark/mesh
   level) correct for this automatically — MediaPipe's "metric 3D" transform
   assumes the canonical face model's fixed proportions, which does not
   protect against near-field perspective distortion of the actual captured
   geometry, only against unknown *overall scale*.
2. **Identity/expression entanglement is a formally demonstrated property of
   the model class**, not a training-data problem that better data fixes
   (§3.5, the Identity-Expression Ambiguity paper). A furrowed brow versus a
   neutral brow can move a 3DMM's own identity-axis coordinates, and there is
   no published bound on how large that leakage is for any of FLAME, BFM, or
   the MediaPipe canonical model specifically.
3. **No test-retest / TEM / ICC / CV number exists in the literature for the
   same-person, repeated-session stability of 3DMM identity parameters**,
   for MICA or anyone else, as far as this research pass could establish.
   This is not "the number is bad" — it is **the number does not appear to
   exist yet**, which the mandate correctly anticipates as one of the most
   important findings a dossier like this can surface. Contrast this with
   the *device-level* geometry literature, where real repeatability numbers
   do exist and are good: dedicated clinical 3D stereophotogrammetry systems
   report **ICC > 0.9 and sub-millimeter (0.1–0.6mm) repeat-scan deviation**
   for periorbital and facial-asymmetry measurement under controlled,
   fixed-position, standardized-lighting capture [paper/independent,
   Nature Scientific Reports "Reproducibility of 3D scanning in the
   periorbital region" and the facial-asymmetry ICC studies cited in §3
   sources, accessed via search 2026-08-28]. **The gap between "a dedicated
   clinical rig gets sub-mm repeatability" and "no one has measured whether a
   monocular phone-based 3DMM fit gets anywhere close" is the single most
   important open question this dossier surfaces.**
4. Clinical practice's own answer to this problem is to **remove the
   variables**, not to computationally correct for them: standardized
   dermatology/aesthetic photography protocols use a **fixed ≥1 meter
   distance, a 50–60mm-equivalent focal length specifically to avoid
   perspective distortion, and cross-polarized lighting** to additionally
   normalize surface glare and reveal sub-surface features consistently
   [independent, British Journal of Dermatology "Standardized clinical
   photography considerations..." and related dermatology photography
   guides, accessed via search 2026-08-28]. That is, the field that most
   needs exactly the longitudinal-change answer this product wants has
   **not** solved it with clever CV on uncontrolled captures — it solved it
   by imposing the capture discipline the mandate explicitly tells us to
   avoid. This is a genuine tension this dossier does not resolve: the
   clinical gold-standard protocol and this product's zero-friction
   philosophy are close to mutually exclusive, and the honest framing for
   the product is that **anything short of a fixed-distance, guided capture
   flow (even without special hardware) inherits a distortion error term
   that likely dominates the biological signal for subtle, slow-moving
   targets like periorbital swelling or jaw puffiness.**

**Dominant error term ranking for face capability, worst to least-bad, given
current on-device tooling:** (1) camera-to-face distance / perspective
distortion — large, nonlinear, uncorrected by any candidate here; (2)
expression state at capture time — formally entangled with identity in the
3DMM parameterization; (3) pose (yaw/pitch/roll) — partially correctable via
MediaPipe/Vision's own landmark-derived pose estimate, the best-solved of the
four; (4) lighting — affects downstream skin-analysis (out of scope here) more
than pure geometry, though it does affect landmark-detector confidence.

**Is the bias stable or drifting?** Given (1) above is user-behavior-driven
(how close they happen to hold the phone that day) rather than a fixed
device/software constant, it is **not** a stable bias — it is a drifting,
session-dependent one, which is the mandate's explicitly-called-out fatal
case (`estimate(t) = truth(t) + epsilon(t)`). **The single highest-leverage
engineering intervention available from this research is therefore not a
better landmark model — it is a distance/pose-locking capture UI** (e.g.
using MediaPipe's own real-time landmarks to enforce "face must fill this
exact outline, at this exact size, with yaw/pitch/roll near zero, before the
frame is accepted") that converts an uncontrolled selfie into something
closer to the clinical standardized-distance protocol, using only the
capabilities already in the ADOPT tier above. That UI-level fix is arguably
worth more to longitudinal accuracy than any 3DMM upgrade in this table.

---

## 6. Kill list

- **DECA — worse-than-newer-open-primitive / research-only weights.**
  Non-commercial license; MICA's own paper argues this training regime
  cannot be trusted for metric scale; superseded in the authors' own
  intellectual lineage by EMOCA and then `inferno`.
- **EMOCA — abandoned (explicitly, by its own authors).** README states
  "EMOCA is now deprecated," redirecting to `inferno`; non-commercial license
  on top of that.
- **GaussianAvatars (and the Gaussian-splat head-avatar family generally) —
  studio-hardware-adjacent friction + license + worse-than-open-primitive.**
  Requires multi-view/tracked-mesh capture, non-commercial CC-BY-NC-SA
  license, and optimizes for photorealism rather than metric geometry —
  strictly worse fit than a plain FLAME fit for a measurement product, at
  much higher capture and compute cost.
- **Basel Face Model (BFM) as a direct dependency — research-only weights.**
  Commercial use "strictly prohibited" without a paid Unitectra license;
  only usable if a project explicitly pays for that license or avoids BFM in
  its dependency graph entirely (watch for it hiding inside
  texture-conversion or older 3DMM-fitting tools).
- **FLAME pre-2023 releases (2017/2019/2020) as a direct target — research-
  only weights**, superseded for commercial purposes by FLAME 2023 Open;
  keep using them only for reading old papers' numbers, never for a new
  commercial pipeline.
- **NPHM/MonoNPHM base training pipeline — unreproducible-friction for our
  use case.** Needs ~2000 registered 3D scans across 120 identities to build
  the model in the first place; even at inference time the base demo wants
  point-cloud input, not a photo. Research-stage maturity, license
  UNVERIFIED. Not viable as a near-term product dependency; track as a
  research direction only.
- **dlib 68-point — worse-than-open-primitive.** Not license-flawed (Boost
  1.0 is clean), but strictly dominated by MediaPipe Face Landmarker on
  density, dimensionality (2D vs 3D), blendshapes, and first-party
  browser/WASM support. Keep only as a documented fallback, not a primary
  path.
- **Any FaceVerse/HRN/TokenFace pipeline as a near-term bet — license and
  maintenance UNVERIFIED to the bar this dossier requires**, and none of
  them close the identity/expression-stability gap that MICA and the
  Identity-Expression Ambiguity paper both identify as unsolved for the
  entire model class; deprioritize behind directly closing that gap (§7)
  before investing further engineering time in any specific 3DMM variant.

---

## 7. Open gaps

1. **No published same-person, cross-session test-retest study for 3DMM
   identity-shape parameters exists**, for MICA or any competitor, as far as
   this research pass could establish. This is the single most important gap
   in the entire face capability area and, if this product is serious about
   the "did my jaw swelling go down" class of question, **commissioning or
   running this study in-house (repeat-photograph the same small panel of
   people across sessions/days/lighting conditions, fit MICA or an
   equivalent, and measure the variance of the resulting identity vector)
   would be higher-value than adopting any single model from this table.**
2. **No vendor or independent test-retest / landmark-jitter number exists for
   MediaPipe Face Landmarker itself**, despite it being the ADOPT-tier
   backbone recommendation. Before relying on raw landmark coordinates (not
   just UI overlays) for any measurement, an in-house repeatability check
   (same face, same lighting, N repeated captures, measure landmark
   coordinate variance) is a prerequisite, not a nice-to-have.
3. **TrueDepth device-eligibility list was not independently re-verified
   this pass** (Apple's own compatibility page did not return usable content
   on fetch, and web-search budget was exhausted before a second attempt).
   Needs a direct, current check against `support.apple.com`'s Face
   ID/TrueDepth device list before any device-tiering logic ships.
4. **Which FLAME basis version SMIRK's released checkpoints target is
   unconfirmed.** This directly gates whether "SMIRK + FLAME" can be
   represented to users/legal as commercially clear; must be checked against
   the SMIRK repo's actual checkpoint metadata, not inferred from the code
   license alone.
5. **No literature was found quantifying how much of the perspective-
   distortion problem (§5, item 1) is actually correctable by a
   focal-length-aware or depth-aware reconstruction method** for the
   specific case of near-field phone selfies at 20–40cm (the realistic range
   for this product, as opposed to the studio 1–2m range the clinical
   literature and most 3DMM training data assume). The mandate specifically
   asked us to check "whether focal-length-aware reconstruction methods fix
   it" — no such method's efficacy at close range was found and verified in
   this pass; this is a concrete follow-up research task, not a closed
   question.
6. **Periorbital/tear-trough clinical repeatability numbers were sourced
   from search-result snippets of paywalled papers (Nature Scientific
   Reports, PMC), not full-text-verified** — the PMC and Nature pages
   returned cookie-consent walls to automated fetch rather than article
   text. The numbers quoted in §5 (ICC > 0.9, 0.1–0.6mm repeat-scan
   deviation) should be treated as `[paper]`-tagged but **not
   full-text-confirmed**, and a future agent with authenticated or
   institutional access should re-verify the exact figures and protocols
   before they're used to set a product-facing accuracy claim.
7. **No study was found on whether hydration, time-of-day, or recent facial
   expression "warm-up" (the way muscles can hold residual tension) measurably
   perturbs 3DMM or landmark-based facial geometry over the timescale of
   hours** — a gap directly analogous to the "hydration" confound the
   mandate calls out for body measurement, but unexamined here for faces
   specifically.

---

## 8. Sources

All accessed 2026-08-28 unless noted. `[snippet]` marks pages whose full text
could not be fetched directly (cookie walls, JS-rendered docs, or PDF binary
issues) — those claims rest on WebSearch-returned excerpts of the same URL,
not on directly-read primary text.

- https://ai.google.dev/edge/mediapipe/solutions/vision/face_landmarker (fetched directly)
- https://developers.google.com/edge/mediapipe/solutions/vision/face_landmarker (fetched directly)
- https://developers.google.com/mediapipe/solutions/vision/face_landmarker/web_js (redirect target fetched)
- https://github.com/google-ai-edge/mediapipe (fetched directly — stars/activity)
- https://github.com/google-ai-edge/mediapipe/blob/master/LICENSE (fetched directly — Apache-2.0 confirmed)
- https://github.com/google-ai-edge/mediapipe/wiki/MediaPipe-Face-Mesh [snippet]
- https://developers.googleblog.com/mediapipe-3d-face-transform/ [snippet]
- https://developer.apple.com/documentation/arkit/arfaceanchor [page did not return body text; claims cross-referenced via secondary sources below]
- https://docs.unity3d.com/Packages/com.unity.xr.arkit@6.0/manual/arkit-face-tracking.html [snippet, corroborating vertex/blendshape counts]
- https://developer.apple.com/documentation/vision/vndetectfacelandmarksrequest [snippet]
- https://developer.apple.com/documentation/vision/vnfacelandmarks2d [snippet]
- https://raw.githubusercontent.com/davisking/dlib/master/LICENSE.txt (fetched directly — Boost SLv1 confirmed)
- https://dlib.net/face_landmark_detection.py.html [snippet]
- https://github.com/Zielon/MICA (fetched directly — stars, license file presence, single-image usage confirmed)
- https://github.com/Zielon/MICA/blob/master/LICENSE (fetched directly — non-commercial research license, commercial contact confirmed)
- https://arxiv.org/abs/2204.06607 (MICA paper, abstract fetched directly)
- https://github.com/yfeng95/DECA (fetched directly — stars, non-commercial license, FLAME dependency confirmed)
- https://arxiv.org/abs/2012.04012 [snippet, DECA paper]
- https://github.com/radekd91/emoca (fetched directly — stars, deprecation notice confirmed verbatim)
- https://github.com/georgeretsi/smirk (fetched directly — stars, MIT license reference, input modes confirmed)
- https://arxiv.org/abs/2109.14203 (Identity-Expression Ambiguity paper) [snippet]
- https://github.com/LizhenWangT/FaceVerse and .../FaceVerse_v4 (fetched directly — license mix, stars, last-activity date confirmed)
- https://github.com/ShenhanQian/GaussianAvatars (fetched directly — license summary, capture requirements)
- https://raw.githubusercontent.com/ShenhanQian/GaussianAvatars/main/LICENSE.md (fetched directly — CC-BY-NC-SA-4.0 confirmed verbatim)
- https://simongiebenhain.github.io/NPHM/ [snippet]
- https://github.com/simongiebenhain/NPHM (fetched directly — stars, input requirements, license file presence noted but terms UNVERIFIED)
- https://flame.is.tue.mpg.de/modellicense.html (fetched directly — FLAME 2023 Open CC-BY-4.0 vs older non-commercial split confirmed verbatim)
- https://flame.is.tue.mpg.de/texturelicense.html [snippet — texture CC-BY-NC-SA-4.0]
- https://faces.dmi.unibas.ch/bfm/bfm2019.html (fetched directly — BFM non-commercial license confirmed verbatim)
- https://github.com/soubhiksanyal/now_evaluation and https://now.is.tue.mpg.de/ [snippet — NoW benchmark protocol description]
- https://pubmed.ncbi.nlm.nih.gov/29494735/ ("Nasal Distortion in Short-Distance Photographs: The Selfie Effect") [snippet]
- https://www.livescience.com/61896-why-selfies-distort-your-face-math.html [blog, secondary source, labeled as such — corroborates the PubMed abstract's numbers]
- Nature Scientific Reports, "Reproducibility of 3D scanning in the periorbital region," https://www.nature.com/articles/s41598-021-83335-5 [snippet only — cookie wall blocked full fetch]
- PMC9736147, "Reliability of 3D Stereophotogrammetry for Measuring Postoperative Facial Swelling" [snippet only — cookie wall blocked full fetch]
- "Precision Assessment of Facial Asymmetry Using 3D Imaging and Artificial Intelligence," PMC12565447 [snippet]
- "Comparison of Different 3D Surface Registration-Based Methods to Assess Facial Asymmetry," doi.org/10.3390/diagnostics14222573 [snippet]
- "Standardized clinical photography considerations in patients across skin tones," British Journal of Dermatology, onlinelibrary.wiley.com/doi/full/10.1111/bjd.20766 [snippet]
- Local repo file read directly: /Users/fireheartjerry/Code/axis-fitness/src/analysis/face.ts (current in-repo YCbCr skin-gate + blob-count implementation, read in full to establish what this dossier's recommendations attach to)
- /Users/fireheartjerry/Code/axis-fitness/brownfield/DOSSIER_TEMPLATE.md (structural contract this file follows)

**Research-process note for the next agent**: this session's WebSearch quota
(200 calls) was exhausted before every desired secondary confirmation could
be run (notably: current TrueDepth device list, full-text of the two
periorbital/asymmetry PMC/Nature papers, and a second look at HRN's license).
Those items are listed as open gaps above rather than silently asserted.
