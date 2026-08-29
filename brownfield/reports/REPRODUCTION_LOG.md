# Reproduction log

**Status: empty. Nothing has been reproduced.** The 24,000-line research corpus this log
sits alongside was a mapping pass: candidates were read about (repo pages, papers, licence
files, model cards fetched live where network access allowed), never run. No repo has been
cloned into `brownfield/repos/` (currently empty, and git-ignored — see
`brownfield/.gitignore`), no model has been loaded, no weight file has been downloaded, and
no line in any capability dossier's "accuracy" or "repeatability" column was measured by
this programme — every one is `[vendor]`, `[paper]`, `[independent]`, or `[inference]`,
never `[our-verification]` except the licence probe (`brownfield/probes/verify-licenses.sh`,
whose output lives in `brownfield/licenses/VERIFIED_LICENSES.md` and is the *only*
first-hand technical verification this programme has actually run).

This document is the template and the priority queue for the reproduction work that comes
next. Each entry gets filled in — status, actual numbers, actual obstacles hit — as
reproduction happens. Nothing below the horizontal rule in each entry is true yet; it is a
prediction, made honestly as a prediction, so that a future reader can see how much of the
mapping pass's judgement survives contact with a real GPU and a real license file.

---

## How to fill in an entry

Each entry follows this shape. Copy it for new candidates.

```
### N. Candidate name

- **Source dossier:** brownfield/capabilities/<area>/<FILE>.md §X
- **Why this rank:** (one sentence, tied to product leverage, not novelty)
- **Predicted dependency obstacles:** ...
- **Predicted licensing obstacles:** ...
- **Environment needed:** ...
- **Status:** NOT STARTED | IN PROGRESS | DONE | ABANDONED (with reason)
- **Actual result:** (filled in after running — numbers, with the same
  [vendor]/[paper]/[independent]/[inference] tagging discipline, but now tagged
  [our-reproduction] where we generated the number ourselves)
- **Actual obstacles hit:** (filled in after running — what the prediction got wrong)
- **Date run / re-run:**
```

---

## Priority queue

Ranked by **leverage** (how much product risk it retires) and **cost** (cheapest genuinely
informative thing first), not by how interesting the technology is. The single highest-
leverage item is not a model at all — it is the harness itself, because every other item's
result is uninterpretable without it.

### 1. Build the test-retest harness and run the internal repeatability probe

- **Source dossier:** `reports/BENCHMARKS.md` §3 (this report), `datasets/DATASETS_AND_BENCHMARKS.md` §7–§8
- **Why this rank:** Every other item in this queue produces an accuracy or a demo, not a
  decision, until this exists. The corpus's own headline finding is that no published
  repeatability number exists for any candidate at any price — so no amount of reading
  substitutes for running this once.
- **Predicted dependency obstacles:** None technical — this is a data-collection exercise
  plus the statistics formulas already specified in `capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md`
  §3.1.1–§3.1.6, implementable in the Python stack in §4 below with zero exotic packages.
  The real obstacle is process, not code: recruiting 15–25 volunteers, running the consent
  process (`reports/BENCHMARKS.md` §4), and the discipline of a genuine 6–8 week weekly
  cadence without letting it slip.
- **Predicted licensing obstacles:** None — this is our own data, our own code.
- **Environment needed:** Phones (at minimum one iOS and one Android device, ideally 2–3
  models of each to catch device-specific ISP behaviour per
  `expansion/gapfill/ISP_RADIOMETRIC_PROVENANCE.md`), a Python 3.11+ environment with the
  stack in §4, and a private, encrypted storage location for the captured images that
  mirrors the product's own no-egress posture (see the consent/handling note in
  `reports/BENCHMARKS.md` §4 — this corpus must not be conflated with the shipped app's own
  in-product repeatability probe).
- **Status:** NOT STARTED

### 2. Direct silhouette-regression reproduction on BodyM

- **Source dossier:** `datasets/DATASETS_AND_BENCHMARKS.md` §2, §4 (BodyM); corroborated by
  the corpus's established finding that direct silhouette regression (31.9 mm waist MAE,
  single view) beats mesh-then-measure HMR (53–108 mm) on the same dataset
- **Why this rank:** This is the corpus's single most load-bearing *architectural* claim —
  that reconstructing 3D geometry in order to measure it is actively worse than regressing
  the measurement directly from a silhouette — and it has never been independently
  re-run by this programme. If it does not reproduce, the product's entire "skip the mesh
  stack" bet (`expansion/MISSING_CATEGORIES_AND_SATURATION.md` §3.5) needs re-examining.
  Also the cheapest item on this list with a real accuracy number attached: BodyM already
  ships tape-measure ground truth, so this needs no new photography.
- **Predicted dependency obstacles:** BodyM's exact GitHub mirror path returned 404 in the
  mapping pass's network sandbox (`datasets/DATASETS_AND_BENCHMARKS.md` §4) — first task is
  simply re-locating and confirming the live download path via AWS Open Data. A silhouette
  regressor is architecturally simple (classical CV or a small CNN over a binary mask) —
  low implementation risk once the data is in hand.
- **Predicted licensing obstacles:** BodyM's licence is "Amazon-authored, custom research
  license, non-commercial-flavoured" (`datasets/DATASETS_AND_BENCHMARKS.md` §2) — fine for
  an internal reproduction/eval run, but the exact terms must be re-read in full (not
  assumed from the one-line summary above) before any derived model or number is used in a
  product decision document, and never as training data for a shipped model without a
  separate reading.
- **Environment needed:** Python stack (§4 below); no GPU strictly required for a classical
  silhouette-to-ellipse baseline, a GPU helps if a small learned regressor is also tried for
  comparison.
- **Status:** NOT STARTED

### 3. MediaPipe Tasks (pose/face landmarks) — in-browser smoke test

- **Source dossier:** `licenses/LICENSE_AND_PATENT_AUDIT.md` §3.1, §3D (ADOPT-SAFE #1);
  `licenses/VERIFIED_LICENSES.md`
- **Why this rank:** Cleanest licence in the entire corpus (Apache-2.0 code, Apache-2.0
  in-repo model files, independently verified by direct LICENSE fetch) and the only
  candidate the corpus rates safe to ship with zero legal review. Low cost, immediate
  integration relevance to `src/analysis/`, and the natural first thing to run inside the
  actual browser/WASM runtime the product ships on — every other candidate in this queue is
  academically interesting until it has been proven to run inside that specific runtime.
- **Predicted dependency obstacles:** The audit's own open caveat — prefer in-repo model
  files over the separately-hosted `.task` bundles, whose licensing terms were not
  independently confirmed (`licenses/LICENSE_AND_PATENT_AUDIT.md` §3.1) — must be resolved
  by testing which artefact the browser build actually needs and re-verifying its licence
  before relying on it, not assumed clean by association.
- **Predicted licensing obstacles:** None expected for in-repo model files; the `.task`
  bundle question above is the one open item.
- **Environment needed:** Standard browser dev environment already in this repo (`vite`,
  the existing `src/` toolchain); no new infrastructure.
- **Status:** NOT STARTED

### 4. SAM 2.1 (segmentation) — on-device feasibility and repeatability smoke test

- **Source dossier:** `licenses/LICENSE_AND_PATENT_AUDIT.md` §3.6, §3D (ADOPT-SAFE #6);
  `licenses/VERIFIED_LICENSES.md` (Apache License, code and weights, both independently
  fetched)
- **Why this rank:** Segmentation is a precondition for most body/skin/limb metrics, and
  this is the one segmentation candidate that clears licence review outright. But the
  corpus's own structural finding (`expansion/MISSING_CATEGORIES_AND_SATURATION.md` §2 —
  "the measurement algebra generalises; segmentation never does", reinvented independently
  by CellProfiler, QuPath, and PlantCV) means the real question is not "does SAM 2.1 run"
  but "does its segmentation boundary move session-to-session on an unchanged subject" —
  which folds directly into the harness in item 1.
- **Predicted dependency obstacles:** Server-GPU-class model by default; needs an explicit
  feasibility check against WASM/WebGPU/CoreML/mobile export before it can be scored on
  axis 8 (mobile feasibility) in `reports/BENCHMARKS.md` §2 — this has not been attempted.
- **Predicted licensing obstacles:** None expected — already independently verified.
- **Environment needed:** A GPU for the first feasibility pass; a mobile-export toolchain
  (CoreML / TFLite / ONNX-Web, whichever proves viable) for the on-device attempt.
- **Status:** NOT STARTED

### 5. DINOv2 (cross-session correspondence features) — repeatability smoke test

- **Source dossier:** `licenses/LICENSE_AND_PATENT_AUDIT.md` §3.7, §3D (ADOPT-SAFE #8);
  `expansion/MISSING_CATEGORIES_AND_SATURATION.md` §3.5 ("DINOv2 (Apache-2.0) is the
  correct [choice] for our core longitudinal registration need")
- **Why this rank:** Registration/correspondence is the corpus's own named dominant error
  term (`capabilities/registration/LONGITUDINAL_CORRESPONDENCE.md` §7.4), and DINOv2 is the
  one feature-correspondence candidate that is both licence-clean and explicitly preferred
  over DINOv3 for this reason (the newer version has restrictive terms —
  `licenses/LICENSE_AND_PATENT_AUDIT.md` §3.7). Needs to be tested specifically for
  *session-to-session* feature stability, not one-shot correspondence quality, which is
  the axis nobody in the literature reports (§2.3 of the saturation synthesis).
- **Predicted dependency obstacles:** Server-side (PyTorch) by default, same mobile-export
  question as item 4.
- **Predicted licensing obstacles:** None expected.
- **Environment needed:** GPU for feature extraction; the harness from item 1 to actually
  score session-to-session stability.
- **Status:** NOT STARTED

### 6. Anny (NAVER) — permissive body-model feasibility check

- **Source dossier:** `capabilities/body/BODY.md` §2a (ADOPT); `licenses/LICENSE_AND_PATENT_AUDIT.md`
  §3.2 (context on the SMPL-family licensing landscape this model escapes)
- **Why this rank:** The corpus's headline finding on 3D reconstruction (item 2 above) means
  this is explicitly **not** urgent for the measurement pipeline itself, but it is the one
  body-model candidate genuinely free of the SMPL non-commercial taint (Apache-2.0 code,
  CC0-1.0 MakeHuman assets), and confirming that a TS/WebGPU port is actually feasible (the
  dossier flags this as `[inference]` — "I did not find an existing JS port",
  `capabilities/body/BODY.md` §2a footnote) is worth doing once, cheaply, before any product
  decision leans on 3D being available if the 2.5D surface-normals workstream
  (`expansion/MISSING_CATEGORIES_AND_SATURATION.md` §3.5) ever needs a body prior.
- **Predicted dependency obstacles:** No existing JS/WASM port confirmed to exist; this
  reproduction would need to prototype LBS + blendshape evaluation in WebGPU from the
  PyTorch reference, which is a real (if well-understood) porting effort, not a smoke test.
- **Predicted licensing obstacles:** None expected — genuinely the cleanest body-model
  candidate found.
- **Environment needed:** PyTorch environment to run the reference implementation first;
  WebGPU-capable browser for the port attempt.
- **Status:** NOT STARTED — lowest urgency of the six, kept in the queue rather than dropped
  because it is the one body-model item with no licence risk at all.

---

## Explicitly deferred / not queued, and why

- **Any SMPL-derived checkpoint** (OSX, Hand4Whole, NLF, SMPLer-X, TokenHMR, HMR2.0/4DHumans,
  PIXIE, DECA, MICA, SPIN) — REJECTed on licence grounds in `licenses/LICENSE_AND_PATENT_AUDIT.md`
  §3D ("Never, under any circumstances, in the shipped product"), independent of any
  accuracy number. Not worth reproduction effort until/unless a commercial SMPL licence is
  actually negotiated (`licenses/LICENSE_AND_PATENT_AUDIT.md` §3D's "needs a licence
  conversation" table).
- **Apple Depth Pro, Sapiens, DUSt3R/MASt3R, SuperPoint/SuperGlue, OpenPose, DensePose,
  Depth Anything V2 Base/Large/Giant** — same treatment, same source table.
- **CAESAR, Human3.6M, AGORA** as datasets — cost- or licence-gated per
  `datasets/DATASETS_AND_BENCHMARKS.md` §9; revisit only if a specific accuracy claim
  requires a large professionally-measured cross-sectional set and budget is explicitly
  allocated.
- **The mesh/3D geometry stack generally** — deprioritised, not rejected, per
  `expansion/MISSING_CATEGORIES_AND_SATURATION.md` §3.5. Item 6 above is the one thread kept
  alive specifically because it is licence-clean; nothing else in the 3D stack is queued.

---

## Environment we will need

- **Python 3.11+** for the offline validation harness (never shipped — Axis ships no
  Python). Verified-clean packages per `capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md`
  §3.9: `statsmodels`, `scipy`, `ruptures`, `MAPIE`, `pymannkendall`, `PyMC`, `numpyro`,
  `cmdstanpy`, `GPy`/`GPyTorch` (research-only use, not shipped). **Do not add `pingouin`**
  (GPL-3.0) even for internal notebooks near shipped code paths — compute any needed ICC via
  a two-way ANOVA in `statsmodels` instead, per the same section.
- **A GPU** for any server-side candidate (SAM 2.1, DINOv2, Anny's PyTorch reference, any
  future mesh-recovery candidate kept for research-only comparison). Not required for the
  harness itself or for classical/TypeScript candidates.
- **A device matrix**, not a single phone: per
  `expansion/gapfill/ISP_RADIOMETRIC_PROVENANCE.md`, ISP behaviour is scene-conditioned and
  device-specific, and the product's own capture-chain-provenance finding
  (`expansion/MISSING_CATEGORIES_AND_SATURATION.md` §1 item 3) means at least 2–3 iOS and
  2–3 Android models are needed before any repeatability number can be trusted as
  device-general rather than device-specific. Record full photometric/device provenance per
  capture from day one (device, OS build, app version, physical camera used, achieved
  control tier) — retrofitting this after the fact is the exact schema gap the metrology
  persona flagged as currently blocking.
- **The existing TypeScript/browser toolchain** (`vite`, `src/`) for any candidate destined
  to actually ship, plus a WASM/WebGPU-capable browser for feasibility testing of
  currently-server-side candidates (items 4, 5, 6 above).
- **Encrypted, access-controlled local storage** for the captured harness corpus, isolated
  from — never merged with — any real user's in-product data, per the consent note in
  `reports/BENCHMARKS.md` §4.
- **`brownfield/probes/`** as the home for small, targeted verification scripts (the
  existing `verify-licenses.sh` is the template) and **`brownfield/benchmarks/`** as the home
  for the harness itself, per the layout already declared in `brownfield/README.md`. Both
  directories exist and are currently empty.

## Sources

- `brownfield/README.md` — repo layout and the `repos/`/`papers/`/`benchmarks/` conventions.
- `brownfield/.gitignore` — confirms `repos/`, `papers/*.pdf`, and `model-cards/weights/`
  are git-ignored by design; nothing has been cloned into any of them.
- `brownfield/probes/verify-licenses.sh` and `brownfield/licenses/VERIFIED_LICENSES.md` —
  the one piece of first-hand verification actually run by this programme to date.
- `brownfield/licenses/LICENSE_AND_PATENT_AUDIT.md` §3D — the ADOPT-SAFE list this queue is
  built from.
- `brownfield/datasets/DATASETS_AND_BENCHMARKS.md` §2, §4, §7 — BodyM detail and the
  internal-corpus design this queue's item 1 executes.
- `brownfield/capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md` §3.9 — the Python
  stack.
- `brownfield/capabilities/body/BODY.md` §2a — the body-model candidate table.
- `brownfield/expansion/gapfill/ISP_RADIOMETRIC_PROVENANCE.md` — device-matrix rationale.
