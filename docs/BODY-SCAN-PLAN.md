# Axis Body: Scan and Progress Plan

## 1. Product contract

Axis helps a person build a comparable visual record of their own body over time.
It may show height-scaled front/side silhouette values only as clearly labelled
approximate wellness estimates. It must not infer medical, diagnostic, exact,
tape-equivalent, validated, or change measurements when the evidence does not support them. The useful
unit of progress is a repeatable capture series, not a single impressive number.

Body owns capture, scan history, analysis, comparison, export, and deletion.
Today only summarizes relevant Body activity and reminders; it never starts a
scan without the person choosing the Body context first.

## 2. Current release boundary

The shipping foundation supports protected, account-scoped capture records,
quality feedback, a Body dashboard and timeline, guided capture routes, local
exports, and deletion. It can describe capture quality and preserve candidate
signals for validation. Approximate centimetre wellness estimates are explicitly
labelled with their input limitations. Axis does **not** promise tape-equivalent
accuracy, body composition, diagnosis, or a validated change score.

Where a result cannot be justified, the UI should say that it is unavailable and
explain the next useful capture step. It must not replace absence of evidence
with a plausible-looking value.

## 3. Delivered foundation

### Dashboard and navigation

- The Body destination owns all new-scan actions and shows the latest usable
  record, history, and progress context.
- Today ranks due or recent Body activity beside Face activity, record health,
  and reminders; it links into Body rather than embedding a capture flow.
- Shared adaptive surfaces keep the tab bar and dashboard readable on light and
  dark screens, with Liquid Glass used only for transient navigation and control
  surfaces rather than measurement content.

### Capture and quality

- Progress-photo, camera-guided, and supported LiDAR-assisted routes retain the
  evidence needed to judge a capture later.
- Quality checks record framing, pose, exposure, blur, occlusion, and comparable
  reference conditions. A failed or uncertain check remains visible as such.
- Raw depth is not exported by default. It is sensitive, device-specific, and
  useful only to specialist workflows.

### Protected persistence and ownership

- Records live in an account-scoped iOS directory derived from the Firebase UID.
- Files use complete Data Protection; Body capture storage marks material for
  backup exclusion where the store requires it.
- Export and deletion are explicit. Exports are plaintext outside Axis's
  protection boundary; deleting an account targets only that account's data.

### Analysis and comparison

- The analysis layer keeps deterministic quality evidence and candidate features
  separate from product claims.
- Longitudinal views can show comparable records and gaps in the record without
  treating a missing day or one reading as a trend.
- Numerical change, anatomical labels, and calibration-dependent outputs remain
  release-gated per metric.

## 4. Measurement release gate

A metric may be shown as exact, validated, tape-equivalent, or numeric change
only after all of the following are true:

1. Its input definition, capture protocol, preprocessing, and estimator are
   frozen and versioned.
2. The metric has a specified reference method and preregistered validation plan.
3. Repeatability, agreement, failure rate, demographic/device performance, and
   longitudinal sensitivity meet the acceptance criteria in the validation
   protocol.
4. The UI labels its units, uncertainty, limitations, and unsupported contexts.
5. Tests prevent a candidate or stale estimator from appearing as a validated
   result.

Until then, a candidate may appear only as an approximate wellness estimate when
its current capture-quality gates passed and the UI names the method's limits.
It is never presented as a product fact, validated result, or detected change.

## 5. Remaining work

### Phase A — capture and history hardening

- Test all capture routes on supported devices, orientations, lighting, clothing,
  mobility, and accessibility conditions.
- Improve recapture guidance and make comparability failures actionable.
- Confirm export/import and deletion behaviour across sign-in, sign-out, and
  restored-session transitions.

### Phase B — candidate metric research

- Select a small, user-relevant set of candidate metrics rather than measuring
  every visible contour.
- Freeze anatomical-band definitions, pose normalization, calibration rules,
  preprocessing, and estimator versions.
- Evaluate errors caused by distance, lens, device, clothing, posture, lighting,
  occlusion, and body diversity.

### Phase C — preregistration and validation

- Freeze the protocol in
  [`BODY-VALIDATION-PROTOCOL.md`](BODY-VALIDATION-PROTOCOL.md).
- Register the reference procedure, cohort, analysis populations, exclusions,
  sample size, acceptance thresholds, and amendment process before data review.
- Run blinded repeatability and agreement studies; publish the results and the
  metric-by-metric release decision.

### Phase D — longitudinal claims

- Validate that a change exceeds repeatability noise before presenting direction
  or magnitude.
- Preserve the scan and estimator versions used by each result so history remains
  interpretable when the analysis changes.
- Gate comparison copy separately from the initial metric release; agreement on
  a single visit does not prove useful change detection.

## 6. Launch criteria

No Body metric ships as numeric progress or validated/exact measurement until
its validation gate is met. A feature may ship earlier only if its copy
accurately describes it as capture guidance, record keeping, non-clinical visual
history, or an approximate wellness estimate with input limitations. Privacy, account
isolation, session behaviour, export warnings, and deletion tests are release
requirements for every phase.
