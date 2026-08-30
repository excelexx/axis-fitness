# Axis Body Measurement Validation Protocol

> **PRE-REGISTRATION DRAFT / NOT EXECUTED**
>
> No participant study has been run under this protocol. No Body measurement,
> acquisition route, phone model, algorithm version, accuracy threshold, or
> longitudinal change claim has passed validation. The app's validation registry
> remains empty and all anthropometric measurements must remain withheld.

- Protocol ID: `AXIS-BODY-VAL-001`
- Draft version: `0.1`
- Draft date: 2026-08-30
- Registration: **not registered**
- Dataset: **not collected**
- Analysis: **not performed**
- Evidence report: **does not exist**

## 1. Purpose

This document defines the confirmatory study required before Axis may display a
Body measurement estimate. It is intentionally separate from implementation
tests, capture-quality testing, algorithm development, and photo-history QA.

The study will answer, independently for each metric, acquisition route, device
scope, metric-definition version, and algorithm version:

1. How closely do Axis estimates agree with the frozen reference procedure?
2. How repeatable are Axis estimates after a complete user/device reposition?
3. What minimum change can be distinguished from measurement noise?
4. How often does the system withhold or fail rather than produce an estimate?
5. Do agreement, repeatability, or yield differ materially across pre-specified
   participant and device strata?

This protocol does not evaluate body-fat percentage, fitness level, health risk,
posture diagnosis, wellness scores, medical outcomes, or treatment efficacy.

## 2. Current implementation boundary

The implementation available before this study provides:

- guided progress photographs;
- camera-guided RGB captures;
- LiDAR-assisted RGB/depth captures on supported devices;
- versioned capture-quality and sensor evidence;
- account-scoped protected persistence;
- an analysis record with algorithm and metric provenance;
- a validation gate that defaults to withholding;
- visual-only longitudinal comparison; and
- deterministic descriptive-statistics helpers.

The current analysis engine may retain two 2D landmark-ratio candidates for
engineering evaluation. Planned circumference extractors are not release-ready.
Synthetic/statistical unit tests demonstrate software behavior only. They are not
measurements on humans and cannot populate a validation claim.

## 3. Unit of validation

A validation decision applies only to one frozen claim unit:

`metric ID × metric-definition version × algorithm identifier/version × acquisition route × device scope × capture protocol × input-confidence range`

Results must not be pooled into a broader claim unless that pooling rule is
pre-registered and every included stratum meets its own acceptance criteria.

In particular:

- `cameraGuided` and `lidarDepth` are separate validation routes;
- a LiDAR result does not validate the camera-guided route, or vice versa;
- progress photographs are visual records and are not eligible for a metric
  claim under this protocol unless a separate protocol explicitly adds them;
- one circumference does not validate another circumference;
- left and right limbs are separate metric definitions unless symmetry is itself
  validated and intentionally claimed;
- one algorithm or metric-definition version does not validate a later version;
  and
- a phone's possession of LiDAR is not an accuracy claim.

## 4. Required pre-registration fields

Every `TBD` below must be resolved, dated, reviewed, and frozen before enrollment
or access to confirmatory outcomes. The final registration will include the
completed values rather than this placeholder table.

| Field                                                          | Draft state             |
| -------------------------------------------------------------- | ----------------------- |
| Sponsor and accountable study owner                            | TBD before registration |
| Independent statistical reviewer                               | TBD before registration |
| Ethics/privacy determination and consent version               | TBD before registration |
| Primary metric(s) and anatomical definitions                   | TBD before registration |
| Algorithm identifier/version and source revision               | TBD before registration |
| Metric-definition version(s)                                   | TBD before registration |
| Supported routes and exact device models/OS versions           | TBD before registration |
| Input-confidence operating range                               | TBD before registration |
| Reference method and adjudication thresholds                   | TBD before registration |
| Sample size per claim unit and its precision/power calculation | TBD before registration |
| Primary agreement and repeatability thresholds                 | TBD before registration |
| Minimum acceptable result yield                                | TBD before registration |
| Cohort/fairness thresholds                                     | TBD before registration |
| Missing-data, exclusion, and multiplicity rules                | TBD before registration |
| Public registration location and timestamp                     | TBD before registration |

No threshold may be selected after inspecting confirmatory results.

## 5. Candidate metrics

Each candidate must have its own frozen anatomical definition. Candidate IDs in
the current data model include:

- neck circumference;
- chest circumference;
- waist circumference;
- hip circumference;
- left and right upper-arm circumference;
- left and right thigh circumference; and
- left and right calf circumference.

The registration will identify which subset is actually studied. An unlisted or
unstudied metric remains withheld.

For every included metric, a metric-definition appendix must specify:

- anatomical landmarks and the exact measurement plane/path;
- participant pose, arm position, foot position, head direction, and weight
  distribution;
- clothing and hair requirements;
- breath phase and abdominal-muscle instruction where relevant;
- tape tension or scanner extraction procedure for the reference;
- side-specific rules;
- unit, rounding, and display precision;
- operator palpation/marking rules;
- handling of ambiguous landmarks, mobility aids, and accommodations; and
- conditions that make the reference or Axis estimate unavailable.

A general label such as "waist" is not a sufficient metric definition.

## 6. Frozen technical artifacts

Before confirmatory data collection, archive immutable copies or hashes of:

- the app build, source revision, and analysis binary;
- algorithm identifier and version;
- analysis result schema and metric-definition versions;
- Vision request revision and other model/runtime versions;
- supported iOS versions and device hardware identifiers;
- capture instructions and UI copy;
- capture-quality analyzer version and thresholds;
- validation-registry schema;
- reference-measurement manual and training materials;
- case-report form and dataset schema;
- statistical analysis script and software environment;
- randomization schedule; and
- this completed protocol and its registration receipt.

Changes to a frozen artifact require an amendment or a new claim unit. A bug fix
that could affect capture, withholding, geometry, scaling, or numeric output is
not assumed equivalent.

## 7. Study design

### 7.1 Overall design

Proposed design: prospective, repeated-measures agreement and repeatability
study with blinded reference assessment.

The final protocol will include both:

- **agreement observations:** Axis estimate paired with the frozen reference
  procedure; and
- **repeatability observations:** repeated Axis captures after the participant
  and phone are fully repositioned.

Development/calibration participants and confirmatory-validation participants
must be disjoint. No threshold, extractor, quality rule, or post-processing
choice may be tuned using the locked confirmatory set.

### 7.2 Proposed visit structure

The following schedule is a draft and must be frozen before registration:

1. Consent, eligibility, demographic/device-stratum recording, and standardized
   capture preparation.
2. Duplicate independent reference measurements, with a third adjudication
   measurement when the pre-set disagreement threshold is exceeded.
3. Three Axis capture sessions for each assigned route, with full subject and
   device repositioning between sessions.
4. A second visit after a pre-specified interval, repeating reference and Axis
   captures under the same protocol.
5. A traveling-participant subset captured on more than one device class to
   separate device effects from participant/day effects.

The intended consumer workflow must be tested. If the released app expects the
person to prop the phone and self-capture, study captures must use that workflow
except for documented safety/accommodation assistance. An operator-perfect lab
workflow cannot validate an advertised self-capture claim.

### 7.3 Order and blinding

- Reference operators must not see Axis estimates or earlier reference values.
- Participants and capture facilitators must not receive numeric Axis outcomes
  during data collection.
- Reference-operator order, Axis repetition order, and device order will be
  randomized or counterbalanced using a frozen schedule.
- The analyst will receive coded participant IDs and the locked analysis plan
  before route/metric pass-fail adjudication.
- Reference and Axis timestamps are retained to quantify elapsed time and detect
  protocol deviations.

## 8. Participants and sampling

### 8.1 Target population

Recruitment must cover the population and use conditions named in the eventual
product claim. Planned strata include:

- supported age range;
- body sizes, heights, shapes, and circumference ranges;
- skin tones;
- sex assigned at birth and gender presentations, collected only with an
  approved purpose and consent;
- clothing types allowed by the capture protocol;
- mobility needs and permitted accommodations;
- camera-guided and LiDAR-capable devices;
- supported phone generations, screen sizes, and OS versions; and
- self-capture experience levels.

The final registration must define recruitment targets, minimum analyzable counts
per planned slice, and rules for sparse strata. Broad recruitment alone does not
authorize a fairness claim.

### 8.2 Inclusion criteria

Draft inclusion criteria:

- within the pre-specified supported age range;
- able to provide informed consent or the approved equivalent;
- able to follow the frozen capture/reference protocol with allowed
  accommodations;
- willing to complete repeated captures and reference measurements; and
- within the intended-use population for the claim being tested.

### 8.3 Exclusion criteria

Exclusions must be observable and defined before outcome review. Possible
protocol exclusions include:

- inability to obtain the frozen reference metric safely or reproducibly;
- a protocol-defined condition that changes the measurand between paired
  reference and Axis capture;
- use of clothing or an accommodation outside the advertised supported scope;
- corrupted/missing source data that prevents the frozen algorithm from running;
- wrong device/OS/build for the registered claim unit; or
- a documented major protocol deviation.

Low confidence, poor capture, missing landmarks, algorithm failure, or a body
presentation that the system cannot handle are generally **system outcomes**, not
convenient participant exclusions. They count toward failure/withholding yield
unless the pre-registered rule explicitly states otherwise.

### 8.4 Sample size

No sample size is claimed in this draft.

Before registration, an independent statistical reviewer will calculate sample
size separately for each primary metric-route claim using the precision required
for:

- the confidence interval around mean bias and MAE;
- Bland-Altman limits of agreement;
- within-subject repeatability/MDC;
- minimum result yield; and
- planned subgroup/device comparisons.

The largest requirement governs, with allowance for pre-specified attrition and
non-analyzable sessions. An overall large sample cannot compensate for an
underpowered route or device stratum.

## 9. Reference procedure

The reference is a comparator with its own error, not unquestionable ground
truth.

### 9.1 Primary reference

The final protocol will select and freeze a defensible procedure for each metric,
for example trained anthropometrist tape measurements following the metric's
landmark manual. Requirements include:

- operator training and qualification criteria;
- calibrated equipment and calibration logs;
- standardized pose, clothing, breath phase, and tape tension;
- independent duplicate measurements;
- a pre-set duplicate-disagreement threshold;
- blinded third-measure adjudication when required; and
- retained raw replicates rather than only their average.

### 9.2 Secondary reference subset

A representative subset may also be measured with a documented validated body
scanner or other higher-order comparator. The device, software version,
extraction definition, calibration, repeatability, and known limitations must be
recorded. Agreement with a commercial scanner is secondary unless explicitly
registered as the primary reference.

### 9.3 Reference reliability

Reference inter- and intra-operator repeatability will be reported. If reference
error is too large relative to an acceptance threshold, the corresponding Axis
claim is inconclusive rather than automatically passed or failed.

## 10. Axis capture procedure

The frozen capture manual will specify:

- phone placement, orientation, lens, camera height, and supported distance;
- background, illumination, and privacy requirements;
- fitted-clothing, hair, footwear, and accessory rules;
- pose and breath instructions;
- required front/side/back sequence;
- full repositioning between repeat sessions;
- handling of camera permission, interruption, low storage, thermal state, and
  LiDAR fallback;
- what assistance is permitted and how it is recorded;
- retake limits and whether a retake is user- or gate-initiated; and
- when a capture is withheld rather than repeated.

Every saved session retains its actual route and device class. A failed LiDAR
attempt that completes as camera-guided belongs to the camera-guided analysis
stratum.

## 11. Data collected

For each session, retain only approved data needed for the study:

- coded participant/session identifiers;
- raw Axis source frames and privacy-stripped research copies;
- actual acquisition route, device hardware identifier, OS/app version;
- camera calibration and depth/confidence evidence when captured;
- capture-quality result, issues, retakes, and withholding/failure state;
- algorithm and metric-definition provenance;
- candidate values and input confidence;
- raw reference replicates, operator IDs, equipment/calibration record;
- timing, visit, environment, and protocol-deviation fields; and
- approved cohort variables required for planned analyses.

Research transfer, retention, access control, encryption, withdrawal, and
deletion must be approved before collection. Production telemetry must not
receive raw body images, depth, or candidate measurements.

## 12. Outcomes

### 12.1 Primary agreement outcomes

For every metric-route claim unit, with difference defined as
`Axis estimate − reference`:

- mean absolute error (MAE);
- root mean square error (RMSE);
- mean signed bias;
- sample standard deviation of paired differences;
- Bland-Altman 95% limits of agreement (`bias ± 1.96 × SD`); and
- confidence intervals calculated by the pre-registered method.

Bland-Altman outputs are descriptive agreement statistics, not proof of
interchangeability.

### 12.2 Primary repeatability outcomes

Using repeats with full repositioning:

- pooled within-subject standard deviation;
- repeatability coefficient where pre-specified;
- standard error of measurement (SEM); and
- minimum detectable change at 95% confidence,
  `MDC95 = 1.96 × sqrt(2) × SEM`.

The pooled within-subject method is preferred when raw repeats are available. If
an ICC-derived SEM is used, the ICC model, agreement/consistency choice, single
versus average measure, and confidence interval method must be pre-specified.
ICC is secondary and will not replace direct error/repeatability reporting.

### 12.3 Reliability and operational outcomes

- proportion of initiated sessions producing a complete saved capture;
- proportion passing the capture-quality gate;
- proportion producing a candidate;
- proportion eligible under the frozen validation operating range;
- user- and gate-initiated retakes per completed session;
- missing/corrupt payload and algorithm-failure rates;
- route fallback rate; and
- capture and analysis duration on each device stratum.

Every denominator will be reported. Withholding is not silently removed from the
accuracy dataset.

### 12.4 Planned cohort/device outcomes

Report the primary outcomes and yield, with uncertainty, for each pre-registered
device and participant slice. Sparse slices are labeled inconclusive. Exploratory
post-hoc slices are clearly separated from confirmatory analyses and cannot
create a release claim.

## 13. Statistical analysis plan

### 13.1 Analysis populations

The registration will define:

- **enrolled set:** everyone enrolled;
- **attempted-capture set:** everyone who begins the registered route;
- **complete-source set:** sessions containing all required saved views;
- **candidate set:** sessions on which the frozen algorithm returns a candidate;
  and
- **paired-reference set:** candidates with a valid frozen reference.

The flow between sets and every exclusion reason will be reported. Primary yield
uses the attempted-capture set; primary agreement uses the paired-reference set
with the pre-registered handling of missingness and sensitivity analyses.

### 13.2 Descriptive computation

The in-app `BodyValidationStatisticsCalculator` implements deterministic MAE,
RMSE, signed bias, paired-difference SD, conventional Bland-Altman limits, SEM,
and `MDC95`. It deliberately contains no pass/fail thresholds. Before use on
study outcomes, its implementation will be independently checked against a
second statistical environment using frozen fixtures.

### 13.3 Confidence intervals

The exact interval methods, bootstrap scheme if any, cluster/participant unit,
and number/seed of resamples will be fixed before registration. Repeated
observations from one participant must not be treated as independent people.

### 13.4 Multiplicity

The final protocol will name primary metric-route hypotheses and the familywise
or false-discovery control, if required. A nominally favorable result among many
metrics cannot be selected after the fact. Secondary and exploratory analyses
will be labeled accordingly.

### 13.5 Missing data and failures

- No missing estimate is replaced with zero.
- No failed or withheld capture is imputed into the primary accuracy analysis.
- Failure/withholding remains in the yield denominator.
- Reference missingness, technical corruption, participant withdrawal, and
  protocol deviations are reported separately.
- Any imputation or sensitivity analysis must be pre-specified and cannot be the
  sole basis for a pass.

### 13.6 Outliers

No paired observation is deleted solely because its error is large. Technical
exclusions require a pre-specified, auditable source-data rule applied without
knowledge of whether exclusion improves results. Analyses with and without any
permitted exclusions will be reported when specified.

## 14. Acceptance criteria

Exact numeric thresholds are intentionally **not supplied in this unregistered
draft**. They must be justified from intended use, reference error, user-facing
precision, and sample-size feasibility, then frozen before confirmatory outcomes
are available.

For each claim unit, the registration must fill this table:

| Criterion                                     | Frozen threshold required before registration |
| --------------------------------------------- | --------------------------------------------- |
| MAE and its confidence bound                  | TBD                                           |
| Absolute signed bias and its confidence bound | TBD                                           |
| Lower/upper limits of agreement               | TBD                                           |
| Within-subject SD / repeatability coefficient | TBD                                           |
| `MDC95`                                       | TBD                                           |
| Minimum complete-capture and candidate yield  | TBD                                           |
| Maximum critical failure/corruption rate      | TBD                                           |
| Device-stratum acceptance                     | TBD                                           |
| Pre-specified cohort disparity acceptance     | TBD                                           |
| Reference-repeatability adequacy              | TBD                                           |

A claim passes only if **all** mandatory criteria pass for that exact
metric/route/version/scope. A favorable average cannot offset a failed safety,
yield, repeatability, device, or fairness criterion.

Possible decisions are:

- **Pass:** every registered criterion passes; a narrow evidence-backed claim
  may be considered.
- **Fail:** at least one mandatory criterion fails; the metric remains withheld.
- **Inconclusive:** insufficient precision, reference inadequacy, sparse stratum,
  protocol breach, or unresolved data-integrity issue; the metric remains
  withheld and requires a new/amended study.

There is no "almost passed" user-facing state.

## 15. Longitudinal-change claim

Cross-sectional agreement does not automatically validate progress tracking.
Numeric change requires a separate registered decision based on repeatability.

Before Axis may label change for a metric:

- both sessions must individually satisfy the released metric gate;
- metric definition, route, capture kind, algorithm version, unit, estimate kind,
  and supported device scope must be compatible;
- route-specific `MDC95` must be registered from appropriate repositioned
  repeatability data;
- the direction and interval calculation must be frozen; and
- changes whose magnitude does not exceed the registered threshold must be
  labeled **no reliable change**, not improvement or regression.

Until this separate claim passes, Body Changes remains visual-only.

## 16. Safety, privacy, and stopping rules

- The approved consent must explain full-body photography, optional depth,
  reference measurements, storage, retention, access, withdrawal, and deletion.
- Participants may stop any capture or reference measurement without penalty.
- No capture should require unsafe balance, painful positioning, or removal of
  mobility support beyond the approved accommodation policy.
- Incidental medical interpretation is not provided.
- Enrollment/data collection pauses for a material privacy breach, systematic
  source corruption, incorrect app build, reference-equipment failure, or a
  protocol deviation that could invalidate the claim.
- The accountable study owner and ethics/privacy reviewer decide restart or
  termination under the frozen governance plan.

## 17. Amendments and reproducibility

Before registration, edits are allowed and recorded in draft history. After
registration:

- every amendment receives a version, date, rationale, and statement of whether
  any outcomes were visible;
- outcome-informed changes are exploratory and require a new confirmatory set;
- the original protocol, analysis code, exclusions, and report remain archived;
  and
- results are reproducible from the locked, access-controlled dataset and frozen
  analysis environment.

Material changes to capture instructions, quality thresholds, anatomical
definitions, scaling, segmentation, landmarks, depth fitting, uncertainty,
algorithm version, supported device scope, or OS-dependent processing require a
new validation or a separately registered bridge study.

## 18. Evidence and product release procedure

After analysis, an independent reviewer will produce a signed evidence report
containing:

- protocol/registration identifiers and amendments;
- exact claim unit;
- participant flow and all failure/exclusion counts;
- reference reliability;
- every registered primary/secondary result with confidence intervals;
- device and planned cohort slices;
- protocol deviations and sensitivity analyses;
- pass/fail/inconclusive adjudication against the frozen table; and
- limitations and approved user-facing claim language.

Only a **Pass** may create a `BodyMetricValidationClaim`, and that registry entry
must be narrower than or equal to the studied scope. It must include the exact
metric-definition version, algorithm identifier/version, supported route,
minimum input confidence, evaluated date, outcome, and non-empty evidence
reference.

A signed report still does not bypass application guardrails. Code review and
tests must prove unsupported sessions remain withheld.

## 19. Registration readiness checklist

The protocol is not ready to execute until every item is complete:

- [ ] Study owner and independent statistical reviewer assigned.
- [ ] Ethics/privacy determination complete and consent approved.
- [ ] Intended-use claim and supported population frozen.
- [ ] Metric landmark appendix complete.
- [ ] Algorithm, metric definitions, build, routes, devices, and OS frozen.
- [ ] Development/calibration set separated from confirmatory set.
- [ ] Reference procedure, operator training, and adjudication frozen.
- [ ] Capture/reposition/visit schedule frozen.
- [ ] Recruitment strata and sample-size calculation complete.
- [ ] Primary outcomes, interval methods, missingness, outliers, and multiplicity
      rules frozen.
- [ ] Numeric acceptance thresholds and fairness/yield rules frozen.
- [ ] Statistical code independently verified.
- [ ] Data security, retention, withdrawal, and deletion plan approved.
- [ ] Public or approved registry entry timestamped before confirmatory outcomes.

## 20. Current declaration

As of this draft:

- the implementation and automated engineering foundation exist;
- the validation-statistics code has synthetic tests;
- no human validation dataset has been collected under this protocol;
- no acceptance thresholds have been registered;
- no evidence report exists;
- no `BodyMetricValidationClaim` is authorized; and
- no Body measurement or numeric change should appear in the product.

The only supported current Body claims are honest capture provenance, protected
photo history, and visual comparison.
