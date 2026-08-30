# Axis Body: Scan and Progress Plan

- Status: **implementation foundation and foundation tests complete**
- Measurement status: **no Body measurement is validated or enabled for display**
- Scope: the **Body** tab only
- Last updated: 2026-08-30

## 1. Product contract

Axis Body is a private, longitudinal record of a person's own body. Its first
useful product is repeatable progress photography. Metric estimates are a later,
separately gated capability.

The Body tab must preserve these rules:

- A photograph is a photograph, calibrated RGB is calibrated RGB, and LiDAR
  depth is depth. The UI must not blur those data products together.
- Sensor availability is not measurement accuracy. A Pro iPhone can provide
  depth, but it cannot by itself validate a waist, chest, hip, limb, volume, or
  body-composition estimate.
- Camera-only captures never claim fabricated depth or metric 3D.
- A candidate produced by an algorithm is not automatically a user-facing
  result. Every displayed metric requires an exact metric-definition,
  algorithm-version, and acquisition-route validation claim with an evidence
  reference.
- Input confidence describes the source evidence, not measurement accuracy.
- Photos may remain useful when all numeric analysis is withheld.
- Missing, rejected, incompatible, or unvalidated data is shown as unavailable
  or withheld; it is never converted to zero or a demo number.
- Body-fat percentage, wellness scores, body-shape ratings, posture diagnoses,
  fitness ratings, and medical claims are out of scope unless independently
  specified and validated.

The design handoff remains the visual source of truth: dashboard first, Body's
warm orange/coral accent, strong editorial hierarchy, fill-based separation,
no decorative borders or shadows, generous spacing, and controls that remain
inside the phone's safe areas and clear of the system tab bar.

## 2. Current release boundary

The implementation foundation is complete. It supports capture, protected local
history, photo comparison, guarded analysis records, export, and deletion. It is
not a validated anthropometric product.

| Capability                           | Current status                   | User-visible claim allowed                                             |
| ------------------------------------ | -------------------------------- | ---------------------------------------------------------------------- |
| Guided progress photos               | Implemented                      | Real front/back photos and dates                                       |
| Camera-guided full capture           | Implemented                      | Calibrated front/side/back RGB views                                   |
| LiDAR-assisted full capture          | Implemented on supported devices | Saved RGB/depth provenance when depth was actually captured            |
| Live/post-capture quality evidence   | Implemented foundation           | Capture guidance and input-quality status only                         |
| Protected account-scoped history     | Implemented                      | Saved locally for the signed-in account                                |
| Photo timeline and visual comparison | Implemented                      | Same-angle visual comparison                                           |
| Candidate analysis record            | Implemented foundation           | No candidate is shown without a validation claim                       |
| Circumference extraction             | Not implemented for release      | Withheld                                                               |
| Body composition or fitness score    | Not in scope                     | Never shown                                                            |
| Numeric longitudinal change          | Guarded but not enabled          | Visual-only until route-specific repeatability and MDC are established |
| Validation study                     | **Not executed**                 | No measurement claim                                                   |

## 3. Delivered implementation foundation

### 3.1 Dashboard and navigation

- The Body tab opens on a dashboard rather than directly in the camera.
- Loading, empty, and populated dashboard states are backed by the protected
  Body library.
- A bounded **New body scan** action lives inside the Body dashboard; there is
  no floating global add control or first-run coach in this release.
- Its chooser offers two explicit choices:
  - **Progress photos:** guided front and back photographs.
  - **Full body scan:** guided front, side, and back held views using the most
    complete route the device can actually supply.
- Saved sessions drive the check-in count, dates, photo previews, Body Changes,
  photo timeline, measurement-status screens, and data-management route.
- Measurement cards remain withheld unless a stored analyzed metric passes the
  release gate.

### 3.2 Capture routes

The source route is stored from the media that was actually persisted, not from
marketing language or phone model alone.

#### Progress-photo route

- Rear-camera front and back photographs.
- Live preview, countdown, review, retake, discard, and accept controls.
- High-resolution source JPEG plus a smaller dashboard thumbnail.
- No depth and no circumference claim.

#### Camera-guided route

- Front, side, and back RGB views with camera calibration where available.
- Optional user-entered height is stored as provenance; analysis version 0.1
  does not consume it.
- The route does not claim metric depth, a rigid photogrammetric reconstruction,
  or a complete mesh. A moving person across held views violates the rigid-scene
  assumption used by conventional photogrammetry.

#### LiDAR-assisted route

- Front, side, and back RGB views.
- Scene depth, confidence, intrinsics, transforms, tracking evidence, and source
  geometry are saved when present for every required held view.
- If usable depth does not arrive, the capture can continue honestly as the
  camera-guided route.
- LiDAR evidence remains input data. Anthropometric fitting and validation are
  still required before any metric is released.

### 3.3 Capture-quality foundation

The capture flow now records versioned evidence instead of a single unexplained
"good scan" flag.

- Throttled live Vision pose assessment provides framing guidance such as move
  back, move closer, or keep one person in frame.
- Core Motion records phone roll and a short-term motion score.
- Post-capture checks evaluate:
  - whether a person was found and whether multiple people were present;
  - head, feet, and torso landmark visibility;
  - proximity to the frame edge and subject scale;
  - requested-view orientation evidence;
  - mean luminance, shadow/highlight clipping, and sharpness;
  - person-mask coverage;
  - phone level/stillness and AR tracking state;
  - finite depth and medium/high-confidence coverage for LiDAR captures.
- Missing full-body evidence, multiple people, blur, excessive roll/motion,
  limited tracking, and inadequate LiDAR coverage can block acceptance.
- Other uncertain checks provide retake guidance without pretending the check is
  anatomically authoritative.
- The analyzer version, issues, quality score, and sensor evidence are stored
  with the source frame. The score is explicitly input quality, not accuracy.

This is a conservative capture gate, not a validated predictor of measurement
error. Its thresholds must be evaluated during the future study.

### 3.4 Protected persistence and recovery

- Body files are separated by account under application support.
- The session index, source images, thumbnails, optional depth/confidence, and
  analysis records use complete file protection while the phone is locked.
- The Body directory is excluded from device backups.
- Persisted JPEGs are re-encoded without source GPS, TIFF, IPTC, auxiliary EXIF,
  or other unnecessary source metadata.
- Source image dimensions, native sensor geometry, display rotation, capture
  time, calibration, tracking, capture device class, and analysis provenance are
  retained explicitly where needed.
- The session index has a protected backup. A corrupt primary index can recover
  from that backup, and lossy decoding can preserve valid sessions while
  skipping a damaged record.
- Thumbnail and full-image caches are bounded and are not the source of truth.

### 3.5 Analysis and release guard

Analysis version `0.1.0` is an on-device evidence foundation. It:

- hashes and inventories source payloads;
- records saved quality, pose landmarks, depth-payload state, route, device
  class, OS version, Vision revision, metric-definition version, and algorithm
  version;
- may calculate two scale-independent 2D landmark-ratio candidates for internal
  evaluation;
- emits planned circumference metrics as not implemented/withheld;
- ships with an empty validation registry; and
- does not reconstruct a mesh, infer body composition, or claim clinical
  accuracy.

Defense in depth requires all of the following before a candidate can be shown:

1. a finite candidate exists;
2. the complete saved-input quality gate accepts the session;
3. the exact metric definition and algorithm version match a validation claim;
4. the claim explicitly supports the saved acquisition route;
5. the claim has a non-empty evidence reference;
6. candidate input confidence meets the registered minimum; and
7. no withholding reason remains.

A decoded or forged `eligibleEstimate` flag alone cannot unlock the UI.

### 3.6 Longitudinal comparison foundation

- Same-angle photos remain inspectable even when numeric comparison is
  unavailable.
- Baseline selection prefers matching capture kind, route, and device class.
- The comparison engine records incompatibilities including missing views,
  rejected/unavailable quality, different route or device class, and different
  analysis version.
- Candidate metric pairs must match route, capture kind, algorithm, metric
  definition, unit, and estimate kind.
- Numeric change remains visual-only even after an accuracy claim until a
  route-specific minimum detectable change is established by repeatability data.

### 3.7 Ownership, export, and deletion

- A user can select sessions, export selected history, or export all Body
  history.
- Export produces a temporary ZIP containing privacy-stripped images and a
  machine-readable manifest.
- Raw depth and confidence are excluded by default and require an explicit
  opt-in.
- Temporary export artifacts are protected and cleaned after sharing,
  cancellation, explicit cleanup, expiration, or object teardown.
- One-session deletion removes all Body-owned source images, thumbnails,
  depth/confidence, and analysis records.
- Delete-all removes every Body session while leaving other tabs untouched.
- Journaled deletion resumes cleanup after interruption, avoiding an index that
  says data is gone while orphaned Body media remains.
- Account deletion includes Body-owned files through the account cleanup path.

## 4. Completed foundation test suite

The iOS release-preparation suite contains 13 automated tests for the completed
foundation. These tests are engineering verification, **not human-subject
measurement validation**.

The suite verifies:

1. a forged release flag cannot bypass missing validation evidence;
2. a correctly evidenced gate is structurally eligible;
3. different acquisition routes never become numeric change;
4. synthetic agreement fixtures produce deterministic MAE, RMSE, bias, and
   Bland-Altman calculations;
5. non-finite validation input is rejected;
6. media inventory rejects path traversal;
7. saving and reloading a complete capture works and source metadata is stripped;
8. per-session deletion removes owned media and its deletion journal;
9. delete-all removes all owned files and recreates an empty capture directory;
10. interrupted deletion cleanup resumes on the next load;
11. export creates a ZIP and explicit cleanup removes its workspace;
12. raw depth is excluded from the default export inventory; and
13. corrupt-index backup recovery and lossy damaged-record recovery preserve
    valid sessions.

Passing these tests means the guardrails behave as designed on synthetic and
temporary-file fixtures. It does not mean that a body metric is accurate,
repeatable, fair, clinically useful, or validated on any person or phone.

## 5. Remaining work

### Phase A — Release hardening for capture and photo history

Status: **required before broad release of the capture foundation.**

- Complete a physical-device matrix across the minimum supported iOS version,
  compact and large screens, camera-only phones, and LiDAR-capable phones.
- Test permissions, interruptions, background/foreground transitions, low
  storage, thermal pressure, camera failure, partial/corrupt media, and recovery.
- Complete VoiceOver, Switch Control, Dynamic Type, contrast, Reduce Motion,
  keyboard, safe-area, and system-tab-bar verification.
- Add labeled image fixtures for every blocking/advisory quality issue and test
  threshold behavior across body presentations, clothing, mobility aids,
  lighting, and backgrounds.
- Verify that user-facing route, privacy, loading, and failure copy always
  describes actual saved data.

This phase can ship honest capture and photo history; it cannot unlock metrics.

### Phase B — Candidate measurement research

Status: **not a user-facing capability.**

- Freeze anatomical definitions before implementing each extractor.
- Build LiDAR and camera-guided candidates separately; never calibrate one route
  and generalize the claim to the other.
- Preserve source captures and run versioned analysis on derived working data.
- Quantify how segmentation, pose, landmark placement, clothing, camera setup,
  depth holes, and non-rigid movement affect each metric.
- Estimate uncertainty without using the capture-quality score as a substitute.
- Use separate development/calibration data. Do not tune on the future locked
  validation set.
- Review model/data licenses, demographic behavior, on-device performance, and
  privacy before adopting a parametric human model.

Candidate values remain private engineering evidence throughout this phase.

### Phase C — Freeze and register the validation protocol

Status: **draft exists; not registered.**

Before collecting validation outcomes, complete
`docs/BODY-VALIDATION-PROTOCOL.md` by freezing:

- metric landmark definitions;
- algorithm and metric-definition versions;
- supported device and route strata;
- reference method and operator training;
- capture and repeatability schedule;
- sample-size calculation;
- exclusion and missing-data rules;
- primary endpoints and confidence intervals;
- accuracy, repeatability, yield, and fairness thresholds; and
- evidence/report ownership and amendment rules.

Any change after registration must be dated, justified, and treated as an
amendment. Outcome-driven threshold changes invalidate the confirmatory claim.

### Phase D — Execute the validation study

Status: **not started.**

- Obtain the required ethics/privacy review and informed consent.
- Recruit the pre-specified device-route and participant strata.
- Collect blinded reference and repeated Axis measurements under the frozen
  protocol.
- Lock the dataset before confirmatory analysis.
- Report accuracy, bias, limits of agreement, repeatability, MDC, failure rate,
  and planned cohort slices for every metric/route/version independently.
- Publish failures and exclusions as well as successful results.

### Phase E — Metric-by-metric release decision

Status: **blocked on Phase D.**

Each metric is adjudicated independently. A metric is enabled only when the exact
metric definition, algorithm version, acquisition route, device scope, and input
confidence range pass every pre-registered threshold.

On a pass:

- archive a signed validation report;
- add a narrow validation-registry claim with its evidence reference;
- display the estimate as an estimate, with provenance and uncertainty copy;
- retain withholding for unsupported routes/devices/inputs; and
- add regression fixtures before changing the algorithm.

On a fail or inconclusive result, the metric remains withheld. Other metrics do
not inherit the pass.

### Phase F — Numeric longitudinal change

Status: **blocked on route-specific repeatability evidence.**

- Establish within-person repeatability for each released metric and route.
- Register standard error of measurement and `MDC95` for compatible versions.
- Compare only like-with-like sessions.
- Present changes below the registered threshold as **no reliable change**, not
  progress or regression.
- Require revalidation or a documented bridge study after material pipeline,
  metric-definition, capture-protocol, OS-processing, or device-scope changes.

## 6. Measurement-enabled launch gates

No Body measurement can be enabled until all applicable gates pass:

- the exact metric extractor is implemented and versioned;
- capture-quality and payload checks pass for the source session;
- the validation protocol was frozen before confirmatory outcome analysis;
- the study was executed on the advertised route/device scope;
- all pre-registered accuracy, repeatability, yield, and fairness criteria pass;
- uncertainty and route-specific limitations are documented;
- a signed evidence report exists and is referenced by the validation registry;
- comparison has a registered minimum detectable change before labeling change;
- privacy, export, deletion, migration, security, accessibility, and device QA
  pass for the release build; and
- the UI contains no placeholders, demo values, fabricated zeros, or unsupported
  body-composition/fitness claims.

Until then, the honest Body product is protected progress capture, photo history,
and visual comparison with measurement cards intentionally withheld.
