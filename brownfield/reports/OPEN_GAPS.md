# Open gaps — what remains unsolved after brownfielding everything

**Written:** 2026-08-28. **Repo state:** `main` @ `c1942fe`.
**Sibling:** `BROWNFIELD_LEVERAGE_MAP.md` — what can be reused. This document is its
complement: the 45% of the build and the ~85% of the risk that no existing technology covers.
**Inputs:** the full corpus at `../` — 13 capability dossiers, 11 expansion axes, 6 personas,
8 gap-fill passes, the adjudicating synthesis at
`../expansion/MISSING_CATEGORIES_AND_SATURATION.md`, and `src/`.

Ranked by whether the gap blocks the product, not by how interesting it is. Every entry states
four things: **what is missing**, **why existing technology does not cover it**, **what it
takes to close**, and **research or engineering**. "Research" means the answer is not known to
anyone. "Engineering" means the answer is known and nobody has done the work — which in this
corpus is far more often the case, and is the more damning of the two.

---

## 1. The one-page verdict

**The product's central quality metric is one that its entire upstream supply chain declines
to measure.** Eight or more independent directions — body, depth, capture, compiler,
segmentation, the biomechanics persona (OpenCap), the personalisation axis (seven few-shot
avatar papers), the privacy persona (NIST FRVT), and the vendor re-sweep (Canfield VISIA) —
each discovered, without coordination, that nobody publishes test-retest repeatability. The
$100k clinical booth the product is implicitly benchmarked against does not publish it either;
of five 2026 papers using VISIA as a reference, **none reports VISIA's own reliability**.
DXOMARK measures exposure and white-balance repeatability internally, shoots every scene ≥5
times, and publishes no numbers.

There is no number to look up, at any friction level, at any price. That converts the finding
from a criticism of computer-vision culture into a structural fact about every adjacent field,
and it converts our own test-retest study from *catching up* into **the first published number
of its kind**. It is also the reason this document has a Tier 0 with a single dominant entry:
almost every other gap is either downstream of that number or cheap by comparison.

The second thing to hold: **most of the Tier 0 and Tier 1 gaps are engineering, not research.**
The corpus's own hardest criticism, from the metrology persona, is that this workspace can
produce an outstanding bibliography and still ship a product that lies about what it can see —
and it names the proof: `src/domain/readout.ts` asserts *"Waist is down 0.4 cm a week over the
last three weeks"* from a 21-day OLS slope with t ≈ 1.14, p ≈ 0.27, while the repo contains its
own derivation of the fix. The gap is not knowledge. It is the absence of any gate that turns a
finding into a commit.

---

## 2. The eight differentiators, and what each one still needs

The adjudication is settled (`../expansion/MISSING_CATEGORIES_AND_SATURATION.md` §6:
**3 survive, 3 survive reworded, 2 do not survive**). What that document does not do is map
each verdict onto the specific residual that has to be closed for it to become true. That
mapping is the spine of everything below.

| # | Differentiator | Verdict | The residual that decides it | Gap |
|---|---|---|---|---|
| 1 | Question-conditioned compilation | **Dead as stated** | The mechanism is prior art with a CVPR best paper and a stable web API. What survives is the layer beneath: the body address space and the frozen contract — neither of which exists in any prior art *or* in `src/` | **G-2** |
| 2 | Universality | **Dead** | Three independent reinventions prove the measurement algebra generalises and segmentation never does. Plus hard walls: 15.7% of demand is not self-photographable at any friction, and MIG/DIS-class targets make individual-feature registration a category error | **G-2**, **G-12** |
| 3 | Longitudinal registration against the same physical target | **Survives — is the product** | Unimplemented at the schema level, and the entire published across-weeks evidence base is 34 lesions in 3 subjects | **G-1**, **G-2** |
| 4 | Per-measurement uncertainty | **Survives, strongest support** | Four axes converged on the framework. Zero of the parameters exist. And a single scalar CV per metric is a lie — the detection limit is spatially variable by construction, and worst at silhouettes and creases, precisely where change is | **G-0**, **G-4** |
| 5 | Trend reporting | **Survives reworded** | Reword to an anytime-valid verdict from {not yet enough data / improving / worsening / no change detectable}, gated on perceptibility as well as significance, never from a baseline of one. The dominant failure is not measurement error but informative observation times and regression to the mean | **G-0**, **G-11**, **G-13** |
| 6 | Fully on-device, no egress, encrypted at rest | **Survives, strengthens under legal scrutiny** | Worth nothing if the data is evicted. Also forfeits the entire external evidence base, and "on-device ML SDK" ≠ egress-free | **G-5**, **G-17** |
| 7 | Low capture friction | **Survives reworded** | Friction is front-loaded and bounded; every unit removed from the daily loop is paid back with a named compensating mechanism. The enrolment budget's *size* is now derivable (log-linear returns) rather than guessable | **G-6**, **G-11** |
| 8 | Personalisation as a multiplier | **Survives reworded** | Not accuracy — comparability. Returns are log-linear. Carries two landmines: done wrong it is test-time adaptation, which absorbs the signal; done naively it is circular analysis, which invents it | **G-9** |

**The two that died are the two in the product's one-line description.** What replaces them —
a bounded target set with honest refusal, riding on a target address space and a frozen
measurement contract — is more defensible and harder to copy than "universal" and
"question-conditioned" ever were, because refusal requires having measured your own
repeatability, which is the number nobody in any field has.

---

## 3. Tier 0 — blocks the product

Five gaps. Nothing ships honestly until these are closed or explicitly declared open in the
product's own copy.

### G-0. No test-retest number exists for anything, anywhere, including the reference instrument

**What is missing.** `s_w`, TEM, SEM, SDC/MDC, and the repeatability coefficient for every
metric the product computes, under the capture regime the product actually uses. Not one
number. `../capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md` §7 item 1 states it
plainly: no σ in its own table is measured on our pipeline, and the face-metric σ values are
`[inference]` placeholders that *"should be treated as fiction until measured."*

**Why existing technology does not cover it.** This is the most saturated finding in the
corpus and it is an absence:

- `../capabilities/body/BODY.md` §7: not SHAPY, not BMnet, not SAM 3D Body, not Anny, not MHR,
  not GEM, not NLF.
- `../capabilities/depth/DEPTH_AND_GEOMETRY.md` §7: all ten depth models.
- `../capabilities/segmentation/SEGMENTATION_AND_CORRESPONDENCE.md` §5: a systematic arXiv
  search for test-retest in body segmentation returned only medical imaging and one
  dairy-cattle paper. **Zero** RGB-photograph human external body measurement studies.
- `../capabilities/face/FACE.md` §7: none for 3DMM identity parameters, and none for MediaPipe
  Face Landmarker itself — the most-deployed face landmarker on earth ships without a
  stability spec.
- `../capabilities/compiler/MEASUREMENT_COMPILER.md` §7.2: no plan-level and no
  grounding-level test-retest number exists anywhere.
- The biomechanics persona: OpenCap, built by a top lab against marker-based ground truth,
  **explicitly declined to measure between-session repeatability** and assumed it instead.
- The vendor re-sweep: Canfield VISIA-CR, used as the reference in four of five retrieved 2026
  papers, reports none.
- The ISP gap-fill: DXOMARK scores exposure repeatability and white-balance repeatability,
  shoots each scene ≥5 times, and publishes no numbers.

And there is no dataset to compute it from. `../datasets/DATASETS_AND_BENCHMARKS.md` §10: no
public dataset answers the longitudinal-sensitivity question for any of the five regions in
scope. Every set is single-session.

**What it takes to close.** The design is already specified and it is small:
**≥30 subjects × ≥5 within-session repeats × ≥2 same-day sessions with full repositioning**,
plus a cross-day arm. Compute per metric: TEM = √(Σd²/2n), SEM, SDC₉₅ = 1.96·√2·SEM, and the
%TEM against the metric's own scale. Two disciplines to import at zero cost: ISAK's TEM
methodology (treating *the measurer* — here, the user — as part of the instrument) and
COSMIN's reliability/measurement-error taxonomy. Two arms that must be run and are usually
skipped: a **cross-day** arm (same-day repeats understate σ by excluding diurnal and
protocol-drift terms) and a **reconciliation** arm — the metrology persona's M4 — requiring the
Monte-Carlo jitter budget and the empirical probe to agree within ~2×, because a deep net's
sensitivity to real-world nuisance is not guaranteed smooth and a synthetic jitter budget
explores only the axes someone chose.

One partial escape exists and should be taken in parallel: **Velsink's minimal detectable
deformation** yields a smallest-detectable-change at *design* time from capture geometry alone,
with no pilot data (`../expansion/gapfill/DEFORMATION_ANALYSIS_AND_CITATION_CHAINS.md`). It
does not replace the probe — it needs a landmark/segmentation noise model as input — but it is
the only route found anywhere to a defensible refusal criterion before the probe reports.

**Research or engineering.** **Engineering.** The methodology is 40 years old and free. Nobody
has pointed it at this instrument. Weeks, not quarters. This is the first thing to build.

### G-1. Cross-session re-localisation of the same physical target from casual monocular photos

**What is missing.** The millimetre error of putting the measuring plane, the ROI, or the
tapped patch back on the same anatomy weeks later, from ordinary phone photos. Not a bad
number — *literally no number*.

**Why existing technology does not cover it.** The evidence base, in full:

| Setting | Result |
|---|---|
| 46-pod studio rig, two poses, **same session**, template flow | 4.9 mm mean, 89.9% within 10 mm |
| Same rig, SMPL-NICP coarse only | 16.2 mm, 30.9% within 10 mm |
| Same rig, functional-map embedding | 31.6 mm, 12% within 10 mm |
| 60-camera rig, **genuine 15-day intervals**, n=3 subjects, 34 lesions | 94% (32/34) t1→t2, then **70% (24/34)** t2→t3 |
| **Casual monocular photos, weeks apart** | **No published figure exists** |

The 94%→70% collapse is the most important single data point in the corpus. Nothing about
three people changed materially in 15 days. What changed was reflections in the images and one
unusual pose. That is ε(t) moving with nuisance — the fatal case — observed in the wild, on
studio hardware, at 15-day spacing.

Three structural blockers sit under it. **(a)** Zero-shot semantic correspondence tops out at
PCK@0.1 = 65.4 on SPair-71k, which for a cropped forearm (~30 cm bbox) means roughly two-thirds
of points within about **three centimetres** — larger than most things the product measures.
**(b)** The only route with demonstrated millimetre performance keys on pigmented lesions, and
the "no lesion in the patch" case has no evidence and no plan. **(c)** No licence-clean
canonical body surface exists: SMPL topology is the de facto coordinate system *and* is
non-commercial with a viral training clause, and four separate candidates depend on it
silently. DensePose — the single most conceptually correct primitive — is frozen since March
2021 and its error has never been expressed in centimetres, because GPS/GPSm are
kernel-weighted similarity scores in units that do not convert.

**What it takes to close.** Split into a measurement and a build.

*Measurement (engineering, weeks):* the same probe as G-0 with a physically marked point —
measure the displacement distribution in millimetres of body surface across sessions, for face,
torso and limb, with and without a lesion anchor. This is a novel contribution and needs no new
algorithm, just discipline and a phone.

*Build (research + engineering, quarters):* the corpus's recommended architecture is
per-user unbiased template (never scan-to-previous, which demonstrably manufactures significant
spurious change at p < 0.001) → global registration → regularised local refinement → per-target
uncertainty. Two corrections this pass adds. First, use **landmark-based** global registration
(Umeyama + RANSAC/max-clique over MediaPipe landmarks, ~100–200 lines, browser-capable) rather
than descriptor-based TEASER++/FGR — those assume distinctive geometric keypoints, and bare
skin has none; TEASER's own authors name keypoint quality as the binding constraint even on
textured indoor scenes. Second, **measure a patch, not a point**: Lague's 1.41 mm per-point
noise becomes a 0.33 mm detection limit purely by averaging over ~100 points in a
normal-oriented cylinder. Cheapest large win available.

And the cheapest fix of all, available today in `src/analysis/body.ts`: **define measurement
bands from anatomical landmarks rather than from fractions of subject pixel height.** Diurnal
stature loss of 17.9 mm on a 1,750 mm subject migrates a height-fraction waist band ~17 mm
along the torso between morning and evening, with no bodily change whatsoever. Add heel-pad
compression (up to 8.9 mm, equilibrating over ~82 s of standing) and any camera-distance change
and the band position is the dominant error term, not the width measurement.

**Research or engineering.** **Both, and the split matters.** Measuring the error is
engineering and should start now. Reducing it below the biological signal is a research problem
that is still open in 2026 in the literature that cares about it most.

### G-2. The target address space — identity, stationarity typing, and provenance — does not exist

**What is missing.** Three fields in the data model and one artefact in the world.

*In `src/`:* `Scan` carries `confidence` and `lightDelta` and **no device model, no OS version,
no app version, no model-weights hash, no measurand version, and no target identity.**
`Scan.values` is `Partial<Record<MetricId, number>>` over a flat 13-string enum with
`Unit = 'cm' | 'percent' | 'count' | 'index' | 'ratio'` — a shape that cannot express a
target-anchored, scale-provenanced, uncertainty-bearing measurand. `'index'` and `'ratio'` are
not units; they are admissions that the measurand was never defined, and UCUM would force that
admission at compile time.

*In the world:* a canonical, dense, named, cross-session-stable human-body topology with a
phrase→address catalogue.

**Why existing technology does not cover it.** Three independent directions converged on the
same conclusion — the algebra axis via DICOM (which solved this in the 1990s by minting a UID
for the *target*, separate from the measurement and the image, and making Algorithm
Identification part of the measurement's identity), the questions axis via stationarity typing
(registration strategy is *fully determined* by a target's class and nothing else: a mole is
re-findable, a hive is not, hair density has no individual identity — and 21 corpus questions
are DIS-class, where matching individual features is a category error that produces confident
nonsense), and the metrology persona by reading `src/domain/types.ts`.

For the address space itself, the prior art is genuinely empty rather than merely inadequate:
PACO excludes humans; Partonomy excludes humans; human-parsing datasets are ~20 coarse classes
and cannot address "under the left eye"; best-in-world steerable pointing is Molmo at **39.0
versus human 86.3**. **No human-body-part grounding benchmark exists.** Nothing in VisProg,
ViperGPT, CellProfiler-driven-by-an-LLM, or any tool-calling API has a concept of *the same
physical target across time*.

There is also a measurand problem hiding inside this one. "Waist circumference" is at least
four different measurands wearing one name — WHO STEPS at the midpoint between lowest rib and
iliac crest, NHANES at the top of the iliac crest, ISAK at a third landmark, and "narrowest
point of the torso" (what a height-fraction band effectively is) at a fourth, purely geometric,
definition. These do not differ by a constant: the four standard sites shift apparent obesity
prevalence by 23–55%. Geodesy has the right name for this — they are four **S-bases** for the
same quantity, and "did it move" is undefined until you name the reference frame.

**What it takes to close.**

*Days, and it should happen this week:* add `targetId`, `stationarityClass`,
`measurandVersion`, `deviceModel`, `osBuild`, `appVersion`, `physicalCamera`, `weightsHash`,
`achievedControlTier`, and the locks *read back after capture rather than assumed*. Treat any
change in any of them as a mandatory recalibration event with an explicit user-facing series
break. Every day of delay adds a row that has to be backfilled, and three separately-proposed
drift-detection designs are unimplementable until these exist.

*Days per metric:* freeze and version the measurand — which landmarks, cited to a named
protocol — and add an S-basis field. One auditable document per metric containing frozen
measurand + capture protocol + current `s_w`/MDC₉₅ + an explicit traceability statement
("comparable only to this user's own past captures on unchanged hardware and software; not
traceable to any external reference; do not compare to a tape measure, a clinician, or another
app"). That single document does triple duty: traceability, measurand freeze, and the
"documented measurement procedure" a conformity-assessment reviewer asks for first.

*Quarters:* the address space and its phrase→address catalogue, plus the grounding benchmark
that does not exist. Falsifiable acceptance test, already specified: re-address the same target
across 20 re-captures; if the addressed region's centroid wanders more than the region's own
extent, the moat is fake and the product reduces to coarse body metrics.

**Research or engineering.** **The schema is engineering and is days. The address space is
research and is quarters.** Conflating them is how this gap stays open — the cheap half gates
four capability areas and nobody has done it.

### G-3. Radiometric and ISP provenance — the lowest-saturation area in the product

**What is missing.** Any knowledge of whether the pixel measured today was produced by the same
function of scene radiance as the pixel measured last month, plus a way to detect when it was
not.

**Why existing technology does not cover it.** This is the corpus's own
highest-uncertainty area, and a targeted search found **no study at all** on HDR, fusion,
auto-WB or beauty-mode bias in quantitative clinical imaging. Four hard results:

1. **The browser ceiling is normative, not a roadmap gap.** W3C Media Capture and Streams
   explicitly declines to define a canonical binary form for track data; the Image Capture
   API's `PhotoSettings` exposes only `redEyeReduction`, `imageHeight`, `imageWidth`,
   `fillLightMode`. No RAW on the web, on any OS, ever, by design. On iOS Safari there is
   *zero* photometric control — `getCapabilities` omits even zoom and torch in WKWebView. So
   flash/no-flash differencing on browser JPEGs is theatre: the data is non-linear and the
   exposure is not locked.
2. **"Lock AE/AWB" locks the wrong layer.** Custom exposure freezes sensor gain, ISO and WB
   gains. It does not freeze the local tone-mapping curve or the multi-frame fusion decision,
   which sit downstream of that control surface entirely and are keyed off *scene semantics* —
   detected motion, detected faces, detected texture density. An error term that moves with
   scene semantics is a superset of one that moves with pose and lighting.
3. **RAW does not mean raw.** ProRAW's design is to *keep* the computational-photography
   decisions: Deep Fusion's per-pixel blend and Smart HDR's local tone curve are baked into the
   DNG's pixel values. It is also Pro-model-only and incompatible with Portrait mode — the
   segmentation-heavy captures we most want are exactly the mode it refuses to run under.
4. **The in-frame card is necessary and not sufficient, and the naive version is also
   theatre.** Uncalibrated smartphone-vs-DSLR facial skin colour across 965 subjects: mean
   ΔE00 **10.63**, and no device pair achieved ΔE < 2. A global linear CCM with an in-frame
   reference leaves **3.46–4.14**; region-specific CCM with a *co-located* reference reaches
   2.23–2.68, against a ΔE < 2 clinical line. Two independent domains agree the linear CCM
   removes **61–74%** of the nuisance. Budget two-thirds, not elimination. And the reference
   must never be skin or an intra-face ratio: three granted patents describe AWB using facial
   skin, eyeball white and teeth as the illuminant reference, and Pixel "Frequent Faces"
   *learns* white balance from the user's most-photographed faces — a per-user, time-varying
   transform that partially cancels the exact signal being measured.

**What is genuinely unknown, and not to anyone:** session-to-session photometric repeatability
of a fixed reference patch on a fixed phone in a real home over weeks. The answer lies
somewhere between the dentistry floor (ΔE00 ~0.5 across days, rigid flat target, purpose-built
iOS app) and uncontrolled inter-device (~10). Nobody has measured it. Nor has anyone published
a before/after measurement of an OS update changing photometric output — none found from any
search vocabulary, only anecdote.

**What it takes to close.**

*Engineering, weeks:* fork the architecture by platform tier and say so honestly. Tier 0
browser PWA = in-frame card + global CCM with an uncontrolled ISP in front of it. Tier 2 native
iOS = single *physical* `AVCaptureDevice` (never `.builtInTripleCamera` — Apple documents that
locks break on camera hand-off), `lockForConfiguration`, `.custom` exposure, and critically
`photoQualityPrioritization = .speed`, which Apple's own header says is required for ISO and
exposure duration to be honoured; then Constant Color **or** Bayer RAW, never both, and never
mixed within one trend line. Tier 2 Android = Camera2 `MANUAL_SENSOR` + `MANUAL_POST_PROCESSING`
+ RAW where present, with `TONEMAP_MODE=GAMMA_VALUE`, `EDGE_MODE=OFF`, `NOISE_REDUCTION_MODE=OFF`,
`CONTROL_SCENE_MODE=DISABLED`. Gate on file size: some Android drivers silently degrade
`takePhoto()` to a grabbed video frame (~30 KB vs >200 KB), mixing two ISP paths into one
series.

*Novel and high-value, and nobody has done it:* **use the reference patch's own trajectory as
an ISP-change detector.** The patch is physically constant, so any unexplained step in its
measured value is an OS update, a camera hand-off, or a new learned prior. Changepoint-detect
on the reference series and *segment* the user's trend at the step rather than reporting
through it. This is the only defence found anywhere against silent OS-update photometric drift,
it falls out free from the repeatability experiment, and it is publishable in its own right.

*Free win, take it:* fit the transform per (user × device × reference card) continuously from
the user's own history rather than as a factory constant. The anaemia literature shows ~2.6×
error reduction from exactly this (±2.4 g/dL generic → ±0.92 g/dL personalised), and a
longitudinal product gets it by construction.

**Research or engineering.** **Research on the magnitudes, engineering on the provenance
record.** The provenance record costs days and is a prerequisite for the research.

### G-4. Within-subject biological variation — the parameters do not exist and cannot be looked up

**What is missing.** CV_I (within-subject biological variation) and CV_A (analytical variation)
for every measurand the product tracks. Without a within-subject CV, the Reference Change Value
cannot be computed, and **every trend the product displays is uninterpretable** — because a
waist that moves 1.5 cm morning-to-evening is neither measurement error nor progress.

**Why existing technology does not cover it.** The EFLM/Westgard biological-variation databases
have now been *confirmed* to contain **zero** anthropometric or skin-colour measurands — a real
negative from a site-restricted search, not the earlier HTTP 403. So every CV pair has to be
assembled by hand from heterogeneous non-BV literatures, and for the two measures the product
cares most about there is nothing at all:

- Erythema/melanin index day-to-day CV on a fixed skin site: **no published data found across
  five independent search angles**, clinical reference instruments included.
- Day-to-day CV for lesion *counting* (as opposed to categorical severity grading): unstudied
  anywhere, not merely unstudied by us.
- Phototrichogram hair counts on a fixed site: none.
- Periorbital puffiness diurnal amplitude, by any instrument: none.
- Postprandial waist magnitude: mechanism confirmed real across two independent passes, size
  never published anywhere.

What *can* be borrowed is fragmentary and comes with a warning. Intra-observer circumference
TEM 0.09–1.24 cm from kinanthropometry — and note that ISAK's own "acceptable" %TEM targets of
5%/7.5% imply ~4.3/6.4 cm on an 85 cm waist, **3–10× looser than what skilled measurers
actually achieve**, so anchor to achieved TEM, never to the acceptance threshold. Optoelectronic
leg-volume CV_A 0.5–0.7% same-day, rising to 1.3% over three weeks. Overnight
neck-circumference shift: mean +0.20 cm with SD **1.71 cm** — the between-subject spread exceeds
the population mean, which is the decisive argument against subtracting literature offsets as
fixed constants.

Two confounds are large enough to fabricate a trend on their own and belong in the compiler as
named refusals: eccentric-exercise elbow-flexor volume rises **+26.1%** at day 4, and arm
circumference by >20 mm at day 4–5 — 4–20× the monthly hypertrophy signal being tracked. Acne
vehicle arms alone show **23–51.2%** inflammatory-lesion reduction, which is the de facto floor
for any minimum interesting difference and cannot be beaten with more captures.

**What it takes to close.** Per-user, from the user's own history, via the same probe as G-0
extended over weeks — plus explicit capture-time covariates (time since waking, time of day,
recent training, cycle phase where offered) and **cosinor rhythmometry** to trend the MESOR
(the rhythm-adjusted mean) rather than the raw oscillating value. Trending raw
morning-vs-evening measurements is trending the acrophase, not the level.

**Research or engineering.** **Engineering with a research by-product.** The measurement is
routine; the numbers would be novel. Nobody has measured the lag-1 autocorrelation of daily
body-measurement residuals in a free-living adult either, and the required-N answer changes by
60% across the plausible range of ρ ∈ {0, 0.3, 0.6}.

### G-5. Data durability — the product currently stores its only asset in an evictable bucket

**What is missing.** Persistence, backup, export, and a recovery path. `grep -rn
"persist\|navigator.storage" src/` returns three unrelated hits; `navigator.storage.persist()`
is never called. `grep -ril` for "backup", "key escrow", "recovery code", "data portability"
across the entire corpus returned zero files before this pass.

**Why existing technology does not cover it.** It does — that is what makes this the worst
entry in the document. Safari deletes *all* script-writable storage (IndexedDB, LocalStorage,
Media keys, SessionStorage, Service Worker registrations and cache) after seven days of Safari
use without user interaction on the site. Best-effort origins are additionally evicted LRU
under storage pressure. A multi-year encrypted capture history is sitting in that bucket.

And the corpus's own planned fix is insufficient. WebKit bug **209563** (status NEW, last
activity 2025-07-24) contains both an on-the-record WebKit engineer confirming that
Home-Screen-installed web apps are exempt from the 7-day wipe, *and* a separate, still-open
report (comment 12, 2023-10-27) that `navigator.storage.persist()` does **not** reliably stop
the wipe in a plain Safari tab. Home Screen installation, not `persist()`, is the only
source-confirmed mitigation.

**What it takes to close — 1 to 3 days, in order.**

1. Make Home-Screen / Add-to-Home-Screen installation a **hard onboarding gate**, explained in
   durability terms rather than engagement terms. Call `persist()` in addition as
   defence-in-depth and store the granted/denied result as first-class app state, not a console
   log.
2. Instrument `navigator.storage.estimate()` and warn before LRU eviction can occur. Quota is
   not binding at weekly cadence (~3.9 GB over five years at 3 photos/session/5 MB) but is
   unmonitored, and a heavy-use upper bound reaches ~58 GB.
3. Encrypted export/import via `Blob` + `<a download>` + `<input type=file>` — works on every
   target including iOS Safari, unlike the File System Access API which does not exist there.
   This is also the GDPR data-portability answer and the future multi-device sync payload
   (move it by AirDrop, cable, or the user's own cloud drive; the append-only single-writer
   capture model does not need CRDT merge semantics).
4. A locally-generated recovery code at vault creation with a forced "where did you save it"
   acknowledgement, not a bare checkbox — only **14.8%** of E2EE users save a second copy, and
   ~12% falsely believe the provider can restore access.
5. State the unrecoverable-data scenarios explicitly in-product at vault creation.

Two constraints on the recovery design. Do **not** reach for biometric unlock as the convenient
answer — it regresses legal defensibility against compelled access. Offer WebAuthn PRF passkey
unlock only as a convenience layer over the passphrase, never as the sole key source, given
that Apple does not pass PRF extension data to external authenticators on iOS.

**Research or engineering.** **Pure engineering, days, and it is the only gap in this document
that can destroy the product silently and completely.**

---

## 4. Tier 1 — blocks a named capability

### G-6. Metric scale that survives a change of device, distance, or session

**What is missing.** A per-session scale anchor. `calibrationFrom()` computes `pixelsPerCm`
**once** from a single user-entered measurement, and every future session divides by that same
months-old constant.

**Why existing technology does not cover it.** Circumference is homogeneous of degree 1 in the
pixel→cm factor, so a 1% scale error is 0.85 cm on an 85 cm waist — passed through 1:1. A 5%
distance difference between session 1 and session 40 is trivially plausible for a handheld
bathroom capture, and it looks *exactly* like a 5% real change. Worse, the existing quality
gate cannot see it: `assessFrame`'s alignment score is silhouette-*shape*-based, so a subject
standing 5% farther away aligns near-perfectly against the ghost overlay while every derived
centimetre drifts. Every source in the literature that resolves scale does so with an external
anchor — BMnet uses height and weight *precisely because* fixed camera distance is "hard to
enforce in practice"; Anny-Fit uses metric depth. Nobody has solved monocular metric scale
without one. IPD-as-ruler fails on tens-of-percent population variance by age, sex and
ethnicity.

**What it takes to close.** Require the same known-object reference visible in-frame at *every*
capture and re-derive `pixelsPerCm` fresh each time. This converts "one calibration, trusted
forever" into "self-calibrating every session" and eliminates the failure mode entirely, at a
real but bounded UX cost. `US8428392B1` (reference object with non-negligible thickness,
homography from four point-pairs) lapsed for non-payment in 2017 and is free to use. On
LiDAR/TrueDepth hardware, cross-check the card against the sensor — no prior art was found
doing this, open-source or academic.

Two mitigations that reduce how much this matters. **97.7% of the question corpus is scale-free
or self-normalisable** — only four questions in 172 genuinely need metric scale, so scale
recovery should be a late optional module, not a foundation. And ratio metrics
(`shoulderWaistIndex`, `calfWaistIndex`) **cancel scale error exactly**, since it appears in
numerator and denominator — a real and currently unexploited advantage that should be stated in
the product.

**Research or engineering.** **Engineering, with an explicit friction trade to make in the
open.**

### G-7. No on-device estimator, and the in-browser thesis is unbenchmarked

**What is missing.** Any measured latency for anything above ~50 M parameters in a browser, and
any monocular body estimator that runs on-device at all.

**Why existing technology does not cover it.** `../capabilities/body/BODY.md` §4: *"BEST MOBILE
/ ON-DEVICE — Nothing off the shelf. This slot is genuinely empty and I will not fill it with a
guess."* Every estimator in the table is server-GPU. `transformers.js` lists SAM3 and DINOv3
support and ONNX exports exist on the Hub, but **no published in-browser benchmark was found
for any of them** — the entire client-side thesis rests on an unbenchmarked assumption. And
there is a live landmine: ONNX Runtime Web's WebGPU JSEP path shows severe CPU and memory
blow-up after inference completes on Safari/WebKit 26 (GitHub issue #26827), so WASM must be
the default and WebGPU an opportunistic upgrade behind a capability probe and a health check.
Usage-weighted WebGPU coverage of ~85.6% is misleading for a demographic skewing to older
budget Android — **WASM is the floor the product must be excellent on, not a legacy fallback.**

Also unresolved: whether Anny's LBS + blendshape evaluation can be ported to WebGPU/WASM
(probably yes, nobody has done it publicly), and none of PyTorch3D, nvdiffrast or Mitsuba 3
runs client-side, so any analysis-by-synthesis fitting loop either goes server-side (an egress
cost) or uses closed-form Bartoli-style Shape-from-Template solvers instead of autodiff. That
choice is currently ambiguous in the corpus and must be made explicitly.

**What it takes to close.** Benchmark, don't research: run SAM 2.1-tiny, MediaPipe
SelfieMulticlass and DINOv2 ViT-S in-browser on the real device fleet floor and publish the
numbers internally. Days.

**Research or engineering.** **Engineering, and it is a measurement nobody has published.**

### G-8. Geometry validity — unowned, and only mitigated rather than solved

**What is missing.** Four preconditions that every statistic in the corpus silently assumes:
the UV→physical distortion Jacobian, a global registration stage before local refinement,
watertight/manifold repair before any volume claim, and ARAP-style un-posing before
differencing.

**Why existing technology does not cover it.** It does — the tools exist and are already on the
ADOPT list for other reasons, which is what makes this an ownership gap rather than a
technology gap. libigl already ships ARAP and bounded biharmonic weights under a licence
already recorded. `trimesh.mass_properties` already implements the divergence-theorem volume
formulation, and the "volume of a partial non-watertight patch" problem the depth dossier calls
"genuinely unsolved" is a twenty-line composition: cap the open boundary loop with the
corresponding patch of the subject's *own* personal baseline template, and the enclosed volume
is the swelling. Symmetry-plane estimation is a free byproduct of the parametric template's
canonical frame once a subject is registered to it.

The one genuinely un-mitigated item is the UV Jacobian: a fixed distance in UV space is not a
fixed distance on the surface, distortion is spatially varying and worst near cone
singularities, seams and high curvature — exactly the places this product wants to measure —
and it is *pose-dependent* for anything short of a truly isometric parameterisation. Left
unaddressed it is a silent systematic bias that moves with pose, which is the fatal category,
and it would ship easily because the UV number *looks* stable.

**What it takes to close.** Name the pipeline stages explicitly — **reconstruct → repair →
parameterise → register (global, then local) → un-pose → measure → statistics** — and assign
each. Require any measurement stated as a UV distance or area to carry its local per-texel
physical-scale factor, recomputed per session pose.

**Research or engineering.** **Engineering, and currently nobody's job.** Deprioritising 3D
(§3.11 of the leverage map) defers this rather than closing it; the moment any 2.5D or
volumetric feature ships, it becomes Tier 0.

### G-9. Statistical independence at the seams — circular analysis

**What is missing.** Any enforcement of the rule *the model must never learn from the data
whose change it is measuring.*

**Why existing technology does not cover it.** Two personas reached the same invariant from
opposite directions. The medical-imaging persona names it directly — circular analysis /
double-dipping, the 2009 "voodoo correlations" failure — and identifies two concrete places it
bites this architecture. First, the per-user template is **not independent of the session being
tested against it**: if session *t* helped build the template and session *t*'s deviation from
that template is the statistic, the template has absorbed part of *t*'s own signal, shrinking
the very deviation being tested. Reuter's paper does not address this because FreeSurfer's use
case tests group differences against templates built from *other* subjects. The standard fix —
leave-one-out template construction — is an extra pass, not a new algorithm, and is
**unimplemented and unmentioned anywhere in the corpus**. Second, if the compiler ever scores
multiple candidate ROIs and reports the one with the largest apparent effect, that is exactly
the voodoo-correlations error and needs a held-out selection step, which
`../capabilities/compiler/` does not have.

The personalisation axis arrives at the same rule from the other side: test-time adaptation is
recommended by three ML surveys and is **contraindicated here**, because a model that adapts
toward the user's recent appearance absorbs genuine slow change and flattens the reported trend
toward zero.

Related and also unowned: Axis tracks 12 metrics, so testing all at α = 0.05 gives roughly a
**46% chance of at least one false "trend detected" per user per evaluation**, and no
correction is applied anywhere. The right shape is goal-conditioned — the metric the user asked
about gets the uncorrected test, everything the app volunteers is FDR-controlled.

**What it takes to close.** State the invariant once; enforce it at each seam. Leave-one-out
template construction, a held-out ROI-selection split, an explicit ban on test-time adaptation,
and Benjamini–Hochberg across volunteered metrics. Low hundreds of lines total.

**Research or engineering.** **Engineering, near-zero cost to state, real cost to enforce, and
nobody assigned.** It is invisible in a conventional held-out test set, which is why a CV team
would not catch it.

### G-10. Freedom to operate

**What is missing.** A real patent clearance. The survey read claim 1 verbatim for 17 patents,
which is 17 more than existed a week ago and far too few.

**Why existing technology does not cover it.** The specific exposure that changed: Canfield's
**US9996923B2** — the US sibling of EP3286695B1 — replaces "differ in imaging modality" with
"differ in at least one of **a time**, a device, a field of view, a scale, an illumination and a
modality." Two RGB photos taken weeks apart satisfy that by definition, so the corpus's key
escape hatch was EP-only and the broadest longitudinal skin-tracking claim in the thicket is
live against us in the US until 2036-08-03.

What was *not* searched: **CPC G06T 7/33 (image registration) — where our core technique
actually sits — was not searched at all**, nor A61B 5/107, A61B 5/441, G06T 7/0012, G16H 30/40,
A45D 44/005. Twelve named assignees were never searched including Apple and Google, who matter
most as platform owners. Hair, foot and face got triage only, zero claim-1 reads. All non-US/EP
jurisdictions are untouched. Every expiry date in the report is unreliable — two ARANZ patents
sharing a 2005 priority show anticipated expiries four years apart, unresolved. And Amazon's
unpublished continuation chain in body measurement is the real threat, not the granted claims:
a continuation drafted today at a competitor already shipping monocular silhouette measurement.

**What it takes to close.** Counsel, on a privileged track, starting with full claim
construction and a continuation check on US9996923B2 — specifically whether dense field-based
registration that never enumerates a discrete feature avoids the predict-then-search
limitation, literally and under the doctrine of equivalents. Note the operational hazard:
documented knowledge of patents is an element of willful and induced infringement, so the
dossier itself creates exposure and should not be circulated.

Four design constraints that follow immediately and are cheap to honour: hold the line on
single-modality RGB ambient-light capture (cross-polarised filters, flash/no-flash pairs, IR/UV
channels or TrueDepth-alongside-RGB each turn a dormant Canfield claim live — and this trades
against the correct clinical finding that cross-polarisation is the standard, so make the trade
explicitly); build capture guidance as burst-capture plus retrospective best-frame selection
with an un-retargeted overlay of the user's own prior contour, rather than
retarget-and-auto-capture-on-alignment; **never ship cloud sync** — it is the single feature
that would move us from categorically-outside to arguably-inside the entire ARANZ
server-limitation genus, and that is a second independent cost alongside the privacy one; and
prefer continuous area/intensity measures over lesion *counts*, which is both a patent
avoidance and independently more longitudinally sensitive, since a lesion shrinking 30% does
not change the count.

**Research or engineering.** **Legal.** It cannot be closed by either, and it can block launch.

---

## 5. Tier 2 — blocks a claim, not a build

### G-11. Adherence — the D-study's answer is worthless at the real retention curve

Median retention across 8 unguided remote digital-health smartphone studies with >100,000
participants is **5.5 days** (per-study range 2–26). Fitness-app day-30 retention averages
3–4% against a best-in-class ~25%. The corpus's own D-study says detecting a 1 cm/month waist
change at σ = 0.8 cm needs n = 39 daily captures over 38 days, or n = 11 weekly over 70 days.
Most users never arrive. Worse, informative observation times are then **guaranteed** rather
than possible: 13 of 20 studies assessing temporal trends observed decline, and users
photograph more when they think they are improving, against acne vehicle arms showing up to
51.2% spontaneous reduction.

*Closing it:* front-load daily capture for days 1–7 then decay to 2–3×/week — daily reaches
significance 32 calendar days sooner, in the steepest part of the attrition curve. Reframe the
first success milestone as "baseline complete" (n = 3) rather than a 90-day trend. Do **not**
build a visible loss-framed streak counter; that is the mechanism the harm RCT found.
The honest headline metric for the product is not accuracy but **how many usable captures a
real user produces in 90 days**, and that is measurable in week one from our own data.
**Product/behavioural, measurable immediately.**

### G-12. Refusal calibration — nothing in the literature declines a measurement

15.1% of the question corpus is undetectable and must be refused gracefully; a further 7.0%
has *no defensible metric from imaging at all*. Yet **every system surveyed is built to always
emit output**, and there is no literature anywhere on an LLM planner declining a measurement on
repeatability grounds. There is also no design literature on refusal UX for self-measurement.

A compiler that always emits a plan always produces a number, and a number always trends.
Refusal is the hardest thing for a competitor to copy in a fortnight, because it requires
having measured your own repeatability — G-0. Right now `src/goals` and `src/screens` contain
**zero** safety, screening or refusal logic. **Research on the UX, engineering on the gate,
and it is downstream of G-0.**

### G-13. The perceptibility and communicability layer

Three thresholds are needed and only one is in hand: statistically detectable (needs G-0),
perceptible to the user (CIEDE2000 perceptibility/acceptability bounds and validated-scale
MCIDs give this partly free), and **communicable without being misread** — which has its own
empirical literature the corpus had zero coverage of before this pass. Adding means to
uncertainty visualisations causes *biasing* effects; 95% CIs are misbelieved to capture
replication 95% of the time when the true rate is 83.4%; ~29% of the US population has low
numeracy and ~40% inadequate graph literacy.

The immediate defects are copy-level: `readout.ts:59-63` and `Readout.tsx:104` render a
slope/delta with no paired confidence qualifier, and `readout.ts:65-72` emits a point-estimate
"reach target in ~N weeks" projection — the exact pattern the empirical literature identifies as
biasing. No published MCID exists for any Axis metric; we know what we can detect and have no
evidence about what a user cares about. **Engineering on the fix, research on the MCIDs.**

### G-14. Skin-tone coverage — an equity gap that is also a validity gap

Every correspondence result cited in the corpus rests on overwhelmingly light-skinned cohorts —
the largest study had **5 dark-skinned subjects**. Every confidence figure the product ships is
therefore unvalidated outside light skin. And the mechanism is not a fixed per-tone offset that
would net out of a within-user delta: the camera pipeline's AE/AWB tuning mis-renders as a
*response to a lighting condition*, so if the bias interacts with lighting — highly plausible —
it is the "moves with lighting" fatal case and it moves differently for different users. The
pre-calibration variance decomposition is a useful corrective in the other direction: anatomical
region (η² = 0.1772) beats source device (0.1165), which beats sex (0.0195) and age (0.0009).
**Research, and it must be designed into the repeatability probe's recruitment rather than
retrofitted.**

### G-15. Hair vertex capture

No validated solo self-capture protocol for the vertex/crown exists anywhere in the clinical,
commercial or academic literature — even the $10k+ clinical stereotactic rig pays a human to
re-create hairstyle by eye. Zero of ten consumer hair-tracking apps use an in-frame physical
scale reference. The 19.6–22% inter-method %CV is *same-photo* algorithmic disagreement, a
floor rather than a real-world estimate. The demand hypothesis that would have justified
building it anyway does not survive: skin exceeds hair by 5–15× on market spend and ~8× on
community size.

*Decision:* do not ship crown density as a headline MVP feature. If shipping hair at all, ship
the frontal hairline / part-width metric first — self-visible, reuses face-anchor capture
infrastructure, a 1D primitive rather than a segmentation-fragile 2D one — and report relative
or ordinal trend only, never an absolute hairs/cm² or a Norwood stage. The one unclaimed
research opportunity is anatomical-landmark-guided registration (TrichoLAB's nasal-point +
auricle-tip pattern), which is the only registration mechanism found that needs no dye, no
shaving and no technician, and which has never been attempted on a phone held by the user via a
mirror. **Research, and correctly deprioritised.**

### G-16. 2.5D surface normals — the largest unclaimed capability area

11% of the question corpus — wrinkle depth, atrophic scar relief, plaque scaling, pore texture
— needs surface *relief*, not a mesh, and has **no taxonomy entry at all**. Four independent
items point at it: display photometric stereo (the phone screen as a programmable area light,
~2 s of user time, no accessory), near-field photometric stereo, deflectometry, and ISO 25178
areal surface-texture parameters (so we stop inventing "wrinkle scores"). No competitor covers
it. It is the clearest positive opportunity in the whole corpus and it is currently nobody's.
**Research, high expected value, and it interacts with G-10 — a screen-as-illuminant capture is
a lighting change and needs a claim read before it ships.**

---

## 6. Tier 3 — scheduled unknowns and cheap closes

| Gap | Cost to close | Kind |
|---|---|---|
| ISO 20685-1 / ISO 8559 / ISO 7250-1 tolerance tables — behind a paywall, never read | A few hundred pounds. **The single best value in the survey** | Purchase |
| FLAME 2023 Open's shipped LICENSE — gated download never completed; a face-capability verdict rests on it | One hour | Engineering |
| MediaPipe per-bundle model-card licences — two ADOPT verdicts partly rest on unread PDFs | One hour | Engineering |
| Sapiens2's "biometric processing" clause — gates the best human-parsing model in existence | A written legal read, not an engineering opinion | Legal |
| Metric3D v2 weights status — genuinely ambiguous in its own README | One email to the authors | Correspondence |
| JMIR e64764 (mobile facial capture vs VISIA-CR) full text — failed 4 access routes across 2 passes | A fifth route, or emailing the authors | Access |
| `biologicalvariation.eu` — 403 to three attempts across two passes | One real browser session | Access |
| M3C2-EP's exact error-propagation equations — nominally gold OA, ScienceDirect 403'd every route | Institutional access | Access |
| Camera2 capability distribution across the live Android population | No published statistic exists anywhere; needs a device lab or crowd-sourced probing, which is in tension with no-egress | Research |
| Whether an Android equivalent of Apple Constant Color exists | Not found — UNVERIFIED, not confirmed absent | Research |
| A validated pre-onboarding safety screener and its cutoff | Clinician-reviewed follow-on. Do **not** guess: the BDD prevalence estimates in the literature differ by an order of magnitude (1.7–3.2% vs 17%) and the construct is not settled enough | Clinical |
| EU AI Act biometric-categorisation classification; Google Play's negative-body-image policy fit | Legal review before EU/Play launch | Legal |
| Whether SnapSleep's on-device-only claim is real | A network audit. It is the only other consumer product claiming genuine on-device longitudinal appearance analysis | Engineering |

---

## 7. Research versus engineering, and where the effort actually goes

| Gap | Research | Engineering | Legal/other | Blocking |
|---|:-:|:-:|:-:|---|
| G-0 test-retest | | ●●● | | Everything |
| G-1 cross-session re-localisation | ●●● | ●● | | Differentiator 3 |
| G-2 address space + schema | ●● | ●●● | | Differentiators 1, 2, 3 |
| G-3 radiometric provenance | ●●● | ●● | | Skin, colour, all trends |
| G-4 biological variation | ● | ●●● | | Differentiator 4 |
| G-5 durability | | ●●● | | Differentiator 6, and the asset |
| G-6 metric scale | | ●●● | | Body metrics only (2.3% of demand) |
| G-7 on-device benchmark | | ●●● | | The client-side thesis |
| G-8 geometry validity | | ●●● | | Any 2.5D/3D feature |
| G-9 independence at the seams | ● | ●● | | Differentiators 4, 8 |
| G-10 freedom to operate | | | ●●● | Launch |
| G-11 adherence | ● | ●● | | Differentiators 5, 7 |
| G-12 refusal | ●● | ●● | | Differentiator 2 |
| G-13 perceptibility | ●● | ●● | | Differentiator 5 |
| G-14 skin-tone coverage | ●●● | ● | | Every confidence claim |
| G-15 hair vertex | ●●● | | | A feature, deprioritised |
| G-16 2.5D normals | ●●● | ●● | | An opportunity, not a blocker |

**Read the column totals.** Of the five Tier 0 gaps, three are pure engineering (G-0, G-2's
schema half, G-5), one is engineering-with-a-research-byproduct (G-4), and only one is
genuinely research-heavy (G-3, and even there the provenance record is engineering). The
residual is not mostly a hard-problem residual. It is mostly an unowned-work residual, which is
worse, because unowned work does not announce itself.

---

## 8. What is not a gap

Naming these matters as much as naming the gaps, because each one will otherwise be
re-researched at full cost.

- **A better mesh model.** 87.2% of demand is answerable in 2D and 1.7% needs true 3D. Direct
  silhouette regression beats mesh-then-measure by 2–3× on the same benchmark (31.9 mm vs
  53–108 mm waist MAE). Reconstructing 3D in order to measure it is *actively worse*, not just
  unnecessary.
- **Metric scale as a foundation.** 97.7% of demand is scale-free or self-normalisable. Four
  questions out of 172 need it. Late optional module.
- **A better focal-length estimator.** Unknown focal length is dominant for absolute
  measurement and near-irrelevant longitudinally, because a constant nuisance cancels in a
  difference. The dominant longitudinal term is *undetected protocol change* — which is G-2,
  not an estimation problem. Stop estimating f; record enough to detect when the chain changed.
- **A statistics library.** The methods are public, small, and free. ~400 lines of TypeScript
  and four permissive dependencies. The gap is parameters (G-4), not machinery.
- **A learned image-quality model.** No maintained JS BRISQUE or NIQE exists, and the classical
  answer — Laplacian variance plus exposure histogram, already free in OpenCV.js — is
  sufficient and runs in microseconds. Do not ship a second neural network to decide whether
  the first one's input is usable.
- **A commercial partner for the core.** Every wound vendor except ARANZ is cloud-only, every
  skin SDK requires egress of face imagery, no foot vendor is licensable, and none publishes
  SDK pricing. There is no buy option for the thing that matters.
- **Cloud sync, ever.** It is simultaneously the privacy cost and the single feature that would
  move us from categorically-outside to arguably-inside the ARANZ patent genus. Two independent
  reasons, one decision.
- **ICC as a headline.** It is a ratio to between-subject variance, which is zero for a single
  user. eKare's intra-rater ICC of 0.997 was computed over lesions spanning 0.2–23 cm²; a
  smartphone colorimeter with ICC 0.85–0.95 correlated **r = −0.68** with the reference on
  ITA° — internally excellent, externally *inverted*. Only SEM, SDD/MDC, repeatability
  coefficient, TEM and LSC transfer. And "global deviation after best-fit alignment" — the
  statistic the closest phone-based longitudinal precedent reports — is structurally blind to
  scale drift, our most likely failure mode. We will be tempted to report it. Don't.

---

## 9. The order

1. **G-5 durability.** Days. Everything else is downstream of data that may not be there.
2. **G-2 schema half.** Days. Add the fields before there is history to migrate.
3. **The gate.** Days. A check that runs before any user-facing sentence ships, comparing the
   sentence's implied claim against the uncertainty its own dossier says is available. It is
   the natural home for the perceptibility threshold, the no-baseline-of-one invariant, the
   provenance fields and the readout-encoding evidence. Start by fixing `readout.ts`. This is
   the one piece of infrastructure that turns findings into commits, and without it every
   finding in this document meets the same fate the metrology persona predicted: a correct
   paragraph in a dossier, absent from `src/`.
4. **G-0 the repeatability probe**, with G-3's reference patch and G-14's recruitment designed
   in from the start so one study yields three answers.
5. **G-1's measurement arm**, which is the same probe with a marked point.
6. **G-10 to counsel**, in parallel, on a privileged track.
7. Everything else, once there is a number to refuse against.

---

## 10. Where the corpus is contradictory, or too thin to support a confident recommendation

Stated plainly, because these are the places a reader should not trust this document.

1. **BDD prevalence differs by an order of magnitude** — 1.7–3.2% from classic population
   surveys versus 17% (95% CI 13–21%) from a 2024/25 meta-analysis. Both are preserved in the
   corpus and neither is adjudicated. This directly gates the safety-screening design, which is
   why §6 says do not pick a screener or a cutoff from this evidence.
2. **Menstrual-cycle extracellular water is contested in direction**, not just magnitude: one
   BIA study reports a significant ECW decrease, a second reports no significant cycle
   difference. Both survive in the corpus. Any product documentation must keep both visible.
3. **Two consumer smartphone-photogrammetry face precision numbers disagree by 3×** (2.97 ±
   3.15 mm versus 1.89 ± 1.51 mm), and two independent smartphone-colour studies flatly
   disagree on whether phones are more or less repeatable than clinical technique. No basis
   exists to pick.
4. **Friction is adjudicated but not settled.** The clinical axis is right that "the clinical
   numbers come from the protocol, not the algorithm"; the maths axis is right that a uniform
   friction budget is provably suboptimal. The resolution — front-loaded, bounded, with every
   unit removed from the daily loop paid back by a named compensating mechanism — is sound, but
   the *size* of the front-load rests on a log-linear adaptation curve borrowed from speaker
   adaptation in ASR. That is a good analogy and it is an analogy.
5. **The `hair` demand collapse rests on proxies** — market-spend figures from vendor research
   firms and subreddit population counts from a third-party tool. No primary keyword-volume
   comparison was obtainable. The conclusion (hair is real but third place, not 40%) is well
   supported by convergence across three independent proxies; the ratios are not precise.
6. **Vendor coverage is not saturated and the corpus says so.** A live 2026 mobile-facial-capture
   validation study against VISIA-CR was surfaced only in the synthesis pass and still cannot be
   read. If one fetch turns up a new adjacent competitor, coverage is not medium.
7. **Patent expiry dates are unreliable throughout**, and the patent surface is 17 claim-1 reads
   deep with the one CPC class our core technique sits in unsearched. Nothing in §4's G-10
   should be treated as clearance.
8. **`s_w` for every metric, CV_I for every measurand, and the mm error of cross-session
   re-localisation are all `[inference]` or absent.** Roughly a third of the quantitative
   statements a product spec would want to make cannot currently be made from this corpus at
   all. That is not a defect of the research; it is the research's central finding, and it is
   why G-0 outranks everything.
