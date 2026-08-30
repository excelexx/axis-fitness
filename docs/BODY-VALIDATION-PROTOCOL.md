# Axis Body Measurement Validation Protocol

## 1. Purpose

This protocol defines the evidence required before Axis presents a Body-derived
numeric metric or a longitudinal-change claim to users. It applies to each metric
individually. A successful capture flow, compelling dashboard, or plausible model
output is not validation.

Axis Body measurements are photographic progress measurements, not clinical or
diagnostic measurements. No result may imply health status, body composition, or
medical assessment.

## 2. Current implementation boundary

Axis currently provides protected capture storage, capture-quality evidence,
candidate analysis features, record history, exports, deletion, and conservative
comparison states. Candidate features are not released as validated body
measurements. The app must show unavailable/recapture states where the protocol
has not established a valid claim.

## 3. Unit of validation and frozen artifacts

The unit is one named metric produced by one frozen pipeline version. Before data
collection, freeze and publish:

- intended use, unit, population, and supported devices/capture route;
- anatomical definition, pose and framing requirements, calibration assumptions,
  preprocessing, estimator code/model version, and quality thresholds;
- reference method and its reliability evidence;
- scan schedule, randomisation, blinding, data dictionary, and analysis code;
- primary outcomes, acceptance criteria, sample-size rationale, exclusions,
  missing-data handling, and amendment process.

A software change that alters any frozen artifact creates a new validation
version; it does not inherit the earlier result by default.

## 4. Candidate metrics

Candidate metrics must have a user-relevant purpose and a credible reference
procedure. Axis should prefer a small set with a clear failure mode over many
unvalidated contour outputs. Metrics that require scale, depth, a body landmark,
or a stable pose must explicitly withhold output when that requirement is absent.

## 5. Study design

Use a prospective, preregistered repeated-measures study. Each participant should
complete at least two Axis captures within the repeatability window, with
repositioning between captures, and the defined reference procedure on the same
visit. Collect a longitudinal subset with an interval sufficient to distinguish
meaningful change from capture noise.

Randomise or counterbalance capture/reference order where feasible. Blind
reference assessors to Axis results and Axis result reviewers to reference values
until the frozen analysis is complete. Record device, capture route, lighting,
clothing/occlusion, pose quality, and all failure/recapture events.

Recruit across the intended population and report performance by relevant body,
skin, mobility, clothing, device, and environment strata. Do not collapse a weak
subgroup result into a single headline statistic.

## 6. Outcomes and analysis

For every candidate metric, report:

- completion and quality-gate pass rates, with reasons for failure;
- agreement with the reference: bias, limits of agreement, error distribution,
  and confidence intervals;
- within-person repeatability after repositioning, including ICC where suitable;
- calibration and estimator-version effects;
- subgroup/device performance and uncertainty;
- the smallest detectable change and the false-change rate for longitudinal use.

Define analysis populations before review: enrolled, attempted capture,
quality-passing, reference-valid, and per-protocol. Keep failures in the report;
do not silently exclude them because they harm agreement. Predefine handling for
missing data, outliers, repeated visits, multiplicity, and protocol deviations.
Use bootstrap or other justified confidence intervals where distributional
assumptions are not warranted.

## 7. Acceptance and release

A metric is eligible for a limited release only when the preregistered agreement,
repeatability, coverage, and failure-rate thresholds are met for its intended
population and capture route. The product review must confirm that:

1. the UI exposes uncertainty and unsupported conditions;
2. wording matches the validated metric and does not make clinical claims;
3. test fixtures prove the gate is enforced for missing calibration, low quality,
   incompatible versions, and failed comparison states; and
4. privacy, local-storage, export, app-lock, and deletion behaviour remain
   correct for the newly collected evidence.

Longitudinal direction or magnitude is a separate release decision. It requires
evidence that observed change exceeds repeatability noise and remains interpretable
across capture and estimator versions.

## 8. Safety, privacy, and reproducibility

Study consent must explain that Body photos can be sensitive, that Axis is not a
medical device, and how capture data, reference data, and exports are protected.
Use account-scoped protected storage, restrict access to study data, and never
upload routine Body scans to Firebase or a model provider.

Archive the preregistration, frozen code identifiers, protocol version, analysis
outputs, deviations, and metric-by-metric release decision. Publish a concise
user-facing statement of what was validated, for whom, and what remains unknown.

## 9. Current declaration

No Axis Body metric is validated for clinical use. Until this protocol is executed
and its release criteria are met, the product remains a protected visual progress
record with capture-quality guidance and validation-gated candidate analysis.
