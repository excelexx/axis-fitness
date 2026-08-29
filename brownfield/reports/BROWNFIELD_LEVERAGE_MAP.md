# Brownfield leverage map

**Written:** 2026-08-28. **Repo state:** `main` @ `c1942fe`.
**Inputs:** 13 capability dossiers (`../capabilities/`), 11 expansion axes and 6 personas
(`../expansion/`), 8 gap-fill passes (`../expansion/gapfill/`), the adjudicating synthesis
(`../expansion/MISSING_CATEGORIES_AND_SATURATION.md`), `../competitors/`, `../licenses/`,
`../patents/`, `../datasets/`, and the shipped code in `src/`.
**Sibling:** `OPEN_GAPS.md` — the residual. Read that one second and act on it first.

**Every number in this document is structured judgement, not measurement.** The rubric in §2
exists to make the judgement auditable and repeatable, not to make it objective. Nobody has
measured any of the twelve dimensions for any of these candidates; the corpus's single most
saturated finding is that the one dimension that matters most is unmeasured *by everyone,
including the clinical reference instrument*. A leverage score is therefore a compressed
argument. The argument is what to read; the number is an index into it.

---

## 0. The four sentences that matter

1. **About 55% of the eventual build is brownfieldable, and about 15% of the eventual risk
   is.** (§4.) Those two numbers diverging is the whole finding. The reusable parts and the
   dangerous parts are almost disjoint sets, and the danger is concentrated in exactly the
   layers where brownfield leverage is lowest: registration, radiometric provenance, the
   target address space, and the missing variance parameters.

2. **Roughly two-thirds of the brownfieldable value is published *method*, not importable
   *artefact*.** (§5.) Formula sheets, protocols, and classical algorithms — the TEM/SDC
   sheet, the FreeSurfer unbiased-template architecture, M3C2's level-of-detection, the
   Cavanagh-Rodgers arch index, Kabsch, the in-frame-relative-reference pattern, the closed
   ~20-generator measurement vocabulary. This is a *better* position than a model-shopping
   brownfield, because a method has no weights licence, no deprecation date, no telemetry, no
   version drift, and no egress. It is also why the leverage feels lower than it is when you
   count `package.json` entries.

3. **Four of the fourteen self-assessed scores handed to this pass are wrong, and three of
   the four are wrong in the same direction and for the same reason: the area was scored on
   its commoditised half.** (§6.) `compiler` 62 and `body` 55 and `capture` 55 each scored the
   part of the surface that is genuinely well-supplied while the load-bearing part of the same
   surface has no supply at all. `licences` 72 is wrong because it silently averages a
   thoroughly-verified licence audit with a patent surface where 12 named assignees and the
   one CPC class our core technique actually sits in were never searched.

4. **The single highest-leverage brownfield item in the corpus costs about three days and is
   not a model.** It is the schema: target identity, stationarity typing, and capture
   provenance (`../expansion/MISSING_CATEGORIES_AND_SATURATION.md` §1 item 1). It gates four
   capability areas, makes three separately-proposed drift-detection designs implementable,
   and makes the product's own flagship example representable. Nothing in the model landscape
   comes close to that ratio.

---

## 1. What "brownfieldable" is being measured against

A leverage score is meaningless without a denominator. Three different denominators are in
play across the corpus and they give wildly different answers, which is the main reason the
self-assessed scores disagree with the ones here.

| Denominator | Question it answers | Where it is honest | Where it misleads |
|---|---|---|---|
| **D1 — candidate supply** | "Are there existing things in this area?" | Triage, kill lists | Rewards well-populated areas regardless of whether the population is usable. This is what `body` 55 and `depth` 35 measure. |
| **D2 — engineering effort displaced** | "How much of the code we would otherwise write already exists, licence-clean, on our platform?" | Build planning | Says nothing about whether the assembled system works. |
| **D3 — residual risk retired** | "How much of what could kill the product does adopting this remove?" | Go/no-go | Brutal, and almost always much lower than D1 or D2. |

**This document scores D2 primarily and reports D3 separately and explicitly**, because
Principle 1 makes D3 the decision-relevant number and because the corpus repeatedly caught
itself scoring D1 (`../expansion/MISSING_CATEGORIES_AND_SATURATION.md` §4: *"Medium on
candidates, Low on what matters… Saturation on the wrong axis"*).

---

## 2. The rubric

Twelve dimensions, scored 0–5, weighted, summed, normalised to 0–100. Anchors below are the
scoring contract; a score without an anchor citation in the per-capability notes is not a
score, it is an opinion.

### 2.1 Weights, and why

| # | Dimension | Weight | Justification |
|---|---|---:|---|
| 1 | **Longitudinal repeatability evidence** | 18 | Principle 1. The product lives here. |
| 2 | **Commercial usability (code AND weights)** | 12 | Five independent instances of the permissive-repo/restrictive-weights trap (`../licenses/`, `../expansion/PACKAGE_ECOSYSTEM_SWEEP.md` §6). A non-commercial weight is a zero, not a discount. |
| 3 | **Mobile / browser feasibility** | 11 | The shipping target is a PWA. A server-GPU model displaces no effort. |
| 4 | **Downstream leverage** | 10 | How many other capability areas the item unblocks. |
| 5 | **Maturity & maintenance** | 9 | Includes the npm-publish-lag trap (`../expansion/PACKAGE_ECOSYSTEM_SWEEP.md` §1.5, §7). |
| 6 | **Capture convenience** | 9 | Principle 2. Turntables and 150-image rotations score 0. |
| 7 | **Integration difficulty** | 8 | Includes "must be re-implemented in TypeScript" as a real cost. |
| 8 | **Independent validation** | 7 | Vendor claims score 1 regardless of magnitude. |
| 9 | **Privacy / no-egress compatibility** | 6 | Cloud-only is disqualifying, not penalised. |
| 10 | **Absolute accuracy** | 4 | Deliberately low. A stable bias is fine. |
| 11 | **Vendor dependency** | 3 | Risk of a third party changing the measurand under us. |
| 12 | **Replaceability** | 3 | Cost of swapping it out after a year of user history exists. |

**Deliberate asymmetry:** absolute accuracy is weighted 4 and repeatability 18. Any scoring
scheme that does not do this will recommend the mesh stack, which
`../expansion/MISSING_CATEGORIES_AND_SATURATION.md` §3.5 adjudicates against on demand
grounds and the graphics persona adjudicates against on validity grounds.

### 2.2 Anchors

| Score | 1. Repeatability evidence | 2. Commercial usability | 3. Mobile/browser |
|---|---|---|---|
| 5 | Published test-retest/TEM/SDC under our capture regime | Permissive code *and* weights, verified by fetching the LICENSE | Ships a maintained browser build today, benchmarked |
| 4 | Published test-retest under a stricter regime, plausibly transferable | Permissive, verified, one unread AUP-by-reference | Browser build exists, unbenchmarked |
| 3 | Published for an adjacent instrument in the same modality | Permissive by badge, LICENSE not read | Native mobile only, first-party |
| 2 | Same-session or single-day only | Bespoke licence, commercially permissive on its face | Portable in principle, no port exists |
| 1 | Vendor claim with no protocol | Negotiable non-commercial (contact required) | Server-CPU, heavy |
| 0 | `REPEATABILITY: no published data found` | Non-commercial / AGPL / GPL / cloud-only | Server-GPU only |

The remaining nine dimensions use the obvious monotone reading of the same 0–5 ladder;
`0 = actively disqualifying`, `3 = acceptable`, `5 = free win`.

### 2.3 The rubric's own defect, stated up front

**Dimension 1 carries 18% of the weight and is very nearly constant at 0.** It reads 0 for
every mesh-recovery method, every depth model, every segmentation model, every 3DMM, every
face landmarker, every hair metric, every hand metric, and for Canfield VISIA — the clinical
instrument the product is implicitly benchmarked against
(`../expansion/MISSING_CATEGORIES_AND_SATURATION.md` §2.3, §5.7). It reads 3–4 in exactly
three places in the whole corpus: the clinical 3D-scanner anthropometry literature
(`../capabilities/body/BODY.md` §5.1), the Pohl & Farr digital-photography arch-height
protocol (`../capabilities/feet/FEET_AND_POSTURE.md` §3.12, ICC > 0.86, SEM < 0.009, two
separate days), and the Optishade flat-target phone colour work (ΔE00 0.5 across days,
`../expansion/gapfill/ISP_RADIOMETRIC_PROVENANCE.md`).

So the most heavily weighted axis is nearly uninformative, and all real discrimination comes
from the other eleven. **That is not a flaw to fix by re-weighting — it is the finding.** It
means no amount of candidate selection can buy longitudinal confidence, because the evidence
to select on does not exist. It has to be generated. See `OPEN_GAPS.md` §3.1.

---

## 3. Per-capability leverage, interrogated

Ranges, not points. Confidence is about the *reasoning*, not the number.

| Capability | Handed-down | **This pass** | Conf. | Verdict on the handed-down score |
|---|---:|---:|---|---|
| statistics | 80 | **78–86** | High | Confirmed |
| licences (code + weights) | — | **78–88** | High | — |
| patents / freedom to operate | — | **15–30** | Low | — |
| **licences, aggregate** | 72 | **45–60** | Med | **Overstated** — averages a solid audit with an unstarted one |
| segmentation | 58 | **55–68** | Med-High | Confirmed, marginally raised |
| compiler | 62 | **35–50** | High | **Overstated** — scored the commoditised half |
| capture — geometry & scale | — | **58–70** | Med-High | — |
| capture — radiometric (browser) | — | **15–28** | Med-High | — |
| **capture, aggregate (PWA target)** | 55 | **35–48** | Med-High | **Overstated** — the browser ceiling is architectural |
| body | 55 | **35–50** | High | **Overstated** — BEST MOBILE slot is empty by the dossier's own admission |
| registration — method | — | **55–68** | Med | — |
| registration — artefact | — | **12–25** | Med-High | — |
| **registration, aggregate** | 50 | **30–45** | Med-High | **Overstated**, but less badly than it looks — the method half is real |
| face | 40 | **35–48** | Med | Confirmed |
| skin | 35 | **28–40** | Med-High | Confirmed, marginally lowered |
| feet | — | **45–58** | Med | — |
| posture | — | **15–28** | Med-High | — |
| **feet + posture, aggregate** | 35 | **30–42** | Med | Confirmed as an aggregate; the aggregate hides a 2× split |
| depth / 3D | 35 | **30–42** | Med | Confirmed on leverage; **relevance downgraded** per §3.5 of the synthesis |
| hair | — | **28–42** | Med | — |
| hands | — | **22–38** | Med | — |
| **hair + hands, aggregate** | 55 | **28–40** | Med | **Overstated** — see §3.9 |
| vendors / competitors (as a *buy* option) | 25 | **15–28** | Med-High | Confirmed |
| datasets | 25 | **15–28** | High | Confirmed, marginally lowered |
| **NEW** — data durability & recovery | — | **80–92** | High | Not previously scored |
| **NEW** — readout / uncertainty communication | — | **50–65** | Med | Not previously scored |
| **NEW** — deformation analysis (geodesy) | — | **55–70** | Med | Not previously scored |
| **NEW** — biological-variation parameters | — | **0–8** | High | Not previously scored |
| **NEW** — human factors / safety / adherence | — | **20–35** | Med | Not previously scored |

### 3.1 statistics — **78–86**, high confidence. *Confirmed.*

The dossier's own framing is right and unusually honest: *"most of the value is methodology,
not software… the formula sheet in §3.1 is 100% brownfieldable from published method at zero
integration cost"* (`../capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md` §1). Four
independent axes converged on the same stack — G-theory ⊃ Gauge R&R ⊃ ICC, the D-study, RCV,
per-user LSC, event-vs-trend, anytime-valid testing — which is genuine saturation
(`../expansion/MISSING_CATEGORIES_AND_SATURATION.md` §1 item 2).

Scoring: repeatability-evidence 5 (the *methods* have decades of validation; this is the one
row where dimension 1 is not zero because the artefact being adopted is a formula, not an
estimator), commercial usability 5 (`simple-statistics` ISC, `@stdlib/stats-*` Apache-2.0,
`ml-regression-theil-sen` MIT, `d3-regression` BSD-3), mobile 5 (O(n log n) on a few hundred
points), downstream leverage 5, integration 4 (~400 lines of TypeScript to write in-repo),
independent validation 2 — **and this is the deduction that keeps it off 90**: nobody has
validated any JS statistics package against `statsmodels` to the decimal
(`../expansion/PACKAGE_ECOSYSTEM_SWEEP.md` §2, `REPEATABILITY: no published data found`), and
the only good Python ICC implementation, `pingouin`, is GPL-3.0 and unusable near shipped code.

**Held at the handed-down 80, with one caveat that matters more than the score.** Brownfielding
statistics gives you a fully-correct calculator with no numbers to put in it. Every σ in the
dossier is `[inference]`; `s_w` is unknown for every Axis metric; the EFLM/Westgard biological
variation databases have now been confirmed to contain **zero** anthropometric or skin
measurands (`../expansion/gapfill/BIOLOGICAL_VARIATION_PARAMETERS.md`) — a real negative, not
the earlier HTTP 403. The methods layer is 85% brownfielded; the parameters layer is 0%
brownfielded and cannot be. That split is the reason `OPEN_GAPS.md` ranks the in-house
repeatability probe above every other item.

One thing this pass *raises* the ceiling with: the geodesy gap-fill supplies a
minimal-detectable-deformation formula (Velsink 2015 eq. 46, λ₀ = 17.075 at q=1, α=0.1%,
power 80%) that yields a smallest-detectable-change **at design time from capture geometry
alone, with no pilot data**. That is the only route found anywhere to a defensible number
before the probe runs, and it is free method.

### 3.2 licences — **78–88** on code and weights, **15–30** on patents, **45–60** aggregate. *Handed-down 72 overstated.*

Splitting these is not pedantry; they have opposite evidential status.

**Code and weights: 78–88, high confidence.** `../licenses/VERIFIED_LICENSES.md` is
first-hand — 14 repository LICENSE files and 10 Hugging Face weights tags fetched directly
by `probes/verify-licenses.sh`. Five independent instances of the permissive-repo/
restrictive-weights trap were found and generalised into a *sourcing rule*: academic and
industrial **vision** labs ship restrictive licences; robotics (SymForce, Theseus), medical
imaging (ANTs, ITK, elastix) and scientific computing (OpenCV, Mitsuba, geomstats) ship
permissive ones (`../expansion/MISSING_CATEGORIES_AND_SATURATION.md` §2.10). A rule that
predicts licence status from provenance is worth more than any individual audit row, and it
happens to point at the classical, more-repeatable formulations anyway. Two further traps
were caught that a badge-reading pass would have shipped: `colour-checker-detection` is
BSD-3 but its YOLOv8 path is AGPL by the maintainers' own README, and Deformetrica's
`LICENSE.txt` reads INRIA Non-Commercial while its own GitLab page badges MIT
(`../expansion/gapfill/DEFORMATION_ANALYSIS_AND_CITATION_CHAINS.md`) — the sixth instance of
the pattern and the first where the badge itself is wrong.

**Patents: 15–30, low confidence.** The freedom-to-operate survey read claim 1 verbatim for
17 patents and produced two genuinely load-bearing results — ARANZ's claims all require
transmission to a remote server, so zero-egress is *categorically outside* them; and
Canfield's US sibling **US9996923B2** replaces EP3286695B1's "differ in imaging modality"
with "differ in at least one of **a time**, a device, a field of view, a scale, an
illumination and a modality," which two RGB photos taken weeks apart satisfy by definition.
The corpus's escape hatch was EP-only. That is a live claim against the product's core
motion in the US, expiring 2036-08-03. Against that: CPC **G06T 7/33** (image registration) —
where our core technique actually sits — **was not searched at all**; nor A61B 5/107,
G06T 7/0012, G16H 30/40, A45D 44/005. Twelve named assignees including Apple and Google were
never searched. Hair, foot and face got triage only, zero claim-1 reads. Every expiry date in
the report is unreliable (two ARANZ patents sharing a 2005 priority show anticipated expiries
four years apart, unresolved).

**Aggregate 45–60, medium confidence.** The handed-down 72 is defensible only if you score
licences and ignore patents. Note also the operational hazard the FTO pass flags: documented
knowledge of patents is an element of willful and induced infringement, so the file itself
creates exposure and should be routed to counsel on a privileged track rather than circulated.

### 3.3 segmentation — **55–68**, medium-high confidence. *Confirmed, marginally raised.*

The strongest genuinely-importable-artefact position in the corpus. SAM 2.1 is Apache-2.0 on
**both** code and weights (verified first-hand), MediaPipe SelfieMulticlass is Apache-2.0 and
runs in WASM in-browser today, DINOv2 is Apache-2.0 both halves, MobileSAM is Apache-2.0 with
multiple working browser ports. The recommended composed pipeline
(`../capabilities/segmentation/SEGMENTATION_AND_CORRESPONDENCE.md` §4) is entirely
Apache-2.0, entirely on-device, and ships as a PWA today. That is a real free win and it
deserves more than 58.

Three deductions hold it below 70. **(a)** The structural result from three independent
reinventions — CellProfiler, QuPath, PlantCV — is that *the measurement algebra generalises
and segmentation never does*; every shipped analogue pairs a generic measurement library with
per-assay hand-tuned identification (`../expansion/MISSING_CATEGORIES_AND_SATURATION.md`
§2.8, §6 differentiator 2). So the brownfielded artefact is the easy half of its own layer.
**(b)** The 256×256 quantisation floor of SelfieMulticlass is several millimetres of apparent
limb width per output pixel on a 1080-wide capture — comparable to the entire effect size for
"are my calves getting bigger." **(c)** Dimension 1 is a flat 0: a systematic arXiv search for
test-retest in body segmentation returned only medical imaging and one dairy-cattle paper.

Kill-list quality here is high and worth preserving: Sapiens (the best human model available)
is CC-BY-NC on weights *and* its v2 licence prohibits "biometric processing"; FastSAM and
anything Ultralytics is AGPL; SuperPoint/SuperGlue are Magic Leap non-commercial and
LightGlue's Apache-2.0 does not launder them.

### 3.4 compiler — **35–50**, high confidence. *Handed-down 62 overstated.*

This is the clearest case of scoring the commoditised half. The dossier's own adversarial
section concedes the mechanism outright: VisProg (CVPR 2023 best paper), ViperGPT,
JSON-Schema-constrained decoding as a *stable web platform API* in Chrome 148, three mature
OSS implementations, and CellProfiler's catalogue architecture in production since 2005 under
BSD-3. So the parser and plan-emission layer is **80–90% brownfieldable** — and worth almost
nothing, because differentiator #1 does not survive adjudication
(`../expansion/MISSING_CATEGORIES_AND_SATURATION.md` §6).

What survives is the layer underneath, and its brownfield leverage is near zero:

| Sub-layer | Brownfield | Evidence |
|---|---:|---|
| NL → constrained JSON plan | 80–90% | Chrome 148 `responseConstraint`; WebLLM+XGrammar; existing `src/goals/parser.ts` |
| Noun space (anatomy ontology) | 60–70% | UBERON CC-BY. SNOMED CT rejected on licence — its own terms charge extra for "web applications and browsers," which is precisely and only what we are |
| Verb space (measurement procedures) | 40% | ISO 7250-1 / 8559-1 purchasable for a few hundred pounds — the single best value in the survey |
| **Noun→verb bridge (the metric catalogue)** | **~0%** | Nothing maps `UBERON:0001519` to "circumference at maximal girth, perpendicular to the long axis, from a frontal silhouette with known scale." A few hundred rows, authored by us |
| **Target address space + grounding** | **10–15%** | PACO excludes humans. Partonomy excludes humans. Human-parsing datasets are ~20 coarse classes. Best-in-world steerable pointing: Molmo **39.0** vs human **86.3** |
| **Frozen, versioned, replayable contract** | **~0%** | Nothing in VisProg, ViperGPT, CellProfiler-driven-by-an-LLM or any tool-calling API has a concept of *the same physical target across time* |

Weighting by where the product's value actually sits gives 35–50, not 62. The corollary is
strategic and worth stating: **the low brownfield score here is good news.** The two
sub-layers with no supply are precisely the two the compiler dossier identifies as the moat,
and their absence from the prior art is what makes them a moat.

### 3.5 capture — **58–70** geometric, **15–28** radiometric on browser, **35–48** aggregate. *Handed-down 55 overstated for the PWA target.*

**Geometric and scale capture: 58–70.** Genuinely good. The ISO/IEC 7810 ID-1 card is a
physical constant with worldwide consistency and needs no library. `US8428392B1` (reference
object with non-negligible thickness, homography from four point-pairs) **lapsed for
non-payment in 2017** — free, directly applicable technology. OpenCV.js via
`@techstark/opencv-js` (Apache-2.0, tracking OpenCV 5.x, published 2026-06-24 — note the
official `opencv-wasm` npm channel is dead at 2021-01-15) ships `solvePnP`,
`calibrateCamera`, Hough circles and contour analysis in WASM. SIFT's patent expired in 2020
and it now ships in the main `features2d` module with no encumbrance. ARKit LiDAR, ARCore
Depth and Apple Vision are free OS APIs with zero model-licensing exposure. Pre-capture
quality gating has four independent fields converging on the same primitive
(`../expansion/MISSING_CATEGORIES_AND_SATURATION.md` §2.4) and the classical answer —
Laplacian variance plus exposure histogram — is both free and, per
`../expansion/PACKAGE_ECOSYSTEM_SWEEP.md` §10, *better* than the learned alternative, since
no maintained JS BRISQUE or NIQE exists to port.

**Radiometric capture on the browser: 15–28, and this is the number that pulls the aggregate
down.** The camera persona established that the browser ceiling is **spec-level, not
implementation-level**: W3C Media Capture and Streams explicitly declines to define a
canonical binary form for track data, and the Image Capture API's `PhotoSettings` exposes
only `redEyeReduction`, `imageHeight`, `imageWidth`, `fillLightMode` — no RAW, no
processing-bypass. This is not a gap Chromium will close. The ISP gap-fill hardens it
further: iOS Safari offers *zero* photometric control (`getCapabilities` omits even zoom and
torch in WKWebView), so flash/no-flash differencing on browser JPEGs is theatre because the
data is non-linear and exposure is not locked. And the ceiling with an in-frame card is not
elimination: a global linear CCM leaves ΔE00 **3.46–4.14** on faces against a ΔE < 2 clinical
line; region-specific CCM gets to 2.23–2.68; two independent domains agree that a linear
in-frame CCM removes **61–74%** of photometric nuisance, so budget two-thirds, not all.

**Aggregate 35–48 for the current PWA target.** The handed-down 55 is roughly right for a
*native* build and roughly 10–15 points too high for the browser. Recording that split is the
point: it converts "which API do we call" into an architecture decision with a stated cost.

One item here is high-leverage and entirely unbrownfieldable because nobody has done it: the
ISP pass proposes using the reference patch's **own trajectory as an ISP-change detector** —
the patch is physically constant, so any unexplained step is an OS update, a camera hand-off,
or a new learned prior; changepoint-detect on the reference series and *segment* the user's
trend at the step. No published work does this. It is the only defence found against silent
OS-update photometric drift.

### 3.6 body — **35–50**, high confidence. *Handed-down 55 overstated.*

`../capabilities/body/BODY.md` §4 says the quiet part in its own voice: **"BEST MOBILE /
ON-DEVICE — Nothing off the shelf. This slot is genuinely empty and I will not fill it with a
guess."** Every estimator in the candidate table is a server-GPU model. Dimension 3 weighs 11
and reads 0 for the entire estimator half of the surface.

What is genuinely brownfielded, and it is real: the licensing gate opened in 2026. **Anny**
(NAVER) is Apache-2.0 code with **CC0-1.0** MakeHuman-derived assets; **MHR** (Meta) is
Apache-2.0 on both halves; **SOMA** (NVIDIA) is Apache-2.0; **GEM** ships under the NVIDIA
Open Model License with commercial use permitted; **SAM 3D Body** under the SAM License. That
composition did not exist 18 months ago and it fully declines the SMPL trap (SMPL/SMPL-X/
STAR/SUPR/SKEL all non-commercial with a viral training clause; Epic acquired Meshcapade,
closed April 2026). ANSUR II is US-Government public release and is a free population prior.

What is not brownfielded, and it is most of the value:

- The recommended architecture is **direct silhouette regression in the BMnet style**, not
  mesh-then-measure — 31.9 mm waist MAE single-view versus 53–108 mm for HMR-family methods
  on BodyM. BMnet released **no weights**, and BodyM is CC BY-NC 4.0, so the winning method
  is a paper we must reimplement and a dataset we cannot train on.
- Zero repeatability for any candidate. The only real TEM numbers in the surface come from
  clinical 3D-scanner studies of *kiosks and phone apps*, not research models.
- The dominant error term is measurement-site localisation, which the dossier explicitly
  hands to `../capabilities/registration/` (§7 item 4: *"this is the highest-value open
  problem on this surface and it belongs to registration"*).
- Regression-to-the-mean in learned shape estimators is an attenuation *of the trend* that
  gets worse exactly when the user is succeeding, and nobody has quantified the
  estimated-change-vs-true-change slope — which, not MAE, is the right primary metric.

Add the demand adjudication (87.2% of the question corpus is answerable in 2D, 1.7% needs
true 3D, 97.7% is scale-free or self-normalisable) and the honest score is 35–50 with the
mesh half deprioritised rather than adopted.

### 3.7 registration — **55–68** method, **12–25** artefact, **30–45** aggregate. *Handed-down 50 overstated, but the method half is real.*

`../capabilities/registration/LONGITUDINAL_CORRESPONDENCE.md` §4: **"BEST MONOLITHIC — none
exists, and that is the finding."** The nearest monolith needs a room. That is a 0 on
artefact supply for the capability the corpus itself names as where the accuracy budget lives.

**Method: 55–68, and better than the corpus credited before the geodesy pass.** All of the
following are free, licence-clean published method with no weights and no vendor:

- The FreeSurfer **unbiased within-subject template** architecture (Reuter 2012), with the
  crucial negative result that processing timepoints independently injects a *directional*
  bias masquerading as real change — asymmetric initialisation produced significant spurious
  change at p < 0.001; symmetric processing removed it, ICC 0.853 → 0.927. This is the one
  nuisance in the dossier's 18-row table that existing technology solves *completely and for
  free, by architecture*. Not fixing it is indefensible.
- **elastix / ITK** — Apache-2.0, and `@itk-wasm/elastix` is a genuine maintained WebAssembly
  build with a browser demo. This is the only serious medical-image-registration toolkit with
  a confirmed client-side execution story.
- **Kabsch/Procrustes** via `ml-matrix` SVD: ~15 lines, exact, unit-testable against
  `vegan::procrustes`. No package exists and none is needed.
- **M3C2 and its level-of-detection**: `LoD95%(d) = ±(1.96·√(σ₁²/n₁ + σ₂²/n₂) + reg)`,
  reference implementation `py4dgeo` MIT (v1.2.0, 2026-06-24). Lague's own numbers are the
  cheapest large win in the corpus: per-point σ of 1.41 mm becomes a **0.33 mm** detection
  limit purely by averaging over ~100 points in a normal-oriented cylinder. *Measure a patch,
  not a point.*
- **Velsink's minimal detectable deformation** and the datum-defect framing: "did it move" is
  undefined until you name the reference frame. The four standard ISAK waist sites are
  literally four S-bases for the same quantity — which converts the corpus's 23–55%
  prevalence-swing finding from a measurement problem into a schema problem with a known fix.
- **Varifold data-attachment** (Charon & Trouvé eq. 6 + Cauchy-Binet kernel): ~30 lines,
  O(n·m), differentiable, no dependency, no licence. Use varifolds not currents — oriented
  currents cancel on folded or apposed skin and can report zero distance for real change.

**Artefact: 12–25.** No licence-clean canonical body surface exists (G5). SMPL topology is the
de facto standard *and* is non-commercial with a viral training clause, and four separate
candidates silently depend on it as a coordinate system, not just a shape model. DensePose is
frozen since March 2021 and its error has never been expressed in centimetres — GPS/GPSm are
kernel-weighted similarity scores in units that do not convert. DiffusionNet is abandoned
*and* worse than useless (31.6 mm mean, 12% within 10 mm). TEASER++ is MIT and the right
global-registration answer in principle, but its own authors name keypoint quality as the
binding constraint even on textured indoor scenes, and bare skin has no distinctive geometric
keypoints — which is why the geodesy pass recommends landmark-based global registration
(Umeyama + RANSAC over MediaPipe landmarks, ~100–200 lines, browser-capable) instead.

The evidential floor is what forces the aggregate down: the entire published record for
putting the same physical point back in the same place across weeks is **34 lesions in 3
subjects**, on a 60-camera rig, and it fell from 94% to 70% across two consecutive 15-day
intervals from reflections and one unusual pose. That is ε(t) moving with nuisance, observed
in the wild, on studio hardware.

### 3.8 face — **35–48**, medium confidence. *Handed-down 40 confirmed.*

MediaPipe Face Landmarker is a genuine ADOPT: Apache-2.0 on code and model, browser-WASM
native, 478 3D landmarks plus 52 blendshapes plus a face transform matrix, actively pushed.
FLAME 2023 "Open" is CC-BY-4.0 with commercial use allowed (though the gated download was
never completed and the shipped LICENSE never read — G6, and it is the highest
value-per-hour verification task in that dossier). ARKit `ARFaceAnchor` is free metric
geometry on TrueDepth hardware.

Held at ~40 by four hard limits, none of which better model selection touches: the ~30%
apparent nasal-width increase at 12 inches versus essentially none at 5 feet makes
camera-to-face distance a *drifting, user-behaviour-driven* bias, i.e. the fatal case;
identity/expression entanglement is a formally demonstrated property of the 3DMM model class,
not a training-data problem; there is no published test-retest for 3DMM identity parameters
from anyone; and — the finding that reframes the whole surface — **there is no published
test-retest for MediaPipe Face Landmarker itself**, despite it being the most-deployed face
landmarker on earth and the ADOPT-tier backbone of this recommendation. The dossier's own
conclusion is the right one and it is a UX conclusion, not a model one: the highest-leverage
intervention available is a distance-and-pose-locking capture UI built from the ADOPT-tier
capabilities already listed.

### 3.9 skin — **28–40**, medium-high confidence. *Handed-down 35 confirmed, marginally lowered.*

The clearest "our own shipped code beats the open landscape" result in the corpus.
`../capabilities/skin/SKIN.md` §4: **"BEST OPEN SELF-HOSTED: none found at ADOPT quality"** —
everything in the open acne/wrinkle/pore code landscape is unlicensed, sub-16-star, abandoned
research code, "genuinely worse than what we have shipped." Every commercial SDK (Perfect
Corp, Haut.AI, Revieve, Orbo, ModiFace, Skinive, Meitu) is disqualified by mandatory cloud
egress of face imagery, not by capability. VISIA and Antera 3D are studio hardware.

Real free wins do exist and should be taken: `colorjs.io` (MIT, written by the CSS Color 4
spec editors) gives spec-grade ΔE00, gamut mapping and CAT02/CAT16 chromatic adaptation;
the ITA° calculation is closed-form; CIEDE2000 perceptibility and acceptability thresholds
from dentistry give a free perceptibility gate.

Lowered slightly because the ISP gap-fill removed a mitigation the surface was implicitly
counting on. Three findings bite: **(a)** the reference must be **co-located and
luminance-matched** with the ROI, not lying in the frame corner, because Apple ISP patents
specify spatially varying tone-curve LUTs and CCMs at ~128 px grid spacing — region-specific
CCM beat global CCM by a further 35–36%. **(b)** Never use skin or an intra-face ratio as the
reference: three granted patents describe AWB using facial skin, eyeball white and teeth as
the illuminant reference, and Google states Pixel "Frequent Faces" *learns* auto-white-balance
from the user's most-photographed faces — a per-user, time-varying transform that partially
cancels the exact signal we measure. **(c)** Uncalibrated smartphone-versus-DSLR facial skin
colour across 965 subjects: mean ΔE00 **10.63**, and **no device pair achieved ΔE < 2**.
Against that, the personalised-calibration discount is the longitudinal case's free win —
anaemia estimation went from ±2.4 g/dL generic to ±0.92 g/dL personalised, ~2.6×, and our
product gets that by construction.

### 3.10 feet — **45–58**; posture — **15–28**; aggregate **30–42**. *Handed-down 35 confirmed as an aggregate that hides a 2× split.*

**Feet are the best-evidenced surface in the entire corpus** and the score should say so.
Pohl & Farr's digital-photography arch-height protocol is one of only three places where
dimension 1 is non-zero: **ICC > 0.86, SEM < 0.009, across two separate days**. The
Cavanagh-Rodgers Arch Index, Chippaux-Smirak and Staheli are paper-only formulas —
100% brownfieldable at zero integration cost, no licence, no weights. And the pes-planus
photogrammetry result is a clean empirical demonstration of Principle 1: a mean +10.1°
systematic bias against the clinical gold standard alongside ICC ≥ 0.9 reproducibility. Bias
and repeatability are independent axes, exactly as the brief asserts.

**Posture is the worst.** The craniovertebral angle's own published MDC is ~5°, the same
order as the clinical effect it exists to detect — and that is the *best case*, from
marker-assisted measurement by two trained physiotherapists. OpenCap's upper-body RMSE is
**36.7°** against 5.45° for the lower body; Theia3D's transverse-plane RMSD reaches **20.6°**.
Those are exactly the axes "rib flare," shoulder asymmetry and thoracic rotation live on. No
surveyed pose model exposes a C7 spinous-process landmark, and FPI-6 and navicular drop need
palpation a photo cannot substitute for. This is a structural monocular limitation, not a
data gap.

The aggregate of 35 is arithmetically fine and analytically useless. Split it.

### 3.11 depth / 3D — **30–42**, medium confidence. *Handed-down 35 confirmed on leverage; relevance downgraded.*

Ten models catalogued; **none publishes repeatability**; none was evaluated at 40 cm on human
skin; all training data is room- or object-scale. The licence cliff is sharp and easy to trip:
Depth Anything V2 **Small** is Apache-2.0, **Base and Large are CC-BY-NC-4.0**; UniDepth v2 is
CC-BY-NC; DUSt3R and MASt3R are CC-BY-NC-SA; Depth Pro is `apple-amlr`; Metric3D v2's weights
status is left genuinely ambiguous by its own README and needs an email, not more searching.
ICON, ECON, PSHuman and SiTH are all SMPL-X dependency traps behind permissive top-level code.
CGAL is GPL-3.0 and libigl's browser story is, in the dossier's own words, worst-in-class.

What *is* free and good: ARKit LiDAR `sceneDepth` (device-gated, native-only, no licence
question at all, and its bias is a fixed sensor property rather than a user-behaviour one —
the FINE case), Open3D (MIT), trimesh (MIT), COLMAP (BSD) as an offline ground-truth harness.

The score is right; the **relevance** is what changed. Deprioritising the mesh stack
simultaneously defuses the graphics persona's project-threatening validity criticism,
declines the SMPL trap, avoids GHUM's own model card excluding "applications requiring metric
accurate depth," and defers the derived-geometry artefact that triggers BIPA-style statutes
and the EU AI Act. Four independent reasons, one call.

**But open a 2.5D surface-normals workstream.** It is 11% of the question corpus — wrinkle
depth, atrophic scar relief, plaque scaling, pore texture — it needs surface normals rather
than a mesh, and it has **no taxonomy entry at all**. Display photometric stereo (the phone
screen as a programmable area light, ~2 s of user time, no accessory), near-field photometric
stereo, deflectometry, and ISO 25178 areal surface-texture parameters are the named
brownfield here. This is the largest unclaimed capability area in the corpus.

### 3.12 hair — **28–42**; hands — **22–38**; aggregate **28–40**. *Handed-down 55 substantially overstated.*

MediaPipe Hair Segmenter is free, Apache-2.0 and fast — and it is the least load-bearing part
of the surface. The dossier's own longitudinal verdict is that the dominant error term is
**not** segmentation, it is registration confounded by styling, and that the bias "actively
drifts with every haircut, hair-wash, and change in overhead-vs-frontal lighting" — the fatal
case explicitly.

The hair gap-fill then removed most of what remained. The 40%-of-demand hypothesis does not
survive: skin demand exceeds hair by 5–15× on market spend (anti-aging $55–91B and acne
$6.4–12.8B versus hair loss $3.1–5.5B) and ~8× on subreddit population (~5,000,000 versus
~615,000). **The vertex — the region the entire hair-loss market is about — has no validated
solo self-capture protocol anywhere in the clinical, commercial or academic literature**; even
the $10k+ clinical stereotactic rig pays a human to re-create hairstyle by eye. Zero of ten
consumer hair-tracking apps use an in-frame physical scale reference. The 19.6–22% inter-method
%CV is *same-photo algorithmic disagreement* — a floor, not a real-world estimate. The one
promising registration mechanism (TrichoLAB's anatomical-landmark "Virtual Tattoo," claimed
±1–3 mm) has no independent validation located.

Hands are worse on supply: **no permissively-licensed parametric hand mesh model exists at
all** — every MANO-topology method inherits the non-commercial licence — and there is no
published repeatability for any monocular hand girth or volume pipeline against water
displacement or perometry, only the clinical instrument's own ICC 0.98–0.99 as an upper bound.
No published jitter characterisation exists for MediaPipe Hand Landmarker or Apple Vision hand
pose either.

55 is not supportable. 28–40.

### 3.13 vendors / competitors — **15–28** as a buy option, medium-high confidence. *Handed-down 25 confirmed.*

As a *build-vs-buy* answer the leverage is close to zero: Bodygram and 3DLOOK are cloud;
every skin SDK is cloud; eKare, Swift Medical and Tissue Analytics are cloud with fully
sales-gated pricing and no published SDK terms; no foot vendor is licensable; Perfect Corp's
headline "95% test-retest reliability" has an undisclosed protocol and was not independently
verifiable. ARANZ Silhouette is the one genuine partial counterexample — SilhouetteMobile and
SilhouetteConnect ship real offline capture and charting — and it is also the vendor whose
patent family our zero-egress architecture is categorically outside, which is a pleasing
symmetry and an argument for never shipping cloud sync.

As an *evidence source* the leverage is much higher than 25, and the corpus should stop
conflating the two. Size Stream MeThreeSixty gives an on-device architectural analogue with
independent precision numbers (WC/HC 0.5–1.9 cm, ICC ≥ 0.93); ARANZ publishes a phantom-model
accuracy study; LymphaTech gives ICC ≥ 0.99 against a perometer. Coverage was downgraded to
Low-Medium for good reason: a live 2026 mobile-facial-capture validation study against
VISIA-CR (JMIR e64764 / PMID 41604623) was surfaced only in the synthesis pass and **still
could not be read in full after two independent passes and four access routes**. It remains
the single highest-value unread document in the corpus.

### 3.14 datasets — **15–28**, high confidence. *Handed-down 25 confirmed, marginally lowered.*

One definitive finding governs the score: **no public dataset supports a test-retest study,
for any body region.** Every set is single-session. Foot has essentially no public dataset at
all. BodyM is CC BY-NC; HBW, 3DBodyTex, AGORA and BEDLAM are research-only; AGORA additionally
stacks SMPL-X's non-commercial licence under commercial scan-vendor terms; CAESAR is paid;
ISIC's per-image licence heterogeneity makes "ISIC is free" unsafe as a blanket claim. ANSUR II
is the one genuinely free asset (US Government, approved for public release) and it is a
population prior, not training data.

The required study design is specified and cheap — **≥30 subjects × ≥5 within-session repeats
× ≥2 same-day sessions with full repositioning** — which is the point: the dataset gap is not
a sourcing problem, it is a work item.

### 3.15 New rows this pass adds

**Data durability & recovery — 80–92, high confidence.** The highest brownfield score in the
document and currently at 0% adoption. Everything needed is a platform API or a UX pattern:
`navigator.storage.persist()`, `navigator.storage.estimate()`, Blob + `<a download>` +
`<input type=file>` for encrypted export/import (works on every target including iOS Safari,
unlike the File System Access API which does not exist there). One correction the gap-fill
forces: the fix is **not** "just call `persist()`." WebKit bug 209563 (status NEW, last
activity 2025-07-24) has an on-the-record engineer confirming Home-Screen-installed web apps
are exempt from the 7-day ITP wipe, *and* a separate still-open report that `persist()` does
not reliably stop the wipe in a plain Safari tab. Home Screen installation is the only
source-confirmed mitigation and must be a hard onboarding gate. Add a locally-generated
recovery code with a forced "where did you save it" acknowledgement — only 14.8% of E2EE
users save a second copy, and ~12% falsely believe the provider can restore access.

**Readout / uncertainty communication — 50–65, medium confidence.** The encoding question is
empirical and has published answers, which makes it brownfieldable method: hypothetical
outcome plots, quantile dotplots, density plots and probability bars have been compared
head-to-head; adding means to uncertainty visualisations causes small *biasing* effects; 95%
CIs are misbelieved to capture replication 95% of the time when the true rate is 83.4%; ~29%
of the US population has low numeracy and ~40% inadequate graph literacy. What is not
brownfieldable is the copy, the refusal templates, and the three-threshold logic
(statistically detectable / perceptible / communicable without being misread).

**Deformation analysis (geodesy) — 55–70, medium confidence.** Newly opened and it is real
method brownfield: minimal detectable deformation at design time, S-basis/datum-defect
formalism, subset-hypothesis testing over curated C-matrices (Velsink proves per-coordinate
data snooping is *not* the uniformly most powerful test whenever more than one site moved —
our normal case), the variance-ratio F-test as an admission gate (~20 lines), the
singular-cofactor regularisation `Q_d' = Q_d + E₂·Q_t·E₂*` (~5 lines, makes everything
S-invariant). `py4dgeo` is MIT with no model weights. Held below 70 because there is no WASM
or browser build of anything here, M3C2-EP's exact equations remain unread (ScienceDirect
403'd every route including Unpaywall's own OA link), and Deformetrica is killed on licence.
Notable and slightly damning: Reuter 2012 has 2,498 forward citations and **every one of the
top 25 topics is a brain topic**; Freeborough & Fox 1997 has 391 and its only non-brain top-20
entry is n=3. Fourteen and twenty-nine years, zero transfer out of neuroimaging.

**Biological-variation parameters — 0–8, high confidence.** There is nothing to brownfield.
The EFLM/Westgard databases are confirmed to contain zero anthropometric or skin measurands.
No day-to-day CV exists anywhere — clinical reference instruments included — for erythema or
melanin index on a fixed skin site, for phototrichogram hair counts, for scalp shed count, or
for periorbital puffiness amplitude by any instrument. Postprandial waist magnitude is
mechanism-confirmed across two independent passes and its size has never been published. What
*can* be borrowed is heterogeneous and must be assembled by hand: intra-observer circumference
TEM 0.09–1.24 cm from kinanthropometry, optoelectronic leg-volume CV_A 0.5–0.7%, overnight
neck-circumference shift (mean +0.20 cm but SD **1.71 cm** — between-subject spread exceeding
the population mean, which is itself the argument against subtracting literature offsets).

**Human factors / safety / adherence — 20–35, medium confidence.** The evidence is
brownfieldable, the design is not. Median retention across 8 unguided remote digital-health
studies with >100,000 participants is **5.5 days**; fitness-app day-30 retention averages
3–4%. Against the corpus's own D-study (n=39 daily over 38 days, or n=11 weekly over 70 days,
to detect 1 cm/month waist change at σ=0.8 cm), most users never reach the detection point.
The randomised harm evidence is real and population-specific. And there is no design
literature at all on refusal UX for self-measurement — every system surveyed is built to
always emit output.

---

## 4. The headline answer

### 4.1 Effort displaced (D2): **~55%, range 45–65%**

Decomposed by pipeline layer rather than by capability, because the capability decomposition
is the wrong factorisation — the question-space axis found six measurement primitives cover
84% of demand and nine cover 91%, cutting across every surface boundary.

| # | Layer | Share of eventual build | Brownfield | Contribution | Basis |
|---|---|---:|---:|---:|---|
| 1 | App shell, storage, crypto, PWA, offline | 10% | 90% | 9.0 | `idb` ISC, WebCrypto, platform APIs; already built in `src/` |
| 2 | Capture acquisition + quality gating | 12% | 65% | 7.8 | getUserMedia, OpenCV.js Laplacian/histogram, ID-1 card, OFIQ component list |
| 3 | Radiometric normalisation | 6% | 25% | 1.5 | Spec-level browser ceiling; in-frame CCM removes 61–74%, not 100% |
| 4 | Segmentation / region extraction | 10% | 75% | 7.5 | SAM 2.1, MediaPipe, DINOv2, MobileSAM — Apache-2.0 both halves |
| 5 | Landmarking / canonical frames | 7% | 70% | 4.9 | MediaPipe Face+Pose+Hand, Apple Vision, FLAME 2023 Open |
| 6 | Cross-session registration | 15% | 30% | 4.5 | Method yes (Reuter, elastix-wasm, Kabsch, M3C2); artefact no |
| 7 | Measurement primitives (the algebra) | 8% | 80% | 6.4 | ~20-generator closed vocabulary, converged independently by 3 fields |
| 8 | Target address space + measurand catalogue | 8% | 15% | 1.2 | UBERON nouns free, ISO verbs purchasable, the bridge is ours |
| 9 | Statistics & uncertainty | 8% | 85% | 6.8 | Formula sheet free; 4 permissive JS deps; ~400 lines in-repo |
| 10 | Compiler / plan emission + freezing | 5% | 60% | 3.0 | Constrained decoding is a stable web API; the frozen contract is ours |
| 11 | Readout & uncertainty communication | 5% | 55% | 2.75 | Encoding evidence published; copy and refusal templates are ours |
| 12 | Safety, refusal, adherence design | 3% | 20% | 0.6 | Prevalence and harm evidence exists; refusal UX literature does not |
| 13 | Our own validation harness + repeatability study | 3% | 0% | 0.0 | No public dataset supports it, for any region |
| | **Total** | **100%** | | **56.0** | |

Sensitivity: shifting the registration share from 15% to 20% (defensible — the corpus says
the accuracy budget lives there) drops the total to ~54%. Assuming a native build rather than
a PWA raises layer 3 from 25% to ~50% and layer 5 slightly, giving ~58%. Hence 45–65%, and
the honest point estimate is "a bit over half."

### 4.2 Risk retired (D3): **~15%, low confidence, and this is the number to act on**

The failure modes that can kill the product are enumerated across the corpus and they map
almost entirely onto the *low*-brownfield rows:

| Failure mode | Layer | Brownfield of that layer | Retired by adoption? |
|---|---|---:|---|
| ε(t) moves with pose/distance → phantom trend | 6 registration | 30% | No — the method is free, the correspondence is unsolved |
| ε(t) moves with the ISP → phantom trend | 3 radiometric | 25% | No — browser ceiling is normative |
| Site localisation drifts → the measurand changes | 6 + 8 | 30% / 15% | No |
| Uncertainty is reported that was never measured | 9 + 13 | 85% / 0% | **Half** — machinery yes, parameters no |
| Silent model/OS/measurand version change | 8 provenance schema | 15% | No, but it is 3 days of work |
| Data eviction / key loss destroys the asset | 1 durability | 90% | **Yes** — and it is unimplemented |
| Circular analysis manufactures the signal | 9 seams | ~0% | No — unowned |
| A licence or patent blocks launch | licences / patents | 83% / 22% | **Licences yes, patents no** |

Weighting these by the corpus's own severity ordering
(`../expansion/MISSING_CATEGORIES_AND_SATURATION.md` §7: radiometric provenance, then
registration, then statistical parameters, then the four new low-saturation areas, then the
two unowned persona findings), adoption of the entire brownfield retires roughly one item in
seven. **~15%, and I would not defend a tighter interval than 10–25%.**

### 4.3 The two numbers together

Brownfielding is worth doing — 55% of the build for essentially the cost of reading — and it
is *not a strategy*. It buys the parts of the system a competent competitor also gets in a
fortnight. Everything that decides whether the product works is in the 45% that has no
supply, and the corpus is unusually clear about where: registration, radiometric provenance,
the address space, and four parameters that do not exist in any literature at any price.

---

## 5. Method versus artefact — the shape of the brownfield

Splitting the 56 points of §4.1 by what is actually being adopted:

| Kind | Points | Examples |
|---|---:|---|
| **Published method** (free, no licence, no weights, no drift, no egress, must be implemented) | ~34 | TEM/SEM/SDC/RCV formula sheet; Reuter unbiased-template architecture; M3C2 LoD; Velsink minimal detectable deformation; Kabsch/Procrustes; Cavanagh-Rodgers arch index; Pohl & Farr AHI protocol; in-frame relative reference; boundary-shift-integral direct change estimation; the ~20-generator measurement vocabulary; STAPLE; cosinor rhythmometry; varifold attachment; CIEDE2000 perceptibility gates |
| **Importable artefact** (a dependency with a licence and a version) | ~22 | MediaPipe Tasks; SAM 2.1; DINOv2; MobileSAM; `@techstark/opencv-js`; ONNX Runtime Web; `colorjs.io`; `idb`; `simple-statistics`; `@stdlib/stats-*`; `ml-matrix`; `@itk-wasm/elastix`; Anny; MHR; ANSUR II |

**~60% of the leverage is method.** Three consequences worth acting on:

1. **The brownfield is more durable than it looks.** A formula does not get archived, does not
   change its weights licence when an acquisition closes, does not add telemetry, and does not
   silently redefine the measurand on a point release. Every one of those has happened to an
   artefact in this corpus (Epic/Meshcapade; Sapiens v1 CC-BY-NC then a v2 biometric clause;
   `@tensorflow/tfjs` frozen on npm since 2024-10-21 while the repo looks alive; DensePose
   archived 2023-10-31).
2. **The integration cost is systematically underestimated by anyone counting packages.** ~34
   points of the 56 are "read the paper and write the TypeScript," which is real engineering
   with a real validation obligation — the corpus is explicit that no JS statistics package has
   ever been validated against `statsmodels` to the decimal, so every in-repo implementation
   needs a golden-file test against a Python or R reference as a CI artefact.
3. **It aligns with the licensing sourcing rule.** The fields that ship permissive artefacts
   (robotics, medical imaging, scientific computing) are the same fields that ship the
   classical, more-repeatable formulations. Preferring method over model is simultaneously the
   licence-safe move, the repeatability-safe move, and the browser-feasible move. That
   coincidence is not luck; it is what §2.10 of the synthesis identified as a sourcing
   strategy.

---

## 6. Where the handed-down scores went wrong, and the pattern

| Score | Handed | Here | Diagnosis |
|---|---:|---:|---|
| compiler | 62 | 35–50 | Scored the parser (commoditised, 80–90%) and not the address space (10–15%). The parser is the half that does not survive adjudication. |
| capture | 55 | 35–48 | Scored geometric capture (58–70%) and not radiometric capture on the actual shipping target (15–28%). |
| body | 55 | 35–50 | Scored candidate supply (D1) not effort displaced (D2). The dossier's own BEST MOBILE slot is empty. |
| hair + hands | 55 | 28–40 | Scored the segmentation primitive (free, Apache-2.0, and not the bottleneck) and not registration-under-styling (unsolved) or hand mesh (no permissive model exists at all). |
| licences | 72 | 45–60 | Averaged a first-hand verified licence audit with a patent surface where the one CPC class our technique sits in was never searched. |

**The pattern, stated once:** every over-estimate came from scoring the well-supplied half of
a surface whose load-bearing half has no supply. This is the same defect the synthesis named
as *"saturated on the wrong axis,"* now showing up in the leverage scores rather than in the
saturation ratings. The rubric's §2.3 defect is the mechanism — with dimension 1 pinned at
zero almost everywhere, the score is driven by supply-side dimensions (maturity, licence,
mobile) which are systematically better on the commoditised half of every surface.

The general fix, and it should be a standing rule: **score the sub-layer, not the capability,
and weight the sub-layers by where the product's value sits rather than by where the papers
are.** Four of the five corrections above disappear under that rule.

---

## 7. What this implies for build order

Not a roadmap — an ordering that falls out of the leverage map and nothing else.

1. **Take the free 90% first.** Durability (§3.15) is the highest brownfield score in the
   document at 0% adoption and it is 1–3 days. `persist()` plus a Home-Screen install gate
   plus encrypted export/import plus a recovery code. Nothing else in this document matters if
   the history is evicted.
2. **Add the schema before there is history to migrate.** Target identity, stationarity type,
   measurand version, and full capture provenance (device, OS build, app version, physical
   camera, achieved control tier, weights hash). Days of work; unblocks four capability areas
   and three drift-detection designs; and every day of delay adds a row that will need
   backfilling.
3. **Wire the statistics that already exist to the sentences that already ship.** The
   metrology persona's hardest criticism is that `readout.ts` asserts a trend at t ≈ 1.14,
   p ≈ 0.27 while the repo contains its own derivation of the fix. The gate — a check that
   compares a user-facing sentence against the uncertainty its own dossier says is available —
   is worth more than the next ten dossiers.
4. **Run the repeatability probe.** It is the only source of dimension 1 for anything, it
   needs no new algorithm, and it would be the first published number of its kind.
5. **Then, and only then, adopt artefacts.** The Apache-2.0 segmentation and landmarking stack
   is genuinely free and genuinely good, and adopting it before steps 1–4 produces
   better-looking numbers with no way to tell whether they mean anything.
6. **Do not staff the mesh stack.** Four independent reasons converge on deprioritising it
   (§3.11). Open the 2.5D surface-normals workstream instead — 11% of demand, no taxonomy
   entry, no competitor, and the phone screen is already a programmable area light.

---

## 8. Confidence and known weaknesses of this document

- **The layer shares in §4.1 are my estimates.** They are not derived from a work-breakdown
  structure, because none exists. The brownfield fractions are better grounded than the
  shares; a reader who disagrees should re-weight the shares and recompute, which is why the
  table shows both columns.
- **The 15% risk-retirement figure is the softest number here.** It is a weighted count of
  named failure modes against layer leverage, not a probability. Its value is the ordering it
  produces, which is robust to large changes in the weights.
- **Dimension 1 being constant at ~0 makes every score in §3 partly a supply-side score
  whether it wants to be or not.** I have flagged this per row where it bites hardest, but it
  cannot be fully corrected until the probe runs.
- **Patents are scored on 17 claim-1 reads.** That is 17 more than the corpus had a week ago
  and far too few to be a number. Treat 15–30 as "unknown, leaning low."
- **Two capability scores rest on documents nobody has read.** FLAME 2023 Open's shipped
  LICENSE (gated download never completed) partly supports the face score; JMIR e64764's ICC
  figures partly support the vendor coverage claim and have failed four access routes across
  two passes.

---

## 9. Cross-references

| For | Read |
|---|---|
| The residual after all of this | `OPEN_GAPS.md` |
| Per-candidate detail behind every score in §3 | `CAPABILITY_MATRIX.md` (written in parallel; it enumerates candidates, this document weighs them) |
| The adjudication these scores defer to | `../expansion/MISSING_CATEGORIES_AND_SATURATION.md` |
| Why the mesh stack is deprioritised | ibid. §3.5, and `../expansion/QUESTION_SPACE_STRESS_TEST.md` §1 |
| Why registration carries the accuracy budget | `../capabilities/body/BODY.md` §5.3, §7.4; `../capabilities/registration/LONGITUDINAL_CORRESPONDENCE.md` §5.1 |
| The licence traps in full | `../licenses/VERIFIED_LICENSES.md`, `../expansion/PACKAGE_ECOSYSTEM_SWEEP.md` §6 |
| The patent exposure | `../patents/FREEDOM_TO_OPERATE_SURVEY.md` — route to counsel, do not circulate |
| The browser's photometric ceiling | `../expansion/personas/camera.md` §1; `../expansion/gapfill/ISP_RADIOMETRIC_PROVENANCE.md` |
| The statistics that are free | `../capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md` §3.1 |
| The parameters that are not | `../expansion/gapfill/BIOLOGICAL_VARIATION_PARAMETERS.md` |
