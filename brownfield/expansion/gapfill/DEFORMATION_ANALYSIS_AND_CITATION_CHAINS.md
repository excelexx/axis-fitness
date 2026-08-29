# Geodetic Deformation Analysis, Spatially-Variable Detection Limits, Global Registration, Correspondence-Free Surface Comparison, and the Citation Chains

**Written:** 2026-08-28
**Gap closed:** `geodesy` — named LOW-saturation in `expansion/MISSING_CATEGORIES_AND_SATURATION.md` §4
(row *registration / longitudinal correspondence*, "where the accuracy budget lives").
**Scope:** the six unread veins named by the audit. Nothing already established in the corpus is re-derived.
**All URLs accessed 2026-08-28** unless stated.

---

## 0. The five sentences that matter

1. **Geodesy has a century-old, fully worked answer to our hardest open question, and it is not the
   algorithm we expected.** The answer is not "register better". It is: *"has it moved" is an
   ill-posed question until you name the reference frame*, formalised as the **datum defect**, and the
   correct response is either to make your test statistic **invariant to the frame choice** or to declare
   the frame as part of the measurand. Our four-ISAK-waist-sites problem (23–55% swing in apparent
   obesity prevalence, already in the corpus) is *literally* a datum defect. Geodesy calls the fix an
   **S-transformation**; we would call it "freeze the S-basis in the measurand spec and report only
   S-invariant quantities."

2. **The single highest-value transferable formalism is the minimal detectable deformation (MDD),
   because it is computable at design time, before a single photo is taken.**
   `|∇₀| = σ·√(λ₀ / (c*·Q_r̂·c))` [paper, Velsink 2015 eq. 46]. This is our LSC/RCV — but derivable
   from the *capture geometry alone*, with no pilot study. It is the numerical backbone the compiler's
   refusal path has been missing, and it directly answers "at your capture rate and phone, what is the
   smallest change we could ever see?"

3. **Velsink proves that the design we were drifting toward — test each site independently, flag the
   ones that moved — is provably not the most powerful test whenever more than one site moved**
   [paper, Velsink 2015 §5.1]. The correct object is a **hypothesis over subsets**: "these points moved
   together, in this way". That reframes the readout from *n* independent p-values into a model-selection
   problem over candidate change patterns — which is a better product, not just better statistics.

4. **A spatially-variable level of detection is not optional; using a single survey-wide LoD is
   documented to produce the wrong answer on real data.** In the one head-to-head comparison found,
   a survey-wide LoD95% of 78 mm retained systematic *false* change on steep slopes, native M3C2 with a
   conservative uniform registration term suppressed *real* change that field observation confirmed, and
   only the per-point precision variant (M3C2-PM) produced a physically plausible map
   [paper, James et al. 2017]. Both failure directions in one dataset.

5. **The citation-graph traversal that was blocked by rate limiting has now run, and the result is a
   clean negative: neither Reuter 2012 nor Freeborough & Fox 1997 has transferred out of neuroimaging
   in ~14 and ~29 years respectively.** Every one of the top-20 citing topics for both seeds is a brain
   or spinal-cord topic (§5). The unbiased-template idea and the boundary-shift-integral idea have never
   been applied to skin, face, body surface, or any photogrammetric target. That is simultaneously the
   corpus's biggest confirmed white space and its biggest unquantified risk.

---

## 1. Geodetic deformation analysis

### 1.0 Why this field and not another

Geodetic deformation analysis exists for exactly one purpose: **decide whether a monitored physical
object has genuinely moved, given repeated noisy surveys of it, when the measuring frame is itself
uncertain.** Restated in our vocabulary: decide whether a target has genuinely changed, given repeated
noisy captures, when the anatomical frame is itself uncertain. The correspondence is not analogical;
it is structural. Dam, bridge, tunnel and crustal monitoring have run this loop since the 1960s.

The canonical three-step procedure, as stated in a 2018 review of dam monitoring
[paper, Scaioni et al., *Sensors* 18(11):3682, PMC6263878]:

> (1) free-net adjustment and outlier rejection at each epoch; (2) a global congruency test to detect
> the presence of significant changes; (3) localization procedures.

Our current pipeline has **none of the three**. It has step 0 (measure) and jumps to a trend line.

### 1.1 The datum defect — "did it move" is undefined without a frame

A geodetic network measured by angles and distances determines the *shape* of the point field but not
its position, orientation, or (sometimes) scale. The normal matrix is rank-deficient by
`ρ` = the **datum defect** (ρ = 1 for a levelling/1D net, 3 for 2D, 6 or 7 for 3D)
[paper, Velsink 2015; Nowel & Kamiński 2014 abstract]. Any solution is one member of an infinite family
related by a similarity transform. Choosing one is choosing an **S-basis** (a datum). Two epochs adjusted
in *different* S-bases cannot be differenced at all; the coordinate differences are meaningless.

**Direct mapping to our problem.** The corpus already establishes that measurement-site localisation
dominates error, and that the four standard waist sites shift apparent obesity prevalence 23–55%. In
geodetic language: *the four ISAK waist sites are four different S-bases for the same measurand.* A waist
circumference is not a number; it is a number *plus a datum*. Consequences that follow immediately and are
not currently in the corpus:

- **A measurand spec must name its S-basis.** "Waist circumference" is under-specified; "waist
  circumference in the S-basis defined by {iliac crest landmark, lowest rib landmark, umbilicus}" is
  specified. This is a concrete addition to the frozen versioned measurand specifications
  (saturation audit item #18).
- **Comparing two captures requires an S-transformation to a common basis first,** and if any
  basis-defining landmark is itself suspect, the basis must be changed and everything recomputed.
- **The per-user template the corpus recommends (Reuter architecture) *is a datum*.** Nobody has said
  this. It follows that the template's defining structures must themselves be tested for stability, and
  that template drift is not a nuisance — it is a datum change that invalidates every prior delta unless
  an S-transformation is applied retroactively.

**S-transformation.** The classical fix (Baarda; van Mierlo 1978; Koch 1985, all cited in Velsink 2015
§3.3) transforms coordinates and their cofactor matrix from one S-basis to another. Velsink's point is
that you can avoid it entirely: if the cofactor matrix `Q_d` of the epoch differences is singular, replace
it by the **regularised**

```
Q_d′ = Q_d + E₂ · Q_t · E₂*                                    (Velsink 2015, eq. 14)
```

where `E₂` spans the datum nullspace (the similarity-transform directions) and `Q_t` is *any* positive
definite matrix, e.g. the identity. Velsink: *"the regularisation of Q_d can therefore be interpreted as
moving the datum outside the point field under consideration and it is unnecessary to perform datum
transformations."* He proves the resulting test is unchanged (his Lemma 3). **This is a five-line code
change that makes the whole analysis datum-free.** [paper, Velsink 2015 §3.3, Lemma 3]

### 1.2 The global congruency test — classical form

Two epochs, adjusted independently, give coordinate vectors `x̂₁, x̂₂` with cofactor matrices `Q₁, Q₂`.

```
d    = x̂₂ − x̂₁
Q_d  = Q₁ + Q₂                                                 (both in the SAME S-basis)
T    = (dᵀ · Q_d⁺ · d) / (h · σ̂₀²)        ~  F(h, f)   under H₀: E{d} = 0
h    = rank(Q_d)
σ̂₀²  = (f₁σ̂₁² + f₂σ̂₂²)/(f₁+f₂)            (pooled variance factor)
```

`Q_d⁺` is the pseudo-inverse, used precisely because `Q_d` is rank-deficient by the datum defect. Reject
H₀ → *something* in the network moved. This is the Pelzer/Caspary form.
[paper, standard form; described in Lim & Setan 2014 (FIG), Scaioni et al. 2018, Zaminpardaz/Nowel
literature. **UNVERIFIED against the primary texts** — Pelzer 1971 and Caspary, *Concepts of Network and
Deformation Analysis*, UNSW Monograph 11, 1988, were not retrievable online in this pass.]

A **variance-ratio pre-test** gates the whole thing: `σ̂ⱼ²/σ̂ᵢ² ~ F(dfⱼ, dfᵢ, α)`, and *"any further
analysis should be stopped at this stage if test is rejected"* [paper, Lim & Setan 2014, FIG]. In our
terms: **if the two captures do not have compatible noise levels, refuse to compare them.** That is a
refusal criterion the compiler does not currently have, and it is one F-test.

### 1.3 The modern replacement — Velsink's subset-hypothesis test

Velsink (2015, *J Geodesy* 89:1071–1087, open access) rebuilds the whole procedure so that it is
S-system invariant by construction and tests *subsets*, not points.

Setup: connect the two epochs' coordinate sets by least squares under H₀ (no deformation). Then for an
alternative hypothesis described by a matrix `C` of rank `q` (q = number of deformation parameters):

```
r̂     = Q_d⁻¹ · ê_d                                            (19)  reciprocal errors
Q_r̂   = Q_d⁻¹ · Q_êd · Q_d⁻¹                                    (20)
Q_êd  = Q_d − E₂ (E₂* Q_d⁻¹ E₂)⁻¹ E₂*                           (21)
V_q   = r̂* · C · (C* Q_r̂ C)⁻¹ · C* · r̂                          (18)      ~ χ²_q
reject H₀ if   F_{q,∞} = V_q / (q σ²)  >  F_critical             (22)
```

Velsink proves `r̂`, `Q_r̂`, hence `V_q` and test (22), are **invariant under change of S-system**
(Lemmas 1–2) and **invariant under regularisation of `Q_d`** (Lemma 3). He notes (22) is *"the uniformly
most powerful invariant test"* for that alternative [paper, Velsink 2015, citing Teunissen 2006b].

Two structural consequences for us:

- **Reference points are not privileged.** *"The reference points are seen as just one subset, not to be
  treated differently from the other subsets"* [paper, Velsink 2015 §8]. This kills the instinct to
  hard-code "the sternum doesn't move" and instead makes stationarity an inference. It maps exactly onto
  our PER/REC/MIG/DIS stationarity typing: the stationarity class becomes a *prior on which subset
  hypotheses are admissible*, not a hard assumption.
- **Model selection over change patterns.** *"one can simply try several different C-matrices and perform
  test (22). The C-matrix that delivers the largest value for the test statistic indicates the best
  alternative hypothesis"* [paper, Velsink 2015 §5.2]. Because different `C` have different dimension `q`,
  the sizes `α` must be adjusted so all tests share one reference noncentrality — the **B-method**
  (§1.5). This is the machinery for a readout like *"the best-supported explanation of your last eight
  captures is a uniform torso reduction, not a waist-only reduction"*, with a likelihood ratio behind it.

### 1.4 Localisation — and why per-site testing is provably wrong

The classical localisation step is **data snooping**: compute a `w`-statistic per coordinate, flag the
largest if it exceeds the critical value (3.29 for α = 0.1%), remove, re-adjust, repeat.

Velsink reproduces Baarda's own warning and then states the defect plainly:

> *"The alternative hypothesis that checks coordinate i tests if that coordinate is deformed and all other
> coordinates are not. This alternative hypothesis cannot be true simultaneously with the alternative
> hypothesis that coordinate j ≠ i is deformed and all other coordinates are not."*
> *"This strategy does not provide the uniformly most powerful invariant test … if the deformation
> concerns more than one coordinate."* [paper, Velsink 2015 §5.1]

He also names an intermediate, **point data snooping** (test all 2 or 3 coordinates of one point jointly),
and shows it has the same defect one level up. **Our body targets are the multi-point case, always.** A
change in body composition moves waist, hip and thigh together; a facial change moves a region. Testing
sites independently is exactly the failure mode Velsink names.

### 1.5 Minimal detectable deformation — the number the product has been missing

This is the highest-value item in this entire document.

```
σ² λ₀ = ∇₀* · C* · Q_r̂ · C · ∇₀                                 (44)
```

`∇₀` is the **minimal detectable deformation (MDD)**: the deformation that, if present, will be detected
by test (22) with probability `γ₀`. `λ₀ = λ(γ, α, q)` is the **reference noncentrality parameter**.

For a one-dimensional test (q = 1) it is a scalar:

```
|∇₀| = σ · √( λ₀ / (c* · Q_r̂ · c) )                             (46)
```

For q > 1 it is a hyperellipsoid; along the k-th eigenvector `d_k` of `C* Q_r̂ C` with eigenvalue `λ_k`:

```
∇₀ₖ = σ · √(λ₀ / λₖ) · dₖ ,   k = 1 … q                          (47)
```

**Worked constant, quoted exactly:** *"If a 1-dimensional test is performed (q = 1) and the size is chosen
as α = 0.1 % and the power as γ = 80 %, a value of λ₀ = 17.075 results."* [paper, Velsink 2015 §4.3]

The **B-method of testing** (Baarda 1968b p.34) fixes `λ₀` and `γ₀` across all test dimensions by varying
`α` with `q`, so that a 1-D test and a 12-D test have the same power against their respective MDDs. Without
it, comparing hypotheses of different dimension is meaningless.

**Why this is a product feature, not a statistic.** Velsink: *"MDDs can be computed before the first epoch
is measured, i.e. in the design stage of the deformation network."* Translated:

> Given the capture geometry, the segmentation/landmark noise model, and the proposed cadence, we can
> print the smallest change this protocol could ever detect at 80% power — **before the user takes a
> single photo**, with no pilot study, no G-theory D-study, and no historical data.

This is a *design-stage* complement to the empirical LSC/RCV framework the corpus already has (saturation
item #2), and it is available immediately, whereas the empirical route needs the repeatability data
nobody has. It converts the compiler's refusal from a heuristic into a computation:
*"you are asking to detect a 3 mm change; the MDD of this protocol is 11 mm; refuse, or propose a protocol
change that lowers the MDD."*

**Caveat, kept rather than dropped.** MDD is only as good as `σ` and `Q_r̂`. In geodesy those come from a
well-characterised instrument. Ours would come from a segmentation/landmark noise model that does not yet
exist and would itself have to be measured. The MDD machinery is therefore **not** a way to escape the
"nobody publishes repeatability" problem — it is a way to turn one measured noise model into predictions
for arbitrary protocols. That is still a large multiplier, but it is not free.

### 1.6 Robust datum definition and automatic stable-subset identification

This is the direct ancestor of our "cancel the nuisance against an in-frame reference" convergence
(saturation item #5), and it comes with hard-won warnings.

**The error taxonomy** [paper, Mrówczyńska/Prószyński & Kwaśniak taxonomy as reproduced in
Gil et al., *Sensors* 21(5):1739, 2021, PMC7961335]:

- **Type I**: the identified reference base includes only *part* of the actually stable points.
- **Type II**: the base includes *displaced* points erroneously identified as stable.
- **Combined**: both.

> *"Qualifying the displaced points to the reference system (a type II error) lead to determining a false
> displacement of the object."* [paper, PMC7961335]

For us: a Type II error means anchoring the anatomical frame on a landmark that is itself moving (e.g. an
"stable" bony landmark that is actually shifting because of soft-tissue change), which **manufactures**
change elsewhere. This is the geodetic name for a failure mode the corpus has worried about but not named.

**The global congruency test is not sufficient for this.** From the same paper:

> *"It can be easily shown that the Global Congruency Test does not perform well in such case. In the best
> case it finds one of the groups of stable reference points."* — the "such case" being **multiple
> mutually-stable groups that are unstable relative to each other.** [paper, PMC7961335]

That case is our normal case: a face has a rigid skull subset and a soft-tissue subset that can each be
internally consistent while moving relative to each other.

**Combinatorial methods and their cost.** Neitzel's and Lehmann & Lösler's approaches test every subgroup.
Exact counts given [paper, PMC7961335]:

| Reference points | Subsets to test (min. 2 stable) |
|---|---|
| 14 | 16,365 |
| 20 | 1,048,551 |
| 30 | 1,073,741,786 |

Exponential. The alternative proposed in that paper is to search the **transformation-parameter space**
directly (simulated annealing + Hooke–Jeeves, hybrid with random restarts to find *all* minima), with cost
*proportional to* the number of points rather than exponential, explicitly analogised to a Hough transform
over transformation space. Robust alternatives from the same family: **IWST** (Iteratively Weighted
Similarity Transformation), which iteratively reweights toward the datum that minimises distortion of the
displacement vector, followed by a final S-transformation onto the surviving stable set
[paper, Lim & Setan 2014, FIG; Chen/Chrzanowski/Secord 1990].

**A statistical-independence hazard that the corpus already flagged, now with a name.** Selecting the
stable subset from the same data used to test for change is **circular analysis** (saturation item #12).
Geodesy handles this by declaring the datum, by using the B-method to keep the size/power contract honest
across the iteration, and by reporting the reference base as part of the result. We should do all three.
This does not eliminate the double-dipping; it makes it declared and bounded.

### 1.7 What each geodetic construct buys us, and what it costs

| Construct | What it buys | Implementation cost | Verdict |
|---|---|---|---|
| **Variance-ratio pre-test** between captures | A principled refusal when two captures have incompatible noise; blocks garbage comparisons at the door | ~20 lines given per-capture residual variance | **Adopt now** |
| **Datum/S-basis declaration in the measurand spec** | Makes the ISAK-site ambiguity explicit rather than silent; makes measurands comparable across versions | Schema field + docs; days | **Adopt now**, feeds item #18 |
| **Regularised `Q_d′ = Q_d + E₂Q_tE₂*`** | Datum-free testing without ever implementing S-transformations | ~5 lines once `E₂` (similarity nullspace) is known | **Adopt** |
| **Global congruency test** (classical or Velsink's overall model test) | One gate: "did *anything* change?" before any per-site claim; controls multiplicity for free | Needs a real cofactor matrix `Q` per capture — the hard part | **Adopt after `Q` exists** |
| **Minimal detectable deformation (eqs. 44/46/47) + B-method** | Design-stage smallest-detectable-change, per protocol, with no pilot data; converts compiler refusal into arithmetic | Days of code; **weeks to build the noise model that feeds it** | **Highest value item here** |
| **Subset-hypothesis testing (`C`-matrix search)** | Correct multi-site test; and a genuinely better readout ("what pattern of change best explains your history") | Weeks; needs a curated library of anatomically plausible `C` matrices | **Adopt as the readout architecture** |
| **Stable-subset identification (IWST / combinatorial / optimisation)** | Automatic in-frame reference; the anatomical frame stops being hand-coded | Weeks; exponential naïvely, linear-ish via transformation-space search | **Assess** — high value, real cost |
| **Type I/II reference-base error taxonomy** | Names and makes testable the "our anchor is itself drifting" failure | ~0 to state; real to detect | **Adopt as an invariant** |

---

## 2. M3C2, M3C2-PM, M3C2-EP, and the spatially-variable level of detection

The corpus already names M3C2 (saturation item #4). It does not contain the formulation. Here it is.

### 2.1 M3C2 (Lague, Brodu & Leroux 2013) — exact

Source: preprint PDF `https://arxiv.org/pdf/1302.1183` (= *ISPRS J. Photogramm. Remote Sens.* 82:10–26,
doi 10.1016/j.isprsjprs.2013.04.009), full text extracted and read.

**Two user parameters.** `D` = **normal scale**; `d` = **projection scale**. Computation runs on
sub-sampled **core points**, not on every point.

**Step 1 — normals.** For core point *i*, fit a plane to all neighbours within radius `D/2`. The standard
deviation of neighbour distances to that plane is the **detrended roughness** `σᵢ(D)`. Orientation is
resolved toward user-supplied viewpoints.

**Optimal normal scale.** Chosen empirically by PCA over a scale range, taking the `D` at which the third
component is smallest (surface most planar), with ≥10 points enforced. Reported consequence:
*"a potential error on distance measurement that is smaller than 2 % of the measured distance, 97 % of the
time"*, and the design rule that **`D` should be at least 20–25× larger than the roughness `σ(D)`**
[paper, Lague et al. 2013 §3.2, §5.1].

**Step 2 — distance.** A cylinder of radius `d/2` along the normal through *i* intersects both clouds,
giving subsets of size `n₁, n₂`. Project onto the axis → two distance distributions. Their means give
`i₁, i₂`; the distance is `L_M3C2(i) = |i₁ − i₂|`. Their standard deviations give `σ₁(d), σ₂(d)` **measured
along the normal direction**. With outliers (vegetation — for us, hair, clothing, shadow), swap mean→median
and σ→interquartile range.

**Level of detection — the equation.**

```
LoD₉₅%(d) = ± ( 1.96 · √( σ₁(d)²/n₁ + σ₂(d)²/n₂ )  +  reg )          (Lague eq. 1)
```

- `reg` = the registration error between epochs, **assumed isotropic and spatially uniform**, and added
  *linearly* (deliberately conservative: treated as a potential systematic bias, not a variance).
- For `n₁` or `n₂` < 30 the 1.96 should formally become a t-quantile with Welch–Satterthwaite dof:

```
DF = (σ₁²/n₁ + σ₂²/n₂)² / [ σ₁⁴/(n₁²(n₁−1)) + σ₂⁴/(n₂²(n₂−1)) ]      (Lague eq. 1′)
```

  but they report eq. 1 is adequate for `n₁, n₂ > 4`, and **below 4 points no confidence interval is
  computed at all** (the distance still is). [paper, Lague et al. 2013 §3.3]

**Two numbers worth carrying.**
- Averaging is the whole trick: a flat surface at 50 m with a Leica ScanStation 2 gave `σ₁ = 1.41 mm`
  independent of `d`; with ~100 points per cylinder, `LoD₉₅% = ±0.33 mm` at `reg = 0`
  [paper, Lague et al. 2013 §3.3]. **The detection limit is far below the per-point noise, purely from
  averaging over a patch.** This is the single most important design lesson for us: *measure a patch, not
  a point.*
- Real registration error measured on bolted targets: **2.34 mm mean**, and the paper reports achievable
  **LoD down to 6 mm at 95%** in the field [paper, Lague et al. 2013 abstract, §5]. Note how completely
  `reg` dominates once it is non-zero: 0.33 mm of statistical uncertainty plus 2.34 mm of registration
  error gives 2.7 mm. **~87% of the detection limit is registration.** This is the quantitative version of
  the corpus's "registration is worth ~20×".

### 2.2 M3C2-PM (James, Robson & Smith 2017) — precision maps

Source: `https://eprints.lancs.ac.uk/id/eprint/84655/1/James_et_al_2017_DEM_uncertainty_v11.pdf`
(= *Earth Surf. Process. Landforms* 42:1769–1788, doi 10.1002/esp.4125), accepted manuscript, read in full.

**The DoD ancestor.** For two DEMs with vertical error SDs `σ_Z1, σ_Z2`:

```
LoD = t · (σ_Z1² + σ_Z2²)^½ ,   t = 1.96 for 95%                     (James eq. 1)
```

**The problem M3C2-PM solves.** M3C2 derives per-point precision from *local roughness*, which is correct
for TLS but wrong for photogrammetric clouds, because (a) dense-matching smoothing mutes real roughness, and
(b) *"error in adjacent point positions will be highly correlated due to the bundle adjustment process"*.
Roughness therefore under-reports the true uncertainty of a photogrammetric point.

**The fix.** Replace roughness-derived σ with **per-point 3-D precision estimates** from a *precision map*,
obtained by a Monte Carlo over the bundle adjustment (they implemented this over Agisoft PhotoScan Pro
v1.2.3 by perturbing an internally error-free simulated image network). Then:

```
LoD₉₅%(d) = ± ( 1.96 · √( σ_N1² + σ_N2² )  +  reg )                  (James eq. 2)
```

where `σ_N1, σ_N2` are the precision components **resolved onto the local surface normal** from the 3-D
(X, Y, Z) precision values, retaining Lague's conservative linear `reg` term. Crucially:
*"reg would be zero if both surveys were defined from the same datum."*

**The head-to-head result — keep all four outcomes.** On a badlands site with near-simultaneous SfM and TLS
surveys (so true change ≈ 0), and then on a real annual change [paper, James et al. 2017 §Results]:

| Method | Outcome |
|---|---|
| Plain DoD | Systematic *false* change on east/NE-facing steep gully walls (horizontal registration error masquerading as vertical change) |
| Survey-wide LoD₉₅% = 78 mm | *"retained these systematic significant differences, due to horizontal error remaining neglected"* — **false positives survive** |
| Native M3C2 | *"nearly all the differences … fall within the large uncertainty dominated by the rather conservative reg term"*; on the real epoch pair it found *"only a very few areas"* of change, *"out of step with field observations"* — **false negatives** |
| **M3C2-PM** | *"delivered the most plausible distribution of topographic change of the methods tested"* |

Supporting numbers: inner-constraints bundle gave mean vertical point precision **23 mm** (10th/90th
percentile 8/50 mm); mean tie-point precision ~1 mm in the best region; measured annual change
**−18.2 mm/yr** vs −1.44 mm/yr the previous year, corroborated by the rainfall record.

**Why this matters more to us than to them.** Our nuisance is *exactly* the horizontal-error-on-a-sloped-
surface failure: a small pose or standoff change moves the silhouette laterally, and a lateral shift on a
curved torso reads as a radial change. A uniform LoD cannot distinguish that from real change; a
normal-resolved, spatially-variable LoD can.

### 2.3 M3C2-EP (Winiwarter, Anders & Höfle 2021) — full error propagation

*ISPRS J. Photogramm. Remote Sens.* 178:240–258, doi 10.1016/j.isprsjprs.2021.06.011. Gold OA (CC-BY per
Semantic Scholar), but **the publisher full text was unreachable in this pass** (ScienceDirect returned 403
to every route tried, including via Unpaywall's own OA link). What is verified:

- It extends M3C2 by propagating **instrument uncertainties (range, horizontal angle, vertical angle) and
  alignment/registration uncertainty** through to each point, instead of assuming a scalar uniform `reg`
  [independent, Heidelberg 3DGeo project page,
  `https://www.geog.uni-heidelberg.de/en/node/1620/3dgeo/m3c2-ep-error-propagation-for-topographic-3d-change-detection`].
- Motivation, from the abstract: *"The original M3C2 test assumes planar surfaces and a uniform
  registration error. For natural surfaces, the planarity assumption does not necessarily apply, in which
  cases the value of minimal detectable change (Level of Detection) is overestimated."*
- Implementation inputs, from the reference implementation docs
  [`https://py4dgeo.readthedocs.io/en/stable/m3c2ep.html`]: a **12×12 alignment covariance matrix `Cxx`**,
  an affine transform `T` (3×4) applied as `y = R(x − p₀) + t + p₀`, and a reduction point `p₀`. Outputs
  include `lodetection`, `spread1/2`, `num_samples1/2`, and a per-epoch 3-D covariance.
- **The exact LoD equation of M3C2-EP is UNVERIFIED.** I could not obtain it from a primary source and will
  not paraphrase one. Anyone implementing must read the paper.

**Software.** `py4dgeo` — **MIT licence**, C++ core with Python bindings, **latest release 1.2.0, uploaded
2026-06-24** [independent, PyPI JSON API + GitHub, both accessed 2026-08-28]. Implements M3C2, M3C2-EP,
4D-OBC, correspondence-driven plane-based M3C2, ICP, and registration with **automatic stable-area
determination** — that last item being the geodetic stable-subset idea already shipped for point clouds.
Requires 64-bit Python ≥ 3.10 and a C++17 compiler. **No browser/WASM build.** Code licence MIT; there are
no model weights, so the weights-licence field is N/A — a rare clean row.

### 2.4 The DoD lineage and probabilistic thresholding

M3C2's confidence interval is explicitly *"inspired by recent development in the DoD technique (e.g.
Brasington et al. 2000; Lane et al. 2003; Wheaton et al. 2009; Schürch et al. 2011)"* and the C2M approach
(Gosliga et al. 2006) [paper, Lague et al. 2013 §3.3]. Wheaton et al. 2010 (*ESPL*, doi 10.1002/esp.1886)
is the canonical "spatially variable, probabilistic thresholding with a Bayesian spatial-coherence filter"
reference. **It is not open access** (Unpaywall: `is_oa: false`, checked 2026-08-28) and was read only
through its citation in James et al. 2017, which credits it for spatially variable LoD via sub-grid
roughness. Treated here as **second-hand**; do not quote numbers from it.

### 2.5 The unifying statement

All three are instances of one template, and it is the same template as §1:

```
change is significant  ⟺  |estimated change|  >  z_{1−α/2} · √( propagated variance )  +  systematic term
```

with the entire engineering effort going into (a) making the variance **spatially variable and honest**,
and (b) driving the **systematic registration term to zero rather than inflating the threshold to cover
it**. Lague inflates (conservative, causes false negatives). James drives it to zero by putting both
surveys in one datum (better). Geodesy drives it to zero by making the statistic datum-invariant (best).

---

## 3. Global registration before local refinement

The audit's observation is correct: **no proposal in the corpus has a global registration stage.** Every
proposed path (ICP-family refinement, elastix, template-based flow, NICP) is a *local* method requiring an
initialisation basin. Here is the assessment.

### 3.1 The candidates, with numbers

**TEASER / TEASER++** (Yang, Shi & Carlone, *IEEE T-RO* 36(2):314–333, 2020; arXiv 2001.07715, read in
full). Certifiably-robust correspondence-based registration: truncated-least-squares cost, decoupled into
scale (adaptive voting) / rotation (SDP relaxation or graduated non-convexity) / translation, with
**maximum-clique inlier selection** on translation-and-rotation-invariant measurements doing most of the
outlier pruning.

Measured breakdown points on the Bunny benchmark [paper, Yang et al. §XI]:

| Method | Breaks at | Notes |
|---|---|---|
| FGR | **70% outliers** | *"FGR can only resist 70% outliers"*; lowest breakdown point of all tested |
| RANSAC-1K | 90% outliers | |
| RANSAC-1min (60 s budget) | 98% outliers | *"typically requires more than 10⁵ iterations"* |
| GORE | 99% outliers | order of magnitude slower than TEASER++ |
| **TEASER / TEASER++** | **99% outliers** | TEASER++ *"consistently runs in less than 30 ms"*; <10 ms known-scale |

On 3DMatch (real RGB-D scans, Table II):

| Method | Kitchen | Home 1 | Home 2 | Hotel 1 | Hotel 2 | Hotel 3 | Study | MIT Lab | Avg runtime (s) |
|---|---|---|---|---|---|---|---|---|---|
| RANSAC-1K | 91.3 | 89.1 | 74.5 | 94.2 | 84.6 | 90.7 | 86.3 | 81.8 | 0.008 |
| RANSAC-10K | 97.2 | 92.3 | 79.3 | 96.5 | 86.5 | 94.4 | 90.4 | 85.7 | 0.074 |
| **TEASER++** | 98.6 | 92.9 | 86.5 | 97.8 | 89.4 | 94.4 | 91.1 | 83.1 | 0.059 |
| TEASER++ (certified) | 99.4 | 94.1 | 88.7 | 98.2 | 91.9 | 94.4 | 94.3 | 88.6 | **238.1** |

**Read that table honestly.** TEASER++ beats RANSAC-10K by roughly 1–7 points at similar runtime — real but
not transformative on *real* data. The **certification** step costs 238 seconds average and buys 1–5 more
points. And the authors' own conclusion from the certification analysis is the interesting one:
*"These results highlight the need for better keypoint detectors, since even state-of-the-art
deep-learning-based methods struggle to produce acceptable outlier rates in real problems."*
The bottleneck is correspondence quality, not the solver.

**Licence and build.** TEASER++ is **MIT** [independent, GitHub `MIT-SPARK/TEASER-plusplus`]. No model
weights. C++ with Python and MATLAB bindings. Dependencies Eigen3, Boost, PMC (parallel max clique).
**No WebAssembly or browser build exists** [independent, repo inspection]. Eigen is header-only so a WASM
port is plausible; Boost and PMC are the friction. **UNVERIFIED whether a WASM build is practical** — nobody
has done it publicly.

**Fast Global Registration** (Zhou, Park & Koltun, ECCV 2016). Graduated non-convexity on a Geman–McClure
cost over FPFH correspondences, no inner ICP loop. TEASER's own assessment:
*"Despite its efficiency, FGR offers no optimality guarantees. Indeed, FGR tends to fail when the outlier
ratio is high"* — 70% breakdown, above. Available in **Open3D (MIT, v0.19.0, uploaded 2025-01-08**
[independent, PyPI]). Not OA (Unpaywall `is_oa: false`), read via TEASER's description — **secondary**.

### 3.2 Do we actually need a global stage? — verdict

**Partly, and less than the audit's phrasing implies.** The honest analysis:

- **Global registration solves the wrong problem for our primary case.** All of the above assume the object
  is *rigid* and that the difficulty is *pose/outliers*. Our object is non-rigid and the difficulty is that
  it is **textureless**. FPFH/keypoint descriptors on a bare skin surface have almost nothing to key on —
  which is precisely the regime where TEASER's own authors say the bottleneck is the keypoint detector.
  Feeding a global solver garbage correspondences on a smooth torso will not produce a good pose; it will
  produce a confidently certified wrong one (their Fig. 10/11 shows exactly this: certified-but-wrong
  solutions clustering at 90° and 180°, the scene's symmetries — and a torso is far *more* symmetric than a
  hotel room).
- **Where a global stage genuinely earns its place: the pose-recovery gate.** The corpus already documents
  that naive matching collapses to 0.44 accuracy the moment pose changes, and that pose-guided recapture is
  the cheap partial fix. A coarse global alignment on *sparse, semantically-grounded* correspondences —
  MediaPipe landmarks, not geometric keypoints — is a legitimate and cheap global stage: 20–60
  correspondences, high outlier tolerance needed (landmark detectors do produce gross errors), rigid or
  similarity transform only. TEASER++ is over-engineered for 60 correspondences; a Kabsch/Umeyama solve
  wrapped in RANSAC or a small max-clique filter is sufficient and is ~100 lines.
- **The one place TEASER++ is genuinely the right tool:** if we ever add a LiDAR/depth path and need to
  align two partial scans of the same limb with no landmarks. That is not the near-term product.

**Recommendation.** Add a global stage, but make it **landmark-based and cheap**, not
descriptor-based-and-certifiable. Budget: ~100–200 lines, no new dependency, runs in the browser. Record
TEASER++ as **ASSESS, deferred**, with the note that its MIT licence and absence of model weights make it a
clean future option if the depth path ever materialises — and that its browser story is a hard blocker
today.

---

## 4. Varifolds, currents, LDDMM and Deformetrica — correspondence-free surface comparison

Source read in full: Charon & Trouvé, *The varifold representation of non-oriented shapes for diffeomorphic
registration*, arXiv 1304.6108 (= *SIAM J. Imaging Sci.* 6(4):2547–2580, 2013).

### 4.1 Why this family is the right shape of idea for skin

Skin is textureless. Point-to-point correspondence between two captures of the same forearm is not just
hard, it is often **not defined** — for DIS-class targets (hair density, pore field) matching individual
features is a category error the corpus has already identified. Varifolds and currents sidestep this
completely: they compare two surfaces as *measures*, with **no correspondence at all**.

### 4.2 The formalism

A *d*-dimensional shape is represented as a measure on `E × G_d(E)` — position paired with **unoriented**
tangent plane. Discretely, a mesh becomes a finite sum of Dirac varifolds `Σᵢ cᵢ · δ_(pᵢ, Vᵢ)`.

For a **triangulated surface** in `E = ℝ³` with vertices `{x_k}` and triangles `(f¹ᵢ, f²ᵢ, f³ᵢ)`
[paper, Charon & Trouvé eq. 6]:

```
pᵢ = (x_{f¹ᵢ} + x_{f²ᵢ} + x_{f³ᵢ}) / 3          (triangle barycentre)
Vᵢ = the unoriented tangent plane spanned by the triangle's edge vectors
cᵢ = area of triangle i
```

The whole construction is invariant to the ordering of the face's vertices — *"which is consistent with the
idea of non-orientation"*. **This is the difference from currents**, and it is not cosmetic: with oriented
currents, opposite-facing sheets in the same neighbourhood **cancel** under the kernel metric — the paper
works through the annihilation explicitly. For thin, folded, self-approaching structures (skin folds,
the crease under a breast, an abdominal fold, an eyelid) a current-based metric can report *zero* distance
for a real difference. Varifolds cannot.

**The metric.** Build a reproducing kernel on `E × G_d(E)` as a product of a spatial kernel `k` and a
Grassmannian kernel. Two standard choices for the latter [paper, eqs. 10–13]:

```
Cauchy–Binet:   k_CB(V,W) = ⟨p_V, p_W⟩^k = ( Σᵢ cos²θᵢ )^k
Gaussian:       k_G(V,W)  = exp( −|p_V − p_W|² / σ² ) = Πᵢ exp( −(4/σ²) sin²θᵢ )
```

where `p_V` is the orthogonal projector onto `V`, `θᵢ` are the principal angles between subspaces. For
**hypersurfaces in ℝ³** the tangent plane is determined by the unit normal, and Cauchy–Binet with `k = 1`
reduces to `⟨nᵥ, n_w⟩²` — squared, hence sign-blind, hence non-oriented.

The squared distance between two triangulated surfaces `S` (cells `i`) and `T` (cells `j`) is then the
expansion of `‖μ_S − μ_T‖²` in the RKHS:

```
‖μ_S − μ_T‖²  =  Σᵢ Σᵢ′ cᵢcᵢ′ k(pᵢ,pᵢ′) k_G(Vᵢ,Vᵢ′)
               − 2 Σᵢ Σⱼ cᵢcⱼ k(pᵢ,pⱼ) k_G(Vᵢ,Vⱼ)
               + Σⱼ Σⱼ′ cⱼcⱼ′ k(pⱼ,pⱼ′) k_G(Vⱼ,Vⱼ′)
```

**This is the entire data-attachment term, and it is about 30 lines of code.** Cost is `O(n·m)` kernel
evaluations — quadratic, but embarrassingly parallel and exactly what KeOps / a GPU reduction / a WebGPU
compute shader is for. It is differentiable in the vertex positions, so it can drive any deformation model.

### 4.3 The critical separation: the metric is cheap, LDDMM is not

- **The varifold *distance*** needs no correspondence, no optimisation, no licence, no weights, and is
  implementable from the equations above in an afternoon. It gives a **single scalar dissimilarity between
  two captures of the same region that is invariant to remeshing, mesh holes, spikes, inconsistent
  orientation, and differing vertex counts.** That is a *directly shippable* longitudinal statistic for
  DIS-class and irregular targets where no measurand is well-defined.
- **LDDMM** — flowing one surface onto the other through a geodesic in a diffeomorphism group, with the
  varifold norm as the data term — is the heavy machinery. It buys a full deformation field and a
  Riemannian shape space, at a cost of iterative optimisation over a velocity field, typically GPU, and
  seconds-to-minutes per pair.

### 4.4 Deformetrica — a licence landmine, and a metadata contradiction worth keeping

**Contradiction, both sides recorded:**

- The **GitLab project page displays an MIT badge**, and the GitLab API returns `license: None`
  [independent, `https://gitlab.com/icm-institute/aramislab/deformetrica` and its `/api/v4` record].
- The **actual `LICENSE.txt` in the repository** says the opposite. Verbatim from the raw file:

> *"Deformetrica is distributed under the terms of the INRIA Non-Commercial License Agreement given below.
> This is a non-free license that grants you the right to use Deformetrica for educational, research or
> evaluation purposes only, but prohibits commercial uses."*
> *"Deformetrica is Copyright 2013-2018 Institut National de Recherche en Informatique et en Automatique
> (INRIA) and the University of Utah."*
> [`https://gitlab.com/icm-institute/aramislab/deformetrica/-/raw/master/LICENSE.txt`]

**The LICENSE file governs. Deformetrica is non-commercial. It is disqualified for this product.** This is
the sixth independent instance of the corpus's permissive-badge/restrictive-licence pattern, and the first
where the *badge itself* is wrong rather than the weights.

Additional staleness signal, contradictory in its own way: PyPI `deformetrica` latest is **4.3.0, uploaded
2020-08-25**, with `license: "INRIA license"` in the metadata; but the GitLab project's `last_activity_at`
is **2026-06-04** [independent, PyPI JSON API + GitLab API, both 2026-08-28]. So: recent repository
activity, six-year-old release. Treat as **unmaintained for distribution purposes**.

**Consequence.** Do **not** adopt Deformetrica. Do **implement the varifold data-attachment term directly**
from Charon & Trouvé's published equations — mathematics is not copyrightable, the paper is on arXiv, and
the discrete formulas above are complete. If an LDDMM solver is later needed, evaluate KeOps (MIT) plus a
hand-rolled geodesic shooting loop rather than any INRIA-licensed distribution.

### 4.5 Verdict

| Item | Verdict |
|---|---|
| Varifold **distance** as a scalar longitudinal statistic for textureless / DIS-class targets | **ADOPT** — ~30 lines, no dependency, no licence risk, correspondence-free |
| Varifold over **currents** | **ADOPT** — currents cancel on folded skin; non-orientation is a correctness requirement here, not a preference |
| **LDDMM / diffeomorphic flow** as the registration engine | **DEFER** — heavy, GPU, and the corpus's Reuter-style template already covers the need at lower cost |
| **Deformetrica** | **KILL** — INRIA Non-Commercial licence, prohibits commercial use; stale releases |

---

## 5. Citation-graph traversal — what the last decade did with Reuter 2012 and Freeborough & Fox 1997

Method: OpenAlex REST API (`api.openalex.org`) for forward citations and topic grouping; Europe PMC REST
(`ebi.ac.uk/europepmc/webservices/rest`) for corroboration. Semantic Scholar returned HTTP 429 again; the
OpenAlex daily budget was exhausted mid-pass, so the deep per-field drill-down is partial and marked below.
All queries run 2026-08-28.

**Seeds resolved.**

| Seed | OpenAlex ID | Year | Citations (2026-08-28) |
|---|---|---|---|
| Reuter, Schmansky, Rosas & Fischl, *Within-subject template estimation for unbiased longitudinal image analysis* | `W2139886607` | 2012 | **2,498** |
| Freeborough & Fox, *The boundary shift integral…* | `W2171051269` | 1997 | **391** |

### 5.1 The result: no transfer out of neuroimaging. At all.

**Reuter 2012 — top 25 citing topics, complete list, in rank order:**
Functional Brain Connectivity (391), Dementia & Cognitive Impairment (295), Advanced Neuroimaging (177),
Multiple Sclerosis (101), Advanced MRI (51), Alzheimer's (49), Schizophrenia (47), Parkinson's (45),
Traumatic Brain Injury (42), Genetic Neurodegenerative (39), Medical Image Segmentation (34),
CSF & hydrocephalus (33), Memory & Neural Mechanisms (32), TMS (31), Autism (27), Bilingualism (27), ALS
(27), Neural dynamics (26), Epilepsy (24), Bipolar (22), ECT (22), EEG/BCI (20), Music perception (20),
Mindfulness (16), Visual perception (15).

**Every single one is brain.** Not one topic outside neuro appears in the top 25.

**Freeborough & Fox 1997 — top 20 citing topics, complete:**
Dementia (102), Advanced Neuroimaging (48), Medical Image Segmentation (35), Multiple Sclerosis (30),
Alzheimer's (28), Functional Connectivity (21), Advanced MRI (21), Genetic Neurodegenerative (19),
Parkinson's (10), ALS (6), Neurological Disease (6), Bilingualism (4), TBI (3), Medical Imaging (3),
Radiomics (3), Brain Tumour (3), **Cell Image Analysis (3)**, Genetic Epidemiology (2), Cerebrovascular (2),
Neurological disorders (2).

The single non-brain entry in either list is **"Cell Image Analysis Techniques", n = 3**.

**Corroboration.** Europe PMC, `TITLE_ABS:"boundary shift integral" AND NOT TITLE_ABS:brain` → **16 hits,
all of them brain or spinal cord** (spinal cord atrophy in MS, caudate atrophy in Huntington's, hippocampal
atrophy in APOE ε4 homozygotes, etc.). The negation only removed papers that don't say "brain" in the title
or abstract; it removed no papers that aren't about the CNS.

**Keyword probes into Reuter's citing set** (OpenAlex full-text search, before budget exhaustion — these
counts are fuzzy full-text matches, not topic classifications, so treat them as **upper bounds**):
`skin` 77, `body composition` 120, `muscle` 142, `dental` 26, `bone density` 28, `plant` 26,
`point cloud` 39, `laser scanning` 20, `retina` 25, `liver` 51, `photogrammetry` **2**, `geomorphology` **0**,
`dermatology` **1**. The corresponding drill-down into titles was blocked by the OpenAlex daily budget
(`Rate limit exceeded / Insufficient budget`), so **the composition of those 77 "skin" hits is UNVERIFIED**.
Given the topic distribution above, the overwhelmingly likely explanation is incidental word use
("skin-stripping", "skull-stripping", "scalp/skin surface" in MRI preprocessing) rather than genuine
transfer. **Flagged as the one loose thread in this section.**

### 5.2 What the descendants actually built (all inside neuroimaging)

- **Freeborough & Fox → SIENA/SIENAX** (Smith et al. 2002, 2,066 citations) — *"Accurate, Robust, and
  Automated Longitudinal and Cross-Sectional Brain Change Analysis"* — the highest-cited descendant, and the
  direct realisation of "measure the change, don't difference the measurements".
- **→ Jacobian integration** (2006, 67 cites), explicitly benchmarked *against* BSI.
- **→ Consistent multi-time-point BSI** (2011, 71 cites) and **generalised BSI** (2014, 43 cites) — the
  multi-epoch and cross-modality generalisations. **These are the ones to read if we implement a
  boundary-shift-style direct change estimator**, because they solved the "more than two epochs" problem
  that a naive pairwise BSI does not.
- **→ Generalised BSI for spinal cord** (2019, 39 cites) — the *only* anatomical transfer, and it is still
  CNS, still MRI, still on a structure with a crisp intensity boundary.
- **Reuter 2012 → Symmetric diffeomorphic modeling of longitudinal structural MRI** (2013, 317 cites) — the
  ANTs-side realisation of the same unbiased-template discipline.
- **Reuter 2012 → practically the whole of longitudinal FreeSurfer**, plus recent methodological children
  like **SynthSR** (2023, 222 cites).
- **Non-methodological but instructive:** *"Absence of structural brain changes from mindfulness-based
  stress reduction: Two combined RCTs"* (2022, 67 cites) — a null result that was only publishable
  *because* the unbiased-template protocol removed the processing bias that would otherwise have produced
  a spurious positive. This is the strongest single argument in the citation graph for adopting the
  discipline: **its main output is credible negatives.**

### 5.3 What this means for us

1. **The white space is real and confirmed from two independent seeds.** Nobody has taken the
   unbiased-template or boundary-shift ideas to skin, face, body surface, or photogrammetry in 14 and 29
   years. The corpus's plan to do so is genuinely novel.
2. **Novelty is also risk.** The absence is not because nobody thought of it — it is at least partly
   because both ideas depend on properties MRI has and photographs do not: a fixed physical scale, a
   consistent intensity model, a crisp tissue boundary, and a rigid skull to register against. Every one of
   those is absent from a phone photo of a torso. **Treat the transfer as unproven, and budget for it to
   partly fail.**
3. **Read the multi-time-point papers, not the 1997 one.** Our setting is many epochs, not two. The 2011
   and 2014 generalisations are where that was solved.

---

## 6. Other fields that formalised "has this object really changed"

Coverage here is thinner than §§1–5 because the WebSearch budget was exhausted; what follows is what
direct API access could confirm.

- **Dam and bridge monitoring.** Confirmed to use exactly the §1 CDA pipeline (free-net adjustment → global
  congruency test → localisation) [paper, Scaioni et al. 2018, PMC6263878]. Same paper notes the core
  difficulty in our own words: *"'real' displacements and measurement noise are in general very close and
  the stability of reference points may not be guaranteed."*
- **TLS deformation testing with rigorous stochastic models.** Kermarrec et al. (*Sensors* 19(17):3640,
  2019, PMC6749212) test a bridge under load and show that the observation covariance matrix, once
  propagated from polar (range, HA, VA) to Cartesian coordinates, becomes **fully populated**, and that
  *"neglecting them completely — affects strongly the test statistics"*, with the effect **largest for small
  deformations near the range noise floor**. Their test statistic:
  `T_apriori = Δ̂ᵀ Σ_Δ̂Δ̂⁻¹ Δ̂ ~ χ²_u`, with `Σ_Δ̂Δ̂⁻¹ = H Σ_β̂β̂⁻¹ Hᵀ`, and an aposteriori F-variant.
  **Direct implication for us:** a diagonal/independent noise model over silhouette or landmark coordinates
  is not conservative — it can go either way, and it is worst exactly in our regime (small change). Any
  covariance we propagate must be allowed to be non-diagonal.
- **Geomorphology / glaciology.** Covered in §2 — the DoD → spatially-variable-LoD → M3C2 lineage is this
  field's answer, and it is the most mature spatially-variable detection-limit framework in existence.
- **InSAR time series.** Confirmed active (Europe PMC: multi-temporal InSAR monitoring, PS/SBAS, deformation
  rate precision) but **not read in depth in this pass — UNVERIFIED**. The transferable idea, on general
  grounds, is *coherence-as-a-validity-mask*: PS-InSAR selects only pixels whose phase behaves stably over
  the stack and discards the rest, rather than trying to correct them. Our analogue would be selecting only
  surface patches whose appearance is stable across the capture history and measuring only there. Flagged
  as **the most promising unread vein remaining**; it is the same "in-frame stable subset" idea a fourth
  time, but with an explicit per-pixel *admission* criterion, which none of the other fields provide.
- **Structural health monitoring.** Europe PMC returned **zero hits** for
  `"minimum detectable change" AND "structural health monitoring"`, which is a search artefact (SHM
  publishes in mechanical/civil venues Europe PMC does not index) rather than evidence of absence.
  **Not covered. UNVERIFIED.**
- **Precision agriculture, subsidence monitoring.** **Not reached in this pass.**

---

## 7. Recommended registration and change-detection stack

Stated concretely, in dependency order, with what each is answering.

**Layer 0 — schema (prerequisite, gates everything).**
Extend the measurand spec (item #18) with an explicit **S-basis field**: the named landmarks or structures
that define the frame in which this measurand is expressed. Extend the capture record with a **per-capture
variance factor** `σ̂²` and its degrees of freedom. Without these, none of the layers below can be built.

**Layer 1 — admission gate.**
Variance-ratio F-test between the two captures being compared. If rejected, **refuse the comparison**; do
not compare captures with incompatible noise. (§1.2)

**Layer 2 — global alignment.**
Landmark-based similarity transform (Umeyama) over MediaPipe/segmentation landmarks, wrapped in RANSAC or a
small maximum-clique inlier filter for gross-error tolerance. ~100–200 lines, no new dependency, browser-
capable. **Not** TEASER++/FGR — the object is textureless and the descriptors would be the weak link. (§3.2)

**Layer 3 — datum.**
Per-user unbiased template, as the corpus already recommends — **but now understood as a datum**, with two
additions geodesy demands:
(a) work with the **regularised cofactor** `Q_d′ = Q_d + E₂Q_tE₂*` so results are S-invariant (§1.1);
(b) run **stable-subset identification** over the template-defining structures, so the datum is inferred
rather than asserted, and record the resulting reference base *with the result* (§1.6).

**Layer 4 — change estimation (per target).**
- For measurable geometric targets: **M3C2-style patch comparison** — normal from a `D`-neighbourhood,
  mean position over a `d`-cylinder. Measure a **patch, not a point**; the 1.41 mm → 0.33 mm result is the
  whole argument (§2.1).
- For textureless / DIS-class targets with no well-defined measurand: **varifold distance** as a scalar
  dissimilarity, correspondence-free (§4.2).
- In both cases the change is estimated **directly** (already corpus item #4), not by differencing two
  independently-estimated absolute measurements.

**Layer 5 — detection limit.**
```
LoD₉₅%(i) = 1.96 · √( σ₁(i)²/n₁ + σ₂(i)²/n₂ )  +  reg
```
per target, **spatially variable**, with `σ` from local scatter where the noise is local (M3C2 case) and
from a propagated covariance where it is correlated (the M3C2-PM lesson — segmentation error *is*
spatially correlated, so roughness alone will under-report). Drive `reg` toward zero by making Layer 3
datum-invariant rather than by inflating the threshold; Lague's conservative additive `reg` is what caused
M3C2's false negatives in James's comparison (§2.2).

**Layer 6 — hypothesis testing, not per-site p-values.**
Overall model test first (did *anything* change?). If rejected, search a curated library of anatomically
plausible `C` matrices — "waist only", "waist+hip together", "whole torso scale", "left-right asymmetric" —
and report the best-supported pattern via `V_q` (eq. 18/22), with the B-method keeping size and power
comparable across hypotheses of different dimension. (§1.3, §1.4)

**Layer 7 — design-time reporting.**
Compute and surface the **MDD** (eqs. 46/47) for the proposed protocol *before* enrolment. This is the
compiler's refusal criterion and, separately, the most honest onboarding screen the product could have.
(§1.5)

**What this replaces.** It does not replace the corpus's existing recommendation; it completes it. The
Reuter template stays. The elastix/ANTs validation harness stays. What is added is: an admission gate, a
datum discipline with a name and a proof, a spatially-variable detection limit, a correspondence-free
fallback metric for textureless targets, subset hypothesis testing instead of per-site testing, and a
design-time smallest-detectable-change.

---

## 8. Additions to the kill list

- **Deformetrica** — INRIA Non-Commercial licence in `LICENSE.txt` (*"prohibits commercial uses"*),
  contradicting the MIT badge on its own GitLab page. Latest PyPI release 4.3.0 (2020-08-25). Kill.
- **Currents (oriented) as the surface-comparison metric** — cancellation on folded/apposed surfaces means
  it can report zero distance for real change. Use varifolds. Kill.
- **Per-site independent significance testing as the primary readout** — provably not the uniformly most
  powerful test whenever more than one site moved, which is our normal case [Velsink 2015 §5.1]. Kill as
  the *primary* readout; it may survive as a diagnostic.
- **A single survey-wide level of detection** — documented to retain false positives *and* mask true change
  on the same dataset [James et al. 2017]. Kill.
- **Descriptor-based global registration (FPFH + FGR/RANSAC/TEASER) on bare skin** — the input the solver
  needs (distinctive geometric keypoints) does not exist on a smooth torso; TEASER's own authors identify
  keypoint quality as the binding constraint even on textured indoor scenes. Defer, do not build.
- **Treating the baseline capture, or the template, as an unquestioned datum** — geodesy's Type II
  reference-base error. If the frame's defining structures drift, the system manufactures change elsewhere.
  Kill the assumption; test it.

---

## 9. Repeatability statement

**REPEATABILITY: no published data found** for any method in this document as applied to human body or face
surfaces. What exists, and does not substitute:

- Lague et al. report a *registration* error of 2.34 mm mean on bolted targets and field LoD₉₅% down to
  6 mm — on rock, with a Leica ScanStation 2, using fixed physical targets. This is an instrument-and-site
  repeatability figure, not a method repeatability figure, and certainly not a human one [paper].
- James et al. report inner-constraints mean vertical point precision 23 mm (10th/90th 8/50 mm) on a
  badlands site [paper]. Same caveat.
- TEASER's 3DMatch numbers are *success rates* on RGB-D room scans, not repeatability [paper].
- Velsink's MDD is a *predicted* detection limit from a noise model, not a measured test-retest quantity.
  If we adopt it, we must be scrupulous not to present a predicted MDD as if it were a measured LSC.

This is the ninth independent direction in the corpus to arrive at the same absence. It is not a gap in
this document; it is a property of the world.

---

## 10. Sources

All accessed **2026-08-28**.

**Primary, read in full:**
1. Lague D, Brodu N, Leroux J. *Accurate 3D comparison of complex topography with terrestrial laser
   scanner: application to the Rangitikei canyon (N-Z).* ISPRS J. Photogramm. Remote Sens. 82:10–26, 2013.
   doi 10.1016/j.isprsjprs.2013.04.009. Preprint: https://arxiv.org/pdf/1302.1183
2. Velsink H. *On the deformation analysis of point fields.* J. Geodesy 89:1071–1087, 2015.
   doi 10.1007/s00190-015-0835-z (open access).
3. James MR, Robson S, Smith MW. *3-D uncertainty-based topographic change detection with
   structure-from-motion photogrammetry: precision maps for ground control and directly georeferenced
   surveys.* Earth Surf. Process. Landforms 42:1769–1788, 2017. doi 10.1002/esp.4125.
   OA copy: https://eprints.lancs.ac.uk/id/eprint/84655/1/James_et_al_2017_DEM_uncertainty_v11.pdf
4. Yang H, Shi J, Carlone L. *TEASER: Fast and Certifiable Point Cloud Registration.* IEEE T-RO
   36(2):314–333, 2020. https://arxiv.org/pdf/2001.07715
5. Charon N, Trouvé A. *The varifold representation of non-oriented shapes for diffeomorphic registration.*
   SIAM J. Imaging Sci. 6(4):2547–2580, 2013. https://arxiv.org/pdf/1304.6108

**Primary, read via Europe PMC full-text XML:**
6. Gil J, et al. *Application of Optimization Algorithms for Identification of Reference Points in a
   Monitoring Network.* Sensors 21(5):1739, 2021. PMC7961335, doi 10.3390/s21051739
7. Kermarrec G, et al. *How Significant Are Differences Obtained by Neglecting Correlations When Testing
   for Deformation: A Real Case Study Using Bootstrapping…* Sensors 19(17):3640, 2019. PMC6749212,
   doi 10.3390/s19173640
8. Scaioni M, et al. *Geodetic and Remote-Sensing Sensors for Dam Deformation Monitoring.* Sensors
   18(11):3682, 2018. PMC6263878

**Primary, partial:**
9. Lim MC, Setan H. *A Practical Deformation Monitoring Procedure and Software System for CORS Coordinate
   Monitoring.* FIG Congress 2014, TS08E.
   https://www.fig.net/resources/proceedings/fig_proceedings/fig2014/papers/ts08e/TS08E_lim_setan_6838.pdf
10. Winiwarter L, Anders K, Höfle B. *M3C2-EP…* ISPRS J. 178:240–258, 2021.
    doi 10.1016/j.isprsjprs.2021.06.011 — **full text unreachable (403 on all routes); equations
    UNVERIFIED.** Method description from
    https://www.geog.uni-heidelberg.de/en/node/1620/3dgeo/m3c2-ep-error-propagation-for-topographic-3d-change-detection
    and https://py4dgeo.readthedocs.io/en/stable/m3c2ep.html

**Software and licences (each verified against the repository or registry, not the badge):**
11. `py4dgeo` — MIT, v1.2.0 uploaded 2026-06-24. https://github.com/3dgeo-heidelberg/py4dgeo ; PyPI JSON API
12. `TEASER-plusplus` — MIT, C++/Python/MATLAB, Eigen+Boost+PMC, no WASM build.
    https://github.com/MIT-SPARK/TEASER-plusplus
13. `deformetrica` — **INRIA Non-Commercial License**, verified at
    https://gitlab.com/icm-institute/aramislab/deformetrica/-/raw/master/LICENSE.txt ; PyPI 4.3.0
    (2020-08-25); GitLab `last_activity_at` 2026-06-04
14. `open3d` — MIT, v0.19.0 (2025-01-08), PyPI JSON API

**Bibliometrics:**
15. OpenAlex REST API, `api.openalex.org` — forward citations and `group_by=primary_topic.id` for
    `W2139886607` (Reuter 2012) and `W2171051269` (Freeborough & Fox 1997)
16. Europe PMC REST API, `www.ebi.ac.uk/europepmc/webservices/rest` — corroborating searches
17. Unpaywall API, `api.unpaywall.org` — OA status checks

**Not retrievable in this pass (recorded so nobody re-spends the budget):**
- Pelzer H (1971) and Caspary WF, *Concepts of Network and Deformation Analysis*, UNSW Monograph 11 (1988)
  — the primary sources for the classical global congruency test. Not online.
- Wheaton JM et al. (2010), doi 10.1002/esp.1886 — not OA; read second-hand via James et al. 2017.
- Zhou/Park/Koltun, *Fast Global Registration* (ECCV 2016) — not OA; read second-hand via Yang et al. 2020.
- Springer `link.springer.com/content/pdf/…` is bot-blocked; the working route is WebFetch following the
  `idp.springer.com/authorize` → `?error=cookies_not_supported` redirect chain, then extracting the PDF
  the fetch tool saves to disk. ScienceDirect and MDPI are hard-blocked to every route tried.
