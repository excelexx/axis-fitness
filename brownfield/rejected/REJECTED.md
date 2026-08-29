# Rejected — the kill list

**Dossier path:** `brownfield/rejected/REJECTED.md`
**Purpose:** every rejected candidate found across the 24,000-line corpus, in one place, so a future
agent does not re-walk a dead branch. Harvested from the `## 6. Kill list` section of every capability
dossier (per `../DOSSIER_TEMPLATE.md`), the licence dossier's own kill list, the patent survey's
free-technology-vs-risk corrections, and rejection calls embedded in the datasets, competitors, and
expansion dossiers that don't carry a formal §6.
**Written:** 2026-08-28.

**Taxonomy** (from the mandate): `licence` (incompatible licence) · `abandoned` · `unreproducible` ·
`temporal-instability` (poor longitudinal/temporal stability) · `friction` (too much capture friction)
· `studio-hardware` (requires studio hardware) · `price` (too expensive) · `no-metric-scale` ·
`research-only-weights` · `worse-than-primitive` (worse than an OS-native primitive) ·
`dependency-hell` (dependency hell with no unique value) · `off-target` / `wrong-platform` /
`architectural` (added where none of the above fit precisely — flagged inline).

Each entry: **Name** — `taxonomy-tag(s)` — one-line reason, source dossier. Entries worth revisiting
if circumstances change are marked **[REVISIT IF: …]**.

---

## 1. Body / mesh / anthropometry
*Source: [`../capabilities/body/BODY.md`](../capabilities/body/BODY.md) §6*

- **SMPL / SMPL-X / SMPL+H** — `licence`. Non-commercial research only; "no training for commercial
  use" clause contaminates all downstream weights; commercial licence only via Meshcapade, unpriced.
  **[REVISIT IF: Epic/Meshcapade publishes small-consumer-app commercial terms — see `../reports/LICENSE_AUDIT.md §4.10`.]**
- **STAR** — `licence`. Identical MPI non-commercial terms; also superseded by SUPR.
- **SUPR** — `licence`. Identical MPI non-commercial terms.
- **SKEL / BSM** — `licence`. MPI non-commercial. **[REVISIT IF: a permissive 46-DoF articulated
  skeleton model ships — MHR/ATLAS's decoupled skeleton is the closest current candidate.]**
- **HMR2.0 / 4DHumans** — `research-only-weights`. MIT code, requires SMPL.
- **TokenHMR** — `research-only-weights`. MPI + Meshcapade non-commercial.
- **Multi-HMR** — `research-only-weights`. NAVER non-commercial.
- **Anny-Fit** — `research-only-weights`. NAVER non-commercial despite an Apache-2.0 model
  underneath — the most frustrating single entry in the whole corpus.
- **SMPLer-X** — `research-only-weights`. S-Lab License, non-commercial.
- **GVHMR** — `licence`. ZJU educational/research/non-profit only; explicit "any modification must
  be open-source and prohibited for commercial use."
- **OSX** — `research-only-weights`. Requires SMPL-X.
- **PyMAF-X** — `licence` + `abandoned` (pushed 2024-09-29).
- **WHAM** — `abandoned` (no push since 2024-04-18, 82 open issues) + `research-only-weights` (SMPL).
- **TRAM** — `research-only-weights` (SMPL) + `friction` (video-based).
- **SPIN / HMR (2018)** — `worse-than-primitive`. BodyM waist MAE 77.39mm vs BMnet's 31.93mm.
- **STRAPS** — `worse-than-primitive`. Waist error 108mm (BodyM), 145mm (HBW).
- **SMPLR** — `worse-than-primitive`. HBW waist error 309mm.
- **SHAPY** — `licence` (MPI non-commercial) + `abandoned` (since 2024-02, 41 open issues). Retained
  as a benchmark protocol only, never as a shipped component.
- **Bodygram** — `architectural` (no-egress violation — cloud SDK), no published accuracy numbers.
- **3DLOOK / YourFit / Mobile Tailor** — `architectural` (cloud), no independent validation found.
- **Naked Labs** — `studio-hardware` (home mirror + turntable) + subsequently **confirmed
  business-failure** (shut down 2023-10-31 per `../competitors/VENDOR_AND_COMPETITOR_MAP.md`) —
  the friction verdict and the market outcome now corroborate each other.
- **Fit3D / Styku / Size Stream kiosks / TG3D** — `studio-hardware`. Retained only as independent
  evidence sources, never as adoptable components.
- **CAESAR** — `price`. Paid SAE/Humanetics licence, cost unverified.
- **BodyM dataset (for training shipped weights)** — `licence` (CC BY-NC 4.0). Excellent as a
  benchmark; not usable to train anything shipped.
- **HBW, 3DBodyTex, AGORA, BEDLAM** — `research-only-weights`/`licence`, and independently none
  report repeatability, so the licence question is almost moot.
- **GarmentMeasurements** — `licence` (GPL-3.0, viral against a proprietary client) **stacked with**
  a CAESAR-derived (paid) shape space — double blocker.
- **GHUM / GHUML (fitted directly, not consumed as MediaPipe landmark output)** — `unreproducible`
  in practice (terms UNVERIFIED, no maintenance since 2020) + `worse-than-primitive` (superseded by
  MHR and Anny for direct fitting). Note: consuming GHUM-derived *landmarks* through MediaPipe is
  ADOPT — see `../reports/LICENSE_AUDIT.md §2` — only *direct fitting* is rejected here.

## 2. Depth / 3D geometry
*Source: [`../capabilities/depth/DEPTH_AND_GEOMETRY.md`](../capabilities/depth/DEPTH_AND_GEOMETRY.md) §6*

- **UniDepth v2** — `licence` (CC-BY-NC-4.0 blocks commercial shipping outright).
- **ZoeDepth** — `abandoned` (archived by maintainer isl-org); superseded by Depth Anything/Metric3D.
- **DepthCrafter** — `licence` (explicit "refrain from any commercial or production purposes under
  any circumstances").
- **DUSt3R / MASt3R** — `licence` (CC BY-NC-SA 4.0; ShareAlike compounds onto any fine-tune). The
  most painful rejection in the depth dossier — sparse-view 3D from two casual photos is exactly the
  friction profile wanted.
- **ICON** — `abandoned` (no activity since 2023) + `research-only-weights` (MPI) + `dependency-hell`
  (SMPL-X dependency trap).
- **ECON** — `abandoned` (no activity since 2024) + `research-only-weights` (MPI) + `dependency-hell`
  (SMPL-X).
- **PSHuman** — `dependency-hell` (SMPL-X + diffusion-prior licensing, despite permissive top-level
  code).
- **SiTH** — `dependency-hell` (SMPL + diffusion-prior licensing, despite permissive top-level code).
- **SIFU** — `unreproducible` (no clearly maintained, licence-verifiable repo located).
- **COLMAP for the live capture loop** (not offline ground truth) — `friction` (tens-to-hundreds of
  images, rigid-scene assumption) + `temporal-instability` under non-rigidity.
- **Apple Object Capture for whole-body/face capture** (not a near-motionless small patch) —
  `friction` + rigid-scene assumption, same failure class as COLMAP.
- **Polycam / Luma AI / Scaniverse / KIRI Engine** — `architectural` (mandatory cloud round-trip) +
  `price` (subscription for useful export tiers).
- **Per-subject Gaussian-splat human avatars** (GauHuman et al.) — `friction` (minutes-to-hours
  per-subject optimisation) + `temporal-instability` (re-optimising per session reintroduces
  init-dependent drift).
- **CGAL** — `licence` (GPL-3.0 copyleft, incompatible with a closed browser bundle absent a
  purchased licence) + `dependency-hell` (Boost/GMP/Eigen chain, no known WASM port attempt).
- **libigl's GPL-licensed modules specifically** (the MPL-2.0 core is fine) — `licence`, same
  copyleft concern as CGAL, module-by-module.
- **potrace reference C implementation** — `licence` (GPL-2) if embedded directly; the raster-to-vector
  algorithm itself is fine to reimplement independently.

## 3. Capture / geometry & scale
*Source: [`../capabilities/capture/CAPTURE.md`](../capabilities/capture/CAPTURE.md) §6*

- **RoomPlan** — `off-target`. Static room geometry, not people; a person in frame is noise to it.
- **RealityKit `PhotogrammetrySession` / Object Capture for live human capture** — `studio-hardware`
  + `friction`. Needs 20–200 photos of a rigid, motionless subject; a breathing human violates the
  core rigidity assumption independent of any UX fix.
- **WebXR Device API + Depth Sensing for this product's capture flow** — `friction` + `architectural`
  (platform coverage). Requires an exclusive `immersive-ar` session incompatible with a normal
  camera-preview screen; zero Safari/Firefox support, zero support inside an Android WebView
  (installed PWAs don't get it either); Chrome-for-Android-only and still `experimental`.
- **A fixed, single-constant interpupillary-distance assumption as a primary scale source** —
  `no-metric-scale`, and worse than the honest "uncalibrated" state: published population data shows
  tens-of-percent IPD variation by age/sex/ethnicity, injecting silent per-user bias. Acceptable only
  as an explicitly-labelled rough fallback, never silently as ground truth.
- **Caching a one-off `pixelsPerCm` calibration indefinitely** (the repo's current live mechanism) —
  **not rejected**, flagged here only because it is the dossier's top-priority fix: temporal
  instability from uncontrolled capture-distance drift, invisible to the existing shape-based
  alignment check.
- **Camera2 `LENS_INTRINSIC_CALIBRATION` as a load-bearing Android primitive** — `temporal-instability`
  risk / `architectural`. Documented null on many devices; treat as opportunistic bonus only.
- **Assuming Safari's Image Capture API (18.4+) has Chrome-level constraint parity** — `UNVERIFIED`,
  not a hard rejection; device-test `focusDistance`/`colorTemperature` before relying on either.

## 4. Face
*Source: [`../capabilities/face/FACE.md`](../capabilities/face/FACE.md) §6*

- **DECA** — `research-only-weights` + `worse-than-primitive` (MICA's own paper argues DECA's
  training regime cannot be trusted for metric scale; superseded by EMOCA, then `inferno`).
- **EMOCA** — `abandoned` (README states "EMOCA is now deprecated," redirects to `inferno`) +
  `research-only-weights`.
- **GaussianAvatars / Gaussian-splat head-avatar family** — `studio-hardware`-adjacent `friction` +
  `licence` (CC-BY-NC-SA) + `worse-than-primitive` (optimises photorealism, not metric geometry, at
  far higher capture/compute cost than a plain FLAME fit).
- **Basel Face Model (BFM) as a direct dependency** — `research-only-weights`. Commercial use
  "strictly prohibited" absent a paid Unitectra licence; watch for it hiding inside
  texture-conversion or older 3DMM tools.
- **FLAME pre-2023 releases (2017/2019/2020) as a direct target** — `research-only-weights`,
  superseded commercially by FLAME 2023 Open. Fine for reading old papers, never for a new pipeline.
- **NPHM/MonoNPHM base training pipeline** — `unreproducible`/`friction`. Needs ~2000 registered 3D
  scans across 120 identities to build the model; even inference wants point-cloud input, not a
  photo. Licence `UNVERIFIED`. Track as research only.
- **dlib 68-point** — `worse-than-primitive`. Boost 1.0 is licence-clean, but strictly dominated by
  MediaPipe Face Landmarker on density, dimensionality, blendshapes, and browser/WASM support. Keep
  as documented fallback only.
- **Any FaceVerse/HRN/TokenFace pipeline as a near-term bet** — `licence`/`abandoned` UNVERIFIED to
  the dossier's bar, and none closes the identity/expression-stability gap MICA identifies as
  unsolved for the whole model class.

## 5. Compiler
*Source: [`../capabilities/compiler/MEASUREMENT_COMPILER.md`](../capabilities/compiler/MEASUREMENT_COMPILER.md) §6*

- **ViperGPT** — `licence`. LICENSE file is verbatim CC BY-NC 4.0.
- **Gemini API grounding/segmentation** — `architectural`. Requires shipping face/body imagery to a
  vendor cloud; violates the stated privacy commitment and the repo's hard egress guard. Kept at
  HOLD, not full REJECT, only because it is the obvious competitor path worth tracking.
- **"Frontier VLM as the whole product"** — `temporal-instability` + measured insensitivity. 40.7%
  best-case recall on single-variable controlled change (<23% on the hard DiffSpot tier); no metric
  scale; no uncertainty; no reproducibility story.
- **napari** — `wrong-platform`/`friction`. Qt desktop app, 1.1k open issues; cannot ship in a
  browser. Architecture noted, code rejected.
- **CellProfiler as a dependency** — `wrong-platform` (Python desktop). Retained as architecture
  reference only.
- **ImageJ macro record-and-replay, naively applied** — `unreproducible`. Recorded macros embed
  image-specific references requiring manual editing for reuse — the direct analogue for us would be
  freezing first-session pixel coordinates, which breaks on the second capture.
- **SNOMED CT** — `licence` + `price`. Free affiliate use in member countries, but the vendor page
  states special fees apply for "web applications and browsers" — precisely and only what we are.
  UBERON (CC-BY) gives ~90% of the value for free.
- **FMA (Foundational Model of Anatomy)** — **UNVERIFIED, not formally rejected.** BioPortal
  returned HTTP 403; licence/class-count/release-date unconfirmed. Do not use until verified; UBERON
  already cross-references it, so incremental value is low regardless.
- **LIP / CIHP / MHP human-parsing datasets** — `licence` (likely research-only, UNVERIFIED) +
  `no-metric-scale` for our purposes (too coarse, ~20 classes, cannot address sub-regions).
- **PACO / Partonomy as a grounding training source** — `no-metric-scale` and, decisively, **no
  human class at all**. Useful only as evidence part-grounding is hard.
- **Autonomous "AI scientist" experiment design at runtime** — `unreproducible`, and independently
  documented to exhibit premature success declaration and poor experimental judgment
  (arXiv:2601.03315). Fine as an offline design aid, never in the measurement path.
- **DensePose original repo** (`facebookresearch/DensePose`) — `abandoned` (archived 2023-10-31).
  Use the Detectron2 implementation instead (evaluated separately in the segmentation dossier).
- **Outlines for the client** — `wrong-platform`/`dependency-hell`. Python-side only, no browser
  target.

## 6. Registration / longitudinal correspondence
*Source: [`../capabilities/registration/LONGITUDINAL_CORRESPONDENCE.md`](../capabilities/registration/LONGITUDINAL_CORRESPONDENCE.md) §6*

- **Naive 3D/2D Euclidean nearest-point matching** — `temporal-instability`. Collapses to 0.44 match
  accuracy / 0.27 longitudinal accuracy the moment pose changes [Skin3D]. Anatomical/geodesic
  correspondence is a prerequisite, not an optimisation.
- **Pairwise scan-to-previous-scan registration** — `temporal-instability`. Demonstrably manufactures
  significant spurious change (p<0.001) [Reuter 2012]. **Never ship this.**
- **Baseline-scan-as-template** — same reason: the first scan is not privileged, and treating it as
  such biases every subsequent delta directionally.
- **SMPL / SMPL-X / SMPL+H / STAR model files** — `research-only-weights`, plus a viral clause
  prohibiting *training* anything for commercial use.
- **NICP / NSR repo** — `licence` (no LICENSE file, default copyright) + `dependency-hell` (requires
  SMPL+H) + `abandoned` (last push 2024-12-12, 47★).
- **DiffusionNet / functional-map canonical embeddings** — `abandoned` (last push 2022-08-08) +
  `worse-than-primitive` (31.6mm mean error, 12% success at 10mm, barely improves under refinement).
- **3DBodyTex for training** — `licence` (research-only, institutional signature required). Benchmark
  only.
- **Canfield VECTRA WB360** — `studio-hardware` (46 pods, room-sized, unpriced, IT-managed).
- **DermSpectra / booth-based 2D total-body photography** — `studio-hardware`, fixed installation.
- **Turntable / 360°-rotation capture protocols** — `friction`. The 150-image A-pose rotation that
  buys 0.5% TEM is not a daily behaviour; cite as an upper bound on achievable precision only.
- **VoxelMorph pretrained weights** — `off-target` (brain MRI volumes). The Apache-2.0 *code* stays
  on the ASSESS list; only the weights are killed.
- **Vendor "reproducibility" claims without numbers** — `unreproducible`. Canfield's "Smart automation
  ensures standardization and reproducibility" carries no figure and cannot enter any error budget.

## 7. Segmentation & correspondence
*Source: [`../capabilities/segmentation/SEGMENTATION_AND_CORRESPONDENCE.md`](../capabilities/segmentation/SEGMENTATION_AND_CORRESPONDENCE.md) §6*

- **Sapiens v1 (all weights)** — `research-only-weights` (CC-BY-NC 4.0, verified).
- **CoTracker / CoTracker3** — `research-only-weights` (CC-BY-NC 4.0, verified). Use TAPIR instead.
- **DUSt3R** — `research-only-weights` (CC-BY-NC-SA 4.0, verified).
- **MASt3R** — `research-only-weights`, same NAVER family; assume non-commercial.
- **FastSAM** — `licence` (AGPL-3.0, Ultralytics lineage, verified). Network-copyleft incompatible
  with a proprietary product.
- **YOLO-World** — `licence` (GPL-3.0 on the base repo; Ultralytics packaging is AGPL-3.0). Also
  `worse-than-primitive` — SAM 3 outclasses this model class.
- **SuperGlue** — `research-only-weights` (Magic Leap "noncommercial internal research purposes").
- **SuperPoint** — `research-only-weights`, same Magic Leap text. **The less-obvious half of the
  trap: LightGlue's Apache-2.0 does not launder it** (see `../reports/LICENSE_AUDIT.md §4.6`).
- **EdgeSAM** — `licence` (S-Lab License 1.0 — requires negotiation for commercial redistribution).
- **NanoSAM** — `abandoned` (last push 2023-11-20).
- **EfficientSAM** — `abandoned` (last push 2024-12-24); superseded by SAM 2.1-tiny.
- **Grounding DINO 1.5/1.6, DINO-X** — `architectural`. Commercial API only; sending body/face
  imagery to a vendor cloud breaks the no-egress commitment outright — non-negotiable.
- **Florence-2 (for segmentation specifically)** — `worse-than-primitive`. Coarse polygon-level
  output vs SAM 2.1 + MediaPipe's mask quality at lower cost. (Note: Florence-2 remains ADOPT-listed
  for other tasks; this is a task-specific rejection, not a licence rejection.)
- **OWLv2** — `worse-than-primitive`. 17.3 cgF1 on SA-Co vs SAM 3's 54.1 [paper]. Apache-2.0, just
  outclassed.
- **APE-D** — `worse-than-primitive`. 16.4 cgF1, same benchmark.
- **Graphonomy** — `abandoned`; repo did not resolve; superseded by Sapiens2/MediaPipe.
- **GeoAware-SC** — `licence` (no LICENSE file at all, GitHub API returns null). The paper's numbers
  are usable evidence; the code is not usable as a dependency.
- **DIFT** — `dependency-hell`. MIT and honest, but requires a full Stable Diffusion UNet forward
  pass per image — absurd payload/friction for a browser PWA, and the underlying SD weights carry
  their own CreativeML/OpenRAIL terms. Rejected on dependency weight, not licence.
- **VGGT** — **held, not rejected.** Licence incorporates an Acceptable Use Policy by reference that
  was not fetched. `UNVERIFIED — do not assume clean.` **[REVISIT IF: the AUP is fetched and reads
  clean — 14,304★, actively maintained.]**
- **LoFTR (for segmentation/matching use)** — `abandoned` (last push 2024-05-31) + `off-target`
  (texture-matching method applied to a textureless surface).
- **SCHP / classical human parsing** — `licence` UNVERIFIED (Google-Drive-hosted weights, research
  provenance) + `worse-than-primitive` (superseded on accuracy by a wide margin).
- **TinySAM 2 / EfficientSAM3 / PicoSAM2 / Q-SAM2** — **deferred, not rejected on merit.** No
  verified weights licence or maintenance track record at time of writing. **[REVISIT IF: a licence
  and maintenance record surface — PicoSAM2's 14.3ms on IMX500 at 1.3M params is worth a follow-up
  for ultra-low-power deployment.]**

## 8. Feet / posture / movement
*Source: [`../capabilities/feet/FEET_AND_POSTURE.md`](../capabilities/feet/FEET_AND_POSTURE.md) §6*

- **esize.me** — **defunct**. Domain now 301-redirects to an unrelated Polish shoe retailer.
- **Feetz** — `unreproducible`. No current reachable product or technical documentation found;
  UNVERIFIED status, not asserted defunct.
- **Mysize / MySizeID** — `off-target`. Has generalised into a broad omnichannel apparel-sizing
  platform with no foot-specific protocol discoverable.
- **Neatsy** — `off-target` pivot. Now "Neatsy Health," a telehealth/movement-analysis platform; no
  foot-scanning protocol or accuracy number published. Notable only as a market signal.
- **Aetrex Albert / Albert 2 Pro** — `studio-hardware`. Dedicated 4-camera RealSense kiosk;
  structurally incompatible with a phone-only product regardless of its claimed accuracy.
- **Nike Fit** — **closed, unreproducible**. Proprietary, launch-era press claims only, no public
  API, no independent validation.
- **Snapfeet** — **closed, unreproducible**. Proprietary B2B SDK, no independent accuracy data.
- **RTMPose, ViTPose used naively in-browser** — `dependency-hell`/`architectural` **for the browser
  tier specifically**. Apache-2.0 and technically strong, but no first-class WASM/TF.js path; remains
  reasonable for a server-side batch tier. **Not a licence or accuracy rejection.**
- **PoseNet (legacy tfjs-models)** — `worse-than-primitive`. Superseded by MoveNet in the same repo.
- **Generic ORB/SIFT feature-matching for footprint/foot-outline registration** — not evaluated in
  this pass at all; belongs to the registration dossier. Noted so the next agent doesn't assume
  coverage.

## 9. Hair & hands
*Source: [`../capabilities/hair/HAIR_AND_HANDS.md`](../capabilities/hair/HAIR_AND_HANDS.md) §6*

- **MANO (raw)** — `research-only-weights` (SMPL-family trap); paid MPI commercial licence required;
  also `abandoned` (last push 2023-08-31).
- **HaMeR (as a shipped feature)** — `research-only-weights` (inherits via `MANO_*.pkl` dependency) +
  `architectural` (server-GPU-class compute, not shown running on-device). Held at ASSESS, not full
  REJECT — a future paid-licence, server-opt-in path is conceivable.
- **face-parsing.PyTorch pretrained checkpoint** — `abandoned` (last push 2023-05-21) + `licence`
  (weights derived from CelebAMask-HQ, which forbids commercial exploitation of derived data). The
  architecture is fine to reimplement from scratch on different data; the shipped checkpoint is not.
- **CelebAMask-HQ dataset** — `licence`. Explicitly non-commercial-research-only.
- **ML Kit "hair segmentation"** — `worse-than-primitive`, and also **doesn't exist as advertised**
  — ML Kit's actual offering is general person segmentation, not a hair-specific class. MediaPipe's
  dedicated Hair Segmenter dominates it.
- **Nail segmentation student/hobby repos** (NailApp, nails_segmentation, Fingernails-Segmentation,
  sumamCodes/Nail-Segmentation) — `unreproducible` + `licence` UNVERIFIED. Tiny single-author repos,
  no evidence of maintenance. Architecture reference only.
- **HairMetrix (Canfield)** — `studio-hardware`. Dedicated dermatoscope camera head, clinic-priced.
- **Full phototrichogram / classic TrichoScan protocol** — `friction`. Requires shaving/dyeing a
  scalp patch and a 2–3 day regrowth interval — incompatible with a daily/weekly check-in product.
  Retained only as an occasional independent validation reference.
- **Water-displacement volumetry (as a shipped feature)** — `studio-hardware`. Not camera-based at
  all; retained only as the repeatability benchmark a camera technique should be validated against.
- **MODNet** — **held, not rejected.** Clean Apache-2.0 both axes, but a general portrait-matting
  model, not hair-specific, and somewhat stale (last push 2024-05-06). Kept at ASSESS as a fallback
  for flyaway-hair matting if MediaPipe's binary mask proves too coarse.

## 10. Skin
*Source: [`../capabilities/skin/SKIN.md`](../capabilities/skin/SKIN.md) §6*

- **Revieve** — `architectural`. Cloud-only by its own characterisation, no on-device path, no
  independent accuracy data, no capability edge over Perfect Corp/Haut.AI for our use case.
- **ModiFace / L'Oréal SkinConsultAI** — not independently licensable outside the L'Oréal ecosystem.
- **SkinVision** — `off-target` (binary melanoma diagnosis vs. longitudinal tracking) and
  independently shown to underperform its own advertised rates; CE marking is not independent
  validation.
- **Skinive.Cloud** — `architectural`/`price`. Medical-diagnostic positioning, €400+/mo floor,
  cloud-only — mismatched to a consumer longitudinal-tracking product.
- **Meitu/MTLab** — `off-target`. WeChat/Taobao/China-centric distribution and compliance profile,
  mismatched to a Western privacy-first product; no independent accuracy data.
- **TroveSkin** — consumer app only, no public developer API to integrate against.
- **Canfield VISIA/VISIA-CR, Antera 3D** — `studio-hardware`, clinic-only, maximum friction — exactly
  the class the mandate says to penalise. Kept as reference/ground-truth instruments only. **Note:
  per `../expansion/MISSING_CATEGORIES_AND_SATURATION.md §5.7`, VISIA itself publishes no test-retest
  reliability — it is not a validated ceiling, it is an uncharacterised one.**
- **All individually-checked ACNE04-derived GitHub repos** (acne04v2, ACNE04-Model, acne04-dataset,
  DINO-Acne-Detection-on-ACNE04, ACNE04, detection_of_facial_acne, Acne-Detection-CNN,
  CoreML-Acne-Detection-Model, SkinZen, spotSpot) — `licence` UNVERIFIED and/or `unreproducible`
  (≤16 stars, no evidence of production use) — `worse-than-primitive` per the template's own
  taxonomy.
- **Automated Vancouver Scar Scale system** (Scientific Reports 2017) — `unreproducible`. No
  code/model release found; methodology-only.

## 11. Statistics & uncertainty
*Source: [`../capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md`](../capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md) §6*

- **`pingouin` (0.6.1)** — `licence` (GPL-3.0). The only good Python ICC implementation, and
  unusable near shipped code. Compute ICC from a `statsmodels` ANOVA instead.
- **`kalmanjs` (1.1.0)** — `licence` (LGPL-3.0). Relinking obligation not cleanly satisfiable in a
  bundled, minified browser artefact.
- **`pyodide`** — `dependency-hell`. ~32MB of WASM+wheels to run one Kalman filter, plus a default
  CDN load path that violates the repo's own build-time no-egress proof.
- **`filterpy`** — `abandoned` (last real commit 2022-08-22); `statsmodels` supersedes it.
- **`salesforce/Merlion`** — `abandoned` (repository archived; last release v2.0.2, 2023-02).
- **`regression` (npm, 2.0.1)** — `abandoned` (last publish 2017-12-10) — still 209k weekly
  downloads, a warning about the ecosystem more than a recommendation.
- **`loess` (npm, 1.3.5)** — `abandoned` (last publish 2017-12-19). `d3-regression` covers it.
- **`fastloess` / `fastloess-wasm` (1.1.0)** — `unreproducible`/too new. Published 3 days before
  this pass, 164 weekly downloads, no provenance established.
- **`conformal-js` (0.1.0)** — `unreproducible`. 1 weekly download, unknown publisher; conformal
  prediction is ~40 lines, not worth a supply-chain risk.
- **`bayesian-changepoint` (1.0.1)** — `unreproducible`/supply-chain smell. npm description is
  copy-pasted from Material-UI's Grid component while the repository field points elsewhere.
- **`changepoint-edivisive` (0.1.2), `karaul` (0.1.0)** — too new (two weeks old, 29 and 5 weekly
  downloads respectively).
- **`facebook/prophet` (1.4.0)** — `worse-than-primitive`. Built for multi-year business series with
  strong seasonality; heavily over-parameterised for n≈40 daily body measurements with no
  seasonality, and doesn't expose the local-level/local-slope decomposition actually needed. MIT and
  healthy — the wrong tool, not a bad one.
- **Naive Bland–Altman on Axis's own repeated measures** — methodologically wrong (ignores
  within-subject correlation). Reserve for cross-user validation against a tape measure only.
- **ICC as a headline product metric** — `no-metric-scale` for a single-user product: it is a
  variance ratio against *between-subject* variance, which is zero for n=1. An instrument with ICC
  0.999 has a published 0.7cm duplicate-measurement difference.
- **`deltaVsPrevious()` as user-facing evidence** — `temporal-instability`. At any plausible σ, a
  single day-over-day difference is entirely noise. Debug value only, never a rendered claim.
- **A commercial statistics SDK, any** — `price` with no advantage. Every method here is public-
  domain methodology with permissive reference implementations.

## 12. Vendors / competitors
*Source: [`../competitors/VENDOR_AND_COMPETITOR_MAP.md`](../competitors/VENDOR_AND_COMPETITOR_MAP.md) §6 and [`../competitors/COMPETITOR_RESWEEP.md`](../competitors/COMPETITOR_RESWEEP.md)*

- **Naked Labs** — **abandoned** (business shut down 2023-10-31); home-hardware model failed even
  with $14M funding.
- **Amazon Body Labs / Made-to-Measure** — **abandoned** as a consumer product (acquired 2017, tech
  absorbed internally, no longer a licensable vendor). **Note:** Amazon's own *patent* portfolio
  from this lineage is very much alive — see `../patents/FREEDOM_TO_OPERATE_SURVEY.md §3`.
- **SMPL / SMPL-X** — `research-only-weights`; canonical trap, covered fully in §1 above and
  `../reports/LICENSE_AUDIT.md §4.10`.
- **Styku S100 / Fit3D ProScanner / Visbody / Size Stream / Canfield VISIA** — `studio-hardware`,
  disqualified on capture-friction grounds despite (Styku/Fit3D) being the best-validated products
  in the entire survey.
- **Evolt 360** — `studio-hardware` + vendor-admitted hydration sensitivity that undermines the
  "just scan more often" use case central to this product.
- **Face++ (Megvii)** — `architectural`. Server-side-only API, China-based vendor — data-residency
  and geopolitical exposure on top of the general cloud-egress disqualifier.
- **ZOZOFIT / ZOZOSUIT** — `price` (~$200 hardware + subscription) + `worse-than-primitive` (once
  camera-only pose estimation is free via MediaPipe) + user-reported detection failures and
  week-to-week swings large enough to call the longitudinal signal into question.
- **Aetrex Albert / Volumental** — `studio-hardware`. Retail-kiosk-only, no consumer take-home path.
- **SkinVision** — out of scope as a direct competitor (regulated diagnostic classification, not a
  general measurement compiler); kept only as an evidentiary standard.
- **TRACE (gender-affirming-care photo diary)** — **likely defunct.** Own press-page domain now
  redirects to an unrelated mahjong e-commerce shop. `[REVISIT IF: a live successor is found —
  Transcapsule is dormant since 2022, not confirmed dead; Hormone Helper is the one confirmed-live
  product in this vertical, and it is a photo diary, not a measurement product.]`

## 13. Geodesy / deformation-analysis software
*Source: [`../expansion/gapfill/DEFORMATION_ANALYSIS_AND_CITATION_CHAINS.md`](../expansion/gapfill/DEFORMATION_ANALYSIS_AND_CITATION_CHAINS.md) §4.4*

- **Deformetrica** — `licence`. `LICENSE.txt` is verbatim an INRIA Non-Commercial licence
  ("prohibits commercial uses"), **directly contradicting the MIT badge displayed on its own GitLab
  project page** — the sixth independent instance of the corpus's permissive-badge/restrictive-
  licence pattern, and the first where the badge itself, not just third-party metadata, is wrong.
  Also stale (PyPI 4.3.0 last uploaded 2020-08-25). If an LDDMM solver is ever needed, use KeOps
  (MIT) plus a hand-rolled geodesic-shooting loop instead.

## 14. Package-ecosystem-wide traps
*Source: [`../expansion/PACKAGE_ECOSYSTEM_SWEEP.md`](../expansion/PACKAGE_ECOSYSTEM_SWEEP.md) §6*

- **`colour-checker-detection`'s YOLOv8 inference mode** (the package's BSD-3-Clause classical
  detection modes are fine and stay adopted) — `licence`. The maintainers' own README discloses that
  this optional path triggers AGPL-3.0 via the Ultralytics dependency — a second independent instance
  of "permissive wrapper, restrictive/viral core," this time disclosed rather than hidden. Use the
  package's classical segmentation/template detection instead.
- **Ultralytics YOLO (all versions, including fine-tunes), generally** — `licence` (AGPL-3.0). Full
  analysis in `../reports/LICENSE_AUDIT.md §4.9` — §5(c), not §13, is the operative clause, and it
  is *worse* for a client-side JS bundle than for a server.

## 15. Rendering / calibration / geometry-math libraries
*Source: [`../expansion/MATHEMATICAL_FORMULATIONS.md`](../expansion/MATHEMATICAL_FORMULATIONS.md) §7 and inline*

- **PerspectiveFields** — `licence`. Adobe Research License Terms, noncommercial, no redistribution.
  The single-image calibration leading option is licence-blocked outright.
- **3D Gaussian Splatting, INRIA reference implementation** — `licence`. "May be used
  non-commercially… for research and/or evaluation purposes only"; explicit no-commercial-use-without-
  consent clause. **Most human-avatar splatting forks inherit this — check the licence of any
  splatting fork before adopting, not just the fork's own README.** `gsplat` (Apache-2.0) is the
  adopted escape hatch.
- **nvdiffrast** — `licence`. NVIDIA Source Code License (1-Way Commercial): "not for any direct or
  indirect monetary gain." No escape hatch identified in this corpus.
- **FSL** (contains SIENA, FLIRT) — `licence`. Non-commercial only; commercial requires an Oxford
  University Innovation licence. The *algorithms* are published and reimplementable; ANTs
  (Apache-2.0) is the adopted alternative implementation.
- **Ceres Solver** — held, not rejected: GitHub reports `NOASSERTION`; repo carries a BSD-3-style
  licence text `UNVERIFIED — read LICENSE before use`. Treat as ASSESS until confirmed.
- **Theseus (Meta)** — held on maintenance, not licence: MIT and clean, but `abandoned`-adjacent
  (last push 2025-01-16, ~19 months stale at time of writing).

## 16. Datasets (training-use rejections; several remain fine for evaluation)
*Source: [`../datasets/DATASETS_AND_BENCHMARKS.md`](../datasets/DATASETS_AND_BENCHMARKS.md) and [`../reports/LICENSE_AUDIT.md §3`](../reports/LICENSE_AUDIT.md)*

- **HAM10000** — `licence` (CC-BY-NC-4.0). Cannot train shipped weights.
- **Fitzpatrick17k** — `licence` (CC-BY-NC-SA-3.0). Non-commercial *plus* ShareAlike — do not be the
  test case for whether ShareAlike reaches trained weights.
- **AGORA / 3DPW / SURREAL / AMASS** — `licence` (MPI non-commercial family), and AGORA additionally
  stacks a second restrictive layer from its commercial-scan-vendor source data (§4.5 of the licence
  report).
- **CAESAR** — `price`. Commercial, sold via SAE/Humanetics, pricing unverified.
- **InterHand2.6M** — `licence` (CC-BY-NC-4.0) + `abandoned` (repo archived read-only 2025-09-01).
  Usable as static eval data only.
- **FreiHAND / HanCo** — `licence` (research-only/CC-BY-NC family, per the hair/hands dossier).
- **Public foot-scan datasets as a category** — **rejected as a category, not one dataset**: no
  meaningful-scale public foot-shape dataset exists; proprietary footwear-R&D scan libraries (Nike/
  Adidas/Clarks) are not public, and the few academic sets that exist are scattered with inconsistent
  or unpublished terms.
- **CelebAMask-HQ** — `licence` (non-commercial research per the original CelebA terms it inherits).
- **DDI (Diverse Dermatology Images)** — `price`/friction of access: Stanford Research Use Agreement,
  non-commercial, gated behind portal registration + signed agreement. Held for skin-tone fairness
  *evaluation* only, not measurement ground truth.
- **BodyM dataset (training use)** — `licence` (Amazon custom research licence, non-commercial-
  flavoured). Excellent as an internal benchmark; not usable to train shipped weights.

---

## 17. Cross-cutting notes for whoever revisits this list

1. **Every `[REVISIT IF: …]` entry above is a licence or maintenance state, not a technical
   verdict** — the underlying technology was frequently judged excellent by the source dossier. Kill
   reasons in this file are almost never "doesn't work."
2. **The SMPL/SMPL-X family alone accounts for roughly a third of the kill list.** Do not
   re-evaluate individual SMPL-derived checkpoints one at a time when a new one appears — the
   contractual-propagation argument in `../reports/LICENSE_AUDIT.md §4.10` applies to any repo that
   needs an MPI `.pkl`/`.npz` file at inference time, regardless of the repo's own LICENSE file.
3. **Several vendor-product kills (Naked Labs, esize.me, TRACE) were confirmed as business-outcome
   evidence, not just architectural predictions** — the friction/hardware verdicts this corpus made
   independently were subsequently corroborated by those companies failing or pivoting away. Treat
   this as weak but real evidence that the friction/hardware taxonomy in the mandate is predictive,
   not merely aesthetic.
4. **This file does not include patent-driven design avoidances** (e.g., "do not implement the Ohio
   State hue-normalisation/morphological-open-close/iterative-threshold chain") — those are a
   do-not-implement list, not a rejected-dependency list, and live in
   `../patents/FREEDOM_TO_OPERATE_SURVEY.md §6.4` and the patent-interaction section of
   `../reports/LICENSE_AUDIT.md §6`.
5. **No dossier's kill list was found empty**, and no dossier's kill list was found to contradict
   another dossier's kill list on the same named candidate — the one apparent tension (VGGT: killed
   nowhere, held everywhere it's mentioned) is preserved above as HOLD, not resolved into a false
   REJECT.
