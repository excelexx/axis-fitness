# Red team review of the recommended stack

**Written:** 2026-08-28. **Repo state:** `main` @ `c1942fe`.
**Scope reviewed:** `reports/RECOMMENDED_STACK.md`, `BUILD_VS_BUY.md`, `BROWNFIELD_LEVERAGE_MAP.md`,
`OPEN_GAPS.md`, `LONGITUDINAL_MEASUREMENT.md`, `INTERFACE_SPEC.md`, `CAPABILITY_MATRIX.md`,
`LICENSE_AUDIT.md`, `CAPTURE_FRICTION.md`, `licenses/VERIFIED_LICENSES.md`,
`expansion/MISSING_CATEGORIES_AND_SATURATION.md`, `expansion/question_corpus.py`, and `src/`.
**Posture:** adversarial. Where I could check a claim against a primary source rather than reason
about it, I did, and I say which.

---

## 0. What I verified myself, and what it changed

| # | Claim under test | Method | Result |
|---|---|---|---|
| 1 | BMnet waist MAE 31.93 mm vs mesh 53–108 mm (`RECOMMENDED_STACK` §0.1) | Decompressed and read the arXiv:2210.05667 PDF text streams | **Numbers correct.** Table 7 waist MAE: SPIN 77.39, STRAPS 108.00, Sengupta 53.20, Ours (single-view, no metadata) 31.93. Table 2: single-view 31.93, multi-view+height+weight 15.44. Credit where due — accurately quoted. **But see §1.1: three facts about how those numbers were produced invert the conclusion drawn from them.** |
| 2 | BodyM ground truth is independent of mesh reconstruction | Same source, verbatim | **False.** *"scans were acquired with a Treedy photogrammetric scanner, registered to the SMPL mesh topology, and re-posed to a canonical 'A-pose'. The following body measurements were then computed on the meshes"* |
| 3 | BMnet's contribution is mesh-free | Same source, verbatim | **False.** *"Given a set of shape and pose parameters (β,θ), we generate a SMPL body mesh M(β,θ)"* — the adversarial body simulator is SMPL |
| 4 | Table 2/7 numbers are in-the-wild | Same source, verbatim | **No.** Both tables are **Test-A**: *"For the training and Test-A sets, subjects were photographed and 3D-scanned by lab technicians."* Test-B — *"photographed in a less-controlled environment… to simulate in-the-wild image capture"* — has no waist figure in either table |
| 5 | SAM 2.1 hiera-tiny weights are Apache-2.0 (the corpus verified *hiera-large*) | Fetched `huggingface.co/facebook/sam2.1-hiera-tiny` | **Confirmed apache-2.0, ungated.** Substantively fine; procedurally the audit verified an artefact the stack does not ship |
| 6 | MediaPipe model-bundle weights are Apache-2.0 (`CAPABILITY_MATRIX` :108, :266, :303; `LICENSE_AUDIT` :60) | Fetched Google's own Pose Landmarker page | **Not supported.** Bundles are served from `storage.googleapis.com/mediapipe-models/`; the page states **no licence for the `.task` bundles**; the footer grants Apache-2.0 to *code samples* and CC-BY-4.0 to *content*. See §3.1 |
| 7 | Package versions and dates | npm registry, today | `onnxruntime-web@1.29.0` ✓; `@techstark/opencv-js@5.0.0-release.1`, 2026-06-24 ✓; `@mediapipe/tasks-vision@1.0.1` ✓. **All confirmed** |
| 8 | Bundle budget of the composed stack | npm registry `unpackedSize` | Never computed anywhere in the corpus. ORT Web **142.0 MB**, tasks-vision **36.8 MB**, opencv-js **14.7 MB**, itk-wasm/elastix **26.3 MB** unpacked. See §1.5 |
| 9 | "5 captures, trim 2, average" → TEM 0.50 → 0.22 (`RECOMMENDED_STACK` §9) | Monte Carlo, 4×10⁵ draws N(0,1) | **Arithmetic is for a different estimator.** var(mean of 5)=0.2001 → sd factor 0.4473 (this is what 0.50→0.2236 uses). var(mid-3 trimmed mean of 5)=0.2273 → sd factor **0.4767** → TEM **0.238**, SDC₉₅ **0.66 cm**, not 0.62 |
| 10 | The question-corpus demand fractions | Re-ran `expansion/question_corpus.py` | Fractions reproduce **exactly** (87.2% 2D, 1.7% 3D, 97.7% scale-free, 15.1% undetectable, 18.0% bilateral). And `prov` is `"idiom"` for **164 of 172** rows. See §4.2 |
| 11 | The shipped measurement's own resolution | Read `src/analysis/body.ts` | `WORKING_WIDTH = 320`; `bandWidth()` returns the **median of integer row widths**. No sub-pixel step anywhere. See §4.10 |

---

## 1. Verdicts on the major recommendations

### 1.1 "Delete the mesh stack. Regress the measurement, not the geometry." — **OVERSTATED**, and decided on the axis the corpus itself calls fatal to decide on

The conclusion is probably right. The stated justification is the corpus's cardinal sin, committed in
the first sentence of the first decision document.

**a) It is an absolute-accuracy argument used to make a longitudinal call.** MAE is weighted **4 of
100** in the corpus's own rubric (`BROWNFIELD_LEVERAGE_MAP` §2.1) against 18 for repeatability, with
the explicit note that *"any scoring scheme that does not do this will recommend the mesh stack."* The
architecture is then changed on MAE. Worse, the same document already identified the right metric and
noted its absence: *"nobody has quantified the estimated-change-vs-true-change slope — which, not MAE,
is the right primary metric"* (§3.6). Neither representation has a published variance-under-
repositioning number. The comparison that would decide this was not made, cannot be looked up, and the
decision was made anyway.

**b) The shrinkage argument is a mechanism claim, untagged, and it cuts both ways.** §0.1 asserts
*"signal-dependent shrinkage that attenuates the trend toward zero as the user succeeds"*, sourced to a
critique paper (arXiv:2601.06035v2), with no magnitude. Regression to the mean lowers variance as well
as biasing the mean. Under Principle 1 — *a stable bias is fine* — a shrunken but low-variance
estimator can beat an unbiased high-variance one. Silhouette regression's error is dominated by
silhouette extraction, which moves with pose, clothing, background and lighting: the fatal class.
Nobody has shown the direct-regression path has the better ε(t), only the better μ.

**c) The evidence is a studio number.** Verified: Tables 2 and 7 are Test-A, lab-technician-
photographed. The paper built a Test-B set explicitly to *"simulate in-the-wild image capture"* and
reports no waist number for it in the two tables the corpus cites. The product is a phone in a
bathroom. The architecture-deciding number comes from the one split that is not the product.

**d) The comparison is not representation-vs-representation.** BMnet is trained in-domain on BodyM's
training split; SPIN/STRAPS/Sengupta are off-the-shelf HMR checkpoints evaluated out-of-domain against
labels **computed on SMPL-topology meshes** (verbatim, §0 item 2). "Reconstructing 3D in order to
measure it is actively worse" is measured against a target produced by reconstructing 3D and measuring
it. That does not make it false; it makes it a claim about domain fit, not about representation.

**e) The recommended replacement is unbuildable under the corpus's own rules.** BMnet released no
weights (`BROWNFIELD_LEVERAGE_MAP` §3.6). BodyM is CC-BY-NC-4.0 (`BUILD_VS_BUY` §7). And ABS — the
paper's headline contribution, worth *"up to 10%"* per its Table 3 — is SMPL, verbatim. `BUILD_VS_BUY`
§4 quotes the SMPL licence as prohibiting *"the use of the Software to train methods/algorithms/neural
networks/etc. for commercial use of any kind"* and notes it asserts patent rights so reimplementation
from the paper is not a workaround. **By the corpus's own licence rule, the replacement for the
SMPL-tainted mesh stack is SMPL-tainted in its training loop.** No document notices this. The stack
therefore recommends a method it can neither obtain, retrain, nor legally reproduce, on the strength of
a number measured on a split it will never operate in.

**What survives.** Do not build a mesh stack in v1 — for licence exposure, browser infeasibility, the
unowned geometry-validity problem, and 3D's small share of the (unreliable, §4.2) demand estimate.
Those four are sound. Delete the accuracy argument from the justification; it is the weakest of the
five and it is the one leading.

### 1.2 "In-frame ID-1 card, `pixelsPerCm` re-derived fresh every session" — **WRONG as adjudicated**: the decision set contains two mutually exclusive answers to the question both documents call the most consequential in the product

| Document | Ruling |
|---|---|
| `RECOMMENDED_STACK` §6 (line 156) | *"`pixelsPerCm` re-derived **fresh every single session**"*, and explicitly *selected over* a persisted constant. Ranked #3 in the adoption order and called *"the single highest-priority fix to the shipped prototype"* |
| `OPEN_GAPS` G-6 (line 448), `CAPTURE_FRICTION` :178, `CAPABILITY_MATRIX` :79, :90, :722 | Same: re-derive every capture, *"never cache indefinitely"* |
| `LONGITUDINAL_MEASUREMENT` §1.2 (line 129) | *"**Architectural decision, stated once and not revisited.** Estimate the metric scale factor **once per user per device, persist it**… This is the single most consequential architectural choice in the product"* |
| `INTERFACE_SPEC` §1.5 (lines 373–375) — declared **normative for `src/`** | `ScaleSpec.persisted`: *"Persisted, not re-estimated per session… **Persist it.**"* |

Two documents in the same set, on the same day, give opposite answers, and both call it the most
consequential decision in the product. Neither cites the other on this point. The normative type system
encodes one; the recommended stack encodes the other.

Both are right about the failure mode they name, which is why this is unadjudicable without a
measurement. `LONGITUDINAL_MEASUREMENT` §1.2 supplies the arithmetic that argues *against* its
sibling's recommendation: circumference is homogeneous of degree 1 in the scale factor, so 1% of scale
error is 0.85 cm on an 85 cm waist, *"exactly, with no attenuation"* — and re-estimating per session
injects that as **fresh, independent noise on every capture**, against a design target of 1 cm/month.
Persisting converts it to a stable bias, which Principle 1 explicitly accepts.

**Nobody bounded the card's own per-session error, and the geometry is unfavourable.** The ruler is
85.6 mm; the measurand is ~850 mm. Relative scale error ≈ (edge-localisation error in px) ÷ (card width
in px). On a 1080-wide capture with the card ~150 px across, one pixel of contour error is 0.67% →
0.57 cm of waist; two pixels — entirely realistic for a low-contrast card edge in bathroom light — is
1.1 cm, the whole monthly effect. Separately, the card is planar and at a **different depth plane** from
the body surface: a 2 cm depth offset at 40 cm working distance is a 5% scale error, ~4 cm of waist.
`CAPABILITY_MATRIX` :79 records the constraint in four words (*"must stay coplanar"*) and nothing in the
set costs what coplanar means for a torso, or for a forearm. This arithmetic is three lines and it
would change the recommendation; it is absent.

**Verdict: UNSUPPORTED as stated, and blocking.** The scale decision must be settled by the one arm of
AXIS-R1 that would settle it (§5, item 1) before either behaviour is implemented, because migrating a
year of history from one to the other is not possible.

### 1.3 "Every component Apache-2.0 or MIT, code and weights verified separately" (`RECOMMENDED_STACK` §15) — **WRONG**, by the same document's §4

This sentence is the composition verdict. It is false about the component the flagship depends on for
addressing, and the same document says so six sections earlier.

- **§4 "Unsolved":** *"the per-bundle MediaPipe `.task` model-card licence is **UNVERIFIED** — prefer
  in-repo model files until Google confirms, and close this before shipping."*
- **§15:** *"…code and weights verified separately, no attribution strings in the UI, no gated
  downloads, no custom licence review."*
- **`LICENSE_AUDIT` :113:** *"until Google confirms in writing"* — i.e. not confirmed.
- **`BUILD_VS_BUY` §4** says the opposite of the matrix on the same artefact: *"a widely-repeated
  secondary claim that it is Apache-2.0 almost certainly picked up the enclosing monorepo's licence
  rather than the model's."* That is precisely the trap the corpus names and it is diagnosing itself.

I checked. Google's Pose Landmarker page serves the `.task` bundles from
`storage.googleapis.com/mediapipe-models/` — not from the Apache-2.0 GitHub repo — states **no licence
for the bundles**, and its footer grants Apache-2.0 to *code samples* and CC-BY-4.0 to *content*. The
corpus's own standing rule is *"verify the weights licence at the download URL, not at the repo root"*
(`BUILD_VS_BUY` §4). It was not applied to the most-used component in the stack.

The internal inconsistency is visible inside one file. In `CAPABILITY_MATRIX`:

| Line | Artefact | Weights column | Rating | Verdict |
|---|---|---|---|---|
| 107 | GHUM standalone | *form-gated, terms unread* | **YELLOW** | HOLD |
| 108 | GHUM inside MediaPipe | *Apache-2.0 per model card* | **GREEN** | TRIAL |
| 266 | Pose Landmarker (BlazePose GHUM) | *Apache-2.0* | **GREEN** | **ADOPT** |
| 303 | Image Segmenter SelfieMulticlass | *Apache-2.0 (**bundle card unverified**)* | **GREEN** | **ADOPT** |
| 304 | Interactive Segmenter MagicTouch | *UNVERIFIED per-bundle* | **YELLOW** | TRIAL |

Rows 303 and 304 are the same vendor, the same distribution channel, the same evidential status, and
opposite colours. A GREEN awarded on an admittedly unverified card is not a licence verdict.

**Two smaller over-confidences on the same surface:**

- *"Apache-2.0 and MIT are irrevocable by their own terms"* (`BUILD_VS_BUY` §8). The copyright grant is
  perpetual and irrevocable; the **§3 patent grant terminates** if the licensee initiates patent
  litigation over the work. The same document lists exactly that clause as a reason to distrust the SAM
  3 licence (*"termination if we ever file a patent claim against Meta — meaning our own future IP
  strategy could silently extinguish a licence we depend on"*). Inconsistent standard applied to the
  same clause, favourably to the recommended picks.
- *"express patent grants from Google and Meta via Apache-2.0 §3"* (§15). True and narrow: §3 covers
  only those contributors' own patents necessarily infringed by their contribution. It gives nothing
  against Canfield US9996923B2, ARANZ, or Amazon — the three live threats in the FTO survey. Placing it
  in the composition verdict sentence implies protection that does not exist.
- **Procedural, not substantive:** `VERIFIED_LICENSES.md` verified `facebook/sam2.1-hiera-large` and
  `facebook/dinov2-base`. The stack ships `sam2.1-hiera-tiny` and `dinov2 ViT-S/14`. I checked tiny
  myself (apache-2.0, ungated) so no harm was done, but a licence audit that does not check the
  shipped artefact is not an audit — and this is the corpus's own repeatedly-stated lesson.

**Verdict: OVERSTATED, and closeable in an hour.** Get the bundle licence in writing or vendor
alternatives. Then delete the word "verified" from §15 until it is.

### 1.4 "US8428392B1 lapsed and is EXPIRED — free technology we can use" (`RECOMMENDED_STACK` §6) — **WRONG framing**

An expired patent frees *its own claims*. It confers no freedom to operate: the identical technique may
read on live claims held by anyone else, and the FTO survey is 17 claim-1 reads deep with **CPC G06T
7/33 — the class the core technique actually sits in — unsearched**, plus Apple and Google never
searched at all. Filing this under a heading called *"Free technology worth knowing"* in the stack
recommendation invites exactly the inference counsel would strike. Reword to "not blocked by this
patent"; it says nothing more.

### 1.5 "It runs in the browser" — **UNSUPPORTED**, and the corpus applies a budget test to a rejected option that it never applies to its own

§2 states the problem plainly: *"In-browser latency above ~50 M params is unmeasured… The entire
client-side thesis rests on an unbenchmarked assumption."* §15 then awards the same composition **BEST
COMPOSED**, **BEST COMMERCIAL MVP**, **BEST OPEN SELF-HOSTED** and **BEST MOBILE**. Four superlatives
resting on a stated non-measurement.

The corpus disqualified Pyodide on a size budget: *"~32 MB of WASM + wheels… Self-hosting means
precaching 32 MB in the service worker against a few hundred lines of TypeScript"* (§10). That is a
legitimate test. It was never run on the recommendation. npm `unpackedSize`, fetched today:
`onnxruntime-web` **142.0 MB**, `@mediapipe/tasks-vision` **36.8 MB**, `@techstark/opencv-js`
**14.7 MB**, `@itk-wasm/elastix` **26.3 MB**. The shipped subset is smaller — you pick one ORT backend,
one OpenCV wasm — but the shipped subset has **never been measured**, and an offline no-egress PWA must
precache all of it plus SAM 2.1-tiny and DINOv2 ViT-S weights in the service worker. A conservative
estimate clears the 32 MB that was disqualifying, before any model file.

Three further composition facts nobody checked:

1. **Three or four independent WASM runtimes in one tab.** ORT Web's, MediaPipe Tasks' graph runtime,
   OpenCV.js's, and itk-wasm's each carry their own linear-memory heap. Peak simultaneous memory is
   never estimated, on a target the same document names as *"older/budget Android, exactly the devices
   on WASM-only paths"* and iOS WKWebView, which kills tabs on memory pressure.
2. **Coordinate frames at the registration seam.** §7 recommends *"Umeyama + RANSAC / max-clique over
   MediaPipe landmarks"* for global registration. MediaPipe emits two incompatible sets: image-space
   landmarks normalised to [0,1] with a pseudo-depth `z` in roughly image-width units, and "world"
   landmarks in metres relative to hip centre. The first is not a Euclidean space, so a similarity
   transform fitted in it is not a similarity transform of the body. The second is GHUM-derived, and
   the stack's own §5 rule is that GHUM is *"never metric"* by the vendor's own model card. **The
   recommended global-registration stage is specified over coordinates that either are not metric or
   are not Euclidean, and the document does not say which set it means.**
3. **No end-to-end latency budget exists anywhere in the reports.** I grepped. The only latency figures
   in the entire set are Pyodide's cold start and MediaPipe's vendor-published 208.2 ms. The flagship
   path is 5 captures × (MediaPipe + SAM 2.1-tiny + DINOv2 ViT-S + OpenCV contour + optional elastix)
   on WASM, plus a template rebuild (§2.8 below). Against a document whose Principle 2 is that capture
   friction is a first-class cost.

### 1.6 Gryphon N=5 trimmed capture — **OVERSTATED**; the headline arithmetic is for a different estimator and assumes independence the same corpus denies

§9 calls it *"the highest-leverage, lowest-cost finding in the entire corpus"* and §16 ranks it #4.

- **The arithmetic describes the mean of five, not the trimmed mean of three.** 0.50 ÷ √5 = 0.2236.
  Monte Carlo (4×10⁵ draws, standard normal): var(mean of 5) = 0.2001 → factor 0.4473; var(mid-3
  trimmed mean of 5) = **0.2273** → factor **0.4767**. Correct figures for the recommended protocol:
  TEM **0.238**, SDC₉₅ **0.66 cm**, not 0.62. Seven percent — small, and it is the corpus's
  self-declared best finding, whose headline number does not describe the protocol it recommends.
- **The √n gain applies only to the independent variance component, and the dominant components are
  shared.** `LONGITUDINAL_MEASUREMENT` §3 rows 4–14 list breath phase (**32 ± 5 mm** girth swing),
  postural tone, gastric filling, hydration, time of day — all constant across five shots taken thirty
  seconds apart. If half the variance is shared, no k drives σ_eff below 0.71σ: TEM 0.354, SDC₉₅
  0.98 cm, and 1 cm remains undetectable. §9 says *"Measure it, do not assume it"* and then quotes
  0.62 cm as the operative figure in four places and schedules the protocol before the measurement.
- **k=5 vs k=3 is unadjudicated across the set.** `LONGITUDINAL_MEASUREMENT` §8.3 recommends *"burst
  capture (k = 3) the default"*; AXIS-R1 §9.2 specifies k=3; `RECOMMENDED_STACK` §9 and §15 specify
  N=5-trimmed. These are materially different friction, in a product whose binding constraint is
  adherence.
- **Single source, and a large transfer.** Parker et al. 2022 measured a commercial 3D body scanner.
  "1 of 121 → 118 of 121 ISO tolerances" transferring to a monocular phone pipeline is an assumption.
- **It is the largest friction increase proposed anywhere in the set and is labelled "lowest-cost".**

### 1.7 The reference patch as an ISP-change detector — **UNSUPPORTED**, and self-defeating on the corpus's own mechanism

§8 calls it *"NOVEL, and the highest-value single idea on this surface"* and *"the only defence found
against silent OS-update photometric drift."* The mechanism the corpus itself establishes says it will
miss the drift that matters.

`OPEN_GAPS` G-3 item 2: local tone-mapping and multi-frame fusion sit downstream of the exposure lock
and are *"keyed off scene semantics — detected motion, detected faces, detected texture density."*
`RECOMMENDED_STACK` §8: Pixel's *"Frequent Faces"* **learns AWB from the user's most-photographed
faces**, and Apple's ISP applies spatially varying CCMs at ~128 px grid spacing. A neutral physical
patch is exactly the stimulus a semantics-keyed ISP treats *differently* from skin. So the detector is
blind, by the corpus's own argument, to the class of change it was invented to catch: face-conditioned,
skin-tone-conditioned, region-conditioned transforms. It will reliably catch a global exposure or
gamma shift, which is the easy case and the one an EXIF/provenance field would also catch.

Second problem, unmodelled: it is a changepoint detector on a series whose σ the corpus says is unknown
to anyone (*"between the dentistry floor ΔE00 ≈0.5 and uncontrolled inter-device ≈10"*), feeding a
policy that **breaks the series on every detection** (`INTERFACE_SPEC` §1.8). Nobody stated a false-
alarm rate. At the wrong operating point this single feature shreds every user's history into segments
shorter than the time-to-detection. See §2.9.

### 1.8 The four composition primitives (in-frame reference, per-subject template, direct change estimation, pre-capture gating) — **SOUND**

This is the best-supported call in the set and I could not break it. Four or five independent fields
each; the convergences are real and I spot-checked the reasoning in each. The FreeSurfer negative
result (asymmetric initialisation manufactures change at p<0.001; ICC 0.853→0.927 from processing
architecture alone) is the strongest single citation in the corpus and the conclusion — *"not fixing it
is indefensible"* — is correct.

Two caveats that are not fatal but are unbudgeted, both in §2.8 below: the template rebuild is O(N) per
session on-device and the circular-analysis fix makes it O(N²), and neither is costed anywhere.

### 1.9 "Universality is dead; the measurement algebra generalises, segmentation never does" — **SOUND finding, wrong lesson**

CellProfiler, QuPath and PlantCV are three genuine independent reinventions and the structural result
holds. But all three pair a generic measurement library with **per-assay hand-tuning performed by a
domain expert**. Axis has no expert; it has a person in a bathroom. Taken seriously, the analogy
predicts that the addressing layer needs per-target expert configuration that the consumer cannot
supply — i.e. that *the product* does not generalise, not merely that segmentation does not.
`RECOMMENDED_STACK` §0.4 draws the operational conclusion (*"the addressing layer is per-target work
forever"*) and never asks who performs it at runtime, on a phone, for a target the user just invented
by tapping. This is the load-bearing gap under the whole "bounded target set with honest refusal"
repositioning: it is a *catalogue* strategy, and a catalogue is authored by us, ahead of time, per
target — which means the product ships with a fixed menu, which is the scanner-modes product the
compiler was invented to escape. Say that out loud in the pitch.

### 1.10 Brownfieldability scores — **partially motivated**, and the rubric was applied asymmetrically

Credit first: `BROWNFIELD_LEVERAGE_MAP` is itself a competent red-team pass. It corrects four
handed-down scores, states its own §2.3 defect (dimension 1 is ~0 everywhere, so 18% of the weight is
uninformative), and names the pattern behind the errors. That is better than most of what it audits.

The complaint is that its own standing rule — *"score the sub-layer, not the capability, and weight the
sub-layers by where the product's value sits"* (§6) — is applied exactly where it lowers someone
else's number and withheld where it would lower the author's own.

- **compiler 62 → 35–50, capture 55 → 35–48, body 55 → 35–50, hair+hands 55 → 28–40.** All four
  corrections are "you scored the supplied half". All four are right.
- **statistics 80 → held at 78–86.** By its own diagnosis the machinery is ~85% brownfielded and the
  **parameters are 0% and uncloseable from any literature at any price** (§3.15: *"There is nothing to
  brownfield"*). That is structurally identical to the compiler case: the supplied half is the
  commoditised half. Under the rule, statistics belongs near 40–55. It was not moved.
- **data durability, new, at 80–92 — the highest score in the document.** The artefact being scored is
  `navigator.storage.persist()`, `navigator.storage.estimate()`, and `Blob` + `<a download>`. Nine of
  the twelve rubric dimensions do not meaningfully apply to a two-line platform call. This is not a
  leverage score; it is a priority claim wearing one. The underlying point (do it first, it is days,
  eviction destroys the asset) is correct and does not need a fake number.
- **§4.1 reports 56.0 to one decimal** from layer shares the document admits (§8) are ungrounded
  estimates with no work-breakdown behind them. The honest output of that table is the ordering.

**Net:** the *ordering* the map produces is sound and I would act on it. The *numbers* are compressed
arguments, as the document says on line 10 — but they are then quoted as numbers by the documents
downstream (`OPEN_GAPS` header: *"the 45% of the build and the ~85% of the risk"*).

### 1.11 Adherence — **the most product-threatening finding in the corpus, and it is absent from the document that recommends what to build**

`LONGITUDINAL_MEASUREMENT` §0.5 and §8.2, tagged `[inference]`, arithmetic sound in shape (standard
OLS-slope power calculation under an exponentially decaying capture weight; `Sxx → τ³` under pure
decay is correct):

> At the honest reference-class retention (τ ≈ 8 d, median 5.5 days) and σ = 0.8 cm, **a 1 cm/month
> waist change is never detectable. Not slowly — never.** The floor is 3.01 cm/month.

Even with a 25% surviving plateau — best-in-class fitness-app retention — it is 51 days and 19
captures. At the industry-average 3% plateau it is 86 days.

`BUILD_VS_BUY` §9.7 records it as an honest cost. `RECOMMENDED_STACK` mentions adherence **nowhere** —
not in §0 "the four calls that change the architecture", not in §16 "adoption order", not in §17 "where
this stack is weakest". The number that says the product cannot detect its own design target for the
median user does not appear in the document that selects the stack. Every model choice, licence
verdict and millimetre of registration error in that document is downstream of a constraint it does not
mention.

**This is the single largest omission in the review scope.** It is also actionable: if τ < 17 d the
correct response is not a better CV, it is a **different measurand** — contralateral pairs, same-day
paired comparisons, event-based rather than trend-based detection — all of which the corpus already
contains and none of which is in the stack's §15 composition.

---

## 2. The flagship walkthrough: "track this exact patch of my left forearm"

`INTERFACE_SPEC` §2.4 grades this **"✓ cleanest compile in the set. No anatomy model, no mesh, no
landmarks, no depth. The natural speckle field of pores/freckles/lines does the work."**
`OPEN_GAPS` G-1(b) grades the same thing: **"the only route with demonstrated millimetre performance
keys on pigmented lesions, and the 'no lesion in the patch' case has no evidence and no plan."**

Both sentences are in the same report set, written the same day, about the same example. Here is the
walk, step by step.

**2.1 — `locate(Tap)`. Works.** The corpus is right that tapping beats parsing. Left forearm in frame,
phone in the right hand, tap the patch. No objection.

**2.2 — `anchor(region, frame, datum)`. Fails to type-check, and the type is right to refuse.**
`DatumSpec` (INTERFACE_SPEC §1.5) requires `builtFrom: FeatureRef[]`, a 3-2-1 `dofAccounting` summing
to 6, and a `stableSubset`. The only named features available on a bare forearm from anything in the
recommended stack are MediaPipe pose landmarks 13 (left elbow) and 15 (left wrist). **Two points cannot
constitute a 6-DoF datum**; they fix at most 5 and only if roll is otherwise constrained, which two
near-collinear joint centres cannot do. SAM 2.1 returns a mask, not a named feature. DINOv2 returns a
soft dense correspondence, not a `FeatureRef`. There is no radial styloid, no olecranon, no forearm
surface landmark anywhere in the stack. **The flagship cannot construct a legal datum from the
recommended components.**

**2.3 — Stationarity class. The flagship is conditional on a mole, and nobody says so.**
`LONGITUDINAL_MEASUREMENT` §2 lists "freckle field, pore field" as canonical **DIS** examples —
*"NO INDIVIDUAL IDENTITY EXISTS"*. `INTERFACE_SPEC` §1.3 types `anchor()` to accept only
`AnchorableClass = 'PER' | 'REC'`. So a forearm patch containing a mole or scar is PER and anchorable;
a patch of plain skin is DIS and the type system correctly refuses it. §2.4 types Z01 as `PER`
unconditionally and grades it a clean compile. **The product's headline example works only in the case
the gaps document says has no evidence and no plan.** That conditionality has to be stated in the
pitch, because it determines whether the flagship demo is a demo or a coincidence.

**2.4 — Scale. The flagship needs it after all, and the physical arrangement is untested.**
`ScaleSpec.source = 'none'` is the documented default and §1.5 notes 97.7% of demand is scale-free. But
the compiled program is `measure(FIELD:dic_displacement)`, and a displacement field carries a length
unit. Without a scale it is pixels, which are not comparable across sessions at different standoffs.
So the flagship needs the ID-1 card **co-planar with a forearm patch**, plus — per §8 — a photometric
reference patch **co-located with and luminance-matched to the ROI**. That is two physical artefacts
attached to the left forearm while the right hand aims the phone, at every capture, five times per
session under the Gryphon protocol. No document in the set walks this arrangement or costs it against
Principle 2.

**2.5 — `COLOUR:deltaE00, ref=adjacent`. Violates the document's own interdiction.**
§2.4's compiled program for Z01 uses `ref=adjacent` (adjacent unaffected tissue). `INTERFACE_SPEC`
§3.2's `PhotometricReferencer` contract says *"the reference must NEVER be skin, sclera-as-white-point,
teeth, or an intra-face ratio"*; §1.4 repeats it as a typed interdiction; `RECOMMENDED_STACK` §8 says
*"Never use skin… as the white reference."* Adjacent forearm tissue is skin. Group 3's own note
(*"The reference is either a co-located physical patch **or adjacent unaffected tissue**"*) contradicts
§3.2 three pages later. The flagship's compiled program is the instance.

**2.6 — `reacquire`. All three strategies break on this target.**

| Strategy (§7 priority order) | Break |
|---|---|
| (1) Pigmented-lesion anchor | Only if a mole exists — §2.3 |
| (2) Landmark-parametric ("40% elbow→wrist, 30° around") — *"probably the best practical answer today"* | Anchored on two MediaPipe joint-centre estimates whose repeatability is **unpublished by anyone** (the corpus's own G4: the most-deployed face landmarker on earth ships without a stability spec; the pose landmarker likewise). They are *interior joint centres*, not surface features, and their apparent position moves with forearm pronation/supination — the exact nuisance. Worse: `LONGITUDINAL_MEASUREMENT` §3 **row 22** records that skin displaces **4–12 mm relative to bone, pose-dependently and not randomly** (Leardini 2005), and names this *"the fatal class: an error term correlated with the pose used to normalise the capture."* A forearm patch is the canonical instance. **The recommended strategy anchors a skin target to bone through the one row of the nuisance table the corpus calls fatal.** |
| (3) DINOv2 patch nearest-neighbour | Bounded by the stack's own arithmetic at **~3 cm on a cropped forearm** — larger than the patch |

**2.7 — `FIELD:dic_displacement`. The load-bearing sentence is an untagged inference contradicted by a
sibling section.** DIC requires a stable high-contrast speckle field, brightness constancy, small
deformation, and no significant out-of-plane rotation. Across six weeks a forearm has hair regrowth,
tan/erythema change, a different pronation angle, a different illuminant, and possibly a different ISP.
`RECOMMENDED_STACK` §3 states: *"Classical keypoint density and match precision **on human skin
specifically has never been quantified** — REPEATABILITY / DENSITY ON SKIN: no published data found…
Skin is close to textureless; detectors fire on moles and hair and produce almost nothing in between."*
`INTERFACE_SPEC` §2.4 asserts the opposite, untagged, as the reason the flagship compiles cleanly.
Related: the corpus reads US 10,555,697's requirement of an **applied** *"unique surface pattern"* as
purely a patent-avoidance fact (*"2D DIC on unmarked skin appears outside it. Downgrade."*) and misses
that the claim limitation is also evidence about what the technique needs.

**2.8 — Per-user unbiased template. Unbudgeted, and its own correctness fix makes it quadratic.**
Reuter's design requires re-processing **every** timepoint against a running median whenever a new
timepoint arrives. On-device, in a browser, at session N that is N full pipeline runs and requires
retaining raw frames for all N sessions forever. `RECOMMENDED_STACK` §13 sizes storage at **3
photos/session**; §9 mandates **5** — the sizing understates by ~1.7× before the template's retention
requirement. And `OPEN_GAPS` G-9 identifies the circular-analysis defect (*"the per-user template is
not independent of the session being tested against it"*) and prescribes **leave-one-out template
construction**, which is N rebuilds per timepoint — **O(N²)** — described as *"an extra pass, not a new
algorithm"* and *"unimplemented and unmentioned anywhere in the corpus."* At N=40 sessions on a budget
Android in WASM, this is not an extra pass. No document costs it.

**2.9 — `decide`. Correctly refuses, for the entire life of this stack recommendation.**
`Uncertainty.provenance` is `'absent'` for every measurand until AXIS-R1 runs, and `assert_` refuses on
`'absent'`. This is the right behaviour and the honest one. It also means the flagship's user-visible
output, under the recommended architecture as specified, is `UncertaintyProvenanceAbsent` — a refusal —
for as long as the probe has not run. Nobody states that the flagship demo cannot show a number.

**2.10 — And the break policy will keep it refusing afterwards.** `SeriesBreakKind` includes `'os'`,
`'app'`, `'weights'`, `'lens'` and `'reference-patch-changepoint'`, and `assert_` refuses across an
unbridged break. iOS ships point releases roughly monthly. Physical camera hand-off happens *within a
session* on multi-camera phones — the corpus documents this itself. Time-to-detection at honest
retention is 51–86 days (§1.11). **Expected usable series length is shorter than expected
time-to-detection.** Composed honestly, the architecture answers almost no real user almost ever. That
may be the correct product — refusal is the differentiator that survives — but it is not the product
the documents describe, and no document composes these three facts.

**Net verdict on the flagship.** The path completes only when: a pigmented lesion happens to sit in or
near the patch; the user straps two physical references to their forearm; the datum problem is solved
by a component that does not exist yet; and the answer is a refusal until AXIS-R1 reports. Every other
branch either fails to type-check in the document declared normative, contradicts a sibling section, or
has never been costed. **The example the product leads with is the hardest thing in the corpus, and it
is graded the easiest.**

The example the stack *can* answer today is three rows below it in the same table: *"Is my left calf
bigger than my right?"* — graded ✓, *"cancels illuminant, focal length, distance, pose, time-of-day,
hydration, device simultaneously and exactly. Near-zero session variance."* No registration, no scale,
no photometric reference, no template, no cross-session anything. 18% of the (unreliable) question
corpus. It is buried and the flagship is on the cover.

---

## 3. Sources, single points of failure, and evidence hygiene

### 3.1 The provenance tags stop at the report layer

Tag counts across `reports/`: `LONGITUDINAL_MEASUREMENT` carries 6 `[inference]` and 15 `[paper]`;
`CAPABILITY_MATRIX` carries 39 `UNVERIFIED`. **`RECOMMENDED_STACK.md` carries exactly one `[inference]`
tag in 388 lines** — and that one is well-placed (the PCK→3 cm conversion). Meanwhile it asserts,
untagged: the shrinkage mechanism (§0.1), the co-location requirement's sufficiency (§8), the ISP
detector's efficacy (§8), the pores-do-the-work claim carried into `INTERFACE_SPEC` §2.4, and the
"verified" composition verdict (§15). The corpus's own convention is that provenance travels with the
claim. It stops precisely where the claim becomes a decision.

### 3.2 Claims resting on one source, a vendor, or a self-authored artefact

| Claim | Support | Load it carries |
|---|---|---|
| Gryphon N=5, 1/121 → 118/121 | One study, one commercial 3D scanner (Parker 2022) | Adoption item #4; the capture protocol |
| Mesh-vs-silhouette | One paper, one benchmark, one studio split, no weights, NC dataset | The first of "four calls that change the architecture" |
| Reference-patch ISP detector | Zero sources — explicitly *"no published work does this"* | Called the highest-value single idea on the surface |
| GHUM / MediaPipe weights Apache-2.0 | `[vendor model card]`; contradicted by the vendor's own page | The addressing layer of the entire stack |
| "97.7% scale-free", "87.2% 2D", "1.7% 3D", "11% 2.5D", "15.1% undetectable" | `question_corpus.py`, self-authored | Kills the mesh stack, demotes metric scale, opens the 2.5D workstream, sizes refusal |
| Enrolment budget size | *"a log-linear adaptation curve borrowed from speaker adaptation in ASR"* — the corpus flags this itself (`OPEN_GAPS` §10.4: *"That is a good analogy and it is an analogy"*) | The friction ladder's front-load |

### 3.3 Unadjudicated contradictions inside the decision set

1. **Scale: persist vs re-derive** — §1.2 above. Blocking.
2. **Photometric reference: skin allowed or forbidden** — §2.5 above. The flagship is the instance.
3. **Flash/no-flash.** `CAPTURE_FRICTION` §2 ranks **R2 first — *"R2 wins outright"*** — and R2's
   definition includes *"flash/no-flash pair"*. `RECOMMENDED_STACK` §8 rejects it: *"Flash/no-flash
   ambient subtraction on browser JPEGs — theatre"*, and §14 says the pair *turns a dormant Canfield
   claim live*. **The friction ladder's headline ordering rests on a rung rejected on two independent
   grounds in a sibling document, and the ladder was not revised.**
4. **k=3 vs k=5** — §1.6 above.
5. **Differentiator count.** The synthesis (§6) and `OPEN_GAPS` (§2) both say **3 survive, 3 survive
   reworded, 2 do not**. The brief this red team was handed says *"4 survive, 2 survive reworded, 2 do
   not survive."* The brief misstates its own corpus, in the direction of optimism.
6. **Corpus size.** `LONGITUDINAL_MEASUREMENT` §0.2 says *"21 of the 176 corpus questions"*; the script
   emits N=172. Small, and it shows the fractions are being quoted from memory rather than recomputed.

---

## 4. Load-bearing assumptions that remain unexamined

**4.1 That there is a user.** The corpus establishes median retention of 5.5 days and derives a hard
floor of 3.0 cm/month at that retention — 3× the design target, unreachable at any σ, forever. Every
other decision in the review scope is downstream of this and none of them cites it. The corpus asks
"how accurate can we be?" for 24,000 lines and asks "for whom, and will they be there?" once, in a
document the stack recommendation does not reference.

**4.2 That the question corpus is demand evidence.** It is 172 rows in a Python file with `prov =
"idiom"` on **164 of them** — hand-written plausible phrasings — plus 3 `reddit-idiom`, 2 `forum`,
1 `realself-idiom`, 2 `brief`. **~3.5% external grounding.** The `dim`, `scale`, `reach`, `cap` and
`snr` columns are hand-assigned by the same author. The fractions are arithmetically exact and
evidentially circular, and they are quoted throughout in the register of measured demand ("87.2% of
demand", "97.7% of the question corpus"). The `snr` column is the worst of it: D/M/U — *detectable /
marginal / undetectable* — was assigned before any σ existed anywhere, in a corpus whose central
finding is that no σ exists for anything. "15.1% must be refused" and "45.9% marginal" are guesses
about the quantity the corpus declares unknowable. Five architecture decisions rest on this file.

**4.3 That the card is metrologically adequate.** 10:1 measurand-to-ruler ratio, planar reference on a
curved subject at a different depth plane, and no error budget anywhere. §1.2.

**4.4 That the composed WASM stack fits.** §1.5. The corpus applied a size test to the option it
rejected and never to the one it chose.

**4.5 That within-session replicates are independent enough for √n.** §1.6. The corpus's own nuisance
table says the dominant terms are shared.

**4.6 That the expert-in-the-loop analogy transfers.** §1.9. CellProfiler works because a biologist
tunes it per assay. Nobody asked who does that job here.

**4.7 That FREEZE plus a strict break policy survives five years of device churn.** §2.10. Composing
FREEZE, `SeriesBreakKind`, and the retention curve gives an architecture that refuses almost always.
Defensible; undocumented.

**4.8 That a neutral patch can detect a semantics-keyed ISP.** §1.7.

**4.9 That "the same physical target" is well-defined on skin that slides 4–12 mm over bone.** Row 22
of the nuisance table is the deepest problem in the product and it appears in exactly one document. If
the target is defined on the skin and the datum is defined on the skeleton, the measurand is
pose-dependent by construction, and no registration algorithm fixes a definitional problem.

**4.10 That the shipped pipeline's own resolution is adequate. Thirteen reports and nobody read the
number.** `src/analysis/body.ts:46`: `WORKING_WIDTH = 320`. `bandWidth()` returns the **median of
integer row widths** — there is no sub-pixel estimation anywhere in the file. On a 320-px working
image, a subject filling the frame is roughly 4 mm of body per pixel, so one unit of band width is on
the order of **1 cm of circumference** — larger than the 0.62 cm SDC₉₅ the stack is designed to
achieve, and larger than a month of the effect it is designed to detect. Meanwhile the same reports
criticise MediaPipe SelfieMulticlass's 256×256 output as a quantisation floor worth several millimetres
(§4 "Limits"), and `INTERFACE_SPEC` specifies a per-texel uncertainty field, a UCUM type system and a
GUM uncertainty budget for values produced by taking a median of integers at 320 px. **The corpus
specifies the epistemology of a measurement it never counted the pixels of.** Whatever else happens,
count them.

---

## 5. What must be verified or measured before any engineering is committed

Ordered by what unblocks the most, and every one of these is days-to-weeks.

1. **Adjudicate persist-vs-re-derive scale, with numbers.** One arm of AXIS-R1: a caliper-measured
   rigid artefact, photographed at three standoffs × 10 sessions × 3 repeats. Compute σ(re-derived
   scale) per session and the drift of a persisted constant over the same span. Whichever is smaller
   wins, and the answer is not migratable later. **Blocking on `INTERFACE_SPEC` being normative.**
2. **Size the composed stack on the device floor.** Shipped bundle bytes, service-worker precache
   total, peak simultaneous WASM heap across ORT + MediaPipe + OpenCV, and wall-clock for one full
   flagship capture on the cheapest Android in the fleet and on iOS Safari. One day. It can invalidate
   §15 outright, and §2 already says it is unmeasured.
3. **Get the MediaPipe `.task` bundle licence in writing**, or replace the bundles. One email. Until
   then delete "verified" from §15 and mark Pose Landmarker and SelfieMulticlass YELLOW, consistent
   with MagicTouch on line 304.
4. **Run the corpus's own falsifiable moat test on the flagship, on a patch with no lesion.** 20
   re-captures over 6 weeks; measure centroid wander against region extent. `RECOMMENDED_STACK` §11
   already specifies it. If it fails without a mole, the flagship changes and so does the pitch.
5. **Measure the shared-variance fraction of within-session replicates.** Decides whether k buys √k or
   nothing, and therefore whether N=5 is the best trade in the corpus or the worst friction increase in
   it. Falls out of AXIS-R1 free.
6. **MediaPipe elbow/wrist landmark jitter under forearm pronation/supination.** Hours. It bounds the
   only re-acquisition strategy the stack calls practical.
7. **Reference-patch σ and the changepoint detector's false-alarm rate**, evaluated *against the break
   policy*. A detector with an unstated FPR wired to a series-invalidating action is a product risk,
   not a feature.
8. **Externally ground the question corpus.** 200 real queries from any source — support tickets,
   search logs, subreddit scrape, five user interviews — relabelled blind by someone who did not write
   the taxonomy, then re-run the fractions. A week. It either confirms or destroys five architecture
   decisions that are currently resting on hand-written idioms.
9. **Email the BMnet authors for Test-B numbers**, and for whether ABS is required to reproduce the
   result, before the mesh call is treated as settled.
10. **Count the pixels.** Achieved measurement resolution in cm of the shipped pipeline at
    `WORKING_WIDTH = 320`, and whether any sub-pixel edge estimate is possible at that working size.
    Hours, and it may be the cheapest σ reduction available anywhere.
11. **FTO on CPC G06T 7/33**, on a privileged track. The one class the core technique sits in is
    unsearched and the corpus says so.

---

## 6. Judgement: is the recommended stack the right bet?

**The components are right. The document is wrong about why, and wrong about when.**

Every individual selection — ONNX Runtime Web on WASM, OpenCV.js via the community fork, SAM 2.1-tiny,
DINOv2 ViT-S, MediaPipe, `colorjs.io`, in-repo statistics, no vendor SDK, no cloud sync, no SMPL — is
either the best available answer or the only permissive one, and the kill lists are excellent. The
licence *sourcing rule* (robotics, medical imaging and scientific computing ship permissive; vision
labs do not) is worth more than the audit rows and I would keep it. The four composition primitives are
the strongest finding in the corpus and I could not break any of them. Build-vs-buy is correct and
correctly reasoned: there is nothing to buy.

What I would change, in order:

**a) Demote the stack document from a decision to a shortlist, and run steps 1–3 and 5 of §5 first.**
`BROWNFIELD_LEVERAGE_MAP` §7.5 already says this — *"Then, and only then, adopt artefacts. Adopting it
before steps 1–4 produces better-looking numbers with no way to tell whether they mean anything"* — and
`RECOMMENDED_STACK` ignores its own sibling by putting a composition verdict in §15 and the probe at
#5 in §16. The probe is not step five. It is step one, and everything above it in §16 (schema,
provenance, durability, the gate) is uncontested work that does not need the stack decided.

**b) Delete the accuracy argument from the mesh call and keep the other four reasons.** The number is
studio-collected, mesh-labelled, in-domain-vs-out-of-domain, absolute-accuracy, and points at a method
that is SMPL-tainted, weightless and trained on a non-commercial dataset. The conclusion survives; this
support does not, and leading with it is exactly the failure the corpus was built to avoid.

**c) Change the flagship.** Lead with the contralateral pair — *"is my left calf bigger than my
right?"* — which the interface spec's own table grades ✓ with near-zero session variance because every
nuisance cancels within the frame. It needs no registration, no scale reference, no photometric patch,
no template, no cross-session correspondence, and it is answerable by the stack **today**. "Track this
exact patch of my left forearm" is conditional on a mole, requires a datum the components cannot
construct, sits on the fatal row of the nuisance table, and returns a refusal until AXIS-R1 reports.
Keep it as the ambition; stop putting it on the cover.

**d) Treat adherence as a stack input.** If τ < 17 days the product cannot detect its design target at
any σ, and the response is not a better estimator — it is a different measurand class. Same-day paired,
contralateral, event-based-before-trend-based. All three are already in the corpus; none is in §15.

**e) Cut N=5 to N=3 until the shared-variance fraction is measured**, matching
`LONGITUDINAL_MEASUREMENT` §8.3 and AXIS-R1, and fix the trimmed-mean arithmetic.

**f) Resolve the scale contradiction before writing the type.** Two documents, one of them normative,
give opposite answers to what each calls the most consequential decision in the product. That is not a
detail to settle in review.

**g) Downgrade the licence language.** One artefact, one download URL, one fetched licence, one date.
"Verified" is a strong word and it is currently doing work the evidence does not support on the
component the whole addressing layer depends on.

**The one-sentence answer.** *The recommended stack is the right set of parts and the wrong decision to
be making yet: three of the four "calls that change the architecture" rest on evidence that does not
support them in the direction claimed, the flagship example does not survive its own interface spec,
and the number that determines whether any of it matters — how many usable captures a real person
produces — is measurable in week one and appears nowhere in the document that chooses the stack.*

---

## 7. Where this review is weak

Stated so it gets the same treatment it gave.

- I verified eleven claims against primary sources; the corpus makes hundreds. Absence of a finding
  below the verified set is not evidence of soundness.
- My web-search budget was exhausted partway through, so several checks (Parker 2022 Gryphon, Reuter's
  ICC figures, the Mason & Katzmarzyk prevalence swing, arXiv:2601.06035, the Canfield claim
  constructions) were **not** independently confirmed and are taken on the corpus's word. Parker 2022
  in particular carries an adoption item and deserves a read.
- The bundle-size argument in §1.5 uses npm `unpackedSize`, which is an upper bound on what ships. The
  point stands — nobody measured the lower bound either — but do not quote 219 MB as the shipped
  figure.
- My pixel arithmetic in §4.10 assumes a subject filling most of the frame height and treats the
  width→circumference derivative as between 2.5 and π. The order of magnitude is robust; the exact
  centimetre figure needs the measurement in step 10 of §5, which is the point.
- §1.11 and §2.10 compose findings from three documents into a conclusion none of them states. That is
  the job, but it means the conclusion inherits three sets of assumptions, including one
  `[inference]`-tagged power calculation I checked for shape and not for every constant.
