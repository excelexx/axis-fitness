# LICENSE, MODEL-WEIGHT RIGHTS, PATENTS AND REGULATORY EXPOSURE

**Area:** `license`
**Dossier path:** `brownfield/licenses/LICENSE_AND_PATENT_AUDIT.md`
**All "accessed" stamps in this document:** 2026-08-28
**Author's note on path:** the task specified `undefined/brownfield/licenses/...`. `undefined` is an
unresolved repo-root variable from the orchestrator; the real repo root is
`/Users/fireheartjerry/Code/axis-fitness`, and this file is written there.

**Template deviation (declared up front):** `DOSSIER_TEMPLATE.md` defines §1–§8 for *capability*
dossiers. Patents, dataset licences and regulatory exposure do not fit the candidate-row schema, so
they appear as lettered insertions §3A–§3D between §3 and §4. Template §1–§8 keep their numbering
and their order.

> **THIS IS NOT LEGAL ADVICE.** I am not a lawyer and this is not a freedom-to-operate opinion.
> Everything below is engineering-grade licence reading and patent *mapping* intended to tell you
> where a real lawyer is needed and where one is not. §3B in particular identifies claims we should
> read carefully; it does **not** conclude that we do or do not infringe.

---

## 1. Scope

This dossier covers the *legal* surface of the Axis measurement compiler: (a) source-code licences,
model-weights licences, redistribution and mobile-bundling rights for every component a reasonable
engineer would reach for when building question-conditioned body/face measurement; (b) dataset
licences for anything we might evaluate or fine-tune on; (c) the patent thicket around body
measurement from images, phone-based 3D body scanning, skin analysis from photographs,
progress-photo alignment and virtual fitting; (d) the wellness/medical-device regulatory boundary
and biometric-data privacy law as they apply to a fully on-device, zero-egress consumer app.

**What I explicitly did NOT cover, so the next agent knows:**

- **Accuracy, repeatability, TEM, or any measurement-quality question.** Not one number in this
  document is an accuracy claim. Where a component is technically excellent but legally unusable I
  say so and stop; the capability dossiers own the "does it actually measure anything" question.
- **Trademark clearance** for the name "Axis" — untouched.
- **Export control** beyond noting that Meta's DINOv3/SAM licences carry Trade Control clauses.
- **App-store policy** (Apple App Review §1.4.1 health claims, Google Play Health apps policy).
  These are contract-level constraints that bite *before* FDA does, and they are a real gap (§7).
- **Employment/works-made-for-hire and contributor-licence questions** for the Axis repo itself.
- **Insurance, indemnification, and the practical question of who we would sue or be sued by.**
- **A real FTO search.** I ran targeted Google Patents queries and read specific claims. A
  professional search would use classification codes (A61B 5/107, G06T 7/60, G16H) and a
  paid database, and would find art I did not.
- **China/Japan/Korea national patent families** except where they surfaced incidentally (ZOZO).

The current prototype (`src/goals/` deterministic parser, `src/analysis/` classical CV) has **zero
third-party model dependencies today** — `package.json` runtime deps are `react` and `react-dom`
only, and the repo is MIT with SIL-OFL fonts. That is a legally pristine starting position, and a
large part of this dossier's value is telling you exactly which additions would forfeit it.

---

## 2. Candidate table

Verdicts use Thoughtworks radar semantics, applied to the question **"can we ship this in a
commercial consumer app?"** — not "is it good technology". Several REJECTs are excellent technology.

`Kind ∈ {oss-repo, oss-model, os-api, commercial-sdk, dataset, legal-instrument}`

| Name | Kind | Code licence | **Weights licence (separate)** | Redistribute / bundle in app? | SaaS use? | Maintained (pushed / stars / open issues) | Verdict |
|---|---|---|---|---|---|---|---|
| **MediaPipe Tasks (Pose/Face/Hand/Segmenter)** | oss-repo + oss-model | Apache-2.0 | **Apache-2.0 for in-repo models; the separately-hosted `.task` bundles carry NO inline licence** — see §3.1 | Yes (repo models); bundles YELLOW | Yes | 2026-08-28 / 36.8k / 549 | **ADOPT** |
| **ONNX Runtime / ORT Web** | oss-repo | MIT | n/a (runtime) | Yes | Yes | 2026-08-28 / 21.7k / 1644 | **ADOPT** |
| **transformers.js** | oss-repo | Apache-2.0 | n/a (runtime) | Yes | Yes | 2026-08-28 / 16.3k / 274 | **ADOPT** |
| **TensorFlow.js** | oss-repo | Apache-2.0 | n/a (runtime) | Yes | Yes | active | **ADOPT** |
| **OpenCV 4.x (incl. opencv.js)** | oss-repo | Apache-2.0 (4.5.0+) | n/a | Yes | Yes | active | **ADOPT** (avoid `xfeatures2d` nonfree) |
| **SAM 2 / 2.1** | oss-repo + oss-model | Apache-2.0 | **Apache-2.0** (verified on `facebook/sam2.1-hiera-large`) | Yes | Yes | 2026-05-30 / 19.8k / 482 | **ADOPT** |
| **Depth Anything V2 — Small only** | oss-model | Apache-2.0 | **Apache-2.0** (Small ONLY) | Yes | Yes | 2026-03-24 / 8.7k / 241 | **TRIAL** (training-data provenance unresolved, §3.4) |
| **LoFTR** | oss-repo | Apache-2.0 | **UNVERIFIED — weights trained on ScanNet/MegaDepth, whose ToU is not Apache** | YELLOW | YELLOW | low activity | **ASSESS** |
| **Florence-2** | oss-model | MIT | MIT | Yes | Yes | stable | **ASSESS** (size/friction, not licence) |
| **Grounding DINO** | oss-repo + oss-model | Apache-2.0 | Apache-2.0 (HF card) | Yes | Yes | **2024-08-12** / 10.5k / 325 — stale | **ASSESS** |
| **SAM 3 / 3.1** | oss-repo + oss-model | **Custom "SAM License"** | Custom SAM License; **HF repo is gated** | Yes w/ conditions | Yes | 2026-08-26 / 11.5k / 345 | **ASSESS** (custom licence = legal review) |
| **DINOv3** | oss-repo + oss-model | **Custom "DINOv3 License"** | Same custom licence; **HF repo gated**; "Built with DINOv3" attribution required | Yes w/ conditions | Yes | 2026-07-15 / 11.3k / 157 | **ASSESS** |
| **DINOv2** | oss-repo + oss-model | **Apache-2.0** (verified) | Apache-2.0 | Yes | Yes | stable | **TRIAL** — the quiet GREEN alternative to DINOv3 |
| **Apple Depth Pro** | oss-repo + oss-model | Apple permissive-ish, **no patent grant** | **`apple-amlr` — RESEARCH PURPOSES ONLY, revocable** | **NO** | **NO** | 2025-04-21 / 5.7k / 79 | **REJECT** |
| **Sapiens (Meta)** | oss-repo + oss-model | **CC-BY-NC-4.0** | CC-BY-NC-4.0 | No | No | 2026-05-26 / 5.4k / 19 | **REJECT** |
| **DUSt3R / MASt3R** | oss-repo + oss-model | **CC-BY-NC-SA-4.0** | CC-BY-NC-SA-4.0 | No | No | 2025-06-30 / 3.1k / 102 | **REJECT** |
| **SMPL / SMPL-X / MANO / STAR / SUPR** | oss-model | non-commercial research | **non-commercial research; commercial via Max Planck Innovation / Meshcapade (now Epic)** | No w/o licence | No w/o licence | canonical | **HOLD** (licence conversation) |
| **FLAME 2023 ("open" variant)** | oss-model | **CC-BY-4.0** | CC-BY-4.0 | Yes | Yes | current | **TRIAL** — the one commercial-friendly MPI model |
| **SPIN / OSX / Hand4Whole / NLF / SMPLer-X / TokenHMR / PIXIE / DECA / MICA** | oss-repo | BSD / MIT / S-Lab / MPI-NC (mixed) | **Tainted: all require MPI body-model files or ship NC weights** | No | No | mixed | **REJECT** (see §3.3 — the propagation trap) |
| **Ultralytics YOLO (v8/v11/v12/…)** | oss-repo + oss-model | **AGPL-3.0** | AGPL-3.0 | **Fatal for our JS bundle** | Requires source release | 2026-08-28 / 61k / 92 | **REJECT** (or paid Enterprise) |
| **OpenPose** | oss-repo | **Non-commercial for commercial entities** | same | No | No | legacy | **REJECT** |
| **SuperPoint / SuperGlue** | oss-repo + oss-model | **Non-commercial research only** | same | No | No | legacy | **REJECT** |
| **Detectron2** | oss-repo | Apache-2.0 | per-model varies | Yes | Yes | active | **ASSESS** |
| **DensePose** | oss-repo + oss-model | **CC-BY-NC-4.0** | CC-BY-NC-4.0 | No | No | legacy | **REJECT** |

---

## 3. Per-candidate detail

### 3.0 The one structural finding that governs this whole document

**GitHub's licence badge, SPDX scanners, and `package.json` metadata are systematically WRONG for
this domain.** Concretely, verified today:

| Repo | What an automated scanner reports | What is actually true |
|---|---|---|
| `DepthAnything/Depth-Anything-V2` | `Apache-2.0` (GitHub API, verified) | Only the **Small** checkpoint is Apache-2.0. Base/Large/Giant are **CC-BY-NC-4.0**. |
| `isarandi/nlf` | `MIT` (GitHub API, verified) | LICENSE is MIT, but README line 5 states models are "available for **noncommercial research use**". |
| `IDEA-Research/OSX` | `MIT` | Cannot run without `SMPL_NEUTRAL.pkl` / `SMPLX_NEUTRAL.npz` downloaded from MPI under a **non-commercial** licence. |
| `mks0601/Hand4Whole_RELEASE` | `MIT` | Same — README §67 instructs you to fetch smpl/smplx/mano/flame from the MPI sites. |
| `apple/ml-depth-pro` | `NOASSERTION` | Code licence is permissive-ish; **weights are `apple-amlr`, research-only**. |

**Operational rule for Axis:** a licence check that reads only the repo LICENSE file is worthless
here. Every model addition must answer three questions separately — *code licence*, *weights
licence*, *what else must be downloaded to make it run*. I recommend encoding this as a checklist in
`SECURITY.md`'s sibling or a new `THIRD_PARTY.md`, and gating it in CI the same way
`tools/check-no-egress.mjs` gates the privacy claim.

---

### 3.1 MediaPipe — ADOPT (with one honest caveat)

- Canonical: <https://github.com/google-ai-edge/mediapipe> · docs
  <https://developers.google.com/edge/mediapipe/solutions/vision/pose_landmarker>
- Accessed 2026-08-28. Repo pushed **2026-08-28**, 36,759 stars, 549 open issues, not archived.
- **Code licence:** Apache-2.0. Verified by fetching
  `raw.githubusercontent.com/google-ai-edge/mediapipe/master/LICENSE` — confirmed Apache 2.0 header.
- **Weights licence:** This is the caveat, and I am going to be precise rather than comfortable.
  Models checked *into* the repository are covered by the repo's Apache-2.0 grant. But the
  production artefacts we would actually ship — the `.task` bundles on
  `storage.googleapis.com/mediapipe-*` — are **not** accompanied by an inline licence file, and I
  fetched the official Pose Landmarker docs page and confirmed the Models table has columns for
  "Model bundle / Input shape / Data type / Model Cards / Versions" and **no licence column**. The
  only licence statement on the page governs the page content (CC-BY-4.0) and code samples
  (Apache-2.0), not the bundles. I also tried to extract the BlazePose GHUM 3D model card PDF; it is
  image-based (79 embedded images, no extractable licence text).
  **Status: GREEN-leaning, marked YELLOW pending one email.** [inference]
- **What would resolve it:** one written confirmation from Google that the hosted `.task` bundles are
  Apache-2.0. Until then, prefer the in-repo model files, whose Apache-2.0 status is unambiguous.
- **GHUM sub-point (do not miss this):** BlazePose's 3D landmarks are supervised by fits of
  **GHUM/GHUML**, Google's proprietary statistical body model. GHUM itself has never been released
  under an open commercial licence. We consume *landmark outputs*, not GHUM, so no GHUM licence is
  needed — but if anyone proposes "let's fit GHUM directly", that is a Max-Planck-shaped problem
  wearing a Google hat. [inference]
- **Redistribution / mobile bundling / SaaS:** all permitted under Apache-2.0, with the standard
  NOTICE-file and attribution obligations. Apache-2.0 also gives us an **express patent grant**
  (§3 of Apache-2.0) from Google — genuinely valuable in a domain this patent-dense, and a reason to
  prefer Apache-2.0 components over MIT/BSD ones where the choice exists.
- **What it eliminates for us:** pose landmarks, face mesh, hand landmarks, selfie segmentation,
  running in-browser via WASM — i.e. most of the "find the target" half of the compiler, on-device,
  with no egress. **What remains unsolved:** metric scale, and every repeatability question.

### 3.2 The Max Planck body-model family — HOLD, and the ground has moved

- SMPL model licence: <https://smpl.is.tue.mpg.de/modellicense.html> (accessed 2026-08-28)
- SMPL-X model licence: <https://smpl-x.is.tue.mpg.de/modellicense.html> (accessed 2026-08-28)
- MANO: <https://mano.is.tue.mpg.de/license.html> · FLAME: <https://flame.is.tue.mpg.de/modellicense.html>
- STAR / SUPR: verified via `raw.githubusercontent.com/ahmedosman/{STAR,SUPR}/master/LICENSE` —
  both are verbatim the MPI "Software Copyright License for non-commercial scientific research
  purposes" template.

**The grant.** "a single-user, non-exclusive, non-transferable" licence for "the sole purpose of
performing non-commercial scientific research, non-commercial education, or non-commercial artistic
projects" [primary, licence text]. Commercial use is prohibited outright, including "incorporation
in a commercial product, use in a commercial service, or production of other artifacts for
commercial purposes."

**The propagation clause — this is the one that matters.** SMPL-X's licence prohibits "the use of
the Software to train methods/algorithms/neural networks/etc. for commercial, pornographic,
military, surveillance, or defamatory use" [primary, licence text]. That is not a copyright
argument about whether weights are derivative works; it is a **contractual** restriction that
attaches to anyone who accepted the licence to get the files. It is why every downstream checkpoint
in §3.3 is tainted regardless of what its own LICENSE file says.

**Distribution is separately forbidden:** "shall not be copied, shared, distributed, re-sold,
offered for re-sale, transferred or sub-licensed in whole or in part", one archive copy only. So we
could not ship the `.pkl` in an app bundle even if we somehow had non-commercial cover.

**Commercial licensing route:** `smpl@max-planck-innovation.de` (SMPL) and `ps-license@tue.mpg.de`
(MANO/FLAME/PS models). SMPL is "available for commercial licensing through Meshcapade.com", and
Meshcapade's own SMPL page states it "has an exclusive license to use and sub-license the use of the
SMPL Model to its customers" (accessed 2026-08-28). **Pricing is not public** on either the MPI or
Meshcapade side; you email sales and negotiate.

**SURPRISE / material change: Epic Games acquired Meshcapade in February 2026.** Multiple trade
outlets reported the acquisition (announced ~2026-02-20; Meshcapade team joining Epic, new Epic
office in Tübingen; price undisclosed) [secondary — trade press, labelled as such: MediaPost
2026-02-20, 80.lv, GameSpot, gamesmarket.global]. Meshcapade's own SMPL page does **not** mention
Epic as of 2026-08-28, and I could not find a primary Epic or MPI statement about what happens to
third-party SMPL sub-licensing. **Implication we must state rather than resolve:** the exclusive
commercial sub-licensor for the single most important body model in this field is now owned by a
company with its own avatar product line (MetaHuman) and its own commercial interests. Whether
small-consumer-app SMPL licences remain obtainable, and on what terms, is now **UNVERIFIED and
strategically riskier than it was six months ago.** If SMPL is on our roadmap, the licence
conversation should start now, not after we have built on it.

**FLAME is the exception worth knowing.** The FLAME licence page distinguishes the academic
2017–2020 models (non-commercial) from a **FLAME 2023 "open" model released under CC-BY-4.0**,
which permits commercial use (accessed 2026-08-28). If we ever need a parametric *face* model —
"are my eye bags improving?", "has the swelling under my jaw gone down?" — FLAME 2023 is the only
member of this family we can ship without a negotiation. **Verify the exact 2023 asset you download
carries the CC-BY-4.0 grant**, because the same site hosts NC variants and the download page is
login-gated; I could not fetch the gated download page to confirm per-file terms. `UNVERIFIED` at
file level; GREEN at licence-page level.

### 3.3 SMPL-derived checkpoints — REJECT, and the taint is real

Verified today by fetching each LICENSE and README:

| Repo | LICENSE file says | Reality |
|---|---|---|
| `nkolot/SPIN` | BSD-3-clause-ish (UPenn + MPI) | Needs SMPL from MPI. |
| `IDEA-Research/OSX` | **MIT** | README: download smpl, smplx, mano, flame from the MPI sites. |
| `mks0601/Hand4Whole_RELEASE` | **MIT** | Same instruction, same files. |
| `isarandi/nlf` | **MIT** | README: "Models … available for **noncommercial research use**". |
| `caizhongang/SMPLer-X` | **S-Lab License 1.0** — "for non-commercial purpose" | Non-commercial on its face. |
| `saidwivedi/TokenHMR` | MPI non-commercial template | Non-commercial on its face. |
| `yfeng95/PIXIE`, `YadiraF/DECA`, `Zielon/MICA` | MPI non-commercial template | Non-commercial; FLAME/SMPL-X derived. |

**Does the restriction propagate? Yes, in practice, for two independent reasons.** (1) Contract: you
personally accepted the MPI licence to obtain the `.pkl`, and it forbids commercial use and
commercial training. (2) Practical: the checkpoints are useless without the MPI files at inference
time, because they regress *SMPL parameters* — the pose/shape vector is meaningless without the
model that turns it into a mesh. So even a hypothetical clean-room checkpoint would still need the
body model to produce a measurement. An engineer who ships OSX because "it's MIT" has shipped a
non-commercial model into a paid consumer app.

**Watch for the quiet variant:** repos that vendor `SMPL_NEUTRAL.pkl` directly into the git tree or
into a release ZIP, which several community forks do. That is a distribution the MPI licence
forbids, and pulling it does not launder it.

### 3.4 Depth Anything V2 — TRIAL, **Small checkpoint only**

- Repo <https://github.com/DepthAnything/Depth-Anything-V2>, pushed 2026-03-24, 8,716 stars, 241
  open issues. GitHub reports repo licence `Apache-2.0` — misleading, see below.
- **Verified per-checkpoint by fetching the HF model cards (accessed 2026-08-28):**
  - `depth-anything/Depth-Anything-V2-Small` → YAML front-matter `license: apache-2.0` ✅
  - `depth-anything/Depth-Anything-V2-Large` → YAML front-matter `license: cc-by-nc-4.0` ❌
  - Base and Giant are reported CC-BY-NC-4.0 on the same pattern.
- **Two open, unanswered maintainer issues are themselves the finding:**
  - Issue #162 (opened 2024-09-15) asks the maintainers to relicense Base to Apache-2.0 to match
    Small. **No maintainer response visible.**
  - Issue #320 asks whether the Small checkpoint's *training data* is fully cleared for commercial
    use, i.e. whether commercial users inherit restrictions through the data rather than the weights.
    **No maintainer response visible.**
- **Assessment:** the Small checkpoint's *weights licence* is unambiguously Apache-2.0 and we can
  rely on it. The *training-data provenance* is genuinely unresolved by the people who would know,
  and they have declined to answer twice. That is a YELLOW inside a GREEN, and it is why this is
  TRIAL and not ADOPT. It is also a reminder that "Apache-2.0 weights" is a statement by the
  publisher about rights they assert, not a warranty of clean provenance — and none of these
  licences carry an IP indemnity.

### 3.5 Apple Depth Pro — **REJECT**, and this is the trap most engineers will fall into

- Repo <https://github.com/apple/ml-depth-pro>, pushed 2025-04-21, 5,683 stars, 79 open issues.
- **Code licence** (`LICENSE`, fetched verbatim 2026-08-28): an Apple sample-code-style grant —
  "Apple grants you a personal, non-exclusive license, under Apple's copyrights in this original
  Apple software … to use, reproduce, modify and redistribute the Apple Software, with or without
  modifications, in source and/or binary forms". No field-of-use restriction. Reads permissive.
- **BUT the weights are a different licence entirely.** `huggingface.co/apple/DepthPro` declares
  `license: apple-amlr`. I fetched the full text (accessed 2026-08-28). It grants a
  "personal, non-exclusive, worldwide, non-transferable, royalty-free, **revocable**, and limited
  license … **exclusively for Research Purposes**", and defines the term against us explicitly:
  > "'Research Purposes' means non-commercial scientific research and academic development
  > activities … 'Research Purposes' **does not include any commercial exploitation, product
  > development or use in any commercial product or service**."
  It further binds derivatives: "any Model Derivatives You may create … will be limited to Research
  Purposes as well" — so fine-tuning or distilling does not escape it.
- **Two extra teeth:** the grant is **revocable** at Apple's discretion (fatal for a product with a
  multi-year longitudinal data commitment — see §5), and *both* documents expressly disclaim any
  patent grant: "no other rights or licenses, express or implied, are granted by Apple herein,
  including but not limited to any patent … rights."
- **Verdict: REJECT.** Depth Pro's metric-depth-with-focal-length-estimation is exactly what our
  scale problem wants, which is precisely why someone will try to ship it. The repo LICENSE will
  reassure them. It should not.

### 3.6 SAM family — the version-by-version split the mandate flagged is real

- **SAM 1:** Apache-2.0 code and weights. GREEN.
- **SAM 2 / 2.1:** repo `LICENSE` fetched verbatim → **Apache License 2.0**, confirmed not a custom
  licence. Weights independently verified: `huggingface.co/facebook/sam2.1-hiera-large` declares
  `license: apache-2.0`. **GREEN on both axes.** Note the repo also carries `LICENSE_cctorch` for a
  vendored CUDA component — irrelevant to a browser build but relevant to a server build.
  Repo pushed 2026-05-30, 19,776 stars, 482 open issues.
- **SAM 3 / 3.1:** repo `LICENSE` fetched verbatim → **a custom "SAM License", not Apache-2.0**.
  GitHub API reports `NOASSERTION`, correctly. It does grant a "non-exclusive, worldwide,
  non-transferable and royalty-free limited license" covering commercial use, but adds: Trade
  Controls compliance and prohibited fields (military/warfare, nuclear, espionage, illegal weapons);
  a **patent-litigation termination clause** ("any licenses granted to you under this Agreement
  shall terminate as of the date such litigation or claim is filed"); and redistribution obligations
  (ship the agreement, acknowledge in publications). Additionally the `facebook/sam3` HF repo is
  **gated** — I hit "Access to model facebook/sam3 is restricted. You must have access to it and be
  authenticated" (accessed 2026-08-28). Repo pushed 2026-08-26, 11,511 stars, 345 open issues.
- **Practical guidance:** the mandate's suspicion was correct — SAM2 ≠ SAM3 legally. **Prefer SAM 2.1
  for anything we ship**, because Apache-2.0 needs no legal review and SAM 3's custom licence does.
  The gating is also an engineering cost: gated weights cannot be pulled by an unauthenticated CI
  job, and acceptance is per-account, which is a supply-chain and reproducibility problem for a repo
  whose CI currently enforces a hard no-egress guarantee.

### 3.7 DINOv2 vs DINOv3 — the older one is the freer one

- **DINOv2:** I fetched `raw.githubusercontent.com/facebookresearch/dinov2/main/LICENSE` and
  confirmed **Apache License 2.0** verbatim. (DINOv2 shipped under CC-BY-NC-4.0 at first release and
  was relicensed to Apache-2.0 later; the current file is Apache-2.0. If you have a vendored copy
  from an old checkout, check *its* header, not this one.) **GREEN.**
- **DINOv3:** `LICENSE.md` is a **custom "DINOv3 License"**. Commercial use is permitted, but:
  "DINO Materials" is defined to **include the trained model weights**, so all terms bind the
  weights; you must ship a copy of the agreement with any redistribution; you must **prominently
  display "Built with DINOv3"** on a website/UI/about page/product documentation; there is an
  acceptable-use policy (no reverse engineering, no ITAR/military/nuclear/espionage/weapons); and
  Meta may terminate on breach, after which you must delete and cease use. HF weights repos are
  **gated** (verified: `facebook/dinov3-vitb16-pretrain-lvd1689m` returned "Access … is restricted").
  Repo pushed 2026-07-15, 11,260 stars, 157 open issues; GitHub reports `NOASSERTION`.
- **Recommendation:** for a feature-embedding backbone used to *re-find the same physical patch
  across sessions* — our core longitudinal registration need — **DINOv2 (Apache-2.0) is the correct
  choice**, not DINOv3. We give up some representation quality and gain: no attribution string in
  our UI, no custom licence to review, no gated download in CI, no termination clause pointed at a
  product whose whole promise is multi-year continuity. If a benchmark later shows DINOv3 is
  decisively better for patch re-identification, that is a licence conversation, not a default.

### 3.8 AGPL and what it means for a client-side JS bundle — REJECT YOLO

This is the mandate's specific question and it deserves a precise answer, because the common
folklore ("AGPL only matters for servers") is **exactly backwards for us**.

- `ultralytics/ultralytics` LICENSE fetched verbatim → **GNU AFFERO GENERAL PUBLIC LICENSE v3**.
  Repo pushed 2026-08-28, 61,042 stars, 92 open issues — very much alive, and very much AGPL.
- **The clause that kills us is not §13, it is §5(c).** I fetched the AGPL-3.0 text
  (gnu.org/licenses/agpl-3.0.txt). §13 ("Remote Network Interaction") is the famous one: it triggers
  when users interact with a *modified* version *remotely over a network*. People assume a
  client-side app dodges it. But §5(c) says, of conveying a work based on the Program:
  > "You must license the entire work, **as a whole**, under this License to anyone who comes into
  > possession of a copy. This License will therefore apply … to the whole of the work, and all its
  > parts, **regardless of how they are packaged**."
- **Applied to Axis:** Axis is a browser PWA. Every visitor's browser downloads our JavaScript
  bundle. That download is *conveying a copy* of the work to that user. If AGPL-licensed code is
  linked into that bundle, §5(c) obliges us to license **the entire bundle** — our goal parser, our
  measurement pipeline, our UI, all of it — under AGPL-3.0 to every visitor, and to offer them
  Corresponding Source. A minified bundle is object code; the Corresponding Source obligation means
  the actual sources and build scripts. **A client-side JS bundle is the *worst* case for AGPL, not
  the best.** [inference — this is my reading of the licence text, not a lawyer's opinion, and it is
  the kind of conclusion worth $500 of a real lawyer's time before anyone relies on it.]
- **Ultralytics agrees, and says so commercially.** Their licensing page (accessed 2026-08-28)
  states an Enterprise Licence is required for "Any commercial product or service", "Proprietary /
  closed-source software", "Internal business tools or private company applications", and — note
  this — "custom-trained or **fine-tuned** YOLO models in a proprietary or commercial setting".
  Fine-tuning does not launder AGPL weights. **Pricing is not public**: "Our licensing is tailored to
  each organization's size and specific use case."
- **Verdict: REJECT for the shipped bundle.** Also reject for internal tooling unless someone buys
  the Enterprise licence, because Ultralytics explicitly names internal tools. The same analysis
  applies to any AGPL dependency (e.g. some `nnU-Net`-adjacent and some pose repos), so this belongs
  in the CI licence gate, not in anyone's memory.
- **Practical CI rule:** deny-list `AGPL-*`, `GPL-*`, `CC-BY-NC-*`, `CC-BY-NC-SA-*`, `NOASSERTION`,
  and `S-Lab` in dependency and model manifests; require an explicit human waiver to add any.

### 3.9 Fast verdicts on the rest

- **DUSt3R / MASt3R (Naver):** both LICENSE files fetched verbatim — **CC-BY-NC-SA-4.0**. Not merely
  non-commercial but **ShareAlike**, so even a non-commercial internal fork carries copyleft on
  adaptations. **REJECT.** Sparse-view 3D from two casual photos is exactly the friction profile we
  want, which makes this the most painful rejection in the document.
- **Sapiens (Meta):** LICENSE fetched → **CC-BY-NC-4.0**; HF card `facebook/sapiens-pose-1b`
  independently declares `license: cc-by-nc-4.0`. Consistent, and consistently unusable. **REJECT.**
  Note the asymmetry: Meta ships SAM2 Apache-2.0 and Sapiens CC-BY-NC — *per-model*, not per-company.
  Never reason about a licence from the vendor's name.
- **SuperPoint / SuperGlue (Magic Leap):** LICENSE fetched → "ACADEMIC OR NON-PROFIT ORGANIZATION
  NONCOMMERCIAL RESEARCH USE ONLY". **REJECT.** For local feature matching use **LoFTR** (Apache-2.0
  code, verified) or classical ORB/AKAZE in OpenCV (Apache-2.0, and SIFT's patent has expired so
  `cv::SIFT` is in the main module now — but **not** `xfeatures2d`'s SURF, which remains nonfree).
- **LoFTR:** code Apache-2.0 verified. **Weights UNVERIFIED** — trained on ScanNet and MegaDepth,
  and ScanNet's terms of use are a click-through research agreement, not Apache. Same class of
  question as Depth Anything #320. **ASSESS**, and if we adopt it, resolve the weights provenance.
- **OpenPose (CMU):** LICENSE fetched → "ACADEMIC OR NON-PROFIT ORGANIZATION NONCOMMERCIAL RESEARCH
  USE ONLY", with CMU offering commercial terms separately. **REJECT.** MediaPipe supersedes it
  technically anyway.
- **Detectron2:** Apache-2.0 verified. Fine as a framework. **But DensePose** —
  `facebookresearch/DensePose/main/LICENSE` fetched → **CC-BY-NC-4.0**. DensePose is the part
  anyone would actually want for body-surface correspondence, and it is the part we cannot have.
  **REJECT DensePose specifically.**
- **Grounding DINO:** code Apache-2.0 verified; `IDEA-Research/grounding-dino-base` HF card declares
  `license: apache-2.0`. Legally GREEN. **But last push 2024-08-12** — two years stale with 325 open
  issues. Rejected on maintenance, not licence. **ASSESS.**
- **Florence-2:** `microsoft/Florence-2-large` declares `license: mit` with a linked LICENSE. GREEN.
  Trained on FLD-5B; Microsoft asserts the rights. Fine legally; the question is friction/size.
- **Runtimes, all verified verbatim today:** ONNX Runtime **MIT**; TensorFlow.js **Apache-2.0**;
  transformers.js **Apache-2.0**; OpenCV 4.x **Apache-2.0**. All **ADOPT**, all safe to bundle.

---

## 3A. Dataset licences

Relevant to *evaluation* and *fine-tuning*. Note the asymmetry: using a dataset to compute a
benchmark number for an internal report is usually fine under NC terms; using it to train weights we
ship is not. Our zero-egress architecture does nothing to help here — this is about what we do on
our own machines before shipping.

| Dataset | Domain | Licence (verified) | Can we train shipped weights on it? |
|---|---|---|---|
| **AGORA** (MPI) | 3D body, SMPL-X GT | MPI non-commercial research; prohibits training NN "for commercial … use" (fetched agora.is.tue.mpg.de/license.html) | **NO** |
| **3DPW / SURREAL / AMASS** (MPI family) | 3D body / motion | Same MPI non-commercial template `[inference from family pattern — verify per dataset]` | **NO** |
| **CAESAR** | Anthropometric ground truth | Commercial, sold via SAE International; per-seat licence, **UNVERIFIED pricing** | Only if purchased |
| **HAM10000** | Dermoscopic lesions | **CC-BY-NC-4.0** (verified via Harvard Dataverse API `termsOfUse`) | **NO** |
| **Fitzpatrick17k** | Skin conditions across skin tones | **CC-BY-NC-SA-3.0** (verified in repo README) | **NO** — and ShareAlike |
| **SCIN** (Google) | Consumer-submitted skin condition photos | Custom "SCIN Data Use License". I grepped the full text: **no occurrence of "commercial" or "non-commercial"**; grant is "worldwide, royalty-free, non-sublicensable …, non-exclusive, **irrevocable**" | **Likely YES** — the only commercially usable derm set found. Read it in full before relying on it. |
| **ISIC Archive** | Lesions | **Mixed per-image** (CC-0, CC-BY, CC-BY-NC) | Only the CC-0/CC-BY subset; must filter per-image |

**Finding worth flagging:** the dermatology data landscape is almost entirely non-commercial, and
`SCIN` — consumer-phone-captured, which matches our capture modality far better than dermoscopy —
appears to be the sole exception. It is also the only one collected the way our users will capture.
That combination makes SCIN disproportionately valuable to us. **Recommend a full read of the SCIN
licence by counsel before it goes anywhere near a training run**, since "no NC clause found by grep"
is a weaker statement than "counsel confirmed the grant covers commercial model training".

Fitzpatrick17k's CC-BY-NC-**SA** deserves a specific warning: ShareAlike on a dataset used to train a
model raises the (unsettled) question of whether the weights are "adapted material". Do not be the
test case.

---

## 3B. Patents

Method: targeted queries against the Google Patents public query endpoint, then fetching and reading
**claim 1** of the most on-point results. I read claims, not abstracts — abstracts are marketing and
mislead about scope. Below, "reads on us" is assessed against *our current architecture* and against
*plausible roadmap architectures*, and I flag where those differ, because that difference is the
single most actionable thing in this section.

### The map

| Patent | Assignee | Priority | Grant | Subject |
|---|---|---|---|---|
| **US11861860B2** | Amazon | 2021-09-29 | 2024-01-02 | Body dimensions from 2D body images (expiry ~2041-10-10) |
| **US11903730B1** | Amazon | 2019-09-25 | 2024-02-20 | Body fat measurement from a 2D image |
| **US12004871B1** | Amazon | 2020-08-05 | 2024-06-11 | Personalized 3D body models and **body change journey** |
| **US12141924B1** | Amazon | 2022-09-26 | 2024-11-12 | **Cohort-based body change journeys** |
| **EP4035168B1** | Amazon | 2019-09-26 | 2024-06-19 | Predictive personalized 3D body models (EP) |
| **US10706262B2** | 3DLOOK | 2018-01-08 | 2020-07-07 | Intelligent body measurement (expiry ~2038-06-28) |
| **US11010896B2 / US11507781B2 / US10489683B1** | Bodygram | 2018-12-17 | 2019–2022 | Synthetic 3D training-data generation for measurement nets |
| **CA3097712C** | Bodygram | 2018-04-20 | 2021-10-12 | Full-body measurement extraction |
| **US10962404B2** | Bodygram | 2019-04-02 | 2021-03-30 | Weight from user photos via deep learning |
| **US12138073B2** | Bodygram | 2021-03-24 | 2024-11-12 | Body composition from user images |
| **US10636158B1** | Bodygram | 2020-01-13 | 2020-04-28 | Height estimation from a 2D image |
| **EP3286695B1** | Canfield | 2015-04-24 | **2026-03-11** | **Dermatological feature tracking over multiple images** |
| **US8218862B2** | Canfield | 2008-02-01 | 2012-07-10 | Mask design, registration, feature detection for skin analysis |
| **US9525867B2** | Canfield | 2011-09-06 | 2016-12-20 | Analyzing skin images |
| **EP3270770B1** | Canfield | 2015-03-18 | 2025-04-30 | Identifying skin features of interest |
| **US11452455B2** | Canfield | 2018-05-02 | 2022-09-27 | Skin reflectance and oiliness measurement |
| **US11278236B2** | Canfield | 2018-04-03 | 2022-03-22 | Assessing skin pigmentation from imaging |
| **US11817004B2** | L'Oréal | 2018-01-05 | 2023-11-14 | Machine-implemented facial health and beauty assistant |
| **US10719729B2** | Perfect Corp | 2018-06-06 | 2020-07-21 | Generating skin tone profiles |
| **US10628666B2 / US10702216B2 / US11640672B2** | Styku | 2010-06-08 | 2020–2023 | Body scan data, biometrics display, "ultra-low footprint" scanning |
| **WO2020072148A1 / WO2021025879A2** | Size Stream | 2018/2019 | pending | Mobile 3D body scanning |
| **EP3590373B1, RU2745345C1, TWI790369B, CA3048594A1** | ZOZO | 2017 | 2021–2024 | Size measurement device/system (**106 hits** — large family) |

### The three claims we should actually care about

**1. Amazon US11861860B2 — "Body dimensions from two-dimensional body images".** Claim 1, read
verbatim from the full text (freepatentsonline mirror, accessed 2026-08-28), requires *all* of:
receive a 2D image from a 2D camera → **segment** body pixels from non-body pixels to produce a
**silhouette** → process the silhouette with a **CNN** to produce body dimensions → generate a
**personalized 3D body model** → **compare** the 3D model against the image/silhouette to determine
a difference → **refine the silhouette** based on that difference → **re-process the refined
silhouette through the CNN** to produce refined dimensions.

That is a long claim, and every limitation must be present for literal infringement. Our current
pipeline does per-row silhouette width → Ramanujan ellipse circumference. It has **no CNN, no 3D
body model, and no refine-and-re-run loop**. On my reading we do **not** read on claim 1 today.
**But** the roadmap move everyone will propose — "fit a parametric body model and iterate to
improve the silhouette" — walks straight into the middle of it. **This is the single most important
sentence in this dossier: our classical, un-fashionable pipeline is also our patent moat, and
adopting SMPL-style model-fitting costs us both a Max Planck licence and our distance from Amazon's
claim.** Note also the priority date is 2021 and expiry ~2041; this is a young patent with a long
life, held by a company with the resources to enforce it.

**2. Amazon US12004871B1 — "body change journey".** Claim 1 begins "A method comprising: receiving,
by a processor, a plurality of two-dimensional body images of a body of a user **in a defined pose
from different body directions**…". The "body change journey" covers journey duration, daily calorie
limits, meal plans, exercise plans, recommended sleep, and periodic check-ins with visual progress
comparisons. Two observations. (a) The **multi-view, defined-pose** limitation is a real narrowing —
our whole product thesis is *fewer views, monocular, low friction*, which happens to move us away
from this claim. Low capture friction is not just a UX virtue; here it is a legal one. (b) The
*coaching* elements (meal plans, calorie limits, exercise prescriptions) are where Amazon's claims
concentrate. **Recommendation: keep Axis a measurement instrument and stay out of prescriptive
coaching.** That keeps us clear of US12004871B1 and US12141924B1, and — independently — keeps us
inside the FDA general wellness policy (§3C). The same restraint buys us two different kinds of
safety, which is a strong signal it is the right product boundary.

**3. Canfield EP3286695B1 — "Dermatological feature tracking over multiple images", granted
2026-03-11.** This is the closest thing in the entire thicket to "track this exact patch of my left
forearm over time", and it was granted five months ago across essentially all EPC states (AT, BE,
CH, DE, DK, ES, FI, FR, GB, GR, IE, IT, NL, NO, PL, PT, SE, TR, and more). Claim 1, verbatim, is a
method comprising: receiving first and second images of an area of skin **"wherein the first and
second images are images captured by one or more cameras and differ in imaging modality"** →
determining a first appearance of a skin feature → **predicting** its location in the second image
using a **parametric motion model** performing **global scale motion estimation** (alignment into a
common global coordinate system), **intermediate scale**, and **local scale** motion estimation →
**searching** near the predicted location → determining a correspondence relationship → displaying
the correspondence.

**The escape hatch is the second limitation: "differ in imaging modality."** Axis captures the same
modality every session — an ordinary phone RGB photo. Two RGB photos taken weeks apart do not
"differ in imaging modality" on any natural reading (Canfield's world is cross-polarized vs
standard vs UV vs multi-spectral clinical imaging). On that basis I read us as **outside claim 1**.
This is exactly the sort of single-limitation escape that a real FTO opinion exists to confirm or
demolish, because if a court construed "modality" broadly (different lighting? different device?
flash vs no flash?) the rest of the claim — hierarchical global/intermediate/local alignment then
predict-and-search — is a fair description of any good longitudinal registration pipeline. **Flag:
if we ever add a second capture modality (flash/no-flash pairs, cross-polarized filter, IR, or
TrueDepth alongside RGB) specifically to improve registration, we lose the escape hatch.** Get a
real opinion before doing that. Also check the US family member of EP3286695, which I did not
retrieve and which may lack the modality limitation — `UNVERIFIED`, and it is the highest-value
single follow-up in this section.

**4. 3DLOOK US10706262B2** claim 1 requires landmark **heatmaps** → relating them to an "abstract
three-dimensional body model" → **body slices** each representing an anthropometric measurement →
projecting each slice as a 2D landmark → **cross-section curve** → extract vertex → construct
surface. Highly specific, and notably it needs **no markers or reference objects**. Our per-row
width approach does not generate heatmaps or an abstract 3D body model, so I read us as outside it —
but the "body slices, each representing an anthropometric measurement" language is uncomfortably
close to the *concept* of our per-row silhouette integration, and the doctrine of equivalents is not
something I can assess. **Flag for counsel.**

### Honest limits of §3B

- I did not do a classification-code search, did not check file histories or continuations, did not
  check whether any of these are in reexamination or have been invalidated, and did not verify
  maintenance-fee status (a lapsed patent is not a threat). Amazon in particular files long
  continuation chains, so pending applications may be broader than the granted claims above.
- **ZOZO returned 106 hits** for a single naive query. That family is large, international, and
  unmapped here. If we ever ship garment sizing, ZOZO is a dedicated search of its own.
- Bodygram's cluster around **synthetic training-data generation** (US11010896B2, US11507781B2,
  US10489683B1) is a category we would otherwise wander into unthinkingly — "just render synthetic
  bodies to train the measurement net" is the obvious engineering move and it is patented.
- **A real FTO opinion is required before any funding round, any acquisition diligence, and before
  any public claim of measurement accuracy.** Nothing above substitutes for it. What §3B *does*
  give you is the reading list and the three claims to hand the lawyer first.

---

## 3C. Regulatory

### FDA — and the guidance was reissued eight months ago

**This is a genuine "your training data is stale" finding.** The operative document is *General
Wellness: Policy for Low Risk Devices*, and the current version is dated **January 6, 2026** (docket
FDA-2014-N-1039, CDRH; page "content current as of 01/06/2026"). It **supersedes the September 27,
2019 version** (which itself superseded the widely-cited July 2016 one). I downloaded the PDF and
extracted the text directly. Anyone working from the 2016 guidance is working from a document that
has been replaced twice.

**Two categories of general wellness intended use.** *Category 1* — claims about sustaining or
improving functions associated with a general state of health, **with no reference to diseases**,
limited to: weight management, physical fitness, relaxation/stress management, mental acuity,
self-esteem, sleep management, sexual function. *Category 2* — claims that do reference diseases,
but only as "healthy lifestyle choices may reduce the risk of / help living well with" a chronic
disease where that association is generally accepted in peer-reviewed literature.

**Why Axis sits comfortably in Category 1.** The guidance's own list of acceptable Category 1 claims
includes, verbatim:

> "Claims that address a specific body structure or function, such as to increase or improve muscle
> size or body tone, tone or firm the body or muscle…"

That is "are my calves getting bigger?" almost word for word. Also acceptable: "Claims to promote or
maintain a healthy weight", "Claims to promote self-esteem, such as to boost self-esteem". Explicitly
**not** acceptable: "A claim that a product will treat or diagnose obesity", "A claim that a product
will treat an eating disorder", and claims to restore a structure or function impaired by disease.

**The new optical-sensing section — read this one carefully, it is new and it is about us.** The
January 2026 revision adds language absent from earlier versions. FDA "may consider certain products
that use non-invasive sensing (e.g. optical sensing) to estimate, infer, or output physiologic
parameters … to be general wellness products when such outputs are intended solely for wellness
uses", provided they: are non-invasive and not implanted; pose no safety risk absent controls; are
not intended for diagnosis/cure/mitigation/prevention/treatment; are **not intended to substitute
for an FDA-authorized device**; **do not prompt or guide specific clinical action or medical
management**; and — the one that binds us hardest —

> "do not include values that mimic those used clinically unless validated (e.g. manufacturer
> testing, peer-reviewed clinical literature) to reflect those values."

And then, favourably:

> "Products that meet the aforementioned criteria may display **values, ranges, trends, baselines,
> or longitudinal summaries**, and may contextualize these outputs in relation to sleep, activity,
> stress, recovery, or similar wellness domains."

**FDA has explicitly blessed longitudinal trend reporting for optical wellness measurement.** That is
about as good as this could have gone for a product whose entire thesis is longitudinal trends.

**The five disqualifiers.** A product is *not* general wellness if its labelling, advertising, **UI**,
or **functionality** includes: (1) references to specific diseases, clinical conditions, or
**diagnostic thresholds**; (2) alerts/alarms/prompts recommending specific clinical action; (3)
treatment guidance; (4) claims of **clinical equivalence, clinical accuracy, "medical grade"**, or
substitution for an authorized device; (5) intended-use statements targeting diagnosis, screening,
monitoring or management of a disease. Note "user interface **or functionality**" — this is not just
a marketing-copy constraint, it constrains what we build.

**Allowed with care:** a notification that professional evaluation may be helpful when outputs fall
outside wellness ranges — **provided** it does not name a disease, does not characterize the output
as abnormal/pathological, includes no clinical thresholds or treatment recommendations, and provides
no ongoing monitoring alerts.

**Concrete rules for Axis derived from the above:**

- ✅ "Your left calf circumference trend, last 90 days." ✅ "Your baseline and current value."
- ❌ "Your mole shows asymmetry consistent with melanoma risk." — disqualifier (1) and (5).
- ❌ "Waist-to-hip ratio 0.95 — above the WHO threshold for cardiometabolic risk." — a clinical
  **threshold**, disqualifier (1). We may show the ratio; we may not show the threshold.
- ⚠️ **Reporting waist circumference in centimetres is "a value that mimics those used clinically."**
  Under the January 2026 language that is permitted *only if validated by manufacturer testing or
  peer-reviewed literature*. **This is the single sharpest regulatory constraint on us**, and it
  converts the repeatability work the other dossiers are doing from a quality nicety into a
  **regulatory prerequisite**. Either we validate our centimetre outputs, or we report change in
  arbitrary/relative units. This deserves an explicit product decision.
- ❌ "Track your acne" crosses the line the moment we name acne as a condition, grade its severity on
  a clinical scale (IGA, Leeds), or advise treatment. "Track this spot on your cheek and tell me if
  it is getting smaller" stays inside. **The word "acne" in the UI is a regulatory event.** The goal
  parser in `src/goals/` is therefore a compliance-relevant component: it maps free-text user input
  to targets and metrics, and it must not emit clinical condition labels into the UI even when the
  user types one.

### EU MDR

- The relevant instruments are **Regulation (EU) 2017/745 (MDR)** and **MDCG 2019-11** (guidance on
  qualification and classification of software). **I could not fetch MDCG 2019-11 — the EC document
  server returned 403 to both WebFetch and curl.** I am therefore marking the detail `UNVERIFIED`
  rather than reciting it from memory, per the template's hard rules.
- What I can say with confidence and want on the record: the EU has **no equivalent of the FDA
  general wellness safe harbour**. MDR Article 2(1)'s definition of "medical device" turns on the
  manufacturer's **intended purpose**, including "prediction and prognosis" of disease — language
  added in MDR that did not exist in the old MDD, and language that a "is this mole changing?"
  feature could arguably meet. **MDR Rule 11** classifies software that provides information used
  for diagnostic or therapeutic decisions as **Class IIa or higher**, which requires a Notified Body
  — expensive and slow. Software that merely stores, archives, or performs simple search is not a
  device.
- **Practical posture:** the EU boundary is *stricter* than the US one, and a product that is
  comfortably "general wellness" in the US can be a Class IIa device in the EU on the same feature
  set. Any EU launch needs a documented intended-purpose statement written by someone who does this
  for a living. **This is the largest single unresolved regulatory item in the dossier (§7).**

### Biometric and health-data privacy — how much does zero-egress actually buy us?

**GDPR Article 9** (fetched, verified). The special-category list includes "**biometric data for the
purpose of uniquely identifying a natural person**". That qualifier matters enormously and is
usually misquoted. Axis measures the user's own body; it does **not** perform identification or
1:N matching. On a careful reading, **the Art. 9 biometric limb likely does not apply to us.**
However Art. 9 *also* covers "**data concerning health**", and measurements of swelling under the
jaw, skin lesions, or body composition are health data on any sensible reading. **So we land inside
Article 9 anyway — via the health limb, not the biometric limb.** The practical consequence is the
same (we need Art. 9(2)(a) explicit consent), but the reasoning matters for the privacy notice,
which should not claim we are outside Art. 9.

Note also that GDPR applies to *processing*, and zero-egress does not make us a non-controller if we
determine purposes and means. It dramatically reduces breach risk and Art. 32 security exposure; it
does not switch the regulation off.

**Illinois BIPA (740 ILCS 14).** I was **unable to retrieve the statutory text** — ilga.gov returned
403/500 to every route I tried, Justia and FindLaw are Cloudflare-gated, and the public-act PDF
404s. I am therefore **not** reciting section text or damages figures as verified fact. What I will
record, flagged clearly:

- BIPA's definition of "biometric identifier" is a **closed list** (retina/iris scan, fingerprint,
  voiceprint, scan of hand or **face geometry**) and the statute **expressly excludes photographs**
  and **physical descriptions such as height, weight, hair colour, or eye colour**. `[inference from
  well-established structure of the statute — NOT verified against primary text in this session]`
- **If that structure holds, it is very good for us**: body circumference measurements are physical
  descriptions, and photographs are excluded. **The dangerous component is face geometry.** A
  face-mesh landmark set (e.g. MediaPipe Face Landmarker, which we would want for "are my eye bags
  improving?") is plausibly a "scan of face geometry" and plausibly *is* a biometric identifier
  under BIPA — and Illinois plaintiffs' firms have litigated exactly this against photo apps.
- **Zero-egress is a strong but incomplete defence.** BIPA regulates *collection*, *possession* and
  *storage* by a private entity, not just transmission. If face-geometry data lives only in the
  user's own browser storage under a key we never see, the argument that we never "collected" or
  "possessed" it is strong — but it is an argument, not a statutory exemption. BIPA §15(b)'s
  informed-written-consent-before-collection requirement is cheap to satisfy and expensive to skip.
- **Recommendation regardless of the above:** obtain explicit, separate, written-style consent
  before any face-geometry processing, publish a retention-and-destruction schedule, and never make
  face data leave the device. **Do not treat "it's all on-device" as a reason to skip the consent
  flow.** Statutory damages under BIPA are per-violation and have driven nine-figure settlements;
  the 2024 amendment (SB 2979) limiting accrual to a single recovery per person per collection
  method reduced but did not remove that exposure. `[figures deliberately omitted — UNVERIFIED]`

**Texas CUBI (Bus. & Com. Code §503.001).** **Could not verify** — statutes.capitol.texas.gov is
JS-gated and the "PDF" endpoint returns HTML. Recorded from general knowledge and flagged
`UNVERIFIED`: similar closed-list biometric definition, consent required before capture for a
commercial purpose, **no private right of action** — enforcement is by the Texas Attorney General,
who has become notably active in this area. Lower plaintiff risk than BIPA, higher regulator risk.

**Washington My Health My Data Act (ch. 19.373 RCW).** **Fully verified — I retrieved the complete
definitions section, the consent section, and the enforcement section.** This is, for us, the most
important privacy statute in the document, and the analysis is subtle.

- **"Consumer health data"** (RCW 19.373.010(8)) means personal information linked or reasonably
  linkable to a consumer that identifies their past/present/future physical or mental health status,
  and expressly includes "(v) Bodily functions, vital signs, symptoms, **or measurements**" and
  "(xiii) Any information … **derived or extrapolated from nonhealth information (such as proxy,
  derivative, inferred, or emergent data by any means, including algorithms or machine learning)**".
  **Body measurements inferred by an algorithm from a photograph are a textbook fit for (xiii).**
- **"Collect"** (subsection 5) means "to buy, rent, access, retain, receive, acquire, **infer,
  derive**, or otherwise process consumer health data **in any manner**". The words "infer" and
  "derive" are doing exactly the work our product does. This is far broader than "receive on a
  server", and **zero-egress does not obviously escape it.**
- **"Biometric data"** (subsection 4) requires that the data "**identifies** a consumer". Our
  measurements do not identify anyone, so we are likely outside the biometric limb — but as with
  GDPR, we land inside via the health-measurement limb regardless.
- **The safe harbour that saves us** — RCW 19.373.030(1)(a)(ii): a regulated entity may not collect
  consumer health data **except** with consent for a specified purpose, **or** "to the extent
  necessary to provide a product or service **that the consumer … has requested**". Axis is
  question-conditioned: the user literally types "are my eye bags improving?" and asks for the
  measurement. That is about as clean a fit for the requested-service exception as exists.
- **Sharing is separate and stricter** — 19.373.030(1)(b) requires consent "separate and distinct
  from the consent obtained to collect". **We do not share, which is the whole point of the egress
  guard.** Our architecture makes the hardest obligation in the statute trivially satisfied.
- **Enforcement is the sting** — RCW 19.373.090 declares violations to be unfair or deceptive acts
  under the Consumer Protection Act (ch. 19.86 RCW), which carries a **private right of action**.
  MHMD is the most plaintiff-friendly of the health-privacy statutes and it does not have BIPA's
  narrow closed-list definitions to hide behind.

**Bottom line on how strong zero-egress actually is.** Strong, and stronger than most such claims —
but it is a *mitigation*, not an *exemption*, and it protects unevenly:

| Obligation | Does zero-egress solve it? |
|---|---|
| Breach notification / security (GDPR Art. 32, state laws) | **Almost entirely.** No server, no server breach. Our real risk becomes device loss, and encryption-at-rest covers that. |
| MHMD *sharing* consent, no-sale, third-party disclosure | **Entirely.** There is nothing to share. |
| BIPA §15(d) disclosure limits, §15(c) no-profit | **Largely.** |
| Data-subject access / deletion rights | **Mostly** — the user holds the data; but we must still build export and delete, and say so. |
| **Consent before collection** (BIPA §15(b), MHMD, GDPR Art. 9(2)(a)) | **No. Still fully required.** "Collect" includes infer/derive/process on-device. |
| **Privacy notice / homepage link** (MHMD §19.373.020) | **No. Still required.** |
| **Retention & destruction schedule** (BIPA §15(a)) | **No. Still required**, and must be published. |
| **FDA / MDR device classification** | **No. Completely orthogonal.** Regulators care about claims, not topology. |
| **Patent infringement** | **No. Completely orthogonal.** |

The most common failure mode for a product with our architecture is *believing the architecture is
the compliance programme*. It is the best part of the compliance programme and it is roughly half of it.

---

## 3D. ADOPT-SAFE list

**Ship tomorrow, no legal review needed** (all licences read verbatim today, code **and** weights
verified independently):

1. **MediaPipe Tasks** — Apache-2.0 code + Apache-2.0 in-repo models. *One caveat*: prefer in-repo
   model files over the separately-hosted `.task` bundles until Google confirms bundle licensing (§3.1).
2. **ONNX Runtime / ORT Web** — MIT.
3. **transformers.js** — Apache-2.0.
4. **TensorFlow.js** — Apache-2.0.
5. **OpenCV 4.x / opencv.js** — Apache-2.0. Do not enable `xfeatures2d` (nonfree SURF).
6. **SAM 2 / 2.1** — Apache-2.0 code **and** Apache-2.0 weights, both independently verified.
7. **Depth Anything V2 — Small checkpoint ONLY** — Apache-2.0 weights. Never Base/Large/Giant.
8. **DINOv2** — Apache-2.0 code and weights.
9. **Florence-2** — MIT.
10. **Our own existing stack** — React (MIT), Vite (MIT), the MIT repo, SIL-OFL fonts. Clean.

**Needs a licence conversation or counsel first:**

| Component | Who to talk to / what to resolve |
|---|---|
| SMPL / SMPL-X / MANO / STAR / SUPR | `smpl@max-planck-innovation.de`, `ps-license@tue.mpg.de`, Meshcapade (now Epic). Pricing not public. Start early — see the Epic risk in §3.2. |
| FLAME 2023 | Confirm the specific downloaded asset is the CC-BY-4.0 "open" variant, not an NC one. |
| SAM 3 / 3.1, DINOv3 | Custom licences — 30 minutes of counsel each. DINOv3 also imposes a "Built with DINOv3" UI attribution and gated downloads. |
| Ultralytics YOLO | Enterprise licence, pricing not public — or (better) don't. |
| LoFTR weights | Resolve ScanNet/MegaDepth training-data terms. |
| SCIN dataset | Full read of the SCIN Data Use License before any training run. |
| Anything with `NOASSERTION` or a custom licence | By definition. |

**Never, under any circumstances, in the shipped product:** Apple Depth Pro weights · Sapiens ·
DUSt3R/MASt3R · SuperPoint/SuperGlue · OpenPose · DensePose · Depth Anything V2 Base/Large/Giant ·
any SMPL-derived checkpoint (OSX, Hand4Whole, NLF, SMPLer-X, TokenHMR, PIXIE, DECA, MICA, SPIN) ·
Ultralytics YOLO under AGPL · HAM10000 or Fitzpatrick17k as training data.

---

## 4. Compositions

- **BEST MONOLITHIC:** *None exists that is licence-clean.* Every single-model "photo in,
  measurements out" system — Sapiens, the SMPL-derived HMR family, DensePose — is non-commercial or
  SMPL-tainted. This is the defining fact of the legal surface: **the monolithic option is
  foreclosed by licensing, not by technology.**
- **BEST COMPOSED (and the actual recommendation):** MediaPipe (landmarks + segmentation, Apache-2.0)
  + SAM 2.1 (precise target masks, Apache-2.0) + DINOv2 (patch re-identification across sessions,
  Apache-2.0) + Depth Anything V2 **Small** (relative depth, Apache-2.0) + our own classical
  measurement code, all on ONNX Runtime Web (MIT). **Every component Apache-2.0 or MIT, code and
  weights verified separately, no attribution strings in the UI, no gated downloads, no custom
  licence review, express patent grants from Google and Meta via Apache-2.0 §3.**
- **BEST COMMERCIAL MVP:** the same composed stack. There is no commercial SDK worth buying here that
  does not also import a patent relationship — and the vendors with the best SDKs (Bodygram, 3DLOOK,
  Styku, ZOZO) are precisely the parties holding the patents in §3B. Licensing their SDK would buy
  patent peace; building on their SDK also makes us dependent on a competitor and breaks zero-egress,
  since all of them are cloud APIs. **Not recommended, but state the tradeoff honestly.**
- **BEST OPEN SELF-HOSTED:** identical to BEST COMPOSED. Our architecture is already self-hosted in
  the strongest sense — it runs in the user's browser.
- **BEST MOBILE:** MediaPipe, which is the only option here designed for on-device mobile from the
  start and whose Apache-2.0 grant explicitly permits binary redistribution in an app bundle. Note
  that "mobile bundling rights" is where NC licences bite hardest: CC-BY-NC forbids the commercial
  distribution that an App Store listing inherently is, even for a free app inside a commercial
  business.

---

## 5. Longitudinal verdict

The template asks whether a candidate would detect small within-person change over weeks. Translated
honestly to this surface: **would this licence still be valid, and on the same terms, in three
years?** For a product whose entire value proposition is a multi-year record of one person's body,
licence *stability* is exactly as load-bearing as measurement stability. A bias that is stable is
fine; a bias that drifts is fatal — and the same is true of legal rights.

**The dominant error term is licence revocability and counterparty change, not licence text.**

- **Stable (bias constant — fine):** Apache-2.0 and MIT are **irrevocable** by their own terms. Once
  we ship a version under Apache-2.0, that grant cannot be withdrawn from the code we have. This is
  not a small property. It means our entire ADOPT list has a legal half-life longer than the product.
- **Drifting (fatal):** `apple-amlr` is expressly **"revocable"**. The DINOv3 and SAM 3 licences
  contain termination-on-breach clauses, and SAM 3 adds termination if we ever file a patent claim
  against Meta — meaning our own future IP strategy could silently extinguish a licence we depend on.
  Gated HF repos can be un-gated, re-gated, or have terms revised between our CI runs.
- **The counterparty risk is now concrete, not theoretical.** Meshcapade — the exclusive commercial
  sub-licensor of SMPL — was acquired by Epic Games in February 2026. A body-model licence
  negotiated with a 30-person Tübingen startup is a different asset from one administered by Epic.
  **A product that depends on SMPL depends on a licensing relationship whose owner changed this
  year.** [secondary sources, §8]
- **Non-obvious drift risk: relicensing goes both ways.** DINOv2 moved *from* CC-BY-NC *to*
  Apache-2.0 — favourable. But nothing prevents a future model from moving the other way for new
  releases, and vendors increasingly ship *custom* licences instead of OSI ones (DINOv3 and SAM 3 are
  both regressions from their predecessors' Apache-2.0). **The industry trend over the period I can
  observe is away from permissive licensing, not toward it.** Pin versions, vendor the licence text
  alongside the weights, and record the SHA and the licence you accepted at the time.
- **Regulatory drift is real too, and we have direct evidence:** the FDA general wellness guidance
  has been reissued twice (2016 → 2019 → **January 2026**), and the current revision added an entire
  new optical-sensing section that materially changes our analysis. A compliance position taken today
  needs an annual re-read, not a one-time memo.

**Verdict: our recommended composition (§4) is longitudinally stable — every component is
irrevocably licensed under Apache-2.0 or MIT.** That is a deliberate and defensible architectural
choice, and it is worth accepting some measurement-quality cost to preserve it. The moment we add
SMPL, Depth Pro, DINOv3 or SAM 3, we take on a drifting legal bias in a product built on the promise
of continuity.

---

## 6. Kill list

- **Apple Depth Pro** — research-only weights (`apple-amlr`), revocable, no patent grant; permissive-looking code licence is a decoy.
- **Sapiens (Meta)** — CC-BY-NC-4.0 on code and weights.
- **DUSt3R** — CC-BY-NC-SA-4.0; non-commercial plus ShareAlike.
- **MASt3R** — CC-BY-NC-SA-4.0; same.
- **SuperPoint / SuperGlue** — non-commercial research only (Magic Leap).
- **OpenPose** — non-commercial for commercial entities (CMU).
- **DensePose** — CC-BY-NC-4.0.
- **Ultralytics YOLO (all versions)** — AGPL-3.0; §5(c) would force our entire browser bundle open. Enterprise licence pricing not public.
- **Depth Anything V2 Base / Large / Giant** — CC-BY-NC-4.0 weights (Small is fine).
- **SMPL / SMPL-X / MANO / STAR / SUPR** — research-only weights; commercial licence required; pricing not public; counterparty now Epic.
- **SPIN** — research-only weights (requires MPI SMPL).
- **OSX** — research-only weights despite MIT code.
- **Hand4Whole** — research-only weights despite MIT code.
- **NLF** — research-only weights despite MIT code (restriction stated only in README).
- **SMPLer-X** — S-Lab License 1.0, non-commercial.
- **TokenHMR** — MPI non-commercial licence.
- **PIXIE / DECA / MICA** — MPI non-commercial licence (FLAME/SMPL-X derived).
- **Grounding DINO** — licence is fine (Apache-2.0); **abandoned**, last push 2024-08-12 with 325 open issues.
- **HAM10000** — CC-BY-NC-4.0 dataset; cannot train shipped weights.
- **Fitzpatrick17k** — CC-BY-NC-SA-3.0 dataset; non-commercial plus ShareAlike.
- **AGORA / 3DPW / SURREAL / AMASS** — MPI non-commercial; explicitly prohibit training for commercial use.
- **CAESAR** — price (commercial licence via SAE, pricing unverified).
- **Commercial body-scan SDKs (Bodygram, 3DLOOK, Styku, ZOZO)** — cloud-dependent, which breaks the zero-egress product commitment outright; also the patent holders in §3B.

---

## 7. Open gaps

1. **MDCG 2019-11 and the EU MDR analysis are unverified.** The EC document server returned 403 to
   every route. This is the largest unresolved item here: the EU has no general-wellness safe harbour,
   Rule 11 is aggressive, and a feature set that is fine in the US may be Class IIa in the EU. **Needs
   a regulatory consultant before any EU launch. Do not let an engineer decide this.**
2. **BIPA and Texas CUBI statutory text unverified** — every primary source was 403/500/JS-gated. The
   §3C analysis is flagged `[inference]` where it depends on statutory structure. Someone with a
   Westlaw/Lexis seat should confirm, in particular whether a **face-mesh landmark set** constitutes
   a "scan of face geometry" under BIPA. That single question gates the entire "are my eye bags
   improving?" feature.
3. **The US family member of Canfield EP3286695** was not retrieved. The EP claim's "differ in
   imaging modality" limitation is our escape hatch; a US sibling without that limitation would be a
   much more serious problem. **Highest-value single follow-up in this dossier.**
4. **MediaPipe hosted `.task` bundle licensing** — one email to Google resolves it. Until then prefer
   in-repo models.
5. **Depth Anything V2 Small training-data provenance** — maintainers have declined to answer twice
   (issues #162, #320). If we ship it, we accept an unresolved provenance question.
6. **LoFTR weights provenance** (ScanNet/MegaDepth terms) — unresolved.
7. **Post-Epic SMPL commercial licensing terms and availability** — unknown, and not knowable without
   asking. If SMPL is on the roadmap, ask now.
8. **No FTO opinion exists.** Nothing in §3B is a substitute. Required before fundraising, M&A
   diligence, or any public accuracy claim.
9. **App-store policy not analysed at all** (Apple App Review §1.4.1, Google Play Health). These are
   contractual gates that bite *before* FDA does and have rejected health-measurement apps for claims
   FDA would have tolerated. Genuine hole.
10. **No patent-classification search, no continuation/reexam/maintenance-fee check.** The ZOZO family
    (106 hits on one naive query) is entirely unmapped.
11. **Whether "on-device processing" defeats "collect" under MHMD** is genuinely unsettled — the
    statutory definition includes "infer" and "derive". We have a strong requested-service exception
    argument (RCW 19.373.030(1)(a)(ii)), but it is an argument.
12. **No IP indemnity anywhere.** Every licence in the ADOPT list disclaims warranties. If a model's
    training data turns out to have been unlawfully scraped, the liability is ours, and Apache-2.0
    gives us nothing. This is an insurance question, not a licensing one.

---

## 8. Sources

All accessed **2026-08-28**. Primary sources (licence text, statute text, claim text) unless marked.

**Model & code licences — fetched verbatim**
- SMPL model licence — https://smpl.is.tue.mpg.de/modellicense.html
- SMPL-X model licence — https://smpl-x.is.tue.mpg.de/modellicense.html
- MANO licence — https://mano.is.tue.mpg.de/license.html
- FLAME licence — https://flame.is.tue.mpg.de/modellicense.html
- Meshcapade SMPL page — https://meshcapade.com/smpl/
- STAR — https://raw.githubusercontent.com/ahmedosman/STAR/master/LICENSE
- SUPR — https://raw.githubusercontent.com/ahmedosman/SUPR/master/LICENSE
- smplx — https://raw.githubusercontent.com/vchoutas/smplx/main/LICENSE
- smplify-x — https://raw.githubusercontent.com/vchoutas/smplify-x/master/LICENSE
- SPIN — https://raw.githubusercontent.com/nkolot/SPIN/master/LICENSE
- OSX LICENSE + README — https://raw.githubusercontent.com/IDEA-Research/OSX/main/{LICENSE,README.md}
- Hand4Whole LICENSE + README — https://raw.githubusercontent.com/mks0601/Hand4Whole_RELEASE/main/{LICENSE,README.md}
- NLF LICENSE + README — https://raw.githubusercontent.com/isarandi/nlf/main/{LICENSE,README.md}
- SMPLer-X — https://raw.githubusercontent.com/caizhongang/SMPLer-X/main/LICENSE
- TokenHMR — https://raw.githubusercontent.com/saidwivedi/TokenHMR/main/LICENSE
- PIXIE / DECA / MICA — raw.githubusercontent.com/{yfeng95/PIXIE,YadiraF/DECA,Zielon/MICA}/…/LICENSE
- Sapiens — https://raw.githubusercontent.com/facebookresearch/sapiens/main/LICENSE
- Sapiens weights card — https://huggingface.co/facebook/sapiens-pose-1b
- Apple Depth Pro code — https://raw.githubusercontent.com/apple/ml-depth-pro/main/LICENSE
- **Apple `apple-amlr` weights licence — https://huggingface.co/apple/DepthPro/raw/main/LICENSE**
- DUSt3R — https://raw.githubusercontent.com/naver/dust3r/main/LICENSE
- MASt3R — https://raw.githubusercontent.com/naver/mast3r/main/LICENSE
- SuperGlue — https://raw.githubusercontent.com/magicleap/SuperGluePretrainedNetwork/master/LICENSE
- LoFTR — https://raw.githubusercontent.com/zju3dv/LoFTR/master/LICENSE
- OpenPose — https://raw.githubusercontent.com/CMU-Perceptual-Computing-Lab/openpose/master/LICENSE
- Detectron2 — https://raw.githubusercontent.com/facebookresearch/detectron2/main/LICENSE
- DensePose — https://raw.githubusercontent.com/facebookresearch/DensePose/main/LICENSE
- Grounding DINO — https://raw.githubusercontent.com/IDEA-Research/GroundingDINO/main/LICENSE
- Grounding DINO weights — https://huggingface.co/IDEA-Research/grounding-dino-base
- DINOv2 — https://raw.githubusercontent.com/facebookresearch/dinov2/main/LICENSE
- DINOv3 — https://raw.githubusercontent.com/facebookresearch/dinov3/main/LICENSE.md
- SAM 2 — https://raw.githubusercontent.com/facebookresearch/sam2/main/LICENSE
- SAM 2.1 weights — https://huggingface.co/facebook/sam2.1-hiera-large
- SAM 3 — https://raw.githubusercontent.com/facebookresearch/sam3/main/LICENSE
- Depth Anything V2 Small / Large weights — https://huggingface.co/depth-anything/Depth-Anything-V2-{Small,Large}
- Depth Anything V2 issues #162, #320 — https://github.com/DepthAnything/Depth-Anything-V2/issues/{162,320}
- Florence-2 — https://huggingface.co/microsoft/Florence-2-large
- MediaPipe — https://raw.githubusercontent.com/google-ai-edge/mediapipe/master/LICENSE
- MediaPipe Pose Landmarker docs — https://developers.google.com/edge/mediapipe/solutions/vision/pose_landmarker
- ONNX Runtime — https://raw.githubusercontent.com/microsoft/onnxruntime/main/LICENSE
- TensorFlow.js — https://raw.githubusercontent.com/tensorflow/tfjs/master/LICENSE
- transformers.js — https://raw.githubusercontent.com/huggingface/transformers.js/main/LICENSE
- OpenCV — https://raw.githubusercontent.com/opencv/opencv/4.x/LICENSE
- Ultralytics AGPL — https://raw.githubusercontent.com/ultralytics/ultralytics/main/LICENSE
- Ultralytics licensing page — https://www.ultralytics.com/license
- **AGPL-3.0 full text (§5, §13) — https://www.gnu.org/licenses/agpl-3.0.txt**
- Repo health metrics (stars / open issues / pushed_at / spdx) — https://api.github.com/repos/{…}

**Datasets**
- AGORA licence — https://agora.is.tue.mpg.de/license.html
- HAM10000 terms — https://dataverse.harvard.edu/api/datasets/:persistentId/?persistentId=doi:10.7910/DVN/DBW86T
- Fitzpatrick17k — https://raw.githubusercontent.com/mattgroh/fitzpatrick17k/main/README.md
- SCIN Data Use License — https://raw.githubusercontent.com/google-research-datasets/scin/main/LICENSE

**Patents** (claim text read via Google Patents; US11861860B2 claim via FreePatentsOnline mirror)
- https://patents.google.com/patent/US11861860B2/en · https://www.freepatentsonline.com/11861860.html
- https://patents.google.com/patent/US12004871B1/en
- https://patents.google.com/patent/EP3286695B1/en
- https://patents.google.com/patent/US10706262B2/en
- Landscape queries via the Google Patents public query endpoint (`patents.google.com/xhr/query`) for
  assignees Amazon, Bodygram, ZOZO, 3DLOOK, Styku, Size Stream, Unspun, Canfield, Perfect Corp, L'Oréal.

**Regulatory**
- **FDA, *General Wellness: Policy for Low Risk Devices*, issued January 6, 2026**, docket
  FDA-2014-N-1039 — https://www.fda.gov/regulatory-information/search-fda-guidance-documents/general-wellness-policy-low-risk-devices
  (PDF: https://www.fda.gov/media/90652/download — downloaded and text-extracted)
- GDPR Article 9 — https://gdpr-info.eu/art-9-gdpr/
- Washington MHMD, RCW 19.373.010 (definitions), 19.373.030 (collection/sharing), 19.373.090
  (CPA application) — https://app.leg.wa.gov/RCW/default.aspx?cite=19.373.{010,030,090}
- MDCG 2019-11 — **NOT RETRIEVED (HTTP 403)**
- Illinois BIPA 740 ILCS 14 — **NOT RETRIEVED (ilga.gov 403/500; Justia & FindLaw Cloudflare-gated)**
- Texas CUBI §503.001 — **NOT RETRIEVED (JS-gated)**

**Secondary sources — explicitly labelled, used only for the Epic/Meshcapade acquisition**
- MediaPost, "Epic Games Acquires Firm That Makes 3D 'Humans'", 2026-02-20 —
  https://www.mediapost.com/publications/article/412940/
- 80.lv — https://80.lv/articles/ai-motion-capture-startup-meshcapade-now-part-of-epic-games
- GamesMarket — https://www.gamesmarket.global/epic-games-acquires-meshcapade-and-will-establish-a-presence-in-tubingen/
- GameSpot — https://www.gamespot.com/articles/fortnite-studio-buys-this-digital-human-company/1100-6538258/
