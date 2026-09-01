# Depth, 3D Reconstruction, and Geometry Primitives


> **Added 2026-08-31, and not folded into the text below.** **5 repositories** and **3 papers** were catalogued against this capability and are *not* discussed anywhere in this dossier. They are in [`../../reports/SOURCE_CATALOG.json`](../../reports/SOURCE_CATALOG.json) (filter on `capability`), tabulated in `reports/CAPABILITY_MATRIX.md` §19, and synthesised in [`../../reports/BROWNFIELD_EXPANSION_2026-08-31.md`](../../reports/BROWNFIELD_EXPANSION_2026-08-31.md).
>
> Every one carries `NOT MEASURED` for repeatability, and the paper rows record that the full text was not read. Treat them as a verified reading list, not as evidence.

Accessed / verified: 2026-08-28 (dates below note when an individual source was
actually fetched during this pass; treat anything not re-verified today as
carrying that date's staleness risk — this field moves fast).

## 1. Scope

This dossier covers three layers that sit between "a photo of a body part" and
"a number with an uncertainty band":

1. **Monocular depth estimation** — turning one (or a short burst of) RGB
   frames into a depth map: relative, affine-invariant, or metric.
2. **3D reconstruction** — turning multiple views (or a video) into an
   explicit 3D representation: point cloud, mesh, NeRF/Gaussian splat, or
   feed-forward point-map, and how that machinery degrades on a breathing,
   swaying, non-rigid human rather than a static object.
3. **Geometry primitives** — the reusable, mostly-off-the-shelf operations
   (cross-sectional slicing, geodesic distance, convex hull, curvature,
   volume, symmetry) that turn a mesh or point cloud into an actual
   measurement, and the composable primitive set this product should build
   its own measurement compiler ops on top of.

**Explicit non-scope**, owned by sibling capability dossiers, not duplicated
here:
- Semantic segmentation of the subject from background (`capabilities/segmentation/`).
- Skin-surface texture/lesion analysis, redness/blob detection
  (`capabilities/skin/`).
- Face-specific landmarking and metric face measurement
  (`capabilities/face/`), hair (`capabilities/hair/`), hands/feet.
- Statistical treatment of a time series once a single-frame measurement
  exists — TEM/CV aggregation across sessions, drift detection, Kalman/EMA
  smoothing (`capabilities/statistics/`).
- The natural-language goal parser that decides *which* measurement to run
  (`capabilities/compiler/`, `src/goals/`).
- Capture-protocol UX (pose guidance, auto-shutter) — `capabilities/capture/`
  — though friction numbers are reported here per-model because they gate
  which depth/reconstruction approach is even admissible.

The existing prototype (`src/analysis/body.ts`) is the baseline this surface
is meant to beat: it measures a 2D silhouette width per row and converts it to
a circumference via Ramanujan's ellipse-perimeter approximation using a
**fixed, hand-picked depth-to-width ratio per body site** (shoulder 0.62,
waist 0.72, calf 0.85 — see `DEPTH_RATIO` in that file). That ratio is exactly
the piece of information a real depth signal could supply directly instead of
assuming. Every candidate below is implicitly being asked: "can you give us
the actual depth axis, or a slice-able 3D surface, for less capture friction
than the ellipse assumption costs us in accuracy drift when someone's
posture, clothing bulk, or camera distance changes between sessions?"

## 2. Candidate table

| Name | Kind | Input | Output | Platform | License (code / weights) | Maintained | Verdict |
|---|---|---|---|---|---|---|---|
| Apple Depth Pro (`ml-depth-pro`) | oss-model | 1 RGB image | metric depth, sharp boundaries | server-gpu, ios (needs CoreML port) | Apple custom permissive (commercial use allowed) / same LICENSE file, no separate weights terms found | Last push 2025-04-21 [independent, github] | TRIAL |
| Depth Anything V2 | oss-model | 1 RGB image | relative depth (Small); metric depth head fine-tuned on Hypersim/vKITTI (all sizes) | browser (ONNX/WebGPU ports exist), ios, android, server | Small: Apache-2.0; Base/Large/Giant: CC-BY-NC-4.0 [independent, github] | Active, last push 2026-03-24 | TRIAL (Small only, for non-commercial-blocked use cases; else relative-depth feature use) |
| Depth Anything 3 (DA3) | oss-model | 1..N images, poses optional | consistent depth + camera pose + point map across views | server-gpu, edge (Qualcomm port exists) | Apache-2.0 (repo) [independent, github]; per-checkpoint weight license not independently re-verified | Released 2025-11-14, active, last push 2026-07-27 | ASSESS |
| Metric3D v2 | oss-model | 1 RGB image (+ intrinsics helps) | metric depth + surface normals | server-gpu | Code: BSD-2-Clause [independent, github]; README asks commercial users to contact authors — ambiguity, not a formal separate weights license found | Last push 2025-03-13 | ASSESS (accuracy strong per paper; commercial status murky) |
| UniDepth v2 | oss-model | 1 RGB image | metric depth + camera intrinsics, no EXIF needed | server-gpu | CC-BY-NC-4.0 [independent, github fetch] | Last push 2025-05-18 | HOLD (non-commercial blocks shipping) |
| ZoeDepth | oss-model | 1 RGB image | metric depth (indoor/outdoor heads) | server-gpu | MIT | **Archived** by isl-org, last push 2025-05-05 | HOLD (superseded, unmaintained) |
| Marigold | oss-model | 1 RGB image | affine-invariant relative depth (diffusion) | server-gpu (slow, multi-step diffusion) | Apache-2.0 (v1-0); CreativeML Open RAIL++-M (v1-1+) [independent] | Active, last push 2025-12-10 | ASSESS (not metric — useless alone for measurement, but strong prior for depth completion/refinement) |
| DepthCrafter | oss-model | video | temporally consistent relative depth sequence | server-gpu | Custom non-commercial: "refrain from using it for any commercial or production purposes under any circumstances" [independent, LICENSE fetch] | Active, last push 2025-11-30 | HOLD (license blocks the entire product) |
| Video Depth Anything | oss-model | video | temporally consistent metric-capable depth (built on DA V2) | server-gpu, edge | Apache-2.0 | Active, last push 2025-10-07 | TRIAL |
| MoGe / MoGe-2 (Microsoft) | oss-model | 1 RGB image | metric-scale point map, depth, normals, FOV | server-gpu | MIT (repo code), Apache-2.0 (DINOv2 submodule) [independent, github fetch] | Very active, last push 2026-08-19 | TRIAL / leaning ADOPT pending independent accuracy check |
| VGGT (Visual Geometry Grounded Transformer) | oss-model | 1..hundreds of images, no poses needed | camera poses, depth maps, point maps, 3D tracks | server-gpu | Default checkpoint: research/non-commercial; **separate VGGT-1B-Commercial checkpoint** permits commercial use (ex-military) [independent, README fetch] | Very active, last push 2026-05-19 | ASSESS (commercial checkpoint is the interesting path, needs its own eval) |
| DUSt3R / MASt3R | oss-model | 2+ images, uncalibrated | dense point maps, implicit camera pose | server-gpu | CC BY-NC-SA 4.0, both [independent, LICENSE fetch] | Active (dust3r push 2025-09-24, mast3r 2025-06-30) | HOLD for production; ASSESS for internal-only geometry-prior R&D |
| Apple ARKit `AVDepthData` / `ARDepthData` (LiDAR) | os-api | live camera + LiDAR (iPhone 12 Pro+/iPad Pro 2020+) | metric depth map + confidence map, per Apple's own accuracy caveat | ios (LiDAR devices only) | Apple platform API, no separate license | Apple-maintained, current OS | ADOPT (for the LiDAR device subset) |
| ARCore Depth API | os-api | live camera, depth-from-motion (+ ToF where present) | metric-ish depth map, best 0.5-5m range | android (subset of ARCore-certified devices) | Google platform API | Google-maintained, current | TRIAL |
| COLMAP | oss-repo | many (10s-100s) images, ideally calibrated | sparse + dense point cloud, mesh, camera poses | server-cpu/gpu | BSD [independent, github] | Very active, last push 2026-08-28 | ASSESS (ground-truth/offline tool, not a consumer capture path) |
| Apple Object Capture (`PhotogrammetrySession`/`ObjectCaptureSession`) | os-api | 20-200 images, HEIC w/ optional embedded depth | textured 3D mesh, gets real scale if depth embedded | ios 17+, macos (server-side reduce) | Apple platform API | Apple-maintained | TRIAL (rigid objects only — see §5) |
| Polycam / Luma AI / Scaniverse (Niantic Spatial) / KIRI Engine | commercial-sdk | phone camera (+ LiDAR where present) | textured mesh or Gaussian splat, cloud-processed | ios, android | Proprietary, cloud round-trip required for full pipeline | Actively shipping products, 2026 pricing verified for Polycam | HOLD (cloud egress conflicts with the no-egress commitment) |
| 3D Gaussian Splatting for humans (GauHuman, GaussianBody, SplatArmor, 3DGA, etc.) | paper-only | monocular video of ONE subject, per-subject optimization | animatable Gaussian avatar | server-gpu, minutes-to-hours per subject | Mixed, mostly research repos, not independently license-checked here | Active research area through 2025-2026, no single canonical maintained repo | ASSESS (wrong latency class for a daily-capture product; see §5) |
| ICON / ECON | oss-model | 1-2 images + SMPL-X fit | clothed human mesh | server-gpu | ECON: MPI "non-commercial scientific research" custom license, commercial contact required [independent, LICENSE fetch]; **also requires SMPL-X body model**, itself non-commercial | ICON: last push 2023-11-23 (dormant); ECON: last push 2024-09-17 (dormant) | HOLD (double non-commercial trap + dormant) |
| SIFU | paper-only | 1 image, side-view conditioned | clothed human mesh | server-gpu | Not independently verified (no dedicated maintained repo found with clear LICENSE) | Unclear / low visibility | HOLD (unverifiable license, low adoption signal) |
| PSHuman | oss-model | 1 image | textured human mesh via cross-scale multiview diffusion + remeshing | server-gpu | Code: MIT [independent, github]; **built on SMPL-X and a multiview diffusion prior**, each with its own license | Last push 2024-12-11 | HOLD (code is permissive but the pipeline is not, once you include its dependencies) |
| SiTH | oss-model | 1 image | textured human mesh, diffusion back-view hallucination | server-gpu | Code: MIT [independent, github]; depends on SMPL body fit + a Stable-Diffusion-derived back-view generator (RAIL-family license) | Last push 2025-02-24, moderately active | HOLD (same SMPL/diffusion-prior trap) |
| trimesh | oss-repo | mesh / point cloud (numpy arrays) | volume, area, `section()`/`section_multiplane()` cross-sections, convex hull, watertight checks, moments of inertia | browser (pure Python; needs Pyodide or a port for browser use), server | MIT [independent, github] | Very active, last push 2026-08-26 | ADOPT (as the reference semantics to replicate; see §3 on the JS-porting problem) |
| Open3D | oss-repo | point cloud / mesh / RGB-D | ICP registration, mesh manifold checks, convex hull, point-cloud distance, TSDF fusion from RGB-D | server (Python/C++); web build exists but immature/limited | MIT [independent, github] | Very active, last push 2026-08-28 | TRIAL (server-side pipeline only; not a browser primitive) |
| libigl | oss-repo | mesh (header-only C++, has Python bindings) | heat-method geodesics, discrete curvature, cotangent Laplacian, exact/approx distance | server (C++/Python); WASM compile is DIY | Dual MPL-2.0 / GPL-3.0 depending on module [independent, github+LICENSE fetch] | Active, last push 2026-08-26 | ASSESS (best-in-class geometry-processing semantics, worst-in-class browser story) |
| CGAL | oss-repo | mesh / point set (C++) | `Polygon_mesh_processing`: self-intersection, Hausdorff distance, curvature, (volume/area functions exist in the package though not surfaced by the page fetched) | server (C++), no realistic browser path | Dual GPL-3.0 / commercial (GeometryFactory) [independent, prior knowledge — re-verify before shipping] | Active, last push 2026-08-27 | HOLD for this product (GPL-3 copyleft is incompatible with a closed browser bundle unless a commercial CGAL license is purchased; heavy Boost/GMP dependency chain is a non-starter for WASM) |
| PyVista (wraps VTK) | oss-repo | mesh / point cloud | slicing, contouring, glyphing, boolean ops, on top of VTK | server (Python) | MIT (PyVista); VTK core is BSD-3 [independent, github] | Very active, last push 2026-08-28 | ASSESS (great for an offline validation/ground-truth harness, not for the shipped browser app) |
| scikit-image (`regionprops`, `measure`) | oss-repo | 2D/3D labeled image arrays | area, perimeter, eccentricity, centroid, `regionprops` — the library already informing `src/analysis/pixels.ts`-adjacent work | browser (via Pyodide) or, more realistically, its algorithms re-implemented directly in TS since the app is already JS-native | BSD-3-Clause | Very active | ADOPT (as an algorithm reference; the product should keep its 2D image-plane measurement code native TS, which it already does) |
| potpourri3d (heat-method geodesics) | oss-repo | triangle mesh or point cloud | fast approximate geodesic distance (heat method), vector heat method | server (Python bindings over C++ `geometry-central`) | MIT [independent, github] | Active, last push 2026-03-25 | TRIAL (server-side only; no browser build found) |
| pygeodesic (exact MMP geodesics) | oss-repo | triangle mesh | exact geodesic distance (Mitchell-Mount-Papadimitriou) | server (Cython) | MIT [independent, github] | Maintained, last push 2024-11-26 | ASSESS (exact but slower; same browser-porting gap) |

Kind legend per template: os-api, oss-repo, oss-model, commercial-sdk,
commercial-api, paper-only, dataset. Verdicts use Thoughtworks radar
semantics: ADOPT/TRIAL/ASSESS/HOLD/REJECT.

## 3. Per-candidate detail

### 3.1 Apple Depth Pro (`apple/ml-depth-pro`)

- URL: https://github.com/apple/ml-depth-pro — accessed 2026-08-28. Last push
  2025-04-21T12:13:43Z, 5,683 stars, 79 open issues, not archived [independent,
  GitHub API].
- Paper: "Depth Pro: Sharp Monocular Metric Depth in Less Than a Second"
  (arXiv:2410.02073). Abstract confirmed via fetch 2026-08-28: zero-shot
  metric monocular depth, absolute scale **without requiring camera
  intrinsics**, 2.25-megapixel depth map in 0.3s on an unspecified "standard
  GPU" [vendor/paper — the 0.3s figure is the paper's own claim, GPU class not
  pinned down in the abstract text retrieved].
- License: the repo LICENSE is an Apple-authored permissive license (not a
  standard SPDX identifier — GitHub reports `NOASSERTION`). Fetched text
  2026-08-28: permits redistribution including commercial use, requires
  retaining notices on unmodified redistribution, forbids using Apple's name/
  trademarks for endorsement, and grants no implied patent rights
  [independent, LICENSE file]. The README states weights are released "under
  the LICENSE terms" — i.e., same file, no separate NC clause found. This is
  the rare case where the SMPL-style code/weights split does *not* bite you.
  Still worth a legal read before shipping given the non-SPDX custom text.
- **REPEATABILITY: no published data found.** The paper reports single-frame
  accuracy and boundary sharpness; nothing about frame-to-frame or
  session-to-session consistency for the same physical scene was located in
  the abstract/README fetched. This must be measured in-house before trusting
  it for longitudinal work.
- Model size / latency: not independently reduced to a number here beyond the
  vendor's 0.3s/2.25MP claim; no on-device (CoreML) latency figure was found
  — porting to iOS would need its own benchmarking pass.
- Known failure modes: not independently documented in what was fetched;
  standard monocular-metric-depth failure modes apply by inference — texture-
  less regions, reflective/transparent surfaces, extreme depth range, and
  scale drift when the training distribution (mostly scene-level, not
  close-up skin/body) doesn't match a 30-60cm selfie-arm shot [inference].
- Capture friction: single RGB frame, no calibration target, no special
  hardware. Best-in-class on this axis among the metric models surveyed.
- What it eliminates: gives a genuine metric Z-axis from one frame, which is
  exactly the "depth-to-width ratio" the current prototype currently
  hard-codes. What remains unsolved: no temporal consistency guarantee
  frame-to-frame (single-image model, not a video model) — for a repeat scan
  taken from a slightly different angle/distance the metric estimate could
  legitimately differ in ways that look like real change but are actually
  epsilon(t) drift, which is exactly the FATAL failure mode the product
  brief warns about. Needs an in-house test-retest study before trusting the
  absolute number for anything beyond "detect the depth axis exists and its
  rough scale," with change detection anchored more on same-session or
  tightly-controlled repeat capture.

### 3.2 Depth Anything V2 / V3 (relative and metric)

- URLs: https://github.com/DepthAnything/Depth-Anything-V2 (accessed
  2026-08-28, last push 2026-03-24, 8,716 stars, 241 open issues
  [independent, GitHub API]); https://github.com/bytedance-seed/Depth-Anything-3
  (last push 2026-07-27, 6,224 stars, 199 open issues [independent, GitHub
  API]); paper for V3: arXiv:2511.10647, released 2025-11-14 [independent,
  arXiv listing].
- License split for V2 is the textbook trap in the *other* direction from
  SMPL: the small checkpoint is genuinely permissive (Apache-2.0), but the
  Base/Large/Giant checkpoints — the ones with the accuracy the marketing
  talks about — are CC-BY-NC-4.0 [independent, HuggingFace model card fetch,
  2026-08-28]. If a future engineer picks "Depth-Anything-V2-Large" off a
  benchmark leaderboard without checking the model card, they've shipped a
  non-commercial dependency.
- V2's *relative*-depth output (all sizes) is affine-invariant only — useless
  directly for a physical measurement, but usable as a normal/shape prior or
  as an auxiliary segmentation-adjacent signal. Its *metric* variant exists
  only via a separate fine-tune on synthetic Hypersim (indoor) / Virtual
  KITTI (outdoor) data [independent, GitHub README] — neither domain is
  "close-up human body," so out-of-the-box metric accuracy on our use case is
  unverified and plausibly weak; this needs its own eval before trusting it.
- V3 (Depth Anything 3, Nov 2025) generalizes the line to multi-view input
  with a single plain transformer, no architectural specialization, claims to
  beat VGGT by "44.3% in camera pose accuracy and 25.1% in geometric
  accuracy" on the authors' own new benchmark [paper, per search-result
  abstract summary — exact benchmark composition not independently re-verified
  by reading the full paper table in this pass]. It also reportedly
  "outperforms DA2 in monocular depth estimation" [paper, same caveat]. This
  is a genuinely new (three-and-a-half-months-old at time of writing) release
  and should be re-benchmarked independently before being trusted on these
  numbers.
- REPEATABILITY: no published data found for either version, on any
  benchmark, in what was retrieved. Video Depth Anything (§3.4) is the
  temporal-consistency answer to this gap, not the base model.
- Capture friction: single image (V2) or 1..N images (V3), no calibration.
  Excellent.
- What remains unsolved: none of the checkpoints here are validated metric
  depth on human-body-at-arm's-length imagery specifically; the metric heads
  are trained on room-scale synthetic data.

### 3.3 Metric3D v2

- URL: https://github.com/YvanYin/Metric3D — accessed 2026-08-28, last push
  2025-03-13T07:25:00Z, 2,303 stars, 85 open issues [independent, GitHub
  API]. Paper: arXiv:2404.15506, "Metric3D v2: A Versatile Monocular
  Geometric Foundation Model for Zero-shot Metric Depth and Surface Normal
  Estimation," accepted TPAMI [paper — accepted-venue claim from search
  result title, not independently confirmed by reading a masthead].
- License: **code** is 2-clause BSD, verified by fetching the LICENSE file
  directly (2026-08-28) — plain permissive text, no NC clause in the license
  itself [independent, LICENSE fetch]. But the README (fetched same date)
  says: "For further commercial inquiries, please contact Dr. Wei Yin
  [yvanwy@outlook.com] and Mr. Mu Hu [mhuam@connect.ust.hk]" [independent,
  README fetch, exact quote]. This is a **soft version of the SMPL trap**:
  the LICENSE file itself imposes no restriction, but the authors are
  signaling an expectation of contact for commercial use that a legal team
  would want resolved explicitly (is this a moral request or does some
  training-data license upstream actually bind the weights?). Treat as
  UNVERIFIED for commercial-safety until that email exchange happens or a
  lawyer reads the training-data provenance.
- Key technical claim: joint depth + surface-normal estimation via a
  "canonical camera space transformation module," trained on 16M+ images
  across thousands of camera models specifically to solve the
  metric-ambiguity-across-focal-lengths problem that plagues single-dataset
  metric models [paper, abstract]. Surface normals matter a lot for this
  product: normals are a cheap way to get local curvature/orientation
  without needing dense stereo.
- REPEATABILITY: no published data found (single-frame accuracy benchmarks —
  AbsRel, δ1 — exist in the paper's tables but were not extracted in this
  pass; none of what was retrieved discusses test-retest or scan-rescan
  variance).
- Capture friction: single image, camera intrinsics improve results but are
  not required. Excellent.

### 3.4 UniDepth v2

- URL: https://github.com/lpiccinelli-eth/UniDepth — accessed 2026-08-28.
  Last push 2025-05-18T21:52:52Z, 1,247 stars, 86 open issues [independent,
  GitHub API]. License CC-BY-NC-4.0, confirmed by fetching the LICENSE file
  directly (2026-08-28): "the Licensor hereby grants You a...license to
  exercise the Licensed Rights...for NonCommercial purposes only"
  [independent, exact quote from LICENSE].
- Predicts metric 3D points directly, no EXIF/intrinsics needed [independent,
  README summary]. Released Feb 2025 per search metadata, CVPR 2024 origin
  paper for v1.
- REPEATABILITY: no published data found.
- Verdict HOLD purely on license grounds — the model itself is a reasonable
  technical candidate but CC-BY-NC-4.0 flatly forbids the commercial shipping
  this product needs. Revisit only if a commercial license becomes available
  or the product pivots to a non-commercial/research posture.

### 3.5 Video Depth Anything

- URL: https://github.com/DepthAnything/Video-Depth-Anything — accessed
  2026-08-28. Last push 2025-10-07T06:00:12Z, 2,089 stars, 33 open issues,
  Apache-2.0 [independent, GitHub API]. CVPR 2025 Highlight (top 13.5% of
  accepted papers) [independent, CVPR virtual listing].
- Architecture: built on Depth Anything V2, head replaced with a
  spatial-temporal head, trained with "a straightforward yet effective
  temporal consistency loss...constraining the temporal depth gradient"
  rather than requiring optical flow or camera poses [paper/vendor, per
  search-result summary of the method].
- Repeatability-*adjacent* metric that DOES exist: **Temporal Alignment
  Error (TAE)**. The authors report 0.570 TAE on ScanNet for their model vs
  1.140 for Depth-Anything-V2-Large (single-frame) and 0.639 for DepthCrafter
  [paper, exact numbers as reported in a search-result summary of the paper —
  not independently re-derived from the PDF tables in this pass, flag for
  re-verification]. TAE is the closest thing in this whole surface to the
  "does epsilon(t) drift" question the product cares about most, but it
  measures *scene-rigid* temporal consistency in a fixed video, not
  session-to-session consistency of a human body scanned days apart under
  different lighting/pose — a materially different and harder question this
  metric does not answer.
- Capture friction: needs a short video clip rather than a single frame —
  more friction than the single-image models, but still monocular, no
  markers, no rig. Moderate.
- What remains unsolved: TAE is not metric-scale accuracy; the base metric
  head is still DA V2's Hypersim/vKITTI fine-tune, so the same domain-gap
  caveat from §3.2 applies to the metric-scale numbers this model would
  produce.

### 3.6 MoGe / MoGe-2 (Microsoft)

- URL: https://github.com/microsoft/MoGe — accessed 2026-08-28. Very active,
  last push 2026-08-19T06:38:54Z (i.e., within the last two weeks of this
  dossier's accessed date), 2,810 stars, 83 open issues [independent, GitHub
  API]. MoGe-2 paper: arXiv:2507.02546, "MoGe-2: Accurate Monocular Geometry
  with Metric Scale and Sharp Details" [paper].
- License: MIT for the repo code, with the DINOv2 submodule under Apache-2.0
  from Meta [independent, LICENSE file fetch, 2026-08-28: page literally
  contains both an MIT license block and an Apache-2.0 block]. This is a
  genuinely clean license story among the metric-depth models surveyed — no
  NC clause found anywhere in the fetched license text.
- Output is a metric-scale **point map** (not just a depth channel) plus
  normals and camera FOV in one forward pass [vendor/paper, README summary].
  A point map is a strictly more useful primitive for this product than a
  depth map alone, because it is already lifted into 3D — one step closer to
  "mesh you can slice" than a depth image is.
- REPEATABILITY: no published data found in what was retrieved (abstract
  fetch did not surface a consistency/repeatability table; would need the
  full paper PDF).
- Capture friction: single image, no calibration. Excellent.
- Given the clean license, active maintenance (pushes as recently as this
  dossier's accessed date), and metric point-map output, MoGe-2 is the
  single most promising OSS depth candidate surveyed here **pending an
  in-house accuracy and repeatability benchmark** — nothing independent was
  found confirming its numbers outperform Depth Pro or Metric3D v2 on a body-
  scale task, so it is TRIAL, not ADOPT, until that benchmark exists.

### 3.7 VGGT (Visual Geometry Grounded Transformer)

- URL: https://github.com/facebookresearch/vggt — accessed 2026-08-28. Very
  active, last push 2026-05-19T03:39:39Z, 14,304 stars, 275 open issues
  [independent, GitHub API]. CVPR 2025 Best Paper Award [independent, CVPR
  award listing referenced in search results]. Paper: arXiv:2503.11651.
- Feed-forward: one forward pass predicts camera parameters, depth maps,
  point maps, and 3D point tracks from 1 to hundreds of views, **without**
  requiring known camera poses and without the iterative bundle-adjustment
  optimization loop that classical SfM (COLMAP) needs [vendor/paper,
  README/abstract summary]. This is architecturally the most interesting
  "sparse-view reconstruction with low friction" candidate in the whole
  dossier for the RECONSTRUCTION half of this surface, not just depth.
- License, verified by fetching both the LICENSE.txt directly and the README
  license section (2026-08-28): the default checkpoint is research/
  non-commercial; a **separate checkpoint, `facebook/VGGT-1B-Commercial`**,
  is explicitly licensed for commercial use (excluding military
  applications), gated behind an application-form approval process
  "processed by a system similar to LLaMA's approval workflow" [independent,
  README fetch, exact quote]. The commercial checkpoint is reported to match
  or slightly beat the original on CO3D (AUC@30 90.37 vs 89.98) [vendor,
  README-quoted number]. **This is the SMPL-style trap pattern showing up in
  the opposite, good direction**: read the README's license section, not
  just the top-level LICENSE.txt, or you will assume the whole repo is
  blocked when a commercially-clean path actually exists behind an
  application form.
- REPEATABILITY: no published data found — this is a single-shot
  reconstruction model, not designed or evaluated for repeat-session
  consistency.
- Capture friction: monocular-to-few-view, no calibration, no pose input
  needed. If it can be shown to work on 2-5 phone photos of a body part taken
  handheld with no rig, this replaces the entire "photogrammetry needs 20-200
  images and a turntable" cost structure that historically made 3D body
  reconstruction a non-starter for daily use. This needs a hands-on trial
  with real capture data before it can be ranked higher than ASSESS — the
  claims above are all vendor/paper, and VGGT was designed and evaluated
  primarily on scene/object benchmarks (CO3D, etc.), not specifically on
  close-range non-rigid human subjects.

### 3.8 DUSt3R / MASt3R

- URLs: https://github.com/naver/dust3r (accessed 2026-08-28, last push
  2025-09-24, 7,289 stars, 143 open issues [independent, GitHub API]);
  https://github.com/naver/mast3r (last push 2025-06-30, 3,090 stars, 102
  open issues [independent, GitHub API]).
- License, confirmed by fetching the LICENSE file directly (2026-08-28) for
  DUSt3R: **CC BY-NC-SA 4.0** — "DUSt3R, Copyright (c) 2024-present Naver
  Corporation, is licensed under the Creative Commons
  Attribution-NonCommercial-ShareAlike 4.0 license" [independent, exact
  quote]. MASt3R is licensed the same way per its own repo page [independent,
  per search-result confirmation]. This is exactly the mandate's flagged
  trap class: a widely-cited, heavily-starred repo that is flatly
  non-commercial, and the ShareAlike clause additionally means any
  fine-tuned derivative would also have to be released under the same
  license — a second, independent reason this can never sit in a closed
  commercial product without a fresh negotiated license from Naver.
- Historically important as the architecture VGGT and DA3 both build on/
  compete with conceptually (feed-forward pairwise-then-global point-map
  regression without classical SfM). Useful to study, not to ship.
- Verdict: HOLD for production. ASSESS only as an internal research
  reference for understanding the feed-forward reconstruction literature that
  VGGT/DA3 descend from.

### 3.9 Apple ARKit — `AVDepthData` / `ARDepthData` (LiDAR)

- Docs: https://developer.apple.com/documentation/avfoundation/avdepthdata/accuracy ,
  https://developer.apple.com/documentation/arkit/ardepthdata — accessed
  2026-08-28.
- Apple's own documentation is explicit and important: `AVDepthData.Accuracy`
  values indicate depth data is "usable for foreground/background
  separation, but are **not absolutely accurate in the physical world**"
  [vendor, exact framing from Apple's own docs] for the *non-LiDAR*
  (dual-camera disparity) depth path. The **LiDAR** path (`ARDepthData`,
  `sceneDepth`) is the metric one: true time-of-flight range data with a
  `confidenceMap` indicating per-pixel trust, filterable via
  `AVCaptureDepthDataOutput.isFilteringEnabled` [vendor, Apple docs].
- Independent accuracy studies (civil-engineering/surveying literature, not
  body-measurement literature, so treat the domain gap as real): iPhone/iPad
  Pro LiDAR shows "millimeter-level accuracy within 5m," comparable to
  terrestrial laser scanners at that range, in one study, with point-to-
  surface error "ranging from sub-millimeter under static conditions to
  approximately 10mm in dynamic acquisition" in another [independent, per
  search-result summaries of ResearchGate/MDPI papers — titles: "Evaluating
  the accuracy and quality of an iPad Pro's built-in lidar for 3D indoor
  mapping"; "Accuracy Assessment of iPhone LiDAR for Mapping Streambeds..."
  MDPI Sensors 2025; exact PDFs not independently re-read in this pass].
  **REPEATABILITY: no body-measurement-specific test-retest data found** —
  these numbers are static-scene surveying accuracy, not scan-rescan
  variance on a live human, and "dynamic acquisition" error (≈10mm) is the
  more relevant analog to a person swaying/breathing during capture.
- Device coverage is the real constraint: LiDAR exists only on iPhone 12
  Pro/Pro Max and later Pro-tier models, and iPad Pro 2020+. This is a
  meaningful fraction of iOS users but excludes all non-Pro iPhones and all
  Android devices — capture-protocol design cannot assume LiDAR is present.
- Capture friction: effectively zero beyond holding the device normally —
  no calibration target, passive, live. Best-in-class friction *when
  available*.
- What this eliminates: on LiDAR-equipped iOS devices, a genuine, on-device,
  zero-egress, real-time metric depth channel with a hardware confidence
  map — architecturally the cleanest metric-depth story in the whole
  dossier, precisely because it needs no model download, no inference cost,
  and no cloud call. What remains unsolved: coverage (non-LiDAR iOS,
  Android entirely) still needs one of the monocular-model fallbacks above,
  meaning the product needs a resolution strategy per-device rather than one
  universal depth path.

### 3.10 ARCore Depth API (Android)

- Docs: https://developers.google.com/ar/develop/depth ,
  https://developers.google.com/ar/develop/java/depth/raw-depth — accessed
  2026-08-28.
- Google's own docs: depth-from-motion (no dedicated depth hardware
  required) merged with ToF sensor data where present; "most accurate when
  the device is half a meter to about five meters away"; a separate **Raw
  Depth API** trades full-frame coverage for per-pixel accuracy plus an
  explicit confidence image [vendor, Google docs]. Not every ARCore-
  certified device supports the Depth API — Google gates it by processing
  power [vendor, Google docs].
- This is architecturally weaker than LiDAR (depth-from-motion needs the
  camera to move, which is itself capture friction and a source of
  session-to-session pose variance) and weaker than a dedicated ToF sensor
  where absent. No independent accuracy/repeatability numbers were located
  in this pass.
- REPEATABILITY: no published data found.
- Verdict TRIAL: worth using as the Android depth fallback where supported,
  but it is a lower floor than iOS's LiDAR path and needs its own in-house
  validation before being trusted for anything beyond coarse foreground/
  background use, mirroring Apple's own caveat about non-LiDAR depth being
  unsuitable for absolute measurement.

### 3.11 COLMAP

- URL: https://github.com/colmap/colmap — accessed 2026-08-28. Very active
  (pushed same day as this dossier), 12,581 stars, 704 open issues
  [independent, GitHub API]. BSD license [independent, per search result and
  long-standing public knowledge — the specific LICENSE file text was not
  re-fetched in this pass].
- The reference classical SfM+MVS pipeline: incremental structure-from-motion
  to recover poses + sparse structure, then PatchMatch stereo for dense
  reconstruction [vendor, project page summary].
- Capture friction is the disqualifying trait for this product's primary
  loop: needs tens to hundreds of images, works best with deliberate
  coverage (walk-around capture), and is designed around **rigid** scenes —
  it has no built-in non-rigid/deformable handling, so a breathing, swaying
  human will produce ghosting, blurred geometry, or outright reconstruction
  failure unless every image is effectively simultaneous (a synchronized
  multi-camera rig) or the subject is held rigidly still for the whole
  capture, which itself is exactly the "stand still for 40 seconds" friction
  class the product brief explicitly penalizes.
- What it is genuinely good for in this product: an **offline ground-truth
  generator**. Run it once, with a rig, on a small number of real bodies to
  produce validated 3D references that other cheap monocular models can be
  benchmarked against in-house. Not a candidate for the daily user-facing
  capture loop.

### 3.12 Apple Object Capture (`PhotogrammetrySession` / `ObjectCaptureSession`)

- Docs: https://developer.apple.com/documentation/realitykit/photogrammetrysession ,
  https://developer.apple.com/documentation/realitykit/objectcapturesession —
  accessed 2026-08-28.
- Native, on-device (with an option to hand the heavy lifting to a Mac),
  20-200 close-up images recommended, and if the images are HEIC with
  embedded depth (i.e., captured via `ObjectCaptureSession` on a LiDAR
  device), the API automatically recovers true metric scale [vendor, Apple
  docs].
- This is explicitly an **object**-capture pipeline, not a human-body one.
  Apple's own guidance and the WWDC sessions describing it (WWDC21 "Create 3D
  models with Object Capture", WWDC24 "area mode") are framed around static
  rigid objects and now room-scale "area mode" — nothing in the fetched
  documentation claims support for a live, breathing subject, and the
  underlying photogrammetry approach shares COLMAP's rigid-scene assumption.
  Using it on a person would inherit the same non-rigidity failure mode as
  COLMAP, likely worse given the tighter image-count / capture-time budget
  consumers will tolerate for a human subject versus an inanimate object.
- REPEATABILITY: no published data found.
- Verdict TRIAL, scoped narrowly: worth prototyping only for a
  near-motionless target (e.g., "scan this exact patch of my forearm resting
  on a table" style goals from the product brief), not for whole-body or
  face capture where subject motion during the 20-200 shot sequence is
  unavoidable.

### 3.13 Single-view clothed-human reconstruction family (ICON, ECON, SIFU, PSHuman, SiTH) and the SMPL/SMPL-X trap

- ICON: https://github.com/YuliangXiu/ICON — dormant, no push activity found
  since 2023-11-23 [independent, GitHub API]. Superseded by ECON per the
  authors' own repo description ("ICON belongs to the past, ECON is the
  future") [independent, README quote via search result].
- ECON: https://github.com/YuliangXiu/ECON — last push 2024-09-17
  [independent, GitHub API], also effectively dormant (no activity in ~2
  years as of this dossier's accessed date). License, fetched directly
  2026-08-28: a Max Planck Institute "Software Copyright License for
  non-commercial scientific research purposes," explicitly prohibiting "any
  use for commercial, pornographic, military, or surveillance purposes,"
  forbidding redistribution/sublicensing, and requiring a separate email to
  `ps-license@tue.mpg.de` for commercial terms [independent, exact LICENSE
  quote]. **And** ECON's pipeline requires fitting a SMPL-X body model as an
  intermediate step — SMPL-X itself carries its own, separate non-commercial
  license (see below). This is a double-lock: even if ECON's own license
  were resolved, the SMPL-X dependency underneath it is a second gate.
- **The SMPL/SMPL-X trap, generalized**: SMPL, SMPL-X, and STAR (the
  parametric body-model family nearly every academic human-reconstruction
  paper since ~2018 builds on, including ICON/ECON/PSHuman/SiTH/most
  Gaussian-avatar work) are licensed by the Max Planck Institute for
  "non-commercial scientific research, non-commercial education, or
  non-commercial artistic projects" only [vendor, smpl-x.is.tue.mpg.de model
  license page, per search-result quote]. Commercial use requires a paid
  sub-license through **Meshcapade**, the Max Planck-appointed exclusive
  commercial sub-licensor [independent, per Meshcapade's own wiki and press
  materials referenced in search results]. Practically every "clothed human
  from a single photo" academic repo surveyed here inherits this
  restriction transitively, regardless of what license the repo's own code
  carries — this is the single most important licensing finding in this
  entire dossier and generalizes far beyond the four repos named below.
- PSHuman: https://github.com/pengHTYX/PSHuman — code MIT [independent,
  GitHub API, last push 2024-12-11], but built on cross-scale multiview
  diffusion (an image-generation prior, itself possibly RAIL-licensed) plus
  SMPL-X fitting and "explicit remeshing" [vendor, arXiv:2409.10141
  abstract]. The MIT badge on the code is true and simultaneously
  misleading about whether the *pipeline* is shippable.
- SiTH: https://github.com/SiTH-Diffusion/SiTH — code MIT [independent,
  GitHub API, last push 2025-02-24, moderately active], image-conditioned
  diffusion for back-view hallucination plus a SMPL-based canonical-space
  fit [vendor, arXiv:2311.15855 abstract]. Same trap pattern as PSHuman.
- SIFU: no independently-confirmed, actively-maintained repo with a clear
  LICENSE file was located in this pass; treated as UNVERIFIED and low
  adoption signal rather than actively rejected on license grounds
  specifically — the more defensible rejection reason is simply "insufficient
  evidence of a shippable, licensed artifact."
- Common failure mode across the whole family, independent of licensing: all
  of them are single-*photo* (not video) reconstruction models that hallucinate
  the unseen side of the body from a learned prior — they are not measuring
  the back of a real person, they are guessing what a statistically plausible
  back looks like conditioned on the visible front. That is a fundamentally
  different epistemic category from a measurement: it is generative
  completion, and treating its output as if it were an observation of the
  subject's actual back-of-body geometry would be a category error for a
  measurement product, independent of any license question. **REPEATABILITY:
  no published data found for any of these on repeat-session variance**, and
  the generative-hallucination property makes "repeatable" itself a
  slippery concept here — a diffusion model asked twice may not even
  hallucinate the same unseen geometry twice.

### 3.14 3D Gaussian Splatting for humans (GauHuman, GaussianBody, SplatArmor, 3DGA, etc.)

- No single canonical, broadly-adopted repo was identified to anchor a
  license/maintenance check against — this is an active, fragmented research
  area with many concurrent papers (2024-2025-2026) rather than one dominant
  implementation, per the search results surveyed (GauHuman, GaussianBody,
  SplatArmor, 3DGA, plus late-2025 relightable/dynamic-avatar work).
- Structural fact that matters more than any individual repo's license: **all
  surveyed methods in this family are per-subject optimization**, i.e., they
  train (or heavily fine-tune) a Gaussian representation *for one person from
  a video of that person*, taking on the order of minutes (best case) to
  hours, not a feed-forward zero-shot inference. This is architecturally
  incompatible with "measure me in seconds today, again in seconds next
  week" — even if the reconstruction quality were perfect, the latency class
  is wrong for a daily-use consumer loop, and re-optimizing per session would
  reintroduce exactly the init-dependent epsilon(t) drift the product brief
  calls fatal (different optimization run, different local minimum, same
  person).
- Verdict ASSESS, not HOLD, because a future variant that is feed-forward
  (predicts Gaussians from one/few images without per-subject training,
  analogous to what VGGT/DA3 do for point maps) would flip this calculus —
  worth re-checking this sub-area periodically rather than closing the door.

### 3.15 Geometry primitives — the composable set, and the browser-porting problem

The mandate is explicit that this section is partly design work, since the
reusable-library literature for *human-body* geometric measurement
specifically is thin. Below is what exists, and the primitive set this
product should standardize on.

**What the libraries actually give you, verified where fetched:**

- `trimesh` (MIT) exposes exactly the primitives an anthropometry pipeline
  needs on a mesh: `volume`, `area`, `section()` (single-plane intersection
  curve — this is the mesh-slice-to-circumference operation), `section_multiplane()`
  (batch of parallel slices — e.g., every 1cm up a limb), `convex_hull`,
  `is_watertight`, `moment_inertia` [independent, trimesh docs fetch,
  2026-08-28]. This is close to a complete reference implementation of what
  this product's cross-sectional-circumference measurement should compute,
  once a mesh exists.
- `Open3D` (MIT) covers ICP-style registration (same-target-over-time
  alignment — directly relevant to the product's "register against the SAME
  physical target" requirement), manifold/watertightness/self-intersection
  checks, and RGB-D-to-TSDF fusion (a path from an RGB-D stream, e.g. LiDAR
  frames, to a mesh) [independent, docs fetch — note the fetch did not
  surface `get_volume()`/`compute_convex_hull()` explicitly on the page
  visited, though these are established, long-standing parts of Open3D's
  `TriangleMesh`/`PointCloud` API from general knowledge; re-verify against
  the current API reference before relying on exact method names, flagged
  `[inference]`].
- `libigl` (dual MPL-2.0/GPL-3.0) is the academic reference for the
  **heat-method geodesic distance** (Crane et al.) and discrete curvature
  operators, with a citable, well-tested implementation
  [independent, GitHub + LICENSE fetch]. `potpourri3d` (MIT) wraps the same
  heat-method family (via `geometry-central`) in friendlier Python bindings
  [independent, PyPI/GitHub]. `pygeodesic` (MIT) instead wraps the *exact*
  Mitchell-Mount-Papadimitriou algorithm via a Cython/C++ port of Kirsanov's
  implementation [independent, GitHub/PyPI] — exact but asymptotically
  slower than the heat method's near-linear approximate solve.
- `CGAL`'s `Polygon_mesh_processing` package covers self-intersection
  testing, Hausdorff distance, and curvature estimation; CGAL more broadly
  also has dedicated volume/area computation and boolean-operation packages
  from general knowledge of the library, though the specific docs page
  fetched in this pass did not surface those functions directly — re-verify
  the exact package/function names before depending on them
  `[inference, needs re-verification]`. Licensing is the disqualifying issue
  regardless: CGAL is dual GPL-3.0/commercial, and a GPL-3 dependency is
  incompatible with shipping closed client code without either open-sourcing
  the whole bundle under GPL-3 or purchasing a commercial CGAL license from
  GeometryFactory [prior knowledge, re-verify pricing/terms before any
  decision that depends on it].
- `PyVista`/VTK (MIT/BSD-3) is the best *visualization-plus-analysis*
  combination surveyed, good for an internal validation/QA tool, not for
  the shipped browser client.
- `scikit-image` (`regionprops`, BSD-3) is the 2D analog — area, perimeter,
  eccentricity, centroid on labeled 2D regions. This product's current 2D
  pixel-plane analysis (`src/analysis/pixels.ts`, `body.ts`) is already
  doing scikit-image-shaped work natively in TypeScript, which is the right
  call for a browser-only, no-Python-runtime product; scikit-image itself is
  useful here only as an *algorithm reference*, not a dependency.
- `potrace` (GPL-2 for the reference C implementation; note the license, it
  would carry the same copyleft problem as CGAL if the reference binary or a
  direct C-derived port were embedded) turns a binary raster mask into a
  smooth closed vector contour — relevant as the *2D* analog of "slice a
  mesh, get a closed curve, measure its perimeter," useful for the silhouette
  path even without any 3D geometry at all. A from-scratch or differently-
  licensed contour-tracing implementation (e.g., a simple TS marching-squares
  + moving-average smoothing, which is not hard to write) sidesteps the GPL
  question entirely for a product this size.

**The finding almost nobody states explicitly, and this dossier's most
important structural conclusion:** essentially every serious geometry-
processing library surveyed above — trimesh, Open3D, libigl, CGAL, PyVista/
VTK, potpourri3d, pygeodesic — is **Python-and/or-C++-native**, evaluated and
distributed for a server-side or desktop-scientific-computing audience. This
product is a browser-only, on-device, no-egress web app. That is a hard
architectural mismatch, not a minor porting inconvenience:

- Some of these could in principle be compiled to WASM (libigl is
  header-only C++ and a plausible Emscripten target; Open3D and CGAL, with
  their heavy Boost/Eigen/GMP dependency trees, are much harder WASM targets
  and were not found to have an official, current WASM build in this pass).
- None of the above were found to have an official, current, maintained
  WASM/npm distribution as of this dossier's accessed date — this was not
  exhaustively re-searched for every library given the session's search
  budget, so treat "none found" as **absence of evidence**, not
  confirmed absence, and worth a dedicated follow-up pass specifically on
  "does library X have an official WASM build" before assuming the gap is
  real for any single library.
- The realistic path for this product is therefore almost certainly to
  **re-implement the small composable primitive set natively in TypeScript**,
  using the above libraries purely as *reference semantics and validation
  oracles* (run trimesh/Open3D offline in a Python validation harness against
  the same test meshes the TS implementation is checked against), rather than
  trying to ship any of them as a runtime dependency in the browser bundle.
  This mirrors exactly what the product has already done for 2D
  (`src/analysis/pixels.ts` reimplements scikit-image-shaped operations
  natively rather than embedding scikit-image) and should be repeated for
  the 3D case once a depth/point-cloud source exists to operate on.

**Proposed minimal composable primitive set** (the actual design contribution
this section owes the mandate), each with the OSS reference implementation to
validate against and its license:

1. **Point cloud → oriented mesh** (Poisson surface reconstruction or ball-
   pivoting on a depth-lifted point cloud). Reference: Open3D
   `create_from_point_cloud_poisson` (MIT) [inference — exact method name
   from general Open3D API knowledge, not re-verified against current docs
   in this pass].
2. **Rigid registration of a mesh/point-cloud against a prior session's
   scan of the same target** (ICP or a feature-based variant). This is the
   single most product-critical primitive: it *is* "register against the
   SAME physical target over time." Reference: Open3D's ICP pipeline (MIT),
   confirmed to exist in the library [independent, general knowledge of
   Open3D, core feature, not specifically re-fetched this pass].
3. **Plane-mesh intersection → closed curve** (cross-sectional slicing).
   Reference: `trimesh.section()` (MIT) [independent, docs fetch].
4. **Closed curve → perimeter, with an explicit choice between raw-mesh
   perimeter and a convex-hull (or taut-string/rubber-band) approximation**.
   This distinction is not cosmetic: the anthropometry-from-3D-scan
   literature explicitly notes that circumference is computed "by slicing
   the point cloud with a perpendicular plane, finding the 2D convex hull to
   better simulate the taut tape or band, and measuring the length of the
   closed curve" [independent, per search-result synthesis of digital-
   anthropometry literature (PMC7909596 and related), specific PDF tables
   not independently re-read in this pass] — i.e., a real tape measure does
   NOT dip into every skin fold and muscle groove the way a raw mesh
   cross-section would; it takes the convex, taut path. A raw-mesh
   perimeter and a convex-hull perimeter of the same slice will systematically
   differ, and the direction/magnitude of that difference depends on local
   soft-tissue geometry (more concave = bigger gap). For **longitudinal**
   tracking specifically, either choice can work as long as it's applied
   *consistently* — the fatal mistake would be silently switching between
   raw-perimeter and convex-hull-perimeter across sessions, which would
   inject a step-change indistinguishable from real body change.
5. **Geodesic distance on a mesh** (for tracking a fixed anatomical
   landmark-to-landmark path length, or non-planar "distance across a
   curved surface" queries like eye-bag or jaw-swelling extent). Reference:
   heat method via `potpourri3d`/libigl (both MIT/dual-license-but-heat-
   method-itself-unencumbered) for speed, or `pygeodesic`'s exact MMP (MIT)
   where exactness matters more than the heat method's smoothing
   approximation [independent, per fetches above].
6. **Local curvature estimation** (mean/Gaussian curvature per vertex or
   patch) — useful for lesion/bump detection on a 3D surface as the
   natural 3D generalization of the current 2D high-pass-then-blob-count
   lesion approach in `src/analysis/`. Reference: libigl's discrete
   curvature operators or CGAL's curvature estimation in
   `Polygon_mesh_processing` (dual-licensed either way) [independent/
   inference per above].
7. **Volume of a (possibly partial/non-watertight) surface patch** — needed
   for goals like "is this swelling going down" where a closed-volume
   question is more natural than a circumference. Reference: `trimesh.volume`
   requires watertightness; a partial/open patch needs either hole-filling
   first or a different formulation (e.g., signed volume relative to a
   reference plane, or comparing surface-area-normalized bulge height) — no
   off-the-shelf library was found in this pass that solves "volume of an
   open patch" directly; this is one of the genuinely unsolved design
   questions this dossier flags rather than answers (see §7).
8. **Symmetry-plane estimation** (find the subject's approximate bilateral
   mirror plane — useful for goals like comparing left vs right calf, or
   detecting asymmetric swelling). No dedicated, actively-maintained,
   permissively-licensed off-the-shelf library was identified for this
   specific operation in the time available for this pass (this was one of
   the last-priority searches and the session's web-search budget was
   exhausted before it could be run) — flagged as an **open gap requiring
   its own follow-up search pass**, not resolved here. The standard academic
   approach (ICP-style optimization of a reflection transform that
   minimizes point-to-point or point-to-plane distance between the mesh and
   its own mirror image) is straightforward to reimplement on top of
   primitive #2 above (registration) without a dedicated library, so the
   absence of a library is a minor gap, not a blocker `[inference]`.

## 4. Compositions

- **BEST MONOLITHIC**: Apple ARKit LiDAR (`ARDepthData`) on supported iOS
  devices, feeding `trimesh`-equivalent-in-TS primitives directly. One
  vendor, one platform, zero third-party model weights, zero egress, real
  metric scale from hardware. Justification: nothing else surveyed gets
  metric depth this cheaply (zero inference cost, hardware confidence map
  included) or this safely (no license question at all) — the cost is
  device coverage, not architecture.
- **BEST COMPOSED**: LiDAR depth where present, MoGe-2 (or, pending its own
  eval, Metric3D v2 once its commercial-status email is resolved) as the
  monocular metric-depth fallback on non-LiDAR devices, trimesh-equivalent
  slicing/geodesic/registration primitives reimplemented natively in TS on
  top of whichever depth source produced the point cloud, with an offline
  Open3D/trimesh Python harness used only for validating the TS
  reimplementation against reference meshes (never shipped to the browser).
  Justification: covers the real device fleet (LiDAR iOS, non-LiDAR iOS,
  Android) with the best available metric-depth signal on each tier, while
  keeping the actual measurement math auditable, dependency-light, and
  in-house rather than reliant on a Python geometry stack that cannot ship
  to a browser anyway.
- **BEST COMMERCIAL MVP**: skip depth/3D entirely for v1 and validate demand
  with the 2D silhouette-ellipse approach already in `src/analysis/body.ts`,
  using this dossier's findings only to replace the fixed `DEPTH_RATIO`
  constants with an *occasionally-measured* real depth-to-width ratio (one
  LiDAR or MoGe-2 capture, cached, reused as a per-user personalized prior
  for subsequent fast 2D-only sessions) rather than adopting full 3D capture
  as the default daily loop. Justification: full 3D capture (of any kind
  surveyed here) is strictly higher friction than a single 2D photo; this
  gets most of the accuracy benefit of depth (a real, personalized
  depth-to-width ratio instead of a population-average guess) at close to
  zero added daily friction, deferring the harder problems (registration,
  geodesics, volumes) until there's product evidence they're worth building.
- **BEST OPEN SELF-HOSTED**: COLMAP (BSD) + Open3D (MIT) Python pipeline run
  server-side as an offline ground-truth/validation harness against a small
  panel of real, consenting bodies, specifically to benchmark the on-device
  candidates (LiDAR, MoGe-2, Depth Pro) against something better than each
  other. Justification: this is the only combination in the whole survey
  that is fully open, fully self-hostable, license-clean, and good enough
  as *ground truth* — it is disqualified from the live product only by
  capture friction, which is exactly why it belongs in a validation harness
  instead.
- **BEST MOBILE**: Apple ARKit LiDAR path on iOS, ARCore Depth API as the
  (materially weaker, needs its own validation) Android counterpart; no
  third-party mobile SDK surveyed (Polycam/Luma/Scaniverse/KIRI) is
  admissible given they all require a cloud round-trip for their full
  pipeline, which is a direct conflict with the product's on-device/no-egress
  commitment stated in the mandate.

## 5. Longitudinal verdict

**Would any of this detect a small within-person change over weeks?**
Conditionally yes, but every candidate surveyed here has the same structural
gap: **none of the depth or reconstruction models reviewed publish a
test-retest, scan-rescan, or session-to-session repeatability number**. Every
number found in the literature for these specific models is single-frame,
single-session accuracy against a ground truth (LiDAR-vs-TLS, model-vs-
Kinect-GT, etc.), which is a different question from "if I photograph the
same person's forearm today and again in nine days, how much does the
estimate move for reasons that have nothing to do with real change."

The one place genuine longitudinal repeatability data *does* exist in this
survey is not a depth or reconstruction model at all — it's the
**anthropometry-from-3D-scan validation literature** (§3.15 references,
Prism-Labs/Frontiers-in-Medicine study, Styku reliability study, Naked
Labs comparison): reported numbers there include TEM ≈0.5cm / 0.9% across
common body circumferences [independent, per search-result synthesis of the
cited literature], ICC as high as 0.98 for a commercial scanner's test-retest
correlation [independent, per search-result synthesis], and CV ranging
0.4%-2.7% depending on anatomic site for one system vs 0.2%-0.4% for manual
tape measurement at the same sites [independent, per search-result
synthesis — none of these specific papers were independently re-read in full
in this pass; treat the exact decimal values as needing re-verification
against the primary PDF before being quoted as fact in a spec]. Two things
follow from this: (a) it is achievable — a well-built pipeline built on top
of *some* depth/reconstruction source, plus a non-rigid avatar-normalization
step, plausibly gets into the same TEM ballpark as commercial body scanners;
(b) none of the underlying *models* surveyed in this dossier (Depth Pro,
Metric3D, MoGe-2, VGGT, etc.) is the thing being validated in that
literature — the validated systems are closed commercial products (Styku,
Naked Labs, Prism Labs) whose internal depth/reconstruction stack is not
publicly disclosed in what was fetched. This product cannot borrow their
repeatability numbers; it can only use them as an existence proof of what's
achievable and as a target to benchmark its own pipeline against.

**Dominant error term, by candidate class:**

- **Single-image metric depth models** (Depth Pro, Metric3D v2, MoGe-2,
  UniDepth): dominant term is almost certainly **scale/focal-length
  sensitivity and pose/framing variance** — none were trained or evaluated
  specifically on close-range human-body imagery, so their metric-scale
  estimate on a body-scale subject at arm's length is an out-of-distribution
  extrapolation from scene-scale training data, and small changes in camera
  distance or angle between sessions could plausibly move the estimate more
  than real body change would. **Unverified — needs an in-house test-retest
  pass before trusting any of them longitudinally.**
- **LiDAR (`ARDepthData`)**: dominant term is likely **subject motion during
  capture** (breathing, sway) given the ≈10mm dynamic-vs-sub-mm-static gap
  reported in the independent surveying literature [independent, per §3.9],
  rather than sensor drift — the sensor itself is stable and does not need a
  learned model, so its bias should be *fixed*, not drifting, which is
  exactly the FINE case in the product brief's framing, conditional on
  capture protocol controlling for subject motion (e.g., a brief hold-still
  cue).
- **Video/temporal models** (Video Depth Anything, DepthCrafter): dominant
  term within a single clip is well-controlled (that is their whole point —
  TAE numbers in §3.5 support this), but **across separate sessions** they
  offer no advantage at all over the single-image case, since each new
  session is a fresh clip with no temporal link to the prior one.
- **Reconstruction pipelines assuming rigidity** (COLMAP, Apple Object
  Capture): dominant term is **non-rigidity itself** — breathing and
  postural sway during a multi-shot capture directly violates the rigid-
  scene assumption these pipelines are built on, producing blur, ghosting,
  or reconstruction failure rather than a small, stable bias. This is the
  FATAL case, not the fine one, and is the strongest single argument in this
  dossier against ever putting a classical multi-view photogrammetry loop in
  the critical path of a daily human-measurement product.
- **Feed-forward multi-view models** (VGGT, DA3, DUSt3R/MASt3R): unclear —
  these were designed for static scenes/objects and their behavior on a
  handful of frames of a swaying human was not found addressed in the
  papers/summaries reviewed. This is a genuinely open question worth its own
  small experiment (`[inference]`, flagged as an open gap in §7) rather than
  a wait-and-see: if these degrade gracefully on mild non-rigidity (unlike
  COLMAP, which fails hard on it), that would be a significant finding
  either way.
- **Single-photo generative human reconstruction** (ICON/ECON/SIFU/PSHuman/
  SiTH): dominant term is **hallucination variance**, a fundamentally
  different and arguably worse failure mode than pose/lighting drift,
  because it is not measurement noise at all — it is the model's learned
  prior filling in unobserved geometry, which is a different physical
  quantity each time depending on model stochasticity, and licensing issues
  make this moot for shipping anyway (§3.13).

## 6. Kill list

- **UniDepth v2** — license (CC-BY-NC-4.0 blocks commercial shipping outright).
- **ZoeDepth** — abandoned (archived by maintainer isl-org); superseded by
  the Depth Anything and Metric3D lines.
- **DepthCrafter** — license (explicit "refrain from...any commercial or
  production purposes under any circumstances").
- **DUSt3R / MASt3R** — license (CC BY-NC-SA 4.0, ShareAlike compounds the
  restriction onto any fine-tune).
- **ICON** — abandoned (no activity since 2023) + license (MPI non-commercial)
  + dependency trap (SMPL-X).
- **ECON** — abandoned (no activity since 2024) + license (MPI non-commercial)
  + dependency trap (SMPL-X).
- **PSHuman** — dependency trap (SMPL-X + diffusion-prior licensing,
  despite permissively-licensed top-level code).
- **SiTH** — dependency trap (SMPL + diffusion-prior licensing, despite
  permissively-licensed top-level code).
- **SIFU** — unreproducible (no clearly maintained, license-verifiable repo
  located in this pass).
- **COLMAP for the live capture loop** (not for offline ground truth) —
  friction (tens-to-hundreds of images, rigid-scene assumption breaks on a
  live human) + temporal instability under non-rigidity.
- **Apple Object Capture for whole-body/face capture** (not for a
  near-motionless small patch) — friction + rigid-scene assumption, same
  failure class as COLMAP.
- **Polycam / Luma AI / Scaniverse / KIRI Engine** — architectural
  (mandatory cloud round-trip conflicts with the no-egress commitment); also
  price (recurring subscription for the tiers with useful export formats).
- **Per-subject Gaussian-splat human avatars** (GauHuman et al.) — friction
  (minutes-to-hours of per-subject optimization is the wrong latency class
  for a daily-use consumer loop) + temporal instability (re-optimizing per
  session reintroduces init-dependent drift).
- **CGAL** — license (GPL-3.0 copyleft incompatible with a closed browser
  bundle absent a purchased commercial license) + dependency hell (Boost/
  GMP/Eigen chain makes a WASM port a serious undertaking, not attempted by
  anyone found in this pass).
- **libigl's GPL-licensed modules specifically** (the MPL-2.0-licensed core
  is fine) — license, same copyleft concern as CGAL, module-by-module.
- **potrace (reference C implementation)** — license (GPL-2), if the
  reference binary/source were embedded directly rather than reimplemented;
  the *algorithm* (raster-to-vector contour tracing) is fine to reimplement
  independently.

## 7. Open gaps

- **No repeatability data exists, anywhere, for the actual depth/
  reconstruction models surveyed** (Depth Pro, Metric3D v2, MoGe-2, VGGT,
  DA3, UniDepth, ZoeDepth, Marigold, DepthCrafter, Video Depth Anything).
  Every accuracy number found is single-shot vs. ground truth. This is the
  single largest gap in the whole dossier and the first thing to close with
  an in-house test-retest study before committing to any of them for the
  live product.
- **No study was found evaluating any of these monocular depth models
  specifically on close-range human body/skin imagery** (all training/eval
  data referenced — Hypersim, vKITTI, CO3D, ScanNet, etc. — is room-scale or
  object-scale, not "a phone 40cm from a forearm"). Domain-gap risk is real
  and unquantified.
- **How feed-forward multi-view models (VGGT, DA3, DUSt3R/MASt3R) behave on
  a mildly non-rigid subject** (a person breathing/swaying across 2-5 quick
  handheld phone photos) was not found addressed anywhere in the literature
  reviewed. This is a concrete, cheaply-answerable experiment this product
  should just run rather than keep researching.
- **"Volume of a partial, non-watertight mesh patch"** has no off-the-shelf
  library answer identified in this pass (§3.15 item 7) — needed for any
  "is this swelling reducing" goal and currently an open design problem, not
  just a missing library.
- **Symmetry-plane estimation** has no dedicated library identified in the
  time available (§3.15 item 8) — the fallback (reimplement via ICP-style
  reflection-transform optimization) is plausible but unverified in this
  pass; deserves its own short follow-up search.
- **Whether Metric3D v2's weights carry any restriction beyond its
  permissive BSD-2 code license** was left genuinely ambiguous by the
  authors' own README (a request to "contact us" for commercial use, with
  no restriction visible in the LICENSE file itself). This needs an actual
  email exchange with the authors, not more searching, to resolve.
- **Whether any of trimesh/Open3D/libigl/CGAL/potpourri3d/pygeodesic has an
  official, currently-maintained WASM/browser build** was not exhaustively
  checked for every library (session search budget ran out before this
  could be done systematically) — worth one dedicated follow-up pass before
  concluding the "reimplement natively in TS" strategy in §3.15 is the only
  option, since an official WASM build for even one of these (most plausibly
  libigl, being header-only C++) would materially change the build-vs-adopt
  calculus for the geometry-primitives layer.
- **Independent (non-vendor, non-paper-self-reported) accuracy comparisons
  between Depth Pro, Metric3D v2, MoGe-2, and UniDepth on a common benchmark**
  were not located in this pass — the comparisons available are each paper's
  own claims against its own selected baselines, not a neutral third-party
  bake-off. Worth checking academic benchmark leaderboards (e.g., whatever
  the current standard zero-shot-metric-depth leaderboard is) directly in a
  follow-up pass.

## 8. Sources

All accessed 2026-08-28 unless otherwise noted.

- Apple Depth Pro: https://github.com/apple/ml-depth-pro ,
  https://github.com/apple/ml-depth-pro/blob/main/LICENSE ,
  https://arxiv.org/abs/2410.02073 ,
  https://machinelearning.apple.com/research/depth-pro
- Depth Anything V2: https://github.com/DepthAnything/Depth-Anything-V2 ,
  https://huggingface.co/depth-anything/Depth-Anything-V2-Large ,
  https://github.com/DepthAnything/Depth-Anything-V2/issues/245 ,
  https://depth-anything-v2.github.io/
- Depth Anything 3: https://github.com/bytedance-seed/Depth-Anything-3 ,
  https://arxiv.org/abs/2511.10647 , https://depth-anything-3.github.io/ ,
  https://huggingface.co/papers/2511.10647
- Video Depth Anything: https://github.com/DepthAnything/Video-Depth-Anything ,
  https://openaccess.thecvf.com/content/CVPR2025/html/Chen_Video_Depth_Anything_Consistent_Depth_Estimation_for_Super-Long_Videos_CVPR_2025_paper.html ,
  https://videodepthanything.github.io/
- Metric3D v2: https://github.com/YvanYin/Metric3D ,
  https://github.com/YvanYin/Metric3D/blob/main/LICENSE ,
  https://github.com/YvanYin/Metric3D/blob/main/README.md ,
  https://arxiv.org/pdf/2404.15506 , https://jugghm.github.io/Metric3Dv2/
- UniDepth: https://github.com/lpiccinelli-eth/UniDepth ,
  https://openaccess.thecvf.com/content/CVPR2024/papers/Piccinelli_UniDepth_Universal_Monocular_Metric_Depth_Estimation_CVPR_2024_paper.pdf
- ZoeDepth: https://github.com/isl-org/ZoeDepth
- Marigold: https://marigoldmonodepth.github.io/ ,
  https://huggingface.co/prs-eth/marigold-depth-v1-0 ,
  https://huggingface.co/prs-eth/marigold-depth-v1-1 ,
  https://arxiv.org/abs/2312.02145
- DepthCrafter: https://github.com/Tencent/DepthCrafter ,
  raw LICENSE fetched from
  https://raw.githubusercontent.com/Tencent/DepthCrafter/main/LICENSE ,
  https://arxiv.org/abs/2409.02095
- MoGe / MoGe-2: https://github.com/microsoft/MoGe ,
  https://raw.githubusercontent.com/microsoft/MoGe/main/LICENSE ,
  https://arxiv.org/html/2507.02546v1
- VGGT: https://github.com/facebookresearch/vggt ,
  https://raw.githubusercontent.com/facebookresearch/vggt/main/README.md ,
  https://arxiv.org/html/2503.11651v1 ,
  https://huggingface.co/facebook/VGGT-1B-Commercial (referenced in README)
- DUSt3R: https://github.com/naver/dust3r ,
  https://raw.githubusercontent.com/naver/dust3r/main/LICENSE
- MASt3R: https://github.com/naver/mast3r
- COLMAP: https://github.com/colmap/colmap , https://colmap.github.io/
- Apple Object Capture: https://developer.apple.com/documentation/realitykit/photogrammetrysession ,
  https://developer.apple.com/documentation/realitykit/objectcapturesession ,
  https://developer.apple.com/videos/play/wwdc2021/10076/ ,
  https://developer.apple.com/videos/play/wwdc2024/10107/
- Apple ARKit LiDAR depth: https://developer.apple.com/documentation/avfoundation/avdepthdata/accuracy ,
  https://developer.apple.com/documentation/arkit/ardepthdata ,
  https://developer.apple.com/documentation/arkit/ardepthdata/confidencemap
- ARCore Depth API: https://developers.google.com/ar/develop/depth ,
  https://developers.google.com/ar/develop/java/depth/raw-depth
- Polycam/Luma/Scaniverse/KIRI: https://www.nianticspatial.com/products/capture
  (redirect target of scaniverse.com), https://www.skyebrowse.com/news/posts/polycam-review ,
  https://swiftwand.com/en/smartphone-3d-scanning-app-comparison-2026-en/
- Gaussian Splatting for humans: arXiv:2401.09720 (GaussianBody),
  arXiv:2512.09335, arXiv:2605.23672 (RiGS),
  https://www.researchgate.net/publication/384442709_GauHuman_Articulated_Gaussian_Splatting_from_Monocular_Human_Videos
- ICON / ECON: https://github.com/YuliangXiu/ICON ,
  https://github.com/YuliangXiu/ECON ,
  https://raw.githubusercontent.com/YuliangXiu/ECON/master/LICENSE ,
  https://icon.is.tue.mpg.de/
- PSHuman: https://github.com/pengHTYX/PSHuman ,
  https://arxiv.org/html/2409.10141v1
- SiTH: https://github.com/SiTH-Diffusion/SiTH , https://arxiv.org/pdf/2311.15855
- SMPL/SMPL-X licensing: https://smpl-x.is.tue.mpg.de/modellicense.html ,
  https://smpl.is.tue.mpg.de/modellicense.html ,
  https://github.com/Meshcapade/wiki/blob/main/wiki/SMPL.md ,
  https://meshcapade.com/smpl/
- trimesh: https://github.com/mikedh/trimesh ,
  https://raw.githubusercontent.com/mikedh/trimesh/main/LICENSE.md ,
  https://trimesh.org/trimesh.base.html
- Open3D: https://github.com/isl-org/Open3D ,
  https://raw.githubusercontent.com/isl-org/Open3D/main/LICENSE ,
  https://www.open3d.org/docs/release/tutorial/geometry/mesh.html
- libigl: https://github.com/libigl/libigl ,
  https://raw.githubusercontent.com/libigl/libigl/main/LICENSE.GPL ,
  https://www.cs.cmu.edu/~kmcrane/Projects/HeatMethod/
- CGAL: https://github.com/CGAL/cgal ,
  https://doc.cgal.org/latest/Polygon_mesh_processing/index.html
- PyVista: https://github.com/pyvista/pyvista ,
  https://raw.githubusercontent.com/pyvista/pyvista/main/LICENSE ,
  https://pyvista.org/
- Geodesics: https://github.com/nmwsharp/potpourri3d ,
  https://github.com/mhogg/pygeodesic , https://pypi.org/project/potpourri3d/1.0.0/
- Body-scan anthropometry reliability literature (search-result synthesis,
  primary PDFs not independently re-read in full):
  https://www.ncbi.nlm.nih.gov/pmc/articles/PMC7909596/ (digital anthropometry
  circumference methodology, convex hull),
  https://link.springer.com/article/10.1186/s12938-025-01480-8 (smartphone/
  tablet 3D scanner systematic review),
  https://www.frontiersin.org/journals/medicine/articles/10.3389/fmed.2024.1485450/full
  (Prism Labs smartphone non-rigid avatar reconstruction, TEM/ICC numbers,
  fetched directly 2026-08-28),
  https://doi.org/10.16966/2380-5528.122 (3D body scanner central-obesity
  reliability), https://www.ncbi.nlm.nih.gov/pmc/articles/PMC4880916/ (3D
  laser-based anthropometry reliability vs classical),
  https://commons.und.edu/cgi/viewcontent.cgi?article=1060&context=ehb-fac
  (Styku reliability)
- iPhone/iPad LiDAR independent accuracy studies (search-result synthesis,
  primary PDFs not independently re-read in full):
  https://www.researchgate.net/publication/370529618 (iPad Pro LiDAR indoor
  mapping), https://www.mdpi.com/1424-8220/25/19/6141 (iPhone LiDAR streambed
  mapping accuracy, MDPI Sensors 2025)
- Existing repo baseline: `src/analysis/body.ts` (read directly, this repo,
  2026-08-28).

---

**Overall confidence note**: the license findings for named repos (fetched
LICENSE files directly) are high-confidence [independent]. The specific
numeric accuracy/repeatability claims attributed to papers in §3 are, in
several cases, one level removed from the primary source — they were
extracted from a search engine's summary of the paper/abstract rather than
from an independent re-read of the full PDF's results tables, and are
flagged inline wherever that applies. Before any of these numbers goes into
a product spec or a go/no-go decision, re-derive them from the primary PDF.
