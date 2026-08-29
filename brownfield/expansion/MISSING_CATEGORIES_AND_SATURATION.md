# Missing Categories, Convergence, and Saturation

**Written:** 2026-08-28
**Inputs:** 11 research axes + 6 expert personas (`expansion/`), 13 capability dossiers
(`capabilities/`), plus `competitors/`, `licenses/`, `datasets/`, and one fresh
unknown-unknown pass run by this document (§5).
**Purpose:** tell the next engineer where the remaining research risk actually is.

---

## 0. The four sentences that matter

1. **The single most saturated finding in the entire corpus is an absence.** Five
   independent directions — the body/depth/capture/compiler dossiers, the biomechanics
   persona (OpenCap), the personalisation axis (avatar papers), the privacy persona
   (NIST FRVT), and this pass (Canfield VISIA, §5.7) — each independently discovered
   that *nobody in their field publishes test-retest repeatability*. The clinical
   reference instrument the product is benchmarked against does not publish it either.
   This is no longer a gap to research. It is a measurement we have to take ourselves,
   and it is the first thing to build.

2. **The highest-leverage missing category is not an algorithm, it is a schema.** Target
   identity (DICOM's Tracking UID), target stationarity typing (PER/REC/MIG/DIS), and
   capture provenance (device, OS, app, model-weights hash) are all absent from
   `src/domain/types.ts`, and their absence makes the product's own flagship example —
   *"track this exact patch of my left forearm"* — literally unrepresentable, and makes
   three separately-proposed drift-detection designs unimplementable. Days of work,
   gates four capability areas.

3. **This pass found one product-destroying defect nobody had looked for.** The app
   stores a multi-year encrypted history in IndexedDB and never calls
   `navigator.storage.persist()`. On iOS Safari, non-installed origins have *all*
   script-writable storage deleted after seven days without interaction; even installed,
   best-effort origins are evicted LRU under storage pressure. There is also no backup,
   export, key escrow or recovery path anywhere in `src/`. A longitudinal measurement
   product is currently storing its only asset in an evictable bucket. (§5.1)

4. **Of the product's eight claimed differentiators, four survive intact, two survive
   only after rewording, and two do not survive this pass.** (§6)

---

## 1. Genuinely new categories, deduplicated and ranked by leverage

Ranked by *leverage across the product* — how many capability areas the item changes,
whether it is blocking, and cost to act — not by novelty. "New" means absent from the
seed taxonomy (capture, body, face, skin, hair, hands, feet, posture, segmentation,
depth, registration, statistics, compiler, vendors, licences, datasets).

| # | Category | Sources that surfaced it | Areas it changes | Cost | Verdict |
|---|---|---|---|---|---|
| 1 | **Target identity + stationarity typing + capture provenance as schema** | algebra (DICOM SR TID 1500), questions (PER/REC/MIG/DIS/GLB/EPH), metrology persona (`types.ts` audit) | registration, compiler, statistics, capture | days | **Do first** |
| 2 | **Variance-component design: G-theory ⊃ Gauge R&R ⊃ ICC, plus the D-study, plus RCV/index of individuality, plus per-user LSC** | math, algebra, clinical, personalisation, biomech persona, industry | statistics, capture protocol, compiler refusal | weeks | **Do first** |
| 3 | **Capture-chain provenance and drift detection (ISP, OS, lens switch, model version)** | camera persona, failures, algebra (DICOM Algorithm ID), metrology persona, math (calibration transfer) | capture, skin, statistics, all of them | days (schema) + weeks (detection) | **Do first** |
| 4 | **Direct change estimation — measure the change, don't difference the measurements** | math (BSI/SIENA), algebra (M3C2 + spatial LoD), industry (M3C2), personalisation (difference imaging / PSF matching) | registration, statistics, depth | months | **Adopt as architecture** |
| 5 | **Nuisance-invariance via in-frame relative reference, not nuisance estimation** | questions (IR-MAD/PIF), industry (PIF), math (ensemble photometry, EPO, cointegration), personalisation (RRN) | skin, capture, face | ~30–200 lines | **Adopt** |
| 6 | **Data durability: storage eviction, backup, key loss, portability** | **this pass only** (§5.1) | architecture, trust, everything | ~1–3 days | **Do first** |
| 7 | **Perceptibility gate, separate from statistical significance** | algebra (Weber/JND), clinical (CIEDE2000 PT/AT), anatomy (MCID from validated scales) | readout, compiler | ~0 | **Adopt** |
| 8 | **The experiment-design compile target: n-of-1 / SCED, baseline stability, informative observation times, regression to the mean** | questions, biostatistics thread, **this pass (SCED formalism, §5.4)** | compiler, product schedule | product decision | **Adopt** |
| 9 | **Psychological safety and measurement reactivity as a first-class refusal axis** | questions (BDD prevalence), **this pass (RCT harm evidence, §5.3)** | compiler, readout, cadence | ~0 | **Adopt** |
| 10 | **Validated clinical rating-scale instruments as compiler targets** | anatomy (POSAS/PASI/NPUAP), questions (photonumeric scales), personalisation (Allergan IOH κ, AIRS ICC) | compiler, face, skin | weeks | **Adopt** |
| 11 | **Geometry-validity preconditions (UV distortion Jacobian, global-before-local registration, watertight repair, ARAP pose disentanglement)** | graphics persona | depth, body, statistics validity | weeks | **Own it or don't ship 3D** |
| 12 | **Statistical independence at the seams (circular analysis / double-dipping)** | medimg persona | statistics, registration, compiler | ~0 to state, real to enforce | **Adopt as invariant** |
| 13 | **Reachability *and ability*-conditioned capture atlas** | anatomy (reachability), **this pass (accessible-capture HCI, §5.8)** | capture, compiler refusal, coverage claims | days | **Adopt** |
| 14 | **Uncertainty communication / risk visualisation as a discipline** | **this pass only** (§5.6) | readout — the last mile of items 2, 4, 7 | days | **Adopt** |
| 15 | **Adherence decay as the binding constraint on N** | **this pass only** (§5.2) | capture cadence, D-study feasibility, product | days to model | **Adopt** |
| 16 | **Biometric-privacy statutes triggering on derived geometry; coercive-access adversary; compelled-passcode doctrine** | privacy persona | architecture, threat model, roadmap gating | legal review | **Adopt** |
| 17 | **Wound photogrammetry as shipped, regulated prior art (build-vs-buy before writing CV)** | anatomy, questions, clinical | segmentation, registration, strategy | days to decide | **Decide before building** |
| 18 | **Metrological traceability + frozen, versioned measurand specifications** | metrology persona | every metric | days per metric | **Adopt** |

### Why the top six are the top six

**#1 Target identity.** Every other item on this list assumes you can say *which physical
thing* a number is about. DICOM solved this in the 1990s by minting a UID for the target,
separate from the measurement and from the image, and by making Algorithm Identification
part of the measurement's identity. The questions axis independently discovered that
registration strategy is *fully determined* by a target's stationarity class and nothing
else — a mole is re-findable (REC), a hive is not (MIG), hair density has no individual
identity (DIS) — and that 21 corpus questions are DIS, where matching individual features
is a category error that produces confident nonsense. The metrology persona then read
`src/domain/types.ts` and found `Scan.values: Partial<Record<MetricId, number>>` with a
flat 13-string enum and `Unit = 'cm'|'percent'|'count'|'index'|'ratio'`, which cannot
express a target-anchored, scale-provenanced, uncertainty-bearing measurand. Three
independent directions, one conclusion: **the binding constraint on the headline feature
is the schema, not the computer vision.** `'index'` and `'ratio'` are not units; they are
admissions that the measurand was never defined, and UCUM would force that admission at
compile time.

**#2 Variance components.** The product sells responsiveness — the COSMIN property nobody
in CV reports. Responsiveness requires a detection limit; a detection limit requires
variance components; variance components require replicate captures. Generalizability
theory is the strict superset here (Gauge R&R is a two-facet G-study in manufacturing
vocabulary; ICC is a ratio of variance components; SEM = SD·√(1−ICC); SDC = 1.96·√2·SEM
all fall out), and it uniquely supplies the **D-study**, which answers the actual product
question: *how many captures, under what constraints, to detect a 2 mm change?* That
number designs the capture UX. Layered on top, the Reference Change Value fuses analytical
imprecision with **within-subject biological variation** — the distinction the product
sits entirely on, because a waist that moves 1.5 cm morning-to-evening is neither
measurement error nor progress. ISCD's densitometry discipline supplies the operating
form: compute *your own* precision, per user, per device, per metric, from same-session
duplicates; the manufacturer's number is explicitly not accepted.

**#3 Capture-chain provenance.** Principle 1 says an error term that moves is fatal. The
camera persona established that the phone ISP is not a fixed transform but a
scene-conditioned, semantically-branching decision system whose multi-frame fusion stage
cannot be locked by any public API, and that the browser has a *spec-level* (not
implementation-level) ceiling on ISP bypass. The failures axis established that model/SDK
version changes produce output shifts indistinguishable from biology. The algebra axis
established, via DICOM, that this is not a bug to fix but an identity to record: an
algorithm change creates a *new measurand*, not a better one. And the metrology persona
established that the project's own proposed fix — "register a detected step against
capture metadata; a step coinciding with a device change is a calibration event" — cannot
be implemented, because `Scan` records `confidence` and `lightDelta` and no device, OS,
app or weights identifier. This is four axes describing one defect with one cheap first
move: **add the provenance fields now, before there is history to migrate.**

**#4 Direct change estimation.** Four unrelated fields independently concluded that
segmenting twice and subtracting is the wrong operation. Neuroimaging's boundary shift
integral registers the two sessions and integrates the boundary *displacement*, inheriting
only registration error instead of both segmentations' pose- and illumination-coupled
error; SIENA is explicitly "without confounding effects of template choice" and "robust to
changes in acquisition parameters". Geomorphology's M3C2 compares two point clouds along
local normals *with an explicit per-point confidence interval*, and GCD makes the
detection limit spatially variable by design. Astronomy's optimal image subtraction
PSF-matches before differencing. Experimental mechanics' DIC tracks sub-pixel displacement
directly. Four fields, one instruction: **the correct output of a change measurement is a
signed change map with a co-registered per-location detection limit** — which also kills
the idea of a single scalar CV per metric (see §3.4).

**#5 In-frame relative reference.** The strongest convergence in the whole corpus (§2.1).
Five fields independently refuse to estimate the nuisance and instead cancel it against
something in the same frame. It is cheap, classical, licence-clean, and it removes colour
constancy, a colour chart, and intrinsic-image decomposition from the daily loop for every
relative-colour question.

**#6 Data durability.** New this pass, and it is the only finding here that can destroy
the product silently and completely. See §5.1.

---

## 2. Convergence — what independently arrived at the same place

Convergence from independent directions is the only honest basis for claiming saturation.
Here is what converged, and from where.

### 2.1 Cancel the nuisance against an in-frame reference; do not estimate it — **5 fields, 4 axes**

| Field | Name it goes by | Mechanism |
|---|---|---|
| Earth observation | Relative radiometric normalisation, pseudo-invariant features, IR-MAD | Fit the photometric mapping to *automatically selected no-change pixels*, not the whole image |
| Observational astronomy | Ensemble / differential photometry, comparison stars | Solve jointly for a per-frame zero point and per-source brightness; never model the atmosphere |
| Chemometrics | External Parameter Orthogonalisation | Estimate the subspace a known nuisance spans, project it out before modelling |
| Structural health monitoring | Cointegration | Find the combination of correlated observables that is stationary under shared nuisance drift |
| Forensic / biomedical optics | Internal anatomical rulers (corneal diameter, palpebral fissure) | Use a biologically stable in-frame feature as the scale datum |

Surfaced independently by the **questions**, **industry**, **math** and **personalisation**
axes. The math axis notes the recurrence across three unrelated fields is itself evidence
it is right; with five it is close to a theorem. **Confidence: very high. Act on it.**

### 2.2 Build a per-subject reference before measuring anything — **3 fields, 3 axes**

Deformable vision's Shape-from-Template (spend friction once on a template, then every
daily capture is a well-posed single-image problem), neuroimaging's unbiased
within-subject template (Reuter et al. 2012, with the crucial negative result that
processing timepoints independently injects a *directional* bias masquerading as real
change), and chemometrics' calibration transfer (fit a personal mapping from a small
transfer set). Surfaced by **math**, **personalisation**, and the **medimg persona**.
**Confidence: high.** Caveat: this is exactly where the double-dipping hazard lives (§2.9).

### 2.3 Nobody publishes test-retest — **5+ independent directions, including the reference instrument**

- `capabilities/body/BODY.md` §7: "No repeatability number exists for any image-based
  mesh-recovery method. Not SHAPY, not BMnet, not SAM 3D Body, not Anny, not MHR, not GEM,
  not NLF."
- `capabilities/depth/DEPTH_AND_GEOMETRY.md` §7: same finding, all ten depth models.
- `capabilities/compiler/MEASUREMENT_COMPILER.md` §7.2: no plan-level and no grounding
  test-retest number exists anywhere.
- **biomech persona:** OpenCap, built by a top lab with marker-based ground truth,
  explicitly did *not* measure between-session repeatability.
- **personalisation axis:** zero of seven few-shot avatar personalisation papers report
  re-enrolment repeatability.
- **privacy persona:** NIST FRVT, the field's dominant benchmark, measures one-shot 1:1/1:N
  accuracy and explicitly does not test longitudinal repeatability.
- **failures axis:** the entire publication incentive structure rewards single-frame MPJPE
  against lab mocap.
- **this pass (§5.7):** Canfield VISIA / VISIA-CR — the high-friction clinical instrument
  the product is implicitly benchmarked against — is used as a reference in four of five
  retrieved 2026 papers and **none of them report VISIA's own test-retest reliability.**

The last one matters most. It converts the finding from *"CV culture doesn't measure
this"* into *"nobody in any adjacent field measures this, including the gold standard."*
There is no number to look up, at any friction level, at any price. **Confidence: as high
as evidence gets. This is saturated. Stop searching and run the study.**

### 2.4 Pre-capture quality gating, arrived at from four unrelated directions

Biometrics/border control (ISO/IEC 29794-5 + the MIT-licensed OFIQ reference
implementation, ~20 named quality components, with the load-bearing contract that a
quality score is only meaningful if predictive of downstream performance); classical signal
processing (Laplacian variance + exposure histogram, already free in OpenCV.js); document-
capture SDK UX (Microblink/Regula-class auto-trigger, glare and blur gating, shipped to
hundreds of millions); and — new this pass — **accessibility HCI**, where Hong et al.
independently engineered "real-time descriptors indicating whether objects are cropped, too
small, or if hands/blur are present" for blind users training object recognisers (§5.8).
Four fields, one primitive, one of them from entirely outside measurement.
**Confidence: very high.** Adopt OFIQ's component list as the checklist and its
validation contract (quality must predict *measurement repeatability*, not image
prettiness) as the acceptance criterion.

### 2.5 Model/algorithm/instrument change is an identity change, not an improvement — **4 axes**

failures (silent version drift), algebra (DICOM Algorithm Identification is *mandatory*
content), camera persona (ISP behaviour changes on OS point releases with no signal),
metrology persona (measurands must be frozen and versioned; "waist circumference" is at
least four different measurands across WHO STEPS / NHANES / ISAK / the current code's
height-fraction band). Consequence agreed by all four: **shipping a better model is a
data-migration event requiring a bridge study, not a routine deploy.**

### 2.6 Biology, not instrumentation, is the binding constraint — **4 axes**

Clinical (overnight rostral fluid shift moves neck circumference 41.7→42.3 cm, p=0.03;
residual limb volume ±11% diurnal; perometry's own smallest real difference is 3.1–4.6%),
sensors (multi-day flight/cabin-pressure peripheral edema), failures (hydration, diurnal
height compression, menstrual fluid retention), biomech persona (why anthropometrists
standardise time-of-day and pre-measurement rest). Consequence: **time-since-waking,
hydration and cycle phase are captured covariates, not noise** — and §5.5 supplies the
formalism (cosinor rhythmometry: MESOR, amplitude, acrophase) that none of the four named.

### 2.7 Ordinal validated scales beat invented continuous metrics for fuzzy targets — **3 axes**

anatomy (POSAS, Vancouver, PASI/EASI/SCORAD, NPUAP, DAS28 — all pre-validated composites
built from photographable sub-items, each carrying a published MCID), questions (22 corpus
questions where the defensible metric is a 4–5 point rater scale and the ceiling is one
grade; plus the devastating calibration that dermatologist inter-rater agreement on the
eczema IGA is Kendall's W = 0.273), personalisation (Allergan Infraorbital Hollows Scale
weighted κ 0.79 intra / 0.70 inter; AIRS ICC 0.78–0.86 intra). Consequence: the compiler
needs an **ordinal output type it currently lacks**, and a merely self-consistent automated
grader can be longitudinally more useful than a clinician while being "less accurate" —
which is Principle 1 stated empirically.

### 2.8 Wound photogrammetry is the closest shipped prior art — **3 axes**

anatomy, questions and clinical each arrived independently at eKare inSight / Swift Medical
/ Tissue Analytics (→ Net Health) / ARANZ Silhouette / imitoMeasure, filed under a word
("wound") a body-measurement taxonomy would never search. Consequence agreed:
**build-vs-buy/partner must be evaluated before writing new lesion-segmentation CV.**
Caveat the clinical axis adds and the other two miss: every published number in that
industry came from a cloud pipeline (§3.7).

### 2.9 Do not let a statistic be computed from data that selected or initialised its own model — **2 personas, 2 axes, one invariant**

The medimg persona names it directly: circular analysis / double-dipping, the 2009 fMRI
"voodoo correlations" failure, arising at the seam between "build a template from history"
and "test today against history", and again in implicit ROI/metric selection. The
personalisation axis reaches the same invariant from the opposite direction: test-time
adaptation is recommended by three ML surveys and is **contraindicated** here, because a
model that adapts toward the user's recent appearance absorbs genuine slow change and
flattens the reported trend toward zero. These are the same rule. **State it once, enforce
it at every seam:** the model must never learn from the data whose change it is measuring.

### 2.10 Non-commercial weights inside permissive repos, by systematic pattern — **5 axes**

SMPL (shape blendshapes excluded from the CC-BY headline, plus patents US10395411B2 /
EP3314577A1), OpenPose (CMU: $25k/yr, excludes "Sports", reassigns derivative ownership),
PerspectiveFields (noncommercial, no redistribution), nvdiffrast (NVIDIA Source Code
License), dlib's 68-point predictor (iBUG 300-W research-only annotations),
colour-checker-detection (BSD-3 package, AGPL-tainted optional YOLOv8 path). The math axis
extracts the actionable pattern: **academic/industrial *vision* labs ship restrictive
licences; robotics (SymForce, Theseus), medical imaging (ANTs) and scientific computing
(Mitsuba, OpenCV, geomstats) ship permissive ones.** That is a sourcing strategy, not just
an audit result — and it happens to point at the classical, more-repeatable formulations
anyway.

---

## 3. Divergence and contradiction, adjudicated

### 3.1 Is capture friction a cost to minimise, or is friction where the accuracy is stored?

**The conflict.** The brief says prize seconds-not-minutes and penalise turntables. The
clinical axis says flatly: *"the clinical numbers come from the protocol, not the
algorithm"* — every good published figure came from fixed 20–30 cm distance, perpendicular
incidence, a marker in frame, controlled posture, controlled time of day, same device. The
industry axis notes plant phenotyping, the field with the most similar problem shape,
independently chose turntables and lighting chambers. The math axis says the brief's
implied *uniform* friction budget is provably suboptimal: Shape-from-Template shows one
expensive template capture makes every subsequent 5-second capture well-posed.

**Adjudication.** The math axis wins on structure, the clinical axis wins as a binding
constraint, and neither is a rebuttal of the brief. Resolve as: **the friction budget is
non-uniform and front-loaded, and every unit of friction removed from the daily loop must
be paid back with a named compensating mechanism.** The compensating mechanisms are now
known and enumerated: in-frame relative reference (§2.1), a per-subject template (§2.2),
computational rephotography viewpoint guidance, and pre-capture quality gating (§2.4).
A daily capture with no compensating mechanism is not low-friction, it is unmeasured.

**New constraint from this pass (§5.9):** speaker adaptation — the one field that has
exhaustively measured the enrolment-length-vs-benefit curve — reports that error
"decreases log-linearly with the amount of adaptation data". Log-linear means doubling
enrolment buys a *constant* increment. So the front-loaded budget should be **modest and
fixed**, set at the point where the marginal increment drops below the perceptibility
threshold (§2.7 / item 7), not maximised. This materially bounds the "5 minutes quarterly"
proposal: it is the right shape, but its size should be derived, not asserted.

### 3.2 Does personalisation buy accuracy or stability?

**The conflict.** The mandate framed personalisation as "turn a 3 cm error into a 1 cm
error". The personalisation axis says that is **not supported**: the accuracy gains found
are weak and indirect (TTO 5.5% on H36M, 10.3 mm MPJPE on 3DPW, Alldieck's 5 mm from
personal video). The stability benefit is strongly evidenced (FreeSurfer longitudinal
stream; the entire existence of calibration transfer as a discipline). The clinical axis
supplies the one strong accuracy counter-example: Sanguina AnemoCheck improved MAE from
1.36 → 0.74 g/dL after per-user personalisation, a 46% reduction at production scale.

**Adjudication.** The personalisation axis wins, and the AnemoCheck case does not overturn
it — that is *appearance-to-physiology inference*, where the population prior is genuinely
bad for an individual, not geometric measurement. **Reword the pitch: personalisation
makes measurements comparable across time, not more accurate.** That is a stronger and
more honest claim and it is the one the product actually needs. Corroborated this pass by
the log-linear adaptation curve (§5.9) — real returns, sublinear, not transformative.

### 3.3 Is unknown focal length a dominant error term?

**The conflict.** The brief says yes. The math axis says it is dominant for *absolute*
measurement and near-irrelevant *longitudinally*, because a constant nuisance cancels in a
difference; the genuinely dominant longitudinal term is **undetected protocol change**
(lens switch, OS silently choosing the ultrawide in low light, new phone).

**Adjudication.** The math axis is right, **conditional on the provenance fields
existing**, which the metrology persona proved they do not. The two findings collapse into
one action: stop trying to estimate *f* better; record enough metadata to detect when the
capture chain changed, and re-anchor. Note the camera persona's sharpening: a single
logical "1× zoom" request can be silently serviced by different physical sensors across
sessions, and the browser has no API to pin a lens — so detection must be
*image-derived* (a changepoint on a stable in-frame reference), not metadata-derived alone.

### 3.4 Is ICC a useful statistic here?

**The conflict.** ICC is everywhere in the reliability literature the corpus imports. The
clinical axis attacks it directly: eKare's intra-rater ICC of 0.997 was computed over
lesions spanning 0.2–23 cm² — a 100× range of between-subject variance — and ICC is a
variance ratio, so widening the cohort inflates it without changing the error. Inside that
0.998 the same paper still detected a significant device difference (p = 0.049).

**Adjudication.** The clinical axis wins outright. **Never quote a borrowed ICC as evidence
of longitudinal sensitivity, and never compute one as a headline.** Only SEM, SDD/MDC,
repeatability coefficient, TEM and LSC transfer. Corroborating instance found this pass: a
smartphone colorimeter with excellent internal reliability (ICC 0.85–0.95) correlated with
VISIA at r = 0.56 for L\* and **r = −0.68 for ITA°** (§5.7) — internally consistent,
externally divergent, which is exactly what a variance-ratio statistic cannot tell you.

The clinical axis's companion warning applies to us specifically: Dental Monitoring, the
closest phone-based longitudinal precedent that exists, reports *"global deviation after
best-fit alignment"* — and a best-fit transform absorbs rigid and uniform-scale error into
itself, making it structurally blind to scale drift, our most likely failure mode. We will
be tempted to report the identical statistic. Don't.

Add the mirror rule the math axis supplies, which is currently missing from the workspace's
own rule set: **between-method limits of agreement are not within-method smallest
detectable change.** A study concluding two *protocols* are not interchangeable says
nothing about within-protocol longitudinal sensitivity, and citing it to kill a method is a
category error.

### 3.5 How much 3D does the product need?

**The conflict.** `body/` and `depth/` are two of the largest dossiers (2,359 lines
combined). The questions axis says **87.2% of questions are answerable in 2D and only 1.7%
need true 3D**, and that the underserved tier is 2.5D (11% — wrinkle depth, atrophic scar
relief, plaque scaling, pore texture) which needs surface normals, not a mesh, and has *no
taxonomy entry at all*. The graphics persona says the 3D geometry feeding the statistics
layer has never been checked for validity, and calls that project-threatening.

**Adjudication.** The questions axis wins on prioritisation, and this is the most
consequential single call in this document. **Deprioritise the mesh stack.** Doing so
simultaneously: defuses the graphics persona's project-threatening criticism (no invalid
geometry under the statistics if there is no geometry), declines the SMPL licence trap
entirely, avoids GHUM's own model card excluding "applications requiring metric accurate
depth", and sidesteps the confabulation-under-clothing failure mode. The graphics persona's
criticism is *correct and unowned* — which is precisely why the right response is not to
staff it but to not need it yet.

**But open a 2.5D surface-normals workstream**, which no dossier covers and which four
independent items point at: display photometric stereo (the phone screen as a programmable
area light, ~2 s of user time, no accessory), near-field photometric stereo, deflectometry,
and ISO 25178 areal surface-texture parameters (so we stop inventing "wrinkle scores").
This is the largest *unclaimed* capability area in the corpus.

### 3.6 Is the compiler a moat?

The compiler dossier's own adversarial section concedes the mechanism is prior art with a
CVPR best-paper award (VisProg, Nov 2022; ViperGPT; constrained JSON decoding now a stable
web platform API in Chrome 148; CellProfiler's catalogue architecture in production since
2005). The questions axis adds that natural language is the wrong primary interface for the
flagship example anyway — *"track this exact patch of my left forearm"* is best
disambiguated by **tapping the patch**.

**Adjudication.** Both are right and they point the same way. The defensible artefact is
not the parser: it is (a) the **human-body address space** — a canonical, dense, named,
cross-session-stable topology with a phrase→address catalogue — and (b) the **frozen,
versioned, replayable measurement contract** that binds a question to an address, a
protocol, an uncertainty model and a compiler version. Nothing in the prior art has a
concept of the same physical target across time. This is category #1 restated, and it is
why category #1 ranks first.

### 3.7 Is on-device-only free?

**The conflict.** The architecture treats no-egress as a pure win. The clinical axis states
the cost precisely: **every published repeatability number we would want to borrow was
obtained with a cloud pipeline** (eKare, Swift, ARANZ, Net Health, Dental Monitoring), and
there is no published repeatability figure anywhere for an on-device-only pipeline. The
questions axis adds a live competitive data point: a hair-tracking app advertises
"cloud-based analysis to normalize lighting" — competitors are paying the egress cost
specifically to buy the normalisation we must do locally. The privacy persona adds that
"on-device" ML SDKs are not automatically egress-free (model downloads, telemetry, licence
checks happen below the JS egress guard).

**Adjudication.** No-egress stays — the privacy persona's statutory analysis makes it more
valuable, not less. But **state the cost honestly in the architecture doc**: it forfeits
the entire external evidence base, so we must generate our own numbers before making any
claim, and it means every third-party runtime needs a network-level (not JS-level) egress
audit before adoption. The §2.1 convergence is the mitigation for the normalisation half:
in-frame relative reference does locally what competitors are buying cloud compute to do.

### 3.8 Is daily self-measurement safe? (new conflict, from this pass)

**The conflict.** Pacanowski et al. 2023 (RCT, n=69 women 18–22, daily self-weighing vs
temperature-taking control): negative affective lability significantly greater in the
self-weighing arm; weight-related stress increased and body satisfaction decreased
post-weighing; authors caution against recommending daily weighing for this group. Against
that: Doody et al. 2025 (BMC Medicine, pragmatic RCT, n=1,607) found the proportion scoring
above the disordered-eating threshold **declined** in the app-based daily-weighing arm
relative to control.

**Adjudication.** These do not actually contradict; they are population-average vs
vulnerable-subgroup. Wiedemann et al. 2020 resolves it directly: participants with food
addiction "reported more negative reactions to weighing and less acceptance of
shape/weight throughout treatment", and weighing frequency predicted weight loss *only* in
those without it. **Population-average safety does not license per-user safety.** With BDD
prevalence in dermatology clinics at 7.6–15.5% and 12.2% of the question corpus carrying
high harm risk, the design consequences the questions axis already proposed (rate-limit
re-measurement of the same target, refuse cross-person comparison, never report precision
the measurement does not support) are now backed by randomised evidence rather than
inference. Add one: **a no-number mode** — difference magnification with no numeric claim
(§1 item 14 and the questions axis's output-primitive finding) is the correct default for
the aesthetics cluster.

### 3.9 Where does regulation actually bite?

Not a contradiction, but reads like one. The clinical axis found US device regulation
surprisingly permissive: product code FXN is "Tape, Camera, Surgical", 21 CFR 878.4160,
Class I, with only four 510(k)s ever; eKare and Net Health appear only in Class I
registration listings; Swift's sole 510(k) is for autofluorescence, not measurement. The
privacy persona found EU AI Act high-risk biometric-categorisation obligations applicable
**this month**, Washington's My Health My Data Act covering exactly these use cases with
Consumer Protection Act enforcement, and BIPA-style statutes triggering on derived
*geometry* while often exempting the source photograph.

**Adjudication.** Both true, different triggers. **US device regulation is not the binding
constraint; the binding constraints are (a) any diagnostic/prognostic/physiological claim
layered on top of measurement, and (b) state biometric and consumer-health privacy law plus
the EU AI Act, which trigger on *creating and retaining a face/body-geometry vector at
all*, not on transmitting it.** Note the sharp interaction with §3.5: deprioritising the
mesh/landmark stack also defers the artefact that triggers (b). That is now a second,
independent reason for the same call.

---

## 4. Saturation by capability

Honest ratings. **High** = independent directions converged *and* citation expansion
stopped yielding *and* the personas surfaced nothing new. **Medium** = convergence on
structure, gaps on parameters or primary sources. **Low** = we know the shape of what we
don't know, or a persona opened a whole layer.

| Capability | Saturation | Evidence for the rating |
|---|---|---|
| **capture — geometry & scale** | **Medium-High** | Strong convergence on internal anatomical rulers (forensics + math), quality gating (4 fields, §2.4), rephotography guidance. Corneal diameter figures verified at n=296,887. Residual: Android capability-flag fragmentation unmapped; EXIF path unimplemented by design. |
| **capture — radiometric / ISP provenance** | **Low** | Camera persona opened an entire layer nobody had costed. A *targeted* search found **no study** on HDR/fusion/auto-WB/beauty-mode bias in quantitative clinical imaging. Spec-level browser ceiling confirmed. Nothing has converged here because almost nothing exists. **Highest-uncertainty area in the product.** |
| **body / mesh & anthropometry** | **Medium** on candidates, **Low** on what matters | Candidate space well-mapped (SHAPY, BMnet, Anny, MHR, GEM, NLF, SAM 3D Body) with licences audited. But zero repeatability numbers exist for any of them, no dataset supports measuring it, and the demand distribution says deprioritise (§3.5). Saturation on the wrong axis. |
| **face** | **Medium**, **Low** on the benchmark | Good candidate coverage; VisionMetric-class prior art on the flagship example found. But VECTRA M3's *largest* errors (~4–6%) are on palpebral-fissure variables, and this pass found the reference instrument publishes no test-retest (§5.7). The ceiling is uncharacterised. |
| **skin / colour & texture** | **Medium-High** on method, **Low** on optics primaries | Method convergence is excellent (§2.1, plus CIEDE2000 perceptibility bounds from dentistry, plus ITA°). But Tsumura's melanin/haemoglobin ICA separation, Dawson's erythema/melanin indices, and Kubelka-Munk skin models were all reached only through secondary summaries. Two independent smartphone-colour studies flatly disagree on whether phones are more or less repeatable than clinical technique. |
| **hair** | **Low** | Least self-reachable region (scalp vertex is what the entire hair-loss market is about), DIS-class stationarity so individual-feature matching is a category error, and no quantitative demand prior exists — the questions axis flags that if 40% of real demand is hair, the MVP shifts materially. Least-covered surface relative to plausible demand. |
| **hands** | **Low-Medium** | Knuckle-swelling questions named in the brief; the only sensor that could *directly* measure them (EIT) is research-stage; ear-scanning precedent suggests a ceiling for small close-range targets but is untransferred. |
| **feet / posture / movement** | **Medium** | Good candidate coverage plus a hard negative from the biomech persona that generalises: markerless-vs-marker validation consistently shows sagittal angles agree while **frontal/transverse and depth-along-camera-axis measurements** disagree badly — which is structurally what "rib flare" and torso asymmetry are. That is a monocular limitation, not a data gap. |
| **segmentation & correspondence** | **Medium** | The key structural result is well-evidenced from three independent reinventions (CellProfiler, QuPath, PlantCV): **the measurement algebra generalised; segmentation never did** — every shipped analogue pairs a generic measurement library with per-assay hand-tuned identification. This is the strongest empirical argument against effortless generality and it is saturated. STAPLE-style multi-mask fusion (medimg persona) is new and unexplored. |
| **depth / 3D geometry** | **Medium** on candidates, **relevance downgraded** | Ten models catalogued; none has repeatability data; none evaluated at 40 cm on human skin. Graphics persona's four preconditions (UV Jacobian, global-before-local registration, watertight repair, ARAP) are unowned. Deprioritised per §3.5 rather than saturated. |
| **registration / longitudinal correspondence** | **Low-Medium** — *and this is where the accuracy budget lives* | `BODY.md` §7.4 says so explicitly: "cross-session site localisation is unsolved and is the dominant error term… this is the highest-value open problem." Lesion matching across visits is still an open 2026 research problem (low pairing accuracy, no annotated datasets). Unread veins confirmed to exist: geodetic deformation analysis (congruency testing, S-transformations, datum defect — confirmed *absent* from arXiv and Europe PMC, so it needs ISPRS/FIG/Journal of Applied Geodesy), varifold/current representations, global registration (TEASER++/FGR), forward citations of Reuter 2012 and Freeborough & Fox 1997 (Semantic Scholar returned HTTP 429; zero citation-graph traversal was done). |
| **statistics & uncertainty** | **High** on framework, **Low** on parameters | Four axes independently converged on the same stack (G-theory ⊃ Gauge R&R; RCV; LSC; event-vs-trend; sequential testing). That convergence is real saturation. But: no within-subject biological-variation coefficient exists for *any* anthropometric measure (searched, not found); biologicalvariation.eu returned HTTP 403; the RCV formula variant is unverified and one retrieved worked example does not reconcile with the symmetric two-sided form. **We have the framework and none of the numbers.** |
| **compiler** | **Medium-High** on prior art, **Low** on grounding | The adversarial novelty section is thorough and honest. But no human-body-part grounding benchmark exists (PACO excludes humans, Partonomy excludes humans, human-parsing datasets are ~20 coarse classes), no plan-level or grounding test-retest number exists anywhere, and refusal calibration is unstudied — every system surveyed is built to always emit output. |
| **vendors / competitors** | **Low-Medium** — *downgrade* | Previously rated medium, but: the gender-affirming-care gap is unconfirmed (search-engine access was CAPTCHA-blocked, so absence is not evidence), and this pass surfaced a 2026 mobile-facial-capture validation study run against VISIA-CR for remote aesthetics clinical trials (§5.7) that no axis had found. If one fetch turns up a new adjacent competitor, coverage is not medium. |
| **licences** | **Medium-High**, **patents Low** | Five independent instances of the permissive-code/restrictive-weights trap plus a systematic sourcing pattern (§2.10) is real saturation. Patents are the opposite: no freedom-to-operate search has been done at all; named-and-unread include ARANZ, Canfield, Dental Monitoring, and US 10,555,697 (DIC for skin strain) plus US 12,014,484. |
| **datasets & benchmarks** | **Medium** with a hard finding | Well-inventoried, and the finding that matters is definitive: **no public dataset supports a test-retest study.** The required design is specified (≥30 subjects × ≥5 within-session repeats × ≥2 same-day sessions with full repositioning) and cheap. |
| **NEW — data durability & storage** | **Low** | Zero prior coverage. Opened by this pass. |
| **NEW — human factors of the readout** | **Low** | Zero prior coverage of risk communication / uncertainty visualisation. Opened by this pass. |
| **NEW — adherence & data-quantity economics** | **Low** | Zero prior coverage. Opened by this pass. The D-study's answer is worthless if users stop at day 14. |
| **NEW — safety & measurement reactivity** | **Low-Medium** | Questions axis had the prevalence data; this pass added randomised harm evidence and the vulnerable-subgroup resolution. Still no design literature on refusal UX for self-measurement. |
| **NEW — geometry validity** | **Low, unowned** | One persona, project-threatening, nobody assigned. Mitigated (not solved) by §3.5. |
| **NEW — statistical independence at the seams** | **Low, unowned** | One persona. Zero engineering cost to state, real cost to enforce, and nothing currently owns it. |

---

## 5. This pass's own unknown-unknown sweep

**Method and its limits, stated up front.** The session's `WebSearch` budget was already
exhausted (200/200) before this document started, so **no keyword searches were possible**.
Everything below came from direct `WebFetch` against primary sources and structured APIs
(Europe PMC REST, arXiv API, MDN, WebKit blog), the same fallback the biomechanics persona
used. PubMed and PMC HTML are cookie-walled in this environment and returned consent pages;
jmir.org returned an empty shell. **Abstracts retrieved via the Europe PMC REST API were
summarised by the fetch tool, so quoted fragments below are second-hand and tagged
accordingly.** Re-verify before any of these numbers becomes load-bearing.

Before searching, I grepped the whole 23,585-line corpus for ~45 candidate terms to
distinguish real absences from things I simply hadn't read.

### Searches that came back empty — and what the emptiness means

| Query | Route | Result | Reading |
|---|---|---|---|
| blind / low-vision smartphone photography, framing failure, camera aiming | arXiv API | `totalResults` = 2, both false positives ("blind user study" as methodology) | The literature is real but lives in **ACM ASSETS / W4A**, not arXiv. A CV-corpus search can never find it. Confirmed via Europe PMC instead (§5.8). |
| end-to-end encryption + key/account recovery + usability | arXiv API | `totalResults` = **0** | Genuinely absent from arXiv. This work lives in **USENIX SOUPS / IEEE S&P**. Our key-loss exposure has no arXiv-reachable prior art; treat as unresearched, not as nonexistent. |
| CENT / n-of-1 reporting guideline | EQUATOR Network | 404, then "Nothing Found" | EQUATOR's own search does not index it. Does not mean CENT doesn't exist — means the discovery route is broken. Reached the underlying methodology via a different route (§5.4). |
| "law of attrition" (Eysenbach 2005) full text | jmir.org, PMC | Empty shell / cookie wall | The canonical citation could not be verified this pass. The *phenomenon* was confirmed with better, more recent quantitative evidence instead (§5.2). |
| VISIA / VISIA-CR test-retest reliability | Europe PMC REST | 5 hits, **none reporting VISIA's own reliability** | This is the highest-value empty result in the document. See §5.7. |

### 5.1 Data durability — the finding that can silently destroy the product

Three fetches plus one grep of `src/`:

- **WebKit, 2020** (`webkit.org/blog/10218/`, accessed 2026-08-28): Safari deletes **all
  script-writable storage** — "Indexed DB, LocalStorage, Media keys, SessionStorage,
  Service Worker registrations and cache" — after "seven days of Safari use without user
  interaction on the site." Exemption: "Web applications added to the home screen are not
  part of Safari and thus have their own counter of days of use."
- **WebKit, storage policy update** (`webkit.org/blog/14403/`, accessed 2026-08-28):
  eviction occurs "when exceeding the overall quota, when the system is under storage
  pressure, or when the site has not been interacted with by the user for some time," under
  "a least-recently-used policy." Origins are in "best-effort mode… their persistence is
  not guaranteed and their data can be evicted" unless they request persistent mode, which
  WebKit "grants based on heuristics like whether the website is opened as a Home Screen
  Web App."
- **MDN, `StorageManager.persist()`** (accessed 2026-08-28): Baseline widely available
  since December 2021; secure context only; **not available in Web Workers**. Persistent
  buckets are "not cleared except by explicit user action."
- **Our code:** `grep -rn "persist\|navigator.storage" src/` returns three hits, all
  unrelated (a comment in `analysis/scan.ts`, a comment in `security/crypto.ts`, a test
  name in `storage/repository.test.ts`). **`navigator.storage.persist()` is never called.**
  `grep -ril` for "backup", "key escrow", "recovery code", "data portability" across the
  entire 23,585-line brownfield corpus returns **zero** files.

**What this means.** The product's single asset is a multi-year encrypted capture history in
IndexedDB, in a best-effort bucket, on a platform that deletes best-effort storage after
seven days of non-interaction and evicts LRU under pressure — and with no backup, no
export-and-reimport, and no recovery path if the passphrase is lost. Every finding in the
rest of this document is downstream of data that may not be there. This is also the exact
failure the metrology persona predicted in its hardest criticism: a correct paragraph in a
dossier, absent from `src/`.

**Actions, in order:** (1) call `persist()` on vault creation and record the granted/denied
result as a first-class app state, not a console log; (2) make Home-Screen installation a
prerequisite the onboarding flow explains in durability terms, not engagement terms; (3)
surface `navigator.storage.estimate()` usage against quota, because a years-long
full-resolution history will approach it; (4) design an encrypted export/import as the
backup path — this is also the GDPR data-portability answer and it is currently absent;
(5) design passphrase recovery deliberately, noting the privacy persona's finding that
**adding biometric unlock would regress the app's legal defensibility** against compelled
access, so the recovery design must not reach for Face ID as the convenient answer.

**New category, no prior coverage, ~1–3 days of work, product-destroying if ignored.**

### 5.2 Adherence decay — the constraint on N that no axis costed

Gingele AJ, Steiner B, Zippel-Schultz B, Brunner-La Rocca HP. *Adherence to eHealth
Interventions Among Patients With Heart Failure* — scoping review of 70 clinical studies,
JMIR mHealth uHealth 2025, PMID 40577640 / PMC12227154. `[paper, via Europe PMC REST,
abstract-level, 2026-08-28]`

- Median cohort 49; median follow-up 180 days.
- Across 35 studies quantifying adherence as percentage of mean days used: **median 78%,
  IQR 61–86%, range 31–98%.**
- Of 20 studies assessing temporal trends: **13 observed decline**, 6 stability, 1
  improvement.
- Reporting and definitions of adherence are "incomplete and inconsistent."

**Why it matters.** The D-study (§1 item 2) outputs a required number of captures. The
whole longitudinal thesis assumes those captures happen. This is the first quantitative
prior in the corpus for whether they will — and it comes from a *clinical* population with
a *disease* motivating them, which is an upper bound on a consumer cosmetic-tracking app,
not a comparable. Consequences: (a) the capture protocol must be designed against a
declining-adherence curve, not a constant one; (b) informative observation times (already
identified as the dominant failure mode by the biostatistics thread) are *guaranteed*, not
possible, if 13/20 series decline — and they decline non-randomly; (c) the honest headline
metric for the product is not accuracy but **how many usable captures a real user produces
in 90 days**, which is a number we can measure ourselves in week one.

Supporting, same fetch: Han & Zhao 2026 (Digital Health, PMID 42221514, n=300) found trust
associated more strongly with continued use (B = 0.47) than perceived accuracy (B = 0.52 on
intention, but mediated through trust). Retention is bought with trust, and §5.6 is about
the only surface where we spend it.

### 5.3 Measurement reactivity — now with randomised evidence

The corpus mentions "measurement reactivity" exactly once, in passing, in a table row of
`MEASUREMENT_PRIMITIVE_ALGEBRA.md`. It is a literature.
`[papers, via Europe PMC REST, abstract-level, 2026-08-28]`

- **Pacanowski CR, Dominick G, Crosby RD, Engel SG, Cao L, Linde JA (2023),** *Applied
  Psychology: Health and Well-Being*, PMID 37339756. RCT, 69 university women aged 18–22,
  daily self-weighing vs a temperature-taking active control, five daily assessments over
  two weeks. "Negative affective lability was significantly greater for SW versus TT."
  Weight-related stress increased and body satisfaction decreased post-weighing; general
  stress did not differ; weight-control behaviours did not differ. Authors caution against
  recommending daily weighing for emerging adults.
- **Wiedemann AA, Ivezaj V, Gueorguieva R, Potenza MN, Grilo CM (2020),** *Nutrients*, PMID
  33374870, n=186. Participants with food addiction "reported more negative reactions to
  weighing and less acceptance of shape/weight throughout treatment"; weighing frequency
  predicted 5% weight loss **only** among those without food addiction.
- **Doody P, Wren GM, … Jebb SA, Aveyard P (2025),** *BMC Medicine*, PMID 41316243,
  n=1,607 pragmatic RCT. Greater weight loss (−1.85 kg at 6 months) and "the proportion of
  participants scoring above threshold for symptoms of disordered eating declined in
  intervention relative to control."

Adjudicated in §3.8. The upgrade is real: the questions axis argued psychological safety
from *prevalence* data; this is *randomised causal* evidence that the act of daily
self-measurement of a body metric causes measurable affective harm in a specific population,
alongside large-scale evidence that a well-structured version is safe on average. Both are
true. Design for the subgroup.

There is a second, purely metrological arm of reactivity the corpus also misses: for
voluntarily-modifiable measurands (posture, expression, abdominal bracing, gaze), the user
changes the measurand *because* they are being measured. That is a **validity** threat, not
a precision one, and no amount of repeatability work touches it.

### 5.4 Single-case experimental design — the missing formalism behind "compile to an experiment"

The questions axis correctly identified that causal questions ("did switching cleanser cause
this", "is minoxidil working at month 4") compile to an experiment, not a measurement. It
named n-of-1 and split-body designs. It did not name the discipline, which has a 60-year
methodological literature.
`[reference source, en.wikipedia.org/wiki/Single-subject_design, accessed 2026-08-28 —
tertiary, use as a map not a citation]`

Named designs: **reversal (ABA/ABAB)**, **multiple baseline** (staggered introduction across
behaviours, settings or participants — for us: across *body sites*, which is exactly the
split-body design), **alternating treatments**. Analysis: visual analysis of level, trend,
variability, immediacy of effect, overlap and consistency, supplemented by effect sizes;
randomisation tests are the inferential form. The methodological logic is **prediction,
verification, replication**, which requires a stable baseline before intervention.

Two consequences the corpus doesn't have:

1. **The stable-baseline requirement is an independent derivation of the same mitigation
   the biostatistics thread proposed** (require N≥3 baseline captures before any trend
   claim). Two unrelated fields, same rule. Promote it from a mitigation to a hard product
   invariant: *no trend claim from a baseline of one.*
2. **Multiple baseline across body sites is the highest-value experiment design we can
   actually run**, because it needs no washout, no control person, and no randomisation the
   user has to comply with — just staggered introduction across symmetric or comparable
   sites the user already has. It is the correct compile target for the causal cluster and
   it composes perfectly with the in-frame negative-control region from §2.1.

Also unretrieved and worth one fetch: **CENT** (CONSORT Extension for N-of-1 Trials, 2015)
and **SCRIBE** (Single-Case Reporting guideline In BEhavioural interventions). EQUATOR's own
search does not surface them; go via the primary journal articles.

### 5.5 Cosinor rhythmometry — the formalism for periodic covariates

`[papers, via Europe PMC REST, abstract-level, 2026-08-28]`

Cosinor analysis estimates three parameters from a periodic time series: **MESOR**
(midline-estimating statistic of rhythm — the rhythm-adjusted mean), **amplitude**, and
**acrophase** (timing of peak). Mixed-effects cosinor exists and is in current use (e.g.
thyroid diurnal variation, PMID 42012991: "all thyroid parameters showed statistically
significant diurnal variation"; annual rhythms via "cosinor rhythmometry with linear mixed
effects models", PMID 42480925), and single-subject application is demonstrated (continuous
per-individual recordings, PMID 42061241).

**Why this matters.** Four axes converged on diurnal/hydration/cycle confounds being larger
than the signal (§2.6), and the only formalism any of them offered was "harmonic seasonal
baselines" borrowed from remote sensing. Cosinor is the biomedical-native version, it
decomposes into exactly the three quantities we need, and — critically — **the MESOR is the
rhythm-adjusted mean, which is the correct thing to trend when the raw value oscillates.**
Trending raw morning-vs-evening measurements is trending the acrophase, not the level. This
is a small, concrete, implementable win for eye bags (rostral fluid shift), limb volume
(±11% diurnal), and any cycle-linked measurand.

### 5.6 Uncertainty communication — the last mile, entirely uncovered

`grep -ril` across the corpus: "risk communication" 0, "uncertainty visuali" 0, "numeracy"
0, "hypothetical outcome" 0, "fan chart" 0. Yet the product's entire output is *an uncertain
trend shown to a lay person*, and §2 spends thousands of lines making that uncertainty
correct.
`[papers, via arXiv API, abstract-level, 2026-08-28]`

- **Kale A, Kay M, Hullman J (2020),** *Visual Reasoning Strategies for Effect Size Judgments
  and Decisions*, arXiv:2007.14516. Compared hypothetical outcome plots, quantile dotplots
  and density plots; found users "satisfice with heuristics" rather than reason optimally,
  and — directly load-bearing for us — **adding means to uncertainty visualisations caused
  small biasing effects.**
- **Oral B, Dragicevic P, Telea A, Dimara E (2023),** arXiv:2312.12921. Decisions were "less
  vulnerable to status-quo bias" than judgments across quantile dotplots, density plots and
  probability bars; visualisation type influenced accuracy.
- **Zhang D, Adar E, Hullman J (2021),** arXiv:2108.09870 (NetHOPs): animated HOPs let
  analysts estimate within 11% of ground truth.
- **Karagappa A et al. (2024),** arXiv:2408.12365, on uncertainty communication specifically
  for *time-series predictions* — the closest match to our readout.

**Consequences.** (1) The current readout's habit of leading with a point estimate ("Waist is
down 0.4 cm a week") is not merely dishonest given a t ≈ 1.14 — it is the specific design
choice the empirical literature identifies as biasing. (2) The choice between a fan chart,
a quantile dotplot and an animated HOP is an *empirical* question with published answers,
not a taste question. (3) This composes directly with the perceptibility gate (§1 item 7):
we now need three separate thresholds — statistically detectable, perceptible to the user,
and *communicable without being misread* — and the third has its own literature.

### 5.7 The reference instrument does not publish its own reliability

`[papers, via Europe PMC REST, abstract-level, 2026-08-28]` Query: VISIA AND (reproducibility
OR reliability OR test-retest). Five results, all 2026:

- **Kim C, Thota B, Barillas J, Hoopman JE, Kenkel JM,** *Aesthetic Surgery Journal Open
  Forum*, PMID 41873406: VISIA-CR Generation 5 "captured multispectral images and quantified
  8 skin features" — **no reproducibility coefficients** (single-case review).
- **Fan B, Yu R,** *J Cosmetic Dermatology*, PMID 41582594, n=236: VISIA used to quantify
  erythema, pigmentation and wrinkle indices as the outcome measure — **no reliability
  coefficients for VISIA itself.**
- **Liang X et al.,** *Ultrasound Med Biol*, PMID 42618384: VISIA used as a cross-modal
  comparator — **no VISIA test-retest reported.**
- **Ouyang H, Yang J, Ning X et al.,** *Clin Cosmet Investig Dermatol*, PMID 41939261: a
  smartphone-based skin colorimeter vs VISIA and DermaLab Combo. The *app* "demonstrated
  excellent inter-rater reliability across all parameters (ICC: 0.85–0.95)", but agreement
  with VISIA was weak: "a stronger correlation for a\* (r = 0.55) but weaker correlations for
  L\* (r = 0.56) and ITA° (r = −0.68)."
- **Caiazza D, Kreutzkamp S,** *JMIR Formative Research*, PMID 41604623: **"Capturing Optimal
  Mobile 2D Facial Images in Remote Aesthetics Medicine Clinical Trials"** — the Allergan
  Aesthetic app benchmarked against VISIA-CR using BRISQUE image-quality scoring, with
  clinician-live vs photo-review ICCs "substantial (0.61–0.80) to almost perfect
  (0.81–1.00)."

**Three findings, in ascending order of importance.**

*Third:* the ITA° correlation of **−0.68** between a smartphone colorimeter and VISIA is not
a weak agreement, it is an inverted one. A device can be internally excellent (ICC 0.85–0.95)
and anti-correlated with the reference on the single most-used skin-tone parameter. This is
the cleanest available illustration of §3.4 — a variance-ratio statistic tells you nothing
about agreement — and a warning that our own internal-consistency numbers will not mean what
they look like.

*Second:* PMID 41604623 is a **live 2026 competitor-adjacent validation study** doing
mobile facial capture for aesthetics trials against VISIA-CR, which no axis surfaced. Two
things follow: our competitor coverage is less complete than the corpus assumed (hence the
downgrade in §4), and the ecosystem sweep's finding that **no maintained JS/WASM BRISQUE
port exists** is now a concrete, named gap between us and a shipped comparator's methodology.

*First and most important:* **the high-friction clinical ceiling does not publish its own
test-retest either.** The anatomy axis framed Canfield VECTRA-class systems as "the
high-friction/high-accuracy ceiling the product is implicitly benchmarked against." That
framing is wrong in a useful way. The ceiling is uncharacterised. Nobody — not the CV
literature, not the avatar literature, not the biometrics benchmarks, not the $100k clinical
booth — publishes the number this product lives on. That converts §2.3 from a criticism of
CV culture into a structural fact about the entire field, and it converts our own
test-retest study from *catching up* into *the first published number of its kind.*

### 5.8 Accessible capture — a fourth independent arrival at quality gating, and a new axis

`[papers, via Europe PMC REST, abstract-level, 2026-08-28]`

- **Hong J, Gandhi J, Mensah EE et al. (2022),** ASSETS, PMID 36916963. Remote study with 12
  blind participants training object recognisers; the authors "engineered real-time
  descriptors indicating whether objects are cropped, too small, or if hands/blur are
  present."
- **Hong J, Kacorri H (2024),** ASSETS, PMID 40028444. 12 blind and low-vision participants;
  users "varied viewpoints, backgrounds, and object sizes in their images to avoid and
  overcome errors."
- **Hong J, Coughlan JM (2023, 2024),** PMID 38528939 / 41346452: "precise camera aiming" as
  the named core difficulty; VR training to build camera-aiming skill.

**Two consequences.**

1. **Convergence.** This is a fourth independent field arriving at real-time, pre-capture,
   component-wise quality feedback (§2.4), and it arrived from accessibility rather than
   from measurement. When biometrics standards bodies, classical signal processing, document
   capture SDKs, and assistive-technology HCI all build the same primitive, the primitive is
   correct. Build it early; it is upstream of everything.
2. **A new axis on the capture atlas.** The anatomy axis established *reachability* — which
   regions your arms cannot photograph — as a hard wall and a needed product artefact. This
   literature establishes an orthogonal one: **ability**. Precise camera aiming is a motor
   and visual skill, and a capture protocol that assumes it excludes users with tremor,
   low vision, limited range of motion, or one usable hand. The corpus contains exactly one
   hit for "accessibility" and it is a false positive. The reachability atlas should be a
   **reachability-and-ability atlas**, and self-capture assistance (audio guidance, auto-
   trigger on satisfied constraints, tolerance-widening with an honest uncertainty cost) is
   the same engineering as the quality gate, aimed at a wider population.

### 5.9 The enrolment-length curve, from the one field that measured it

The personalisation axis named this its single highest-value gap: "the enrolment-length vs
benefit curve — seconds of enrolment against WER reduction — which is exactly the curve the
protocol-ladder economics section currently estimates rather than knows."

**Weninger F, Andrés-Ferrer J, Li X, Zhan P (2019),** *Listen, Attend, Spell and Adapt:
Speaker Adapted Sequence-to-Sequence ASR*, arXiv:1907.04916. `[paper, via arXiv API,
abstract-level, 2026-08-28]` Adaptation data up to 20 hours per speaker; **"the WER of the
seq2seq model decreases log-linearly with the amount of adaptation data."** Corroborating:
Swietojanski, Li & Renals (2016), arXiv:1601.02828, "Learning Hidden Unit Contributions",
5–23% relative WER reduction across varying adaptation-data amounts.

**Log-linear is the answer, and it is decisive.** Constant increment per doubling means:
(a) personalisation's benefit is real but never dramatic, corroborating §3.2's demotion from
accuracy to comparability; (b) there is no cliff to reach and no point in a heroic enrolment
session; (c) the correct enrolment budget is derived by extending it until the marginal
increment falls below the *perceptibility* threshold (§1 item 7), which is a computable
number once the D-study exists. This retires a named top-priority gap and bounds §3.1's
front-loaded friction proposal with an actual functional form.

### 5.10 What I would search next, and could not

In priority order, with the route that failed:

1. **EFLM Biological Variation Database** — within-subject CV per measurand, the RCV
   variant, the index-of-individuality thresholds, and licensing. `biologicalvariation.eu`
   returned HTTP 403 to two prior axes; needs a real browser session. **Without a
   within-subject CV, every trend the product displays is uninterpretable.** Still the
   single highest-value unfetched source in the whole programme.
2. **Within-subject biological variation of anthropometric measures** (weight, waist, limb
   girths) — searched by a prior axis and not found; likely indexed as "diurnal variation",
   "day-to-day variability", "hydration effects on circumference". This blocks a real RCV
   for body metrics specifically.
3. **Geodetic deformation analysis** — congruency testing, S-transformation, datum defect,
   free network adjustment. Confirmed *absent* from arXiv and Europe PMC by a prior axis, so
   the route is ISPRS Archives, Journal of Applied Geodesy, Photogrammetric Record, FIG
   proceedings, and the Pelzer/Niemeier/Caspary books. It is the only field that formalises
   "the datum points may themselves have moved", which is our exact problem.
4. **Forward citations of Reuter et al. 2012 and Freeborough & Fox 1997** — 25+ years of
   precision-longitudinal methodology *with published SDC/SEM figures*. Semantic Scholar
   returned HTTP 429 and zero citation-graph traversal has been done in this entire
   programme. Highest yield per hour available.
5. **CENT and SCRIBE primary articles** (§5.4), and randomisation-test software for
   multiple-baseline designs.
6. **Cosmetic-claim substantiation protocols** — Antera 3D, PRIMOS, DermaTOP, Visioscan,
   Cutometer/Corneometer/Tewameter, EEMCO guideline CVs. §5.7 shows VISIA itself is a dead
   end for reliability numbers; the EEMCO guidelines are the likelier source.
7. **USENIX SOUPS / IEEE S&P on E2EE key-loss rates** — arXiv returned literally zero, so
   the venue matters. We need a base rate for "user loses everything" before choosing a
   recovery design.
8. **Patent freedom-to-operate**, never started: ARANZ, Canfield, Dental Monitoring, and
   US 10,555,697 / US 12,014,484 (DIC applied to skin strain) before any DIC-on-skin work.
9. **PMID 41604623 full text** — the closest thing to a direct competitor's published
   capture methodology found anywhere in this programme.

---

## 6. The eight differentiators, adjudicated

The brief does not enumerate them, so I derive them from the product statement and rule on
each. **Survives / survives-reworded / does not survive.**

| # | Claimed differentiator | Verdict | Why |
|---|---|---|---|
| 1 | **Question-conditioned compilation** — infer the target and metric from natural language rather than offering fixed scanner modes | **Does not survive as stated** | The mechanism is prior art with a CVPR 2023 best paper (VisProg), a stable web platform API (Chrome 148 constrained decoding), and a 20-year production analogue (CellProfiler). Worse, the questions axis shows the *interface* is wrong for the flagship example: tapping the patch beats parsing the sentence, and 31.4% of the corpus needs clarification that is cheaper as two taps than as dialogue. **What survives is the layer underneath:** the human-body address space and the frozen, versioned, replayable measurement contract. Relocate the claim there or drop it. |
| 2 | **Universality** — any observable target, one system | **Does not survive** | Three independent reinventions (CellProfiler, QuPath, PlantCV) show the same empirical result: *the measurement algebra generalises; segmentation never does.* Every shipped analogue pairs a generic measurement library with per-assay hand-tuned identification. Add the hard walls: 15.7% of the question corpus is not self-photographable at any friction level, ability constraints narrow it further (§5.8), and MIG/DIS-class targets make longitudinal registration a category error by construction. The honest claim is **"an extensible measurement algebra over an explicitly bounded, honestly-refused target set"** — which is a better product than false universality, because refusal is the hardest thing for a competitor to copy. |
| 3 | **Longitudinal registration against the same physical target** | **Survives — and is the core of the product** | But it is currently *unimplemented at the schema level* (no target identity, §1 item 1), it is where the accuracy budget lives (`BODY.md` §7.4 says so), lesion matching across visits is still an open 2026 research problem, and no global-registration stage precedes the local refinement. Survives as the right bet; does not yet survive as a capability. |
| 4 | **Per-measurement uncertainty estimation** | **Survives — with the strongest evidential support of any claim here** | Four axes converged independently on the same stack (G-theory → D-study, RCV, per-user LSC, event-vs-trend, sequential/anytime-valid testing). Two caveats that change its shape: a single scalar CV per metric is a lie (M3C2/GCD make the detection limit spatially variable by design, and it is worst at silhouettes and creases — precisely where change is), and we have the framework with none of the parameters (§4, statistics row). |
| 5 | **Trend reporting** ("is it improving?") | **Survives only reworded** | For roughly half the demand the correct compile target is an *experiment*, not a measurement (§5.4), and the dominant failure is not measurement error but informative observation times plus regression to the mean — users start at their worst and photograph more when they think they are improving, against acne vehicle arms showing up to 51.2% lesion reduction. A perfectly repeatable measurement on a badly-designed observation schedule is still a wrong answer. Reword to: **an anytime-valid verdict from {not yet enough data / improving / worsening / no change detectable}, gated on perceptibility as well as significance, never from a baseline of one.** The "we'll know by ~date X" estimate that falls out of a D-study crossed with a sequential test is a genuinely differentiated feature and nobody ships it. |
| 6 | **Fully on-device, no egress, encrypted at rest** | **Survives, and strengthens under legal scrutiny — but is not free, and is currently undermined by §5.1** | The privacy persona's statutory analysis (BIPA-style laws triggering on derived geometry, Washington MHMD, EU AI Act applicable this month, compelled-passcode doctrine) makes this *more* valuable than the architecture doc claims. Three qualifications: it forfeits the entire external evidence base (§3.7); "on-device ML SDK" ≠ egress-free (model downloads and telemetry sit below the JS guard); and the threat model has no row for the coercive intimate partner with legitimate device access, which is the adversary most statistically relevant to a body-imagery app. And it is worth nothing if the data is evicted (§5.1). |
| 7 | **Low capture friction** — monocular, seconds, passive calibration, no special hardware | **Survives reworded, as a non-uniform budget** | "The clinical numbers come from the protocol, not the algorithm" is a real constraint, not a rebuttal (§3.1). Reword to: **friction is front-loaded and bounded, and every unit removed from the daily loop is paid back with a named compensating mechanism.** The mechanisms are enumerated and mostly cheap (§2.1, §2.2, §2.4, rephotography guidance). The enrolment budget's size is now derivable rather than guessable (§5.9). Supporting evidence for the friction-first instinct: Naked Labs shut down; automated monocular RULA/REBA ergonomic scoring is already commercially trusted in a liability-sensitive domain. |
| 8 | **Personalisation as a multiplier** | **Survives only reworded — and the rewording is an improvement** | The accuracy claim is not supported by the evidence (§3.2); the *stability/comparability* claim is strongly supported by FreeSurfer's longitudinal stream and by the entire existence of calibration transfer as a discipline. Returns are log-linear (§5.9). And it carries a landmine: personalisation done wrong is test-time adaptation, which absorbs the signal, and personalisation done naively is circular analysis, which invents it. **"Personalisation makes measurements comparable across time"** is the honest, defensible, and sufficient claim. |

**Score: 3 survive (3, 4, 6), 3 survive reworded (5, 7, 8), 2 do not survive as stated
(1, 2).** The two that fail are the two in the product's own one-line description. That is
not fatal — what replaces them (a bounded target set with honest refusal, riding on a
target address space and a frozen measurement contract) is more defensible and harder to
copy than "universal" and "question-conditioned" ever were. But the pitch has to change,
and it should change before more engineering is aimed at the version that doesn't survive.

---

## 7. Where the remaining research risk actually is

Not evenly spread. In order:

1. **Radiometric/ISP provenance.** The lowest-saturation area, opened by one persona, where
   a targeted search found no literature at all. It is also the mechanism most likely to
   produce a phantom trend, and it is invisible from every other layer.
2. **Registration.** The accuracy budget lives here by the body dossier's own admission, the
   state of the art on the flagship capability is an open 2026 research problem, and three
   named veins (geodetic deformation analysis, varifolds, forward citations of Reuter 2012)
   are confirmed to exist and confirmed unread.
3. **Statistical parameters.** We have four axes' worth of framework and zero within-subject
   biological-variation coefficients. One 403-blocked database stands between us and an
   interpretable trend.
4. **The four brand-new low-saturation areas this pass opened** — durability, readout human
   factors, adherence economics, and reactivity/safety — none of which is a research problem
   so much as an unowned one. They are cheap. That is exactly why they will be skipped.
5. **The two unowned persona findings** — geometry validity (mitigated by deprioritising 3D,
   not solved) and statistical independence at the seams (zero cost to state, real cost to
   enforce, nobody assigned).

And the standing risk the metrology persona named better than I can: this workspace can
produce an outstanding bibliography and still ship a product that lies about what it can
see. **There is no gate anywhere in this project — no code, no CI check — that compares a
user-facing sentence against the uncertainty its own dossier says is available.** Building
that gate is worth more than the next ten dossiers, and it is the natural home for the
perceptibility threshold (§1 item 7), the no-baseline-of-one invariant (§5.4), the
provenance fields (§1 item 3), and the readout-encoding evidence (§5.6). It is the one piece
of infrastructure that turns findings into commits.
