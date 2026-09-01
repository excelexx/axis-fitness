# Signal, statistics and uncertainty for longitudinal self-measurement


> **Added 2026-08-31, and not folded into the text below.** **28 repositories** and **14 papers** were catalogued against this capability and are *not* discussed anywhere in this dossier. They are in [`../../reports/SOURCE_CATALOG.json`](../../reports/SOURCE_CATALOG.json) (filter on `capability`), tabulated in `reports/CAPABILITY_MATRIX.md` §19, and synthesised in [`../../reports/BROWNFIELD_EXPANSION_2026-08-31.md`](../../reports/BROWNFIELD_EXPANSION_2026-08-31.md).
>
> Every one carries `NOT MEASURED` for repeatability, and the paper rows record that the full text was not read. Treat them as a verified reading list, not as evidence.
>
> Worth looking at first: `deepcharles/ruptures`, `zhaokg/Rbeast`, `hildensia/bayesian_changepoint_detection`, `ejolly/pymer4`.

Capability area: `statistics`
Author: brownfield mapping pass
Accessed / verified: **2026-08-28** (all "accessed" stamps in §8 are this date unless noted)
Status: mapping pass only. Nothing cloned, nothing installed.

---

## 1. Scope

This dossier covers everything that happens **after** a metric has been extracted from
pixels and **before** a sentence is shown to the user: quantifying measurement error,
deciding whether an observed difference is real, estimating a trend and its uncertainty,
detecting regime changes, rejecting outliers, handling irregular sampling, separating
biological nuisance from measurement noise from true change, deciding when it is worth
asking the user for another capture, and calibrating the uncertainty the product reports.
It also audits the **numerical library ecosystem in TypeScript/JS**, because Axis is a
browser PWA with a hard no-egress guard (`tools/check-no-egress.mjs`) and a service-worker
offline requirement, which disqualifies a large fraction of the obvious answers.

**Explicitly NOT covered here** (belongs to sibling dossiers): segmentation quality,
registration of the same physical target across sessions (`capabilities/registration`),
camera intrinsics and metric scale recovery (`capabilities/geometry`, `capabilities/depth`),
pose-guided capture UX (`capabilities/capture`), and the goal→metric compilation
(`capabilities/compiler`). Where those surfaces set σ, I take σ as an input and say what
follows from it. One boundary is deliberately crossed: §3.4 propagates scale error into
circumference, because the resulting number (a 1% scale error is 0.85 cm of waist) is the
single most important input to everything else here and it must not fall between two
dossiers.

A second deliberate feature of this surface: **most of the value is methodology, not
software**. The formula sheet in §3.1 is 100% brownfieldable from published method at zero
integration cost. The library question is genuinely small once you accept that. §6 is
therefore unusually long relative to §3, and that is the honest shape of the area.

---

## 2. Candidate table

Weights licence is `n/a` for every row: this is a numerical-methods surface, there are no
model weights anywhere in it. The trap class here is different (GPL/LGPL contamination,
CDN-loaded runtimes that break the egress guard, and npm metadata that does not match its
repo) and is called out per row and in §6.

| Name | Kind | Input | Output | Platform | License (code / weights) | Maintained | Verdict |
|---|---|---|---|---|---|---|---|
| Measurement-error formula sheet (TEM/CV/ICC/SEM/MDC/RC) | paper-only | repeat measurements | s_w, MDC, RC | any | n/a (public method) / n/a | canonical | **ADOPT** |
| Slope power calculation (§3.2) | paper-only | σ, cadence, effect size | days-to-detect | any | n/a / n/a | canonical | **ADOPT** |
| OLS slope + t-interval | paper-only | (t, y) series | slope, CI, p | any | n/a / n/a | canonical | **ADOPT** |
| Local level / local linear trend (Kalman) | paper-only | irregular series | filtered level, slope, variance | any | n/a / n/a | canonical | **ADOPT** |
| `simple-statistics` 7.10.2 | oss-repo | arrays | descriptives, OLS m/b, MAD, t-test | browser | ISC / n/a | pushed 2026-08-27 | **ADOPT** |
| `@stdlib/stats-*` 0.2.3 (granular) | oss-repo | scalars | t-quantile, t-test, 1-way ANOVA | browser | Apache-2.0 / n/a | pub 2026-02-08 | **ADOPT** |
| Theil–Sen + Mann–Kendall | paper-only | series | robust slope, monotone-trend p | any | n/a / n/a | canonical | **TRIAL** |
| `ml-regression-theil-sen` 3.0.0 | oss-repo | (x,y) | robust slope/intercept | browser | MIT / n/a | pub 2024-05-17 | **TRIAL** |
| `d3-regression` 2.2.0 | oss-repo | (x,y) | LOESS/poly fits + R² | browser | BSD-3-Clause / n/a | pushed 2026-08-10 | **TRIAL** |
| `jstat` 1.9.6 | oss-repo | scalars | distributions incl. `studentt.inv` | browser | MIT (repo) / n/a | npm 2022-11; repo 2026-02 | **TRIAL** |
| Split conformal / EnbPI | paper-only | residuals | calibrated intervals | any | n/a / n/a | active research | **TRIAL** |
| PELT changepoint (own impl.) | paper-only | series | segment boundaries | any | n/a / n/a | canonical | **TRIAL** |
| `statsmodels` 0.15.0 | oss-repo | series | UnobservedComponents, OLS inference | server-cpu | BSD-3-Clause / n/a | rel. 2026-08-27 | **ADOPT** (offline harness) |
| `scipy` 1.18.1 | oss-repo | arrays | `theilslopes`, `kendalltau`, dists | server-cpu | BSD-3-Clause / n/a | rel. 2026-08-21 | **ADOPT** (offline harness) |
| `ruptures` 1.1.10 | oss-repo | series | PELT/BinSeg/Window/Dynp | server-cpu | BSD-2-Clause / n/a | pushed 2026-07-06 | **TRIAL** (harness) |
| `MAPIE` 1.5.0 | oss-repo | model + data | conformal intervals | server-cpu | BSD-3-Clause / n/a | rel. 2026-08-05 | **TRIAL** (harness) |
| `pymannkendall` 1.4.3 | oss-repo | series | 11 MK variants + Sen slope | server-cpu | MIT / n/a | rel. 2023-01; pushed 2025-03 | **TRIAL** (harness) |
| `bayesian_changepoint_detection` v0.4 | oss-repo | series | BOCPD run-length posterior | server-cpu | MIT / n/a | rel. 2022-04; pushed 2025-11 | **ASSESS** |
| `kalman-filter` 2.3.0 (npm) | oss-repo | series | multi-dim KF/EKF | browser | MIT / n/a | pub 2023-05-25 | **ASSESS** |
| `GPy` 1.14.2 / `GPyTorch` 1.15.2 | oss-repo | series | GP posterior + noise term | server-gpu/cpu | BSD-3 / MIT; n/a | 2026-08-07 / 2026-02-28 | **ASSESS** |
| `PyMC` 6.3.1 / `numpyro` 0.21.0 / `cmdstanpy` 1.3.0 | oss-repo | model spec | full posterior | server-cpu | Apache-2.0 / Apache-2.0 / BSD-3; n/a | active | **ASSESS** |
| `pingouin` 0.6.1 (`intraclass_corr`) | oss-repo | long-form df | all 6 ICC forms + CI | server-cpu | **GPL-3.0** / n/a | rel. 2026-03-28 | **HOLD** (licence) |
| `pyodide` 0.28.x / npm 314.0.6 | oss-repo | Python in browser | scipy/statsmodels in WASM | browser | MPL-2.0 / n/a | rel. 2026-08-25 | **HOLD** (32 MB, egress) |
| `filterpy` | oss-repo | series | KF/UKF/particle | server-cpu | MIT / n/a | **last commit 2022-08-22** | **HOLD** |
| `arquero` 8.0.3 / `mathjs` 15.2.0 / `ml-matrix` 6.15.0 | oss-repo | tables/matrices | dataframe verbs / linalg | browser | BSD-3 / Apache-2.0 / MIT; n/a | active | **ASSESS** |

Rejected candidates are in §6.

---

## 3. Per-candidate detail

### 3.1 The measurement-error formula sheet — **ADOPT**

**Kind:** paper-only / public methodology. **Licence:** none applies. **Integration cost:**
one TypeScript file, ~120 lines. **Capture friction added:** zero for the core formulas; a
one-time *repeatability probe* (§3.1.6) costs the user a handful of duplicate captures.

This is the single highest-value item on this surface and it costs nothing to acquire. The
vocabulary below should become the product's backbone, and the UI copy should be forbidden
from making a claim that these quantities do not license.

#### 3.1.1 Technical error of measurement

For `n` subjects each measured twice, with `D` the within-pair difference: [paper]

```
TEM   = sqrt( Σ D² / (2n) )
%TEM  = (TEM / M) × 100                     M = grand mean of the measurements
PE    = sqrt( Σ SD² / n )                   precision error, k>2 repeats per subject
CV    = SD / M
R     = 1 − (TEM² / SD²)  =  1 − (%TEM/CV)² coefficient of reliability
SEM   = SD × sqrt(1 − r_xx)                 r_xx usually an ICC
```
Source: Nutrients 2023 systematic review of digital anthropometry, methods table
(PMC9864001). [paper]

For `k > 2` repeats per subject, `TEM = sqrt( Σ_subjects Σ_repeats (x − x̄)² / (n(k−1)) )`
— i.e. the pooled within-subject SD. **`TEM` for k=2 is numerically identical to `s_w`, the
within-subject standard deviation, which is the same thing Bland & Altman call the
within-subject SD and ISO 5725 calls `s_r`.** Three literatures, one number. Axis should
pick one name — `s_w` — and never print the others.

**ISAK acceptable-TEM figures as reported by that review:** "0.1 kg, 3 cm and 2 cm for
weight, stature, and body circumferences respectively" [paper, PMC9864001]. ⚠️ Treat this
with suspicion: 3 cm of stature tolerance is wildly looser than the sub-1 %TEM figures the
same review reports for real devices, and looser than the 1.9 mm daily residual SD achieved
by a careful stretch protocol (§3.3). Do **not** use it as a target. A separate secondary
source gives the more commonly quoted ISAK targets of ≤5% intra-tester and ≤7.5%
inter-tester %TEM for skinfolds [anecdotal, search-result summary, not verified against the
ISAK manual]. `UNVERIFIED` — nobody on this project has read the ISAK manual.

#### 3.1.2 ICC — and why it is the wrong headline for Axis

Koo & Li 2016, *J Chiropr Med* 15(2):155–163, DOI 10.1016/j.jcm.2016.02.012, PMID 27330520.
Abstract retrieved verbatim via the Semantic Scholar Graph API. [paper]

> "There are 10 forms of ICCs. Because each form involves distinct assumptions in their
> calculation and will lead to different interpretations, researchers should explicitly
> specify the ICC form they used… The best practice of reporting ICC should include software
> information, 'model,' 'type,' and 'definition' selections."

> "**Based on the 95% confident interval of the ICC estimate**, values less than 0.5, between
> 0.5 and 0.75, between 0.75 and 0.9, and greater than 0.90 are indicative of poor, moderate,
> good, and excellent reliability, respectively."

The three selection axes (this is the practical decision tree):

| Axis | Options | Right answer for Axis-style test–retest |
|---|---|---|
| **Model** | 1 = one-way random; 2 = two-way random; 3 = two-way mixed | **2** if the "raters" (sessions/devices) are a random sample you want to generalise from; **3** if the single device *is* the population of interest. For a single phone measuring one user, model **3**. |
| **Type** | single rater/measurement, or mean of k | **single** — the product reports one capture, not the mean of k |
| **Definition** | absolute agreement, or consistency | **absolute agreement** — a systematic offset between sessions is a real error for us, not something to be partialled out |

So the canonical citation for a test–retest study of one device is **ICC(3,1), absolute
agreement, single measurement**, reported *with its 95% CI*, and judged on the CI's lower
bound. Note the mandate brief said "six ICC forms" (McGraw & Wong's naming); Koo & Li count
ten (Shrout & Fleiss × McGraw & Wong cross-product). Either way the three selection axes
above are the whole content.

**The critical caveat, and it is not a footnote.** ICC is
`σ²_between-subject / (σ²_between + σ²_error)`. It is a *relative* reliability index — it
answers "can this instrument rank different people?". Axis has one subject. As
`σ²_between → 0`, ICC → 0 for a *perfect* instrument. The published 3D-scanner literature
demonstrates the failure directly: the same devices report **ICC 0.975–0.999** for
circumferences while simultaneously reporting **%CV of 1–2%** and a mean absolute
difference between duplicate waist measurements of **0.7 ± 0.7 cm** [paper, PMC9864001].
An ICC of 0.999 and a 0.7 cm duplicate difference are the same instrument. The ICC is
inflated entirely by the spread of body sizes in the sample.

> **Product rule.** Axis must never quote an ICC as evidence that a measurement is good
> enough. Axis reports `s_w` (cm) and `MDC95` (cm). ICC appears only when comparing our
> instrument against a literature value that only published an ICC, and then with the
> between-subject SD stated alongside it.

#### 3.1.3 SEM, MDC, repeatability coefficient — the same constant three times

```
SEM  (agreement form)  = s_w = SD_diff / √2
MDC95 = 1.96 · √2 · SEM = 2.7718 · s_w
MDC90 = 1.645 · √2 · SEM = 2.3262 · s_w
RC    (repeatability coefficient, Bland–Altman) = 2.77 · s_w
r     (ISO 5725 repeatability limit)            = 2.8  · s_r
```
`MDC95`, `RC` and the ISO `r` are the same quantity under three names: the value below which
the absolute difference between two measurements under repeatability conditions lies with
95% probability. Sources: MDC formula and interpretation [paper, multiple rehabilitation-
methods sources]; RC = 2.77 × s_w [paper, PLOS ONE "The Case for Using the Repeatability
Coefficient…", DOI 10.1371/journal.pone.0073990]; ISO 5725-2:2025 defines the repeatability
limit `r` from `s_r`, conventionally `r ≈ 2.8 s_r` [standard, iso.org/standard/90054.html —
page returned HTTP 403 to automated fetch; the 2.8 factor is the standard 1.96√2 rounding
and is `[inference]` from the algebra, not read off the standard text]. BS ISO 21748 uses
the same `s_r` in its uncertainty-from-collaborative-study framework. `UNVERIFIED`: nobody
has read the ISO text; buy it before quoting clause numbers.

**MDC table for Axis units** (computed, `[inference]` from the formulas above):

| `s_w` (cm) | MDC95 = 2.77·s_w | MDC90 = 2.33·s_w | %TEM @ 85 cm waist | %TEM @ 38 cm calf |
|---|---|---|---|---|
| 0.20 | 0.55 | 0.47 | 0.24% | 0.53% |
| 0.30 | 0.83 | 0.70 | 0.35% | 0.79% |
| 0.40 | 1.11 | 0.93 | 0.47% | 1.05% |
| 0.50 | 1.39 | 1.16 | 0.59% | 1.32% |
| 0.60 | 1.66 | 1.40 | 0.71% | 1.58% |
| 0.80 | 2.22 | 1.86 | 0.94% | 2.11% |
| 1.00 | 2.77 | 2.33 | 1.18% | 2.63% |
| 1.50 | 4.16 | 3.49 | 1.76% | 3.95% |

Read the 0.80 row against the product's ambitions: **a single before/after pair, at a
plausible σ, cannot see less than 2.2 cm of waist change.** Everything Axis does that is
worth doing lives in the gap between that number and the ~1 cm/month a real user achieves.

Averaging `k` captures in one session divides `s_w` by √k:

| k captures averaged | effective `s_w` | MDC95 |
|---|---|---|
| 1 | 0.800 | 2.22 cm |
| 2 | 0.566 | 1.57 cm |
| 3 | 0.462 | 1.28 cm |
| 5 | 0.358 | 0.99 cm |
| 10 | 0.253 | 0.70 cm |

Three shutter presses in one session — near-zero marginal friction, since the user is
already standing in position — buys a 42% reduction in `s_w`. **This is the cheapest
accuracy available anywhere in the product**, and it is a capture-protocol change, not an
algorithm change. It only works against the *independent* error components (§3.4); it does
nothing about the pose and meal-state components, which are common to all k shots.

#### 3.1.4 Bland–Altman, used correctly

Bias = mean(A − B). Limits of agreement = bias ± 1.96 · SD(A − B). Plot difference against
the *mean* of the pair, never against one method (regressing difference on one method
manufactures spurious proportional bias).

The mistake that matters for Axis: **standard Bland–Altman assumes one pair per subject.**
With repeated measurements per subject you must decompose within- and between-subject
variance first, or the limits are wrong [paper, Myles & Cui, *Br J Anaesth* 99(3):309–311,
2007, DOI 10.1093/bja/aem214 — abstract-level access only, `UNVERIFIED` for the exact
variance-component formulas]. Since Axis's entire dataset is repeated measures on one
subject, the naive Bland–Altman is *never* the right tool for us against ourselves. It is
the right tool exactly once: comparing Axis's estimate against a tape measure across many
users in a validation study, one pair each.

Also report the CI of the limits themselves; with n=20 pairs the LoA are barely pinned down.

#### 3.1.5 MCID vs MDC

`MDC` is what the instrument can see. `MCID` (minimal clinically important difference) is
what the user would care about. They are independent, and if `MCID < MDC` the product should
say so out loud rather than pretend. Axis has no published MCIDs — nobody has established
what waist change a person "notices". `REPEATABILITY: n/a`; `MCID: no published data found`
for any Axis metric. The honest interim substitute is a user-stated threshold ("tell me when
it moves by 1 cm") checked against `MDC95` at capture-protocol setup time, with a refusal if
the user's threshold is below what the protocol can resolve.

#### 3.1.6 The repeatability probe — the one piece of new capture Axis must add

None of the above works without a per-user, per-metric `s_w`. Literature values (§3.3) are a
prior, not a substitute: `s_w` depends on this user's body, this phone, this room, this
lighting, this bathroom floor. The probe:

> On day 1 and again at ~day 14, the app asks for **3 captures in immediate succession**
> (step away, step back, recapture — the "step away" is essential, it is what makes them
> independent rather than three reads of the same frame). Pool the within-session SDs:
> `s_w = sqrt( Σ_sessions Σ_repeats (x − x̄_session)² / (Σ_sessions (k−1)) )`.

How many sessions? The χ² CI on an SD estimated from `m` degrees of freedom
(`[inference]`, computed):

| pairs / df | 95% CI on `s_w`, as a multiple of the point estimate |
|---|---|
| 5 | [0.62, 2.45] |
| 10 | [0.70, 1.75] |
| 15 | [0.74, 1.55] |
| 20 | [0.77, 1.44] |
| 30 | [0.80, 1.34] |
| 50 | [0.84, 1.24] |

Two sessions of 3 captures gives df=4 — the `s_w` estimate could be off by 2×, which means
`MDC95` could be off by 2×. Ten sessions of 3 (df=20) gets to ±40%. **Recommendation:** run
the probe as a repeating background ask — every ~10th capture day is a "triple day" — and
show `MDC` as a widening/narrowing band that tightens over the first quarter. Pool across
metrics of the same unit only on the relative scale (%TEM), never in absolute cm.

---

### 3.2 The slope power calculation — **ADOPT**. This is the decision-relevant result.

**Kind:** paper-only. All numbers below computed by this pass; tag `[inference]` from
standard OLS theory (the derivation is textbook, the arithmetic is ours). Script archived at
`scratchpad/power.py`, `scratchpad/power2.py`.

#### 3.2.1 Setup

For `n` observations equally spaced `Δt` days apart, with per-observation noise SD `σ`:

```
Sxx      = Δt² · n(n² − 1) / 12
SE(β̂)   = σ / √Sxx                                   (units per day)
detectable |β| ≥ (z_{1−α/2} + z_{1−power}) · SE(β̂)
             = 2.8016 · SE(β̂)     for 80% power, two-sided α = 0.05
             = 3.2415 · SE(β̂)     for 90% power
```
For large `n`, `SE(β̂) ≈ σ·√12 / (T·√n)` where `T = span in days`. Two consequences that
should drive the whole capture-cadence product decision:

1. **Span beats density.** Detectable slope scales as `T⁻¹·n^(−1/2)`. Doubling the span
   halves the detectable slope; quadrupling the number of captures does the same.
2. **But at fixed cadence, span and density move together**, so daily capture (`n ≈ T`)
   gives `T_detect ∝ (σ/β)^(2/3)`, while weekly gives `7^(1/3) = 1.913 ×` that.
   **Daily capture roughly halves time-to-detection versus weekly — if the errors are
   independent.** They are not entirely (§3.2.3).

Autocorrelated residuals inflate `Var(β̂)`; I use the standard AR(1) variance-inflation
approximation `(1+ρ)/(1−ρ)`, which is a crude first-order correction and is tagged
`[inference]` accordingly.

#### 3.2.2 THE TABLE — waist circumference, σ = 0.8 cm, true change 1 cm/month

Days until an OLS slope is significant at 80% power, two-sided α = 0.05:

| cadence | iid | AR(1) ρ=0.3 | AR(1) ρ=0.6 |
|---|---|---|---|
| daily | **38 d** (n=39) | 46 d (n=47) | 60 d (n=61) |
| every 2 days | 48 d (n=25) | 58 d (n=30) | 76 d (n=39) |
| every 3 days | 54 d (n=19) | 66 d (n=23) | 87 d (n=30) |
| weekly | **70 d** (n=11) | 84 d (n=13) | 112 d (n=17) |
| fortnightly | 84 d (n=7) | 112 d (n=9) | 140 d (n=11) |

At detection, the *total accumulated true change* is 1.25 cm (daily) vs 2.30 cm (weekly).

Sensitivity to σ, 1 cm/month, iid:

| σ (cm) | daily | weekly |
|---|---|---|
| 0.2 | 15 d | 28 d |
| 0.4 | 24 d | 42 d |
| 0.6 | 31 d | 56 d |
| 0.8 | 38 d | 70 d |
| 1.0 | 44 d | 84 d |
| 1.5 | 58 d | 105 d |
| 2.0 | 70 d | 133 d |

Sensitivity to effect size (σ = 0.8, daily, iid):

| true rate | days to detect | total change at detection |
|---|---|---|
| 0.25 cm/mo | 96 d | 0.79 cm |
| 0.50 cm/mo | 60 d | 0.99 cm |
| 1.00 cm/mo | 38 d | 1.25 cm |
| 2.00 cm/mo | 24 d | 1.58 cm |
| 4.00 cm/mo | 15 d | 1.97 cm |

Across all Axis metrics, using plausible σ (from §3.3 + §3.4) and plausible rates:

| metric | σ | true rate | daily | weekly |
|---|---|---|---|---|
| waist circumference, tight protocol | 0.8 cm | 1 cm/mo | 38 d | 70 d |
| waist circumference, loose protocol | 1.9 cm | 1 cm/mo | 68 d | 126 d |
| calf circumference (hypertrophy) | 0.5 cm | 0.25 cm/mo | 70 d | 133 d |
| calf circumference (hypertrophy) | 0.5 cm | 0.5 cm/mo | 44 d | 84 d |
| calf/waist ratio | 0.010 | 0.005/mo | 70 d | 133 d |
| lesion count (Poisson-ish, N≈20) | 4.5 | 2/mo | 76 d | 140 d |
| inflammation index 0–1 | 0.06 | 0.03/mo | 70 d | 133 d |
| under-eye darkness ΔE | 1.5 | 0.5/mo | 92 d | 175 d |

#### 3.2.3 What this means for the product, stated bluntly

- **Daily capture is useful, but not because a single day tells you anything.** It is useful
  because it compresses time-to-first-honest-statement from ~10 weeks to ~5–6 weeks. The
  user-facing framing must be "each capture buys a little more certainty", never "here's
  today's number".
- **Nothing honest can be said in the first month.** For every metric in the table, the
  fastest honest verdict is ~5 weeks with daily capture. The product's onboarding must
  promise a first verdict at week 5–6, not week 1. Anything shown before then is a
  provisional band, not a claim.
- **The one-month expectation is roughly the natural product cadence anyway** — which is
  the good news. A 6-week "first verdict" milestone is a coherent product beat.
- **The correction for autocorrelation is not optional.** Body measurements have real
  serial dependence (a bloated week is a bloated week). At ρ=0.6 the daily-capture answer
  degrades from 38 to 60 days, which is worse than iid-weekly. Axis must estimate ρ from the
  user's own residuals (Durbin–Watson or a lag-1 autocorrelation on the detrended residuals)
  and inflate the slope CI, or it will systematically over-claim.
- **Slope beats delta by about two months.** At σ = 0.8, `MDC95` for a single before/after
  pair is 2.22 cm; the daily-fit slope resolves a 1 cm/month trend after 38 days, i.e. after
  1.25 cm of change. The trend estimator is worth ~2 months of waiting relative to
  "compare today with last month".

#### 3.2.4 Direct finding against the current code

`src/domain/series.ts:slopePerWeek()` defaults to `windowDays = 7` and requires only 3
points; `src/domain/readout.ts:readoutFor()` calls it with `windowDays = 21` and, if it
returns anything at all, emits a sentence of the form *"Waist is down 0.4 cm a week over the
last three weeks."*

At σ = 0.8 cm and daily capture (`[inference]`, computed):

| window | n | SE(slope) | minimum detectable slope, 80% power |
|---|---|---|---|
| 7 d (`slopePerWeek` default) | 7 | 4.60 cm/month | **12.9 cm/month** |
| 21 d (`readoutFor`) | 21 | 0.878 cm/month | **2.46 cm/month** |
| 42 d | 42 | 0.310 cm/month | 0.87 cm/month |
| 90 d | 90 | 0.099 cm/month | 0.28 cm/month |

So the 21-day readout sentence fires at slopes ~2.5× smaller than the data can support. A
true 1 cm/month trend produces `t ≈ 1.14`, `p ≈ 0.27`. **The readout currently asserts
trends that are statistically indistinguishable from zero, in the voice of a measurement
instrument.** The file's own docstring says the template design exists so it "can only say
things the data supports" — the templates are constrained, but the *slope* feeding them is
not. Fixing this is a gate, not a rewrite: compute `SE(β̂)`, form the t-interval, and route
to a "not yet resolvable" template when the interval straddles zero.

Two adjacent honesty bugs found while reading:

- `bucketise()` normalises to `0.3 + 0.7·(v − min)/range` over the *chart's own* min/max.
  A pure-noise flat series is redrawn as a full-height dramatic chart. The y-axis must be
  scaled to something exogenous — ideally `± 2·MDC95` around the fitted level — so that
  "noise looks flat" is a visual property, not a coincidence.
- `smooth()` is a centred moving average, so its final point (the one the user looks at) is
  an average over only `⌈window/2⌉` neighbours and has ~√2 the variance of the interior
  points, while being drawn with the same weight. Either draw the last half-window with a
  visible uncertainty flare, or use the Kalman filtered level (§3.5), which handles the
  edge correctly by construction.

---

### 3.3 The biological noise floor — what no camera can beat

This section is evidence, not software. It sets the floor under every σ in §3.2, and it is
the reason the product's resolution limit is a *protocol* question rather than a *computer
vision* question.

| nuisance signal | magnitude | source |
|---|---|---|
| Circadian stature loss | **19.3 mm (1.1% of stature)** trough-to-peak; 54% lost in the first hour after rising, 80% within 3 h; ~70% regained in the first half of the night | Spine 1985, PMID 4002039, n=8 young adults, 1 mm measurement accuracy [paper] |
| Circadian stature loss, replication | 19.3 mm / 1.1%; peak at 07:30 on waking, trough at midnight; 71% of night gain in the first half of sleep | *Chronobiol Int* 1984, PMID 6600017, n=8 adult males, micrometer to 0.01 mm [paper] |
| Diurnal height, children | 0.94–1.03 cm lost in the first 3 h after rising; max 1.41–1.44 cm loss by 15:00; partial recovery of +0.38–0.42 cm over the next 6 h | *Ann Hum Biol* 2001, PMID 11293727, 2 siblings, 5×/day for 8 days [paper] |
| **Best achievable daily residual SD, rigorous protocol** | **SD = 0.19 cm** (stretched technique) vs 0.23 cm (unstretched), over 365 consecutive daily height measurements, residual against a fitted growth curve | same, PMID 11293727 [paper] |
| Day-to-day body mass | SD of relative day-to-day difference **0.53%** at 1-day interval, **0.69%** at 7-day interval; ≈ 0.40 kg / 0.52 kg on a 75 kg adult; stable over ~26 years | *Renal Failure* 2023, PMC10653631, 9 521 days of standardised measurements, n=1 healthy male [paper] |
| Menstrual cycle: body weight | **+0.450 kg** during menstruation vs first week (p=0.007) | Kanellakis et al., *Am J Hum Biol* 2023, DOI 10.1002/ajhb.23951, n=42, BIA twice weekly over one cycle [paper] |
| Menstrual cycle: fluid | extracellular water −0.474 kg (p=0.003), total body water −0.585 L (p=0.046), fat-free mass −0.802 kg (p=0.043) across the first quarter | same [paper] |
| **Menstrual cycle: limb circumference** | **mid-upper-arm circumference −0.25 cm** across the first quarter | same [paper] |
| **Abdominal girth from posture alone** | **32 ± 5 mm girth increase** (p=0.001) from voluntary diaphragmatic contraction vs relaxation, with diaphragm descent of 21 ± 3 mm | *Nutrients* 2021, PMC7922384, n=16 healthy women [paper] |
| Postprandial waist circumference | "significantly increased" 30 min after food consumption, in both measured positions | *Eur Spine J* 2011, PMC3175842, n=63 men. **Magnitude not in the abstract; full text not open access. `UNVERIFIED`.** [paper, partial] |

**The 3.2 cm number is the most important line in this dossier.** A voluntary
abdominothoracic postural change moves measured waist girth by 32 mm. The best published 3D
scanner TEM for waist is around 5 mm (§3.4). *The user's diaphragm is a 6× larger error
source than the instrument.* No improvement in segmentation, no better ellipse model, no
depth sensor, no SMPL fit touches this. Only capture protocol touches it.

Corollaries the product must adopt:

1. **Breath phase must be an explicit, enforced part of the capture protocol** for any
   torso metric — end of a normal quiet exhale, held, with an on-screen countdown. Not
   "stand naturally".
2. **Time-of-day must be pinned**, and the app already has the affordance
   (`Settings.captureWindowStart/End`). For torso and stature-derived metrics the window
   should be narrow (±1 h) and morning-fasted; for stature specifically the literature says
   the *most stable* window is late (18:00–21:00) because the creep curve has flattened
   [paper, PMID 11293727] — so the right window is metric-dependent, not global. The current
   default `07:00–23:00` is a 16-hour window and is, for waist, worth about 1.6 cm of σ.
3. **Menstrual cycle phase must be a first-class covariate** for any user who has one. A
   0.25 cm arm-circumference swing is the same order as the entire per-month effect a
   hypertrophy goal is trying to detect (0.25–0.5 cm/month). Not modelling it means the
   product will report a spurious 2-week oscillation as "gains" and then "losses". This is
   a *known, published, periodic* nuisance — the cheapest possible thing to regress out, if
   the user opts to provide cycle-start dates. Regress on `sin/cos(2π·day/period)` with the
   period estimated from user-provided starts, or include it as a seasonal component in the
   state-space model (§3.5).
4. Body weight, if Axis ever ingests it, has an irreducible 0.53%/day SD. On 75 kg that is
   0.40 kg. Any "you lost 0.3 kg today" statement is noise, always.

**Consequence for the whole product thesis:** the honest resolution limit is set by biology
and protocol, not by the camera. Investment in a better estimator has a hard ceiling that a
capture-protocol change does not.

---

### 3.4 Uncertainty propagation, pixels → metric — **ADOPT** (delta method + MC probe)

The current pipeline (`src/analysis/body.ts`) takes per-row silhouette widths and converts a
width/depth pair to a circumference via the Ramanujan ellipse approximation:

```
C ≈ π [ 3(a + b) − sqrt( (3a + b)(a + 3b) ) ]
```

**First-order (delta-method) propagation.** For any `f(x)` with input covariance `Σ`:
`Var(f) ≈ J Σ Jᵀ`, `J = ∂f/∂x`. Two facts fall straight out:

- `C` is **homogeneous of degree 1** in `(a, b)`. So if the pixel→cm scale factor `s` carries
  relative error `δ`, then `C` carries relative error `δ` — exactly, one for one, no
  attenuation. **A 1% error in metric scale is 0.85 cm on an 85 cm waist**, which alone
  exceeds the best published scanner TEM. `[inference]`, trivially from homogeneity.
- `∂C/∂a` and `∂C/∂b` are both ≈ `π·(something between 1.0 and 1.6)` over the aspect ratios
  a human torso occupies, so semi-axis errors enter with a ~3–5× multiplier into `C`. A 1 mm
  semi-axis error is ~3–5 mm of circumference.

Because `s` propagates 1:1 and is *the same physical quantity across sessions*, the
distinction that matters is whether `s` is **stably wrong** (a fixed 2% overestimate — fine,
it cancels in every difference and every slope) or **re-estimated per session** (fatal,
because `δ(t)` then injects a fresh 0.85 cm of independent noise into every capture). This is
principle 1 of the product brief, expressed as one equation. **Recommendation: estimate the
scale factor once per user, persist it, and re-estimate only on an explicit re-calibration
event — never silently per capture.** If per-capture re-estimation is unavoidable, the
per-capture `s` must be shrunk hard toward the persisted prior (a Kalman update on `log s`
with a very small process variance).

**Monte-Carlo probe as the honest alternative.** The delta method needs `Σ` on the inputs,
which nobody has. A cheaper and more truthful estimator: **jitter the pipeline** — perturb
the segmentation threshold, the row-selection landmark, and the assumed scale by their
plausible ranges, recompute `C` 100–200×, and take the empirical SD. Costs milliseconds on
an already-decoded frame, requires no extra user action, and yields a per-capture σ that
correctly widens on bad frames. This is the pragmatic ADOPT.

**Illustrative variance budget** (all four terms `[inference]`, anchored to §3.3 biology and
§3.4 literature TEM; treat as a hypothesis to be replaced by the §3.1.6 probe):

| component | SD | share of variance |
|---|---|---|
| segmentation / contour TEM | 0.50 cm | 31.9% |
| pose, stance, breath-hold phase | 0.40 cm | 20.4% |
| camera distance & focal-length scale error | 0.35 cm | 15.7% |
| residual within-day biology (fasted, AM) | 0.50 cm | 31.9% |
| **total** | **0.88 cm** | MDC95 = 2.45 cm |
| + uncontrolled time-of-day / meal state (add 1.6 cm) | **1.83 cm** | MDC95 = 5.07 cm; **1.62× longer to detect** |

The last row is the protocol argument in one number.

**Existing hooks to reuse.** `Scan.confidence` (0..1 from sharpness/exposure/alignment) and
`Scan.lightDelta` already exist in `src/domain/types.ts`. They are currently descriptive.
They should become **heteroscedastic weights**: `σ_i = σ_base / g(confidence_i)`, feeding a
weighted OLS and a Kalman observation variance. That converts an unused field into
statistical machinery for free, and it is the single cheapest upgrade in this dossier after
the slope CI.

---

### 3.5 Local level / local linear trend (state-space) — **ADOPT** as the core model

**Kind:** paper-only method; reference implementation `statsmodels.tsa.statespace.structural
.UnobservedComponents` (BSD-3-Clause, v0.15.0 released 2026-08-27). Docs verified
2026-08-28.

This is precisely the right model class for the product brief's "true underlying value
drifts slowly, observations are noisy". State equations, as documented [vendor/docs]:

```
local level   ("llevel"):   y_t = μ_t + ε_t
                            μ_t = μ_{t−1} + η_t
local linear  ("lltrend"):  y_t = μ_t + ε_t
   trend                    μ_t = μ_{t−1} + β_{t−1} + η_t
                            β_t = β_{t−1} + ζ_t
```
Estimated parameters: `sigma2.irregular`, `sigma2.level`, `sigma2.trend` (plus seasonal /
cycle / AR terms in richer specs). statsmodels exposes 14 named specifications including
`rwdrift`, `strend` (smooth trend, `sigma2.level = 0`), `rtrend`, `lldtrend`.

**Why this is the right answer and not just a fashionable one:**

- It gives the user a *current level* estimate with a variance attached — which is what
  "where am I today?" actually means, as opposed to "what did the camera say today?".
- It gives a *current slope* `β_t` with a variance — which is "am I improving?" with an
  honest error bar.
- It handles **missing days natively**: skip the update step, run only the prediction step.
  No imputation, no resampling to a grid, no fabricated data. Given that Axis users will
  miss days, this is worth a great deal. (The statsmodels doc page I fetched did not state
  the missing-data behaviour explicitly — `UNVERIFIED` at the docs level, though it is a
  standard property of the Kalman recursion and statsmodels' state-space framework does
  document NaN handling elsewhere. `[inference]`.)
- Irregular *spacing* is handled by making the transition matrix and process covariance
  functions of `Δt` (the continuous-time / local-linear-trend-with-time-varying-`Q` form).
  statsmodels' `UnobservedComponents` assumes a fixed frequency; for genuinely irregular
  timestamps, either bin to daily with missing days (recommended — Axis captures are
  naturally at most one per day) or hand-roll the `Δt`-scaled recursion.

**Steady-state behaviour, and how much filtering actually buys** (`[inference]`, computed
from the algebraic Riccati solution `K = (−q + √(q² + 4q))/2` with `q = σ²_level/σ²_obs`):

| σ_obs | σ_level | q | steady-state gain K | filtered SD of level | effective averaging window |
|---|---|---|---|---|---|
| 0.80 | 0.05 | 0.0039 | 0.061 | **0.197 cm** | ~16.5 observations |
| 0.80 | 0.10 | 0.0156 | 0.117 | 0.274 cm | ~8.5 |
| 0.80 | 0.20 | 0.0625 | 0.221 | 0.376 cm | ~4.5 |
| 0.80 | 0.40 | 0.2500 | 0.390 | 0.500 cm | ~2.6 |
| 0.50 | 0.10 | 0.0400 | 0.181 | 0.213 cm | ~5.5 |

Read the first row: with a genuinely slow-drifting body (0.05 cm/day of true level movement)
and 0.8 cm of observation noise, the filter reports the current level to ±0.20 cm — a **4×
improvement over the raw capture**, at the cost of ~16 observations of lag. That is the
product's headline number for "today's value", and it is why the app should show the
*filtered* level, with the raw capture as a faint dot, rather than the reverse.

**Failure modes.** (a) Over-smoothing — if `σ_level` is estimated too small, a real step
change (started a new medication, changed training block) takes ~1/K observations to appear.
Mitigate with the changepoint detector (§3.6) running in parallel and resetting the filter's
covariance on a detection. (b) With n < ~30 the variance parameters are poorly identified
and MLE frequently lands on a boundary (`σ²_level = 0`, i.e. a straight line). Mitigate by
**fixing** `σ²_irregular` to the value measured by the repeatability probe (§3.1.6) rather
than estimating it — statsmodels supports fixed parameters via `fix_params`. This is a
large practical win: the probe gives you the observation variance for free, so only one
parameter is left to estimate.

**Capture friction added:** zero. **What it eliminates from our product:** the entire
"smoothed line", "current value", and "current slope" trio, replaced by one principled
object. **What remains unsolved:** the model has no notion of *why* the level moved, so it
cannot separate a real fat loss from a two-week dehydration; that needs the covariates in
§3.3.

---

### 3.6 Changepoint detection — **TRIAL**

Two families, both worth having, for different jobs.

**PELT (offline, retrospective segmentation).** `ruptures` v1.1.10 (released 2025-09-10;
repo `deepcharles/ruptures` pushed 2026-07-06; 2 077 stars; 35 open issues; not archived;
**BSD 2-Clause**, verified by reading `LICENSE` via the GitHub contents API — "Copyright (c)
2017-2021, ENS Paris-Saclay, CNRS"). Pure Python over numpy/scipy. Exact segmentation with
pruning, `O(n)`-ish in practice. The penalty must be chosen from `σ`: the standard BIC-style
choice is `pen = k·σ²·log n`, so **the repeatability probe feeds the changepoint detector
too**. Verdict TRIAL for the offline harness; for the shipped app, `n` is 30–300 points and
a direct PELT implementation over an L2 cost is ~60 lines of TypeScript — see §6 on why
importing a JS changepoint package is worse than writing one.

**BOCPD (online, streaming — the right shape for a daily app).** Adams & MacKay,
*Bayesian Online Changepoint Detection*, arXiv:0710.3742, submitted 2007-10-19 [paper,
abstract verified verbatim]. Maintains the posterior over **run length** (time since the
last changepoint) by message passing; "highly modular so that the algorithm may be applied
to a variety of types of data". Per-timestep cost is `O(t)` naively, `O(1)` amortised with
run-length truncation (`[inference]` — the paper's abstract does not state complexity).
This is exactly what a daily-capture app wants: after each capture, "what is the probability
that something changed recently?" with no refit of history. Reference implementation
`hildensia/bayesian_changepoint_detection`, MIT, 775 stars, last release v0.4 (2022-04-05),
repo pushed 2025-11-06 — usable but semi-dormant; verdict **ASSESS**, and the algorithm is
~100 lines so a direct port is realistic.

**Product use, and a warning.** The honest use of changepoint detection here is *defensive*,
not celebratory: it should mainly fire when the **capture protocol** changed (new phone, new
room, new lighting, user started wearing different clothes), producing a step that a trend
model would otherwise absorb as "progress". Register a detected step against the capture
metadata (`lightDelta`, device, time-of-day) before ever attributing it to the body. A step
that coincides with a device change is a calibration event and should trigger a
re-baselining prompt, not a congratulatory sentence.

---

### 3.7 Robust slopes: Theil–Sen and Mann–Kendall — **TRIAL**

**Theil–Sen**: the median of all `C(n,2)` pairwise slopes. Breakdown point 29.3%
[textbook, `[inference]`]. Insensitive to a handful of catastrophic captures — which is
exactly the Axis failure mode (one frame where the segmentation grabbed a door frame). CI
via the Kendall-τ-based Sen method. `scipy.stats.theilslopes` returns slope, intercept and
CI. In JS: `ml-regression-theil-sen` v3.0.0, MIT, published 2024-05-17, 41 k weekly
downloads, repo `mljs/regression-theil-sen`. Returns slope and intercept; **no CI** — the
Sen CI would have to be added (~30 lines given a normal quantile).

**Mann–Kendall**: nonparametric test for a monotone trend; no distributional assumption; the
right significance test to pair with Theil–Sen. `pymannkendall` v1.4.3 (MIT, release
2023-01-14, repo pushed 2025-03-22, 289 stars, 8 open issues) implements 11 MK variants and
2 Sen-slope estimators, including **seasonal MK** and the variance-corrected variants
(Hamed & Rao / Yue & Wang) that account for serial autocorrelation. Given §3.2.3, the
autocorrelation-corrected variants are the ones Axis actually needs.

**Verdict.** Use Theil–Sen + MK as a **robustness cross-check**, not as the primary
estimator: if the OLS slope and the Theil–Sen slope disagree materially, that is a signal
that outliers or a changepoint are driving the OLS answer, and the product should decline to
make a claim. Two estimators disagreeing is far better product information than one
estimator being confident. `REPEATABILITY: n/a` — these are estimators, not instruments.

---

### 3.8 Conformal prediction — **TRIAL** (for calibrating our own uncertainty)

The problem this solves: the state-space model's reported variance is only right if the
model is right. Conformal prediction gives **distribution-free, finite-sample marginal
coverage** guarantees from the residuals alone.

- **Split conformal**, the simple version: hold out a calibration set, take the `⌈(n+1)(1−α)⌉`
  order statistic of the absolute residuals as the interval half-width. For 90% coverage you
  need `n ≥ 1/α − 1 = 9` calibration residuals at an absolute minimum; 20+ in practice
  `[inference]`.
- **Standard conformal requires exchangeability**, which a time series violates. The relevant
  fix is **EnbPI** — Xu & Xie, *Conformal prediction for time series*, arXiv:2010.09107
  (submitted 2020-10-18, last revised 2023-02-16) [paper, abstract verified verbatim]:
  "a computationally efficient algorithm called EnbPI that wraps around ensemble predictors,
  which is closely related to conformal prediction (CP) but **does not require data
  exchangeability**."
- Library: **MAPIE** v1.5.0 (released 2026-08-05; `scikit-learn-contrib/MAPIE`;
  BSD-3-Clause; 1 584 stars; 24 open issues; pushed 2026-08-14). Python only; harness use.

**Concrete Axis use.** Run the state-space model's one-step-ahead prediction errors through
split conformal to produce the band drawn on the chart. If the model's nominal 95% band only
achieves 80% empirical coverage on this user's residuals, conformal widens it automatically.
This converts "our model says ±0.2 cm" into "±0.2 cm and we have checked that it is really
95%", which for a measurement product is the difference between a claim and a guess. A
coverage diagnostic (empirical hit rate of the 95% band, plus a PIT histogram) should ship
as an internal debug view from day one.

---

### 3.9 Python numerical stack for the **offline validation harness** — **ADOPT**

Axis ships no Python. But the repeatability study, the σ estimation, the power curves and
the model-selection work all need a real stack, run offline on the developer's machine over
a captured dataset. Verified 2026-08-28 via the GitHub API:

| package | version | released | licence | repo health |
|---|---|---|---|---|
| `statsmodels` | 0.15.0 | 2026-08-27 | BSD-3-Clause | pushed 2026-08-27, 11 595 ★, 2 807 open issues |
| `scipy` | 1.18.1 | 2026-08-21 | BSD-3-Clause | pushed 2026-08-28, 14 962 ★, 1 839 open issues |
| `ruptures` | 1.1.10 | 2025-09-10 | BSD-2-Clause | pushed 2026-07-06, 2 077 ★, 35 open |
| `MAPIE` | 1.5.0 | 2026-08-05 | BSD-3-Clause | pushed 2026-08-14, 1 584 ★, 24 open |
| `pymannkendall` | 1.4.3 | 2023-01-14 | MIT | pushed 2025-03-22, 289 ★, 8 open |
| `PyMC` | 6.3.1 | 2026-08-16 | **Apache-2.0** (GitHub reports `NOASSERTION`; verified by reading `LICENSE`: "PyMC is distributed under the Apache License, Version 2.0") | pushed 2026-08-24, 9 728 ★ |
| `numpyro` | 0.21.0 | 2026-05-02 | Apache-2.0 | pushed 2026-08-28, 2 748 ★ |
| `cmdstanpy` | 1.3.0 | 2025-10-20 | BSD-3-Clause | pushed 2026-08-03, 198 ★ |
| `GPy` | 1.14.2 | 2026-08-07 | BSD-3-Clause | pushed 2026-08-08, 2 161 ★, 252 open |
| `GPyTorch` | 1.15.2 | 2026-02-28 | MIT | pushed 2026-07-10, 3 906 ★, 412 open |

**`pingouin` 0.6.1 is the licence trap on this surface.** It is the only Python library with
a first-class `intraclass_corr()` returning all six ICC forms with CIs — and it is
**GPL-3.0** (verified by reading `LICENSE`). Using it inside a never-distributed internal
analysis notebook is fine; linking or vendoring it anywhere near shipped product code is
not. Since §3.1.2 argues we should not be reporting ICC as a headline anyway, the cleanest
answer is: compute ICC(3,1) from a two-way ANOVA table in `statsmodels` when a reviewer
demands one, and skip `pingouin` entirely.

**Gaussian processes** (`GPy`, `GPyTorch`) deserve a note. A GP with an RBF (or Matérn-3/2)
kernel plus an **explicit white-noise term** is a beautiful fit for the problem statement —
it naturally handles irregular sampling, gives a posterior mean and variance everywhere, and
the learned noise variance *is* `s_w`. The reason it is ASSESS and not ADOPT is that with
n=30–200 one-dimensional points, a GP and a local-linear-trend state-space model give
almost identical answers, and the state-space model is ~200 lines of dependency-free
TypeScript while the GP is a PyTorch dependency. **The GP is the right research tool and the
wrong shipping tool.** Use it in the harness to check whether the state-space model's
smoothness assumption is costing anything.

**`filterpy` — HOLD.** MIT, 3 862 stars, but the last actual commit is **2022-08-22**
(verified via the commits API; the repo's `pushed_at` of 2024-02 is misleading). It is a
teaching library, it duplicates what statsmodels does with more rigour, and it is
effectively unmaintained. Do not add it.

---

### 3.10 The TypeScript / browser numerical ecosystem — audited honestly

This is where the mandate said the audit matters most, so here it is without hedging.

**Verified metadata (npm registry + GitHub API, 2026-08-28):**

| package | latest | published | licence | weekly dl | verdict |
|---|---|---|---|---|---|
| `simple-statistics` | 7.10.2 | 2026-08-19 | ISC | 1 360 268 | ADOPT |
| `mathjs` | 15.2.0 | 2026-04-07 | Apache-2.0 | 3 859 827 | ASSESS |
| `ml-matrix` | 6.15.0 | 2026-08-05 | MIT | 1 667 958 | ASSESS |
| `jstat` | 1.9.6 | **2022-11-21** (repo pushed 2026-02-28) | MIT (repo) / none declared in npm metadata | 978 117 | TRIAL |
| `d3-regression` | 2.2.0 | 2026-07-07 | BSD-3-Clause | 714 956 | TRIAL |
| `ml-regression-simple-linear` | 3.0.1 | 2024-05-17 | MIT | 136 644 | ASSESS |
| `ml-regression-theil-sen` | 3.0.0 | 2024-05-17 | MIT | 41 241 | TRIAL |
| `@stdlib/stats` | 0.4.1 | 2026-06-05 | Apache-2.0 | 38 104 | ADOPT (granular subpackages) |
| `@stdlib/stats-base-dists-t-quantile` | 0.2.3 | 2026-02-08 | Apache-2.0 | — | ADOPT |
| `@stdlib/stats-ttest` | 0.2.3 | 2026-02-08 | Apache-2.0 | — | ADOPT |
| `@stdlib/stats-anova1` | 0.2.3 | 2026-02-08 | Apache-2.0 | — | ADOPT |
| `arquero` | 8.0.3 | 2025-05-29 | BSD-3-Clause | 72 986 | ASSESS |
| `kalman-filter` | 2.3.0 | 2023-05-25 | MIT | 3 297 | ASSESS |
| `kalmanjs` | 1.1.0 | 2019-01-20 | **LGPL-3.0** | 6 618 | REJECT |
| `pyodide` | 314.0.6 | 2026-08-25 | MPL-2.0 | 615 524 | HOLD |
| `regression` | 2.0.1 | **2017-12-10** | MIT | 209 402 | REJECT (abandoned) |
| `loess` | 1.3.5 | **2017-12-19** | — | 360 | REJECT (abandoned) |
| `fastloess` / `fastloess-wasm` | 1.1.0 | 2026-08-25 | — | 164 | HOLD (3 days old) |
| `conformal-js` | 0.1.0 | 2026-03-01 | MIT | **1** | REJECT |
| `bayesian-changepoint` | 1.0.1 | 2020-04-02 | MIT | 1 619 | REJECT (see below) |
| `changepoint-edivisive` | 0.1.2 | 2026-08-14 | — | 29 | REJECT |
| `karaul` | 0.1.0 | 2026-05-14 | — | 5 | REJECT |
| `danfojs` | 1.2.0 | 2025-04-03 | MIT | 4 741 | ASSESS |

**Findings, verified against the actual APIs, not from memory:**

1. **`simple-statistics.linearRegression()` returns `{m, b}` and nothing else.** No standard
   error of the slope, no confidence interval, no p-value. Verified against the official docs
   at simple-statistics.github.io/docs. It *does* have `medianAbsoluteDeviation`, `quantile`,
   `tTest`, `tTestTwoSample`, `sampleCorrelation`, `rSquared`, `bisect`. **Absent:**
   confidence intervals of any kind, ANOVA, ICC, LOESS, Theil–Sen, Kendall's τ, changepoint.
2. **`d3-regression` exports 9 fits including `regressionLoess` (bandwidth, default 0.3) and
   returns `rSquared` on all of them — and returns no confidence interval, standard error or
   p-value on any of them.** Verified against the README at
   `raw.githubusercontent.com/HarryStevens/d3-regression/master/README.md`.
3. **`jstat` has the distribution functions we need**: `jStat.studentt.inv(p, dof)` is
   present — verified by reading `src/distribution.js` line 615 via the GitHub contents API.
   But the npm package has not been republished since 2022-11-21 despite repo activity in
   2026-02, and the npm registry metadata declares no licence field (the repo is MIT). That
   staleness plus the metadata gap is why it is TRIAL, not ADOPT.
4. **`@stdlib` is the one serious answer for distribution functions.** Granular Apache-2.0
   packages, tree-shakeable, actively published (2026-02 for the stats subpackages). It
   provides `t-quantile`, `ttest`, and `anova1` as separate installs, which is the exact set
   needed to turn an OLS slope into a t-interval and to build an ICC from an ANOVA table.
5. **There is no ICC implementation in JavaScript.** An npm search for "intraclass
   correlation" returns only HTTP request-correlation-ID middleware. Zero relevant results.
6. **There is no trustworthy Gaussian-process regression in JavaScript.** Searching returns
   only Gaussian *blur* and Gaussian *splatting* packages, plus `ml-kernel-gaussian` (a
   kernel function, not a regressor).
7. **There is no trustworthy conformal-prediction package in JavaScript.** `conformal-js`
   v0.1.0 has **1 weekly download**, was published 2026-03-01 by the npm user `aihubcenter`
   under a repo at `auraquantech/conformal-js`. Not a dependency for a privacy-critical app.
8. **The JS changepoint packages are a supply-chain hazard, not a solution.**
   `bayesian-changepoint@1.0.1`'s npm **description is literally "Useful Grid algorithm from
   Material-UI (https://github.com/mui-org/material-ui)"** while its repository field points
   at `mathew-kurian/BayesianChangePointJS`. Package metadata that does not match its own
   repo is exactly the smell that a repo with `npm audit --audit-level=high` in CI and a
   build-time egress proof should refuse on principle. `changepoint-edivisive` (v0.1.2,
   29 weekly downloads, first published 2026-08-14) and `karaul` (v0.1.0, 5 weekly
   downloads) are two weeks old.
9. **Pyodide is technically capable and architecturally disqualified.** Verified: the
   `pyodide-lock.json` for v0.28.3 lists 343 packages including `numpy 2.2.5`,
   `scipy 1.14.1`, `statsmodels 0.14.4`, `pandas 2.3.1`, `scikit-learn 1.7.0`. The main
   branch has moved on to `scipy 1.18.0` / `numpy 2.4.6` in-tree with `statsmodels 0.14.6`,
   `scikit-learn 1.8.0`, `pandas 3.0.2` in the out-of-tree `pyodide/pyodide-recipes` repo.
   Measured asset sizes over the CDN (`curl`, 2026-08-28):

   | asset | size |
   |---|---|
   | `pyodide.asm.wasm` | 8.2 MB |
   | `numpy` wheel | 3.0 MB |
   | `scipy` wheel | **12.6 MB** |
   | `statsmodels` wheel | 8.1 MB |
   | **total to run `UnobservedComponents` in-browser** | **≈ 32 MB** |

   And the default loading path fetches all of it from `cdn.jsdelivr.net`, which
   `tools/check-no-egress.mjs` would reject outright (`ALLOWED_HOSTS` is
   `www.w3.org`, `react.dev`, `reactjs.org`, `developer.mozilla.org`) and which would break
   the offline PWA guarantee. Self-hosting means precaching 32 MB in the service worker. For
   comparison, the entire replacement in TypeScript is described in §3.11 and is a few
   hundred lines. **REJECT for the shipped app.** It stays on the list only as a possible
   "advanced analysis" desktop path, and even then the egress guard would need an explicit,
   documented exception for same-origin self-hosted wheels.
10. **`kalmanjs` is LGPL-3.0.** For a bundled, minified, tree-shaken browser artefact, LGPL's
    relinking requirement is not cleanly satisfiable. Given that `kalman-filter` (MIT) exists
    and that a scalar local-linear-trend filter is ~80 lines, this is a straightforward
    REJECT — but it is exactly the sort of thing that gets pulled in without anyone reading
    the licence field, which is why it is named here.

**Conclusion of the JS audit, stated plainly:** the JavaScript numerical ecosystem will give
Axis descriptive statistics, distribution functions, matrix algebra, and *point estimates* of
regression lines. It will not give Axis a single confidence interval, a single reliability
index, a state-space filter it should trust, or a changepoint detector it should install.
**Every inferential component this product needs must be written in TypeScript, in-repo,
under test.** That is not a failure of the ecosystem so much as a recognition that the
inference layer here is small, high-value, and exactly the sort of thing a measurement
product should own rather than rent.

---

### 3.11 What to build in-repo (the concrete recommendation)

A single module, `src/domain/inference.ts`, ~400 lines, dependency-light. Dependencies:
`simple-statistics` (already-solved descriptives, MAD), `@stdlib/stats-base-dists-t-quantile`
(t quantile). Optional: `ml-regression-theil-sen` for the robustness cross-check.

Contents, in dependency order:

1. `weightedOLS(points, weights)` → `{slope, intercept, seSlope, df, ciLow, ciHigh, tStat,
   pValue}`. Weights from `Scan.confidence`. `SE(β̂) = s/√Sxx`, `s² = RSS/(n−2)`,
   `CI = β̂ ± t_{n−2,0.975}·SE`.
2. `lag1Autocorrelation(residuals)` and a variance-inflation correction on `SE(β̂)`.
   Non-optional per §3.2.3.
3. `withinSubjectSD(sessions)` → `s_w` from the repeatability probe, with its χ² CI.
4. `mdc95(s_w) = 2.7718 · s_w`, `repeatabilityCoefficient = mdc95`.
5. `localLinearTrend(points, {sigmaObs})` → filtered/smoothed level and slope with
   variances; `sigmaObs` **fixed** from (3) rather than estimated, per §3.5. Missing days
   handled by prediction-only steps.
6. `peltL2(values, penalty)` → changepoints, penalty = `k·σ²·log n`.
7. `hampelOutliers(points, window, nSigmas)` using MAD (`robustZ = 0.6745(x−med)/MAD`).
8. `splitConformalBand(residuals, alpha)` → calibrated half-width, plus an
   `empiricalCoverage()` diagnostic.
9. `verdict(series, metric)` → a discriminated union the readout templates switch on:
   `{kind: 'insufficient', capturesNeeded}` | `{kind: 'no-change-detectable', mdc}` |
   `{kind: 'trend', slope, ci, unitsPerWeek}` | `{kind: 'changepoint', at, before, after}`
   | `{kind: 'unstable', reason}`.

`readoutFor()` in `src/domain/readout.ts` should then be rewritten to consume `verdict()`
and to have **no template that can fire without a CI that excludes zero**. That inverts the
current failure mode: today the templates are constrained but the numbers are not; after
this, the numbers are constrained and the templates follow.

A companion `src/domain/inference.power.ts` exposing `daysToDetect(sigma, ratePerMonth,
cadenceDays)` lets the UI say the genuinely useful thing: *"at your current capture rate and
measurement noise, a 1 cm/month change becomes visible around day 38."* That sentence is
more valuable to a user than any number the app currently prints, and it is honest from day
one, before any data exists.

---

## 4. Compositions

- **BEST MONOLITHIC** — `statsmodels` 0.15.0. One BSD-3 package covers OLS with full
  inference, `UnobservedComponents` local level / local linear trend, ANOVA (hence ICC),
  autocorrelation diagnostics, and seasonal decomposition. If Axis had a server, this would
  be the whole answer. It cannot ship in a 32 MB-averse browser PWA.
- **BEST COMPOSED** — `simple-statistics` (ISC) + `@stdlib/stats-*` (Apache-2.0) +
  `ml-regression-theil-sen` (MIT) + `d3-regression` (BSD-3) for the display LOESS, with
  **weighted-OLS-with-CI, local-linear-trend Kalman, PELT and split conformal written
  in-repo**. Roughly 400 lines of TypeScript and four permissive dependencies. This is the
  recommendation.
- **BEST COMMERCIAL MVP** — *slot is genuinely meaningless here.* There is no commercial
  statistics SDK worth buying for this problem; the methods are public and the
  implementations are small. Naming a vendor would be padding. The only "commercial" cost
  worth incurring on this surface is a copy of ISO 5725-2:2025 and BS ISO 21748 so the
  repeatability language in the product can cite a standard rather than a blog post.
- **BEST OPEN SELF-HOSTED** — `statsmodels` + `scipy` + `ruptures` + `MAPIE` +
  `pymannkendall`, all BSD/MIT, as the **offline validation harness** that establishes `s_w`,
  validates the in-repo TypeScript against a reference implementation golden-file, and
  produces the power curves. This is not shipped; it is how we know the shipped code is
  right. Treat the harness's agreement with the TypeScript port as a CI artefact.
- **BEST MOBILE** — identical to BEST COMPOSED. Everything here is `O(n)` to `O(n log n)` on
  series of a few hundred points; it runs in under a millisecond on any phone. There is no
  mobile-specific constraint on this surface other than bundle size, which is exactly the
  argument against Pyodide.

---

## 5. Longitudinal verdict

**Would this detect a small within-person change over weeks?** Yes — but only under a
specific and non-negotiable set of conditions, and the honest answer has a number attached.

With a controlled protocol (`σ ≈ 0.8 cm` on waist) and daily capture, a 1 cm/month change
becomes statistically detectable at **~38 days**, and a 0.5 cm/month change at **~60 days**.
With an uncontrolled protocol (`σ ≈ 1.9 cm`, i.e. any time of day, any meal state, any
breath phase), the same 1 cm/month takes **~68 days** — and worse, the errors become
autocorrelated (a bloated week is a bloated week), which pushes it further still. With
weekly capture and a loose protocol, it is **~126 days**, by which point the user has
stopped using the app.

**What is the dominant error term?** Ranked, with sources:

1. **Postural / respiratory state.** 32 ± 5 mm of waist girth from diaphragmatic contraction
   alone [paper, PMC7922384]. This is 6× the best published scanner TEM. It is the largest
   single term and it is invisible to every algorithm.
2. **Metric scale.** Circumference is homogeneous of degree 1 in the pixel→cm scale factor,
   so scale error passes through 1:1: 1% = 0.85 cm on an 85 cm waist. **Whether this is a
   stable bias or a drifting one is the single most consequential architectural decision in
   the entire product.** Persist the scale; do not re-estimate it silently.
3. **Time of day / meal state.** ~1.6 cm of added SD when the capture window is 16 hours
   wide [inference, anchored on the postprandial and circadian literature]. Cheap to fix.
4. **Menstrual cycle**, for roughly half of users: 0.45 kg of mass and 0.25 cm of limb
   circumference on a ~monthly period [paper, Kanellakis 2023]. This is the same order as
   the *entire monthly effect* of a hypertrophy goal, and it is periodic, so a naive trend
   fit over a non-integer number of cycles will produce a spurious slope whose sign depends
   on when the user started. This is the sneakiest failure mode on the list.
5. **Segmentation / contour**, the thing engineers instinctively optimise: ~0.5 cm TEM for
   good 3D scanners [paper, PMC9864001], and no better than that for us. Fourth or fifth on
   the list.
6. Residual within-day biology, ~0.5 cm even fasted and in the morning [inference].

**Is the bias stable or drifting?** It depends entirely on choices we have not yet made, and
this is the correct framing for the whole engineering programme:

- **Stable (fine):** a fixed anatomical-landmark offset (we measure 2 cm below the true
  ISAK waist site every time); a fixed ellipse-model error; a fixed once-estimated scale
  factor. All of these cancel in every difference and every slope. `estimate(t) = truth(t) +
  2 cm` is a perfectly good product.
- **Drifting (fatal):** per-capture scale re-estimation; segmentation whose threshold depends
  on lighting; a landmark whose location depends on the pose the user happened to strike;
  any model whose initialisation depends on the previous frame; wardrobe changes; a
  time-of-day window that drifts as the user's habits change. Each of these makes
  `ε(t)` a function of nuisance variables, and each one converts a usable instrument into a
  random number generator with a plausible-looking chart.

**The one-line verdict:** the statistics are not the bottleneck and never will be — the
methods in §3.1–§3.8 are mature, free, and small. The bottleneck is protocol control and
scale stability, and the correct role of the statistics layer is to *measure* how bad those
are (`s_w`, `MDC95`, changepoints at device switches) and to *refuse to speak* when they are
too bad. A measurement product's most important feature is the ability to say "I cannot tell
yet", and Axis currently does not have it.

---

## 6. Kill list

- `pingouin` (0.6.1) — **licence**. GPL-3.0. The only good Python ICC implementation, and
  unusable anywhere near shipped code. Compute ICC from a `statsmodels` ANOVA instead.
- `kalmanjs` (1.1.0) — **licence**. LGPL-3.0; relinking obligation is not cleanly satisfiable
  in a bundled, minified browser artefact.
- `pyodide` (314.0.6 / v0.28.x) — **friction / dependency hell**. ~32 MB of WASM + wheels to
  run one Kalman filter, plus a default CDN load path that violates the repo's own
  build-time no-egress proof and the offline PWA guarantee.
- `filterpy` — **abandoned**. Last real commit 2022-08-22. `statsmodels` supersedes it.
- `salesforce/Merlion` — **abandoned**. Repository archived; last release v2.0.2 (2023-02).
- `regression` (npm, 2.0.1) — **abandoned**. Last publish 2017-12-10, yet still 209 k weekly
  downloads, which is a warning about the ecosystem rather than a recommendation.
- `loess` (npm, 1.3.5) — **abandoned**. Last publish 2017-12-19. `d3-regression` covers it.
- `fastloess` / `fastloess-wasm` (1.1.0) — **unreproducible / too new**. Published
  2026-08-25, three days before this pass, 164 weekly downloads, no provenance established.
- `conformal-js` (0.1.0) — **unreproducible**. 1 weekly download, v0.1.0, unknown publisher.
  Conformal prediction is ~40 lines; do not take a supply-chain risk for it.
- `bayesian-changepoint` (1.0.1) — **unreproducible / supply-chain smell**. The npm
  description is copy-pasted from Material-UI's Grid component while the repository field
  points elsewhere. Metadata that does not describe its own code is disqualifying for a repo
  that runs `npm audit --audit-level=high` and ships a build-time egress proof.
- `changepoint-edivisive` (0.1.2), `karaul` (0.1.0) — **too new**. Two weeks old, 29 and 5
  weekly downloads respectively.
- `facebook/prophet` (1.4.0) — **worse than the alternative**. Designed for multi-year
  business series with strong yearly/weekly seasonality and holiday effects; it is heavily
  over-parameterised for n=40 daily body measurements with no seasonality, and it does not
  expose the local-level/local-slope decomposition we actually want. MIT and healthy, but the
  wrong tool.
- Naive Bland–Altman on Axis's own repeated measures — **methodologically wrong**. Ignores
  within-subject correlation; produces limits of agreement that are simply incorrect for a
  one-subject repeated-measures design. Reserve it for cross-user validation against a tape.
- ICC as a headline product metric — **no metric scale for our use case**. It is a ratio to
  between-subject variance, which is zero for a single user. An instrument with ICC 0.999 has
  a 0.7 cm duplicate-measurement difference in the published literature.
- `deltaVsPrevious()` as user-facing evidence — **temporal instability**. At any plausible σ,
  a single day-over-day difference is entirely noise. Keep it as a debug value; never render
  it as a claim.
- A commercial statistics SDK, any — **price / no advantage**. Every method here is public
  domain methodology with permissive reference implementations.

---

## 7. Open gaps

1. **`s_w` for every Axis metric is unknown.** No number in this dossier's σ column is
   measured on our own pipeline. The repeatability probe (§3.1.6) has to be built and run
   before any of the power calculations become predictions rather than illustrations. This
   is the highest-priority open item on the whole surface and it is entirely within our
   control.
2. **`REPEATABILITY: no published data found`** for every face metric Axis defines —
   `lesionCount`, `rednessIndex`, `pihCoverage`, `textureUniformity`, `inflammationIndex`.
   Searching the dermatology imaging literature surfaced repeatability work on *device*
   erythema measurement, but nothing on repeatability of automated lesion counting from
   consumer selfies under uncontrolled lighting. The σ values used for face metrics in §3.2.2
   are `[inference]` placeholders and should be treated as fiction until measured.
3. **The postprandial waist magnitude is `UNVERIFIED`.** The one study found (PMC3175842,
   n=63) reports a statistically significant increase but its full text is not open access
   and the abstract omits the magnitude. The 1.6 cm figure used in the variance budget is
   `[inference]` bracketed by the 3.2 cm postural number. Getting the real number would
   directly set the width of the capture window, which is a shipping decision.
4. **Autocorrelation structure is unmeasured.** §3.2.2 brackets ρ ∈ {0, 0.3, 0.6} and the
   answer changes by 60% across that range. Nobody has measured the lag-1 autocorrelation of
   daily body-measurement residuals in a free-living adult. This may be genuinely novel data
   that Axis is uniquely positioned to collect.
5. **No published MCID exists for any Axis metric.** We know what we can detect; we have no
   evidence about what a user cares about. Worth a small qualitative study before deciding
   what the app celebrates.
6. **Cross-metric error correlation is unmodelled.** `calfWaistIndex` and
   `shoulderWaistIndex` share the `waist` measurement and, crucially, share the scale factor.
   Their errors are strongly positively correlated with the component metrics', and the
   ratio metrics partially *cancel* scale error (both numerator and denominator scale with
   `s`, so a pure scale error cancels exactly in the ratio). **That is a real and unexploited
   advantage of the ratio metrics** — they are immune to the single largest error term. It
   should be stated in the product, and the covariance structure should be modelled jointly
   rather than treating each metric as an independent series.
7. **Multiple comparisons.** Axis tracks 12 metrics. Testing all of them at α=0.05 gives a
   ~46% chance of at least one false "trend detected" per user per evaluation. No correction
   is currently applied anywhere. A false-discovery-rate control (Benjamini–Hochberg) across
   the metrics evaluated in one readout is the minimum, and it interacts with the
   goal-conditioned nature of the product: the metric the user *asked about* should get the
   uncorrected test, and everything else volunteered by the app should be FDR-controlled.
8. **Nobody has read ISO 5725-2:2025 or BS ISO 21748.** The `r = 2.8·s_r` relation used here
   is derived from the algebra, not read from the standard. If the product is ever going to
   use standards language in its copy or its marketing, buy the documents.
9. **Prior transfer across users is untouched.** A hierarchical model would let a new user's
   `s_w` borrow strength from the population — but the product's on-device, no-egress
   posture means there is no population to borrow from. This is a genuine and permanent cost
   of the privacy commitment, and it should be stated as such rather than discovered later:
   **every Axis user pays a cold-start penalty of roughly one quarter of noisy captures that
   a cloud product would not pay.** The only mitigations are shipping literature-derived
   priors in the bundle (which is what §3.3 is for) and making the repeatability probe as
   frictionless as possible.

---

## 8. Sources

All accessed **2026-08-28** unless stated. Fetch method noted where it mattered.

**Measurement-error methodology**

- Koo TK, Li MY. "A Guideline of Selecting and Reporting Intraclass Correlation Coefficients
  for Reliability Research." *J Chiropr Med* 2016;15(2):155–163. DOI 10.1016/j.jcm.2016.02.012,
  PMID 27330520. Abstract retrieved verbatim via
  `https://api.semanticscholar.org/graph/v1/paper/DOI:10.1016/j.jcm.2016.02.012`
  (the PMC HTML at `https://pmc.ncbi.nlm.nih.gov/articles/PMC4913118/` and the Europe PMC
  `fullTextXML` endpoint both refused automated access; **full text UNREAD**, thresholds and
  the 10-forms statement are from the abstract).
- Barbieri D, et al. (eds). "Digital Anthropometry: A Systematic Review on Precision,
  Reliability and Accuracy of Most Popular Existing Technologies." *Nutrients*
  2023;15(2):302. DOI 10.3390/nu15020302, PMC9864001. Full text retrieved via
  `https://www.ebi.ac.uk/europepmc/webservices/rest/PMC9864001/fullTextXML`. Source of the
  TEM/%TEM/PE/CV/SEM/R formula set, the ISAK tolerance quote, the per-device %CV and TEM
  figures, and the ICC 0.975–0.999 vs 0.7 cm duplicate-difference contrast.
- Myles PS, Cui J. "Using the Bland–Altman method to measure agreement with repeated
  measures." *Br J Anaesth* 2007;99(3):309–311. DOI 10.1093/bja/aem214.
  `https://academic.oup.com/bja/article/99/3/309/355972` — abstract-level access only.
- Vaz S, et al. "The Case for Using the Repeatability Coefficient When Calculating
  Test–Retest Reliability." *PLOS ONE* 2013. DOI 10.1371/journal.pone.0073990.
  `https://journals.plos.org/plosone/article?id=10.1371%2Fjournal.pone.0073990` —
  source of RC = 2.77 × within-subject SD.
- ISO 5725-2:2025, "Accuracy (trueness and precision) of measurement methods and results —
  Part 2". `https://www.iso.org/standard/90054.html` — **HTTP 403 to automated fetch; not
  read.** Cited for the existence and naming of `s_r` and the repeatability limit `r` only.
- MedCalc Bland–Altman manual, `https://www.medcalc.org/en/manual/bland-altman-plot.php` —
  **secondary source**, used only to corroborate the LoA = bias ± 1.96·SD_diff convention.
- SRALab "Statistical Terms & Use", `https://www.sralab.org/statistical-terms-use` —
  **secondary source**, MDC95 = 1.96·√2·SEM.

**Repeatability of comparable instruments**

- Tinsley GM, Rodriguez C, Florez CM, et al. "Smartphone three-dimensional imaging for body
  composition assessment using non-rigid avatar reconstruction." *Front Med* 2024;11:1485450.
  DOI 10.3389/fmed.2024.1485450, PMC11491362.
  `https://www.frontiersin.org/journals/medicine/articles/10.3389/fmed.2024.1485450/full`.
  Protocol: iPhone 13 Pro Max / 14 Pro on a tripod, 360° in-place rotation in A-pose, ~150
  serial frames. Body-fat TEM 0.50–0.66%, ICC 0.996–0.997; vs DXA r=0.90, MAE 3.4–3.5%,
  RMSE 4.5%. Self-cited prior work: "TEM across common body circumferences averaged 0.5 cm
  or 0.9%". Note this is the authors' own prior result, so treat as `[paper]` with a
  self-citation caveat rather than `[independent]`.
- Tinsley GM, et al. "Improved precision of 3-dimensional optical imaging…" ScienceDirect
  `S2667268523000323` — **HTTP 403, not read**. Its precision numbers reach this dossier only
  through the two sources above.
- Wells JCK et al. (2015), Conkle J et al. (2018), Ng BK et al. (2016), Kennedy S et al.,
  Bourgeois B et al., Pepper M et al. (2010, 2011), Busic/Simenko (2020) — all cited *via*
  the PMC9864001 systematic review's evidence tables, not read individually. Treat every
  number attributed to them here as second-hand within a systematic review.

**Biological nuisance signals**

- Reilly T, Tyrrell A, Troup JD. "Circadian variation in human stature." *Chronobiol Int*
  1984;1(2):121–126. DOI 10.3109/07420528409059129, PMID 6600017. Abstract via Europe PMC
  REST `resultType=core`.
- Tyrrell AR, Reilly T, Troup JD. "Circadian variation in stature and the effects of spinal
  loading." *Spine* 1985;10(2):161–164. DOI 10.1097/00007632-198503000-00011, PMID 4002039.
  Abstract via Europe PMC.
- Voss LD, Bailey BJ. "Diurnal variation in height and the reliability of height measurements
  using stretched and unstretched techniques…" *Ann Hum Biol* 2001;28(3):320–333.
  DOI 10.1080/03014460151056419, PMID 11293727. Abstract via Europe PMC. Source of the
  0.19 cm / 0.23 cm residual SDs over 365 daily measurements.
- "Day-to-day variability in euvolemic body mass." *Renal Failure* 2023;45(2):2273421.
  DOI 10.1080/0886022X.2023.2273421, PMC10653631. Abstract via Europe PMC (the tandfonline
  full text returned HTTP 403). 9 521 days, n=1, SD 0.53% at 1 day / 0.69% at 7 days.
- Kanellakis S, et al. "Changes in body weight and body composition during the menstrual
  cycle." *Am J Hum Biol* 2023;35(9):e23951. DOI 10.1002/ajhb.23951.
  `https://onlinelibrary.wiley.com/doi/full/10.1002/ajhb.23951`. n=42, BIA twice weekly.
- Barba E, et al. "Abdominothoracic Postural Tone Influences the Sensations Induced by Meal
  Ingestion." *Nutrients* 2021;13(2):658. DOI 10.3390/nu13020658, PMC7922384. Abstract via
  Europe PMC. n=16; 32 ± 5 mm girth increase, 21 ± 3 mm diaphragm descent.
- Rahnama L, et al. "The effect of food consumption on the thickness of abdominal muscles…"
  *Eur Spine J* 2011;20(8):1312–1317. DOI 10.1007/s00586-011-1708-7, PMC3175842. Abstract via
  Europe PMC; full text not open access, **magnitude UNVERIFIED**.

**Trend, changepoint and uncertainty methods**

- Adams RP, MacKay DJC. "Bayesian Online Changepoint Detection." arXiv:0710.3742, 2007-10-19.
  `https://arxiv.org/abs/0710.3742`.
- Xu C, Xie Y. "Conformal prediction for time series." arXiv:2010.09107, submitted
  2020-10-18, revised 2023-02-16. `https://arxiv.org/abs/2010.09107`.
- statsmodels `UnobservedComponents` API docs,
  `https://www.statsmodels.org/stable/generated/statsmodels.tsa.statespace.structural.UnobservedComponents.html`.
- statsmodels "State space modeling: Local Linear Trends" notebook,
  `https://www.statsmodels.org/dev/examples/notebooks/generated/statespace_local_linear_trend.html`.
- `ruptures` PELT user guide,
  `https://github.com/deepcharles/ruptures/blob/master/docs/user-guide/detection/pelt.md`.
- `pyMannKendall` README, `https://github.com/mmhs013/pyMannKendall/blob/master/README.md`.

**Repository and package metadata** (all via the authenticated GitHub REST API and the npm
registry / downloads API, 2026-08-28)

- `deepcharles/ruptures` — BSD-2-Clause (LICENSE read via contents API), v1.1.10
  (2025-09-10), pushed 2026-07-06, 2 077 ★, 35 open issues, not archived.
- `statsmodels/statsmodels` — BSD-3-Clause, v0.15.0 (2026-08-27), 11 595 ★, 2 807 open.
- `scipy/scipy` — BSD-3-Clause, v1.18.1 (2026-08-21), 14 962 ★, 1 839 open.
- `pymc-devs/pymc` — Apache-2.0 (LICENSE read; GitHub's detector reports `NOASSERTION`),
  v6.3.1 (2026-08-16), 9 728 ★.
- `raphaelvallat/pingouin` — **GPL-3.0** (LICENSE read), v0.6.1 (2026-03-28), 1 928 ★.
- `rlabbe/filterpy` — MIT, **last commit 3b51149e dated 2022-08-22** (commits API), 3 862 ★.
- `scikit-learn-contrib/MAPIE` — BSD-3-Clause, v1.5.0 (2026-08-05), 1 584 ★, 24 open.
- `mmhs013/pyMannKendall` — MIT, v1.4.3 (2023-01-14), pushed 2025-03-22, 289 ★.
- `hildensia/bayesian_changepoint_detection` — MIT, v0.4 (2022-04-05), pushed 2025-11-06,
  775 ★.
- `SheffieldML/GPy` — BSD-3-Clause, v1.14.2 (2026-08-07), 2 161 ★, 252 open.
- `cornellius-gp/gpytorch` — MIT, v1.15.2 (2026-02-28), 3 906 ★, 412 open.
- `salesforce/Merlion` — BSD-3-Clause, **archived**, last release v2.0.2 (2023-02-15).
- `facebook/prophet` — MIT, v1.4.0 (2026-08-01), 20 375 ★.
- `simple-statistics/simple-statistics` — ISC, npm 7.10.2 (2026-08-19), 1 360 268 weekly
  downloads. API surface verified at `https://simple-statistics.github.io/docs/`.
- `HarryStevens/d3-regression` — BSD-3-Clause, npm 2.2.0 (2026-07-07), 714 956 weekly.
  API verified from
  `https://raw.githubusercontent.com/HarryStevens/d3-regression/master/README.md`.
- `jstat/jstat` — MIT (repo), npm 1.9.6 (2022-11-21), repo pushed 2026-02-28, 978 117 weekly.
  `jStat.studentt.inv` verified in `src/distribution.js` (line 615) via the contents API.
- `stdlib-js/stdlib` — Apache-2.0, `@stdlib/stats` 0.4.1 (2026-06-05);
  `@stdlib/stats-base-dists-t-quantile`, `@stdlib/stats-ttest`, `@stdlib/stats-anova1` all
  0.2.3 (2026-02-08).
- `mljs/regression-theil-sen` — MIT, npm `ml-regression-theil-sen` 3.0.0 (2024-05-17),
  41 241 weekly.
- `wouterbulten/kalmanjs` — **LGPL-3.0** per the npm registry `license` field, 1.1.0
  (2019-01-20), 6 618 weekly.
- `piercus/kalman-filter` — MIT, 2.3.0 (2023-05-25), 3 297 weekly.
- `pyodide/pyodide` — MPL-2.0, npm `pyodide` 314.0.6 (2026-08-25), GitHub release 314.0.6
  (2026-08-25). In-tree recipes: `numpy` 2.4.6, `scipy` 1.18.0. Out-of-tree
  `pyodide/pyodide-recipes`: `statsmodels` 0.14.6, `scikit-learn` 1.8.0, `pandas` 3.0.2.
  v0.28.3 lockfile at `https://cdn.jsdelivr.net/pyodide/v0.28.3/full/pyodide-lock.json`
  lists 343 packages. Asset sizes measured by download over the same CDN.
- npm registry metadata and weekly download counts for `conformal-js`,
  `bayesian-changepoint`, `changepoint-edivisive`, `karaul`, `fastloess`, `loess`,
  `regression`, `arquero`, `danfojs`, `mathjs`, `ml-matrix` — all via
  `https://registry.npmjs.org/<pkg>` and `https://api.npmjs.org/downloads/point/last-week/<pkg>`.

**Computed by this pass** (`[inference]` throughout; scripts archived in the session
scratchpad as `power.py` and `power2.py`)

- All days-to-detect tables, the MDC/RC tables, the k-capture averaging table, the χ²
  CI-on-`s_w` table, the Kalman steady-state gain table, the marginal-value-of-one-more-
  observation table, the variance budget, and the evaluation of the existing
  `slopePerWeek`/`readoutFor` windows in §3.2.4.

**Repo files read** (no changes made)

- `/Users/fireheartjerry/Code/axis-fitness/package.json`
- `/Users/fireheartjerry/Code/axis-fitness/tools/check-no-egress.mjs`
- `/Users/fireheartjerry/Code/axis-fitness/src/domain/series.ts`
- `/Users/fireheartjerry/Code/axis-fitness/src/domain/readout.ts`
- `/Users/fireheartjerry/Code/axis-fitness/src/domain/progress.ts`
- `/Users/fireheartjerry/Code/axis-fitness/src/domain/types.ts`
