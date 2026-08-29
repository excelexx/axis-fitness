# License Audit — Consolidated Commercial-Use Classification

**Dossier path:** `brownfield/reports/LICENSE_AUDIT.md`
**Synthesised from:** [`../licenses/LICENSE_AND_PATENT_AUDIT.md`](../licenses/LICENSE_AND_PATENT_AUDIT.md),
[`../licenses/VERIFIED_LICENSES.md`](../licenses/VERIFIED_LICENSES.md),
[`../patents/FREEDOM_TO_OPERATE_SURVEY.md`](../patents/FREEDOM_TO_OPERATE_SURVEY.md), and licence
findings scattered through [`../capabilities/*/`](../capabilities/), [`../datasets/DATASETS_AND_BENCHMARKS.md`](../datasets/DATASETS_AND_BENCHMARKS.md),
[`../expansion/MATHEMATICAL_FORMULATIONS.md`](../expansion/MATHEMATICAL_FORMULATIONS.md),
[`../expansion/MEASUREMENT_PRIMITIVE_ALGEBRA.md`](../expansion/MEASUREMENT_PRIMITIVE_ALGEBRA.md),
[`../expansion/PACKAGE_ECOSYSTEM_SWEEP.md`](../expansion/PACKAGE_ECOSYSTEM_SWEEP.md),
[`../expansion/gapfill/DEFORMATION_ANALYSIS_AND_CITATION_CHAINS.md`](../expansion/gapfill/DEFORMATION_ANALYSIS_AND_CITATION_CHAINS.md),
[`../expansion/gapfill/ISP_RADIOMETRIC_PROVENANCE.md`](../expansion/gapfill/ISP_RADIOMETRIC_PROVENANCE.md),
[`../expansion/personas/privacy.md`](../expansion/personas/privacy.md), and
[`../expansion/MISSING_CATEGORIES_AND_SATURATION.md`](../expansion/MISSING_CATEGORIES_AND_SATURATION.md).
**Written:** 2026-08-28. All licence texts cited below were fetched verbatim on that date by the
source dossiers; this document does not re-fetch anything, it reconciles.

> **THIS IS NOT LEGAL ADVICE.** Everything below is engineering-grade licence and regulatory
> *reading*, synthesised across eleven dossiers written independently. Where two source dossiers
> disagreed I say so and adjudicate; where neither reached a primary source I keep the `UNVERIFIED`
> flag rather than launder it into a fact.

---

## 1. Read this first: the one governing finding

**GitHub badges, SPDX scanners, and `package.json`/HuggingFace `license:` tags are systematically
wrong for this domain, in a *directional* way — repo/code licence is reported permissive far more
often than the weights actually are.** Verified concretely, more than once, by more than one
dossier:

| What the scanner reports | What is actually true | Who verified it |
|---|---|---|
| `DepthAnything/Depth-Anything-V2` → `Apache-2.0` | Only the **Small** checkpoint is Apache-2.0; Base/Large/Giant are **CC-BY-NC-4.0** | `LICENSE_AND_PATENT_AUDIT §3.0`, `VERIFIED_LICENSES.md` |
| `isarandi/nlf` → `MIT` | README line 5: models are "available for **noncommercial research use**" | `LICENSE_AND_PATENT_AUDIT §3.0` |
| `IDEA-Research/OSX`, `mks0601/Hand4Whole_RELEASE` → `MIT` | Cannot run without `SMPL_NEUTRAL.pkl`/`SMPLX_NEUTRAL.npz`, non-commercial MPI files | `LICENSE_AND_PATENT_AUDIT §3.0/§3.3` |
| `apple/ml-depth-pro` → permissive-looking code grant | Weights are `apple-amlr` — **revocable**, research-only, no patent grant | `LICENSE_AND_PATENT_AUDIT §3.5` |
| GitLab `deformetrica` project page → MIT badge | `LICENSE.txt` verbatim: INRIA **non-commercial** licence | `DEFORMATION_ANALYSIS_AND_CITATION_CHAINS §4.4` — sixth independent instance of this exact pattern |
| `colour-checker-detection` → BSD-3-Clause | Its optional YOLOv8 inference path pulls in **AGPL-3.0** via Ultralytics, disclosed only in the README, not the LICENSE file | `PACKAGE_ECOSYSTEM_SWEEP §6.1` |
| `facebook/dinov3-*`, `facebook/sam3` → `NOASSERTION`/custom | Both correctly report a custom licence, but both are also **gated** on HuggingFace, which is an operational fact no licence tag surfaces | `LICENSE_AND_PATENT_AUDIT §3.6/§3.7` |

**Operational rule:** a licence check that reads only the top-level LICENSE file, or only the repo
metadata, is worthless in this domain. Every dependency addition must answer three questions
*separately* — code licence, weights licence, dataset provenance of those weights — and this must be
a CI gate (`tools/check-no-egress.mjs` already exists as the architectural precedent for a
build-time-enforced claim; a `tools/check-licenses.mjs` deny-listing `AGPL-*`, `GPL-*`,
`CC-BY-NC-*`, `CC-BY-NC-SA-*`, `NOASSERTION`, and custom licences without a recorded waiver belongs
next to it).

---

## 2. ADOPT-SAFE list — ship tomorrow, no legal review needed

Every row below has **both** code licence and weights licence (where applicable) verified verbatim
against the primary source by at least one dossier, independent of the GitHub/HuggingFace badge.

| Component | Code licence | Model-weights licence | Dataset licence (if trained-on matters) | Redistribute / bundle in app | Mobile bundling | SaaS use | Status |
|---|---|---|---|---|---|---|---|
| **MediaPipe Tasks** (Pose/Face/Hand/Segmenter, in-repo models) | 🟢 Apache-2.0 | 🟢 Apache-2.0 (in-repo files) | n/a | 🟢 Yes | 🟢 Yes | 🟢 Yes | **ADOPT** — prefer in-repo model files over the separately-hosted `.task` bundles (§4.1) |
| **GHUM / GHUML** (as consumed *through* MediaPipe BlazePose landmark output, not fitted directly) | n/a | 🟢 Apache-2.0 [vendor model card] | n/a | 🟢 Yes | 🟢 Yes | 🟢 Yes | **ADOPT** — the permissive alternative to SMPL for a parametric body prior, but the vendor's own model card lists "applications requiring metric accurate depth" out-of-scope; use for landmarks only, never fit GHUM directly for measurement |
| **ONNX Runtime / ORT Web** | 🟢 MIT | n/a (runtime) | n/a | 🟢 Yes | 🟢 Yes | 🟢 Yes | **ADOPT** |
| **transformers.js** | 🟢 Apache-2.0 | n/a (runtime) | n/a | 🟢 Yes | 🟢 Yes | 🟢 Yes | **ADOPT** |
| **TensorFlow.js** | 🟢 Apache-2.0 | n/a (runtime) | n/a | 🟢 Yes | 🟢 Yes | 🟢 Yes | **ADOPT** |
| **OpenCV 4.x / opencv.js** | 🟢 Apache-2.0 (4.5.0+) | n/a | n/a | 🟢 Yes | 🟢 Yes | 🟢 Yes | **ADOPT** — do not enable `xfeatures2d` (nonfree SURF); `cv::SIFT` is fine, patent expired 2020-03 |
| **SAM 2 / 2.1** | 🟢 Apache-2.0 | 🟢 Apache-2.0 (`sam2.1-hiera-large` verified) | n/a | 🟢 Yes | 🟢 Yes | 🟢 Yes | **ADOPT** |
| **DINOv2** | 🟢 Apache-2.0 | 🟢 Apache-2.0 | n/a | 🟢 Yes | 🟢 Yes | 🟢 Yes | **ADOPT** — for cross-session patch re-identification, prefer this over DINOv3 (§4.2) |
| **Depth Anything V2 — Small ONLY** | 🟢 Apache-2.0 | 🟢 Apache-2.0 (Small only — never Base/Large/Giant) | 🟡 training-data provenance UNVERIFIED (maintainers declined twice, issue #320) | 🟢 Yes | 🟢 Yes | 🟢 Yes | **TRIAL** — YELLOW-inside-a-GREEN on provenance |
| **Florence-2** | 🟢 MIT | 🟢 MIT | n/a (Microsoft-asserted rights over FLD-5B) | 🟢 Yes | 🟢 Yes | 🟢 Yes | **ASSESS** — size/friction, not licence |
| **LightGlue** | 🟢 Apache-2.0 | 🟢 Apache-2.0 | n/a | 🟢 Yes | 🟢 Yes | 🟢 Yes | **ADOPT** for feature matching (does not launder SuperPoint underneath it, see §4.6) |
| **SymForce** (Skydio) | 🟢 Apache-2.0 | n/a | n/a | 🟢 Yes | 🟢 Yes (codegen to WASM, inference) | 🟢 Yes | **TRIAL** — best on-device bundle-adjustment/optimiser candidate |
| **ANTs** | 🟢 Apache-2.0 | n/a | n/a | 🟢 Yes | server-side only | 🟢 Yes | **ADOPT** as reference implementation, not browser-native |
| **Mitsuba 3** | 🟢 BSD-3-Clause | n/a | n/a | 🟢 Yes | n/a | 🟢 Yes | **ADOPT** for offline differentiable-rendering research |
| **probreg** (CPD/GMMReg/FilterReg) | 🟢 MIT | n/a | n/a | 🟢 Yes | Python, not browser | 🟢 Yes | **ADOPT** the algorithms, reimplement in TS |
| **geomstats** | 🟢 MIT | n/a | n/a | 🟢 Yes | Python | 🟢 Yes | **ASSESS** — reference for Riemannian shape statistics |
| **GeneralizIT** (G-theory / D-study) | 🟢 MIT | n/a | n/a | 🟢 Yes | Python, ~few hundred LOC | 🟢 Yes | **ADOPT theory, reimplement in TypeScript** |
| **ShapeWorks** (SCI Institute) | 🟢 MIT | none shipped (optimisation, not learned) | n/a | 🟢 Yes | Python/C++ | 🟢 Yes | **ASSESS** for statistical shape correspondence |
| **Scalismo** (Basel) | 🟢 Apache-2.0 | n/a | n/a | 🟢 Yes | Scala/JVM | 🟢 Yes | **ASSESS** |
| **py4dgeo** (M3C2/M3C2-EP reference) | 🟢 MIT | n/a — no weights | n/a | 🟢 Yes | Python/C++17, **no WASM build** | 🟢 Yes | **ADOPT the algorithm**, reimplement for browser |
| **TEASER++** (global registration) | 🟢 MIT | n/a — no weights | n/a | 🟢 Yes | C++/Eigen (Boost/PMC friction for WASM, unresolved) | 🟢 Yes | **ASSESS, deferred** — clean licence, unclear WASM path |
| **Open3D** | 🟢 MIT | n/a | n/a | 🟢 Yes | limited browser story | 🟢 Yes | **ADOPT** as a reference / server-side tool |
| **gsplat** (Nerfstudio) | 🟢 Apache-2.0 | n/a | n/a | 🟢 Yes | 🟢 Yes | 🟢 Yes | **ADOPT if splatting is ever needed** — the permissive escape hatch from INRIA 3DGS (§4.4) |
| **colour-checker-detection**, classical/BSD path only (contour + template detection, **not** the YOLOv8 mode) | 🟢 BSD-3-Clause | n/a (no ML weights on this path) | n/a | 🟢 Yes | Python only, no JS/npm equivalent — reimplement via OpenCV.js primitives | 🟢 Yes | **ADOPT the technique, reimplement**; never invoke the package's YOLO mode |
| **SCIN dataset** (Google, for *evaluation*, and cautiously for training pending full-text legal read) | n/a | n/a | 🟡 Custom "SCIN Data Use License" — no "commercial"/"non-commercial" language found by grep; grant is worldwide, royalty-free, **irrevocable** | n/a — dataset, not redistributed as-is | n/a | n/a | **TRIAL** — the only consumer-phone-captured dermatology dataset found anywhere; get counsel's full read before any training run |
| **Our own existing stack** (React, Vite, repo MIT, SIL-OFL fonts) | 🟢 MIT / SIL-OFL | n/a | n/a | 🟢 Yes | 🟢 Yes | 🟢 Yes | **Clean starting position** — `package.json` runtime deps are `react`+`react-dom` only |

---

## 3. Needs a licence conversation before adoption

| Component | Code | Weights | Dataset | Redistribute | Mobile | SaaS | What resolves it |
|---|---|---|---|---|---|---|---|
| **SMPL / SMPL-X / MANO / STAR / SUPR / SKEL / BSM** | 🟡 non-commercial research template (uniform across the MPI family) | 🔴 same | 🔴 AGORA/3DPW/SURREAL/AMASS/CAESAR-derived sets are the same or worse | 🔴 No — one-archive-copy-only, explicit no-redistribution clause | 🔴 No | 🔴 No | Email `smpl@max-planck-innovation.de` / `ps-license@tue.mpg.de`; commercial route now runs through **Epic Games** (acquired Meshcapade Feb 2026); pricing not public. **Start the conversation before roadmapping, not after.** |
| **FLAME 2023 "open" variant** | 🟢 CC-BY-4.0 (licence-page level) | 🟡 UNVERIFIED at asset level — gated download page not fetchable; other variants on the same site are NC | n/a | 🟢 if the CC-BY-4.0 asset | 🟢 | 🟢 | Confirm the *specific downloaded file* carries the 2023-open CC-BY-4.0 grant, not a pre-2023 NC variant hiding on the same page |
| **SAM 3 / 3.1** | 🟡 Custom "SAM License" (commercial use permitted with conditions) | 🟡 same; HF repo **gated** | n/a | 🟡 with conditions (ship the agreement, attribution) | 🟡 | 🟡 | 30 min of counsel review; note the **patent-litigation termination clause** (any patent claim we file against Meta kills the licence) and gating breaks unattended CI |
| **DINOv3** | 🟡 Custom "DINOv3 License" | 🟡 same; HF repo **gated**; "Built with DINOv3" UI attribution required | n/a | 🟡 with conditions | 🟡 | 🟡 | Prefer DINOv2 (§4.2) unless a benchmark shows DINOv3 is decisively better for patch re-identification |
| **Ultralytics YOLO** (any version, incl. fine-tunes) | 🔴 AGPL-3.0 | 🔴 same | n/a | 🔴 Fatal for a client-side JS bundle (§5) | 🔴 | 🔴 requires source release | Enterprise licence (pricing not public), or don't — the AGPL analysis in §5 is decisive |
| **LoFTR** | 🟢 Apache-2.0 | 🟡 UNVERIFIED — trained on ScanNet/MegaDepth, whose ToU is a click-through research agreement, not Apache | 🟡 same | 🟡 | 🟡 | 🟡 | Resolve ScanNet/MegaDepth weights provenance before adoption |
| **Grounding DINO** | 🟢 Apache-2.0 | 🟢 Apache-2.0 | n/a | 🟢 | 🟢 | 🟢 | Legally clean but **abandoned** (last push 2024-08-12, 325 open issues) — rejected on maintenance, not licence |
| **MediaPipe hosted `.task` bundles** (as opposed to in-repo model files) | 🟢 Apache-2.0 (repo) | 🟡 no inline licence on the hosted bundle; Models table has no licence column | n/a | 🟡 | 🟡 | 🟡 | One email to Google confirms bundle licensing; until then, use in-repo files |
| **CAESAR** (anthropometric ground truth) | n/a | n/a | 🔴 Commercial, sold via SAE International, per-seat, pricing UNVERIFIED | 🔴 only if purchased | n/a | n/a | Get a quote; also poisons **GarmentMeasurements** (GPL-3.0 code *and* CAESAR-derived shape space — double blocker) |
| **BodyM dataset** | n/a | n/a | 🟡 Amazon custom research licence, non-commercial-flavoured | 🔴 not for training shipped weights | n/a | n/a | Excellent as an internal benchmark; do not train shipped weights on it |
| **dcraw / LibRaw** (DNG decode, if client-side RAW is ever adopted) | 🟡 dcraw UNVERIFIED (historically permissive/GPL-adjacent single-file licence); LibRaw UNVERIFIED — believed **dual LGPL-2.1/CDDL-1.0** | n/a | n/a | 🟡 | 🟡 | 🟡 | LGPL relinking obligation is a real landmine in a minified, bundled browser artefact (same shape as the `kalmanjs` LGPL rejection, §4.7) — verify before depending on either |

---

## 4. The traps

### 4.1 MediaPipe's hosted bundles vs in-repo models

The repo is unambiguously Apache-2.0. The production artefacts (`.task` bundles on
`storage.googleapis.com/mediapipe-*`) carry **no inline licence** — the official docs page has a
Models table with no licence column. Treat as YELLOW-leaning-GREEN and prefer in-repo model files
until Google confirms in writing. `BlazePose`'s underlying body model, **GHUM**, is genuinely
Apache-2.0 per its own model card — a materially better position than SMPL — but the vendor's own
card lists "applications requiring metric accurate depth" out of scope, which is a direct tension
with this product's stated goal. Consume GHUM-derived *landmarks*, never fit GHUM directly.

### 4.2 DINOv2 vs DINOv3 — the older one is the freer one

DINOv2 shipped CC-BY-NC-4.0 at first release and was **relicensed to Apache-2.0 later**; the current
file is unambiguous Apache-2.0. DINOv3 is a regression: a custom licence, gated weights, mandatory
UI attribution ("Built with DINOv3"), and a termination-on-breach clause. For a feature-embedding
backbone whose entire job is *re-finding the same physical patch across sessions* — a multi-year
product commitment — DINOv2's irrevocable Apache-2.0 grant is worth more than DINOv3's marginal
representation-quality edge. **This is a general instance of §4.9 below: the industry trend observed
across this whole audit is away from permissive licensing on frontier vision weights, not toward it.**

### 4.3 SAM 2 vs SAM 3 — same company, opposite licences, by design not by drift

SAM 2/2.1 is Apache-2.0 on both code and weights, independently verified. SAM 3/3.1 replaces this
with a custom "SAM License": commercial use is *permitted*, but the agreement must be redistributed,
carries Trade Controls / prohibited-field clauses, and — the sharpest tooth — **terminates if we ever
file a patent claim against Meta**. The HF weights repo is also gated, which is an unattended-CI and
reproducibility problem on top of the legal one. **Prefer SAM 2.1 for anything shipped.**

### 4.4 The rendering/geometry non-commercial cluster (Adobe, NVIDIA, INRIA)

`PerspectiveFields` (Adobe Research License — noncommercial, no redistribution), `nvdiffrast`
(NVIDIA Source Code License — "not for any direct or indirect monetary gain"), and the INRIA
reference **3D Gaussian Splatting** implementation ("cannot use, exploit or distribute … for
commercial purposes without prior and explicit consent") are three independent instances of the same
pattern from three different companies. Each has a permissive-license escape hatch found by the same
dossier pass: alternatives exist on arXiv for PerspectiveFields (unevaluated), and `gsplat`
(Apache-2.0, Nerfstudio) is the direct drop-in replacement for INRIA's 3DGS. `nvdiffrast` has no
found escape hatch yet — treat as REJECT, not TRIAL.

### 4.5 AGORA and the SMPL-X dataset-licence stack

AGORA is not just "non-commercial" — it is built on SMPL-X-fitted scans from Renderpeople/AXYZ
*commercial* scan vendors, layering the vendors' own restrictive terms on top of the MPI licence.
Two independent non-commercial restrictions stacked, not one. Treat as **HOLD on the licence stack**,
not a friction problem.

### 4.6 SuperPoint/SuperGlue — the "LightGlue is Apache-2.0" trap

LightGlue (Apache-2.0) is a matcher that is commonly paired with SuperPoint features. **LightGlue's
permissive licence does not launder SuperPoint's Magic Leap non-commercial-research-only licence.**
This is the same structural trap as SMPL-derived checkpoints (§5 of the licence dossier): the
permissive wrapper's licence only covers the wrapper's own code. Use LightGlue with a licence-clean
feature extractor (ORB/AKAZE via OpenCV, or DISK/ALIKED if independently verified), never with raw
SuperPoint.

### 4.7 LGPL/GPL in a bundled, minified browser artefact

`pingouin` (GPL-3.0, the only good Python ICC implementation — reimplement ICC from a `statsmodels`
ANOVA instead), `kalmanjs` (LGPL-3.0 — relinking obligation is not cleanly satisfiable in a minified
bundle), CGAL and libigl's GPL modules (copyleft, plus a serious WASM-porting cost via the
Boost/GMP/Eigen chain), and potrace's reference implementation (GPL-2, if embedded rather than
reimplemented) are five independent instances of the same shape: **strong copyleft licences are
disqualifying for a proprietary browser bundle regardless of technical merit**, and the *algorithm*
in each case is free to reimplement independently (SIFT-style) even when the reference binary is not.

### 4.8 The systematic sourcing pattern — this is a strategy, not just an audit result

Restated because it is the single most actionable finding in the corpus and it recurs in nearly
every dossier independently:

> **Academic *vision* labs ship restrictive licences on their headline weights. Robotics, medical
> imaging, and scientific computing ship permissive ones on comparably sophisticated code.**

| Vision lab output (restrictive) | Adjacent field's equivalent (permissive) |
|---|---|
| SMPL/SMPL-X/MANO/STAR/SUPR/SKEL (MPI) — non-commercial | SymForce (Skydio, robotics) — Apache-2.0 |
| Sapiens, DUSt3R/MASt3R, DensePose (Meta/NAVER) — CC-BY-NC(-SA) | ANTs (medical imaging) — Apache-2.0 |
| PerspectiveFields (Adobe) — noncommercial, no redistribution | Mitsuba 3 (scientific computing) — BSD-3 |
| nvdiffrast (NVIDIA) — non-commercial | OpenCV — Apache-2.0 |
| FSL/SIENA/FLIRT (Oxford, neuroimaging *methods*) — non-commercial | py4dgeo (geodesy) — MIT |
| Deformetrica (INRIA) — non-commercial, badge says MIT | geomstats — MIT |
| OpenPose (CMU), SuperPoint/SuperGlue (Magic Leap) — non-commercial research only | GeneralizIT (psychometrics) — MIT |
| DINOv3, SAM 3 (Meta, *current-generation*) — custom, gated | ShapeWorks (SCI Institute Utah) / Scalismo (Basel) — MIT / Apache-2.0 |

**Actionable consequence, stated as a sourcing strategy, not a coincidence:** when a capability is
needed and both a vision-lab paper and a robotics/medical-imaging/scientific-computing implementation
of the *same underlying mathematics* exist, default to searching the second category first. It also
happens, per multiple independent capability dossiers (`BODY.md`, `capabilities/registration/`), to
point at the *classical, more repeatable* formulations anyway — direct silhouette regression over
mesh-then-measure, dense field registration over parametric-model fitting — so the licence-safe
choice and the measurement-safe choice are frequently the same choice. This is not always true
(§4.9 documents the trend reversing even within Meta's own catalogue), so it is a prior to check
against, not a rule to apply blindly.

### 4.9 AGPL in a client-side JS bundle — the folklore is backwards

The common assumption ("AGPL only matters for servers, because §13 is about remote network
interaction") is **exactly backwards for a browser PWA.** The clause that binds us is not §13, it is
**§5(c)**: conveying a work based on an AGPL program requires licensing "the entire work, as a whole"
under AGPL to "anyone who comes into possession of a copy," **"regardless of how they are packaged."**
A browser PWA conveys a copy of its JavaScript bundle to every visitor on every page load. If
Ultralytics YOLO (or any AGPL dependency) is linked into that bundle, §5(c) obliges releasing the
**entire bundle** — goal parser, measurement pipeline, UI, everything — under AGPL-3.0 to every
visitor, with Corresponding Source. **A client-side JS bundle is the worst case for AGPL, not the
best.** Ultralytics' own licensing page confirms this commercially: their Enterprise licence is
required for "any commercial product or service," "proprietary/closed-source software," and
explicitly "internal business tools" — fine-tuning does not launder it. **Practical CI rule:**
deny-list `AGPL-*`, `GPL-*`, `CC-BY-NC-*`, `CC-BY-NC-SA-*`, `NOASSERTION`, and `S-Lab` in dependency
and model manifests; require an explicit human waiver to add any.

### 4.10 The SMPL-propagation problem — why "MIT" on the repo doesn't save you

The MPI body-model licence attaches two independent teeth, and both matter more than the copyright
question of whether weights are a derivative work:

1. **Contractual propagation.** SMPL-X's licence prohibits using the software "to train
   methods/algorithms/neural networks/etc. for commercial … use." This is a restriction you
   personally accepted to get the `.pkl` file, not a copyright argument — it binds regardless of
   what licence a downstream checkpoint's own README claims.
2. **Practical propagation.** Checkpoints like OSX, Hand4Whole, NLF, SMPLer-X, TokenHMR, PIXIE,
   DECA, and MICA are all **MIT- or BSD-licensed at the repo level** but regress SMPL/SMPL-X/FLAME
   *parameters* — the output is meaningless without the MPI body model to turn it into a mesh. Even
   a hypothetical clean-room checkpoint trained without touching MPI data would still need the body
   model at inference time to produce a measurement.

Distribution is separately and explicitly forbidden by the same licence ("shall not be copied,
shared, distributed, re-sold … or sub-licensed in whole or in part"), so vendoring `SMPL_NEUTRAL.pkl`
directly into a git tree or release ZIP — which several community forks do — does not launder it
either; it is simply a second violation.

**The commercial route exists** (`smpl@max-planck-innovation.de`; Meshcapade holds the exclusive
commercial sub-licence) **but the counterparty changed in February 2026**: Epic Games acquired
Meshcapade `[secondary — trade press]`. Meshcapade's own SMPL page does not yet mention Epic as of
2026-08-28, and no primary statement from either company addresses what happens to third-party SMPL
sub-licensing going forward. Epic now has its own avatar product line (MetaHuman) and its own
commercial interests. **If SMPL is ever on the roadmap, start the licence conversation now — the
terms and even the availability of small-consumer-app licensing are unverified and have gotten
strategically riskier, not more settled, over the last six months.**

**The escape that makes this affordable to skip:** the corpus's own accuracy finding — direct
silhouette regression beats mesh-then-measure (31.9mm vs 53–108mm waist MAE on BodyM) — means the
technically superior measurement approach is also the licence-clean approach and, per the patent
survey (§6 below), the patent-safer approach. Three independent reasons converge on: **keep the
classical pipeline; do not adopt SMPL-style model-fitting without a written legal opinion.**

---

## 5. Best compositions

- **BEST MONOLITHIC: none exists that is licence-clean.** Every single-model "photo in, measurements
  out" system surveyed — Sapiens, the SMPL-derived HMR family, DensePose — is non-commercial or
  SMPL-tainted. The monolithic option is foreclosed by licensing, not by technology.
- **BEST COMPOSED (recommended):** MediaPipe (landmarks + segmentation) + SAM 2.1 (precise target
  masks) + DINOv2 (cross-session patch re-identification) + Depth Anything V2 Small (relative depth)
  + our own classical measurement code, all on ONNX Runtime Web. Every component Apache-2.0 or MIT,
  code and weights independently verified, no UI attribution strings, no gated downloads, no custom
  licence review, express Apache-2.0 §3 patent grants from both Google and Meta.
- **BEST COMMERCIAL MVP:** the same composed stack. No commercial body-scan SDK (Bodygram, 3DLOOK,
  Styku, ZOZO) is adoptable — each is cloud-only (breaks zero-egress) and each is also a patent
  holder in the FTO survey (§6 below), so licensing their SDK buys patent peace at the cost of the
  architecture's core commitment and a competitor dependency.
- **BEST OPEN SELF-HOSTED:** identical to BEST COMPOSED — the browser-PWA architecture already is
  self-hosted, in the strongest available sense.
- **BEST MOBILE:** MediaPipe, the only surveyed option designed for on-device mobile from the start,
  with an Apache-2.0 grant that explicitly permits binary redistribution in an app bundle. Note that
  mobile bundling is exactly where NC licences bite hardest — CC-BY-NC forbids the commercial
  distribution an App Store listing inherently is, even for a nominally free app inside a commercial
  business.

---

## 6. Patent-licence interaction — three design choices that are both

Full detail lives in [`../patents/FREEDOM_TO_OPERATE_SURVEY.md`](../patents/FREEDOM_TO_OPERATE_SURVEY.md)
and [`../licenses/LICENSE_AND_PATENT_AUDIT.md §3B`](../licenses/LICENSE_AND_PATENT_AUDIT.md). Three
choices this audit's licence reasoning independently arrives at are *also* the patent-safe choice,
which is strong evidence they are the right architectural calls rather than a coincidence:

1. **Keep the classical pipeline, skip parametric-model fitting.** Buys distance from Amazon
   US11861860B2 (needs a CNN + 3D body model + refine loop) *and* avoids the SMPL licence entirely
   (§4.10). Two independent reasons, one decision. Caveat: the same classical-pipeline choice
   creates *exposure* to concrete-operator-chain claims like Ohio State US11244456B2 (hue
   normalisation → morphological open/close → iterative threshold → averaged composite) — keep a
   living do-not-implement list of patented classical chains next to the code, not just a licence
   deny-list.
2. **Never ship cloud sync.** Buys the entire ARANZ server-limitation patent genus (categorically
   outside claims requiring "transmitting to a remote server," "storing … remote from the capture
   device," "a web-based interface") *and* is the whole point of the zero-egress privacy
   architecture (§7 below). A single optional "share with your doctor" feature would move the
   product from categorically-outside to arguably-inside on both fronts simultaneously.
3. **Hold the line on single-modality RGB capture.** Buys distance from Canfield EP3286695B1
   (needs images differing in imaging modality) and US8218862B2 (needs controlled illumination) —
   but note the escape hatch is **EP-only**: the US sibling US9996923B2 replaces the modality
   limitation with a disjunctive list including "a time," which two ordinary phone photos weeks
   apart satisfy by definition. This is the single highest-value patent correction in the corpus
   and it means the skin/lesion-tracking branch of the product carries **HIGH** US patent risk
   regardless of what we do about modality — route to counsel before shipping any lesion-tracking
   feature that displays feature correspondence to the user (the escape that survives is reporting
   only a scalar and its trend, never a "here's the mole, here's where it moved" overlay).

---

## 7. The regulatory boundary — claims constrain the product as much as licences constrain the code

### 7.1 FDA general wellness — reissued January 6, 2026, and it changes the analysis

The operative guidance (*General Wellness: Policy for Low Risk Devices*, docket FDA-2014-N-1039) was
**reissued twice since the widely-cited 2016 version** (2019, then **January 2026**). Anyone working
from 2016-era knowledge is working from a document replaced twice.

- **Category 1 general-wellness claims** (no disease reference) explicitly include, verbatim,
  claims to "address a specific body structure or function, such as to increase or improve muscle
  size or body tone" and to "promote or maintain a healthy weight" — nearly the product's own
  pitch.
- **New in the January 2026 revision, and specifically about optical sensing:** products using
  non-invasive optical sensing to estimate physiologic parameters can qualify as general wellness,
  and — favourably — **"may display values, ranges, trends, baselines, or longitudinal summaries."**
  FDA has explicitly blessed longitudinal trend reporting for optical wellness measurement.
- **The sharpest constraint, and it is new:** outputs must **not** "include values that mimic those
  used clinically unless validated (e.g., manufacturer testing, peer-reviewed clinical literature)."
  Reporting waist circumference in centimetres is exactly such a value. This converts the
  repeatability work the capability dossiers are doing (§4 of `MISSING_CATEGORIES_AND_SATURATION.md`
  — nobody publishes test-retest for any image-based body/face method, ourselves included, yet) from
  a quality nicety into a **regulatory prerequisite**: either validate the centimetre output, or
  report change in arbitrary/relative units. This is an explicit product decision, not a default.
- **Five disqualifiers** apply to labelling, advertising, UI, **and functionality**: disease/clinical
  references or diagnostic thresholds; alert/alarm/clinical-action prompts; treatment guidance;
  claims of clinical equivalence/accuracy/"medical grade"; diagnosis/screening/monitoring intended
  use. The word "acne" in the UI, or a WHO waist-to-hip threshold shown next to the ratio, are each
  independently disqualifying. The goal parser (`src/goals/`) is therefore a **compliance-relevant
  component**: it must never emit a clinical condition label into the UI even when the user types
  one.
- **Staying a measurement instrument, not a coach**, is both an FDA-safety move (avoids Category-2
  disease-management framing) and a patent-safety move (§6 above, avoids Amazon's "body change
  journey" claims) — the same restraint buys two independent kinds of safety.

### 7.2 EU MDR — no safe harbour exists, and this is the largest open regulatory gap

MDCG 2019-11 (software qualification/classification guidance) could not be retrieved (EC document
server 403 on every route tried) and is `UNVERIFIED` in every source dossier. What is confirmed: the
**EU has no equivalent of the FDA general-wellness carve-out.** MDR Article 2(1)'s "intended purpose"
test includes "prediction and prognosis" of disease — a phrase absent from the old MDD — and a "is
this mole changing?" feature could plausibly meet it. **MDR Rule 11** classifies software providing
information for diagnostic/therapeutic decisions as Class IIa or higher, requiring a Notified Body.
**A feature set that is comfortably general-wellness in the US can be a Class IIa device in the EU on
identical functionality.** This needs a regulatory consultant before any EU launch — do not let an
engineer make this call.

### 7.3 Biometric and health-data privacy — zero-egress is a mitigation, not an exemption

| Statute | Verification status | What it means for us |
|---|---|---|
| **GDPR Art. 9** | 🟢 Fully verified, primary text | We likely sit *outside* the biometric limb (no identification/1:N matching) but land inside via the **health-data** limb — swelling, lesions, body composition are health data. Requires Art. 9(2)(a) explicit consent regardless. |
| **Washington MHMD (RCW 19.373)** | 🟢 Fully verified, primary text | **The most plaintiff-friendly statute in the set** — private right of action via the Consumer Protection Act. "Collect" explicitly includes "infer, derive"; body measurements inferred by algorithm from a photo are a textbook fit for the "derived from nonhealth information" clause. The requested-service exception (RCW 19.373.030(1)(a)(ii)) is a clean fit for a question-conditioned product ("are my eye bags improving?" is a literal user request), and the *sharing*-consent obligation — the statute's hardest one — is trivially satisfied because we never share. Consent-before-collection and the privacy notice are **still required**; zero-egress does not touch them. |
| **Illinois BIPA (740 ILCS 14)** | 🔴 Statutory text not retrieved (403/Cloudflare on every route) — `[inference from well-established structure only]` | Believed to use a **closed list** (retina/iris/fingerprint/voiceprint/hand-or-**face-geometry** scan) and to expressly exclude photographs and physical descriptions (height, weight, hair/eye colour). If that structure holds, body-circumference measurements are outside BIPA and photographs are outside it — but a **face-mesh landmark set is plausibly a "scan of face geometry"** and plausibly *is* a regulated biometric identifier. This single unresolved question gates the entire "are my eye bags improving?" feature class. The privacy persona (`../expansion/personas/privacy.md`) sharpens this: the obligation attaches to the entity that *creates and retains* the identifier, not only to one that transmits it — "we never upload the photo" is not the same defence as "we never derive or retain a biometric identifier," and the current on-device architecture only proves the former. |
| **Texas CUBI (Bus. & Com. Code §503.001)** | 🔴 Not retrieved (JS-gated) | Similar closed-list definition to BIPA `[UNVERIFIED]`; no private right of action, AG-enforced only — lower plaintiff risk, higher regulator risk. |
| **EU AI Act** | Flagged by the privacy persona as applicable **this month**, not independently re-verified by this audit | High-risk biometric-categorisation obligations may apply to any pipeline that creates and retains a face/body-geometry vector. Compounds the MDR gap (§7.2): deprioritising the mesh/landmark stack simultaneously defers the artefact that triggers both regimes — a second, independent reason for the same architectural call. |

**What zero-egress actually buys, stated plainly (do not oversell it):**

| Obligation | Solved by zero-egress? |
|---|---|
| Breach notification / security (GDPR Art. 32) | Almost entirely — no server, no server breach |
| MHMD sharing consent, no-sale | Entirely — nothing to share |
| Data-subject access/deletion rights | Mostly — user holds the data, but export/delete UI must still be built |
| Consent before collection (BIPA §15(b), MHMD, GDPR Art. 9(2)(a)) | **No — still fully required.** "Collect" includes infer/derive/process on-device |
| Privacy notice / retention-destruction schedule | **No — still required, and must be published** |
| FDA/MDR device classification | **No — completely orthogonal**, regulators care about claims, not topology |
| Patent infringement | **No — completely orthogonal**, see §6 |

The most common failure mode for a product with this architecture is *believing the architecture is
the compliance programme*. It is the best part of the compliance programme, and roughly half of it.

### 7.4 App-store policy — the gap nobody has looked at

Neither the licence dossier nor the patent survey analysed Apple App Review §1.4.1 (health claims) or
Google Play's Health apps / negative-body-image policy. These are **contractual gates that bite
before FDA does** and have rejected health-measurement apps for claims FDA would tolerate. Genuine,
unaddressed hole — flag for product/legal before any store submission.

---

## 8. Longitudinal licence stability — the same principle as the product itself

The product's core methodological principle (a stable bias is fine; a bias that moves is fatal)
applies verbatim to legal rights: **licence *revocability* is the dominant risk term, not licence
text at a point in time.**

- **Stable (irrevocable):** Apache-2.0 and MIT are irrevocable by their own terms once a version has
  shipped under them. The entire ADOPT-SAFE list (§2) has a legal half-life longer than the product
  is likely to run.
- **Drifting (revocable/terminable):** `apple-amlr` is expressly "revocable." DINOv3 and SAM 3 carry
  termination-on-breach clauses; SAM 3 additionally terminates if we ever assert a patent against
  Meta, meaning our own future IP posture could silently kill a dependency. Gated HuggingFace repos
  can be re-gated or have terms revised between CI runs with no warning.
- **Counterparty risk is now concrete:** the exclusive commercial sub-licensor for SMPL (Meshcapade)
  was acquired by a company (Epic) with its own competing avatar product line, six months before this
  audit. A licence relationship can change custodians without any change to the licence text.
- **The industry trend observed across this entire corpus is away from permissive licensing on
  frontier weights, not toward it** — DINOv3 and SAM 3 are both regressions from their Apache-2.0
  predecessors within the *same company*. Pin versions, vendor the licence text alongside the
  weights, and record the SHA and licence accepted at time of adoption.
- **Regulatory drift is real too and already observed once:** the FDA guidance has been reissued
  twice, most recently with a substantive new optical-sensing section. A compliance position needs an
  annual re-read, not a one-time memo.

**Verdict: the recommended composition (§5) is longitudinally stable because every component is
irrevocably licensed under Apache-2.0 or MIT.** That is a deliberate, defensible, and now
twice-independently-justified (licence stability + patent posture, §6) architectural constraint. The
moment SMPL, Depth Pro, DINOv3, or SAM 3 is added, the product takes on a drifting legal bias in
service of a promise — multi-year continuity — that a drifting licence directly undermines.

---

## 9. Open gaps — carried forward, not resolved here

1. MDCG 2019-11 / full EU MDR analysis — 403'd everywhere tried; needs a regulatory consultant.
2. BIPA and Texas CUBI statutory text — needs a Westlaw/Lexis-equipped read; the "does a face-mesh
   landmark set count as a scan of face geometry" question gates an entire feature class.
3. Post-Epic SMPL commercial terms and availability — genuinely unknown, not just unpublished.
4. No freedom-to-operate opinion exists anywhere in this corpus — required before any funding round,
   M&A diligence, or public accuracy claim (full detail: `../patents/FREEDOM_TO_OPERATE_SURVEY.md §9`).
5. No IP indemnity anywhere in the ADOPT-SAFE list — every licence disclaims warranties; if a model's
   training data turns out to have been unlawfully scraped, the liability is ours. An insurance
   question, not a licensing one.
6. App-store health-content policy (§7.4) — completely unanalysed.
7. Whether "on-device processing" defeats "collect" under Washington MHMD is genuinely unsettled —
   we have a strong requested-service-exception argument, not a resolved one.
8. SCIN dataset's full licence text needs a counsel read before any training run, despite the
   favourable grep result (§2).
