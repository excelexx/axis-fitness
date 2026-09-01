# BODY — human body geometry, mesh recovery and anthropometry


> **Added 2026-08-31, and not folded into the text below.** **20 repositories** and **6 papers** were catalogued against this capability and are *not* discussed anywhere in this dossier. They are in [`../../reports/SOURCE_CATALOG.json`](../../reports/SOURCE_CATALOG.json) (filter on `capability`), tabulated in `reports/CAPABILITY_MATRIX.md` §19, and synthesised in [`../../reports/BROWNFIELD_EXPANSION_2026-08-31.md`](../../reports/BROWNFIELD_EXPANSION_2026-08-31.md).
>
> Every one carries `NOT MEASURED` for repeatability, and the paper rows record that the full text was not read. Treat them as a verified reading list, not as evidence.
>
> Worth looking at first: `DavidBoja/SMPL-Anthropometry`, `ervwalter/trendweight`.

Brownfield dossier. Surface: **body**.
Author: research agent. Accessed / verified: **2026-08-28** (all "accessed" stamps in
this document are 2026-08-28 unless otherwise noted).
Follows `brownfield/DOSSIER_TEMPLATE.md`.

> **Read §3.0 and §5 first if you read nothing else.** §3.0 says the SMPL licensing
> question — the thing this dossier was chartered to settle — has a different answer
> in 2026 than it had in 2024. §5 says the number that decides whether this product
> works at all is *not* MAE against a tape; it is scan-rescan TEM against the
> smallest change we want to report, and on a single capture we currently **lose**
> that comparison.

---

## 1. Scope

This dossier covers **whole-body geometry**: the parametric body-model family
(SMPL/SMPL-X/SMPL+H/STAR/SUPR/SKEL/GHUM and the new permissive entrants MHR, Anny,
SOMA), monocular and sparse-view **human mesh recovery** (HMR-family through
2026), the separate and much smaller **body-measurement / digital-anthropometry**
literature (SHAPY, BodyM/BMnet, the 3D-optical-scanner clinical literature), the
**commercial sizing/fit and body-scanning industry** (Fit3D, Styku, Size Stream,
Naked Labs, Bodygram, 3DLOOK), and the **measurement-standards and manual-tape
baseline** (ISO 20685, ISO 8559, ISAK TEM literature) that any of this has to beat.
The organising question throughout is **circumference change over weeks in one
person**, not absolute accuracy against a tape.

**Explicitly NOT covered here** (belongs to neighbouring dossiers, do not assume
this file answers it):

- Depth sensing, LiDAR, ARKit/ARCore depth, photogrammetry engines as such → `depth/`
- Person segmentation / matting / silhouette extraction as a primitive → `segmentation/`
- Cross-session registration machinery, ICP, canonicalisation, pose normalisation
  as a general capability → `registration/` (I state *requirements* on it here, in
  §5, because it turns out to be the dominant error term — but I did not survey the
  algorithms)
- Face, hair, hands, feet, skin lesions, posture → their own dossiers
- Capture UX, pose guidance, auto-shutter → `capture/`
- Trend estimation / change-point / uncertainty propagation statistics → `statistics/`
  (I give the specific power calculation this surface needs in §5, but the general
  machinery is not mine)
- **Body composition** (fat mass, FFM, DXA agreement) is touched only where the same
  paper reports circumference precision. Body composition is a different inference
  problem with a different error budget and deserves separate treatment.

I also did **not** obtain the ISO 20685-1 or ISO 8559 documents themselves. See §3.13
and §7 — this is a real gap and it is cheap to close with a purchase.

---

## 2. Candidate table

Only candidates that survived triage. The long tail is in §6.

### 2a. Parametric body models (the licensing gate)

| Name | Kind | Input | Output | Platform | License (code / weights-model) | Maintained | Verdict |
|---|---|---|---|---|---|---|---|
| **Anny** (NAVER) | oss-model | phenotype params (age/height/weight/gender) | posed metric mesh, differentiable | browser*/server-cpu/server-gpu | Apache-2.0 / **CC0-1.0** (MakeHuman MPFB2 assets) | v0.6 2026-08-06; pushed 2026-08-20 | **ADOPT** |
| **MHR** (Meta, Momentum Human Rig) | oss-model | 45 identity + 204 pose + 72 expr params | posed mesh, 7 LODs, NN pose correctives | server-cpu/gpu, TorchScript | Apache-2.0 / **Apache-2.0** | pushed 2026-08-23 | **ADOPT** |
| **SOMA / SOMA-X** (NVIDIA) | oss-repo + oss-model | any of MHR/Anny/SMPL/SOMA-shape | unified canonical topology + rig | server-gpu (NVIDIA Warp) | Apache-2.0 / Apache-2.0 (SOMA-shape) | pushed 2026-08-27 | **TRIAL** |
| **SMPL / SMPL-X / SMPL+H** | oss-model | β,θ (+ψ) | posed mesh | any | **non-commercial research only**, MPG-owned; commercial via Meshcapade | maintained; smplx pushed 2024-08-12 | **REJECT** (for shipping) |
| **STAR** | oss-model | β,θ | posed mesh | any | non-commercial research only (MPG) | pushed 2024-02-02 | **REJECT** |
| **SUPR** | oss-model | β,θ | posed mesh + part models | any | non-commercial research only (MPG) | pushed 2024-09-30 | **REJECT** |
| **SKEL / BSM** | oss-model | biomechanical θ (46 DoF) | skin + skeleton mesh, .osim | any | non-commercial research only (MPG) | pushed 2026-02-25 | **REJECT** (interesting, unusable) |
| **GHUM / GHUML** (Google) | oss-model | shape+pose codes | mesh (10,168 / 3,194 verts) | any | form-gated; terms **UNVERIFIED** | last research release 2020 | **HOLD** |
| **GarmentMeasurements** (Botsch) | oss-model | PCA identity | CAESAR-trained PCA body | server-cpu | **GPL-3.0** / derived from CAESAR (paid) | pushed 2025-10-08 | **HOLD** |

\* "browser" for Anny is `[inference]`: the model is a differentiable PyTorch LBS +
blendshape evaluation over a MakeHuman mesh. Nothing about it *requires* PyTorch; a
TS/WebGPU re-implementation of LBS + blendshapes is a well-understood port. I did not
find an existing JS port. See §7.

### 2b. Monocular / sparse-view mesh recovery

| Name | Kind | Input | Output | Platform | License (code / weights) | Maintained | Verdict |
|---|---|---|---|---|---|---|---|
| **GEM / GEM-X** (NVIDIA) | oss-model | monocular video (+SLAM camera) | SOMA 77-joint pose **+ 64-d identity shape + scale** | server-gpu | Apache-2.0 / **NVIDIA Open Model License (commercial OK)** | pushed 2026-04-27 | **TRIAL** |
| **SAM 3D Body (3DB)** (Meta) | oss-model | single image (promptable) | MHR mesh, body+hands+feet | server-gpu | **SAM License (commercial OK, AUP + trade controls)** / same | pushed 2026-02-19, 3.5k★ | **TRIAL** |
| **NLF** (Sárándi & Pons-Moll) | oss-model | single image | dense continuous point localisation → SMPL-family fit | server-gpu | MIT / **non-commercial research only** | pushed 2025-05-22 | **ASSESS** |
| **HMR2.0 / 4DHumans** | oss-model | single image / video | SMPL pose + β | server-gpu | MIT / requires SMPL (non-commercial) | pushed 2026-02-07 | **REJECT** (license) |
| **TokenHMR** | oss-model | single image | SMPL pose + β | server-gpu | **non-commercial (MPI+Meshcapade)** / same | pushed 2025-10-03 | **REJECT** |
| **Multi-HMR** (NAVER) | oss-model | single image | SMPL-X multi-person | server-gpu | **NAVER non-commercial** / same | pushed 2026-03-03 | **REJECT** |
| **Anny-Fit** (NAVER) | oss-model | single image + metric depth | Anny mesh, all-age, camera-space metric | server-gpu | **NAVER non-commercial** / same | pushed 2026-06-08 | **REJECT** (license) — but see §3.3 |
| **SMPLer-X** | oss-model | single image | SMPL-X | server-gpu | **S-Lab License (non-commercial)** / same | pushed 2026-02-12 | **REJECT** |
| **GVHMR** | oss-model | video | world-grounded SMPL motion | server-gpu | **ZJU non-commercial** / same | pushed 2026-05-21 | **REJECT** |
| **WHAM** | oss-model | video | SMPL motion in world | server-gpu | MIT / requires SMPL | pushed 2024-04-18 (stale, 82 open) | **REJECT** |
| **TRAM** | oss-model | video | SMPL + global trajectory | server-gpu | MIT / requires SMPL | pushed 2025-06-08 | **REJECT** |
| **OSX** | oss-model | single image | SMPL-X whole-body | server-gpu | MIT / requires SMPL-X | pushed 2024-08-26 | **REJECT** |
| **PyMAF-X** | oss-model | single image | SMPL-X | server-gpu | non-commercial / same | pushed 2024-09-29 | **REJECT** |

### 2c. Measurement-specific methods, datasets, standards

| Name | Kind | Input | Output | Platform | License | Maintained | Verdict |
|---|---|---|---|---|---|---|---|
| **BMnet + BodyM** (Amazon) | paper-only + dataset | 1–2 silhouettes + height/weight | **14 circumferences directly, in mm** | n/a (no weights released) | dataset **CC BY-NC 4.0** | dataset static since 2022 | **ASSESS** (method), **REJECT** (dataset for commercial training) |
| **SHAPY + HBW** | oss-repo + dataset | single image | SMPL-X β + metric measurements | server-gpu | **non-commercial (MPI)** | pushed 2024-02-17 | **REJECT** (license), **ASSESS** (as benchmark protocol) |
| **SMPL-Anthropometry** (Bojanić) | oss-repo | SMPL/SMPL-X mesh | landmark-based circumferences | server-cpu | MIT / needs SMPL | pushed 2025-04-11 | **ASSESS** (algorithm reference) |
| **ANSUR II** | dataset | — | 93 measures × 6,082 subjects | — | **US Gov, approved for public release** | static (2017 public) | **ADOPT** (as population prior) |
| **CAESAR** | dataset | — | 3D scans + measures | — | **commercial licence via SAE/Humanetics, paid** | static | **HOLD** |
| **3DBodyTex v2** | dataset | — | textured 3D body scans | — | research licence (Uni. Luxembourg) | static | **HOLD** |
| **ISO 20685-1 / ISO 8559** | standard | — | tolerance definitions | — | ISO paywall | 20685-1:2018 / EN 2019 | **ADOPT** (buy it) |

### 2d. Commercial systems (as competitors and as evidence sources)

| Name | Kind | Input | Output | Platform | License | Maintained | Verdict |
|---|---|---|---|---|---|---|---|
| **Fit3D ProScanner / mobile** | commercial-sdk | turntable rotation or phone | circumferences, body comp | kiosk + android | commercial | active | **HOLD** (evidence source) |
| **Styku S100** | commercial-sdk | turntable + single sensor | circumferences, volumes | kiosk | commercial | active | **HOLD** (evidence source) |
| **Size Stream MeThreeSixty** | commercial-api | phone, user rotates | circumferences, body comp | ios/android, **on-device claim** | commercial | active | **ASSESS** (closest architectural analogue) |
| **Bodygram** | commercial-api | 2 photos | 35 measurements | cloud SDK | commercial | active | **REJECT** (cloud egress) |
| **3DLOOK Mobile Tailor** | commercial-api | 2 photos | 80+ measurements | cloud | commercial | active | **REJECT** (cloud egress) |
| **Naked Labs** | commercial-sdk | home mirror + turntable | circumferences, body comp | hardware | commercial | site live | **REJECT** (hardware) |

---

## 3. Per-candidate detail

### 3.0 THE LICENSING ANSWER (read this before anything else)

This is the question the mandate flagged as *"the single most important licensing
question in the whole project."* Here is the settled answer as of 2026-08-28.

#### 3.0.1 The SMPL family is unusable in a shipped consumer product, and the prohibition is broader than most people realise

SMPL, SMPL-X, SMPL+H, STAR, SUPR and SKEL are all owned by
**Max-Planck-Gesellschaft zur Förderung der Wissenschaften e.V. (MPG)**, developed at
the Max Planck Institute for Intelligent Systems. The free licence is a
*"Software Copyright License for non-commercial scientific research purposes."*

The grant is *"a single-user, non-exclusive, non-transferable, free of charge right"*
to install and to use *"for the sole purpose of performing non-commercial scientific
research, non-commercial education, or non-commercial artistic projects."*
[primary, https://smpl.is.tue.mpg.de/modellicense.html, accessed 2026-08-28]

The prohibition clause, verbatim from the SMPL model licence:

> *"Any other use, in particular any use for commercial purposes, is prohibited. This
> includes, without limitation, incorporation in a commercial product, use in a
> commercial service, or production of other artefacts for commercial purposes."*

And — **this is the clause that catches people** — from the same licence:

> *"This license also prohibits the use of the Software to train
> methods/algorithms/neural networks/etc. for commercial use of any kind."*

[primary, https://smpl.is.tue.mpg.de/modellicense.html and identical text in
https://github.com/ahmedosman/STAR LICENSE, accessed 2026-08-28]

Consequences, stated plainly:

1. **You cannot ship SMPL.** Obvious.
2. **You cannot ship a network you trained using SMPL**, even if the network's own
   weights are yours and the SMPL model is not in the shipped artefact. The training
   clause is explicit and is not limited to redistribution of the model.
3. **Therefore essentially every HMR checkpoint published before ~2025 is
   contaminated**, because the SMPL-family model is in the loss and/or the supervision
   for all of them. An MIT `LICENSE` file at the repo root does not fix this. HMR2.0
   is the cleanest illustration: `shubham-goel/4D-Humans` is genuinely MIT
   [verified via GitHub API, 2026-08-28], and its README says
   *"you also need to download the SMPL model … register to get access."*
   The code is free; the thing that makes it work is not.
4. SMPL-X adds *"pornographic, military, or surveillance purposes"* to the prohibition
   list and adds a no-reverse-engineering covenant
   [primary, https://smpl-x.is.tue.mpg.de/modellicense.html].
5. There is a **No Distribution** clause: the model *"shall not be copied, shared,
   distributed, re-sold, offered for re-sale, transferred or sub-licensed in whole or
   in part except that you may make one copy for archive purposes only."* This means
   you cannot vendor SMPL into a repo, a Docker image, or an app bundle.

**Is a commercial licence offered? Yes. Is a price published? No.**
Meshcapade GmbH holds an exclusive sub-licensing right:
*"Meshcapade has an exclusive license to use and sub-license the use of the SMPL Model
to its customers"* and the model is *"available for licensing for many different
commercial and R&D purposes"*
[vendor, https://meshcapade.com/smpl/, accessed 2026-08-28].
**No pricing is published anywhere I could find.** Contacts:
`sales@meshcapade.com`, `smpl@max-planck-innovation.de`, `ps-licensing@tue.mpg.de`.
Meshcapade also sub-licenses SMPL-H, SMPL-X, STAR and SUPR
[vendor, https://github.com/Meshcapade/SMPL_blender_addon README].

Note also that MPG holds patents in this space — the licence says *"Any copyright or
**patent right** is owned by and proprietary material of the Max-Planck-Gesellschaft"*
(emphasis mine). A commercial licence is therefore not merely a copyright question and
"we reimplemented it from the paper" is **not** a safe workaround. `[inference]` on the
legal conclusion; the patent-ownership assertion is verbatim from the licence.

**Verdict: REJECT the entire SMPL family for the shipped product.** Use it, if at all,
only as an offline research yardstick, and even then the training clause means you
must not use SMPL-supervised experiments to produce anything that ships.

#### 3.0.2 GHUM is not obtainable in practice

GHUM/GHUML is Google Research's alternative (Xu et al., CVPR 2020; 10,168 and 3,194
vertices). The repository at `google-research/google-research/tree/master/ghum`
contains **no download link and no LICENSE file for the model**. Access is by
Google Form only, with a contact address `ghum-inquiry@google.com`
[primary, https://raw.githubusercontent.com/google-research/google-research/master/ghum/README.md,
accessed 2026-08-28].

A secondary source asserted GHUM is Apache-2.0 [anecdotal, web summary]. **I could not
verify this and I do not believe it applies to the model assets** — the enclosing
`google-research` monorepo is Apache-2.0, which is almost certainly what that summary
picked up, but the GHUM model files are not in the repo at all. The terms that actually
bind you are whatever is in the request form, which I could not read.

`GHUM licensing status: UNVERIFIED.` Given that (a) the model is not in the repo,
(b) the terms are unreadable without applying, (c) the research release dates from
2020 with no visible maintenance, and (d) we now have two genuinely permissive
alternatives — **HOLD**. Do not plan around it. If someone wants to burn a week
applying, the upside is a second permissive shape space; the downside is a week.

#### 3.0.3 The 2025–2026 development that changes the answer: three permissive body models now exist

This is the finding that most contradicts the prior state of the art, and it is recent
enough that it may postdate whatever the team already believes.

| | Anny | MHR | SOMA-shape |
|---|---|---|---|
| Owner | NAVER Corp. | Meta | NVIDIA |
| Code licence | Apache-2.0 | Apache-2.0 | Apache-2.0 |
| **Model/asset licence** | **CC0-1.0** (MakeHuman/MPFB2 assets) | **Apache-2.0** | Apache-2.0 |
| Built from | MakeHuman community artist assets + WHO population statistics — **no 3D scans** | Meta scan corpus (ATLAS lineage) | NVIDIA-owned data |
| Verified | LICENSE + README, 2026-08-28 | LICENSE + README §License, 2026-08-28 | LICENSE + README, 2026-08-28 |

Anny's licence breakdown is unusually clean and worth quoting because it is the crux:

> *"The code of Anny, Copyright (c) 2025 NAVER Corp., is licensed under the Apache
> License, Version 2.0."*
> *"**data/mpfb2**: Anny relies on MakeHuman assets adapted from MPFB2 that are licensed
> under the CC0 1.0 Universal License."*
> *"**smplx**: A 'smplx' topology can be downloaded for non-commercial use only…"*

[primary, https://github.com/naver/anny README §License, accessed 2026-08-28]

So: Anny's own body is CC0 (public domain) + Apache-2.0 code. The **only**
non-commercial component is the *optional* SMPL-X-topology retarget, which exists purely
for interop with the SMPL ecosystem and which we simply must not download. The README
even warns: *"Note that the free install may download non-commercial only assets when
needed."* → **Build rule: pin `pip install anny` (minimal) or `anny[examples]`, never
`anny[smpl]`, and add a CI check that `noncommercial.zip` never appears in the
dependency tree.**

MHR is even simpler: `## License — MHR is licensed under the Apache Software License
2.0, as found in the LICENSE file`, with no carve-out for assets, and the assets are
fetched by `mhr-download-assets` from Meta
[primary, https://github.com/facebookresearch/MHR README, accessed 2026-08-28].
MHR derives from ATLAS (arXiv:2508.15767) and provides 45 identity params, 204 pose
params, 72 expression params, 7 LODs and non-linear (NN) pose correctives.

NVIDIA's SOMA-X is the interop layer: *"a canonical body topology and rig that acts as a
universal pivot"* mapping MHR, Anny, SMPL-family, SOMA-shape and GarmentMeasurements
onto one representation, differentiable and GPU-accelerated via Warp
[primary, https://github.com/NVlabs/SOMA-X README, accessed 2026-08-28].

**This is the single most consequential finding in this dossier.** The received wisdom
that "you need a Meshcapade commercial licence to ship any body model" was true in 2024
and is false in 2026.

**Warning — the trap has moved, not disappeared.** The permissive licences cover the
*body models*. They do **not** automatically cover the *estimators* built on them.
Confirmed instances:

- `naver/anny` = Apache-2.0 + CC0. `naver/anny-fit` (the all-age HMR that fits Anny to
  images) = **NAVER Non-Commercial License**, explicitly covering *"models, model
  checkpoints, and data"* [verified LICENSE, 2026-08-28]. Same organisation, same model
  family, opposite answer.
- `NVlabs/GEM-X` repo badge says Apache-2.0 and the README says
  *"Apache 2.0 licensed — commercially usable, trained on NVIDIA-owned data only."*
  But the **weights** on Hugging Face are under the **NVIDIA Open Model License
  Agreement**, not Apache-2.0 [vendor/primary, https://huggingface.co/nvidia/GEM-X,
  accessed 2026-08-28]. Commercial use is still permitted, but it is a *different
  licence* and must be read before shipping, not assumed.

**Standing rule for this project: for every model, record code licence and weights
licence as two separate fields, and verify the weights licence at the download URL, not
at the repo root.**

---

### 3.1 Anny — NAVER, permissive scan-free parametric body model

- Canonical URL: https://github.com/naver/anny · paper https://arxiv.org/abs/2511.03589
  (v3) · docs https://naver.github.io/anny/ · demo https://anny-demo.europe.naverlabs.com/
- Version: **v0.6, released 2026-08-06**; repo pushed 2026-08-20; 561★; **2 open issues**
  (exceptionally healthy) [GitHub API, 2026-08-28]
- Licence: code **Apache-2.0**; assets **CC0-1.0**; optional SMPL-X topology
  non-commercial (do not fetch)
- Venue: ECCV 2026

**What it is.** A fully differentiable body model whose shape space is *interpretable
phenotype parameters* — gender, age, height, weight, proportions — rather than PCA
coefficients over a scan corpus. Built from MakeHuman community assets. Calibrated
against **WHO population statistics**, with Beta distributions matched to WHO Child
Growth Standards. Spans infants to elders.

**Accuracy claims:**

- Scan fitting on **3DBodyTex** (400 adult scans): Anny **2.5 mm** mean error vs
  SMPL-X **1.9 mm** [paper, arXiv:2511.03589v3]. Anny is *worse* on adults, by 0.6 mm.
- Children (3 commercial RenderPeople scans): Anny **2.0 mm** vs SMPL-X **3.2 mm**
  [paper] — but n=3, which is not evidence, it is an anecdote with a table around it.
- Shape-space coverage: registering uniform Anny samples to SMPL-X gives 3.2 mm mean
  error; the reverse gives 5.0 mm — the authors read this as *"Anny covers a broader
  shape diversity than SMPL-X+A"* [paper].
- HMR with an HMR2.0 backbone on 3DPW/EHF: Anny MPJPE 86.5 vs SMPL-X 86.0;
  PA-MPJPE 49.4 vs 52.0; **PVE 65.5 vs 76.4** [paper]. Using Anny as the output
  parameterisation costs nothing and helps vertex error.
- Demographic point that matters for us: SMPL-X's neutral shape has a **172 cm** mean
  height, against a global 19-year-old estimate of 158.6 cm (F) / 170.8 cm (M) [paper].
  A scan corpus collected on European and North American adults carries a shape prior
  that is simply wrong for much of the world, and a regressor that shrinks toward it
  will produce *systematically* biased absolute measurements. For a **longitudinal**
  product this is survivable (stable bias) but it makes the absolute number a lie.

**REPEATABILITY: no published data found.** The Anny paper reports fitting error and
HMR benchmarks. It contains **no** test-retest, TEM, ICC, CV or scan-rescan analysis.
This is not a criticism of the paper — it is a model paper, not a measurement paper —
but it means Anny's contribution to *our* error budget is **unmeasured**.

**Capture friction:** none of its own. Anny is a shape *representation*; friction is
determined entirely by whatever estimator drives it.

**Model size / latency / hardware:** not benchmarked in the paper.
`[inference]` — evaluating a linear-blend-skinned mesh with blendshapes over ~13–19k
vertices is a few hundred thousand FLOPs per frame; this is trivially real-time on CPU
and a plausible WebGPU/WASM target. First instantiation *"can take a few minutes"*
because it parses and caches MakeHuman assets [primary, README] — so a shipped client
must ship the **precomputed cache**, not the parser.

**Known failure modes (author-stated):** phenotypes *"encode by design stereotypes of
MakeHuman artists"* around gender/age/ethnicity; no clothing deformation modelling;
child validation rests on 3 scans; parameters *"do not faithfully encode
identity-related characteristics"* [paper §limitations].

**What it eliminates for us:** the entire licensing blocker on having a metric,
differentiable, commercially shippable body prior — a shape space we can optimise
against, regularise with, and re-pose to a canonical stance for cross-session
comparison. **What remains unsolved:** everything about actually estimating a person's
Anny parameters from phone images under a permissive licence (Anny-Fit is
non-commercial), plus all of the repeatability work.

---

### 3.2 MHR — Meta Momentum Human Rig

- Canonical URL: https://github.com/facebookresearch/MHR · paper arXiv:2511.15586 ·
  runtime https://github.com/facebookresearch/momentum (MIT, pushed 2026-08-26)
- Repo pushed **2026-08-23**; 822★; 13 open issues [GitHub API, 2026-08-28]
- Licence: **Apache-2.0, code and model, no asset carve-out** [verified README §License]

**What it is.** *"An anatomically-inspired parametric full-body digital human model
developed at Meta"* — parametric skeleton, skinned mesh at 7 LODs, body blendshapes +
pose correctives (neural, non-linear), facial blendshapes. 45 identity / 204 pose / 72
expression parameters. Descends from **ATLAS** (arXiv:2508.15767), which decouples
skeletal from shape parameters — a property that is *directly* relevant to us, because
it separates "the bone geometry that does not change month to month" from "the soft
tissue that does."

Ships a TorchScript path (`mhr-download-assets --member assets/mhr_model.pt`) needing
neither the codebase nor the full asset bundle — the cleanest deployment story of any
model in this dossier. Integrates with PyMomentum's fast CPU solver.

**Accuracy claims:** the arXiv abstract page exposes no anthropometric numbers; I did
not retrieve the full PDF. `MHR anthropometric accuracy: UNVERIFIED.`

**REPEATABILITY: no published data found.**

**What it eliminates:** same as Anny — a permissive metric body prior — plus an
anatomically decoupled skeleton, plus a production-grade fast solver, plus the fact
that it is the output representation of SAM 3D Body (§3.4), which means a permissive
model *and* a commercially-licensed estimator that speaks it.

**Choosing between Anny and MHR.** They are not redundant.
- Anny: interpretable, WHO-calibrated, all-age (infants → elders), CC0 assets, tiny,
  demographically explicit, **no scan-derived shape space to inherit bias from**.
- MHR: higher fidelity, decoupled skeleton/shape, LODs, neural correctives, has a
  strong commercially-licensed estimator today.
- SOMA-X converts between them, so this is not a one-way door.
`[inference]` My recommendation: **prototype against MHR** (because SAM 3D Body gives
you an estimator immediately) and **keep Anny as the interpretable reporting layer**
(because "your waist changed" is a statement about a phenotype, and Anny's parameters
are the ones a human can read).

---

### 3.3 Anny-Fit — the estimator we want and cannot have

- https://github.com/naver/anny-fit · arXiv:2605.04728 · created 2026-04-24, pushed
  2026-06-08, 57★
- **Licence: NAVER Non-Commercial License**, explicitly covering *"source code,
  executable code, models, model checkpoints, and data"*
  [verified LICENSE, 2026-08-28]

All-age HMR fitting Anny to single images, optimising **directly in the camera
coordinate system** using **metric depth maps**, which *"constrains the depth-scale
ambiguity characteristic of all-age scenes."* Reported gains over baselines: 2D
reprojection +13–16, relative depth ordering +6–7, 3D error −9 to −29, **shape
estimation +25 to +82** [paper abstract].

This is architecturally the closest published thing to what we need — metric camera-space
fitting of a permissive body model with explicit scale disambiguation — and it is
**licence-blocked**. **REJECT for shipping.**

Its *value to us* is as a blueprint: it establishes that metric depth + camera-space
optimisation is the mechanism that resolves scale for a permissive model. We can
reimplement that idea against Anny (Apache-2.0/CC0) with our own training data and our
own depth backbone. That is a build, not an adoption. Coordinate with `depth/` on the
metric-depth component.

---

### 3.4 SAM 3D Body (3DB) — Meta

- https://github.com/facebookresearch/sam-3d-body · arXiv:2602.15989 ·
  created 2025-07-29, pushed 2026-02-19, **3,465★, 72 open issues** [GitHub API]
- Licence: **SAM License** (dated 2025-11-19), covering *"trained model weights,
  inference-enabling code, training-enabling code"* [verified LICENSE, 2026-08-28]

**Licence read.** Grant is *"non-exclusive, worldwide, non-transferable and
royalty-free"* to *"use, reproduce, distribute, copy, create derivative works of, and
make modifications to."* It includes a patent grant with a retaliation clause. It has
**no non-commercial restriction and no MAU threshold** in the text I read.
Restrictions that do apply: compliance with Trade Controls / ITAR, no military or
weapons use, no reverse engineering, attribution in publications, and derivative works
must be distributed under the same agreement. Meta reserves the right to modify the
agreement unilaterally with immediate effect (§8). Governing law: California.
`[inference]` Commercially usable for our product; the unilateral-modification clause
is a real but ordinary risk that legal should note.

**Output:** promptable single-image full-body HMR — body, feet and hands — in the
**MHR** parameterisation.

**Accuracy — and the finding that matters most.** There is an independent critique
paper, *"Investigating Anthropometric Fidelity in SAM 3D Body"*
[arXiv:2601.06035, Dec 2025, independent of the SAM 3D Body authors]. Its conclusion:

> the model *"struggles to reconstruct detailed anthropometric deviations"* in
> geriatric muscle atrophy, scoliosis, and pregnancy, attributed to the
> *"perception–distortion trade-off"* where *"architectural reliance on the
> low-dimensional parametric MHR representation, combined with semantic-invariant
> conditioning (DINOv3) and annotation-based alignment, creates a pervasive
> **'regression to the mean'** effect."*

[paper/independent, arXiv:2601.06035v2, accessed 2026-08-28]

That is the mandate's hypothesis — *"most SOTA HMR is optimised for pose accuracy and is
nearly useless for body measurement"* — confirmed by name, in 2026, against the newest
model, with a mechanism attached. It is also *precisely* the failure mode that is fatal
for us: a model that regresses toward the population mean will **under-report change**,
because as a person's waist shrinks the estimator drags it back toward average. That is
not stable bias; it is **signal-dependent shrinkage**, which is worse than noise because
it biases the trend toward zero.

**REPEATABILITY: no published data found**, in either the SAM 3D Body paper or the
critique.

**Capture friction:** one image. Best in class.
**Hardware:** server-GPU class model; no published mobile/browser path.

**Verdict: TRIAL.** It is the best licensed single-image mesh estimator available. But
it must be treated as a **pose-and-rough-shape initialiser**, never as the measurement.
Any waist number read straight off a 3DB mesh will be shrunk toward the mean by an
unquantified amount.

---

### 3.5 GEM / GEM-X — NVIDIA

- https://github.com/NVlabs/GEM-X · arXiv:2505.01425 · created 2026-03-03, pushed
  2026-04-27, 427★, 16 open issues
- Licence: code **Apache-2.0**; **weights under NVIDIA Open Model License Agreement**
  (https://huggingface.co/nvidia/GEM-X) — commercial use permitted
- README: *"Apache 2.0 licensed — commercially usable, trained on NVIDIA-owned data only"*

Video-based, 77-joint whole-body (body + hands + face) using the SOMA body model, with
dynamic-camera handling and global trajectory recovery. Bundled 2D keypoint detector
for SOMA's 77-joint skeleton, so it is self-contained — no ViTPose/Detectron
dependency chain.

**Crucially it does output shape, not just pose:** per the model card, outputs are
per-frame axis-angle rotations `(T, 77, 3)`, **`(T, 64)` SOMA identity shape vector**,
and scale parameters [vendor/primary, HF model card, accessed 2026-08-28]. That makes
it one of only two commercially-licensed estimators in this dossier that emit a metric
identity shape.

**Stated limitations** (model card): requires accurate camera trajectory (SLAM), one
person per inference call, synthetic training data creates a real-world gap, no facial
expression, and — relevant to us — **"produces point estimates without confidence
scores."**

**REPEATABILITY: no published data found.**

**Capture friction: high.** Video plus a SLAM-quality camera trajectory is a much
heavier ask than one photo. For a daily-use consumer product this is close to
disqualifying on its own; it may earn its place for a monthly "full scan."

**Verdict: TRIAL**, second priority behind SAM 3D Body on friction grounds.

---

### 3.6 NLF — Neural Localizer Fields

- https://github.com/isarandi/nlf · arXiv:2407.07532 · NeurIPS 2024 · pushed
  2025-05-22, 455★, 24 open issues
- **Code MIT. Weights: non-commercial.** README, verbatim: *"Models for PyTorch and
  TensorFlow are available for **noncommercial research use** under Releases."*
  [verified README, 2026-08-28]

Technically the most interesting item in §2b: rather than regressing a fixed skeleton
or a fixed mesh, it learns a *continuous* field over body points, so any point on the
body can be localised and SMPL-family parameters are recovered by a post-hoc fit.
Evaluated on 3DPW, EMDB, EHF, SSP-3D, AGORA.

The continuous-point-field formulation is exactly the right primitive for our problem —
"track *this specific* anatomical point over time" is what the whole product is — and it
is the one idea in the HMR literature I would most want to steal.

**Licence-blocked** on weights, and the SMPL-family fitting step reintroduces the §3.0.1
problem anyway.

**ASSESS** — as an idea to reimplement, not a component to adopt.

---

### 3.7 SHAPY — the measurement-accuracy reference point

- https://github.com/muelea/shapy · arXiv:2206.07036 · CVPR 2022 · pushed 2024-02-17,
  385★, **41 open issues**, no maintenance in 2.5 years
- Licence: **MPI non-commercial**; *"For commercial licensing … contact
  ps-licensing@tue.mpg.de"* [verified repo, 2026-08-28] → **REJECT for shipping**

Its value is as the **best-documented accuracy benchmark for image-based measurement**,
and as the origin of the **HBW (Human Bodies in the Wild)** dataset (photos with
ground-truth 3D body scans).

Measurement error, HBW test set, **mm** [paper, arXiv:2206.07036]:

| Method | Height | Chest | Waist | Hips | P2P20K |
|---|---|---|---|---|---|
| **SHAPY** | 51 | 65 | **69** | 57 | 21 |
| TUCH | 58 | 89 | 75 | 57 | 26 |
| SPIN | 59 | 92 | 78 | 101 | 29 |
| ExPose | 85 | 99 | 92 | 94 | 35 |
| Sengupta et al. | 82 | 133 | 107 | 63 | 32 |
| STRAPS | 135 | 167 | 145 | 102 | 47 |
| SMPLR | 182 | 267 | 309 | 305 | 69 |

Model-agency test set: SHAPY waist 98 mm; SPIN 129; ExPose 136; Sengupta 263; STRAPS 326.

**Read the waist column.** The 2022 state of the art for image-based waist measurement
was **69 mm** absolute error, and the pose-focused HMR methods sit at 78–309 mm. We want
to detect **10 mm** of change. Even taking SHAPY's number at face value, absolute error
is 7× the effect size. That is *survivable* if the error is a stable offset, and
*fatal* if it moves — and nothing in the paper tells us which.

**REPEATABILITY: no published data found.** I checked the tables and the text: the paper
contains no test-retest, TEM, ICC or repeat-capture analysis of any kind. This absence,
in the single best-known paper on body measurement from images, is itself one of the
most important findings in this dossier.

---

### 3.8 BMnet + BodyM (Amazon) — the strongest direct-measurement result

- arXiv:2210.05667, WACV 2023 · dataset https://registry.opendata.aws/bodym/
- Dataset licence: **CC BY-NC 4.0** → cannot train a shipped model on it
- **No weights released.** Method only.

BodyM: **8,978 frontal+lateral silhouettes, 2,505 real subjects**, 14 tape measurements
+ height + weight. Ethnicity 40% White / 30% Asian / 14% Black / 15% Other, 15%
Hispanic; BMI concentrated 18.5–30 [paper §4].

The architectural choice that matters: BMnet **regresses the 14 measurements directly
from silhouettes**, rather than reconstructing a mesh and measuring it. And it
**resolves scale using height and weight as inputs** rather than assuming a fixed
camera distance — the paper explicitly notes fixed distance is *"hard to enforce in
practice."*

Results on BodyM Test-A, **mm MAE** [paper, Tables 2 & 7]:

| Configuration | Chest | Hip | Waist | Overall TP90 |
|---|---|---|---|---|
| Single-view, no metadata | 33.95 | 31.03 | 31.93 | 41.91 |
| Multi-view | 28.66 | 28.29 | 27.32 | 39.02 |
| Multi-view + height | 19.38 | 15.97 | 18.71 | 20.21 |
| Multi-view + weight | 15.22 | 10.54 | 13.69 | 18.55 |
| **Multi-view + height + weight** | 15.92 | **9.74** | 15.44 | **18.42** |

And the comparison against mesh-recovery methods on the same test set [Table 7]:

| Method | Chest MAE | Hip MAE | Waist MAE |
|---|---|---|---|
| SPIN | 74.45 | 65.41 | **77.39** |
| STRAPS | 82.30 | 63.96 | **108.00** |
| Sengupta et al. | 53.07 | 47.43 | **53.20** |
| **BMnet (single-view, no metadata)** | 33.95 | 31.03 | **31.93** |

**This table is the empirical proof of the mandate's suspicion.** Measuring a waist by
reconstructing a SMPL mesh with a pose-trained HMR network and then measuring the mesh
gives **77–108 mm** error. Regressing the measurement directly gives **32 mm**, and
**15 mm** with a second view plus height and weight. A 2–5× accuracy gap, purely from
choosing the right output representation.

Three design lessons transfer directly and are licence-free (they are ideas, not code):
1. **Regress the measurement, not the mesh.** The mesh is a lossy intermediate.
2. **Adding weight helps more than adding height** (13.69 vs 18.71 mm waist). Weight is
   also the input a user is most likely to already have, from a scale, daily.
3. **A second view roughly halves the error** at modest friction cost.

The paper also notes what breaks: adversarially-discovered failure bodies are
**high-BMI** — mean measurement error 34.8 mm for random bodies vs **92.2 mm** for
adversarial ones, with mean BMI 28.1 vs 35.8 [paper §5.1]. Error grows sharply with BMI
and BodyM under-represents BMI > 30.

**REPEATABILITY: no published data found.** BodyM has one capture session per subject;
scan-rescan is structurally impossible from this dataset.

**Verdict: ASSESS the method, REJECT the dataset** (NC licence). If we build a direct
measurement regressor we need our own data or a permissive source.

---

### 3.9 The clinical 3D-optical-scanner literature — where the repeatability numbers actually live

This is the community the mandate correctly identified as separate, and it is the
**only** one that systematically reports the number we care about. Everything in this
subsection is `[independent]` — academic labs, mostly Texas Tech (Tinsley), Pennington
Biomedical (Heymsfield), and Hawaii (Shepherd), evaluating vendor devices they do not
own. Conflict-of-interest statements are noted where they exist.

#### 3.9.1 The headline number: Tinsley et al. 2024

**"Mobile phone applications for 3-dimensional scanning and digital anthropometry: a
precision comparison with traditional scanners"**, *Eur J Clin Nutr* 78(6):509–514,
PMID 38454153, doi:10.1038/s41430-024-01424-w.

n=46 adults (23.3 ± 5.3 y, BMI 24.4 ± 4.1), **duplicate** assessment on four systems.
**Averaged across circumferences:**

| System | Absolute TEM | Relative TEM | ICC |
|---|---|---|---|
| (1) Phone app, **two 2D images** | **0.9 cm** | 1.5% | 0.975 |
| (2) Phone app, **serial images, full rotation** | **0.5 cm** | 0.9% | 0.986 |
| (3) Turntable + ToF IR scanner | 0.8 cm | 1.5% | 0.974 |
| (4) Booth, structured light, 20 IR depth sensors | 0.6 cm | 1.1% | 0.985 |

Total body volume: (1) 2.2 L / 3.0% / 0.978; (2) 0.8 L / 1.1% / 0.997;
(3) 0.7 L / 0.9% / 0.998; (4) 0.8 L / 1.1% / 0.996. **Segmental volumes are worse.**

Authors' conclusion: the rotating-phone app *"exhibited similar reliability to larger,
less portable, more expensive 3D scanners,"* while the two-image app showed
*"larger errors."*

**This is the most decision-relevant table in the dossier.** See §5 for what it means.

#### 3.9.2 Corroborating precision numbers

- **Bennett et al. 2022**, *Clin Nutr* 41(1):211–218, PMID 34915272. n=188, Styku S100,
  duplicate scans, Shape Up! Adults. **Waist and hip circumference test-retest precision
  RMSE all < 0.60 cm.** Whole-body volume 1.1 L; arm 0.11 L; leg 0.21 L. No differences
  by BMI, sex or ethnicity. Authors declare no conflict.
- **Graybeal, Brandner & Tinsley 2023**, *Br J Nutr* 130(6):1077–1087, PMID 36632007.
  n=115, two phone apps (**MeThreeSixty** = Size Stream, **myBVI**) across multiple
  phone models vs tape. **ICC ≥ 0.93; RMS-%CV 0.5–2.5%; precision error for WC and HC
  0.5–1.9 cm.** WC, HC and waist:height were statistically equivalent to tape within
  5% equivalence regions; but paired t-tests were significant for all variables —
  **slight WC underestimation, slight HC overestimation**, which compounds into
  non-equivalence for the *ratio*.
- **Tinsley et al. 2024** (Front Med 11:1485450, PMID 39434777), non-rigid avatar
  reconstruction from a phone, n=131: TEM 0.5–0.7%, ICC 0.996–0.997 for body-fat
  estimates. COI: the lab has received equipment from Size Stream, Naked Labs, Prism
  Labs, MuscleSound, RJL, InBody — disclosed.
- **Tinsley et al. 2020**, *Clin Nutr* 39(10):3160–3167, PMID 32113641. Head-to-head of
  **Fit3D, Naked Labs, Size Stream, Styku** on n=171 (duplicate scans in 139) against a
  4-compartment model. RMS-%CV **2.3–4.3% for body-fat %**, 2.5–4.3% for fat mass,
  0.7–1.4% for FFM; ICC 0.975–0.999. All but Styku equivalent to 4C at 5% regions.
  **"Proportional bias of varying magnitudes was present for all scanners."**

#### 3.9.3 Longitudinal sensitivity — the one study that directly tests our thesis

**Wong et al. 2023**, *"Monitoring body composition change for intervention studies with
advancing 3D optical imaging technology in comparison to DXA"*, *Am J Clin Nutr*
117(4):802–813, PMID 36796647.

133 participants across 6 intervention studies, DXA + Fit3D ProScanner at baseline and
follow-up, mean follow-up **13 ± 5 weeks (range 3–23)**. Meshes digitally registered and
**re-posed using Meshcapade** to standardise vertices and pose, then projected to
principal components.

Agreement with DXA **for change**: total FM R²=0.86 (F) / 0.75 (M), RMSE 1.98 / 2.31 kg;
total FFM R²=0.73 / 0.75, RMSE 1.58 / 1.77 kg; appendicular lean mass R²=0.70 / 0.52,
RMSE 0.37 / 0.52 kg. Conclusion: *"3DO was highly sensitive in detecting body shape
changes over time … sensitive enough to detect even small changes."*

Two things to take from this and one caution:
1. **A 3D-optical pipeline can track within-person change over 3–23 weeks against a
   clinical reference.** The thesis is not fantasy.
2. **The step that made it work was re-posing to a canonical pose before comparison.**
   Registration is not a nicety; it is the load-bearing element.
3. Caution: this is body *composition*, not circumference, and it used a kiosk scanner,
   not a phone. Do not quote it as evidence about waist circumference from a phone.

#### 3.9.4 Bias is large but stable — which is the good case

- **Jaeschke, Steinbrecher & Pischon 2015**, *PLoS One* 10(3):e0119430, PMID 25749283.
  n=60, VITUS smartXXL, two repeated automated measures vs WHO-protocol manual.
  Automated read **higher** than manual: WC men **+1.5 cm** (r=0.97), WC women
  **+4.7 cm** (r=0.96), HC men +2.3, HC women +3.0 (r=0.97–0.98).
  **"Reliability was high for all AM (nearly all ICC > 0.98)."**

  A +4.7 cm offset with ICC > 0.98 is **exactly the regime the mandate says is
  acceptable**: hopeless as an absolute number, excellent as a longitudinal one.

- **Ashby et al. 2023**, *Eur J Clin Nutr* 77(9):872–880, PMID 37165098 (US Army /
  West Point, US Government work). Same individuals scanned on **Styku, Human Solutions
  and Fit3D**. R² ranged 0.63 (Styku–HumanSolutions mid-thigh) to 0.97 (neck). Chest
  circumference bias: **Fit3D +2.30 cm, 95% CI [−3.83, 8.43]**; **Styku −5.60 cm,
  95% CI [−10.98, −0.22]**.

  **A 12 cm-wide limits-of-agreement band between two commercial scanners on the same
  chest.** → **Hard product rule: never mix devices, and never mix algorithm versions,
  within a single time series. Pin the pipeline version to the series and treat any
  change as a series break requiring re-baselining.** This single result should be
  written into the data model, not just the docs.

---

### 3.10 The manual tape baseline — what we actually have to beat

The mandate asks for the classical TEM literature as the floor. It turns out the floor
is much lower than folklore suggests **for elite operators** and much higher **for
everyone else** — a spread of more than an order of magnitude.

| Source | Condition | Error |
|---|---|---|
| Lennie et al. 2013, *J Sports Sci* 31(12), PMID 23656270 | Single **ISAK-trained** technician, duplicate waist girth, one session | **0.2% TEM** (≈1.7 mm at 85 cm) |
| Wang et al. 2003, *AJCN* 77(2):379–84, PMID 12540397 | One experienced observer, 3 repeats, 4 waist sites | **ICC > 0.99** at all sites |
| Barrios et al. 2016, *BMC Med Res Methodol* 16:49, PMID 27145829 | **Untrained self-measurement** after a video, homemade paper tape, n=41 | TEM **0.08–0.76 in = 2–19 mm**; ICC ≥ 0.90; self-vs-technician ICC 0.97 (waist), 0.96 (hip), 0.84 (neck) |
| Medina-Inojosa et al. 2016, *Obes Open Access* 2(3), PMID 28042607 | Mayo Clinic, n=83, real clinical conditions | **Inter-observer WC 3.9 ± 2.4 cm**; intra-observer WC 3.1 ± 1.9 cm; HC 2.7 ± 2.4 / 1.8 ± 2.2 cm. Same study's **3D scanner: WC 1.3 ± 0.9 cm** |

Two structural findings about *why* tape varies, which apply equally to any automated
method and are the real lesson here:

- **Wang 2003 / Mason & Katzmarzyk 2009** (*Obesity* 17(9):1789–95, PMID 19343017):
  waist circumference differs **systematically by anatomical site** (iliac crest vs
  mid-point vs umbilicus vs minimal waist), and in women all four sites differ
  significantly from each other. Apparent abdominal-obesity prevalence shifted from
  **23%→34% in men and 31%→55% in women** purely by changing the site.
- **Daniell, Olds & Tomkinson 2010** (*J Sports Sci* 28(7):751–7, PMID 20419554): using
  3D scans to extract girths **5, 10, 15, 20 mm** proximal and distal to the ISAK
  criterion site, site-location error *"can have a significant impact on various girth
  measurements,"* varying by measurement, sex and BMI, with the warning to take
  *"special care … especially waist girths on lean females."* They applied a TEM ≤ 1.0%
  practical-significance threshold.
- **Lennie 2013**: *arm position alone* significantly changes waist girth (p<0.001),
  with a position × sex interaction and larger effects at higher BMI.

**Synthesis:** the dominant error term in circumference measurement — manual *or*
automated — is **where you put the measuring plane**, not how well you measure once it
is placed. A 10 mm shift in the waist plane is comparable to the entire monthly change
we want to detect. See §5.

---

### 3.11 ISO 20685 and ISO 8559 — and the most useful protocol result I found

I **could not obtain either standard.** iso.org, the ISO OBP, ANSI Webstore and iTeh all
serve Cloudflare JS challenges to non-browser clients (HTTP 403 / interstitial), and I
did not have a purchase route. `Exact ISO 20685-1 tolerance table: UNVERIFIED.`

What I *did* recover, from a third party applying the standard
[independent-secondary, *Int J Environ Res Public Health* 2023, PMC9961732, accessed
2026-08-28]:

> *"In accordance with the requirements of PN-EN ISO 20685-1:2019, the difference
> between manual and digital measurements was calculated and compared with the maximum
> permissible mean difference. The obtained mean difference was **2 mm (vs a threshold
> of ≤4 mm)** [body height], while the difference for mean head circumference was
> **7 mm (vs a threshold of ≤9 mm)**."*

So ISO 20685-1 sets **maximum permissible mean difference** between scan-derived and
manual measurements, on the order of **≤4 mm for linear dimensions and ≤9 mm for
circumferences** (the source cites "Table 4.10" of the standard for the full list).
Treat these two values as indicative, not as the complete table.

**The result that should shape our capture protocol.** Parker, Gill, Harwood, Hayes &
Ahmed 2022, *"A method for increasing 3D body scanning's precision: Gryphon and
consecutive scanning"*, *Ergonomics* 65(1):39–59, PMID 34006206. n=97 participants,
**121 industry-standard measurements**:

> *"Under current industry practice, only one measurement meets ISO 20685. However,
> under Gryphon and consecutive scanning, **97.5% of measurements meet ISO 20685**."*
>
> Practitioner summary: *"we prove **0%** of 3D Body Scanning's measurements meet
> ISO 20685's tolerances … consecutive scanning is necessary."*

**Gryphon** is deliberately unglamorous: take **five** scans, **discard the two most
extreme** measurements, average the rest — a trimmed mean over consecutive captures.
They also showed *"the body's in-scan movement does not affect reliability"*, i.e. the
variance is not dominated by sway.

**This is the highest-leverage, lowest-cost finding in the entire dossier.** A commercial
3D body scanner, single-scan, meets *one out of 121* tolerances. The same hardware with
5 consecutive scans and a trimmed mean meets *118 of 121*. The fix is not a better
sensor or a better network — it is **repeat-and-aggregate in the capture protocol**.

Corroborating the same mechanism from the other direction: **Meißner et al. 2023**,
*J Imaging* 9(12):255, PMC10744202. Simulating ±1 cm translational and tilt
misalignment of a rigid body scan found **linear** relationships between translational
error and circumference change (**R² = 0.90–0.97**) and between tilt error and mean
outline change (R² = 0.55–0.78). Systematic correction of the derived error patterns
**reduced error by 67% and 84%**. Alignment error maps almost perfectly linearly into
circumference error — so alignment is both the problem and, once modelled, the fix.

Also relevant: **Bragança et al. 2017** (*Work* 57(1):9–21, PMID 28506007) measured a
Kinect system against ISO 20685 limits and found *"few body measurements … close to
this restricted allowable error"*, with results *"better when the mannequin was
measured"* — attributing the gap to **involuntary body sway during a long acquisition**.
Short acquisitions beat long ones for reasons unrelated to sensor quality.

---

### 3.12 Smartphone photogrammetry, longitudinally, in a real clinical cohort

**arXiv:2608.12827** (2026-08-13), *"Validation of Smartphone-Based Photogrammetric 3D
Body Scanning for Automated Anthropometric Measurements Compared with a Commercial
Depth-Sensor-Based Body Scanner."*

**PolyCam** (off-the-shelf photogrammetry app) vs **Fit3D ProScanner**, **144 pregnant
participants scanned longitudinally through pregnancy** [paper]. Results: average biases
**below 16 mm** across landmarks; ICC > 0.8 between systems; Pearson r > 0.9. Mannequin
testing: mean biases **below 3.5 mm**, not significantly different from tape.
Repeated PolyCam scans on a rigid mannequin were used to assess consistency.

This is the closest published analogue to our product — commodity phone, no special
hardware, repeated captures on the same person over months, in a population whose body
*is genuinely changing*. The mannequin-vs-human gap (3.5 mm vs 16 mm) again localises
the error to **the human**, not the pipeline: posture, breathing, soft-tissue state.

Capture protocol (image count, duration) is not stated in the abstract and I did not
retrieve the full text. `Capture friction for this pipeline: UNVERIFIED` — though
photogrammetric reconstruction generally implies a walk-around, which is high friction.

---

### 3.13 Commercial systems — claims, and how much to believe

| Vendor | Claim | Tag | Protocol stated? |
|---|---|---|---|
| **Fit3D** | *"Clinical-grade accuracy (<0.4% on body measurements)"* | **[vendor]**, https://fit3d.com/, accessed 2026-08-28 | **No.** No definition of whether this is accuracy or precision, against what reference, on which measurements, n=? |
| **3DLOOK** | *"over 80 body measurements"*, accuracy *"higher and more consistent than manual measurements from expert tailors"*; 2 photos (front+side), <60 s, gyroscope angle control, **tight-fitting clothing required** | **[vendor]**, https://3dlook.ai/mobile-tailor/ | Protocol yes, **numbers no**. No third-party validation cited. |
| **Styku** | *"validated accuracy"*; site links to independent studies including the MPEES 2020 reliability paper | **[vendor]** framing over **[independent]** papers | Cites real literature — better practice than most |
| **Size Stream (MeThreeSixty)** | *"No Photos Uploaded to the Cloud"* | **[vendor]**, https://www.sizestream.com/ | Architecturally the **closest analogue to our privacy posture** — a shipped on-device consumer body scanner |
| **Bodygram** | *"35 body measurements"*, body composition, posture. Business metrics only (*"1.35× conversions"*, *"6× decrease in returns"*) | **[vendor]** | **No accuracy figures at all** on the public site or docs |
| **Naked Labs** | site live 2026-08-28 | — | Hardware mirror + turntable |

**Independent validation of the vendors exists and it is good work** — §3.9 *is* that
validation. Styku (Bennett 2022: WC/HC precision < 0.60 cm), and the four-way head-to-head
in Tinsley 2020, are independent-lab evaluations of shipped commercial devices.

**Independent validation of the two-photo cloud apps (Bodygram, 3DLOOK) — I found none.**
The nearest is Graybeal 2023 on MeThreeSixty and myBVI (WC/HC precision error 0.5–1.9 cm).
Note the asymmetry: Fit3D claims **<0.4%** while the independent literature puts the best
*phone* systems at **0.9–1.5% relative TEM** — a 2–4× gap between vendor claim and
independent measurement. Do not plan against vendor numbers.

**Bodygram and 3DLOOK are architecturally disqualified regardless of accuracy.** Both are
cloud SDKs: user body imagery leaves the device. Against a hard no-egress guard and an
encrypted-at-rest, on-device commitment, adopting either means abandoning the product's
central claim. Cost, stated explicitly as the mandate requires: **you would be shipping
user body/face imagery to a vendor cloud, which contradicts the privacy commitment, and
no accuracy number available justifies it** — particularly since neither vendor
publishes an accuracy number at all.

Size Stream's on-device claim is the exception worth a closer look; it demonstrates the
architecture is commercially viable.

---

### 3.14 Datasets

| Dataset | Contents | Licence | Usable by us? |
|---|---|---|---|
| **ANSUR II** | 6,082 subjects (4,082 M / 1,986 F), **93 measures each**; released internally 2012, **publicly 2017**; downloadable as CSV from tools.openlab.psu.edu [primary, https://www.openlab.psu.edu/ansur2/] | US Government, approved for public release | **YES.** Best available free population prior for plausibility bounds, priors, and covariance between measurements. Caveat: US Army personnel + reservists, **not representative of a civilian population** (the source says so explicitly). No TEM for the survey itself is published on that page. |
| **BodyM** | 8,978 silhouettes, 2,505 subjects, 14 measures + H/W | **CC BY-NC 4.0** | **No** for training a shipped model. Yes for offline benchmarking. |
| **CAESAR** | 3D scans + measures, the canonical anthropometric scan corpus | Commercial licence, SAE/Humanetics, **paid** | Not obtained. Cost UNVERIFIED. It underpins GarmentMeasurements and much of the shape-model literature. |
| **3DBodyTex v2** | textured body scans; the benchmark Anny and SMPL-X are fitted to | Research licence, Univ. Luxembourg | Research only |
| **HBW** | photos + GT body scans (from SHAPY) | MPI non-commercial | Research only |
| **AGORA, BEDLAM, 3DPW, SSP-3D, BUFF** | HMR benchmarks | Mixed, mostly non-commercial | Benchmarking only. **None of them measure repeatability** — they are single-capture accuracy benchmarks by construction. |

**Structural gap:** there is **no public dataset of repeated captures of the same
unchanged person.** Every dataset in this table is single-session. This means the
number our product lives or dies by cannot be computed from any public dataset — it can
only be measured by us, on our own pipeline. See §7.

---

## 4. Compositions

**BEST MONOLITHIC** — *SAM 3D Body (MHR output) + landmark-plane circumference
extraction.* One image in, permissively-licensed metric mesh out, measure the mesh.
Everything in one licensed component. Caveat that makes it a starting point rather than
an answer: the independent critique (arXiv:2601.06035) documents regression-to-the-mean
in exactly the shape dimensions we are trying to track.

**BEST COMPOSED** — and my actual recommendation:
`Anny or MHR (permissive metric prior)` +
`SAM 3D Body for pose/coarse-shape initialisation` +
`silhouette-based direct measurement regression in the BMnet style, conditioned on
user-supplied height and weight` +
`Gryphon-style N=5 consecutive-capture trimmed mean` +
`canonical re-posing before any cross-session comparison`.
Each piece is independently justified above: the prior fixes licensing, the initialiser
fixes pose, the direct regression fixes the 2–5× mesh-measurement penalty (§3.8), the
repeat-capture protocol fixes 118/121 ISO tolerances (§3.11), and re-posing is the step
that made Wong 2023's longitudinal tracking work (§3.9.3).

**BEST COMMERCIAL MVP** — *Size Stream MeThreeSixty–style on-device architecture.* It is
the only commercial vendor whose architecture is compatible with our privacy posture,
and it has independent precision numbers (WC/HC 0.5–1.9 cm precision error, ICC ≥ 0.93,
Graybeal 2023). Bodygram and 3DLOOK are faster to integrate and are disqualified by
egress.

**BEST OPEN SELF-HOSTED** — *MHR + SAM 3D Body*, or *SOMA-X + GEM-X* if you need video
and global motion. Both stacks are commercially licensed end-to-end, weights included.
This composition did not exist 18 months ago.

**BEST MOBILE / ON-DEVICE** — **Nothing off the shelf.** This slot is genuinely empty and
I will not fill it with a guess. Every estimator in §2b is a server-GPU model. The
*body model* half is portable (Anny is small, differentiable, CC0; MHR ships TorchScript
with 7 LODs and a fast CPU solver), but the *estimator* half has no published mobile or
browser path. The realistic on-device MVP is closer to what the repo already does —
silhouette + a small direct regressor + a strong shape prior — than to porting an HMR
transformer. `[inference]`

---

## 5. Longitudinal verdict

### 5.1 The comparison the mandate asked for, done explicitly

Effect size we want to detect: **1 cm waist change over a month.**

For a pre/post comparison, the 95% smallest detectable change from a technical error of
measurement is `SDC₉₅ = 1.96 × √2 × TEM ≈ 2.77 × TEM`.

| System | TEM (measured) | **SDC₉₅, single capture each visit** | Detects 1 cm? |
|---|---|---|---|
| Phone app, full rotation (Tinsley 2024) | 0.5 cm | **1.39 cm** | **NO** |
| Booth, 20 structured-light sensors | 0.6 cm | **1.66 cm** | **NO** |
| Styku S100, WC/HC (Bennett 2022) | < 0.60 cm | **< 1.66 cm** | **NO** |
| Turntable ToF scanner | 0.8 cm | **2.22 cm** | **NO** |
| Phone app, **two 2D images** | 0.9 cm | **2.49 cm** | **NO** |
| Phone apps, WC/HC worst case (Graybeal 2023) | 1.9 cm | **5.26 cm** | **NO** |
| ISAK expert, same session | 0.17 cm | 0.47 cm | yes |
| Real-world clinical inter-observer tape | ~3 cm | ~8 cm | **NO, badly** |

**Every automated system in the published literature — including a 20-sensor
structured-light booth — has a single-capture rescan noise that exceeds the monthly
signal we want to report.** This is the mandate's decisive question and the honest
answer is: on a single capture, **the noise wins**.

It is worth saying clearly that this is not a phone problem. The phone rotation app
(0.5 cm) is *better* than the turntable scanner (0.8 cm) and comparable to the booth
(0.6 cm). Buying better hardware does not fix this.

### 5.2 Why the product is nonetheless viable

Two multipliers, both empirically grounded, both cheap.

**(a) Repeat and aggregate within a session.** TEM of a mean of *n* independent captures
falls as `TEM/√n`. Gryphon (§3.11) is the empirical demonstration: 5 consecutive scans
with the two extremes trimmed took a commercial scanner from **1/121** to **118/121**
ISO 20685 tolerances.

| n captures per session | Effective TEM (from 0.5 cm) | SDC₉₅ | Detects 1 cm? |
|---|---|---|---|
| 1 | 0.50 cm | 1.39 cm | no |
| 3 | 0.29 cm | 0.80 cm | **yes** |
| **5 (Gryphon)** | **0.22 cm** | **0.62 cm** | **yes, comfortably** |

Five captures of a stationary subject is seconds of user effort. This is by far the best
information-gained-per-friction trade available on this surface.

**(b) Fit a trend, don't difference two points.** For *K* equally spaced sessions with
per-session sd σ, the standard error of the total change over the window is
`σ·(K-1)/√Σ(t-t̄)²`. For K=8 weekly sessions, Σ(t−t̄)² = 42, so
SE(8-week change) ≈ 1.08σ.

- σ = 0.50 cm (one capture/session): SE ≈ 0.54 cm, 95% CI half-width **±1.06 cm** —
  a true 1 cm change is right at the edge of detection.
- σ = 0.22 cm (five captures/session): SE ≈ 0.24 cm, 95% CI half-width **±0.47 cm** —
  a true 1 cm change is detected with room to spare.

`[inference]` — the arithmetic is standard; the σ values are the measured TEMs from
Tinsley 2024. The assumption that replicate captures are independent is optimistic:
they share the person's posture, hydration and breathing state within a session, so real
√n scaling will be worse than ideal. **Measure it, don't assume it.**

**Product consequences, stated as requirements:**
1. **Never report a change from two single captures.** Capture n≥3, prefer 5, trimmed.
2. **Report a fitted trend with a confidence interval, and refuse to report when the CI
   spans zero.** The honest UI is "we can't tell yet, keep measuring", not a number.
3. **Show the CI.** A product that reports "waist −1.2 cm" from noise of ±1.4 cm is
   lying to the user in a way that will eventually be noticed.

### 5.3 Dominant error terms, ranked

Ranked by evidence strength, worst first:

1. **Measurement-site localisation.** The strongest and most consistent finding across
   the entire literature. Daniell 2010: 5–20 mm site displacement significantly changes
   girth, varying by sex and BMI, worst for lean female waists. Mason & Katzmarzyk 2009:
   the four standard waist sites give systematically different values, shifting apparent
   obesity prevalence by 11–24 percentage points. Meißner 2023: ±1 cm translational
   misalignment maps into circumference change with **R² = 0.90–0.97** — near-perfectly
   linear.

   **This is a `registration/` problem, not a `body/` problem, and it is the single
   largest lever on our error budget.** If the measuring plane lands within ±2 mm of the
   same anatomy each time, most of the rest is detail.

   **This directly indicts the current prototype.** `src/analysis/body.ts` places bands
   at fixed fractions of *pixel subject height* (`waist: [0.4, 0.5]`). Subject pixel
   height changes with shoes, hair, head tilt, stance, camera pitch and lens distortion.
   Every one of those slides the waist band along the torso, and by Daniell's numbers a
   1% shift on a 1750 mm subject is ~17.5 mm of site displacement — larger than the
   entire monthly signal. `[inference]`, but the mechanism is directly evidenced.

2. **Posture and soft-tissue state.** arXiv:2608.12827 (§3.12) got 3.5 mm bias on a
   mannequin and 16 mm on humans with the same pipeline. Lennie 2013: arm position alone
   significantly changes waist girth. Bragança 2017 attributed ISO-20685 failure to
   involuntary sway during long acquisitions. **The human is the noise source.**
   Actionable: short acquisitions, pose-guided capture, consistent arm position, and a
   consistent breathing instruction.

3. **Scale / focal length.** Every source that resolves scale does so with an external
   anchor — BMnet uses height and weight *precisely because* fixed camera distance is
   *"hard to enforce in practice"*; Anny-Fit uses metric depth maps. The current
   prototype's honest acknowledgement (pixels→cm requires one-off tape calibration) is
   correct, but a one-off calibration does not survive a change of phone, lens, or
   capture distance. **A per-session scale anchor is required, not a one-off one.**

4. **Model shrinkage toward the population mean.** The distinctive HMR failure and the
   only error term in this list that is *not* fixable by repeating the capture, because
   it is deterministic and signal-dependent. arXiv:2601.06035 documents it for SAM 3D
   Body; the SHAPY and BodyM tables show its magnitude (SPIN waist error 77 mm on
   BodyM). A shrinking estimator under-reports real change — a **multiplicative
   attenuation of the trend**, not additive noise. `[inference]` This is the argument
   for direct measurement regression over mesh-then-measure, and for validating any
   estimator on people whose measurements actually changed.

5. **Segmentation and lighting.** Real, and the prototype's `found` flag is the right
   instinct, but the literature consistently ranks these below site localisation.

6. **Cross-device / cross-version drift.** Ashby 2023: chest circumference bias between
   two commercial scanners, **+2.30 vs −5.60 cm, 12 cm-wide LoA**. Not an error term so
   much as a data-integrity hazard. **Pin the pipeline version to the time series.**

### 5.4 Is the bias stable (fine) or drifting (fatal)?

**Mostly stable, with two specific drift hazards.**

Stable: the offsets are large but reproducible. Jaeschke 2015 found automated waist
readings +1.5 to +4.7 cm above manual **with ICC > 0.98**. Tinsley 2020 found
proportional bias in all four commercial scanners — proportional bias is a *stable
function of the measurement*, so it attenuates the slope by a constant factor but does
not inject drift. This is the mandate's `truth(t) + 2 cm` case, and it is fine.

Fatal, if we let them happen:
- **Any change of device, app version, model checkpoint, or measurement-site definition
  mid-series** turns a stable offset into a step discontinuity that is 2–12 cm wide
  (Ashby 2023) — 2 to 12 times the signal.
- **Regression to the mean in learned shape estimators** is a drift *with the signal*:
  as the true waist moves away from the population mean, the estimator pulls harder in
  the opposite direction. This is the one error term that gets *worse* exactly when the
  user is succeeding.

**Verdict for the surface: PROCEED, conditionally.** A phone-based system can detect a
1 cm monthly waist change, but only with (i) repeat-and-trim capture, (ii) millimetre-
grade cross-session site localisation, (iii) a per-session metric scale anchor,
(iv) a pinned pipeline version per series, and (v) reported confidence intervals.
Drop any one of those and the noise exceeds the signal — which is, by the mandate's own
criterion, useless however good the MAE looks.

---

## 6. Kill list

- **SMPL / SMPL-X / SMPL+H** — license. Non-commercial research only; the "no training
  for commercial use" clause contaminates downstream weights; commercial licence exists
  only via Meshcapade at unpublished price.
- **STAR** — license. Identical MPG non-commercial terms; also superseded by SUPR.
- **SUPR** — license. Identical MPG non-commercial terms.
- **SKEL / BSM** — license. MPG non-commercial. Genuinely painful: biomechanically
  correct 46-DoF articulation is the right way to separate skeletal from soft-tissue
  change, and we cannot use it. Watch for a permissive equivalent (MHR/ATLAS's decoupled
  skeleton is the closest available).
- **HMR2.0 / 4DHumans** — research-only weights (MIT code, but requires SMPL).
- **TokenHMR** — research-only weights (MPI + Meshcapade non-commercial).
- **Multi-HMR** — research-only weights (NAVER non-commercial).
- **Anny-Fit** — research-only weights (NAVER non-commercial), despite the Apache-2.0
  model underneath. The most frustrating entry in this list.
- **SMPLer-X** — research-only weights (S-Lab License, non-commercial).
- **GVHMR** — license. ZJU educational/research/non-profit only; *"Any modification based
  on this work must be open-source and prohibited for commercial use."*
- **OSX** — requires SMPL-X (research-only weights).
- **PyMAF-X** — license, and abandoned (pushed 2024-09-29).
- **WHAM** — abandoned (no push since 2024-04-18, **82 open issues**) + SMPL dependency.
- **TRAM** — SMPL dependency; also video-based, friction.
- **SPIN / HMR (2018)** — worse than alternatives; BodyM Table 7 puts SPIN waist error at
  **77.39 mm** against BMnet's 31.93 mm. Superseded on every axis.
- **STRAPS** — worse than alternatives. Waist error 108 mm on BodyM, 145 mm on HBW.
- **SMPLR** — worse than alternatives. HBW waist error **309 mm**.
- **SHAPY** — license (MPI non-commercial); also unmaintained since 2024-02 with 41 open
  issues. Retained as a benchmark protocol only.
- **Bodygram** — no-egress violation (cloud SDK), and publishes no accuracy numbers.
- **3DLOOK / YourFit / Mobile Tailor** — no-egress violation (cloud), and no independent
  validation found.
- **Naked Labs** — studio hardware (home mirror + turntable). Friction, cost, and does
  not fit "reach for your phone."
- **Fit3D / Styku / Size Stream kiosks / TG3D** — studio hardware. Retained purely as
  independent evidence sources (§3.9), not as adoptable components.
- **CAESAR** — price (paid SAE/Humanetics licence) and unverified cost.
- **BodyM dataset** — license (CC BY-NC 4.0) for training a shipped model. Excellent as
  a benchmark.
- **HBW, 3DBodyTex, AGORA, BEDLAM** — research-only licences; and none report
  repeatability, so their value to us is limited even setting licensing aside.
- **GarmentMeasurements** — license: **GPL-3.0**, which is viral against a proprietary
  client, *and* the underlying shape space is CAESAR-derived (paid). Double blocker.
- **GHUM / GHUML** — unobtainable in practice; terms UNVERIFIED; no maintenance since
  2020; superseded by MHR and Anny.

---

## 7. Open gaps

1. **No repeatability number exists for any image-based mesh-recovery method.** Not
   SHAPY, not BMnet, not SAM 3D Body, not Anny, not MHR, not GEM, not NLF. The entire
   HMR literature — including the measurement-focused corner of it — reports absolute
   accuracy against single-session ground truth and **never** reports test-retest.
   Everything we know about scan-rescan noise comes from the clinical 3D-optical-scanner
   community measuring *kiosks and phone apps*, not research models.
   **This absence is itself a headline finding** and it means the number that decides
   the product cannot be looked up. It has to be measured, by us, first.

2. **No public dataset supports measuring it.** Every dataset in §3.14 is single-session.
   To get our own TEM we need **≥30 subjects × ≥5 within-session repeats × ≥2 sessions
   on the same day**, with the subject fully repositioning between captures. This is a
   small, cheap study and it should be the very first thing built. Until it exists,
   every accuracy claim the product makes is unfounded.

3. **The exact ISO 20685-1 and ISO 8559 tolerance tables are unverified.** I recovered
   ≤4 mm (height) and ≤9 mm (head circumference) via a third party. Buy both standards.
   This is a few hundred euros against a question that defines the product's accuracy
   target.

4. **Cross-session site localisation is unsolved and is the dominant error term.**
   Nothing in the body-model or HMR literature addresses "put the measuring plane on the
   same anatomy as six weeks ago to within 2 mm." Meißner 2023 characterises the error
   but on a *rigid* body model, not a person who has changed. **This is the highest-value
   open problem on this surface and it belongs to `registration/`.** Whoever owns that
   dossier should be told that body measurement's accuracy budget lives there.

5. **There is no on-device / browser estimator.** §4's BEST MOBILE slot is empty. Two
   sub-questions: (a) can Anny's LBS+blendshape evaluation be ported to WebGPU/WASM
   (probably yes, `[inference]`, nobody has done it publicly); (b) can any estimator run
   in a browser at acceptable latency (unknown, and the more likely blocker).

6. **Regression-to-the-mean has never been quantified as a trend attenuation factor.**
   arXiv:2601.06035 identifies it qualitatively for SAM 3D Body. Nobody has measured
   "if the true waist changes by X, how much does the estimate change?" — the slope of
   estimated-change vs true-change. **That slope, not MAE, is the right primary metric
   for this product**, and it does not appear anywhere in the literature.

7. **Metric scale from a single view without an anchor remains unsolved.** BMnet uses
   height+weight, Anny-Fit uses metric depth, everything else punts. Whether user-entered
   height and weight are stable enough (self-reported weight fluctuates daily by more
   than our signal) is an open question that interacts with `depth/`.

8. **Commercial SMPL pricing is unknown.** Not blocking any more — MHR and Anny remove
   the need — but if someone wants SKEL's biomechanics, a single email to
   `ps-licensing@tue.mpg.de` would establish the price of that option.

9. **Clothing.** Every precision number in §3.9 comes from minimally-clad or
   tight-clothing protocols; 3DLOOK explicitly requires leggings and a sports bra.
   Park et al. 2024 (*Sensors* 24(5):1350, PMID 38474886) is the one hopeful data point —
   model-based "Inscribed Fitting" kept clothed-scan prediction accuracy *"at a similar
   level to the accuracy for minimally clad scans"* on 144 adults in military ensembles.
   Whether that survives a consumer wardrobe is unknown, and clothing variation
   week-to-week is a drift term we have not budgeted for.

10. **Anny/MHR provenance diligence.** Both look clean, but neither has been through a
    real IP review. MakeHuman's CC0 claim rests on the MakeHuman community's own
    relicensing history, and MHR's Apache-2.0 asset grant covers a model trained on
    Meta's scan corpus whose subject consents we cannot inspect. Before shipping,
    counsel should look at both. `[inference]` — I am flagging diligence, not alleging a
    defect.

---

## 8. Sources

All accessed **2026-08-28**.

**Licences (primary):**
- https://smpl.is.tue.mpg.de/modellicense.html — SMPL model licence
- https://smpl-x.is.tue.mpg.de/modellicense.html — SMPL-X model licence
- https://github.com/ahmedosman/STAR (LICENSE, via GitHub API) — STAR
- https://github.com/ahmedosman/SUPR (LICENSE) — SUPR
- https://github.com/MarilynKeller/SKEL — SKEL/BSM
- https://github.com/vchoutas/smplx (LICENSE) — SMPL-X reference implementation
- https://meshcapade.com/smpl/ — Meshcapade exclusive sub-licensing
- https://github.com/Meshcapade/SMPL_blender_addon — SMPL-H/X/STAR/SUPR sub-licensing
- https://raw.githubusercontent.com/google-research/google-research/master/ghum/README.md — GHUM access
- https://github.com/naver/anny (LICENSE + README §License) — Apache-2.0 / CC0
- https://github.com/facebookresearch/MHR (LICENSE + README §License) — Apache-2.0
- https://github.com/NVlabs/SOMA-X (LICENSE + README) — Apache-2.0
- https://github.com/facebookresearch/sam-3d-body (LICENSE) — SAM License, 2025-11-19
- https://github.com/naver/anny-fit (LICENSE) — NAVER Non-Commercial
- https://github.com/naver/multi-hmr (LICENSE) — NAVER Non-Commercial
- https://github.com/saidwivedi/TokenHMR (LICENSE) — MPI/Meshcapade non-commercial
- https://github.com/zju3dv/GVHMR (LICENSE) — ZJU non-commercial
- https://github.com/MotrixLab/SMPLer-X (LICENSE) — S-Lab License 1.0
- https://github.com/isarandi/nlf (LICENSE + README) — MIT code / NC weights
- https://github.com/shubham-goel/4D-Humans (LICENSE + README) — MIT code / SMPL dep
- https://huggingface.co/nvidia/GEM-X — NVIDIA Open Model License (weights)
- https://github.com/mbotsch/GarmentMeasurements — GPL-3.0

Repository health (stars, open issues, last push, archived flag) for every repo above
verified via the GitHub REST API `repos/{owner}/{repo}` on 2026-08-28.

**Papers — models and methods:**
- arXiv:2511.03589v3 — Anny, *Human Mesh Modeling for Anny Body*, ECCV 2026
- arXiv:2511.15586 — MHR, *Momentum Human Rig*
- arXiv:2508.15767 — ATLAS, *Decoupling Skeletal and Shape Parameters*
- arXiv:2603.16858 — SOMA technical report
- arXiv:2602.15989 — *SAM 3D Body: Robust Full-Body Human Mesh Recovery*
- arXiv:2601.06035v2 — *Investigating Anthropometric Fidelity in SAM 3D Body* (independent critique)
- arXiv:2605.04728 — *Anny-Fit: All-Age Human Mesh Recovery*
- arXiv:2505.01425 — GEM
- arXiv:2407.07532 — *Neural Localizer Fields*, NeurIPS 2024
- arXiv:2206.07036 — SHAPY, CVPR 2022 (measurement tables §3.7)
- arXiv:2210.05667 — *Human Body Measurement Estimation with Adversarial Augmentation* (BodyM/BMnet; tables extracted from the PDF, §3.8)
- arXiv:2608.12827 — smartphone photogrammetry vs Fit3D, 144 pregnant participants

**Papers — repeatability, precision and standards** (PubMed; abstracts retrieved via
NCBI E-utilities):
- PMID 38454153 — Tinsley et al. 2024, *Eur J Clin Nutr* 78(6):509–514 — **the TEM table**
- PMID 34915272 — Bennett et al. 2022, *Clin Nutr* 41(1):211–218 — Styku precision
- PMID 36632007 — Graybeal et al. 2023, *Br J Nutr* 130(6):1077–1087 — phone-app precision
- PMID 32113641 — Tinsley et al. 2020, *Clin Nutr* 39(10):3160–3167 — four-scanner head-to-head
- PMID 39434777 — Tinsley et al. 2024, *Front Med* 11:1485450 — non-rigid avatar
- PMID 36796647 — Wong et al. 2023, *AJCN* 117(4):802–813 — **longitudinal change vs DXA**
- PMID 25749283 — Jaeschke et al. 2015, *PLoS One* 10(3):e0119430 — stable bias, ICC>0.98
- PMID 28042607 — Medina-Inojosa et al. 2016 — manual vs scanner reproducibility
- PMID 37165098 — Ashby et al. 2023, *Eur J Clin Nutr* 77(9):872–880 — **cross-scanner LoA**
- PMID 34006206 — Parker et al. 2022, *Ergonomics* 65(1):39–59 — **Gryphon / ISO 20685**
- PMID 38132673 / PMC10744202 — Meißner et al. 2023, *J Imaging* 9(12):255 — alignment error
- PMID 28506007 — Bragança et al. 2017, *Work* 57(1):9–21 — Kinect vs ISO 20685
- PMID 28876331 — Bourgeois et al. 2017, *Eur J Clin Nutr* 71(11):1329–1335 — three optical systems
- PMID 33694162 — Sobhiyeh et al. 2021, *Med Phys* 48(7):3654–3664 — universal landmarking software
- PMID 34201258 — Rumbo-Rodríguez et al. 2021 — systematic review, scanner vs manual
- PMID 41351011 — Scataglini et al. 2025, *Biomed Eng Online* 25(1):3 — systematic review of phone/tablet 3D scanning (13 studies; ICC>0.9, R²≥0.837, RMSE 2.5–5.2)
- PMID 38474886 — Park et al. 2024, *Sensors* 24(5):1350 — measurement under clothing
- PMC9961732 — *IJERPH* 2023 — **the only recovered ISO 20685-1 tolerance values** (≤4 mm / ≤9 mm)

**Manual tape baseline:**
- PMID 23656270 — Lennie et al. 2013 — ISAK 0.2% TEM; arm position effect
- PMID 20419554 — Daniell, Olds & Tomkinson 2010 — **site-location error**
- PMID 19343017 — Mason & Katzmarzyk 2009 — waist site vs obesity prevalence
- PMID 12540397 — Wang et al. 2003, *AJCN* 77(2):379–384 — four waist sites, ICC>0.99
- PMID 27145829 — Barrios et al. 2016 — untrained self-measurement TEM
- PMID 26928458 — Bullas et al. 2016 — depth-camera thigh volume, TEM <1% intra / ~2% inter

**Datasets and standards:**
- https://registry.opendata.aws/bodym/ — BodyM, CC BY-NC 4.0
- https://www.openlab.psu.edu/ansur2/ — ANSUR II, US Gov public release
- ISO 20685-1:2018 / PN-EN ISO 20685-1:2019, ISO 8559 — **not obtained**, see §7.3

**Vendors (all [vendor] claims):**
- https://fit3d.com/ — *"Clinical-grade accuracy (<0.4% on body measurements)"*
- https://3dlook.ai/mobile-tailor/ — 2 photos, <60 s, tight clothing, 80+ measurements
- https://www.styku.com/ — *"validated accuracy"* + links to independent studies
- https://www.sizestream.com/ — *"No Photos Uploaded to the Cloud"*
- https://www.bodygram.com/ and https://docs.bodygram.com/ — no accuracy figures published
- https://nakedlabs.com/ — site live

**Repo under analysis:**
- `/Users/fireheartjerry/Code/axis-fitness/src/analysis/body.ts` — existing silhouette
  prototype; fixed height-fraction bands (`waist: [0.4, 0.5]`), 320 px working width.
  Discussed in §5.3 item 1.
