# Longitudinal measurement: within-person repeatability and canonicalisation

**Written:** 2026-08-28
**Status:** synthesis. Derived from the capability dossiers and expansion axes; nothing
here is new evidence except the arithmetic in §8, which is tagged `[inference]` and whose
script is archived in the session scratchpad.
**Primary inputs:** [`../capabilities/registration/LONGITUDINAL_CORRESPONDENCE.md`](../capabilities/registration/LONGITUDINAL_CORRESPONDENCE.md),
[`../capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md`](../capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md),
[`../expansion/MATHEMATICAL_FORMULATIONS.md`](../expansion/MATHEMATICAL_FORMULATIONS.md),
[`../expansion/ADJACENT_CLINICAL.md`](../expansion/ADJACENT_CLINICAL.md),
[`../expansion/gapfill/DEFORMATION_ANALYSIS_AND_CITATION_CHAINS.md`](../expansion/gapfill/DEFORMATION_ANALYSIS_AND_CITATION_CHAINS.md),
[`../expansion/gapfill/BIOLOGICAL_VARIATION_PARAMETERS.md`](../expansion/gapfill/BIOLOGICAL_VARIATION_PARAMETERS.md),
[`../expansion/personas/medimg.md`](../expansion/personas/medimg.md),
[`../expansion/personas/metrology.md`](../expansion/personas/metrology.md),
[`../expansion/personas/biomech.md`](../expansion/personas/biomech.md).
Adjudications inherited from [`../expansion/MISSING_CATEGORIES_AND_SATURATION.md`](../expansion/MISSING_CATEGORIES_AND_SATURATION.md).

---

## 0. The six sentences this document exists to establish

1. **A measurement in this product is not a number. It is a five-tuple** — value, frozen
   measurand version, **datum (S-basis)**, target identity, and a per-capture covariance —
   and four of those five fields do not exist in `src/domain/types.ts` today. Until they
   do, "the same physical target over time" is not merely unimplemented, it is
   **unrepresentable**.

2. **Registration strategy is fully determined by the target's stationarity class and
   nothing else** (§2). For 21 of the 176 corpus questions (`DIS` class) and 3 more
   (`MIG`), matching individual features is a *category error* that produces confident
   nonsense, and the correct primitive is a correspondence-free measure distance
   (varifold, §5.4), not better matching.

3. **Two of eighteen nuisance variables are cleanly factorable by existing technology; six
   are pure protocol; the rest are irreducible uncertainty** (§3). Registration technology
   solves less of this problem than the capture protocol does — which is uncomfortable but
   is what the evidence says, and it makes the protocol a first-class product output.

4. **A single scalar CV per metric is wrong, and wrong in the worst direction.** The
   detection limit is spatially variable and is worst exactly at silhouettes, creases and
   boundaries — which is exactly where change happens. Two independent fields document
   both failure directions on one dataset: a uniform survey-wide LoD retained systematic
   false positives, and a conservative additive registration term masked true change
   [paper, James, Robson & Smith 2017, *ESPL* 42:1769–1788].

5. **Adherence, not σ, is the binding constraint — and it imposes a hard floor, not a
   delay.** Under a purely exponential capture-decay curve with mean lifetime τ, the
   design matrix converges: `Sxx → τ³`, so the smallest ever-detectable rate is
   `2.80·σ/τ^1.5` *no matter how long you wait*. At the honest reference-class retention
   (median 5.5 days, τ ≈ 8 d) and σ = 0.8 cm, that floor is **3.0 cm/month** — three times
   the change the product is built to see (§8). `[inference]`

6. **Every number in §7 that we would want to borrow is either absent, same-session, or
   from a cloud pipeline.** The one experiment that closes this — AXIS-R1 (§9) — needs no
   new algorithm, no dataset licence, and no funding. It needs discipline, a phone, and
   about eleven weeks. It is simultaneously the highest-risk gap and the first publishable
   number of its kind in the field.

---

## 1. The formal problem

### 1.1 Statement

An observation is an image (or burst) `I_t` produced by

```
I_t  =  R( P( S(θ_t , φ_bio(t)) ; φ_geo(t) ) ; φ_pho(t) )   +   η_t
```

| Symbol | Meaning | Class |
|---|---|---|
| `θ_t` | the physiological state we are asked about | **signal** |
| `φ_bio(t)` | biological nuisance: pose, expression, breath, contraction, hydration, diurnal, cycle | nuisance |
| `S(·)` | the body surface / skin appearance those two jointly determine | — |
| `P(· ; φ_geo)` | projection: camera pose, distance, focal length, lens selection, rolling shutter | nuisance |
| `R(· ; φ_pho)` | radiometry: illuminant, ISP tone curve, CCM, AWB, HDR fusion, OS build | nuisance |
| `η_t` | sensor and quantisation noise | noise |

**Canonicalisation** is the map `I_t → Z_t` such that `Z_{t2} − Z_{t1}` is real change.
It is not a single inverse; it is four separable operations applied in a fixed order:

```
Z_t = ( m , B , u , z_t , Σ_t , π_t )
```

- `m` — the **frozen, versioned measurand specification**. Which anatomical plane, cited
  to a named protocol. "Waist circumference" is at least four different measurands wearing
  one name (WHO STEPS mid-rib-to-crest / NHANES iliac-crest / ISAK / "narrowest silhouette
  point"), and the four differ in *rank order and gap* as a function of body shape, so
  no fixed correction converts between them [persona, `personas/metrology.md` M5].
- `B` — the **S-basis (datum)**: the named landmarks or structures in whose frame `z_t` is
  expressed. This is geodesy's contribution and it is the single most under-appreciated
  field in the corpus: *"the four ISAK waist sites are four different S-bases for the same
  measurand"* [gapfill, `DEFORMATION_ANALYSIS…` §1.1]. Two epochs adjusted in different
  S-bases **cannot be differenced at all**; the coordinate differences are meaningless.
- `u` — the **target identity** (DICOM's Tracking UID pattern), stable across sessions,
  separate from the measurement and separate from the image.
- `z_t` — the value.
- `Σ_t` — the per-capture covariance, **allowed to be non-diagonal**. Kermarrec et al.
  (*Sensors* 19(17):3640, 2019) show that propagating a polar observation covariance to
  Cartesian coordinates yields a fully populated matrix, and that *"neglecting them
  completely — affects strongly the test statistics"*, with the effect **largest for small
  deformations near the noise floor** — i.e. worst in exactly our regime [paper, via
  `DEFORMATION_ANALYSIS…` §6].
- `π_t` — the **provenance record**: device model, physical camera, OS build, app version,
  CV-weights hash, achieved photometric control tier, locks read back after capture,
  reference-patch values. Absent entirely from `Scan` today.

**The design inversion this produces.** The engineering objective is *not* to estimate
`φ`. It is to **prove `φ` did not change, and detect when it did**
[`../expansion/MATHEMATICAL_FORMULATIONS.md` §1.1]. If `f` is locally separable as
`g(θ)·h(φ)` or `g(θ)+h(φ)`, every component of `φ` constant across sessions vanishes from
the difference. Unknown focal length, unknown absolute scale, the generalized bas-relief
ambiguity, the Procrustes datum, the photometric zero point — all are per-camera or
per-subject *constants* and therefore invisible to a longitudinal question. **Detecting a
lens change matters more than estimating the lens**, and it is a classification problem
with strong signal rather than an ill-posed estimation problem.

### 1.2 The one place this reasoning fails, and it fails hard

Scale propagates with degree-1 homogeneity. Circumference `C ≈ π[3(a+b) − √((3a+b)(a+3b))]`
is homogeneous of degree 1 in the pixel→cm factor `s`, so **a 1% scale error is 0.85 cm on
an 85 cm waist, exactly, with no attenuation** [`../capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md`
§3.4]. This is fine if `s` is *stably wrong* and fatal if `s` is *re-estimated per session*,
because then `δ(t)` injects a fresh 0.85 cm of independent noise into every capture.

> **Architectural decision, stated once and not revisited.** Estimate the metric scale
> factor **once per user per device, persist it, and re-estimate only on an explicit
> recalibration event.** If per-capture re-estimation is ever unavoidable, shrink it hard
> toward the persisted prior (Kalman update on `log s` with very small process variance).
> This is the single most consequential architectural choice in the product and it is a
> ten-line choice.

Corollary worth exploiting and currently unexploited: **ratio metrics cancel scale error
exactly.** `calfWaistIndex` and `shoulderWaistIndex` have `s` in both numerator and
denominator, so they are immune to the largest single error term in the pipeline. That is
a real, free advantage and it should be stated in the product
[`../capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md` §7.6].

### 1.3 What "the same physical target" means

Define the identity relation properly, because the answer differs by class. Targets `T_1`
at `t_1` and `T_2` at `t_2` are *the same physical target* iff there exists a deformation
`ϕ` in the admissible class `Φ` (determined by the anatomy and the S-basis) such that
`ϕ(T_1)` and `T_2` agree to within the level of detection.

The critical move: **for some classes the identity holds at the level of the atoms
(individual moles, individual follicles); for others it holds only at the level of the
measure.** A varifold — a measure on position × unoriented tangent plane — is exactly the
object that expresses "the same region, without claiming the same points"
[paper, Charon & Trouvé, *SIAM J. Imaging Sci.* 6(4):2547–2580, 2013]. That is not a
mathematical nicety; it is the difference between a correct answer and a fabricated one for
a quarter of the question corpus.

---

## 2. Stationarity class determines registration strategy — completely

This is the strongest structural finding in the registration surface and it comes from
[`../expansion/QUESTION_SPACE_STRESS_TEST.md`](../expansion/QUESTION_SPACE_STRESS_TEST.md)
§6.2, independently corroborated by the geodetic subset-hypothesis framing.

| `stat` | n in corpus | Identity holds at | Correct strategy | Correct failure mode |
|---|---|---|---|---|
| **PER** persistent (moles, scars, tattoos, tooth edges) | 55 | **atoms** | Constellation / point-set matching against surrounding invariant features. Barycentric coordinates on a template domain, not nearest-vertex. | *Confusion* — matched the wrong mole. Detectable and reportable. |
| **GLB** global shape (posture, rib flare, whole-body) | 63 | **surface** | Whole-surface alignment; a canonical-pose contract is the only thing that matters. | *Absorption* — a best-fit transform eats the change. See §2.1. |
| **DIS** distributional (hair density, pore field, freckle field) | 21 | **measure only** | Register the **region**; compare distributions (density, count/area, size histogram). **Varifold distance** where no measurand is well defined. | *Category error* — matching individual hairs produces confident nonsense. |
| **EPH** ephemeral (flush, transient erythema, post-exercise pump) | 26 | **within-session only** | Do not register across days at all. Register within a session, or against a same-day anchor. | *Aliasing* — a within-day oscillation read as a between-day trend. |
| **REC** recurrent-at-site (acne at follicles) | 8 | **site, not lesion** | Register the region; count at site. Individual lesions are not the same lesion; the follicle is. | Reporting lesion "persistence" that does not exist. |
| **MIG** migratory (hives, bruises, spreading ecchymosis) | 3 | **nowhere** | **Registration is impossible by construction.** Aggregate area / count / hue trajectory only. | Building lesion tracking and pointing it at urticaria. The clinical instrument (UAS7) is patient-reported *precisely because there is nothing stable to measure.* |

**Three consequences the schema must carry.**

1. `stat` is a required field on every target. It is not derivable from the body region; it
   is a property of the *phenomenon*. Hives and moles live on the same forearm.
2. The stationarity class becomes a **prior on which subset hypotheses are admissible** in
   the testing layer (§6.3) — it does not become a hard assumption that a landmark is
   fixed. Geodesy is explicit that reference points are *"just one subset, not to be
   treated differently from the other subsets"* [paper, Velsink 2015 §8].
3. `MIG` and `EPH` are **refusal classes for longitudinal claims**, and refusal is the
   hardest thing in this product for a competitor to copy.

### 2.1 The absorption failure, named

Two independent instances, one mechanism:

- MediaPipe's Face Geometry fits a similarity transform to a canonical face model. If that
  fit is free to absorb scale, **facial swelling or cheek fat change — which look like
  uniform scale — are silently cancelled** [`../capabilities/registration/LONGITUDINAL_CORRESPONDENCE.md`
  §3.2, `[inference]`]. Fix: estimate the canonicalising transform from a *rigid subset*
  (inner canthi, nasion, tragion) and measure soft tissue in that fixed frame.
- Dental Monitoring — the closest phone-based longitudinal precedent that exists — reports
  *"global deviation after best-fit alignment"*. A best-fit transform absorbs rigid and
  uniform-scale error into itself, making the statistic **structurally blind to scale
  drift, our most likely failure mode** [`../expansion/ADJACENT_CLINICAL.md` §7.2].

> **Invariant.** Never report a post-registration residual without also reporting the
> recovered transform. A residual alone cannot distinguish "nothing changed" from "the
> registration ate the change".

---

## 3. The nuisance-variable table

Disposition codes: **F** = existing technology factors it out · **P** = must be
protocol-controlled at capture · **S** = must be statistically modelled or carried as
uncertainty. Rows 1–18 are consolidated from
[`../capabilities/registration/LONGITUDINAL_CORRESPONDENCE.md`](../capabilities/registration/LONGITUDINAL_CORRESPONDENCE.md)
§5.2; rows 19–23 are added here from the camera persona, the ISP gap-fill and the
biomechanics persona, which that table predates.

| # | Nuisance | Measured magnitude | Disp. | Mechanism / fix |
|---|---|---|---|---|
| 1 | **Body pose** (limb angle, stance) | Degrades naive Euclidean matching to 0.44 match accuracy; ~11 mm of geodesic error even with a good coarse stage | **F** | Solved *in principle* by template/geodesic correspondence (0.83 vs 0.44 [paper, Skin3D]). Requires a canonical surface → SMPL licence trap. Cheapest partial fix is pose-guided recapture (**P**). |
| 2 | **Camera pose / distance / focal length** | 1% scale → 0.85 cm waist, 1:1 (§1.2). "Selfie effect": nasal base +30% at 12 in vs 5 ft [paper, PMID 29494735] | **F+P** | Roll/perspective recoverable per frame. Distance↔focal ambiguity is *not* monocularly resolvable without a scale reference. Persist `s`; report ratios where possible. |
| 3 | **Facial expression** | Reliability across a 3-month interval varies **r = 0.47–0.98 by expression**; nasolabial region worst [paper, PMID 30975563] | **P+S** | 3DMM identity/expression factorisation exists; its session stability is **unpublished** (gap G3). Do not trust automatic neutralisation. Protocol-prompt, model the residual. |
| 4 | **Breathing phase** | Not separately quantified; subsumed in row 5 | **P** | Capture at end-tidal expiration with an on-screen cue. No technology factors this out. |
| 5 | **Abdominothoracic postural tone** | **32 ± 5 mm** girth increase from voluntary diaphragmatic contraction, diaphragm descent 21 ± 3 mm [paper, *Nutrients* 2021, PMC7922384, n=16] | **P** | **The single largest error source in the product.** 6× the best published 3D-scanner waist TEM. No algorithm touches it. |
| 6 | **Muscle contraction / pump / DOMS** | Acute limb volume ~3%; eccentric-exercise elbow-flexor volume **+26.1 ± 4.3% at day 4**; arm circumference **>20 mm at day 4–5** [paper, exercise-inflammation literature via `gapfill/BIOLOGICAL_VARIATION_PARAMETERS.md` §1.3] | **P** | 4–20× the monthly hypertrophy signal. Add "started a new training block" as a **named, gating confound** in the compiler, not a footnote. |
| 7 | **Circadian stature / disc hydration** | **19.3 mm (1.1% of stature)** trough-to-peak; 54% lost in the first hour after rising; mechanistically 7.7–8.1 mm is disc height [paper, PMID 4002039, PMID 6600017; disc decomposition new this pass] | **P+F** | **F** if bands are defined from anatomical landmarks rather than height fractions. Today's `DEFAULT_BANDS` are height fractions, so the waist band migrates ~17 mm along the torso morning→evening from time of day alone. |
| 8 | **Heel-pad compression** | mean **4.4 mm** (0.8–8.9 mm), equilibrating over ~82 s standing [paper, PMID 15676749] | **P** | Same fix as row 7: stop deriving anatomy from total height. |
| 9 | **Postural sway during capture** | Test–retest bias 14 mL on a static model vs **up to 55 mL on live humans**, same scanner [paper, Ashby 2023, PMC10674972] | **P+S** | Shorter capture; multi-frame median. Irreducible floor for live subjects. |
| 10 | **Diurnal / postural limb oedema** | **+2% (+52 mL)** lower leg after 1 h upright; residual limb **±11%** diurnal; hand volume **+4.3% overnight rebound** [paper, Ashby 2023; PMC11611122; PMID 30853063] | **P+F** | The source study derived a **time-of-day correction** — cheaper and better than more captures. |
| 11 | **Menstrual cycle fluid** | +0.45 kg mass, ECW −0.474 kg, **MUAC −0.25 cm** across Q1 [paper, Kanellakis 2023, PMID 37395124]. **Contradicted** by a second BIA study finding no significant ECW difference — both preserved | **S** | Periodic covariate; regress on `sin/cos(2π·d/period)` or a cosinor seasonal component. **Never protocol-control it** — user-hostile. |
| 12 | **Overnight rostral fluid shift** | neck 41.7 → 42.3 cm (+0.6 cm, p=0.03). **But** in a stroke cohort the between-subject **SD was 1.71 cm against a mean of 0.20 cm** [paper, PMC5256151; stroke/OSA literature] | **S** | Do **not** subtract a population mean. The between-subject SD of the effect exceeds its mean; this must be a per-user calibrated term or nothing. |
| 13 | **Food / gastric filling** | Direction confirmed ("significantly increased" 30 min post-meal), **magnitude unpublished after three independent searches** [paper, PMC3175842, `UNVERIFIED`] | **P** | Fasted-morning window is the only lever. Named open number (§10). |
| 14 | **Systemic hydration** | No quantified effect on *surface* measures found anywhere | **S** | Not separable from real change by any imaging method. Carry as uncertainty. |
| 15 | **Weight-independent posture** (slouch, shoulder roll, pelvic tilt) | Not quantified | **F+P** | Partly absorbed by articulated template fitting. Without a template it is pure error. |
| 16 | **Illumination** | Directly caused the documented **94% → 70%** longitudinal-matching collapse across two consecutive 15-day intervals, via reflections [paper, Ahmedt-Aristizabal 2023, *CMPB* 232:107451] | **F+P** | Register on illumination-invariant channels (gradient orientation, log-chromaticity), never raw luma. Intensity-based metrics are defeated by exactly our worst nuisance. |
| 17 | **Camera / sensor / colour pipeline** | Uncalibrated facial skin colour, phone vs DSLR, n=965: **mean ΔE₀₀ 10.63**; no device pair achieved ΔE<2 [paper, arXiv:2512.21988v4] | **P+S** | A device change must **invalidate the colour series**, not silently continue it. There is still no DICOM standard for camera-acquired dermatologic images (documented gap since 2015). |
| 18 | **Processing / initialisation bias** | Asymmetric initialisation produced significant spurious change at **p<0.001**; symmetric processing removed it. Test–retest ICC **0.853 → 0.927** [paper, Reuter et al. 2012] | **F** | **The only nuisance with a complete, free, architectural answer.** Not fixing it is indefensible. §5. |
| 19 | **ISP spatially-varying transform** | Apple ISP patents specify spatially varying tone-curve LUTs and CCMs at ~128 px grid spacing. Region-specific CCM beat global CCM by a further **35–36%** (ΔE₀₀ 3.46/4.14 → 2.23/2.68) [paper, arXiv:2512.21988v4; patents US 9105078] | **P** | The reference patch must be **co-located and luminance-matched with the ROI** — held against the cheek, on a strap — not lying in the frame corner. A card in the corner is theatre. |
| 20 | **Face-referencing auto-white-balance** | Three granted patents (US 9565410, USRE47960, US 6975759) describe AWB using facial skin, sclera and teeth as the illuminant reference; Google states Pixel "Frequent Faces" *learns* AWB from the user's most-photographed faces | **P** | **A per-user, time-varying transform that partially cancels the exact signal we measure.** Never use skin or an intra-face ratio as the photometric reference. Use a physical patch or a melanin-free site (nail bed, palmar crease, sclera). |
| 21 | **Silent OS-update photometric drift** | **No published before/after measurement exists, from any search vocabulary.** Only anecdote plus one documented functional change (iOS 18 removed the ProRAW+Smart HDR hybrid on iPhone 14 and earlier) | **F** *(novel)* | **Changepoint-detect on the reference patch's own trajectory** and **segment** the user's trend at the step. The patch is physically constant, so any unexplained step is an OS update, a camera hand-off, or a new learned prior. No published work does this. |
| 22 | **Soft-tissue artefact (STA)** | Skin markers displace **4–12 mm** relative to bone even on rigid segments; magnitude and direction are **pose-dependent, not random** [paper, Leardini et al. 2005, PMID 15639400; Schwencke 2012, PMID 23075438] | **P+S** | This is the fatal class: an error term *correlated with the pose used to normalise the capture*. A forearm patch over fascia shifts under the skin between a relaxed and a slightly-different stance, and monocular RGB has no marker to notice. |
| 23 | **Measurement reactivity on modifiable measurands** | Not quantified anywhere | **P** *(validity, not precision)* | For posture, expression, abdominal bracing and gaze the user changes the measurand *because* they are being measured. This is a **validity** threat that no amount of repeatability work touches. |

**Reading of the table.** Two rows (1, 18) are cleanly factorable and one of those two is
licence-blocked in its best form. Eight rows are pure protocol control. Six are irreducible
statistical uncertainty. Rows 19–23 were all invisible to the original registration
analysis, and rows 21 and 22 are the two most dangerous in the table because both produce
error that **moves with the thing we normalise against** — the definition of fatal under
Principle 1.

> **Strategic corollary, and it is the whole product's shape:** *the protocol is part of
> the product*, and the compiler must emit a **capture protocol as a first-class output
> alongside the metric**. A metric without its protocol is not a measurand.

---

## 4. The measurement-error framework

### 4.1 The hierarchy, and why G-theory is the right root

Three mature traditions solve the same problem and do not read each other
[`../expansion/MATHEMATICAL_FORMULATIONS.md` §1.3]:

| Tradition | Field | Core object | Gives us |
|---|---|---|---|
| **Generalizability Theory** | Psychometrics | Random-effects ANOVA over *facets* (person × occasion × device × operator × pose) | The **D-study** |
| Gauge R&R / MSA | Manufacturing QE | Equipment vs appraiser vs part variance | %GRR bands, ndc |
| Biological Variation / RCV | Laboratory medicine | CV_A + CV_I + CV_G | **RCV**, index of individuality, personalised reference intervals |

**G-theory is the strict superset.** Gauge R&R is a two-facet G-study in manufacturing
vocabulary. ICC is a ratio of variance components. `SEM = SD·√(1−ICC)`. `SDC = 1.96·√2·SEM`.
All fall out. What G-theory uniquely supplies is the **decision study**: given estimated
variance components, what reliability results from averaging `n_o` occasions and `n_r`
repeats — *which is literally the capture-UX question*. Adopt the theory; do **not** adopt
the package (`GeneralizIT`, MIT, 6 stars — the maths is a few hundred lines of ANOVA).

### 4.2 The formula sheet, with the names collapsed

```
s_w   = √( Σ_subj Σ_rep (x − x̄_session)² / Σ_sessions(k−1) )    within-subject SD
TEM   = √( Σ D² / 2n )                       for k=2, TEM ≡ s_w exactly
%TEM  = TEM / M × 100
SEM   = s_w                                  (agreement form) = SD_diff/√2
MDC95 = 1.96·√2·SEM = 2.7718 · s_w
RC    = 2.77 · s_w                           (Bland–Altman repeatability coefficient)
r     = 2.8  · s_r                           (ISO 5725 repeatability limit)
LSC   = 2.77 · RMS-SD                        (ISCD densitometry, computed per facility)
RCV   = √2 · Z · √(CV_A² + CV_I²)            (laboratory medicine)
II    = CV_I / CV_G                          (index of individuality)
```

`MDC95`, `RC`, the ISO `r` and `LSC` are **the same quantity under four names**. Three
literatures, one number. **Pick `s_w` and `MDC95` and never print the others.**

`RCV` has multiple variants (normal vs log-normal, symmetric vs asymmetric, one- vs
two-sided) that give materially different thresholds. A retrieved worked example
(creatinine, CV_A 2.5%, CV_I 4.7%, published RCV 19%) does **not** reconcile with the
symmetric two-sided form (14.8%) [paper, *Biochemia Medica* 2026, contradiction preserved in
`../expansion/MATHEMATICAL_FORMULATIONS.md` §6.1]. **Do not implement RCV from memory.**

### 4.3 ICC — the product rule

There are ten ICC forms (Shrout & Fleiss × McGraw & Wong). The correct one for a
single-device test–retest is **ICC(3,1), absolute agreement, single measurement**, reported
with its 95% CI and judged on the CI's lower bound [paper, Koo & Li 2016, PMID 27330520].

And then it should almost never be used. ICC is `σ²_between / (σ²_between + σ²_error)`.
Axis has **one subject**, so `σ²_between → 0` and ICC → 0 for a *perfect* instrument.
Three independent demonstrations that this is not theoretical:

- Digital anthropometry: the same devices report **ICC 0.975–0.999** for circumferences
  *while* reporting a mean absolute difference between duplicate waist measurements of
  **0.7 ± 0.7 cm** [paper, PMC9864001].
- eKare: intra-rater **ICC 0.997**, computed over lesions spanning **0.2–23 cm²** — a 100×
  range of between-subject variance. Inside that ICC of 0.998 the same paper detected a
  significant device difference at p = 0.049 [paper, PMID 36721378].
- A smartphone colorimeter with **ICC 0.85–0.95** correlated with VISIA at r = 0.56 for L\*
  and **r = −0.68 for ITA°** — internally excellent, *anti*-correlated with the reference
  on the most-used skin-tone parameter [paper, PMID 41939261].

> **Product rule (inherited, restated because it is load-bearing).** Never quote an ICC as
> evidence a measurement is good enough, and never compute one as a headline. Report `s_w`
> and `MDC95`. ICC appears only when comparing against a literature value that published
> nothing else, and then with the between-subject SD stated alongside it.

**The mirror rule, equally important and more often violated:** *between-method limits of
agreement are not within-method smallest detectable change.* Calf circumference literature
concludes *"wide limits of agreement preclude interchangeability at the individual level"*
[paper, *Clinical Nutrition* 2026] — that is a statement about two **protocols** disagreeing,
and it says nothing about within-protocol longitudinal sensitivity. Citing it to kill a
method is a category error. Our product lives entirely on the second number.

### 4.4 Index of individuality — the positioning argument, grounded in a number

When `CV_I ≪ CV_G`, the population reference range is nearly useless for an individual and
only *personal* change detection is informative. Anti-Müllerian hormone: CV_I 3.5% vs CV_G
34.7% [paper, *Clinica Chimica Acta* 2026]. Body and appearance metrics almost certainly
have very low individuality indices — your forearm skin texture is far more like your own
last month than like anyone else's.

**That ratio is the mathematical justification for the entire product**, and it is also the
argument against percentile framing. The strongest external validation found: nine routine
CBC indices are *"patient-specific, with the typical healthy adult's nine CBC setpoints
distinguishable as a group from those of 98% of other healthy adults"*, persisting **at
least 20 years** [paper, Foy et al., *Nature* 2025]. If nine blood indices identify you
against 98% of the population for two decades, the analogous claim for morphology is highly
plausible and the setpoint-plus-fluctuation model is the right one.

### 4.5 Per-user LSC — the operating discipline, borrowed intact from densitometry

ISCD's rule for DXA is the exact operational protocol we need, and its most important
feature is a refusal: **the manufacturer's precision number is explicitly not accepted.**
Every facility computes its own RMS-SD from 30 patients × 2 scans (or 15 × 3) and derives
`LSC = 2.77 × RMS-SD` [paper, ISCD position + EJNMMI 2024, PMC11732917].

Transposed: **every `user × metric × device` computes its own.** The repeatability probe in
[`../capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md`](../capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md)
§3.1.6 is that transposition — three captures in immediate succession with a **step away and
step back** between them (the step-away is what makes them independent rather than three
reads of one frame).

How many sessions before the number means anything (χ² CI on an SD, `[inference]`):

| df | 95% CI on `s_w`, as a multiple of the point estimate |
|---|---|
| 4 (2 sessions × 3) | ≈ [0.62, 2.45] — `MDC95` could be **2× wrong** |
| 10 | [0.70, 1.75] |
| 20 (10 sessions × 3) | [0.77, 1.44] |
| 30 | [0.80, 1.34] |
| 50 | [0.84, 1.24] |

**Recommendation:** run the probe as a repeating background ask — every ~10th capture day is
a "triple day" — and render `MDC` as a band that visibly tightens over the first quarter.
Pool across metrics only on the relative scale (%TEM), never in absolute cm.

### 4.6 Close the budget — the discipline nobody has, and it is one comparison

We have two independent estimates of the same `s_w`:

- **Type B (bottom-up):** the Monte-Carlo jitter probe — perturb segmentation threshold,
  landmark row and scale over plausible ranges, recompute, take the empirical SD.
- **Type A (top-down):** the repeatability probe above.

Nowhere is it required that they agree, and that is the difference between a GUM budget and
a guess with GUM vocabulary attached [persona, `personas/metrology.md` M4]. The sharpening
that persona adds is specific and correct: the jittered component is a **deep segmentation
network's output under small input perturbations**, and deep nets are not guaranteed
Lipschitz — the entire adversarial-robustness literature exists because they are not. A
jitter budget explores the axes someone chose; it says nothing about a cliff that ordinary
lighting variation actually visits. The repeatability probe samples the true joint
distribution including the cliffs.

> **Invariant.** Require the two `s_w` estimates to agree within a factor of ~2 before the
> bottom-up number sizes any shipped confidence interval. Log and alert on divergence —
> divergence means the *model* of the uncertainty is wrong, which is actionable, rather
> than silently picking whichever is smaller.

### 4.7 Why a single scalar CV per metric is wrong

Four separate arguments, each sufficient:

1. **The limit is spatially variable, and worst where change happens.** M3C2's level of
   detection is computed per core point from local scatter along the local normal, and GCD
   makes it spatially variable by design. On a body, `σ` is small on a flat abdomen and
   large at the silhouette tangent, in creases, under a fold, at hair boundaries — which is
   exactly where waist, jawline and eye-bag change is expressed.
2. **Both failure directions are documented on one dataset.** James et al. 2017 ran
   near-simultaneous surveys (true change ≈ 0) and then a real epoch pair: a survey-wide
   `LoD95% = 78 mm` *"retained these systematic significant differences"* (**false
   positives survive**), while native M3C2's conservative additive `reg` term left change
   *"out of step with field observations"* (**false negatives**). Only the per-point
   precision-map version *"delivered the most plausible distribution"* [paper].
3. **Segmentation error is spatially correlated, so local roughness under-reports it.**
   That is precisely why M3C2-PM exists: in photogrammetric clouds *"error in adjacent point
   positions will be highly correlated due to the bundle adjustment process"*. Our analogue
   is a segmentation network whose errors are correlated along a contour. **Roughness alone
   will under-report our uncertainty.**
4. **Averaging over a patch is the cheapest large win available.** A flat surface at 50 m
   gave `σ₁ = 1.41 mm` per point; with ~100 points per cylinder, `LoD95% = ±0.33 mm` at
   `reg = 0` [paper, Lague et al. 2013 §3.3]. **Measure a patch, not a point.**

The equation, per target, spatially variable:

```
LoD95%(i) = ± ( 1.96 · √( σ₁(i)²/n₁ + σ₂(i)²/n₂ )  +  reg )
```

with `reg` the inter-epoch registration error, added **linearly** because it is a potential
systematic bias, not a variance. Below `n < 4` points, compute no interval at all.

**And the number that should govern where the engineering goes.** On Lague's own data,
`reg = 2.34 mm` against `0.33 mm` of statistical uncertainty — **~87% of the detection
limit is registration.** This is the quantitative form of the corpus's "registration is
worth ~20×" and of `BODY.md` §7.4's admission that cross-session site localisation is the
dominant error term. Illustratively for us `[inference]`: at a plausible 1.5 mm per-boundary-
point silhouette noise averaged over 100 points in a band, the statistical term is 0.42 mm;
a 3 mm cross-session registration error makes the LoD 3.4 mm, of which **88% is
registration**. Every hour spent on a better segmentation loss, at that operating point,
buys 12% of a 12% improvement.

> **Drive `reg` to zero rather than inflating the threshold to cover it.** Lague inflates
> (conservative, causes false negatives). James drives it to zero by putting both surveys in
> one datum (better). Geodesy drives it to zero by making the statistic **datum-invariant**
> (best). Take the third.

---

## 5. Direct change estimation versus differencing two measurements

### 5.1 The five independent precedents

| Field | Name | Mechanism | What it inherits |
|---|---|---|---|
| Longitudinal neuroimaging | **Boundary Shift Integral / SIENA / GBSI** | Register the two scans, integrate the *displacement* of the boundary. GBSI uses a probabilistic XOR mask over the structure edge | **Registration error only** — one to two orders of magnitude smaller than the two segmentations' error. SIENA is explicitly *"without confounding effects of template choice"* and *"robust to changes in acquisition parameters"* |
| Geomorphology | **M3C2 / M3C2-PM / M3C2-EP** | Compare along local normals with an explicit **per-point** confidence interval | Local scatter + registration, per point |
| Observational astronomy | **Optimal image subtraction** | PSF-match before differencing | Matched-PSF residual only |
| Experimental mechanics | **Digital Image Correlation** | Track sub-pixel displacement of natural texture directly | Correlation-window error |
| Geodesy | **Congruency testing on epoch differences** | Test `d = x̂₂ − x̂₁` against a pooled cofactor, in a datum-invariant statistic | Datum-free residual |

Four of these were found by unrelated axes; the fifth (geodesy) closed a named gap. **Five
fields, one instruction.**

### 5.2 Why it matters here specifically

"Are my eye bags improving?" decomposed naively: segment the region at `t₀`, compute area;
segment at `t₁`, compute area; subtract. Every segmentation error at both timepoints enters
at full weight — and segmentation error is pose- and illumination-dependent, i.e. exactly
the error term Principle 1 calls fatal. Decomposed as a boundary shift: register the two
images, integrate the boundary *displacement*. **The absolute boundary can be consistently
wrong by a lot and the answer is still right.**

### 5.3 The correct output type

> The output of a change measurement is a **signed change map with a co-registered
> per-location detection limit**, reduced to a scalar only at the last moment and only when
> the measurand spec says how.

This single sentence kills the scalar-CV design (§4.7), implies the spatially variable LoD,
and makes the "where on you changed" heatmap a natural artefact — which then immediately
inherits neuroimaging's most famous false-positive scandal (§6.4).

### 5.4 The correspondence-free fallback: varifolds, not currents

For `DIS`-class and textureless targets, no measurand may be well defined at all. Represent
a surface as a measure on position × **unoriented** tangent plane; a triangulated patch
becomes `Σᵢ cᵢ·δ_(pᵢ,Vᵢ)` with `pᵢ` the barycentre, `Vᵢ` the unoriented tangent plane, `cᵢ`
the triangle area. With a product kernel (spatial × Grassmannian, Cauchy–Binet `k=1` reducing
to `⟨n_V, n_W⟩²`), the squared distance expands to three double sums and **that is the entire
data-attachment term — about 30 lines, `O(n·m)`, differentiable, no dependency, no licence**
[paper, Charon & Trouvé 2013, eqs. 6, 10–13].

**Varifolds, not currents, and this is a correctness requirement rather than a preference.**
With oriented currents, opposite-facing sheets in the same neighbourhood **cancel** under the
kernel metric. For thin, folded, self-approaching structures — a skin fold, the crease under
a breast, an abdominal fold, an eyelid — a current-based metric can report **zero distance
for real change**. Varifolds cannot.

**Kill:** Deformetrica. Its GitLab page shows an MIT badge; its `LICENSE.txt` says *"INRIA
Non-Commercial License … prohibits commercial uses"*. The LICENSE file governs. This is the
sixth instance of the corpus's permissive-badge/restrictive-licence pattern and the first
where the **badge itself** is wrong.

**Defer:** LDDMM as a registration engine. Heavy, GPU, and the Reuter template already covers
the need at far lower cost. Adopt the *framing* (a personal template is a Fréchet mean; a
trend is a geodesic; the initial velocity **is** the rate of change) now, and the machinery
only if a population-norm feature is ever built.

---

## 6. Templates, processing bias, and the seams

### 6.1 The unbiased within-subject template, and the number that justifies it

Three stages [paper, Reuter, Schmansky, Rosas & Fischl, *NeuroImage* 61(4):1402–1418, 2012]:

1. Process every timepoint independently.
2. Build an **unbiased within-subject template** — a robust median formed by iteratively
   co-registering **all** timepoints to their own running median, rigid transforms only,
   symmetric resampling, no timepoint privileged.
3. Re-process every timepoint, each initialised from the **template** — never from another
   timepoint, never from the baseline.

The bias it kills is measured, not hypothesised: initialising timepoint 2 from timepoint 1
and vice versa produces *systematically different* symmetrised percent volume change,
significant at **p < 0.001** on several structures, while the symmetric method run forward
and reverse shows no such bias. The paper is blunt that the obvious partial fix is
insufficient: *"all input images must be treated exactly the same as removing only
interpolation asymmetries is not sufficient to remove processing bias"*. And it names why
this is dangerous: bias *"often goes unnoticed, due to large measurement noise, imprecise
methods, small sample sizes"*, and **absence of bias cannot be proven by failing to find it**.

**The payoff:** test–retest ICC across 16 subcortical structures rose from mean **0.853
(SD 0.062)** to **0.927 (SD 0.034)** — same scanner, same subjects, same acquisition
variability; *the only thing that changed was the processing architecture.* Consequent
power: under 40% of the subjects for the same effect at the same p; equivalently, and this
is the framing that matters for us, **the same reduction in the number of timepoints**.

Three invariants that fall out, and they belong in the codebase as invariants, not comments:

1. **Never resample only one session.** Warping A into B's frame interpolates A once and B
   zero times; that asymmetry alone creates a directional bias. Warp both halfway.
2. **Never let the pipeline branch on session order.** Any step whose result depends on
   which image was "first" injects a trend.
3. **Re-anchor the whole history when a new session arrives.** Cost is `O(N)` per scan,
   `O(N²)` over a history — cheap at N ≈ 100, needs care at N ≈ 1000, and the user is
   asleep.

Two warnings kept from the same source. Reuter chose to **accept slightly more variance
rather than risk underestimating change** — copy that preference, because over-regularisation
toward the template biases change toward zero, i.e. suppresses the signal we sell. And
FreeSurfer's own wiki: *do not compare against the template itself*, it is *"merely a blurry
guess"* used for initialisation.

**Transfer risk, stated honestly.** Reuter's setting is 1 mm isotropic MRI of a rigid skull
at fixed head size. We have monocular RGB of a deformable body with a free camera. Citation
traversal confirms the absence: Reuter 2012 has 2,498 citations and **every one of the top
25 citing topics is a brain topic**; Freeborough & Fox 1997 has 391 citations and its only
non-brain entry in the top 20 is "Cell Image Analysis Techniques" at n=3 [independent,
OpenAlex API, 2026-08-28]. Fourteen and twenty-nine years, zero transfer out of neuroimaging.
**The white space is real. So is the reason for it:** both ideas depend on properties MRI has
and photographs do not — fixed physical scale, consistent intensity model, crisp tissue
boundary, rigid skull to register against. All four absent from a phone photo of a torso.
Treat the transfer as unproven and budget for it to partly fail.

### 6.2 The template is a datum, and nobody had said so

The per-user unbiased template **is an S-basis** [gapfill, `DEFORMATION_ANALYSIS…` §1.1].
Three consequences follow immediately and none were in the corpus:

- The template's defining structures must **themselves be tested for stability**.
- **Template drift is not a nuisance — it is a datum change** that invalidates every prior
  delta unless an S-transformation is applied retroactively. (This also names the UX problem
  the clinical axis flagged: rebuilding the template retroactively changes historical
  trends. The honest framing is "your history got sharper", and it must be a visible,
  explicable event, not a silent redraw.)
- Anchoring the frame on a landmark that is itself moving is geodesy's **Type II
  reference-base error**, and it *manufactures* change elsewhere: *"qualifying the displaced
  points to the reference system … lead to determining a false displacement of the object"*
  [paper, Gil et al., *Sensors* 21(5):1739, 2021, PMC7961335].

The global congruency test does **not** rescue this: *"It can be easily shown that the Global
Congruency Test does not perform well in such case. In the best case it finds one of the
groups of stable reference points"* — the case being **multiple mutually-stable groups that
are unstable relative to each other.** That is our normal case: a face has a rigid skull
subset and a soft-tissue subset, each internally consistent, moving relative to each other.

The cheap fix that avoids implementing S-transformations at all: regularise the singular
cofactor matrix,

```
Q_d′ = Q_d + E₂ · Q_t · E₂*                    (Velsink 2015, eq. 14)
```

with `E₂` spanning the datum nullspace (the similarity directions) and `Q_t` any positive
definite matrix. Velsink proves the test is unchanged (Lemma 3): *"the regularisation of Q_d
can therefore be interpreted as moving the datum outside the point field under consideration
and it is unnecessary to perform datum transformations."* **Five lines of code that make the
whole analysis datum-free.**

Naive stable-subset search does not scale — 14 points → 16,365 subsets; 20 → 1,048,551;
30 → 1,073,741,786. The tractable alternatives are IWST (iteratively weighted similarity
transformation) or a search over transformation-parameter space (simulated annealing +
Hooke–Jeeves), cost linear-ish in points rather than exponential.

### 6.3 Circular analysis at the template seam — the failure the seams hide

Adopting Reuter's architecture introduces an **unrelated** statistical hazard that
neuroscience named fifteen years ago: **circular analysis / double dipping**, defined as
using the same data *"both to define a hypothesis and to test it"* [paper, Kriegeskorte,
Simmons, Bellgowan & Baker, *Nature Neuroscience* 12(5):535–540, 2009, PMID 19396166].

Two concrete instances, both real:

1. **The template is not independent of the session being tested against it.** Under the
   "rebuild on every new observation" rule — which is correct for bias-avoidance — session
   `t` is one of the observations that built the template, so the template has partially
   absorbed session `t`'s own signal, **shrinking the deviation of exactly the session being
   tested.** Reuter's paper does not address this because FreeSurfer tests *group*
   differences against templates built from *other* subjects. We test a single subject's
   deviation from their own template. **Fix: leave-one-out (or leave-recent-out) template
   construction** — session `t`'s deviation is measured against a template built from every
   session *except* `t`. An extra pass, not a new algorithm.
2. **Metric/ROI selection is a selection procedure.** If the compiler ever scores candidate
   ROIs and reports the one with the largest apparent effect, then quotes that ROI's own
   change statistic as evidence, that is structurally Vul et al.'s "voodoo correlations".
   **Fix: strict train/test split** — one subset of history selects the ROI, a disjoint
   subset estimates its change. Geodesy's own version of this discipline is honest rather
   than eliminative: declare the datum, use the B-method to keep the size/power contract
   across the iteration, and **report the reference base as part of the result**.

### 6.4 Never ship a closed-form spatial p-value

The moment §5.3's change map gets a per-pixel or per-region threshold, the product has built
exactly the apparatus behind the field's most infamous false-positive result: standard
parametric cluster inference in fMRI had **up to 70% false-positive rates at a nominal 5%
threshold**, because the residual field's spatial autocorrelation was not what the theory
assumed [paper, Eklund, Nichols & Knutsson, *PNAS* 113(28):7900–7905, 2016, PMID 27357684].

The statistics dossier already mandates AR(1) correction for *temporal* autocorrelation in a
scalar series. This is the same discipline in the spatial dimension. The field's converged
mitigation — **permutation/randomisation testing against the actual residual field** — is
expensive in a scanner and computationally trivial on a phone-sized 2D crop.

> **Standing invariant, adopt now, before the first heatmap is designed:** no closed-form
> spatial p-value without validation against a permutation null on this user's own residuals.

### 6.5 Test-time adaptation is contraindicated, and this is not a close call

Three ML surveys recommend test-time adaptation for exactly our deployment shape. It is
**wrong here**, and the reason is one sentence: *a model that adapts toward the user's recent
appearance absorbs genuine slow change and flattens the reported trend toward zero.*

This is the same rule as §6.3 approached from the opposite direction, and it generalises to a
single invariant that spans registration, statistics and the compiler:

> **The model must never learn from the data whose change it is measuring.**

The reason this needs to be a named, owned, cross-cutting invariant rather than three
per-dossier notes is the medimg persona's hardest criticism, which is correct: *the
registration team will get the template right and not notice the circularity, because the
registered coordinates look perfectly fine; the statistics team will get the trend right and
not notice it is fitted to whichever scalar the compiler chose, because a well-calibrated
trend on the wrong quantity is indistinguishable from one on the right quantity; the compiler
team will get the parsing right and not notice that picking the best-looking ROI and quoting
its own effect is doubly circular.* **Each team ships something individually defensible and
the seams are where every comparable failure in this field's history has happened.**

### 6.6 The kill list for this layer

- **Pairwise scan-to-previous-scan registration** — demonstrably manufactures significant
  spurious change (p<0.001). Never ship it.
- **Baseline-scan-as-template** — same reason. The first scan is not privileged and treating
  it as such biases every subsequent delta.
- **Naive Euclidean nearest-point matching** — collapses to 0.44 match / 0.27 longitudinal
  accuracy the moment pose changes, because a point on the inner thigh is Euclidean-near a
  point on the other thigh. Geodesic/anatomical correspondence is a prerequisite, not an
  optimisation.
- **Per-site independent significance testing as the primary readout** — provably not the
  uniformly most powerful test whenever more than one site moved, *which is our normal case*
  [paper, Velsink 2015 §5.1]. Survives only as a diagnostic.
- **A single survey-wide level of detection** — documented to retain false positives *and*
  mask true change on the same dataset.
- **Test-time adaptation / online fine-tuning on the user's own history** — absorbs the
  signal.
- **Treating the baseline capture or the template as an unquestioned datum** — Type II
  reference-base error. Kill the assumption; test it.
- **Currents (oriented) as the surface metric** — cancellation on folded skin can report zero
  distance for real change.
- **Deformetrica** — INRIA Non-Commercial licence.

---

## 7. The biological noise floor, and the honest resolution limit per measure

**No amount of better computer vision beats these rows.**

| Signal | Magnitude | Source |
|---|---|---|
| Abdominal girth, diaphragm posture alone | **32 ± 5 mm** | [paper] PMC7922384, n=16 |
| Circadian stature loss | **19.3 mm (1.1%)**; 54% in the first hour after rising | [paper] PMID 4002039 / 6600017 |
| Best achievable daily stature residual SD, rigorous protocol | **0.19 cm** (stretched) / 0.23 cm | [paper] PMID 11293727, 365 consecutive days |
| Day-to-day body mass | SD **0.53%**/1 d, **0.69%**/7 d (≈ 0.40 / 0.52 kg at 75 kg) | [paper] PMC10653631, 9,521 days, n=1 |
| Menstrual cycle, MUAC | **−0.25 cm** across Q1 | [paper] PMID 37395124 |
| Residual limb volume, diurnal | **±11%** | [paper] PMC11611122 |
| Lower leg volume, 1 h upright | **+2% (+52 mL)** | [paper] PMC10674972 |
| Hand volume, overnight rebound | **+4.3%** | [paper] PMID 30853063 |
| Arm circumference, post-eccentric exercise | **>20 mm at day 4–5**; volume +26.1 ± 4.3% | [paper] via `gapfill/BIOLOGICAL_VARIATION_PARAMETERS.md` §1.3 |
| Neck circumference, overnight rostral shift | mean +0.20 cm but **between-subject SD 1.71 cm** | [paper] stroke cohort; PMC5256151 |
| Ankle circumference, 3 h flight | **+5 mm**; +11% long-haul | [paper] flight-oedema RCTs |
| Acne inflammatory lesions, **vehicle/placebo arm** | **−23% to −51.2%** with no active treatment | [paper] multiple RCTs, n=2,817 max |
| Perometry (limb-volume gold standard) SRD | **3.1–4.6%** — *the best instrument in the world cannot see a 3% change* | [paper-2nd] PMC4695859 lineage |
| VECTRA M3 (studio 3D), worst variables | **~4–6% on palpebral-fissure measures** | [paper] PMC8962622 |
| Perceptual colour thresholds, CIEDE2000 | perceptibility ΔE₀₀ ≈ 1.2/0.7/0.6; acceptability ≈ 2.2/1.6/1.4 (light/medium/dark) | [paper] PMID 37076298 |

### 7.1 Honest resolution limit, per measure

| Measure | Best-case single-pair MDC/RCV | The binding constraint | Verdict |
|---|---|---|---|
| **Waist circumference** | **0.56 cm** at best-case TEM; **4.4 cm** at worst-case — an 8× spread depending on site/tester | Diaphragm posture (32 mm) is **57× the best-case MDC** and cannot be averaged away | Ship only with an **enforced breath-hold + pinned time-of-day**. Without both, the honest σ is ~1.9 cm. |
| **Limb / leg volume** | **3.6%** (derived RCV) | Diurnal is a **known linear function of clock time** in the source study | Apply a **time-of-day correction**, not more captures. Cheaper and strictly better. |
| **Calf / thigh circumference (hypertrophy)** | ~1.3–1.7 cm MDC | Post-exercise swelling (>20 mm at day 4–5) is 4–20× the monthly signal | Gate on "days since a new training block". Refuse during DOMS windows. |
| **Body weight** (if ever ingested) | **≈1.6 kg** two-observation RCV | 0.53%/day irreducible | "You lost 0.3 kg today" is noise, always. |
| **Skin redness / erythema index** | **Cannot state a number.** CV_I and CV_A are `no published data found` across five independent search angles — **clinical instruments included** | Photometry: after a *global* in-frame CCM expect residual ΔE₀₀ ~3.5–4.1 on faces, ~2.2–2.7 with a region-specific CCM, against a ΔE<2 acceptability line | **Do not report a redness trend before AXIS-R1 runs.** No product in this space, consumer or clinical, has ever shipped a validated repeatability figure for this signal. |
| **Acne lesion count** | **No MDC computable.** Use the vehicle-arm range (23–51%) as the de facto MCID floor | This is **not an averaging problem, it is a study-design problem** | Any observed reduction below ~25% is indistinguishable from a documented no-treatment trajectory. The fix is a **within-user untreated baseline period or a split-face design**, not more photos. |
| **Under-eye / periorbital** | No quantitative diurnal amplitude published, by any instrument | Rostral fluid shift; eyelid position is a physiological variable, not a geometric one; **VECTRA M3's worst region** | "Are my eye bags improving?" is the **hardest** of the brief's four example questions, not the easiest. |
| **Hair density / vertex** | No true test-retest number for any phone hair metric exists anywhere. Same-photo inter-method %CV is 19.6–22% — a floor, not an estimate | `DIS` class: no individual identity | Ship the **frontal hairline / part width** (1-D, self-visible) first. Report relative/ordinal trend only. Never an absolute hairs/cm² or a Norwood stage. |

### 7.2 Two structural conclusions

1. **The honest resolution limit is set by biology and protocol, not by the camera.**
   Investment in a better estimator has a hard ceiling that a capture-protocol change does
   not. This inverts the usual build order.
2. **Do not subtract population-mean diurnal amplitudes as constants.** The neck-shift data
   is the caution: a mechanistically real, group-significant effect can be a coin flip
   individually when the between-subject SD of the effect's *magnitude* (1.71 cm) exceeds
   its mean (0.20 cm). Every diurnal amplitude in §7 is a **prior to be updated per user**,
   never a constant to subtract.

---

## 8. Power: how long until a real change is detectable

### 8.1 The clean case (full adherence) — inherited, and reproduced

For `n` observations `Δt` apart with per-observation SD `σ`:

```
Sxx      = Δt² · n(n²−1)/12
SE(β̂)   = σ / √Sxx
detectable |β| ≥ 2.8016 · SE(β̂)      (80% power, two-sided α = 0.05)
```

At σ = 0.8 cm (tight waist protocol) and a true 1 cm/month change: **38 days daily
(n=39), 70 days weekly (n=11)**. At detection, accumulated true change is 1.25 cm (daily) vs
2.30 cm (weekly). Span beats density (`T⁻¹·n^(−1/2)`), but at fixed cadence they move
together, so **daily roughly halves time-to-detection versus weekly**. AR(1) ρ=0.6 pushes
daily from 38 to 60 days — worse than iid weekly — and the autocorrelation correction is
therefore not optional [`../capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md` §3.2].

### 8.2 The case that actually applies — adherence

**The honest reference class is not clinical eHealth.** It is unguided, no-clinician,
no-compensation remote self-monitoring: **median retention 5.5 days** across 8 studies and
>100,000 participants [paper, Pratap et al. 2020, *npj Digital Medicine* / arXiv:1910.01165].
Supporting: MyHeart Counts mean 4.1 days engagement, 175/7,593 (2.3%) reaching six months;
fitness-app day-30 retention 3–4% average, ~25% best-in-class [independent, industry
benchmarking, not peer-reviewed].

Model the capture probability as `p(t) = f + (1−f)·e^(−t/τ)` — an exponential decay onto a
surviving plateau `f` — and weight the design matrix by `p`. All results below are
`[inference]`; the script is archived in the session scratchpad and reproduces the dossier's
38 d and 70 d exactly at `f = 1`, which is the validation.

**Result 1 — with no plateau, adherence imposes a floor, not a delay.**

For pure exponential decay, `Sxx → τ³` as `T → ∞`. The design matrix **converges**. So

```
smallest ever-detectable rate  =  2.8016 · σ / τ^1.5
```

*independent of how long the user keeps going.* This is the single most important line in
this section, and I have not found it stated anywhere in the corpus or the adherence
literature.

| σ (cm) | τ = 4 d (median 2.8 d) | τ = 8 d (median 5.5 d) | τ = 17 d (median 11.8 d) | τ = 30 d | τ = 60 d |
|---|---|---|---|---|---|
| 0.4 (tight, k=3 averaged) | 4.26 cm/mo | 1.51 cm/mo | 0.49 cm/mo | 0.21 cm/mo | 0.07 cm/mo |
| **0.8 (tight protocol)** | 8.53 cm/mo | **3.01 cm/mo** | 0.97 cm/mo | 0.42 cm/mo | 0.15 cm/mo |
| 1.9 (loose protocol) | 20.25 cm/mo | 7.16 cm/mo | 2.31 cm/mo | 0.99 cm/mo | 0.35 cm/mo |

**At the honest reference-class retention (τ ≈ 8 d) and a tight protocol, a 1 cm/month waist
change is never detectable. Not slowly — never.** The minimum retention required to *ever*
see it:

| σ | 0.5 cm/mo | 1 cm/mo | 2 cm/mo |
|---|---|---|---|
| 0.4 | τ ≥ 16.7 d (median 11.6 d) | τ ≥ 10.5 d (median 7.3 d) | τ ≥ 6.6 d (median 4.6 d) |
| **0.8** | τ ≥ 26.5 d (median 18.4 d) | **τ ≥ 16.7 d (median 11.6 d)** | τ ≥ 10.5 d (median 7.3 d) |
| 1.9 | τ ≥ 47.2 d (median 32.7 d) | τ ≥ 29.7 d (median 20.6 d) | τ ≥ 18.7 d (median 13.0 d) |

**Result 2 — a small surviving plateau rescues it, given calendar time.** With a plateau,
`Sxx ≈ f·T³/12` and detection returns, at `T ∝ f^(−1/3)`:

Days to detect 1 cm/month at σ = 0.8, daily intent, `p(t) = f + (1−f)e^(−t/8)`:

| plateau `f` | 0.5 cm/mo | **1 cm/mo** | 2 cm/mo | expected captures at detection (1 cm/mo) |
|---|---|---|---|---|
| 0.25 (best-in-class retention) | 84 d | **51 d** | 31 d | 19 |
| 0.10 | 104 d | **63 d** | 37 d | 14 |
| 0.05 | 123 d | **75 d** | 44 d | 12 |
| 0.03 (industry-average fitness app) | 141 d | **86 d** | 49 d | 11 |
| 1.00 (perfect adherence, reference) | 60 d | 38 d | 24 d | 39 |

Weekly intent at σ = 0.8, 1 cm/month: 70 d at `f=1`, **98 d at f=0.25, 126 d at f=0.10,
168 d at f=0.03**.

**Result 3 — burst capture is worth more than adherence engineering, and costs less.**
Averaging `k` shots within a session divides `s_w` by `√k` against the *independent*
components only. At `f = 0.10`, 1 cm/month:

| k shots per session | σ_eff | days to detect | captures needed |
|---|---|---|---|
| 1 | 0.800 | 63 d | 14 |
| 2 | 0.566 | 49 d | 13 |
| **3** | **0.462** | **42 d** | 12 |
| 5 | 0.358 | 34 d | 11 |

**Three shutter presses buys 21 days.** The user is already standing in position; marginal
friction is near zero. This is the cheapest accuracy anywhere in the product — and it does
nothing about the pose/meal/breath components, which are common to all `k` shots, which is
why §3 rows 5–13 remain protocol problems.

### 8.3 The five product decisions this arithmetic forces

1. **Front-load daily capture for days 1–7, then decay to 2–3× weekly.** Daily reaches
   significance ~32 calendar days sooner than weekly, and those days sit in the steepest
   part of the attrition curve where they are cheapest to obtain.
2. **Make burst capture (k = 3) the default, not an option.** It is worth more than a 2.5×
   improvement in retention and costs seconds.
3. **Reframe the first milestone as "baseline complete" (n = 3), not "90-day trend".**
   `MINIMUM_SCANS_FOR_TREND` already exists in code; the copy does not match the statistics.
   Two unrelated fields independently derive the same hard invariant — geodesy's stable-
   baseline requirement and single-case experimental design's prediction/verification/
   replication logic. **No trend claim from a baseline of one.**
4. **Ship "we'll know by ~date X" from day one.** It falls directly out of a D-study crossed
   with a sequential test, it is honest before any data exists, and nobody ships it. It is
   more valuable to a user than any number the app currently prints.
5. **Do not build a visible loss-framed streak counter.** It opposes the safety evidence
   directly: the mechanism the Pacanowski RCT found harm from (n=69 women 18–22, daily
   self-weighing vs an active control: *"negative affective lability was significantly
   greater"*) is daily self-monitoring plus loss aversion. Population-average safety
   (Doody et al. 2025, n=1,607, disordered-eating symptoms **declined**) does not license
   per-user safety.

### 8.4 Event-based first, trend-based second

Glaucoma monitoring is the closest deployed analogue and has run this experiment head to
head. On OCT rim measurements, **event-based analysis detected progression in 52.4% of
patients vs 9.7% for trend-based (P<0.001), and earlier — mean 30.7 vs 56.2 months**
[paper, *Journal of Glaucoma* 2025]. Agreement *between* progression definitions is only
67.0–85.1% with κ 0.11–0.54 [paper, *TVST* 2025] — **the choice of change-definition
dominates the answer**, which is sobering for a product that will pick one automatically.

> **Ship event-based detection first** (it needs only a test–retest variability model, which
> §4 supplies, and it fires sooner), add trend-based as slower confirmation, and **report
> which definition was used**.

---

## 9. What we must measure ourselves — and the study that does it

### 9.1 Why there is nothing to look up

Nine independent directions converged on the same absence:
`BODY.md` §7 (no repeatability for any mesh-recovery method), `DEPTH_AND_GEOMETRY.md` §7
(all ten depth models), `MEASUREMENT_COMPILER.md` §7.2, OpenCap (built by a top biomechanics
lab with marker-based ground truth — *explicitly did not measure between-session
repeatability*), seven few-shot avatar-personalisation papers (zero report re-enrolment
repeatability), NIST FRVT (explicitly one-shot, not longitudinal), the failures axis
(publication incentives reward single-frame MPJPE), the deformation gap-fill (§9), and —
decisively — **Canfield VISIA / VISIA-CR**, used as the reference instrument in four of five
retrieved 2026 papers, **none of which report VISIA's own test–retest reliability.**

DXOMARK scores exposure repeatability and white-balance repeatability, shoots each scene ≥5
times, and **publishes no numbers** [vendor]. The EFLM/Westgard biological-variation
databases contain **zero** anthropometric or skin-colour analytes — a confirmed absence this
time, not a 403.

**The ceiling is uncharacterised.** That converts a criticism of CV culture into a structural
fact about the entire field, and it converts our test–retest study from *catching up* into
**the first published number of its kind**.

### 9.2 AXIS-R1 — the protocol

**Objective.** Estimate, per metric and per protocol tier, the within-subject SD `s_w` and
the derived `MDC95` for casual monocular phone capture across days, and decompose the
variance into its facets.

**Design.** A crossed G-study: `subject × session × repeat`, with two crossed protocol
factors (tier and time-of-day) and a nested device factor.

| Factor | Levels | Rationale |
|---|---|---|
| Subjects | **n = 12–15** | COSMIN/ISAK are comfortable with modest n for TEM/ICC work; the DXA precedent is 30×2 or 15×3. Diversity across Fitzpatrick I–VI is **mandatory**, not nice-to-have: every correspondence result in the corpus rests on cohorts with ≤5 dark-skinned subjects. |
| Sessions | **≥10 over ≥14 days**, at least 2 pairs same-day-AM/PM | df ≥ 20 on `s_w` → ±40% CI (§4.5). Fewer sessions makes `MDC95` up to 2× wrong. |
| Repeats within session | **k = 3**, with a mandatory **step away and step back** between each | The step-away is what makes them independent rather than three reads of one frame. |
| Protocol tier | **Tight** (pinned window ±1 h, fasted-AM, enforced end-tidal breath-hold, marked floor position, fixed standoff) vs **Loose** (any time, any state, freehand) | Isolates the protocol term. Expected to be the largest single variance component. §3 row 5 predicts ≥ 3.2 cm of it. |
| Device | ≥3 phone models, ≥1 subject captured on two devices **twice, days apart** | The **traveling-subject design** [paper, Yamashita et al. 2019, *PLoS Biol* 17(4):e3000042]: two independent dual-device observations are what separate *measurement bias* ("this phone reads 2% high") from *sampling bias* ("this user's forearm looked different that day"). One session cannot. This is a one-line protocol change, not new infrastructure. |
| Reference artefact | A rigid object of known dimension, **caliper-measured once** (±0.1 mm, $15) and photographed every session; plus a physical colour patch **co-located with the ROI** | Upgrades the check standard from a *stability* monitor to a **trueness** check, and gives the ISP-drift changepoint detector its input series (§3 row 21). |

**Outcomes, per metric × tier:**

- `s_w` with its χ² CI; `%TEM`; `MDC95 = 2.77·s_w`; `LSC`.
- Variance components by facet (subject, session, repeat, tier, time-of-day, device) — the
  G-study — followed by a **D-study** printing "captures needed for MDC ≤ X".
- **Lag-1 autocorrelation of the detrended residuals**, which nobody has ever measured for
  daily body measurement in a free-living adult and which changes the days-to-detect answer
  by 60% across ρ ∈ {0, 0.3, 0.6}.
- ΔE₀₀ of the fixed reference patch, same phone, across days — the number that sits between
  the dentistry floor (ΔE₀₀ ≈ 0.5/week on a flat rigid target) and uncontrolled inter-device
  (ΔE₀₀ ≈ 10), and which **nobody has published**.
- Bottom-up vs top-down `s_w` reconciliation (§4.6).
- **Captures actually produced per enrolled user over 90 days** — the adherence curve that
  §8 says is the binding constraint, and which only our own data can supply.

**Reporting template:** GRRAS internally; QIBA's claim format externally —
*"a measured increase of X% or more indicates a true change with 95% confidence"*.

**What it does not need:** a new algorithm, a dataset licence, a signed institutional
agreement, or a GPU. It needs discipline and a phone.

### 9.3 The three cheaper probes that should run alongside

| Probe | Question | Cost |
|---|---|---|
| **MediaPipe landmark jitter** | The most-deployed face landmarker on earth **ships without a stability spec** (gap G4). Measure per-landmark SD across repeats at fixed pose, and across a ±5° yaw sweep. | Hours |
| **3DMM identity-subspace drift** | The whole "neutralise expression, measure the face underneath" thesis rests on the identity subspace being session-stable, and **nobody has published that it is** (gap G3). Fit on two sessions weeks apart; report parameter-space drift. | Days |
| **Reference-patch changepoint** | Does an OS update move the photometric output? **No before/after measurement exists anywhere, from any search vocabulary.** This falls out of AXIS-R1 for free and is publishable in its own right. | Free |

---

## 10. Recommended architecture

Stated in dependency order. Layers 0–2 gate everything above them.

**Layer 0 — schema. Days of work; gates four capability areas; do this first.**
Extend `Scan`/`MetricDef` with: `targetId` (stable UID, DICOM Tracking-UID pattern),
`stationarity` (PER/REC/MIG/DIS/GLB/EPH), `measurandVersion` (frozen spec, cited to a named
protocol), `sBasis` (the landmarks defining the datum), per-capture `variance` + `df`, and
the full provenance record (`deviceModel`, `physicalCamera`, `osBuild`, `appVersion`,
`weightsHash`, achieved control tier, locks read back after capture, reference-patch values,
file size). Drop `Unit = 'index' | 'ratio'` — those are not units, they are admissions the
measurand was never defined; UCUM would force that admission at compile time.

**Layer 1 — admission gate.** Variance-ratio F-test between the two captures being compared.
If rejected, **refuse the comparison**. ~20 lines. Geodesy stops the entire analysis here and
we have no equivalent: *"any further analysis should be stopped at this stage if test is
rejected"*.

**Layer 2 — capture protocol as a compiled output.** Per metric: breath phase, time-of-day
window (metric-dependent — narrow morning-fasted for torso, late 18:00–21:00 for stature
because the creep curve has flattened), burst k = 3 with enforced step-away, pre-capture
quality gate (OFIQ component list, MIT, with the acceptance criterion that a quality score
must predict *measurement repeatability*, not image prettiness), and gating flags for
training-block/DOMS, cycle phase, travel and post-meal state. The current default
`captureWindowStart 07:00 / End 23:00` is a 16-hour window and is worth about 1.6 cm of σ on
waist — fix it.

**Layer 3 — global alignment.** Landmark-based similarity transform (Umeyama) over
MediaPipe/segmentation landmarks, wrapped in RANSAC or a small max-clique inlier filter.
~100–200 lines, no new dependency, browser-capable. **Not** TEASER++/FGR: the object is
textureless and descriptors are the weak link — TEASER's own authors name keypoint quality
as the binding constraint *even on textured indoor scenes*.

**Layer 4 — datum.** Per-user unbiased template (Reuter architecture), understood as an
S-basis, with three additions: **leave-one-out construction** for any tested session (§6.3),
the regularised cofactor `Q_d′ = Q_d + E₂Q_tE₂*` so results are S-invariant (§6.2), and
**stable-subset identification** over the template-defining structures so the datum is
inferred rather than asserted — with the reference base **recorded alongside every result**.

**Layer 5 — direct change estimation.** M3C2-style patch comparison for geometric targets
(normal from a `D`-neighbourhood, mean position over a `d`-cylinder — **measure a patch, not
a point**); varifold distance for `DIS`-class and textureless targets; boundary-shift
integration for region-area targets. In all three cases estimate the change **directly**;
never difference two independently-estimated absolutes. Combine the `k` burst masks with
**STAPLE** (~200-line EM loop, public method, implementations in ITK/Apache-2.0) rather than
pooling scalar SDs after the fact — it yields a consensus mask *and* a spatial disagreement
map, which is exactly the information needed to tell "the patch moved" from "the segmentation
wobbled". Caveat kept: STAPLE assumes conditionally independent sources, and three photos
thirty seconds apart are not independent the way three raters are, so its performance
estimates will be over-confident unless between-capture correlation is modelled.

**Layer 6 — spatially variable detection limit.**
`LoD95%(i) = 1.96·√(σ₁(i)²/n₁ + σ₂(i)²/n₂) + reg`, per target, with `σ` from local scatter
where the noise is local and from a **propagated covariance** where it is correlated. Drive
`reg` to zero via Layer 4 rather than inflating the threshold.

**Layer 7 — hypothesis testing, not per-site p-values.** Overall model test first (*did
anything change?*), which also controls multiplicity for free. If rejected, search a curated
library of anatomically plausible `C` matrices — "waist only", "waist+hip together", "whole
torso scale", "left–right asymmetric" — and report the best-supported pattern via `V_q`, with
Baarda's B-method keeping size and power comparable across hypotheses of different dimension.
This is a better *readout*, not just better statistics: *"the best-supported explanation of
your last eight captures is a uniform torso reduction, not a waist-only reduction."*

**Layer 8 — verdict and readout.** A discriminated union with **no template that can fire
without a CI excluding zero**: `insufficient` | `no-change-detectable` | `trend` |
`changepoint` | `unstable`. Gated on three separate thresholds — statistically detectable,
**perceptible** (Weber/JND; CIEDE2000 perceptibility ΔE₀₀ ≈ 0.6–1.2), and communicable
without being misread. Anytime-valid/sequential inference, because a daily user is
continuously peeking and fixed-sample p-values are invalid under peeking. Never render a
slope or delta without a paired uncertainty qualifier; adding a bare mean to an uncertainty
visualisation is itself a documented biasing choice [paper, Kale, Kay & Hullman,
arXiv:2007.14516].

**Layer 9 — design-time reporting (the differentiated feature).** Compute and surface the
**minimal detectable deformation** before enrolment:

```
|∇₀| = σ · √( λ₀ / (c* · Q_r̂ · c) )       q=1, α=0.1%, γ=80% ⟹ λ₀ = 17.075
```

[paper, Velsink 2015, eq. 46 and §4.3]. Velsink: *"MDDs can be computed before the first
epoch is measured, i.e. in the design stage."* Translated: given the capture geometry, the
landmark noise model and the proposed cadence, print the smallest change this protocol could
ever detect at 80% power — **before the user takes a single photo, with no pilot study and
no historical data.** This converts the compiler's refusal from a heuristic into arithmetic:
*"you are asking to detect a 3 mm change; the MDD of this protocol is 11 mm; refuse, or
propose a protocol change that lowers the MDD."*

Two honest caveats. MDD is only as good as `σ` and `Q_r̂`, which come from a noise model that
does not yet exist and must itself be measured — so this is **not** an escape from the
repeatability problem, it is a multiplier on one measured noise model. And **a predicted MDD
must never be presented as a measured LSC.**

**Layer 10 — the gate that turns findings into commits.** There is no check anywhere in this
project — no code, no CI — that compares a user-facing sentence against the uncertainty its
own dossier says is available. `readout.ts` currently asserts *"Waist is down 0.4 cm a week
over the last three weeks"* from a 21-day OLS slope with **t ≈ 1.14, p ≈ 0.27** — a trend
statistically indistinguishable from zero, spoken in the voice of a measurement instrument.
That bug was diagnosed in this repo, down to the window size and t-statistic, on the same day
as this document. **Building the gate is worth more than the next ten dossiers**, and it is
the natural home for the perceptibility threshold, the no-baseline-of-one invariant, the
provenance fields, and the readout-encoding evidence.

### 10.1 What this architecture explicitly declines

- **The mesh stack.** 87.2% of the question corpus is answerable in 2D and only 1.7% needs
  true 3D. Deprioritising it simultaneously defuses the unowned geometry-validity criticism,
  declines the SMPL non-commercial trap and its viral training clause, avoids GHUM's own
  model card excluding *"applications requiring metric accurate depth"*, sidesteps
  confabulation-under-clothing, **and defers the derived-biometric-geometry artefact that
  triggers BIPA-style statutes and EU AI Act obligations.** Five independent reasons, one
  call.
- **Cloud sync**, permanently. Beyond the privacy cost it is the single feature that would
  move us from categorically-outside to arguably-inside an entire genus of wound-measurement
  patent claims whose claim 1 requires transmission to a remote server. Record it as a
  second, independent cost in the architecture decision record.
- **ComBat for device changes**, with the reason stated to the user. ComBat is the field's
  production answer to instrument change, and its empirical-Bayes shrinkage gets its power
  from borrowing strength across **many** batches — which for us means pooling device-
  transition statistics across users, which is exactly what no-egress forbids. The three
  honest options are single-user PDS (weaker), opt-in anonymised pooling (breaks the
  principle), or accept the weaker guarantee. **Decide explicitly and say which**, because
  "we harmonised across your device change" reads identically to a user regardless of which
  one happened, and the three have very different privacy properties.
- **Cross-polarised filters, flash/no-flash pairs, IR/UV channels, and TrueDepth-alongside-
  RGB.** Each turns a dormant Canfield patent claim live (EP3286695B1 needs differing
  modality; US8218862B2 needs controlled illumination). This trades against the correct
  finding that cross-polarisation is the clinical standard — **make that trade explicitly**,
  and route it through counsel. Note also that US9996923B2, the US sibling, replaces "differ
  in imaging modality" with a disjunctive list **including "a time"** — two RGB photos weeks
  apart satisfy it by definition, so single-modality is not a complete escape and the
  freedom-to-operate question is live regardless.

---

## 11. The numbers we still lack

Ordered by what they block. Everything above is downstream of these.

| # | Missing number | Blocks | Route |
|---|---|---|---|
| 1 | **`s_w` for every Axis metric on our own pipeline** | Every power calculation, every MDC, every refusal threshold, the Kalman observation variance, the PELT penalty | **AXIS-R1** (§9.2). Entirely within our control. |
| 2 | **Within-subject biological variation (CV_I) for erythema/melanin index and acne lesion count** | Any skin trend claim at all | Confirmed absent from the literature across five search angles, clinical instruments included. **Only AXIS-R1 will ever produce it.** |
| 3 | **Session-to-session ΔE₀₀ of a fixed reference patch on a fixed phone in a real home over weeks** | Whether any colour trend survives a week | Nobody has published it; DXOMARK measures and withholds it. Expect between 0.5 (dentistry floor, rigid flat target) and 10 (uncontrolled inter-device). Falls out of AXIS-R1. |
| 4 | **Lag-1 autocorrelation of daily body-measurement residuals in a free-living adult** | The days-to-detect answer changes by 60% across ρ ∈ {0, 0.3, 0.6} | Never measured by anyone. Falls out of AXIS-R1. Possibly novel data. |
| 5 | **Cross-session point-relocation error in mm, casual monocular photos, weeks apart** | The core capability claim | **Literally unpublished** for face, torso and limb. The genuine across-weeks evidence base is *34 lesions in 3 subjects*, and it degraded 94% → 70% across two consecutive 15-day intervals from illumination and pose drift alone. |
| 6 | **Postprandial waist magnitude** | The width of the capture window — a shipping decision | Direction confirmed twice, magnitude unpublished twice. One paywalled full text (PMC3175842). |
| 7 | **MediaPipe landmark repeatability; 3DMM identity-subspace session drift** | Every face metric built on them | Neither publishes it. Hours-to-days in-house (§9.3). |
| 8 | **Any published before/after measurement of an OS update changing photometric output** | Whether the reference-patch changepoint detector is necessary or paranoid | None found from any search vocabulary. Falls out of AXIS-R1; publishable alone. |
| 9 | **MCID for any Axis metric** | What the app should celebrate | Nobody has established what waist change a person *notices*. Interim substitute: a user-stated threshold checked against `MDC95` at protocol setup, with refusal when the threshold is below what the protocol resolves. |
| 10 | **Combined "percent still active × captures produced" curve for Axis specifically** | Whether §8's floor is a real wall or a modelling artefact | Only obtainable from our own usage data. Measurable in week one. |
| 11 | **Camera2 capability distribution across the live Android population** | What fraction of users can reach Tier 2 photometric control at all | No published statistic exists anywhere; Google acknowledges only the shape. |
| 12 | **`biologicalvariation.eu` contents** | Possibly nothing — but it has blocked three passes | HTTP 403 to automated fetch three times across two passes. **A real browser session is the single highest-value unexecuted step on this surface.** |

### 11.1 Contradictions preserved, not resolved

Per house rule, these stay visible:

- **Menstrual-cycle ECW:** Kanellakis 2023 finds a significant decrease (−0.474 kg); a second
  BIA study finds no significant difference. Unresolved.
- **Consumer face-scan precision:** two studies disagree by 3× (Qlone3D precision 2.97 ± 3.15 mm
  vs sub-mm claims elsewhere). The Qlone3D result is the more honest one for our regime — its
  *precision* is **worse than its trueness**, and a method whose scan-to-scan spread exceeds
  its bias cannot see small change.
- **ISAK acceptable-TEM targets:** the "5%/7.5%" figures imply ~4.3/6.4 cm on an 85 cm waist,
  **3–10× looser** than the 0.09–1.24 cm TEM skilled measurers actually achieve. Anchor to
  achieved TEM; do not use the acceptance thresholds as design targets.
- **Friction:** the clinical axis is right that *"the clinical numbers come from the protocol,
  not the algorithm"*; the math axis is right that a *uniform* friction budget is provably
  suboptimal. Both hold. The resolution — friction is **front-loaded and bounded**, and every
  unit removed from the daily loop is paid back with a **named** compensating mechanism — is
  now bounded by an actual functional form: adaptation benefit decreases **log-linearly** with
  enrolment data, so there is no cliff to reach and the correct enrolment budget is the point
  where the marginal increment falls below the perceptibility threshold.

---

## 12. The one-line verdict

The statistics are not the bottleneck and never will be — the methods are mature, free and
small. **The bottleneck is protocol control, scale stability, datum discipline, and
adherence**, in that order, and the correct role of this entire layer is to *measure* how bad
those are and to **refuse to speak when they are too bad**. A measurement product's most
important feature is the ability to say *"I cannot tell yet"*, and Axis does not currently
have it.
