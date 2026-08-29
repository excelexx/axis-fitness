# Mathematical & Computational Formulations — Research Axis: MATH

Accessed / verified: **2026-08-28**.

**Tooling note, stated up front because it shapes what is and is not verified here.**
The session's shared WebSearch budget (200 queries) was exhausted by the parallel
research wave after my first 8 queries. Everything after that point was obtained by
**direct primary-source fetching**, using three machine-readable indices as search
substitutes:

- `export.arxiv.org/api/query` — arXiv's own API, full-text-abstract boolean search.
- `www.ebi.ac.uk/europepmc/webservices/rest/search` — Europe PMC REST, biomedical
  and clinical literature, returns abstracts.
- `api.github.com/repos/...` and `raw.githubusercontent.com/.../LICENSE` — repo
  facts and **actual licence text**, not the GitHub badge.

This turned out to be *better* than keyword web search for this axis: it gives exact
boolean control over abstract text, returns primary metadata, and its **zero-result
answers are themselves evidence** (see §9.3 — two important queries returned literally
zero arXiv papers, which tells us where a formulation lives outside the CV literature).

Where I could not reach a primary source, the claim is marked
`UNVERIFIED (secondary)` or `UNVERIFIED (training-knowledge)`. Those are leads, not
facts.

**Overlap discipline.** I grepped the existing dossiers before writing. The parallel
wave has already covered: photometric stereo at a shallow level (`capabilities/skin/`),
Procrustes and functional maps (`capabilities/registration/`), conformal prediction
(`capabilities/statistics/`), `focusDistance`/ImageCapture browser support
(`capabilities/capture/` — thoroughly, better than I could), and **Gauge R&R** and
**relative radiometric normalisation** (`expansion/ADJACENT_INDUSTRY.md` §5.2, §7.1).
Where I touch those I say what I am **adding**, and I do not re-derive them.

---

# 0. Executive summary — the four sentences that matter

1. **Almost every "unknown nuisance parameter" in this product cancels in a
   difference, provided it is the same unknown each time.** Unknown focal length,
   unknown absolute scale, the generalized bas-relief ambiguity, the Procrustes
   datum, the photometric zero-point — all of them are *constants* per-camera or
   per-subject and therefore *invisible* to a longitudinal question. The engineering
   objective is not to estimate them; it is to **prove they did not change**, and to
   detect when they did. This inverts the usual accuracy-driven build order.

2. **The correct formulation is "estimate the change directly", not "estimate the
   quantity twice and subtract".** Neuroimaging solved this in the 1990s (Boundary
   Shift Integral, SIENA) and formalised the bias in 2012 (Reuter's unbiased
   within-subject template). Differencing two independently-computed measurements
   inherits both measurements' full error; registering the two images and integrating
   the boundary displacement inherits only the *registration* error, which is one to
   two orders of magnitude smaller.

3. **The statistical framework the product needs already exists, twice, in two
   fields that do not read each other**: **Generalizability Theory** (psychometrics —
   decomposes measurement variance into subject × occasion × instrument × operator
   facets and tells you how many repeats to average) and **Biological Variation /
   Reference Change Value** (laboratory medicine — the exact formula for "is this
   change real for *this person*", plus the concept of a **personalised reference
   interval**). Neither appears anywhere in the current brownfield workspace.

4. **The single highest-leverage under-exploited *physical* capability on a phone is
   the controllable light source and the controllable focus**, not the neural network.
   Flash/no-flash differencing gives an image lit by an illuminant of *known spectrum
   and known geometry*, which is the principled solution to the colour-constancy
   problem rather than a heuristic one; near-field illumination is what breaks the
   scale/bas-relief ambiguity; the screen is a programmable area light (display
   photometric stereo, deflectometry); and `focusDistance` is specified **in metres**.

---

# 1. The three mathematical reframings

## 1.1 Invariance beats estimation: the "stable nuisance" theorem

Write a measurement as `y_t = f(θ_t ; φ_t) + ε_t`, where `θ_t` is the physiological
state you care about at session `t`, `φ_t` is the nuisance vector (focal length,
distance, pose, illuminant, white-balance gain, exposure, sensor response,
hydration-of-the-day), and `ε_t` is noise.

The product's question is almost never `θ_t`. It is `θ_t − θ_{t−k}` or `dθ/dt`. If
`f` is (locally) separable as `f = g(θ) · h(φ)` or `g(θ) + h(φ)`, then **any component
of `φ` that is constant across sessions vanishes from the difference or the ratio.**
This is trivial algebra and it is also the entire product thesis, stated formally.
The consequences are non-obvious and, I think, currently under-exploited:

- **Unknown focal length is only fatal if it varies.** A user photographing themselves
  with the same phone at roughly the same distance has an approximately constant `f`.
  The dangerous case is not "we don't know `f`", it is "the user switched from 1× to
  0.5× ultrawide", or "the OS silently switched lenses because of low light", or
  "they got a new phone". **Detecting a lens change matters more than estimating the
  lens.** This is a classification problem with a strong signal (EXIF, reported
  `MediaTrackSettings`, image dimensions, distortion profile, vignetting profile),
  not an ill-posed estimation problem.
- **The generalized bas-relief (GBR) ambiguity is a 3-parameter family** that
  corrupts uncalibrated photometric stereo. It is a function of the *lighting
  configuration*, not the subject. Two sessions captured with the same protocol
  (same phone, flash on, same arm's-length distance) share approximately the same
  GBR transform, so **surface-normal-derived texture statistics are comparable
  longitudinally even though the absolute surface is wrong**. I found no paper that
  states this explicitly for a longitudinal use case — the literature is entirely
  about *removing* the ambiguity (e.g. via specularities, arXiv:2207.07815; via
  learned priors, arXiv:2110.05621) [paper, export.arxiv.org, 2026-08-28].
  `[inference]` — flagged as a hypothesis worth a probe, not a result.
- **Procrustes superimposition removes scale by construction.** This is a *trap*, not
  a feature, for this product: if you Procrustes-align a landmark configuration
  across sessions you have thrown away exactly the size change you were asked about.
  Geometric morphometrics distinguishes **shape space** (scale removed) from
  **form space / size-and-shape space** (scale retained). For "is my rib flare
  improving" you want form space; for "has the *proportion* changed" you want shape
  space. Choosing wrong silently answers a different question.
  `UNVERIFIED (training-knowledge)` on the terminology; the measurement-error side of
  geometric morphometrics is verified below (§6.2).

**Design rule this produces:** the system should carry, per user, a persistent
**nuisance-parameter fingerprint** (lens id, focal-length proxy, distortion profile,
illuminant estimate, exposure/ISO/white-balance settings, capture distance) and treat
a change in that fingerprint as a **protocol break** requiring re-anchoring — exactly
as a clinical lab treats a reagent-lot change or an instrument swap (§6.5).

## 1.2 Measure the change, don't difference the measurements

This is the most important transferable idea in the whole document and it comes from
longitudinal neuroimaging, a field this product's team has no obvious reason to have
read.

**Boundary Shift Integral (BSI)** and **SIENA** both "use linear registration to align
the baseline and repeat images and then track the shift of the brain boundary
location"; BSI "evaluate[s] the degree of shrink by assessing changes in pixel values
at the boundary" between tissue classes [paper, multiple, via search summary of
S1053811907003333 / S1053811911012328, 2026-08-28 — **secondary summary; the primary
PDFs were not fetched**]. The **generalised BSI (GBSI)** "registers 2 scans and uses a
probabilistic XOR mask over the edge of the [structure], thereby measuring atrophy more
accurately than segmentation-based techniques" [paper, S1053811919310808 /
PubMed 31877375, 2026-08-28].

The stated advantage of SIENA is worth quoting in the product's own vocabulary: it is
"direct, based on registration of two scans taken at different time points, without
confounding effects of template choice" and "robust to changes in acquisition
parameters" [paper, secondary summary, 2026-08-28].

**Why this is the right formulation for us.** "Are my eye bags improving?" decomposed
naively is: segment eye-bag region at t0 → compute area/volume; segment at t1 →
compute area/volume; subtract. Every segmentation error at t0 and t1 enters the
answer at full weight, and segmentation error is pose- and illumination-dependent,
i.e. exactly the error term the brief calls fatal. Decomposed as BSI: register the two
images to each other → integrate the *displacement* of the boundary. The absolute
boundary location can be wrong by a lot, consistently, and the answer is still right.

**The corresponding bias result is even more important.** Reuter et al. (2012,
*NeuroImage*) showed that longitudinal processing is biased unless **all timepoints
are treated identically**: "all input images must be treated exactly the same as
removing only interpolation asymmetries is not sufficient to remove processing bias"
[paper, ftp.nmr.mgh.harvard.edu/pub/articles/2012/2012_-_Reuter_et_al._-_NeuroImage.pdf,
title/abstract verified 2026-08-28]. Their fix is a **within-subject template**:
build an unbiased mean of all the user's sessions, initialise every session's
processing from it, and let each session evolve freely from that common start. Result:
"significantly more reliable" measurements, "increased precision enabling greater
power to evaluate more subtle disease effects or to reduce sample sizes."

**Three concrete rules that fall out and that I would put in the codebase as
invariants:**

1. **Never resample only one session.** If session A is warped into session B's frame,
   B has been interpolated zero times and A once — that asymmetry alone creates a
   directional bias. Warp both halfway (symmetric / inverse-consistent registration).
2. **Never let the pipeline branch on session order.** Any step whose result depends
   on which image was "first" injects a trend.
3. **Re-anchor the whole history when a new session arrives** (rebuild the
   within-subject template), rather than appending to a baseline chosen when the user
   knew least about their own capture technique. This costs compute but the compute is
   local and the user is asleep.

**Licence trap, verified:** SIENA ships inside **FSL**, and FSL is **not usable in a
commercial product**. Verbatim: "Use for which any financial return is received shall
be defined as commercial use, and includes (1) integration of all or part of the
source code or the Software into a product for sale or license ... (2) use of the
Software or any derivative of it for research with the final aim of developing
software products for sale ..."; commercial users "contact Oxford University
Innovation ('OUI') ... to negotiate a licence"
[primary, fsl.fmrib.ox.ac.uk/fsl/docs/license.html, 2026-08-28].
The **algorithms** are published and reimplementable; **ANTs** (Apache-2.0, 1,497
stars, last push 2026-08-28 [primary, api.github.com/repos/ANTsX/ANTs, 2026-08-28])
is the permissive registration engine to build the equivalent on. See §7.

## 1.3 Variance decomposition is the product's central object

The brief asks for "test-retest, TEM, CV, ICC, SEM, smallest detectable change,
limits of agreement". Those are **outputs**. The thing that *produces* them is a
variance-components model, and there are three mature, mutually-unaware traditions:

| Tradition | Field | Core object | Software | In workspace? |
|---|---|---|---|---|
| **Generalizability Theory (G-theory)** | Psychometrics / education | Random-effects ANOVA over *facets* (person × occasion × operator × item), D-study to design the protocol | `GeneralizIT` (Python, **MIT**) | **No** |
| **Gauge R&R / MSA** | Manufacturing QE | Equipment vs appraiser vs part variance, %GRR bands | Minitab/JMP, many OSS | Yes — `ADJACENT_INDUSTRY.md` §5.2 |
| **Biological Variation / RCV** | Laboratory medicine | CV_A (analytical) + CV_I (within-subject) + CV_G (between-subject); Reference Change Value | `BV calculator` web app | **No** |

**G-theory is the superset.** Gauge R&R is a two-facet G-study with a manufacturing
vocabulary; ICC is a ratio of variance components; SEM is `SD·√(1−ICC)`; SDC is
`1.96·√2·SEM`. G-theory generalises all of them and, critically, gives the **decision
study (D-study)**: *given* the estimated variance components, it computes the
reliability you would get if you averaged `n_o` occasions and `n_r` repeats. That is
precisely the "how many photos should I ask the user to take, and how often" question
that a measurement compiler must answer automatically.

Verified software: **`GeneralizIT`**, MIT licence, 6 stars, last push 2025-05-20
[primary, api.github.com/repos/tylerjsmith111/GeneralizIT, 2026-08-28], paper
arXiv:2411.17880 (v2, 2024-11-26) "GeneralizIT: A Python Solution for Generalizability
Theory Computations" [paper, export.arxiv.org, 2026-08-28]. Tiny project, permissive
licence, and the maths is a few hundred lines of ANOVA — **reimplement in TypeScript
rather than depend on it.** Verdict: **ADOPT the theory, do not adopt the package.**

Cross-domain evidence that the framework travels: arXiv:2607.13304 (2026) applies a
"crossed random-effects generalizability decomposition to partition ... variance across
four independent sources"; arXiv:2608.11323 (2026) uses G-theory to size long-horizon
agent evaluations [paper, export.arxiv.org, 2026-08-28]. The formalism is currently
being rediscovered by the ML-evaluation community, which is a good sign it is the right
level of abstraction.

**REPEATABILITY: no published data found** for G-theory applied to phone-based human
body measurement specifically. That is a gap we would be first into, and a defensible
one.

---

# 2. NEW CATEGORIES THIS PASS SURFACED

Absent from the brief's capability taxonomy *and* (verified by grep) from the existing
dossiers, except where noted.

| # | Category | Home field | One-line why it matters | Leverage |
|---|---|---|---|---|
| 1 | **Biological Variation / Reference Change Value / personalised reference intervals** | Laboratory medicine | The exact statistic for "is this change real for *this person*", with an established database methodology | transformative |
| 2 | **Generalizability Theory (G-study / D-study)** | Psychometrics | Decomposes variance into facets *and* designs the capture protocol from the decomposition | transformative |
| 3 | **Direct change estimation (BSI / SIENA / GBSI) + unbiased within-subject templates** | Longitudinal neuroimaging | Measure the change, not the difference of two measurements; formal proof of processing bias | transformative |
| 4 | **Ensemble / differential photometry** | Observational astronomy | Joint least-squares for per-frame zero-points and per-target brightness using in-frame references; mmag precision through atmosphere | high |
| 5 | **Calibration transfer (PDS, EPO, slope/bias) & External Parameter Orthogonalisation** | Chemometrics / process analytics | The formal solution to "the user changed phones" and to "remove the subspace spanned by a known nuisance" | high |
| 6 | **Cointegration for environmental-variation removal** | Structural health monitoring / econometrics | Find the stationary linear combination that survives shared nuisance drift | high |
| 7 | **Display-based deflectometry & display photometric stereo** | Optical metrology | The phone *screen* is a calibrated programmable area light; sub-degree normals on specular surfaces | high |
| 8 | **Digital Image Correlation (DIC) on natural skin texture** | Experimental mechanics | Sub-pixel full-field displacement/strain from the skin's own texture — no markers | high |
| 9 | **Photo-anthropometric internal rulers (corneal diameter)** | Forensic anthropology | Anatomical constants as photographic scale; the cornea is *individually* constant, which is stronger than the population statistic | high |
| 10 | **Event-vs-trend progression analysis with test-retest limits** | Ophthalmology (glaucoma) | A deployed clinical product answering exactly "is it getting worse?", with both statistical designs benchmarked | high |
| 11 | **Shape-from-Template (SfT)** | Deformable vision | A *personal* template makes single-image metric reconstruction well-posed — removes the multi-view requirement | high |
| 12 | **Laplace–Beltrami spectrum ("shapeDNA")** | Spectral geometry / medical shape analysis | Pose-invariant, registration-free shape signature — compare sessions without solving correspondence | moderate |
| 13 | **Areal surface texture metrology (ISO 25178) & profile filtering (ISO 16610)** | Surface metrology | Standardised parameter set and standardised scale separation for "roughness vs waviness vs form" = pores vs wrinkles vs face shape | moderate |
| 14 | **GUM / JCGM uncertainty framework incl. Monte Carlo propagation** | Metrology | The internationally agreed grammar for stating an uncertainty; free documents | moderate |
| 15 | **Anytime-valid / sequential testing (SPRT, confidence sequences)** | Sequential analysis | "How long until I can tell you?" with controlled error under continuous peeking — the user checks daily | moderate |
| 16 | **SITAR & functional-data growth-curve models** | Auxology / biostatistics | Size / tempo / velocity random effects — a principled individual-trajectory model, not a rolling average | moderate |
| 17 | **Geodetic deformation analysis & network design (congruency testing, datum defect, S-transformation)** | Geodesy / surveying | The pre-existing theory of "which quantities are estimable without a datum" and "has this point moved, given the datum" | high (but see §9.3 — literature not in arXiv/PMC) |
| 18 | **High-throughput plant phenotyping pipelines** | Agricultural phenomics | Daily re-imaging of the same individual, cross-day registration, growth tracking — same pipeline shape, different organism | moderate |
| 19 | **V3 framework (Verification / Analytical Validation / Clinical Validation)** | Digital medicine | The vocabulary and evidence ladder regulators and partners will expect | moderate |
| 20 | **IR-MAD's linear-invariance property** | Remote sensing | Not just "RRN exists" (already in `ADJACENT_INDUSTRY.md`) but *why*: MAD is a canonical-correlation construction invariant to affine rescaling of the bands | high |

---

# 3. Camera geometry, scale, and datum

## 3.1 Single-image calibration — leading option is licence-blocked

**PerspectiveFields** (Jin et al., CVPR 2023 Highlight) predicts per-pixel Up-vector
and Latitude, "makes minimal assumptions about the camera model while being invariant
or equivariant to ... cropping, warping, and rotation", and recovers roll, pitch,
relative focal length and principal point [paper,
openaccess.thecvf.com CVPR 2023; repo github.com/jinlinyi/PerspectiveFields, 314 stars,
5 open issues, **last push 2024-11-02** [primary, api.github.com, 2026-08-28]].

**The licence kills it for us.** The GitHub API reports `NOASSERTION`; the actual
`LICENSE` file is the **Adobe Research License Terms**: "You may use, reproduce,
modify, and display the research materials ... **solely for noncommercial purposes**"
and "**You may not redistribute the Research Materials**"
[primary, raw.githubusercontent.com/jinlinyi/PerspectiveFields/main/LICENSE, 2026-08-28].
For a shipped PWA that bundles weights, "may not redistribute" is fatal, not merely
inconvenient. **Verdict: HOLD** (usable as a research baseline in `probes/`, never in
`src/`).

Alternatives found on arXiv, all needing their own licence check:
`DiffCalib` (2405.15619, diffusion-based dense incident map), `Deep-BrownConrady`
(2501.14510, 2025-01-24, ResNet on synthetic data, "focal length prediction accuracy
not numerically specified"), `CTRL-C` (2109.02259, line-classification transformer),
`Neural Geometric Parser` (2007.11855), `SPEC` (2110.00620, estimates FoV jointly with
human pose) [all: paper, export.arxiv.org, 2026-08-28].
**REPEATABILITY: no published data found** for any of them — the literature reports
angular/FoV error on Street View and SUN360, never session-to-session stability on
repeated photos of the same scene. That is the number we need and nobody has it.

## 3.2 The better answer: internal anatomical rulers, and why the cornea wins

`capabilities/capture/CAPTURE.md` already lists "Interpupillary-distance-as-ruler" as
**ASSESS**, correctly noting population variance is too high. There is a materially
better constant, and it comes from **forensic photo-anthropometry**:

> Healy SS, Stephan CN. *Mean human corneal diameter and palpebral fissure lengths as
> scales for forensic analysis of photographed faces: an analytical review.*
> **Int J Legal Med, 2026**, DOI 10.1007/s00414-026-03733-0.
> **Corneal diameter: weighted pooled mean 11.84 mm, SD 0.79 mm, from 296,887 eyes.**
> Palpebral fissure length: 27.4 mm, SD 3.2 mm, from 5,871 eyes. Features have a
> "narrow range of variation" making sample means suitable substitutes when individual
> measurements are unavailable; a pilot application demonstrated **improved focus
> distance estimation** in craniofacial superimposition.
> [paper, Europe PMC REST, 2026-08-28]

**Why this is dramatically stronger for us than for forensics.** Forensics must use the
*population* mean and eat the 0.79 mm SD (≈6.7% relative) as absolute error on an
unknown person. We measure the *same* person repeatedly, and adult corneal diameter is
biologically stable. So the 6.7% enters as a **fixed multiplicative bias on the whole
history** — precisely the "stable +2 cm bias is fine" case the brief explicitly
sanctions — while the *longitudinal* error is only the pixel-localisation error of the
limbus, which is a high-contrast, sub-pixel-locatable circular edge.

`[inference]` on the within-subject stability magnitude — I could not find a published
test-retest SD for repeated corneal-diameter *photogrammetry*. The Europe PMC search
for "horizontal visible iris diameter" returned papers using HVID as an ocular biometry
input but **none reporting between-session repeatability**
[paper search, Europe PMC REST, 2026-08-28]. **REPEATABILITY: no published data found.**
This is a cheap probe: photograph one eye 20 times over 2 weeks, measure limbus
diameter, report the CV. Do it.

Caution to record: corneal diameter ≠ horizontal visible iris diameter ≠ white-to-white,
and the literature conflates them. Also: the visible limbus is affected by lid position,
gaze angle (foreshortening ∝ cos of gaze eccentricity) and by contact lenses. Gaze
angle must be constrained or estimated, otherwise a "ruler" that shortens when the user
looks off-axis is a *pose-coupled* error, which is the fatal class.

## 3.3 `focusDistance` is specified in metres — a metric-scale channel nobody uses

`capabilities/capture/CAPTURE.md` already covers ImageCapture browser support well
(Chrome 59+; Safari 18.4+ partial, constraint-level parity explicitly unverified). What
it does not say is **what the spec says the units are**, which I verified directly:

- `focusDistance` — "numeric camera setting that controls the focus distance of the
  lens", and it "usually represents **distance in meters** to the optimal focus
  distance".
- `exposureTime` — "in **100 microsecond units**. That is, a value of 1.0 means an
  exposure time of 1/10000th of a second".
- `iso` — "should follow the **ISO12232** standard".
- `colorTemperature` — Kelvin; `torch` — boolean fill light.
[primary, w3c.github.io/mediacapture-image/, 2026-08-28]

**What this buys.** A monocular selfie has an unknown depth; but if the platform
exposes `focusDistance` and you can *drive* it (manual `focusMode`), you can run
**depth-from-focus / focus sweep** with a **physically-calibrated depth axis**. That
converts the hardest ambiguity in the system (metric scale) into a hardware readout,
with no marker, no IMU, no ARKit, no second view, and no extra user friction beyond a
half-second sweep. It also means `exposureTime` and `iso` give you the **exposure
zero-point** needed for the photometric work in §4.

Risks, stated: (a) the value is an *actuator setting*, not a metrology-grade
measurement, and vendors calibrate it loosely; (b) it is unavailable on Safari with
high probability; (c) multi-camera phones may report the setting of a lens other than
the one producing frames. **REPEATABILITY: no published data found** on the accuracy or
repeatability of browser-reported `focusDistance`. This is the second probe I would run
this week, and it is a ~50-line experiment.

## 3.4 Rolling shutter — a phone-specific geometric bias

Every phone camera in a browser `MediaStream` is rolling-shutter. "The rolling shutter
effect leads to image distortion upon relative motion" and correction requires
continuous-time (B-spline) trajectory modelling with inter-line delays
[paper, arXiv:2108.07200, 2021-08-16]; "Geometric Models of Rolling-Shutter Cameras"
notes rolling shutter "can lead to **systematic biases** in projection estimation"
[paper, arXiv:cs/0503076]. Encouragingly, under constant velocity "errors induced by
the rolling shutter effect can be easily rectified by a **linear scaling operation on
each optical flow**" [paper, arXiv:1903.03943, 2019-08-04]; and single-scanline relative
pose estimation is possible "without explicitly modelling camera motion"
[paper, arXiv:2506.22069, 2025-06-27]. There is also a "Single-View Rolling-Shutter SfM"
that characterises what is recoverable from RS imagery alone
[paper, arXiv:2603.11888, 2026-03-12].

**Product consequence:** a *hand-held sweep* protocol has a motion-dependent geometric
bias. A *static, braced, single-shot* protocol does not. This is an argument for the
low-friction protocol on *geometric* grounds as well as UX grounds — a rare alignment.

## 3.5 Gauge freedom / datum defect — and a striking literature gap

In bundle adjustment the solution has a **gauge freedom** (7 DoF: similarity) and the
normal-equation matrix is rank-deficient by that amount. Photogrammetry and geodesy have
a full theory for this (free-network adjustment, datum definition, S-transformations,
and *which functions of the parameters are datum-invariant and therefore estimable*).
That theory is **exactly** the formal answer to "which of the things we report are
actually meaningful given we never knew the scale".

**Negative result worth recording:** an arXiv abstract search for
`"network design" AND "bundle adjustment"` returned **0 results**, and
`"Cramer-Rao" AND ("3D reconstruction" OR "structure from motion" OR "photogrammetry")`
also returned **0 results** [primary, export.arxiv.org, 2026-08-28]. Both queries were
well-formed and the API returned `totalResults=0`. This is not "the idea is bad" — it
is "the idea lives in books and in *Journal of Applied Geodesy* / ISPRS / FIG
proceedings, which arXiv does not index." The vocabulary to search is: *zero/first/
second/third-order design*, *criterion matrix*, *datum defect*, *S-transformation*,
*congruency test*, *deformation analysis*.
`UNVERIFIED (training-knowledge)` — my Europe PMC probe for `"congruency test" AND
"deformation analysis"` returned only terrestrial-laser-scanner papers in *Sensors*
(2018–2019), which confirm the *shape* of the field (statistical testing of whether
point clouds differ between epochs, with attention to correlations and stochastic
models) but are not the canonical references [paper, Europe PMC REST, 2026-08-28].
**Flagged for a targeted follow-up with the correct vocabulary.**

## 3.6 Optimisation engines that could run this

| Library | Code licence | Repo facts (2026-08-28) | Browser? | Note |
|---|---|---|---|---|
| **Ceres Solver** | GitHub reports `NOASSERTION`; repo carries a BSD-3-style licence `UNVERIFIED — read LICENSE before use` | 4,548★, 68 open issues, push 2026-08-19 | via Emscripten `[inference]` | The default choice for BA; heavy |
| **SymForce** (Skydio) | **Apache-2.0** | 1,637★, 151 open, push 2026-08-27 | generates C++ → WASM `[inference]` | Symbolic → codegen; extremely fast small solvers. Best fit for on-device |
| **Theseus** (Meta) | **MIT** | 2,055★, 83 open, **push 2025-01-16** (≈19 months stale) | PyTorch-bound, not browser | Differentiable optimisation; maintenance risk |
| **COLMAP** | `NOASSERTION` — BSD-3 variant, `UNVERIFIED` | 12,581★, 704 open, push 2026-08-28 | no | Reference SfM; desktop only |
| **OpenCV** | **Apache-2.0** | 90,635★, push 2026-08-28 | **yes** (opencv.js) | Solid, boring, correct |
| **probreg** | **MIT** | 990★, 17 open, push 2026-07-21 | Python | CPD / GMMReg / FilterReg / Bayesian CPD |
| **geomstats** | **MIT** | 1,516★, 227 open, push 2026-08-21 | Python | Riemannian stats on manifolds — Kendall shape space, SPD matrices |
[all primary, api.github.com, 2026-08-28]

**SymForce is the sleeper pick**: Apache-2.0, actively maintained, and its whole point
is generating tiny fast solvers for a *fixed* problem structure — which is what an
on-device, always-the-same measurement model needs. Verdict: **TRIAL**.

---

# 4. Radiometry, colour, and the "is my skin redder or is the light warmer" problem

This is, in my view, where the largest under-exploited leverage sits, and where the
current prototype is most exposed.

## 4.1 The principled solution: flash/no-flash differencing (known illuminant)

Take two frames milliseconds apart, one with `torch: true`, one without. Subtract.
**The difference image is lit by exactly one illuminant — the flash — whose spectrum,
position and intensity are fixed properties of the device.** The ambient illuminant,
whatever it was, is algebraically removed. This is not a heuristic white-balance
estimate; it is an exact cancellation under linearity.

Supporting literature: "Capturing an additional image of a scene under flash
illumination allows separation of the no-flash image into images corresponding to
illuminants with unique spectral distribution" [paper, arXiv:1704.05564, *Illuminant
Spectra-based Source Separation Using Flash Photography*]. Cao et al. build a full
shape+albedo recovery on a "typical camera setup equipped in many off-the-shelf
smartphones" — stereo camera plus flashlight — inferring rough shape from the no-flash
pair and refining "based on a flash/no-flash image formation model"
[paper, *Stereoscopic Flash and No-Flash Photography for Shape and Albedo Recovery*,
CVPR 2020; journal version IJCV 2022, doi 10.1007/s11263-022-01597-6, 2026-08-28].

**Additional properties that are almost free once you are doing this:**

- **Metric distance from inverse-square falloff.** Flash irradiance ∝ 1/d². The
  flash/no-flash *ratio* image cancels albedo, leaving a function of distance and
  surface orientation. This is a second, independent metric-scale channel alongside
  §3.3. `[inference]` — an arXiv abstract search for `"flash" AND "depth" AND
  "falloff"` returned **0 results** [primary, export.arxiv.org, 2026-08-28], so the
  exact phrasing is unusual; the physics is elementary and the technique is used in
  near-field photometric stereo (§5.2). **REPEATABILITY: no published data found.**
- **Linearity requirement.** All of this needs *linear* pixel values. Browser canvas
  gives sRGB-gamma'd, tone-mapped, possibly locally-tone-mapped output. This is a real
  obstacle and must be handled by (a) locking exposure/ISO/WB, (b) recording the
  settings, (c) inverting a fitted camera response function.
- **Camera response + vignetting can be estimated online.** Direct-method SLAM solved
  this: DSO "integrates full photometric calibration, accounting for exposure time,
  lens vignetting, and non-linear response functions" [paper, arXiv:1607.02565], and
  Bergmann et al. do it *online* from auto-exposure video, recovering "exposure times",
  "camera response function", and "attenuation factors ... due to vignetting"
  [paper, arXiv:1710.02081, 2017-10-05]. **This is directly reusable**: a short
  panning video of any static scene, once per device, calibrates the phone's radiometric
  pipeline, after which every subsequent capture is comparable.
  **Vignetting matters more than people expect** for this product: a skin patch at the
  image centre and the same patch at 60% radius are measured through different gains.

## 4.2 Intrinsic image decomposition and skin chromophore separation

The classical formulation: skin colour is a linear combination of melanin and
haemoglobin densities in a log-space, per Beer–Lambert, and **Tsumura et al. separated
the spatial distributions of melanin and haemoglobin by Independent Component Analysis
of a skin colour image**, later adding a shading-removal model because shading corrupts
the separation [paper, *Automatic skin decomposition based on single image*, CVIU 2006;
*Image-based skin color and texture analysis/synthesis by extracting hemoglobin and
melanin information in the skin*, SIGGRAPH 2003 — **secondary summaries, primaries not
fetched**, 2026-08-28]. Later comparative work: *Comparison of Methods in Skin Pigment
Decomposition* [paper, arXiv:2404.00552v3].

This is the right *formulation* for "eye bags" (which are partly haemoglobin/deoxyhaemo-
globin pooling and partly shadow from a geometric groove — separating those two is
exactly the melanin/haemoglobin/shading decomposition) and for "am I redder".

**Failure mode to hold onto:** ICA-based separation assumes the two chromophore
densities are statistically independent and the illuminant is uniform. Neither holds
under a room lamp. This is why §4.1 (make the illuminant known) should come *first* in
the build order, and §4.2 second.

## 4.3 Ensemble / differential photometry — astronomy's answer, and it is better than ours

Observational astronomy measures brightness changes of ~0.1% through a turbulent,
variable atmosphere with a drifting instrument. Its method is **not** to calibrate the
atmosphere. It is to measure the target **relative to comparison sources in the same
frame**, and — in the ensemble form — to **solve simultaneously** for a per-frame
zero-point and a per-source brightness by least squares over many frames and many
sources.

Verified precision figures:
- "2–4 millimagnitude precision over 4-hour observations" via differential photometry
  against field stars [paper, arXiv:2504.20672, 2025-04-29] — that is ~0.2–0.4%.
- "0.002 mag precision" in differential photometry with a 60 cm telescope + CMOS
  [paper, arXiv:2403.12435, 2024-03-19].
- `PyTICS` uses "100s of comparison stars on the same images" for AGN lightcurve
  intercalibration with multi-component noise modelling [paper, arXiv:2505.23328,
  2025-05-30].
- Even *daylight* photometry of bright stars achieves 0.020–0.040 mag by ensemble
  methods [paper, arXiv:2112.12673].
[all primary, export.arxiv.org, 2026-08-28]

**Direct transfer.** For "is my skin redder": do **not** try to estimate absolute
reflectance. Instead, in every capture, measure the target site **relative to a set of
in-frame reference sites on the same body that are presumed stable** (e.g. mid-forehead,
inner upper arm, sclera, a tooth, the shirt the user always wears), and fit a joint
model:

```
log I[site s, session t] = z[t]            (per-session zero point / illuminant gain)
                         + m[s]            (per-site reflectance, the thing we want)
                         + Δ[s,t]          (the change we are asked about, sparse)
                         + ε
```

Solve by least squares (or robustly / iteratively reweighted). `z[t]` absorbs *all*
of exposure, white balance, ambient colour, and distance-falloff; `m[s]` is the stable
per-site reflectance; `Δ[s,t]` is what the user asked about. This is **exactly the
IR-MAD idea and exactly the ensemble-photometry idea and exactly the pseudo-invariant-
feature idea**, and it is a ~30-line least-squares problem.

**This is the single most actionable composition in this document.** It removes the
need for colour-constancy models, for a colour chart, and for intrinsic image
decomposition, for the *relative* questions that make up most of the product's surface.

## 4.4 IR-MAD: *why* pseudo-invariant normalisation works

`ADJACENT_INDUSTRY.md` §7.1 already covers RRN and PIFs. What it does not carry is the
mathematical reason, which is the transferable part:

**MAD (Multivariate Alteration Detection)** is built on **canonical correlation
analysis** between the two epochs' band vectors: compute canonical variates and
subtract them pairwise [paper, Nielsen 2007 IEEE TIP, *The regularized iteratively
reweighted MAD method*, PubMed 17269639; Canty & Nielsen 2008 RSE — **secondary
summary; the primary PDF at www2.imm.dtu.dk/pubdb/edoc/imm4695.pdf exceeded the fetch
size limit and was NOT read**, 2026-08-28]. CCA is **invariant to invertible linear
(affine) transformations of each input set** — which is precisely what a change of
exposure, gain and white balance is. So the MAD variates are, by construction,
insensitive to the nuisance you cannot control.

**IR-MAD** then iteratively reweights: "much like boosting ... in a series of
iterations places increasing focus on 'difficult' observations, here observations whose
change status over time is uncertain" — converging on a set of no-change pixels, which
are then used to fit the normalisation regression [paper, secondary summary,
2026-08-28].

**Transfer:** run IR-MAD between two sessions' registered face/skin images to
*automatically discover* which regions did not change, use those to fit the radiometric
transform, and only then measure the region the user asked about. This removes the need
to hand-pick reference sites in §4.3. **Verdict: ASSESS → TRIAL** (needs a probe;
CCA on 3-band data is trivially cheap).

**Caveat, honestly:** MAD is designed for scenes where *most* pixels are unchanged.
A face after a haircut, or a body after 10 kg of weight loss, may violate that. The
remote-sensing literature has an answer (LIRRN, location-independent RRN, already noted
in `ADJACENT_INDUSTRY.md` §7.1).

## 4.5 Calibration transfer and EPO — "the user got a new phone" is a solved problem

**Chemometrics has spent 35 years on exactly this**: a calibration model built on
instrument A must work on instrument B. The methods are named and benchmarked.

- **Piecewise Direct Standardization (PDS)** — map a window of instrument-B channels
  onto instrument-A channels via local regression, fitted on a small set of *transfer
  standards* measured on both. Cross-instrument coal ash: PDS alone R²=0.33,
  RMSE=1.86%; PDS + feature fine-tuning R²=0.95, RMSE=0.59% [paper, *Analytica Chimica
  Acta*, 2026]. Across multi-brand FT-MIR milk instruments, CNN+PDS was optimal, mean
  R² 0.769 [paper, *Comput Electron Agric*, 2025]. Cross-vendor Raman: PDS and Spectral
  Subspace Transformation "successfully reduced vendor-specific variation"
  [paper, *AAPS J*, 2025].
- **Domain-adversarial neural nets** now beat PDS: DANN R²ₚ=0.92 vs slope/bias 0.84 vs
  PDS 0.88, with only **18** transfer samples [paper, *Anal Chim Acta*, 2025].
- **LoRA-based calibration transfer**: R²=0.952 vs PDS 0.846, "reduced trainable
  parameters by 600×" [paper, *Analytical Chemistry*, 2025].
[all via Europe PMC REST, 2026-08-28]

**External Parameter Orthogonalisation (EPO)** is the more elegant idea and the more
directly transferable one. EPO **estimates the subspace spanned by the variation a
known nuisance factor induces, and projects it out** before modelling. Verified
effect sizes:
- Melanoma volatilome: batch effects were **56.88% of variance**; after EPO, batch
  variance was **0.16%** [paper, *Anal Bioanal Chem*, 2026].
- Apple SSC: "EPO ... can effectively eliminate the influence of temperature on the
  spectra" without affecting wavelength selection [paper, *Biosystems Engineering*, 2026].
- Dairy slurry: EPO cut phosphorus RMSEP by 33%, beating other temperature corrections
  [paper, *Comput Electron Agric*, 2025].
- Navel orange, lab→orchard: EPO removed "sunlight influence", enabling field
  predictions with minimal recalibration [paper, *Comput Electron Agric*, 2024].
[all via Europe PMC REST, 2026-08-28]

**Transfer, concretely.** Ask the user, once, on a new phone (or after any protocol
break), to capture a short **transfer set**: N sites, both devices, same day. That is
the PDS/EPO transfer standard. Fit the mapping. History becomes comparable. Equivalently:
deliberately vary the nuisance (lighting, distance, time of day) during onboarding,
compute the subspace that variation spans, and **project it out of every future
measurement** — EPO. This is a much stronger idea than "tell the user to stand in the
same light", and it is *personalised* by construction.
**Verdict: ADOPT the pattern.** It is the answer to a question the product will hit on
day one of real usage.

## 4.6 Negative results in colour — two that should stop specific plans

**(a) Image-derived ITA is unreliable under uncontrolled lighting.**
*Limitations of ITA for Skin Type Estimation Under Uncontrolled Imaging Conditions*,
**Skin Research and Technology, 2026**: "Fixed-threshold ITA classification achieved
**22.9% accuracy**"; ITA "showed poor reliability under variable lighting; unreliable
without controlled conditions" [paper, Europe PMC REST, 2026-08-28].
Individual Typology Angle (ITA°, from CIELAB L* and b*) is the dermatology-standard
skin-tone scalar. If the *absolute* version fails this badly in the wild, any product
claim built on absolute ITA from a user photo is unsafe. The relative/differential
formulation (§4.3) is the survivable version.

Contradicting evidence, kept: a smartphone colorimeter app in "physician mode" showed
"strong correlations ... for ITA° (r = −0.87)" against VISIA / DermaLab Combo, with
"excellent reliability and acceptable validity for facial skin colour assessment"
[paper, *Clin Cosmet Investig Dermatol*, 2026, via Europe PMC REST, 2026-08-28].
Both can be true: controlled capture works, uncontrolled capture does not. **That
distinction is the product's whole capture-protocol argument, and here is external
evidence for it.**

**(b) Data-driven RGB→spectral reconstruction is weaker than the leaderboards say.**
*Limitations of Data-Driven Spectral Reconstruction — An Optics-Aware Analysis*
(arXiv:2401.03835 v4, 2024-01-08) reports "overfitting, metameric ambiguities, and
fundamental ill-posedness in RGB-to-spectral recovery" and that "published performance
significantly exceeds real-world results"; code released
[paper, export.arxiv.org, 2026-08-28]. Anyone hoping to recover melanin/haemoglobin
indices via a spectral-reconstruction network from an ordinary selfie should read this
first. Relevant dataset if pursued anyway: **Hyper-Skin** (arXiv:2310.17911), facial
skin spectra VIS–NIR, code at github.com/hyperspectral-skin/Hyper-Skin-2023.

---

# 5. Fine surface geometry — pores, wrinkles, scars

Depth sensors cannot resolve this. Shading can. This section is where the brief's
instruction to "investigate seriously" pays off.

## 5.1 Photometric stereo from a phone

The classical result: with ≥3 known light directions and a Lambertian surface, per-pixel
normals are a linear solve. With *unknown* lights, the solution is determined only up to
the **generalized bas-relief (GBR)** 3-parameter ambiguity. Modern work removes the GBR
via specularities inside a neural inverse-rendering loop (arXiv:2207.07815,
*Self-calibrating Photometric Stereo by Neural Inverse Rendering*, 2022-07-16) or via
NAS-designed light-calibration networks (arXiv:2110.05621)
[paper, export.arxiv.org, 2026-08-28].

**But for our purposes the GBR may not need removing at all** — see §1.1. A stable GBR
is a stable bias. `[inference]`, untested, high value if true, cheap to test.

Phone-specific: *Shape-from-Shifting: Uncalibrated Photometric Stereo with a Mobile
Device* [paper, secondary via academia.edu listing, 2026-08-28 — primary not fetched];
*Lightweight Photometric Stereo for Facial Details Recovery* (arXiv:2003.12307).
**REPEATABILITY: no published data found** for any phone photometric-stereo pipeline —
the entire literature reports Mean Angular Error against ground-truth normals, never
between-session agreement on the same real skin. This is the metric we care about and
it does not exist. Generating it would be a genuine contribution and a moat.

## 5.2 Near-field / point-light photometric stereo — the metric-scale route

Under a *near* point light (the phone flash at arm's length is emphatically near-field),
irradiance depends on `1/d²` and on the *angle to a light at a known finite position*.
Because the falloff is depth-dependent, the depth scale enters the image formation
model and is, in principle, observable — unlike the far-field case where it is not.
`[inference]` on the identifiability claim: I searched `"near-field" AND "photometric
stereo"` on arXiv and read the returned set; **none of the 8 papers explicitly states
that near-field illumination resolves the bas-relief ambiguity or yields metric depth**
[primary, export.arxiv.org, 2026-08-28]. The physics is standard but the citation I
want (Papadhimitri & Favaro, *Uncalibrated Near-Light Photometric Stereo*, BMVC 2014)
was not retrievable this session — `UNVERIFIED (training-knowledge)`, flagged.

Useful found artefacts: **LUCES** (arXiv:2104.13135) and **LUCES-MV** (arXiv:2412.16737)
are real near-field point-light PS datasets — the right benchmark to test any pipeline
we build. *Fast Light-Weight Near-Field Photometric Stereo* (arXiv:2203.16515,
2022-03-30) reports **11.3° vs 13.3° Mean Angular Error** against the prior
optimisation-based SOTA, "45× faster", 52 images at 512×384 in ~1 s on a commodity GPU
[paper, abstract fetched verbatim, 2026-08-28]. 11° normal error is poor in absolute
terms; for *differential* texture statistics it may be ample.

## 5.3 Display photometric stereo — the screen is a programmable area light

**Differentiable Mobile Display Photometric Stereo (DMDPS)**, Ban, Kim, Choi, Yoon, Baek,
arXiv:2502.05055, submitted **2025-02-07**: "leverages a mobile phone consisting of a
display and a camera", with "a custom app enabling simultaneous pattern display and HDR
image capture", extending prior desktop display-PS (which required "a fixed desktop
imaging setup using a polarization camera and a desktop-scale monitor"). Evaluated on
3D-printed objects and a first dataset of fallen leaves; extracts surface normals and
albedos; "demonstrated improved normal reconstruction accuracy"
[paper, arxiv.org/abs/2502.05055, abstract fetched, 2026-08-28].

**This is a front-camera selfie protocol.** The screen displays a sequence of patterns
(or simply moves a bright region around), the front camera captures, and you get
multi-light data with *zero* extra hardware and ~2 seconds of user time. For eye bags,
crow's feet, nasolabial folds, forehead lines — front-camera regions — this is the
correct capture modality and it is almost unexploited in consumer products.

Browser feasibility: rendering patterns full-screen and capturing from `getUserMedia`
simultaneously is straightforward; the hard parts are (a) screen brightness must be
locked (no API for this in a PWA — a real limitation), (b) HDR capture, (c) the
display's own emission spectrum, which is device-dependent but **constant per device**,
i.e. another stable nuisance. `[inference]`.

## 5.4 Deflectometry — micron-class sensitivity on specular surfaces, from a phone

Deflectometry measures a **specular** surface by observing the *reflection of a known
pattern* and inverting for surface slope. It is absurdly sensitive because it measures
slope, not height, and slope errors amplify positionally.

- **Uncalibrated Deflectometry with a Mobile Device on Extended Specular Surfaces**,
  arXiv:1907.10700, 2019-07-24 — a "mobile hand held device" with screen and front
  camera, "high surface normal variation measurement **without offline calibration**"
  [paper, export.arxiv.org, 2026-08-28].
- **Accurate Eye Tracking from Dense 3D Surface Reconstructions using Single-Shot
  Deflectometry**, arXiv:2308.07298 v3, 2023-08-14 — single-shot phase-measuring
  deflectometry of **cornea and sclera**; "gaze error below 0.12° on model eye;
  0.46°–0.97° on human eyes" [paper, export.arxiv.org, 2026-08-28].
- Fusing polarimetric + deflectometric information gives "surface normals below 0.6°"
  on complex specular surfaces [paper, arXiv:2406.01994, 2024-06-04].
- Overview: *Deflectometry for specular surfaces: an overview*, arXiv:2204.11592.

**Why this matters for a body-measurement product.** Skin is not a mirror, but skin
with sebum has a specular lobe, and several targets *are* specular or near-specular:
the **cornea/tear film** (dry eye, and as a geometric reference), **nails** (nail
surface ridging, a real dermatological sign), **teeth**, **hair** (gloss and cuticle
condition), and **oily/shiny facial zones** (T-zone sebum — a thing people actually
track). Nobody in the consumer space is doing screen-based deflectometry on any of
these. **Verdict: ASSESS, with a strong recommendation to prototype on nails** (small,
flat-ish, easy to brace, specular, and "are my nail ridges worse" is a genuine
longitudinal question).

## 5.5 Digital Image Correlation on natural skin texture

DIC is the experimental-mechanics workhorse: track sub-pixel displacement of image
"facets" between two images to get a full-field displacement and strain map. Normally
you spray a speckle pattern. **You do not have to** — "the speckle pattern can be
produced artificially ... or it can be the **natural texture of the surface**", and an
algorithm "SF-DIC has been proposed to measure deformations on biological skin by
natural textures" [paper, *Digital image correlation by natural textures on biological
skin*, ScienceDirect S0143816623000763; plus *Skin surface and sub-surface strain and
deformation imaging using OCT and DIC*; and a granted US patent 10,555,697 "Digital
image correlation for measuring skin strain and deformation" — **secondary summaries,
primaries not fetched**, 2026-08-28].

Note the **patent**: US 10,555,697. Anyone shipping DIC-on-skin needs a freedom-to-
operate read. Flagged for `licenses/`.

There is also a lovely cross-use: *Single-image camera calibration with model-free
distortion correction* (arXiv:2403.01263 v2, 2024-06-24) uses **DIC with speckle
patterns** to map lens distortion "up to the outermost regions"
[paper, export.arxiv.org, 2026-08-28] — i.e. DIC can calibrate the camera *and* measure
the skin, with one code path.

**Transfer:** for "track this exact patch of my left forearm", DIC is arguably a better
formulation than feature-based registration. It is dense, sub-pixel, designed for
low-contrast natural texture, and it produces a *strain* field — which is the
physically meaningful quantity for skin laxity/elasticity questions that a
displacement field is not.

## 5.6 Standardised surface-texture parameters — stop inventing metrics

**ISO 25178-2** defines the *areal* surface texture parameter set (height parameters
Sa/Sq/Sz/Ssk/Sku, spatial, hybrid, and functional families); **ISO 16610** defines the
filtering (Gaussian, robust Gaussian, spline) that separates **form**, **waviness** and
**roughness** at defined cut-off wavelengths.
`UNVERIFIED (training-knowledge)` — iso.org returned **HTTP 403** to both fetch attempts
(`iso.org/standard/74591.html` and the OBP viewer), so I could not verify the current
edition or the exact parameter list from primary source. Flagged.

**Why it matters anyway:** "wrinkles" vs "fine lines" vs "face shape" is *literally* a
scale-separation problem, and surface metrology has a standardised, defensible answer
(choose λc, filter, report Sa on the roughness band). Inventing a bespoke "wrinkle
score" when an ISO parameter exists is both more work and less defensible. Also note
the parameters are **scale-dependent**: they are only comparable across sessions if the
sampling interval (mm/pixel) is the same — which loops back to metric scale (§3).

---

# 6. Statistics of change — the layer the product actually sells

## 6.1 Reference Change Value: the formula for "is this change real, for you"

Laboratory medicine has an exact, deployed answer. Total variation on a repeated
measurement of a stable individual is `√(CV_A² + CV_I²)` where `CV_A` is **analytical**
(instrument) variation and `CV_I` is **within-subject biological** variation. The
**Reference Change Value** is then
`RCV = √2 · Z · √(CV_A² + CV_I²)` (Z = 1.96 for 95% two-sided, 1.65 one-sided).
`UNVERIFIED (training-knowledge)` on the exact algebra — the primary sources I could
reach state the *components* and worked values rather than the formula, because it is
assumed knowledge in that field. Worked examples verified:

- Creatinine: "pooled-CV_a = **2.5%**, CV_i = **4.7%**, and **RCV = 19%**"
  [paper, *Biochemia Medica*, 2026, Europe PMC REST, 2026-08-28] — note 19% ≈
  1.96·√2·√(2.5²+4.7²) = 14.8%... which does **not** match, indicating they used a
  different Z or a log-normal/asymmetric variant. **Kept as a contradiction**: the RCV
  formula has several variants (normal vs log-normal, symmetric vs asymmetric,
  one- vs two-sided) and they give materially different thresholds. Do not implement
  from memory.
- Anti-Müllerian Hormone: "CV_I was **3.5%** ... CV_G was **34.72%**"; "asymmetrical
  RCV was **+9%** for increases and **−8.2%** for decreases"
  [paper, *Clinica Chimica Acta*, 2026] — an explicit asymmetric RCV.
- Serum magnesium: RCV ≈ **12%**; erythrocyte magnesium critical difference ≈ **22%**
  [paper, *Clinica Chimica Acta*, 2026].
- Baseline cortisol in dogs: "unidirectional reference change value ... **77.3%** with
  95% probability" [paper, *Front Vet Sci*, 2026].
[all via Europe PMC REST, 2026-08-28]

**The index-of-individuality point.** When `CV_I ≪ CV_G` (AMH: 3.5% vs 34.7%), the
population reference range is nearly useless for an individual and only *personal*
change detection is informative. **That ratio is the mathematical justification for
this entire product.** Body/appearance metrics almost certainly have very low
individuality indices (your forearm skin texture is far more like your own last month
than like anyone else's), which means population-normed "you are in the 60th
percentile" framing is weak and **personal-baseline framing is strong**. That is a
positioning argument grounded in a number.

Tooling: **the BV calculator** — "a free, open-source web app for estimation of
within-subject and between-subject biological variation", Çubukçu, Carobene, Aarsand et
al., *CCLM*, 2026, delivering "CV_I and CV_G data with 95% confidence intervals"
[paper, Europe PMC REST, 2026-08-28]. A web app doing exactly our statistics, already
open source. Worth reading before writing ours.
Methodology note from the same corpus: modern BV studies estimate components by
"classical ANOVA, a linear mixed-effects model, and a Bayesian approach"
[paper, *Clin Chim Acta*, 2026] and by "nested ANOVA and Bayesian hierarchical
modeling" [paper, *Ann Lab Med*, 2026] — i.e. the hierarchical Bayesian measurement-
error model the brief asked about is the *current practice* here, not an exotic idea.

## 6.2 Personal setpoints are real and stable — the strongest external validation found

> **Haematological setpoints are a stable and patient-specific deep phenotype.**
> Foy BH, Petherbridge R, Roth MT, et al. **Nature, 2025.**
> Routine CBC indices "fluctuate around stable values or setpoints" that are
> "patient-specific, with the typical healthy adult's nine CBC setpoints
> **distinguishable as a group from those of 98% of other healthy adults**". Setpoints
> "persist for at least 20 years" and define patient-specific reference intervals.
> [paper, Europe PMC REST, 2026-08-28]

If nine blood indices identify you against 98% of the population and hold for two
decades, the analogous claim for morphological and dermatological measures is highly
plausible, and the modelling approach (setpoint + fluctuation, per person) is the right
one. **Personalised reference intervals** are then computed from a *prediction interval*
model: Coskun (*Biochem Med*, 2024) frames it as "an interval based on historical data
where future measurement results can be located" with a "set point and total variation
around it, both calculated from repeated measurements during steady-state conditions"
[paper, Europe PMC REST, 2026-08-28]. Empirical designs: 200 healthy individuals with a
prediction-interval model [*Int J Lab Hematol*, 2026]; **six months, monthly
measurements, 40 participants** for bone-turnover markers [*CCLM*, 2026] — a useful
sample-size and cadence anchor for our own validation study.

## 6.3 Test-retest metrics: the actual acceptance numbers used in anthropometry

Verified figures worth pinning to the wall, all [paper, Europe PMC REST, 2026-08-28]:

- **Acceptability criteria used in the field**: "TEM ≤ 2 cm; %TEM ≤ **1.5%**; R ≥
  **0.80**" — met in 75% of 56 hand dimensions when replacing calipers with a 2D
  flatbed scan; small features (finger-joint breadths < 25 mm) degraded to
  %TEM 2.25–4.90% [*Work*, 2026]. **Small features are where digital methods fail** —
  directly relevant to knuckles, nail folds, eye bags.
- **Smartphone 3D height measurement (Child Growth Monitor, Nepal)**: intra- and
  inter-rater **TEM 0.5 cm**, reliability **0.990 / 0.992**; **inter-method TEM 0.7 cm**
  vs standard measurement; 93.1% accuracy for stunting detection
  [*Lancet Reg Health SE Asia*, 2026]. This is the best independently-published
  phone-anthropometry repeatability number I found this session.
- **Calf circumference**: TEM 0.47–0.60 cm (~1.5% relative), MDC **1.30–1.67 cm**, and
  the killer sentence: "**wide limits of agreement preclude interchangeability at the
  individual level**" [*Clinical Nutrition*, 2026]. Read carefully: this is a statement
  about *agreement between protocols*, not about *within-protocol longitudinal
  sensitivity*. Those are different numbers and the literature routinely conflates them.
  Our product lives on the second.
- Multi-site national survey: best %TEM for weight (0.26–0.92) and height (0.43–0.86);
  worst for mid-upper-arm circumference (2.59–3.20) and waist (2.35–2.95); whole-sample
  ICC > 0.90 for most parameters [*Eur J Clin Nutr*, 2024]. **Circumferences are the
  hard ones**, consistently.
- Skinfolds: "17 anatomical skinfold sites and **31 distinct technical descriptions**";
  protocols "are not interchangeable" [*Adv Nutr*, 2026]. A warning about metric
  definition: the *definition* is part of the measurement, and a compiler that silently
  changes definition between sessions destroys the series.

**Chain of formulas** (the standard ones, `UNVERIFIED (training-knowledge)` on exact
constants, universally used):
`SEM = SD·√(1−ICC)`; `SDC/MDC₉₅ = 1.96·√2·SEM ≈ 2.77·SEM`; `TEM = √(Σd²/2n)`;
`%TEM = TEM/mean·100`; `R = 1 − (TEM²/SD²)`. Multiple retrieved studies confirm the
*usage* pattern — "relative reliability ... ICC, and absolute reliability ... SEM and
SDC" [*Neuroscience*, 2026] — without printing the algebra.

## 6.4 Event vs trend: ophthalmology has already run this experiment

Glaucoma monitoring is the closest deployed analogue to our product: repeated noisy
measurements of one person, asking "is it getting worse", with commercial software
(Guided Progression Analysis) shipping both designs.

- **Event-based** — flag a change that exceeds limits derived from **test-retest
  variability measured in a stable cohort**.
- **Trend-based** — regress the series on time and test the slope.

Head-to-head on OCT rim measurements: "Event-based analysis was better than trend-based
analysis because it detected progression in more patients" — **52.4% vs 9.7%**
(P<0.001) — and **earlier**, "mean **30.7 months vs 56.2 months**"
[paper, *Journal of Glaucoma*, 2025, Europe PMC REST, 2026-08-28].
Agreement *between* progression definitions is only 67.0–85.1%, with kappa 0.11–0.54
across test patterns [paper, *TVST*, 2025] — i.e. **the choice of change-definition
dominates the answer**, which is a sobering result for a product that will pick one
automatically. A functional GEE model detected progression in 54.4% vs 21.4–34.4% for
conventional rates [paper, *Int J Ophthalmol*, 2026]. And a deep model was built
specifically to distinguish "progression from age-related change"
[paper, *Am J Ophthalmol*, 2024] — a confound we will have too (ageing vs the
intervention the user is running).

**Transfer:** ship **event-based** detection first (it needs only a test-retest
variability model, which §6.1/§6.3 give us, and it fires sooner), and add trend-based
as a slower, more confident confirmation. And **report which definition was used** —
because per TVST 2025 the definitions disagree a third of the time.

## 6.5 Sequential/anytime-valid testing — the user checks every day

A user who opens the app daily is **continuously peeking** at the data. Fixed-sample
p-values are invalid under peeking; the correct machinery is sequential.

- SPRT adapted with Z-statistics for online experimentation, "enabling early stopping
  for efficacy and futility while controlling Type I/II errors under continuous
  monitoring" [paper, arXiv:2606.24871, 2026-06-23].
- "A closed-form sample size correction for always-valid inference with optional
  stopping" [paper, arXiv:2606.18366, 2026-06-16].
- Nonparametric sequential test combining bootstrap with mixture-SPRT for continuous
  monitoring [paper, arXiv:1610.02490 v4].
- Quickest change detection with repeated one-sided SPRT to minimise detection delay
  [paper, arXiv:2504.07493, 2025-04-10].
[all primary, export.arxiv.org, 2026-08-28]

**Transfer:** the answer to "are my eye bags improving?" should be one of
{*not yet enough data* / *improving* / *worsening* / *no change detectable*}, produced
by an anytime-valid procedure, with an accompanying **"we'll know by ~date X"**
estimate computed from the current variance components. That last item is a genuinely
delightful, differentiated product feature and it falls directly out of a D-study
(§1.3) crossed with a sequential test.

## 6.6 Trajectory models: SITAR and functional data analysis

Once change is established, the series needs a model. **SITAR** (SuperImposition by
Translation And Rotation) is a shape-invariant mixed-effects growth model with **three
random effects — size, tempo (timing), and velocity (intensity)** — that superimposes
each individual's curve onto a common spline
[paper, multiple: *Ann Hum Biol* 2026 (SITAR-d adds a fourth "post-growth" random
effect for post-pubertal variability); *Front Pediatr* 2024; *Arch Dis Child* 2025;
via Europe PMC REST, 2026-08-28]. Alternatives in the same corpus: fractional
polynomials, Berkey-Reed structural models, and **P-spline mixed-effects models**
[paper, medRxiv, 2025].

**Why SITAR specifically fits us:** its three parameters map cleanly onto the questions
users ask — *size* ("how much"), *tempo* ("when did it start changing"), *velocity*
("how fast"). It is a better output vocabulary than a slope.

## 6.7 Conformal prediction — where it fits and where it does not

`capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md` already covers conformal
prediction. My addition is the **exchangeability problem**, which is severe here: "in
time-series settings, the exchangeability assumption underlying CP is often violated
due to temporal dependencies" [paper, via search summary of the CP-for-time-series
corpus, 2026-08-28]. The relevant adaptations: **Adaptive Conformal Inference** (Gibbs
& Candès 2021 — adapts the miscoverage rate from historical miscoverage frequencies),
Ensemble Conformalized Quantile Regression, Bellman Conformal Inference
(arXiv:2402.05203), *Conformal Predictions for Longitudinal Data* (arXiv:2310.02863),
and online CP for multi-step forecasting (arXiv:2410.13115)
[paper, export.arxiv.org / search summary, 2026-08-28].

Honest assessment: conformal prediction is the right tool for **per-session
measurement uncertainty** (calibrate on held-out repeat captures), and a poor fit for
**trend uncertainty**, where the variance-components / RCV / sequential machinery above
is more appropriate and far more interpretable to a user.

## 6.8 GUM — the grammar for stating an uncertainty

The JCGM documents are **free** and define the international convention:
JCGM 100:2008 (**GUM**, plus Amd.1:2026 on "Nonlinearity in measurement models"),
**JCGM 101:2008 Supplement 1 — "Propagation of distributions using a Monte Carlo
method"**, JCGM 102:2011 Supplement 2 (multiple output quantities),
JCGM GUM-6:2020 (developing and using measurement models), JCGM GUM-5:2026 (examples),
JCGM 106:2012 (uncertainty in conformity assessment), JCGM 200:2012 (**VIM**, the
vocabulary) — all free to download
[primary, bipm.org/en/committees/jc/jcgm/publications, 2026-08-28].

**Practical read:** Supplement 1 (Monte Carlo) is the one to implement. Our measurement
chain (pixel → normal → surface → geodesic circumference) is strongly non-linear, so
the classical linearised GUM law of propagation is inappropriate; Monte Carlo
propagation is trivial to implement, embarrassingly parallel, and runs fine in a Web
Worker. **VIM** is worth reading purely to stop the team using "accuracy", "precision",
"trueness", "repeatability" and "reproducibility" interchangeably — those are five
distinct defined terms and the brief's whole thesis depends on the distinction.

## 6.9 Cointegration — removing a shared nuisance drift

Structural health monitoring has our exact problem: detect small structural change
when temperature and humidity move the observables more than damage does. Their
solution is borrowed from econometrics: **cointegration** — "a method of normalising
time series data with respect to one another" to remove temperature/environmental
effects from natural-frequency measurements, "enabling clearer detection of structural
changes" [paper, arXiv:2212.11727, *A topological analysis of cointegrated data: a Z24
Bridge case study*, 2022-09-12]. Newer work uses latent-variable models for
"simultaneous EOV [environmental and operational variation] identification and removal",
with cointegration as the baseline [paper, arXiv:2608.11995, 2026-08-12].
[both primary, export.arxiv.org, 2026-08-28]

**Transfer:** track several correlated measurements simultaneously (e.g. six facial
landmarks' inter-distances, or several skin sites' redness). Find the linear
combination that is **stationary** under the nuisance (hydration, time of day, sleep,
weight fluctuation) — that combination is your low-noise instrument. This is the same
mathematical move as EPO (§4.5) and as the differential-photometry model (§4.3), and
the recurrence of the pattern across three unrelated fields is itself evidence that it
is the right move.

---

# 7. Deformable geometry — the correct model of a breathing, swaying human

## 7.1 NRSfM: mature, and the scale problem now has an answer

NRSfM "relies on motion and deformation cues for 3D recovery of deformable surfaces and
is more generally applicable than single-frame template-based approaches"; input is 2D
point tracks across images, output is per-view pose and 3D shape
[paper, arXiv:2210.15664, *State of the Art in Dense Monocular Non-Rigid 3D
Reconstruction*]. Benchmarks exist: the MoCap benchmark (Drink, Pickup, Yoga, Stretch,
Dance, Face, Walking, Shark) and the **NRSfM Challenge** dataset with five deformation
types (Articulated, Balloon, Paper, Stretch, Tearing)
[paper, arXiv:1801.08388, *A Benchmark and Evaluation of Non-Rigid Structure from
Motion*]. Recent: *Temporally-smooth Procrustean Alignment and Spatially-variant
Deformation Modeling* (arXiv:2405.04309, 2024); *Neural Dense NRSfM with Latent Space
Constraints* (MPI, vcai.mpi-inf.mpg.de/projects/Neural_NRSfM/);
*Structure from Articulated Motion* (arXiv:1905.04789) — explicitly "without training
data", which is attractive for a no-egress product.
[all primary, export.arxiv.org, 2026-08-28]

The important 2025 development: **Con-NRSfM** — *Non-Rigid Structure-from-Motion via
Differential Geometry with Recoverable Conformal Scale*, Chen, Zhang, Parashar, Zhao,
Huang, arXiv:2510.01665, submitted **2025-10-02**. It handles **conformal** deformations
(a superset of isometric), and its headline is that it computes "local conformal scale
accurately — a capability that prior approaches fail to achieve", by **decoupling the
constraints on depth and conformal scale**, which were previously inseparable, and
dropping the "locally planar surface" assumption
[paper, arxiv.org/abs/2510.01665, abstract fetched, 2026-08-28].

Human skin under motion is *not* isometric (it stretches) but is closer to conformal
than to arbitrary. Recovering local conformal scale is, physically, recovering **local
skin stretch** — which is both a nuisance to remove and, for laxity questions, a signal.

## 7.2 Shape-from-Template — the composition that kills multi-view

**This is the formulation I would most want the team to understand.** SfT takes a
*known* 3D template of the object plus a *single* image, and recovers the deformed 3D
shape. Under an isometric (or conformal) deformation assumption the problem is
**well-posed and analytically solvable** — a result due to Bartoli and collaborators.

Recent arXiv-verified work: *Shape-from-Template with Generalised Camera*
(arXiv:2508.13791, 2025-08-19) — a **convex programming** framework, i.e. globally
solvable; *Image-Guided SfT Using Mesh Inextensibility Constraints* (arXiv:2507.22699,
2025-07-30); *Generalizing SfT to Topological Changes* (arXiv:2511.03459, 2025-11-05);
*φ-SfT: Shape-from-Template with a Physics-Based Deformation Model* (arXiv:2203.11938,
2022); *Physics-guided SfT ... through Neural Surrogate Models* (arXiv:2311.12796);
*DefSLAM* (arXiv:1908.08918) is the isometric SLAM instantiation
[all primary, export.arxiv.org, 2026-08-28].

**The composition.** Our product has something the SfT literature usually lacks: a
legitimate reason to already possess a per-user template. Spend user friction **once**
(a careful, guided, multi-view onboarding capture, five minutes, maybe once a quarter)
to build a personal template. Then **every subsequent daily capture is a single photo**,
and shape recovery is a well-posed SfT solve against that template rather than an
ill-posed monocular reconstruction. This directly serves the brief's "capture friction
is a first-class cost" principle: it concentrates all the friction in one rare event
and makes the frequent event nearly free.

It also composes with §1.2: the personal template *is* Reuter's within-subject template.
Two independent literatures converge on "build a per-subject reference and register
everything to it".

**REPEATABILITY: no published data found** for SfT applied to human body surfaces
across sessions. The literature evaluates on paper, cloth, and phantom deformations.

## 7.3 Intrinsic shape descriptors — comparing sessions without correspondence

**shapeDNA / Laplace–Beltrami spectrum** (Reuter, Wolter, Peinecke, *Computer-Aided
Design*, April 2006): take the eigenvalues of the Laplace–Beltrami operator of a surface
or solid as a shape fingerprint. Key properties, verified: "the spectrum is an isometry
invariant, it is independent of the object's representation including parametrization
and spatial position", so "checking if two objects are isometric needs **no prior
alignment (registration/localization)** of the objects but only a comparison of their
spectra"; eigenvalues can be normalised for scale; volume, boundary length and Euler
characteristic are extractable from the spectrum. Applied to medical shape analysis by
Reuter, Niethammer, Wolter, Bouix, Shenton
[paper, reuter.mit.edu + graphics.stanford.edu course PDF + Semantic Scholar record,
2026-08-28].

**Note the same author appears here and in §1.2** — Martin Reuter did both shapeDNA and
the unbiased longitudinal template. Following that author's trail is the single highest-
yield citation chain I encountered on this axis, and it leads into the FreeSurfer /
Laboratory for Computational Neuroimaging body of work on **precision longitudinal
morphometry**, which is the most mature version of our problem that exists anywhere.

**Transfer:** for pose-confounded questions ("is my body shape changing" when the user
stands slightly differently every time), an **intrinsic, pose-invariant** descriptor
sidesteps the pose problem entirely rather than fighting it. Caveat: isometry-invariance
also means it is blind to *rigid* changes you might care about, and the spectrum is
sensitive to mesh topology and to boundary handling.

Related, newer: LBONet (arXiv:2411.08272, supervised spectral descriptors);
spectral graph wavelets (arXiv:1705.06250)
[paper, export.arxiv.org, 2026-08-28].

## 7.4 Functional maps and optimal transport for correspondence

`capabilities/registration/` already covers functional maps. My addition is the
**axiomatic vs learned** split, because it bears on repeatability:

Axiomatic (no training, therefore no training-distribution drift, therefore more
predictable session-to-session): *Structured Regularization of Functional Map
Computations* (arXiv:2009.14624), *Bilateral Operators for Functional Maps*
(arXiv:1907.12993), *Smooth Shells* (arXiv:1905.12512), *On Unsupervised Partial Shape
Correspondence* (arXiv:2310.14692, via Gromov distance, no functional maps at all).
Learned, with code: *Understanding and Improving Features Learned in Deep Functional
Maps* (arXiv:2303.16527, github.com/pvnieo/clover), *DPFM: Deep Partial Functional Maps*
(arXiv:2110.09994, github.com/pvnieo/DPFM), *Denoising Functional Maps* (arXiv:2503.01845),
*DiffuMatch* (arXiv:2507.23715, github.com/daidedou/diffumatch — which explicitly claims
"learned regularization leads to better results than **axiomatic** approaches").
Also *RINO: Rotation-Invariant Non-Rigid Correspondences* (arXiv:2603.27773, 2026-03-29)
using SO(3)-invariant features with complex functional maps.
[all primary, export.arxiv.org, 2026-08-28]

**The repeatability trade the brief asked me to name explicitly:** for our use case an
**axiomatic** method is likely *better* than the learned SOTA even though it loses on
the leaderboard, because a purely geometric operator applied to two meshes of the same
person gives a deterministic answer that varies smoothly with the input, whereas a
learned matcher can flip between plausible modes across sessions, producing a
**discontinuous** correspondence and hence a discontinuous measurement. Nobody measures
this — the benchmarks report geodesic error on shape pairs, never *stability of the
correspondence under a small perturbation of the same shape*.
**REPEATABILITY: no published data found.** A cheap and highly informative probe:
take one mesh, apply a tiny random perturbation, and measure how much the correspondence
moves, for an axiomatic method vs a learned one.

Optimal transport is heavily used for colour transfer (a large, active literature —
Sinkhorn variants, sliced/regularised OT, partial OT, Gromov-Wasserstein for GMM
spaces: arXiv:2605.30267, 2604.23944, 2503.19062, 2508.08476, 2310.11256, and ~10 more
[primary, export.arxiv.org, 2026-08-28]). **Caution:** OT colour transfer is a *cosmetic*
operation designed to make images look alike. Applying it before measurement would
**destroy the signal** — it maps one image's colour distribution onto another's, which
is precisely the change you were trying to detect. OT for colour has a place in
*display* (making the timeline look consistent to the eye) and no place in measurement.
That distinction should be enforced in code.

## 7.5 Visual hull / shape-from-silhouette

Silhouette methods remain relevant because they are robust, need no texture, and degrade
gracefully. From arXiv: *Human Body Measurement Estimation with Adversarial Augmentation*
(arXiv:2210.05667, 2022) estimates 3D body measurements from silhouettes and "improves
measurement prediction accuracy on real bodies by up to 10%"; *High-Resolution
Volumetric Reconstruction for Clothed Humans* (arXiv:2307.13282) uses a discretised
visual hull and claims "approximately 2 mm accuracy" (P2S);
*Approximate Differentiable Rendering with Algebraic Surfaces* (arXiv:2207.10606, Fuzzy
Metaballs) is a differentiable renderer that "excels at shape from silhouette" via
gradient descent — a lightweight analysis-by-synthesis option
[all primary, export.arxiv.org, 2026-08-28].

The visual hull is a strict *upper bound* on the true shape and cannot see concavities —
which is fine for circumference-like measures and useless for a groove like a
nasolabial fold. Its virtue for us is that silhouette extraction is comparatively
illumination-robust, so the *error term does not move with lighting* — which, per the
brief's first principle, may make it a better longitudinal instrument than a more
accurate but lighting-coupled method.

---

# 8. Compositions that make a hard capability unnecessary

Ranked by how much friction/complexity they remove.

| # | Composition | Replaces | Friction win | Risk |
|---|---|---|---|---|
| C1 | **Joint least-squares over in-frame reference sites** (`log I = z[t] + m[s] + Δ[s,t]`), per §4.3/§4.4 | Colour constancy, illuminant estimation, colour chart, intrinsic image decomposition — for all *relative* colour questions | Zero extra capture; user photographs several sites they already photograph | Requires the reference sites to actually be stable; a systemic change (tan, flush, illness) moves everything and the model absorbs it into `z[t]`, hiding real change |
| C2 | **Personal template + Shape-from-Template**, per §7.2 | Multi-view capture, NRSfM, monocular depth networks, per-session mesh fitting | Daily capture becomes ONE photo; friction concentrated in one quarterly onboarding | Template staleness if the body changes a lot; isometry/conformality assumption on skin |
| C3 | **Flash / no-flash differencing**, per §4.1 | Illuminant estimation, white-balance modelling, ambient-light instruction to the user | +1 frame, ~200 ms, invisible to the user | Needs linear pixels and torch access; iOS Safari torch support uncertain |
| C4 | **Direct change estimation (BSI-style boundary integration) on registered pairs**, per §1.2 | Two independent segmentations + subtraction; and much of the segmentation-accuracy problem | None — same captures, different maths | Requires good registration; requires symmetric/inverse-consistent processing |
| C5 | **Corneal-diameter internal ruler**, per §3.2 | Single-image focal-length estimation networks (and their non-commercial licences), fiducial cards, user-entered height | Zero — the eye is in the frame already for any face capture | Gaze/lid dependence; contact lenses; only works for face-containing captures |
| C6 | **`focusDistance` sweep as metric depth**, per §3.3 | ARKit/WebXR depth, stereo, IMU-VIO scale | ~0.5 s sweep | Chromium-only in practice; actuator setting, not a calibrated measurement |
| C7 | **EPO / PDS transfer set on device change**, per §4.5 | Recalibrating the entire history; or abandoning it | One short onboarding capture per new device | Needs the old device to still exist at transfer time — so **prompt for the transfer set proactively**, not reactively |
| C8 | **Screen as programmable light (display PS / deflectometry)**, per §5.3/§5.4 | Ring lights, external illuminators, depth sensors, macro lenses for fine surface | Front-camera selfie, 2 s | No API to lock screen brightness in a PWA; display spectrum varies by device (but is constant per device) |
| C9 | **Axiomatic (untrained) correspondence and registration where possible**, per §7.4 | Learned matchers whose mode-flipping creates discontinuous measurements | None | Loses accuracy on benchmarks; may fail on large deformation |
| C10 | **Event-based change detection from a variance-components model**, per §6.4 | Trend fitting that needs many sessions before it says anything | Answers arrive ~2× sooner (30.7 vs 56.2 months in the glaucoma head-to-head) | Higher false-positive rate; needs an honest test-retest model first |

---

# 9. Contradictions, negative results, and honest failure modes

## 9.1 Contradictions with the brief's framing

1. **"Unknown focal length is one of our dominant error terms."** Mathematically it is
   dominant for *absolute* measurement and near-irrelevant for *longitudinal* measurement
   under a fixed device and protocol. The dominant *longitudinal* term is
   **undetected protocol change** (lens switch, new phone, different distance regime),
   which is a detection/bookkeeping problem, not an estimation problem. Reallocating
   effort from "estimate f better" to "detect when f changed and re-anchor" is, I think,
   the correct call, and it is cheaper.

2. **The best single-image calibration model is licence-blocked, and that is a good
   thing.** PerspectiveFields being Adobe-noncommercial forces the internal-ruler and
   flash-geometry routes (§3.2, §4.1), which are *more* repeatable because they depend
   on the subject's own invariants rather than on a network's generalisation.

3. **"Prize monocular, seconds-not-minutes."** Broadly right, but §7.2 shows the optimal
   friction allocation is *not* uniform: one expensive template capture buys many cheap
   ones. A strict "never ask for more than 5 seconds" rule would forbid the very thing
   that makes 5-second captures work.

4. **Absolute-agreement studies are being read as if they were repeatability studies.**
   The calf-circumference result — "wide limits of agreement preclude interchangeability
   at the individual level" [*Clinical Nutrition*, 2026] — is routinely cited as evidence
   that a method is unusable, when it only shows two *protocols* disagree. Our product
   never mixes protocols within a series. The workspace's existing rule about not
   substituting accuracy for repeatability needs a matching rule: **do not read
   between-method LoA as within-method SDC.**

5. **G-theory is a superset of Gauge R&R, which `ADJACENT_INDUSTRY.md` §5.2 proposes.**
   Not a contradiction so much as a consolidation: adopt G-theory and get Gauge R&R,
   ICC, SEM and SDC as special cases, plus the D-study which Gauge R&R does not provide.

6. **Optimal transport shows up as a "shape correspondence" tool in the brief's seed
   list, but its dominant application in the literature is colour transfer** — and using
   it for colour in this product would erase the signal (§7.4). A seed term can point at
   an actively harmful technique.

## 9.2 Negative results worth not re-discovering

- **Image-derived ITA under uncontrolled lighting: 22.9% classification accuracy**
  [*Skin Res Technol*, 2026]. Absolute skin-tone-from-selfie is not viable.
- **Data-driven RGB→spectral reconstruction**: "published performance significantly
  exceeds real-world results", metameric ambiguity, fundamental ill-posedness
  [arXiv:2401.03835]. Do not build melanin/haemoglobin indices on a spectral-recovery net.
- **Small features fail in digital anthropometry**: finger-joint breadths < 25 mm
  degraded from %TEM ≤ 1.5% to 2.25–4.90% [*Work*, 2026]. Knuckle-swelling and
  eye-bag questions are in the hard regime, not the easy one.
- **Geometric-morphometric measurement error is dominated by the operator, not the
  instrument**: Procrustes ANOVA attributes ~27% of variation to interobserver error,
  ~20% each to specimen presentation and imaging device, ~12% to intraobserver error;
  inter-operator digitisation can account for >30% of sample variation
  [paper, *PLOS One* 2018 (PMC5963746); *Ecology and Evolution* 2020, via search summary,
  2026-08-28]. **In our product the "operator" is the user**, and this says user
  positioning will dominate the error budget. That is an argument for automating landmark
  placement *and* for aggressively constraining/guiding pose at capture time.
- **Progression definitions disagree with each other a third of the time**
  (agreement 67.0–85.1%, kappa 0.11–0.54) [*TVST*, 2025]. The compiler's choice of
  change-definition is a first-class, user-visible decision, not an implementation detail.
- **Rolling shutter introduces systematic geometric bias under motion**
  [arXiv:cs/0503076, arXiv:2108.07200]. Static braced capture is geometrically safer.
- **Theseus is 19 months stale** (last push 2025-01-16) despite 2,055 stars. Do not
  take a dependency on it.

## 9.3 Where a formulation could not be verified — stated, not hidden

- **IR-MAD's invariance theorem**: the DTU primary PDF exceeded the 10 MB fetch limit.
  The invariance claim here rests on a secondary summary plus the CCA construction. Read
  Nielsen 2007 (IEEE TIP) before implementing.
- **`"network design" AND "bundle adjustment"` → 0 arXiv results**; **`"Cramer-Rao"
  AND ("3D reconstruction" OR "structure from motion" OR "photogrammetry")` → 0 arXiv
  results** [primary, export.arxiv.org, 2026-08-28]. Photogrammetric network design and
  precision-bound analysis are real, mature, and simply not on arXiv. Search ISPRS,
  *Journal of Applied Geodesy*, *Photogrammetric Record*, FIG proceedings.
- **Geodetic congruency testing / deformation analysis**: Europe PMC returned only TLS
  papers in *Sensors*. The canonical references (Pelzer, Niemeier, Caspary) are books.
  `UNVERIFIED (training-knowledge)`.
- **ISO 25178 / ISO 16610 / ISO 20685**: iso.org returned **HTTP 403** on both attempts.
  Editions and exact parameter lists unverified.
- **RCV algebra**: verified components and worked values; the closed form itself is
  training-knowledge, and one retrieved worked example (creatinine, RCV 19%) does **not**
  reconcile with the symmetric two-sided formula, indicating variant selection matters.
  **Do not implement RCV from memory.**
- **Near-light PS resolving the GBR ambiguity**: none of 8 arXiv near-field PS papers
  states it. `UNVERIFIED (training-knowledge)`.
- **Tsumura ICA chromophore separation**: secondary summaries only; primaries not fetched.
- **Semantic Scholar API returned HTTP 429** on my one attempt, so citation-chain
  traversal was done manually via arXiv author/topic queries rather than by citation graph.

---

# 10. Licence audit — code vs weights, separated

| Artefact | Code licence | Weights / model licence | Verdict |
|---|---|---|---|
| **PerspectiveFields** | Adobe Research License — **noncommercial, no redistribution** [primary LICENSE, 2026-08-28] | Same terms; weights are "Research Materials" | **HOLD / REJECT for `src/`** |
| **3D Gaussian Splatting (INRIA reference)** | Custom — "may be used **non-commercially**, i.e., for research and/or evaluation purposes only"; "THE USER CANNOT USE, EXPLOIT OR DISTRIBUTE THE SOFTWARE FOR COMMERCIAL PURPOSES WITHOUT PRIOR AND EXPLICIT CONSENT"; commercial contact `stip-sophia.transfert@inria.fr` [primary LICENSE.md, 2026-08-28]. 23,593★ | n/a (no weights) | **REJECT** — and note that most human-avatar splatting forks inherit this |
| **gsplat** (Nerfstudio) | **Apache-2.0**, 5,602★, push 2026-08-20 | n/a | **ADOPT** if splatting is needed — the permissive escape hatch from the row above |
| **nvdiffrast** | NVIDIA Source Code License (1-Way Commercial): "only may be used or intended for use **non-commercially** ... research or evaluation purposes only and not for any direct or indirect monetary gain" [primary, api.github.com/.../license, 2026-08-28] | n/a | **REJECT** |
| **Mitsuba 3** | **BSD-3-Clause** [primary LICENSE, 2026-08-28], 2,901★, push 2026-08-28 | n/a | **ADOPT** for offline differentiable-rendering research |
| **FSL** (contains SIENA, FLIRT) | **Non-commercial only**; commercial requires an Oxford University Innovation licence [primary, fsl.fmrib.ox.ac.uk/fsl/docs/license.html, 2026-08-28] | n/a | **REJECT** — reimplement the algorithms on ANTs |
| **ANTs** | **Apache-2.0**, 1,497★, push 2026-08-28 | n/a | **ADOPT** (reference implementation; not browser-native) |
| **SymForce** | **Apache-2.0**, 1,637★, push 2026-08-27 | n/a | **TRIAL** — best on-device optimiser candidate |
| **Theseus** | **MIT**, 2,055★, **push 2025-01-16** | n/a | **HOLD** (staleness) |
| **Ceres Solver** | GitHub `NOASSERTION`; BSD-3-style `UNVERIFIED` | n/a | **ASSESS** — read LICENSE before use |
| **COLMAP** | GitHub `NOASSERTION`; BSD-3 variant `UNVERIFIED` | n/a | **ASSESS** — desktop-only anyway |
| **OpenCV / opencv.js** | **Apache-2.0**, 90,635★ | n/a | **ADOPT** |
| **scikit-image** (`phase_cross_correlation`) | BSD-3 `UNVERIFIED (training-knowledge)` | n/a | **ADOPT the algorithm** (Guizar-Sicairos 2008) — it is ~80 lines, port it |
| **probreg** (CPD, GMMReg, FilterReg, Bayesian CPD) | **MIT**, 990★, push 2026-07-21 | n/a | **ADOPT the algorithms** |
| **geomstats** | **MIT**, 1,516★, push 2026-08-21 | n/a | **ASSESS** — reference for Riemannian shape statistics |
| **GeneralizIT** | **MIT**, 6★, push 2025-05-20 | n/a | **ADOPT theory, reimplement** |
| **DIC on skin** | — | — | **Patent risk: US 10,555,697** "Digital image correlation for measuring skin strain and deformation". FTO read required before shipping |

**Pattern to internalise:** in this corner of the field, *industrial and academic vision
labs* (Adobe, NVIDIA, INRIA) ship noncommercial licences, while *robotics* (SymForce/
Skydio, Theseus/Meta), *medical imaging* (ANTs), and *scientific computing* (Mitsuba,
OpenCV, geomstats, probreg) ship permissive ones. The classical-formulation route is
therefore not only more repeatable — it is also **systematically cleaner to license**.
That is a second, independent argument for the same build direction.

---

# 11. Self-interrogation passes

Per the mandate, run twice, and each answer was actually searched, not deferred.

## Pass 1 — "what have I not considered?"

Asked after §§3–5 were drafted. Answers, and what I then did:

1. *Longitudinal medical imaging* — searched → BSI, SIENA, GBSI, Reuter's within-subject
   template. **Became §1.2, the single most important section.**
2. *Laboratory medicine's change statistics* — searched Europe PMC → biological
   variation, RCV, personalised reference intervals, delta checks, the Nature setpoints
   paper. **Became §6.1–6.2.**
3. *Psychometrics' variance decomposition* — searched → G-theory, GeneralizIT. §1.3.
4. *Remote sensing's bitemporal machinery beyond what ADJACENT_INDUSTRY found* —
   searched → IR-MAD's CCA construction and its affine invariance. §4.4.
5. *Experimental mechanics* — searched → DIC on natural skin texture, and DIC used for
   camera calibration. §5.5.
6. *Optical metrology using the phone's own display* — searched → DMDPS and mobile
   uncalibrated deflectometry. §5.3–5.4.
7. *Forensic photo-anthropometry* — searched → corneal diameter as a photographic
   scale, n=296,887. §3.2.
8. *Metrology's uncertainty grammar* — fetched BIPM → the free JCGM/GUM set. §6.8.

## Pass 2 — "what have I still not considered?"

Asked after §§6–7 were drafted.

1. *Structural health monitoring* — the field whose entire problem is "small change
   under large environmental nuisance". Searched → **cointegration** for EOV removal
   (Z24 bridge). §6.9. **New.**
2. *Chemometrics / process analytical technology* — the field whose entire problem is
   "my instrument changed". Searched Europe PMC → **PDS, direct standardization,
   slope/bias, DANN transfer, LoRA-CT**, and **EPO** with a 56.88% → 0.16% batch-variance
   reduction. §4.5. **New, and I think the most immediately useful thing in this
   document after §4.3.**
3. *Observational astronomy* — the field whose entire problem is "measure a 0.1%
   brightness change through a variable atmosphere". Searched arXiv → **ensemble /
   differential photometry**, 2–4 mmag. §4.3. **New.**
4. *Ophthalmology's progression analytics* — the closest deployed analogue to our
   product's core question. Searched Europe PMC → **event vs trend**, with a head-to-head
   (52.4% vs 9.7%, 30.7 vs 56.2 months). §6.4. **New.**
5. *Sequential analysis* — because a daily user peeks continuously. Searched arXiv →
   **SPRT, always-valid inference, quickest change detection**. §6.5. **New.**
6. *Auxology* — because "growth trajectory" is a solved modelling problem. Searched
   Europe PMC → **SITAR** and its size/tempo/velocity parameterisation. §6.6. **New.**
7. *Plant phenomics* — because it is the same pipeline on a different organism.
   Searched Europe PMC → daily re-imaging of individual plants, cross-day point-cloud
   registration keyed on fixed features (pots as fiducials!), organ tracking at
   TrackAcc 88.10% [*Plant Phenomics*, 2026], heritability r² 0.52–0.93 as a
   reliability proxy [*Plant Phenomics*, 2026]. **The "pot as a permanent in-scene
   fiducial" idea transfers directly**: give the user a permanent physical anchor
   (a mark on a mirror, a specific chair) rather than asking them to reproduce a pose.
   §2 row 18.
8. *Digital medicine's evidence ladder* — searched → **V3 framework**, Goldsack et al.,
   *npj Digital Medicine* 2020, DOI 10.1038/s41746-020-0260-4: verification (does the
   sensor do what the spec says), analytical validation (does the algorithm produce
   correct measures from sensor data), clinical validation (does the measure relate to
   the clinical/behavioural state) [paper, Europe PMC REST, 2026-08-28]. This is the
   structure our own validation programme should adopt, and it distinguishes exactly the
   three things the workspace currently blurs.
9. *Geodesy* — searched, **found the gap, not the content** (§9.3). Recorded as a lead
   with the correct vocabulary rather than as a finding.

---

# 12. SATURATION

**Honest assessment, split by where I stopped versus where I ran out.**

**Saturated — new queries stopped producing new categories:**
- Single-image camera calibration. Converged on a small, well-known family
  (PerspectiveFields / CTRL-C / DeepCalib lineage / DiffCalib), all with the same
  licence and the same missing metric (repeatability). Further search would add names,
  not insight.
- Functional maps / shape correspondence. Twenty papers returned a clear axiomatic-vs-
  learned split and a stable set of code releases. The open question is empirical
  (correspondence stability under perturbation) and cannot be answered by more reading.
- Optimal transport for colour. Fifteen papers, all methodological variants of Sinkhorn;
  the product-relevant conclusion (do not use it for measurement) was reached early and
  nothing contradicted it.
- Next-best-view / expected information gain. Twenty papers, essentially all robotics/
  NeRF/3DGS active reconstruction with entropy or EIG criteria. Mature, portable,
  no surprises. The gap is that none of it is framed as *measurement-precision*
  optimisation, which is the geodetic network-design framing that arXiv does not carry.
- Test-time adaptation. Twenty papers; the honest conclusion is that TTA is mostly aimed
  at classification accuracy under corruption, not at *measurement stability*, and is a
  poor fit. Recorded as a soft negative.

**Not saturated — I ran out of budget or the sources refused me:**
- **Geodesy and photogrammetric network design.** Confirmed to exist, confirmed to be
  absent from arXiv/PMC, not yet read. This is the largest remaining known-unknown on
  this axis and I would prioritise it.
- **ISO standards** (25178, 16610, 20685, 5725). Blocked by HTTP 403. Need a library or
  a purchased copy.
- **The RCV formula variants.** Verified that variants exist and disagree; did not
  resolve which to use.
- **Near-light photometric stereo identifiability.** The specific theoretical claim
  (near-light breaks GBR) is asserted from training knowledge and was not confirmed.
- **Tsumura's chromophore separation primaries** and the skin-optics literature under it
  (Kubelka–Munk, Monte Carlo skin models, the Dawson erythema/melanin index formulas).
- **Citation-graph traversal.** Semantic Scholar 429'd; I substituted manual topic and
  author queries. Real forward-citation chasing (who cites Reuter 2012, who cites
  Nielsen 2007, who cites Bartoli's SfT) was not done and would likely surface more.
- **Web search entirely** — 192 of the 200 shared queries were consumed by the parallel
  wave before I started. Several categories here rest on a single index's coverage.

**Where I resisted early convergence, as instructed:** §4 has four independent
solutions to the same colour problem (flash differencing, ensemble photometry, IR-MAD,
EPO/PDS) rather than one; §3 has four independent routes to metric scale (corneal
ruler, `focusDistance`, flash falloff, template) rather than the obvious one; §6 has
three variance frameworks rather than declaring G-theory the winner. In each case the
*current leader* is named but the alternatives are kept, because the leader in each
group has a specific unverified assumption that could collapse it.

---

# 13. Still unexplored — concrete next queries, not vague gestures

1. **Photogrammetric network design and datum theory.** Search ISPRS Archives,
   *Journal of Applied Geodesy*, *Photogrammetric Record*, FIG. Terms: *zero/first/
   second/third-order design*, *criterion matrix*, *S-transformation*, *datum defect*,
   *free network adjustment*, *congruency test*, *Pelzer test*, *deformation analysis*.
2. **Forward citations of Reuter et al. 2012** (unbiased within-subject template) and of
   **Freeborough & Fox 1997** (BSI) — 25+ years of precision-longitudinal methodology
   with published SDC/SEM figures. This is the richest untapped vein.
3. **ISO 25178-2, ISO 16610-21, ISO 20685-1/2, ISO 5725** — obtain and read. Standardised
   texture parameters, filtering cut-offs, 3D-scanning anthropometry tolerances, and the
   trueness/precision vocabulary.
4. **RCV variant selection** — Fraser & Harris; EFLM Biological Variation Database
   methodology (`biologicalvariation.eu` returned an empty shell to my fetch, needs a
   browser); log-normal and asymmetric RCV; the index of individuality.
5. **Near-light photometric stereo identifiability** — Papadhimitri & Favaro BMVC 2014
   and forward citations; confirm or kill the "near light breaks GBR" claim.
6. **Skin optics primaries** — Tsumura's ICA papers; Dawson 1980 erythema/melanin index;
   Kubelka–Munk and Monte Carlo skin models; cross-polarised imaging geometry.
7. **Sclera / tooth as an in-frame white reference** — I hypothesised this in §4.3 and
   did not find literature for it. Search dermatology and computational-photography
   corpora for *sclera as reference white*, *in-image white reference skin colour*.
8. **Screen-brightness locking on mobile web** — a hard blocker for §5.3/§5.4 in a PWA.
   Check Screen Wake Lock adjacent proposals, `screen-brightness` permissions work, and
   whether measuring a known-reflectance in-frame patch can substitute.
9. **DIC-on-skin freedom-to-operate** — US 10,555,697 and its family; also 12,014,484.
10. **Correspondence-stability probe** (not a search — an experiment): perturb one mesh,
    measure correspondence displacement, axiomatic vs learned. This is the number the
    whole field is missing and we could publish it.

---

*End of MATHEMATICAL_FORMULATIONS.md — research axis: math. Companion to
`capabilities/*` (capability taxonomy, parallel wave) and to
`expansion/ADJACENT_INDUSTRY.md`, `expansion/SENSOR_SPACE_AND_NON_VISION.md`,
`expansion/FAILURE_MODES_AND_NEGATIVE_RESULTS.md`.*
