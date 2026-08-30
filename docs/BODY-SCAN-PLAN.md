# Axis Body: Scan and Progress Roadmap

Status: active implementation plan
Scope: the **Body** tab only

## Product contract

Axis Body helps a person compare their own body over time. It must never turn an
unvalidated image estimate into a precise-looking measurement. Photos, calibrated
camera captures, LiDAR depth, derived measurements, and confidence are separate
data products and must be labeled as such.

The handoff remains the visual source of truth: dashboard first, Body's warm
orange/coral accent, strong editorial hierarchy, fill-based card separation, no
decorative borders or shadows, generous spacing and touch targets, and layouts
that remain inside the phone's safe areas and above the bottom bar.

## Current implementation

The following is already working in the Body tab:

- A dashboard-first flow with empty measurement skeletons, photo/history entry
  points, a corner add button, and a first-scan coach mark that dims the rest of
  the dashboard.
- A scan chooser with two honest acquisition choices:
  - **Progress photos:** rear-camera front and back photos.
  - **Full body scan:** guided front, side, and back ARKit captures.
- Preparation guidance, optional height entry, a large circular Start control,
  and capture UI kept within the top and bottom safe areas.
- Real rear-camera capture rather than placeholder images, with a countdown,
  live preview, permission recovery, and per-view progress.
- Review, retake, discard, and accept controls before any frame is saved.
- A first on-device capture-quality gate using Apple Vision body-pose points:
  missing body/head/feet blocks acceptance, while edge framing, unclear torso,
  multiple people, distance, and extreme lighting produce retake guidance. The
  versioned result is stored with each frame.
- A capability-aware full-scan route:
  - LiDAR-capable devices save RGB, scene depth, depth confidence, camera
    intrinsics, and camera transform for each held view.
  - Other supported devices save calibrated RGB views and do not claim to have
    measured metric depth.
- Account-scoped on-device persistence for the capture index, full-resolution
  JPEGs, thumbnails, and optional depth data. Files use complete file protection
  while the phone is locked, and the Body capture directory is excluded from
  device backups.
- A real photo timeline backed by saved sessions and thumbnails. Dashboard photo
  previews can show captured data independently of whether measurement analysis
  exists.
- A save/readout state that describes what was actually captured and explicitly
  withholds unvalidated measurements.

This is an acquisition and history foundation. It is **not yet a validated 3D
body-measurement system**.

## Phase 1 — Capture-quality gates

Goal: prevent inconsistent or unusable frames from reaching analysis.

Status: **in progress.** Post-capture whole-body framing and extreme-light checks
are implemented. Live pre-shutter guidance, blur, device level/stillness,
orientation classification, depth-confidence coverage, fixture tests, and
accessibility validation remain.

### Build

- Add on-device person segmentation and body-pose checks for every required view.
- Gate capture on:
  - the whole body being visible, including head and feet;
  - the requested front, side, or back orientation;
  - a repeatable neutral pose and arm position;
  - acceptable sharpness, exposure, and highlight/shadow clipping;
  - minimal occlusion and a sufficiently plain background;
  - camera roll/level, subject distance, and short-term device stillness;
  - sufficient LiDAR depth and confidence coverage when using the LiDAR route.
- Turn failed checks into one clear instruction at a time, then provide an
  accessible retake path. Do not block progress for a check that cannot be
  evaluated reliably; label it unavailable instead.
- Save quality scores and failure reasons with each frame so later analysis and
  support logs can explain why a result was accepted or rejected.
- Define a repeatable capture protocol: similar clothing, lighting, distance,
  pose, time of day, and camera height. Surface it briefly before repeat scans.

### Exit criteria

- No accepted session is missing a required view.
- Quality decisions are deterministic and covered by unit tests and a labeled
  image fixture set.
- Poor capture conditions lead to actionable guidance, not a false result.
- The flow remains usable with VoiceOver, Dynamic Type, and at least 44-point
  touch targets.

## Phase 2 — Measurement engine

Goal: derive only measurements that the available sensor data can support.

### Shared preprocessing

- Preserve the unmodified source capture and run analysis on derived working
  copies.
- Normalize orientation and map every mask, keypoint, RGB pixel, and depth sample
  into a documented coordinate system.
- Segment the person, detect anatomical landmarks, reject obstructed regions, and
  record the model/pipeline version with every result.
- Keep visual progress comparisons available even when measurement extraction
  fails.

### LiDAR-assisted route

- Filter depth using ARKit confidence and reject missing or unstable regions.
- Back-project valid depth with camera intrinsics to produce per-view body point
  samples.
- Align front, side, and back observations using camera transforms, landmarks,
  silhouettes, and capture metadata.
- Account for the fact that a person is non-rigid between held views. Do not
  naively merge separate-time frames or describe the result as a complete mesh.
- Estimate candidate circumferences and widths only where depth coverage and
  landmark confidence are adequate. Carry sensor and fitting uncertainty into
  every reported value.

LiDAR provides metric depth, but it does not by itself guarantee accurate waist,
chest, hip, arm, thigh, or calf measurements. Those outputs still require a
validated anatomical fitting method.

### Camera-only route

- Use calibrated RGB, silhouettes, landmarks, known image geometry, and the
  optional user-provided height prior.
- Start with scale-independent shape ratios and repeatable silhouette changes.
- Treat any height-scaled circumference or volume as an estimate with explicit
  uncertainty. Never label camera-only input as measured depth.
- Consider a parametric human-body model only after its licensing, on-device
  performance, demographic behavior, and validation are understood.
- Do not use live-human photogrammetry/Object Capture as a shortcut: motion
  between views breaks the rigid-scene assumption.

### Result model

Each candidate metric should store:

- value and unit;
- acquisition route and device class;
- analysis-model version;
- quality/confidence score and uncertainty interval;
- anatomical landmark definition;
- failure/withheld reason when no result is safe to show.

### Exit criteria

- The same raw session produces reproducible versioned results.
- LiDAR and camera-only outputs are visibly and semantically distinguishable.
- No metric can reach the UI without a confidence value, provenance, and a
  validation status.

## Phase 3 — Longitudinal comparison

Goal: show meaningful personal change rather than camera noise.

### Build

- Compare like with like: the same measurement definition, route, orientation,
  and compatible pipeline version.
- Align repeat sessions before generating overlays or silhouette differences.
- Establish a baseline only from an accepted, sufficiently confident session.
- Store and display absolute change, percentage change where appropriate,
  uncertainty, and the date interval.
- Compute a minimum detectable change for each metric and device route. Values
  below it should read as **no reliable change**, not as progress or regression.
- Let people compare photos even when numeric comparison is withheld.
- Explain confidence in plain language and offer a rescan when capture conditions
  are not comparable.

### Exit criteria

- No chart fabricates zeros for missing or rejected sessions.
- Pipeline upgrades do not silently compare incompatible values.
- A user can understand whether a change is likely real without interpreting a
  statistical score.

## Phase 4 — Validation study

Goal: establish which measurements and change signals Axis can responsibly ship.

### Protocol

- Pre-register measurement landmarks, capture instructions, success thresholds,
  and exclusion rules.
- Recruit across supported phone generations, LiDAR and camera-only devices,
  body shapes and sizes, heights, skin tones, clothing conditions, mobility
  needs, and gender presentations.
- Capture repeated sessions per person, with same-operator and different-operator
  reference measurements where relevant.
- Compare against a documented reference method such as trained tape
  measurements and, for a representative subset, a validated body scanner.
- Measure repeatability and agreement using MAE/RMSE, systematic bias,
  Bland-Altman limits, ICC, standard error of measurement, and minimum detectable
  change.
- Analyze failures and accuracy by device route and participant cohort, not only
  as an overall average.
- Run a smaller regression set whenever the analysis model changes.

### Decision rule

Ship each metric independently. A metric that fails its pre-set accuracy,
repeatability, or fairness threshold remains withheld even if other measurements
pass. Body-fat percentage, fitness ratings, posture diagnoses, and medical claims
are out of scope unless separately supported and validated.

## Phase 5 — Privacy, ownership, export, and deletion

Goal: give the user clear control over highly sensitive body data.

### Build

- Add deletion for one session, all Body history, and account deletion, including
  thumbnails, depth/confidence files, indexes, derived measurements, and temporary
  analysis artifacts.
- Add an explicit export flow. Define a documented package containing selected
  images plus machine-readable metadata/measurements (JSON and optionally CSV),
  with depth data opt-in rather than assumed.
- Verify the current device-backup exclusion with migration and device tests,
  document it in user-facing privacy copy, and keep exports explicitly opt-in.
- Strip unnecessary image metadata and never place raw body images in analytics,
  crash reports, logs, or notification previews.
- Use protected temporary files and remove them after processing, cancellation,
  failure, or export.
- If sync or cloud analysis is introduced later, require separate informed
  consent, encryption, retention rules, deletion propagation, and updated copy.
  Do not silently broaden the current local-storage model.
- Add privacy-copy tests so the UI describes each route's actual behavior.

### Exit criteria

- Automated tests prove that deleting a session removes every associated file.
- Export and deletion work while offline and fail safely.
- Product copy, system permission copy, storage behavior, and any privacy policy
  agree exactly.

## Phase 6 — Populate the Body UI

Goal: replace skeletons only with results that earned their place.

- Keep measurement cards and trend charts as skeleton/empty states until the
  corresponding metric passes validation.
- Populate the dashboard from stored, versioned analysis results; never from demo
  constants.
- Preserve real photo previews and the timeline independently of numeric results.
- Add a measurement detail view with location guidance, baseline/latest values,
  confidence, uncertainty, and why a result may be withheld.
- Add a Body Changes comparison for compatible sessions, including photo/outline
  overlays and honest no-reliable-change states.
- Label LiDAR-assisted versus camera-only results without implying that one phone
  model guarantees accuracy.
- Continue following the handoff's spacing, typography, color, border/shadow, and
  safe-area rules across empty, loading, error, permission, and populated states.

## Launch criteria

The Body feature is ready for a measurement-enabled release only when:

- capture-quality gates pass on every supported device class;
- every visible number is derived from real stored data and includes provenance;
- each shipped metric meets its pre-registered validation threshold for its
  advertised acquisition route;
- changes smaller than measurement noise are not presented as progress;
- unsupported, low-confidence, or incompatible results are withheld clearly;
- capture, save, restore, export, and deletion have automated coverage;
- a completed privacy/security review covers images, depth, measurements,
  backups, logs, and account deletion;
- accessibility, safe-area layout, camera permissions, interruptions, low
  storage, thermal pressure, and recovery paths pass device testing;
- no part of the Body tab requires placeholder measurements or demo values.

Until those conditions are met, the honest shipped experience is progress
capture and photo history with measurement cards left intentionally empty.
