# Metrologist's review — what a national measurement institute would flag

**Reviewer role:** metrologist, national measurement institute (NMI) house style —
measurands, traceability, calibration hierarchies, uncertainty budgets, VIM/GUM
vocabulary, the difference between precision, trueness and accuracy.
**Date:** 2026-08-28. **Method:** read the existing `brownfield/` corpus in full
before writing a word (grep + targeted reads across `capabilities/statistics`,
`capabilities/capture`, `capabilities/registration`, `expansion/ADJACENT_INDUSTRY.md`,
`expansion/MATHEMATICAL_FORMULATIONS.md`, `expansion/PERSONALISATION_AND_FRICTION.md`,
`expansion/ADJACENT_CLINICAL.md`, `expansion/MEASUREMENT_PRIMITIVE_ALGEBRA.md`), then
read the shipped code (`src/domain/types.ts`, `src/domain/series.ts`,
`src/domain/readout.ts`), then verified externally what could still be verified this
session (the web-search budget for the shared session was exhausted partway through
this pass — every external claim below is tagged with exactly how it was obtained).

**A preliminary and unusual finding, stated up front because it changes how to read
everything else in this document.** This team's own research passes already cite
JCGM 200:2012 (VIM), JCGM 100:2008 (GUM), ISO 5725, AIAG Gauge R&R, Bland–Altman,
ISO 21748, the Reference Change Value framework from laboratory medicine, and propose
check-standards / SPC on the instrument (`expansion/PERSONALISATION_AND_FRICTION.md`
§3.2, §3.7; `expansion/MATHEMATICAL_FORMULATIONS.md` §6.8; `expansion/
MEASUREMENT_PRIMITIVE_ALGEBRA.md` §2.7). That is a genuinely unusual level of
metrological literacy for a CV team's own research pass, and most of the standard
"you're not doing real metrology" lecture would be redundant here. So this review is
narrower and, I think, more useful than a generic one: it looks for (a) the one
concept from my field that is **entirely absent despite everything adjacent to it
being cited**, (b) places where the *vocabulary* has been correctly imported but the
*discipline* has not, and (c) the gap between what the dossiers know and what
`src/` actually does — because that gap, not the bibliography, is the real risk.

---

## What they are missing

### M1. Metrological traceability (VIM 2.41) — the one term that never appears

I fetched the live VIM text directly (`jcgm.bipm.org/vim/en/2.41.html`, accessed
2026-08-28) [primary source]:

> "Metrological traceability: property of a measurement result whereby the result
> can be related to a reference through a documented unbroken chain of calibrations,
> each contributing to the measurement uncertainty."

The VIM's own notes matter as much as the definition: a traceability chain requires
an established **calibration hierarchy**, must record the *reference* and the *timing*
of each calibration, and — critically for a project with three years of daily
captures — "metrological traceability does not ensure that the measurement
uncertainty is adequate for a given purpose" (NOTE 5) and ILAC's operational
requirement is an unbroken chain to international/national standards **with
documented uncertainty, competence and stated calibration intervals at every link**
(NOTE 7).

I grepped the entire `brownfield/` corpus for "traceab" (case-insensitive, every
file) before writing this. It does not occur once in a metrological sense anywhere
in ten capability dossiers and eleven expansion dossiers that otherwise quote VIM by
term number (`measurand` 2.3, `uncertainty budget` VIM 2.33, are both used correctly
in `expansion/MEASUREMENT_PRIMITIVE_ALGEBRA.md` §2.7). This is not a case of the team
not knowing the vocabulary — they are reading the same VIM page I just fetched and
citing adjacent terms from it. Traceability is simply not on the list, and it is the
term that would force the hardest admission: **almost nothing this product will ever
report is traceable, in the VIM sense, to anything.** A phone camera has no
calibration certificate. Nobody re-derives its intrinsics against a certified
artefact on a schedule. There is no calibration hierarchy — there is a single,
uncertificated, one-time user action (`calibrationFrom()` in `src/analysis/body.ts`,
already flagged by this team's own capture dossier as "the single biggest
capture-layer risk already living in this codebase"). That is not a defect that can
be fixed with better CV — it is the honest state of a phone-camera measurement, and
the product's language needs to say so explicitly rather than borrow the word
"centimetre" and imply a chain that does not exist.

**Why this matters practically, not just semantically.** Two numbers with identical
precision are not interchangeable if one is traceable and one is not: a traceable
25.0 cm ± 0.2 cm can be compared against anyone else's traceable measurement of the
same nominal length (a doctor's tape, a tailor's measurement, another app). A
non-traceable 25.0 cm ± 0.2 cm can only ever be compared against **itself**, over
time, on the same device, under the same protocol — which happens to be exactly what
Principle 1 of this product's brief already demands, but the dossiers arrive at that
constraint from noise/drift arguments, never from the traceability argument that
would have gotten there in one line and would also have told them *why* absolute
accuracy claims (a persistent theme: MAE, mm-level claims from competitor marketing,
§5.1 of `capabilities/registration`) are close to meaningless without a stated
reference and calibration history, independent of whether the noise is well
characterised.

### M2. The check-standard proposal buys stability, not trueness — and the two are being conflated

`expansion/PERSONALISATION_AND_FRICTION.md` §3.7 proposes a genuinely good idea:
photograph a fixed, unchanging artefact monthly and run an I-MR/CUSUM/EWMA control
chart on the result to detect *pipeline* drift independent of *body* change. Read
literally, though, this only requires the artefact to be **unchanging** — it never
requires the artefact to have a **known, independently verified dimension**. That is
the difference, in VIM terms, between checking **precision/stability** (does the
instrument keep giving the same answer?) and checking **trueness** (does the answer
agree with the true value?). ISO 5725's accuracy = trueness + precision decomposition
is cited by name elsewhere in this same file (§3.2, Gauge R&R paragraph) but not
applied to the check-standard proposal, so the proposal as written can pass every
control-chart test while the pipeline is stably, silently wrong by 8% — exactly the
"stable +2 cm bias is fine" case the product brief blesses for *trend* purposes, but
not fine at all the moment the product ever states an absolute number ("your waist is
82 cm") rather than a pure delta, and not fine if the bias itself is what a landmark-
definition or algorithm change silently perturbs (see M5).

**The fix costs nothing beyond what is already planned.** Make the check-standard
artefact a genuinely known quantity: measure it once with an independent, more
accurate instrument (a good pair of digital calipers, ±0.1 mm, is a $15 purchase and
outperforms anything the phone can do) and record that as the artefact's nominal
value. Then every monthly re-capture answers two questions with one photograph
instead of one: *has the pipeline drifted* (control-chart logic, as already
proposed) and *is the pipeline biased right now* (compare against the caliper-
measured nominal). This single change turns a stability monitor into an actual, if
informal, calibration-verification step, and it is the cheapest thing in this entire
review to implement.

### M3. There is no instrument-identity field in the data model — traceability and change-control are structurally impossible today

I read `src/domain/types.ts` directly. The `Scan` interface carries `confidence`
(0..1, from sharpness/exposure/alignment) and `lightDelta`, but **no device model, no
OS version, no app/build version, and no algorithm/model version** of any kind.
This matters because:

- `capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md` §3.6 proposes exactly the
  right defensive posture for changepoint detection — "register a detected step
  against the capture metadata (`lightDelta`, device, time-of-day) before ever
  attributing it to the body… a step that coincides with a device change is a
  calibration event." **There is currently no field to check that against.** The
  dossier assumes a `device` field exists in capture metadata; it does not.
- `capabilities/registration/LONGITUDINAL_CORRESPONDENCE.md` §3.1 imports the
  FreeSurfer unbiased-template architecture and correctly notes it requires treating
  *processing* consistently across timepoints — but "processing" here silently means
  "the app version that produced this observation," and nothing in the schema records
  which app/model version processed a given scan.
- `capabilities/capture/CAPTURE.md` §3.1's most important finding is that
  computational-photography and OS-level camera behaviour changes **underneath the
  app, without the app's consent, on a schedule the app does not control** (their own
  example: ARKit's face-tracking fallback path changes based on Neural-Engine vs.
  TrueDepth hardware, invisibly at the API level). An OS update that changes
  auto-exposure metering, HDR fusion, or lens-distortion correction is, in metrology
  terms, an **unannounced recalibration of the instrument** performed by a third
  party (Apple/Google) who owes this product nothing and tests for none of its use
  cases. This is categorically different from ordinary instrument drift (which is
  slow and detectable by a check standard) because it can be a step change that lands
  exactly at an OS-update boundary the app has no way to see unless it records the OS
  build number per capture.

**Concrete recommendation, and it is a one-line schema change plus a policy:** add
`deviceModel`, `osVersion`, `appVersion`, and a hash of whichever CV model weights
produced the scan's values, to every `Scan`. Treat any change in any of those four
fields, for a given user, as a **mandatory recalibration event**: rerun the
repeatability probe (§3.1.6 of the statistics dossier already specifies exactly this
probe for a different reason) before trusting new observations against the old
series, and surface the boundary to the user as "your phone or the app changed since
your last capture — the next few readings are being treated as a fresh baseline."
Without the fields, the changepoint-detection idea this team already had cannot be
built, because it needs metadata that does not exist yet.

### M4. An uncertainty budget that is never reconciled against itself is not a GUM budget, it is a guess with GUM vocabulary attached

`capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md` contains two genuinely
good, independent estimates of the same quantity, `s_w` (the per-capture noise SD):

1. **Bottom-up (a Type B-flavoured evaluation, VIM 2.29):** §3.4's "jitter the
   pipeline" Monte Carlo — perturb segmentation threshold, landmark row, and scale by
   "plausible ranges" and take the empirical SD of the resulting circumference over
   100–200 runs.
2. **Top-down (a genuine Type A evaluation, VIM 2.28 — "evaluation of a component of
   measurement uncertainty by a statistical analysis of measured quantity values
   obtained under defined measurement conditions," confirmed by fetching the live VIM
   text at `jcgm.bipm.org/vim/en/2.28.html` this session):** §3.1.6's repeatability
   probe — three real captures in immediate succession, pooled within-session SD.

Nowhere in the dossier are these two numbers required to **agree**, and there is no
proposed check that flags it when they diverge. This is a specific, well-known
metrology discipline, not a nicety: a bottom-up uncertainty budget is only trustworthy
once it has been **closed** against an independent top-down measurement of the same
combined uncertainty, precisely because a Type B model is only as good as the
"plausible ranges" someone guessed for its inputs. There is an additional, sharper
reason this matters here specifically that the dossier does not raise: the jittered
component in §3.4 is a **deep segmentation network's output under small input
perturbations**, and deep nets are not guaranteed to be smooth or Lipschitz-bounded
functions of their input — the entire adversarial-robustness literature exists
because small, even imperceptible, pixel-level perturbations can produce large,
discontinuous output changes in exactly this class of model. A jitter budget built by
perturbing "the segmentation threshold" explores one axis of input space the
authors chose; it says nothing about whether the real network's sensitivity surface
has a cliff somewhere else that ordinary lighting/pose variation actually visits. The
repeatability probe (real captures, real re-positioning) is the only one of the two
methods that cannot be fooled this way, because it samples the true joint
distribution of everything, including whatever cliffs exist. **Recommendation: treat
the Monte Carlo jitter budget as provisional and require it to fall within roughly a
factor of 2 of the empirically probed `s_w` before it is used to size confidence
intervals in the shipped product; log and alert when the two disagree, because
disagreement means the *model* of the uncertainty is wrong, which is actionable,
rather than silently reporting whichever number happens to be smaller.**

### M5. The measurand is not frozen, and "waist circumference" is at least four different measurands wearing one name

`expansion/MEASUREMENT_PRIMITIVE_ALGEBRA.md` §7 already contains the correct
*principle* — "upgrading a segmentation model creates a new measurand, not a better
one" — and separately, `capabilities/registration/LONGITUDINAL_CORRESPONDENCE.md`
§5.3 documents, from reading the actual code, that `src/analysis/body.ts` defines
`DEFAULT_BANDS` as **fractions of subject height in pixels** rather than from
anatomical landmarks, which is already flagged as coupling the "waist" measurand to
diurnal stature loss and heel-pad compression. What is missing is the step before
that: an explicit, versioned, written-down statement of *which* waist circumference
the product measures, because there is no single standard one. From general
anthropometric-measurement literature (training knowledge, standard and
uncontroversial, not independently re-verified this session against a specific
ISAK/WHO manual page): the WHO STEPS protocol places waist circumference at the
midpoint between the lowest rib and the top of the iliac crest; NIH/NHANES protocols
place it at the top of the iliac crest; ISAK's own protocol (already partially cited
in `capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md` §3.1.1) uses yet another
landmark; and "narrowest point of the torso" (a plausible default for a
silhouette-fitting algorithm with no landmark model at all, which is what today's
height-fraction band effectively is) is a fourth, purely geometric definition that
does not correspond to any of the anatomical ones. These four definitions do not
merely differ by a constant offset on a given body — the *rank order* and *gap*
between them varies with body shape, so "convert between them with a fixed
correction" is not generally valid.

**Why this is a metrology finding and not a semantics quibble.** In VIM terms, a
measurand is "the quantity intended to be measured," and changing which anatomical
plane you cut at is changing the measurand, full stop — it is not measurement error,
it cannot be averaged away by more captures, and no uncertainty budget computed under
one definition transfers to a series that silently switches to another partway
through. If a future segmentation/landmark model change moves the app from
"narrowest torso point" toward, say, the ISAK landmark (which it might do
*correctly*, as an accuracy improvement against the anthropometric literature), the
resulting series has a step discontinuity that has nothing to do with the body and is
indistinguishable, in the trend statistics already specified elsewhere in this
project, from three months of real fat loss. **Recommendation: freeze and version
the measurand definition per metric (which anatomical landmark, cited to a named
protocol) before any model change ships, publish the version alongside the M3
provenance fields, and treat a measurand-definition change exactly like a device
change — mandatory re-baseline, never a silent continuation of the old series.**

### M6. Conformity assessment is a different question from clinical validation, and the product currently answers neither

`expansion/ADJACENT_CLINICAL.md` §5 already did excellent, verified regulatory
digging (openFDA-sourced, 2026-08-28) and found that phone-based wound *measurement*
in the US sits mostly in Class I, 510(k)-exempt territory as "rulers and cameras,"
with regulatory weight falling instead on any diagnostic/prognostic claim layered on
top — and it correctly flags EU MDR Rule 11 / MDCG 2019-11 software qualification as
an **unresolved, highest-priority open item** ("not attempted" — the FDA General
Wellness guidance link also 404'd for them). I attempted to fetch both documents this
session and both requests 404'd for me as well (`fda.gov/.../general-wellness-policy-
low-risk-devices` and the `health.ec.europa.eu` MDCG 2019-11 page), and the shared
session's web-search budget was exhausted before I could search for working mirrors,
so I cannot move this open item forward with a new citation. I am recording it here
only to add the framing my field brings to it, since it changes what "resolving" the
item should even mean: **conformity assessment (is this a regulated measuring
instrument, and does it meet the applicable requirements) is not the same exercise as
clinical validation (does the number correlate with a health outcome), and a metrology
answer to "are we legally fine" would ask a third, usually-skipped question — is there
a documented measurement procedure at all?** The ISO/IEC 17025 checklist an
accredited calibration lab would apply — a defined measurand, a documented procedure,
a stated measurement uncertainty, and traceability where a claim of traceability is
made — is a reasonable informal bar for this product to clear even though full
accreditation is obviously the wrong tool for a consumer app. Today the product would
fail the "documented measurement procedure" item outright: there is no single
document anywhere in `brownfield/` or `src/` that states, for a given metric, the
frozen measurand (M5), the capture protocol, and the current uncertainty figure in one
place a reviewer (legal, medical, or a curious user) could be pointed to. Building
that document — even informally, even before the MDR question is resolved — is good
practice independent of the regulatory answer, and it is the natural home for the
per-metric traceability statement recommended in M1.

---

## The hardest true criticism

**You have assembled one of the more complete measurement-science bibliographies I
have seen attached to a consumer product plan — VIM, GUM, ISO 5725, Gauge R&R,
Bland–Altman, Reference Change Value, check standards, conformal prediction, state-
space filtering — and essentially none of it is load-bearing in the code that ships
today.** I read `src/domain/readout.ts` after reading your own statistics dossier's
§3.2.4, which had already found, by reading the same file, that the current template
literally asserts "Waist is down 0.4 cm a week over the last three weeks" from a
21-day OLS slope with `t ≈ 1.14, p ≈ 0.27` — a trend statistically indistinguishable
from zero, spoken in the voice of a measurement instrument. That finding is dated
2026-08-28, today, and the code is unchanged. A team capable of correctly deriving
`MDC95 = 2.77 · s_w` and diagnosing its own product's readout bug down to the exact
window size and t-statistic, and then shipping the bug anyway while writing ten more
dossiers, has already demonstrated the actual failure mode this review exists to
warn about: **cataloguing the vocabulary of measurement science does not, by itself,
stop a product from lying about what it can see.** The vocabulary is not
self-executing. Somewhere in this project there needs to be a gate — a check that
runs before any user-facing sentence ships, comparing the sentence's implied claim
against the uncertainty the sentence's own dossier says is available — and today that
gate does not exist as code, only as a paragraph someone wrote and did not wire up.
Every other finding in this document (traceability, trueness, provenance fields,
budget reconciliation, measurand freezing) will suffer exactly the same fate — a
correct paragraph in a dossier, absent from `src/` — unless something changes about
how findings here become commits.

---

## Concrete recommendations

1. **Fix `readout.ts` first, today, before anything else in this document.** The
   fix is already fully specified inside this repo
   (`capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md` §3.2.4): compute
   `SE(β̂)`, form the t-interval on the slope, and route to a "not yet resolvable"
   template when the interval straddles zero. This is a data point, not a metaphor,
   for the hardest criticism above — it is the single cheapest, most already-derived,
   most overdue change available.
2. **Add instrument-identity fields to `Scan`**: `deviceModel`, `osVersion`,
   `appVersion`, and a content hash of the active CV model weights. Treat any change
   as a mandatory recalibration event (re-run the §3.1.6 repeatability probe; flag the
   boundary to the user; do not silently continue the series). Without this, the
   changepoint-attribution idea your own registration dossier already proposes cannot
   be implemented.
3. **Freeze and version the measurand per metric.** For each `MetricId`, write down
   which anatomical landmark(s) define it, cited to a named protocol (ISAK / WHO
   STEPS / NIH-NHANES / "narrowest silhouette point, no landmark model" — pick one and
   say which). A future model or landmark change is a new measurand version, not a
   silent correction to the old series; gate it behind the same recalibration event as
   item 2.
4. **Upgrade the proposed check-standard artefact from a stability monitor to an
   actual trueness check.** Measure the fixed artefact once with an independent,
   better instrument (digital calipers are enough) and record the nominal value.
   Every monthly re-capture then reports both drift (already planned) and bias
   against a known truth (not currently planned). Report both numbers to the user in
   a debug/diagnostics view.
5. **Close the uncertainty budget.** Require the Monte Carlo jitter estimate of `s_w`
   (§3.4) and the empirically probed `s_w` (§3.1.6) to be reconciled — flag, don't
   silently pick, when they disagree by more than roughly 2×. A neural segmentation
   model's sensitivity to real-world nuisance is not guaranteed smooth; do not let a
   synthetic jitter budget stand in for a real repeatability measurement.
6. **Write one document per metric that a non-team-member could audit**: frozen
   measurand definition + capture protocol + current `s_w`/MDC95 + explicit
   traceability statement ("this number is comparable only to this user's own past
   captures on unchanged hardware/software; it is not traceable to any external
   reference and should not be compared to a tape measure, a clinician's measurement,
   or another app's output"). This single document does triple duty: it is the
   traceability statement M1 asks for, the measurand freeze M5 asks for, and the
   "documented measurement procedure" a conformity-assessment reviewer (M6) would ask
   for first.
7. **Adopt VIM's accuracy/trueness/precision/traceability distinctions as a literal
   linting rule for UI copy and code comments**, not just a footnote in a research
   dossier — ban "accurate" as a synonym for "precise" or "repeatable" anywhere a
   human will read it, the same way the project already bans reporting bare ICC
   values (`capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md` §3.1.2's "product
   rule").
8. **Re-attempt the FDA General Wellness and EU MDCG 2019-11 fetches** (both 404'd
   for me this session; the shared search budget was exhausted before a working
   mirror could be found) and route the finding through counsel before any claim
   language ships — reinforcing your own dossier's existing "highest-priority open
   item," now with the conformity-assessment framing from M6 attached.

---

## Specific standards, tools and papers to adopt (beyond what is already cited)

- **JCGM 200:2012 (VIM), term 2.41, metrological traceability** — verified by
  fetching `jcgm.bipm.org/vim/en/2.41.html` this session [primary source, 2026-08-28].
  The one term to add to the project's existing VIM citations; it is the concept that
  turns "we have an uncertainty" into "we know what the uncertainty is *of*."
- **JCGM 200:2012, terms 2.28/2.29 (Type A / Type B evaluation of uncertainty)** —
  Type A confirmed verbatim by fetching `jcgm.bipm.org/vim/en/2.28.html` this session
  [primary source, 2026-08-28]: "evaluation of a component of measurement uncertainty
  by a statistical analysis of measured quantity values obtained under defined
  measurement conditions." Use this pair explicitly to label and then **reconcile**
  the two existing `s_w` estimates already in the statistics dossier (M4).
- **ISO 5725 series (accuracy = trueness + precision)** — already cited by name in
  this project's own `expansion/ADJACENT_INDUSTRY.md` §5.2 and
  `capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md` §3.1; the recommendation
  here is narrower — apply the trueness/precision split specifically to the
  check-standard proposal (M2), which currently only implements the precision half.
- **AIAG Measurement Systems Analysis (MSA) manual / Gauge R&R, ndc metric** —
  already identified as a strong, not-yet-verified lead in
  `expansion/ADJACENT_INDUSTRY.md` §5.2 and `expansion/PERSONALISATION_AND_FRICTION.md`
  §3.2. Endorsing it from this review: pulling the actual AIAG manual (or a
  peer-reviewed ISO 5725 restatement of the %GRR/ndc thresholds) before adopting the
  <10%/10–30%/>30% bands verbatim is exactly right and remains the correct next step;
  do it before publishing any %GRR-style figure to a user or investor.
- **ISO/IEC 17025**, informally, as the checklist to emulate (documented measurand,
  documented procedure, stated uncertainty, traceability where claimed) — not as an
  accreditation target, but as the shape of the one-document-per-metric artefact
  recommended in item 6 above.
- **A real digital caliper or certified length standard** (not a new citation, a
  $15–50 purchase) as the missing trueness anchor for the check-standard proposal in
  M2 — the cheapest single upgrade to the entire uncertainty story in this project.

---

## What I did not find, honestly

I did not find a published, external metrology standard specific to "consumer phone
camera as a measuring instrument for anthropometry" — none exists, which is
consistent with this team's own repeated "no published data found" findings across
every capability dossier. Where I could not independently verify a claim this
session (the FDA/EU regulatory page fetches, and the general statement about ISAK/WHO/
NIH landmark differences, which rests on standard anthropometric-measurement
training knowledge rather than a freshly fetched primary source), I have said so
explicitly above rather than presenting it with false confidence, in keeping with
this project's own sourcing discipline.
