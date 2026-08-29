# Benchmarks — harness design and an honest account of what has (not) been run

**Status: nothing has been run.** This entire research programme — two capability-taxonomy
and orthogonal-axis waves, six expert personas, and an eight-item gap-fill pass, ~24,000
lines before this document — was a **mapping pass**. No model was cloned, installed,
imported, or executed. No image was processed. No benchmark, public or internal, has been
run. Every number in this document that looks like a result is either (a) a number some
other paper or vendor published, tagged `[paper]`/`[vendor]`/`[independent]` per house
style, or (b) a design computation (a power calculation, a formula, a table of what a
protocol *would* yield), tagged `[inference]`. Nothing here is Axis's own empirical output.
That distinction matters more than usual in this document, because the entire point of it
is to specify the first empirical output the programme should produce.

This document is the harness **design**, not a harness **report**. See
`REPRODUCTION_LOG.md` for the honest, currently-empty log of what gets run and in what
order, and `RESEARCH_PROVENANCE.md` for how much to trust the corpus this design is built
on.

---

## 1. Why the harness has to be built before any candidate is chosen

The single most saturated finding in the corpus, converged on independently by five
directions (`capabilities/body/BODY.md` §7, `capabilities/depth/DEPTH_AND_GEOMETRY.md` §7,
`capabilities/compiler/MEASUREMENT_COMPILER.md` §7.2, the biomechanics persona on OpenCap,
the personalisation axis on avatar re-enrolment, and this pass's own read of the VISIA
literature in `expansion/MISSING_CATEGORIES_AND_SATURATION.md` §2.3/§5.7) is an absence:
**nobody publishes test-retest repeatability for any image-based body/face/depth method,
and neither does the clinical reference instrument (Canfield VISIA/VISIA-CR) the field
implicitly benchmarks against.** Five 2026 VISIA-adjacent papers were checked; none report
VISIA's own reliability (`expansion/MISSING_CATEGORIES_AND_SATURATION.md` §5.7). This is
not a search failure — it converged from independent directions until the search stopped
turning up anything new. **There is no number to look up, at any price.** The dataset
survey (`datasets/DATASETS_AND_BENCHMARKS.md` §3) independently confirms there is also no
*public dataset* that could supply the number: every candidate dataset is either one
capture per subject, multiple subjects captured once under a controlled protocol, or a
non-public clinical-trial corpus shot with professional total-body-photography rigs, not
phones. Per Principle 1, the number this product's whole thesis rests on — how much a
candidate pipeline's estimate wobbles between two sessions on the same physical target,
under realistic self-capture conditions — is a number we have to measure ourselves. This
harness is the plan for measuring it.

---

## 2. Evaluation axes

A candidate (any function image(s) → {metric: value} — our own `src/analysis/` code, or
any third-party model from `capabilities/*`) is scored on all of these, not just the first:

| # | Axis | What it measures | Primary / secondary |
|---|---|---|---|
| 1 | **Absolute accuracy** | Estimate vs. an external ground-truth instrument (tape, caliper, dermatologist grading), single session | **Secondary.** Sanity check only — never the deciding number, per Principle 1. |
| 2 | **Test-retest repeatability under deliberate nuisance perturbation** | Same subject, same true state, varied capture conditions (§3 below) | **Primary.** The decision-relevant axis. |
| 3 | **Temporal consistency** | Does a synthetic, known, monotonic change (a prop of known size, a fixed-size sticker) track as monotonic and roughly linear, without register flips or scale jumps? | Primary, and the only axis that tests the registration/tracking layer under a *known* ground-truth delta rather than zero delta. |
| 4 | **Robustness matrix** | Repeatability (axis 2), broken out per nuisance condition (pose × lighting × camera model × clothing), to find which nuisance variable dominates the error budget | Primary — this is where "a stable bias is fine, a moving error term is fatal" (Principle 1) gets a number attached to each nuisance factor. |
| 5 | **Run-to-run determinism** | Same image(s), re-run through the identical pipeline with no re-capture — does the model itself produce different output on repeat inference (nondeterministic ops, GPU race conditions, random seeds in augmentation/TTA)? | Secondary but cheap and mandatory: if a candidate fails this, its axis-2 number is contaminated by inference noise, not capture noise, and the two must never be reported as one figure. |
| 6 | **Latency** | Wall-clock, photo → reported measurement, on representative *and* low-end target hardware | Secondary — gates mobile feasibility (axis 8). |
| 7 | **Memory** | Peak RAM/VRAM during inference, on-device | Secondary — same gate. |
| 8 | **Mobile feasibility** | Runs in-browser/on-device (WASM/WebGPU/CoreML/TFLite) at all, or requires a server GPU that conflicts with the no-egress commitment | Gating, not scoring — a server-GPU-only candidate is disqualified regardless of its other scores unless the product's no-egress architecture (`brownfield/licenses/LICENSE_AND_PATENT_AUDIT.md` §3C) is deliberately relaxed for that feature. |
| 9 | **Capture burden** | Number of views, seconds of user interaction, special hardware (turntable, marker, calibration target) required | Primary, per this product's Principle 2. Score against the friction-budget finding in `expansion/MISSING_CATEGORIES_AND_SATURATION.md` §3.1: friction is acceptable only when front-loaded and paired with a named compensating mechanism (in-frame reference, per-subject template, quality gating). |
| 10 | **Integration cost** | Engineering effort to wire into the existing TypeScript/browser pipeline (`src/analysis/`); language/runtime mismatch penalty for anything not JS/WASM-native | Secondary, but decisive between near-tied candidates. |
| 11 | **Licence** | Code licence *and, separately*, model-weights licence (the SMPL trap — see `licenses/VERIFIED_LICENSES.md`, `licenses/LICENSE_AND_PATENT_AUDIT.md` §3D), plus any redistributed sample/eval data's licence | Gating. A candidate that fails this is REJECTed before it is ever benchmarked, per the ADOPT-SAFE list in `licenses/LICENSE_AND_PATENT_AUDIT.md` §3D. |
| 12 | **Privacy** | Does the candidate's recommended usage pattern require any off-device call (model download endpoints and telemetry sit *below* the JS egress guard — `expansion/MISSING_CATEGORIES_AND_SATURATION.md` §3.7) | Gating, stated as an explicit architectural cost, never traded away silently. |

**Never conflate axis 1 with axis 2.** A model can win axis 1 and be useless on axis 2 (mesh
recovery vs. direct silhouette regression on BodyM is the corpus's own worked example: 3D
reconstruction adds 21–76 mm of *additional* error over direct regression precisely because
it adds a reconstruction step between the pixels and the measurement — 31.9 mm MAE direct
vs. 53–108 mm mesh-then-measure `[paper, cited in the corpus's established findings]`).
Reconstructing 3D to measure it is actively worse; a harness that only scores axis 1 would
never surface that.

---

## 3. The test-retest protocol — specified precisely enough to execute

This is the corpus's own highest-priority design, drawn directly from
`datasets/DATASETS_AND_BENCHMARKS.md` §7–§8 and cross-checked against the repeatability-probe
design in `capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md` §3.1.6. Nothing below has
been run; this is the protocol to run.

### 3.1 The key trick: repeatability without ground truth

You do not need to know the true value of a measurement to know how much a system's
*estimate* wobbles on a subject who has not truly changed. This is dramatically cheaper than
an accuracy study (no reference instrument, no expert rater, no clinical partner needed for
the primary go/no-go decision) and it is the number the product's thesis actually depends
on. The entire protocol below is built around holding truth constant and varying only what
a real user's capture technique would vary.

### 3.2 Subjects

- **15–25 subjects**, internal/friendly volunteers. Not a population study — a
  technology-selection study. Deliberately span skin tone (to catch a system that only
  works on one demographic — this is directly downstream of the corpus's finding that
  region/site accounts for more colour variance than device, `η² = 0.1772` vs `0.1165`,
  per the ISP gap-fill dossier), body type, hair present/absent, and age.
- No statistical power target is being met by this N — 15–25 is a design/detection study,
  not a validation study. See §3.6 for the separate, larger-N calculation needed for a
  publication-grade repeatability claim.

### 3.3 Sessions and repositioning — what varies, what is held constant

Two nested designs, both required, because they answer different questions:

**(a) Same-day frozen-subject set (the primary repeatability instrument).**

- Pick a window where true physical change is as close to zero as achievable: same day,
  same few minutes. Subject does not eat, drink, exercise, or change clothing between
  captures (except where clothing is the deliberately varied nuisance, see below). For skin
  lesions, the window must be short enough that no genuine biological change is possible
  (minutes, not hours).
- **N ≥ 5 independent capture attempts** per subject per target, each one *redoing the full
  user-facing capture flow from scratch*: re-open the app, re-frame, re-shoot. Do **not**
  just re-run inference once on one image — that measures axis 5 (determinism), not axis 2
  (repeatability), and the two must never be reported as the same number.
- **What is deliberately varied, one factor perturbed per attempt where feasible:**
  hand-held angle/distance within a "reasonable user" envelope (not exaggerated), ambient
  light (room light as-is vs. curtains open/closed vs. a lamp), clothing where swappable in
  minutes (e.g. shirt on/off for a forearm target), and — for face targets — neutral vs.
  slightly different expression, since no real user poses identically twice. This directly
  populates the robustness matrix (axis 4).
- **What is held constant:** subject identity, physical target, true measurement, time of
  day within the window, and — critically — the *pipeline itself* is exercised end-to-end
  including its own registration/alignment step against whatever prior scan or reference it
  uses in production. Do not hand the pipeline a pre-cropped, pre-aligned ideal input:
  registration error is frequently the dominant term, and a harness that bypasses it
  measures the wrong thing (`capabilities/registration/LONGITUDINAL_CORRESPONDENCE.md`
  §7.4 — "cross-session site localisation is unsolved and is the dominant error term").

**(b) Weekly cadence over 6–8 weeks (the drift/robustness instrument).**

- Same subjects, same targets, once per week for 6–8 weeks. This is where genuine slow
  drift (weight change, tan lines, hair growth) and real nuisance variables the same-day
  design cannot reach (menstrual cycle fluid, diurnal spinal-height compression, overnight
  neck fluid shift — all catalogued with effect sizes in
  `expansion/gapfill/BIOLOGICAL_VARIATION_PARAMETERS.md` and
  `capabilities/registration/LONGITUDINAL_CORRESPONDENCE.md` §5) show up. Without this arm,
  a harness can only ever report same-day noise, which under-states the real-world
  operating repeatability by omitting every biological and photometric nuisance that only
  appears across days (ISP/OS updates, changing camera-hand-off behaviour, seasonal light).

### 3.4 Ground-truth instrumentation — explicitly minimal, and why

- A cloth tape measure for body circumferences (cheap, ubiquitous — but itself carries
  ~1 cm inter-rater TEM per the anthropometry literature `[inference]`, which caps how
  tight any *accuracy* claim against it can ever be), and a cheap ruler/caliper photographed
  alongside a lesion for skin-diameter sanity checks.
- **No 3D scanner and no dermatologist are required for the primary go/no-go decision**,
  because that decision is made on axis 2 (repeatability), not axis 1 (accuracy). Ground
  truth is a secondary, bounded check, not the study's backbone.

### 3.5 Computing repeatability — the exact statistics, and where each comes from

Per metric, across the N same-day attempts (`capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md`
§3.1.1–§3.1.6):

```
s_w (within-subject SD, = TEM for paired duplicates)
      = sqrt( Σ_subjects Σ_repeats (x − x̄_session)² / (Σ_sessions (k−1)) )
CV%   = (s_w / mean) × 100
SEM (agreement form) = s_w
MDC95 = 1.96 · √2 · SEM = 2.7718 · s_w      ("smallest detectable change")
MDC90 = 2.3262 · s_w
```

- Report `s_w` and `MDC95` in the metric's native units. **Never report a borrowed or
  computed ICC as the headline** — `capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md`
  §3.1.2 shows ICC is a variance-*ratio* that inflates automatically with a wider cohort and
  says nothing about a single user's own repeatability; the corpus's own worked example is a
  3D-scanner literature that reports ICC 0.975–0.999 for the *same* instrument that shows a
  0.7 ± 0.7 cm duplicate-measurement difference. If a candidate's only published number is an
  ICC, cite it with the between-subject SD alongside it, never alone.
- Compute a χ²-based CI on `s_w` itself and report it: at 5 df (two same-day sessions of 3
  captures) the 95% CI on `s_w` is a **factor of ~2×** either way; you need ~20 df (roughly
  ten sessions of three captures, pooled across all 15–25 subjects) to tighten that to
  ±40%. Under-powered `s_w` estimates must be labelled as such, not presented with false
  precision.
- **Decision rule (disqualification, not just reporting):** a candidate whose `MDC95` for a
  given metric exceeds the smallest change a user is likely to care about (the corpus's
  worked example: `MDC95 > 2 cm` for a calf-circumference use case where users want to see a
  0.5–1 cm monthly trend) is disqualified for that metric **regardless of its published
  absolute accuracy**. This operationalises Principle 1 as a gate, not a slogan.
- **Run-to-run determinism (axis 5) must be measured separately and subtracted, not
  folded in.** Re-run the identical N images through the pipeline with no re-capture; if
  this SD is a material fraction of the same-day `s_w`, the pipeline itself is a source of
  noise independent of the camera, and this must be disclosed as its own number, not blended
  into a single repeatability figure.
- **Temporal consistency (axis 3)** uses a *known, imposed* delta (a mole sticker of fixed
  size, a layered-clothing-bulk prop of known volume) tracked across the weekly-cadence
  sessions: a working pipeline should report that delta as roughly linear and monotonic
  without register flips or scale jumps. This is the one place in the harness where "truth"
  is known, and it tests the registration/tracking layer specifically, not the underlying
  per-frame CV measurement.

### 3.6 What this protocol is not

This is a **technology-selection study**, sized to choose between candidate pipelines
cheaply, not a **clinical validation study** or a publication-grade repeatability paper (that
would need the ≥30-subject × ≥5-within-session-repeat × ≥2-same-day-session design the
corpus's geodesy gap-fill and datasets dossier both independently specify as the field-
standard minimum, `expansion/gapfill/DEFORMATION_ANALYSIS_AND_CITATION_CHAINS.md`). If Axis
later wants to publish "the first published test-retest number for a phone-based
longitudinal measurement system" — a genuinely novel claim per §2.3 of
`expansion/MISSING_CATEGORIES_AND_SATURATION.md`, since not even Canfield VISIA publishes
its own — that is a follow-on study with a pre-registered design, not this harness.

---

## 4. Ethics and consent requirements

This is body and face photography of identifiable human subjects, repeated over weeks, held
on encrypted local storage. Treat it accordingly even though it is an internal
technology-selection study, not a clinical trial:

- **Written, informed consent per subject**, stating explicitly: what will be photographed
  (which body/face regions), how many sessions, that images are R&D-only, will not be
  shared with any third party, will not be used to train a shippable model without separate
  re-consent, and will be deleted on request at any time. `datasets/DATASETS_AND_BENCHMARKS.md`
  §7 flags this as necessary but out of scope for that dossier — it is in scope here and
  must be resolved before the first photograph is taken.
- **IRB/ethics review determination, made explicitly rather than assumed away.** An
  internal, unpublished R&D study with no medical claim and no public data release is a
  materially lower bar than a publishable human-subjects study, but "lower bar" is not "no
  bar" — get an explicit determination (even if the determination is "exempt") from
  whatever review process the organisation has, on the record, before recruiting.
  Photographing minors, and photographing any subject in a state of undress beyond what is
  needed for the specific target (e.g. torso for waist circumference), each raise the bar
  further and should be scoped out of this first pass entirely.
- **Sensitive-data handling identical to the shipped product's own posture**, not a lesser
  standard because it is "just internal": encryption at rest, no egress, deletion on
  request. Using a laxer standard for the study than for the product would be an
  indefensible inconsistency given the corpus's own privacy findings
  (`expansion/personas/privacy.md`, `expansion/MISSING_CATEGORIES_AND_SATURATION.md` §3.9)
  about biometric-derived-geometry statutes triggering on *creation and retention*, not just
  transmission.
- **No compensation-linked pressure to continue if a subject wants to stop.** Given the
  corpus's own randomised evidence that repeated self-photography of body/face regions can
  cause measurable affective harm in some subgroups (`expansion/gapfill/HUMAN_FACTORS_ADHERENCE_AND_SAFETY.md`,
  Pacanowski et al. 2023), build an explicit, low-friction opt-out into the recruiting
  design, and consider excluding or specially safeguarding participants under 23 given the
  age-moderator finding in that same dossier.
- **Demographic diversity is a methodology requirement, not an optics requirement.** The
  ISP gap-fill dossier's variance decomposition (anatomical region beats device beats sex
  beats age for colour error) is direct evidence that a repeatability number measured on a
  narrow demographic will not generalise; recruit for skin-tone and body-type spread
  deliberately, not as an afterthought.
- **Do not conflate this internal probe with the product's own in-app repeatability probe**
  (`capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md` §3.1.6 — the day-1/day-14
  triple-capture ask built into the shipped app). That probe runs on real users under the
  product's own consent flow and terms of service; this harness's probe runs on recruited
  volunteers under a separate, explicit R&D consent. Keep the two data stores, consent
  records, and retention policies separate.

---

## 5. Harness implementation shape

- A CLI/script harness living under `brownfield/benchmarks/` (currently empty — see
  `REPRODUCTION_LOG.md`), outside `src/`, that: (a) loads a fixed, hashed set of captured
  images per {subject, session, condition}; (b) runs a pluggable candidate
  (image(s) → {metric: value}) against each; (c) computes the §3.5 statistics; (d) emits a
  CSV/JSON per candidate plus a cross-candidate comparison table.
- Pipeline-agnostic by construction, so it can score both `src/analysis/` itself and any
  third-party candidate named in `capabilities/*`, on the identical input corpus, for a fair
  comparison.
- Version and content-hash the input corpus so harness results are reproducible and remain
  comparable as candidates are swapped in and out over time — this matters specifically
  because of the corpus's own finding that a model/version upgrade is a data-migration event,
  not a routine deploy (`expansion/MISSING_CATEGORIES_AND_SATURATION.md` §2.5).
- Run axis 11–12 (licence, privacy) as a **pre-filter**, before any candidate is ever run
  through the harness — see the ADOPT-SAFE list in `licenses/LICENSE_AND_PATENT_AUDIT.md`
  §3D for what currently clears that bar with no legal review needed.

## 6. Sources

All claims above are re-derived from, and cite, sibling dossiers already in this corpus
rather than fresh fetches by this document:

- `datasets/DATASETS_AND_BENCHMARKS.md` §3, §7, §8 — the central "no public longitudinal
  corpus exists" finding and the original internal-corpus / harness design this document
  refines.
- `capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md` §3.1.1–§3.1.6, §3.2 — the formula
  sheet, the ICC caveat, and the in-app repeatability probe design.
- `capabilities/registration/LONGITUDINAL_CORRESPONDENCE.md` §5, §7.4 — the nuisance-factor
  catalogue and the registration-is-the-dominant-error finding.
- `expansion/MISSING_CATEGORIES_AND_SATURATION.md` §1, §2.3, §3.1, §3.4, §5.7 — the
  saturated "nobody publishes test-retest" finding, the friction-budget adjudication, and
  the ICC/agreement adjudication.
- `expansion/gapfill/ISP_RADIOMETRIC_PROVENANCE.md` and
  `expansion/gapfill/BIOLOGICAL_VARIATION_PARAMETERS.md` — variance-decomposition and
  biological-nuisance numbers feeding the robustness-matrix design.
- `expansion/gapfill/HUMAN_FACTORS_ADHERENCE_AND_SAFETY.md` — the safety/consent basis for
  §4.
- `licenses/LICENSE_AND_PATENT_AUDIT.md` §3D — the licence pre-filter list.
