# Feet + Posture/Movement — Capability Dossier


> **Added 2026-08-31, and not folded into the text below.** **2 papers** were catalogued against this capability and are *not* discussed anywhere in this dossier. They are in [`../../reports/SOURCE_CATALOG.json`](../../reports/SOURCE_CATALOG.json) (filter on `capability`), tabulated in `reports/CAPABILITY_MATRIX.md` §19, and synthesised in [`../../reports/BROWNFIELD_EXPANSION_2026-08-31.md`](../../reports/BROWNFIELD_EXPANSION_2026-08-31.md).
>
> Every one carries `NOT MEASURED` for repeatability, and the paper rows record that the full text was not read. Treat them as a verified reading list, not as evidence.

Accessed/compiled: 2026-08-28. All dates in this document are ISO (YYYY-MM-DD).

## 1. Scope

This dossier covers two adjacent but distinct measurement families under one
surface, as assigned:

- **FEET**: smartphone-based foot metrology (length, width, girth, instep
  height), arch/pronation classification (arch height index, navicular drop,
  Foot Posture Index-6, footprint-derived indices — Cavanagh-Rodgers Arch
  Index, Chippaux-Smirak, Staheli), and flat-foot/pes-planus screening from
  images. Commercial retail foot scanners (Volumental, Aetrex Albert, Nike
  Fit, Snapfeet, esize.me, Feetz, Mysize, Neatsy) are surveyed for their
  capture protocol and any independent accuracy literature, primarily as
  competitive/architectural reference — almost none of them are adoptable
  because they are closed, cloud-dependent, or hardware-bound.
- **POSTURE / MOVEMENT**: 2D/3D pose estimation models (MediaPipe/BlazePose,
  MoveNet, RTMPose, ViTPose, YOLO-pose, OpenPose, Apple Vision body pose),
  markerless motion-capture validation (OpenCap, Theia3D, Pose2Sim,
  Sports2D) against marker-based gold standards, and the clinical
  photogrammetric-posture literature (craniovertebral angle for forward-head
  posture, SAPO/PAS software, Adams forward bend + scoliometer, shoulder/
  pelvic obliquity). Gait analysis from phone video is touched on but not
  exhaustively covered — see §7 Open Gaps.

**Explicitly out of scope** (boundary with neighbouring capability dossiers):
whole-body 3D mesh/shape models (SMPL/SMPL-X and body-composition estimation)
belong to `capabilities/body/`; generic 2D→3D lifting networks and depth
sensing hardware belong to `capabilities/depth/`; segmentation backbones used
to isolate the foot/body silhouette belong to `capabilities/segmentation/`;
frame-to-frame registration of the same physical target over weeks belongs to
`capabilities/registration/`. This dossier assumes those pieces exist
upstream and focuses on what is specific to feet and posture: which metric,
which manual-gold-standard protocol it approximates, and — critically — what
its published repeatability is.

The repo's existing `src/analysis/` (silhouette width → Ramanujan ellipse
circumference; YCbCr skin gate → blob count for lesions) and `src/goals/`
(rule-based NL goal parser) contain **no** foot- or posture-specific code
today; `grep` across `src/` turns up only incidental string matches (e.g. the
word "posture" inside unrelated CSS/module files, "foot" inside variable
names like "footer"). This is a genuine greenfield-within-brownfield gap for
the product; this dossier is written to be actionable for whoever implements
it first.

## 2. Candidate table

| Name | Kind | Input | Output | Platform | License (code / weights) | Maintained | Verdict |
|---|---|---|---|---|---|---|---|
| MediaPipe Pose Landmarker (BlazePose GHUM) | oss-model | 1 image/video frame | 33 landmarks (incl. heel, foot-index) | browser, ios, android, server-cpu | Apache-2.0 / Apache-2.0 | yes, active (last push 2026-08-28) | ADOPT (posture backbone) / TRIAL (foot seed points) |
| MoveNet (via TF.js `pose-detection`) | oss-model | 1 image/video frame | 17 COCO keypoints, no foot detail | browser | Apache-2.0 / Apache-2.0 | yes (tfjs-models pushed 2026-06-23) | TRIAL |
| RTMPose (mmpose) | oss-model | 1 image/video frame | 17–133 keypoints depending on config | server-gpu, server-cpu, android (via ncnn/ONNX) | Apache-2.0 / Apache-2.0 | yes, active (pushed 2025-08-04) | TRIAL |
| ViTPose / ViTPose++ | oss-model | 1 image/video frame | 17+ keypoints, SOTA accuracy | server-gpu | Apache-2.0 / Apache-2.0 | yes (pushed 2025-12-25) | ASSESS |
| Ultralytics YOLO-pose (YOLOv8/v11-pose) | oss-model | 1 image/video frame | 17 COCO keypoints | browser (onnxruntime-web), ios, android, server | **AGPL-3.0 / AGPL-3.0** | yes, very active (pushed 2026-08-28) | REJECT (copyleft trap — see §3) |
| OpenPose (CMU) | oss-model | 1 image/video, multi-view optional | BODY_25 (incl. heel, big/small toe) + hand/face | server-gpu | **CMU non-commercial research license** | maintenance-only (pushed 2024-08-03) | REJECT (license trap — see §3) |
| Apple Vision Body Pose / Human Body Pose 3D | os-api | 1 image/video frame (iOS 17+) | 2D (17 pt) or 3D (iOS17+) joints | ios only | Apple platform ToS, free, in-OS | maintained by Apple (OS releases) | ADOPT (iOS-only builds) |
| OpenCap | oss-repo | 2 synchronized phones + laptop | full-body OpenSim 3D kinematics | ios (capture), server-cpu (processing) | Apache-2.0 | yes, active (pushed 2026-08-27) | TRIAL (great lower-limb, weak trunk — see §3) |
| Pose2Sim | oss-repo | 2+ any cameras (phone/webcam/GoPro) + calibration | full 3D OpenSim joint angles | server-cpu/gpu | BSD-3-Clause | yes, active (pushed 2026-08-24) | TRIAL |
| Sports2D | oss-repo | 1 video/webcam, monocular | 2D joint & segment angles, sagittal/frontal only | server-cpu (Python) | BSD-3-Clause | yes, active (pushed 2026-08-25) | TRIAL (best friction match — see §3) |
| Theia3D (Theia Markerless Inc.) | commercial-sdk | multiple synced video cameras | 3D joint kinematics, no markers | server-gpu / desktop | proprietary, pricing UNVERIFIED | commercial vendor, presumed maintained | ASSESS |
| SAPO / PAS (Postural Assessment Software) | oss-repo (academic freeware) | 1 calibrated photo + skin markers + plumb line | joint angles, segment distances | server/desktop (legacy Windows tool) | license UNVERIFIED (free-to-use, not confirmed OSI) | UNVERIFIED (academic tool, activity unclear) | ASSESS |
| Craniovertebral-angle (CVA) manual/photo protocol | paper-only | 1 lateral photo + tragus/C7 landmarks | forward-head-posture angle | any | n/a (open clinical protocol) | n/a | ADOPT (reimplement via pose landmarks) |
| Cavanagh–Rodgers Arch Index / Chippaux-Smirak / Staheli indices | paper-only | 1 top-down footprint image (ink, pressure mat, or barefoot-on-glass) | arch classification ratio | any | n/a (open clinical protocol) | n/a | ADOPT (reimplement) |
| Arch Height Index — digital-photography protocol (Pohl & Farr 2010) | paper-only | 1 sagittal photo of dorsum at 50% truncated foot length | AHI ratio | any | n/a | n/a | ADOPT (reimplement — best-verified repeatability, see §3) |
| Smartphone photogrammetric arch-pitch-angle (pes planus surrogate) | paper-only | 1 standardized lateral foot photo | photographic arch pitch angle (P-APA) | any | n/a | n/a | TRIAL (reimplement — high reliability, calibratable bias, see §3) |
| OptiFit-style pixel-per-metric + reference object | paper-only (technique; app itself not published/open) | 1–2 images + a circular reference object (coin) | length/width/arch-height/instep-girth | any | n/a | n/a | TRIAL (reimplement) |
| Foot Posture Index-6 (FPI-6) | paper-only | visual/manual inspection, partially photographable | 6-component composite score, −12 to +12 | any | n/a (Redmond et al. clinical scale) | n/a | ASSESS (only 2–3 of 6 components are camera-observable) |
| Navicular drop test | paper-only | manual palpation + ruler, 2 positions (sit/stand) | navicular height delta (mm) | any | n/a | n/a | ASSESS (requires palpation of a soft bony landmark — poor camera-only fit) |
| Scoliometer / Adams forward bend | paper-only + phone-inclinometer trick | 1 handheld reading in forward-bend position | angle of trunk rotation (ATR, °) | any (phone accelerometer replicates the device) | n/a | n/a | ASSESS (device part is reliable; positioning/screening part is rater-dependent) |
| Volumental (mobile app + in-store kiosk) | commercial-sdk / commercial-api | mobile: phone camera scan; kiosk: structured-light scanner | length/width/girth/instep, 6+ dims | ios/android app; server-gpu backend; kiosk hardware | proprietary | active commercial product | ASSESS (best independent repeatability data in this space; architecture is REJECT for us — cloud + B2B) |

Kind legend follows the dossier contract. Everything below the table that is
a straightforward dead-end (defunct company, unreachable product, or a
research-only weight family with no code advantage over an Apache-licensed
peer) is in §6 Kill List rather than given a full row here.

## 3. Per-candidate detail

### 3.1 MediaPipe Pose Landmarker (BlazePose GHUM) — ADOPT (posture), TRIAL (feet seed points)

- Canonical URL: https://developers.google.com/edge/mediapipe/solutions/vision/pose_landmarker
  (moved from `ai.google.dev/edge/...` — that path now redirects; use the
  `developers.google.com` URL). Code: https://github.com/google-ai-edge/mediapipe
- Repo state (verified via `gh api`, accessed 2026-08-28): license
  **Apache-2.0**, last push **2026-08-28** (same day), 36,759 stars, 549 open
  issues, not archived. This is one of the very few pose backbones with
  matching Apache-2.0 on both code and shipped `.tflite` model weights —
  no SMPL-style split-license trap found here.
- Three model variants (lite/full/heavy), 33 landmarks including `heel`,
  `foot_index` (big-toe area), `left/right_ankle` — the only mainstream
  on-device pose model that gives explicit foot-region landmarks alongside
  full-body pose, useful as a seed/crop step before a dedicated foot-metrology
  pipeline (it is not itself a foot-measurement tool — no girth, no arch
  height).
- Runs natively via WASM/TFLite in-browser, iOS, Android — this is the
  correct architectural fit for the product's on-device, no-egress
  commitment. Google's own documentation page does not publish an
  in-the-wild MPJPE-in-mm accuracy number; the closest independent number we
  could verify is a correlation study reporting Pearson's r = 0.80 ± 0.10
  (lower limb) and r = 0.91 ± 0.08 (upper limb) against a Qualisys
  marker-based reference [paper, secondary summary of "Accuracy Evaluation of
  3D Pose Estimation with MediaPipe Pose for Physical Exercises" —
  **we did not fetch this paper's primary text in this session; the numbers
  come from a WebSearch synthesis and should be re-verified before being
  treated as load-bearing**].
- REPEATABILITY: no MediaPipe-specific test-retest/TEM/ICC number was found
  in this session for the raw landmark output itself. Repeatability of
  *downstream angles computed from* MediaPipe landmarks (e.g., a
  MediaPipe-based CVA implementation) is a different, unmeasured quantity —
  this is a real gap; see §7.
- Known failure modes: single-camera 2D landmarks lack true depth, so any
  angle computed in the camera's optical axis (e.g., axial trunk rotation)
  is unreliable; landmark jitter under low light or loose/patterned
  clothing; "world landmarks" (pseudo-3D) are a monocular depth *estimate*
  and inherit whatever scale/pose ambiguity that implies.
- Capture friction: single phone, single frame or continuous video, no
  markers, no calibration object — this is the best-in-class friction
  profile for the whole area.
- What it eliminates for us: the entire body/foot 2D landmark detection
  problem for the browser. What remains: everything metric (angles, mm
  measurements) built on top of the landmarks, and any repeatability
  characterization of that math, which is unpublished and would be ours to
  establish empirically.

### 3.2 Apple Vision Body Pose / Human Body Pose 3D — ADOPT for iOS-only builds

- `VNDetectHumanBodyPoseRequest` (2D, iOS 14+) and
  `VNHumanBodyPose3DObservation` (3D, iOS 17+), part of the Vision framework.
  No separate license — covered by the Apple SDK/platform agreement, free,
  in-OS, hardware-accelerated on the Apple Neural Engine.
- REPEATABILITY: **no published data found.** Apple does not publish
  accuracy or test-retest numbers for this API; we found no independent
  peer-reviewed validation in this session. `REPEATABILITY: no published
  data found` — flagged per the dossier's hard rule rather than silently
  omitted.
- Known failure modes: iOS-only (no Android/web parity — would need
  MediaPipe as the cross-platform fallback, meaning two pose backbones to
  maintain if the product ships broadly); the 3D variant's monocular depth
  estimate has the same fundamental ambiguity as any single-camera 3D pose
  system.
- Capture friction: identical to MediaPipe — single phone, no markers.
- What it eliminates: same as MediaPipe, for iOS only, with zero extra
  license risk and better on-device performance guarantees since it's
  vendor-tuned to the exact chip. What remains unsolved: same as MediaPipe —
  metric interpretation and its own repeatability.

### 3.3 Ultralytics YOLO-pose — REJECT, canonical license trap for this surface

- Canonical URL: https://github.com/ultralytics/ultralytics — verified via
  `gh api` (2026-08-28): license field **AGPL-3.0**, 61,042 stars, pushed
  **2026-08-28** (very active), 92 open issues.
- We fetched the raw `LICENSE` file directly
  (`raw.githubusercontent.com/ultralytics/ultralytics/main/LICENSE`,
  2026-08-28) and confirmed it is the full GNU AGPLv3 text, not a permissive
  license with an AGPL-flavored README caveat.
- **This is exactly the class of trap the mandate calls out for SMPL, just
  implemented as copyleft instead of research-only weights.** AGPL-3.0
  requires that any product built with the code (or, per Ultralytics'
  stated position, the pretrained weights distributed alongside it) — even
  one only exposed as a network service — make its complete corresponding
  source available under AGPL, unless the integrator purchases an
  Ultralytics Enterprise License. Shipping YOLO-pose inside a closed-source
  commercial app without that license is a real legal exposure, not a
  theoretical one; Ultralytics actively markets and sells the Enterprise
  license specifically to close this gap.
- Verdict: REJECT for our closed-source, privacy-first product unless the
  team is willing to either (a) pay for an Enterprise license, or (b)
  open-source the relevant portion of the stack. MediaPipe/BlazePose or
  RTMPose (both genuinely Apache-2.0, code and weights) deliver comparable
  or better keypoint accuracy for this use case without that constraint —
  there is no capability YOLO-pose offers here that isn't matched by a
  cleanly-licensed alternative.

### 3.4 OpenPose (CMU) — REJECT, second license trap + supersession

- Canonical URL: https://github.com/CMU-Perceptual-Computing-Lab/openpose
  — verified via `gh api` (2026-08-28): 34,417 stars, 359 open issues, last
  push **2024-08-03** (maintenance mode, not actively developed).
- We fetched the raw `LICENSE` file directly
  (2026-08-28) and confirmed it is Carnegie Mellon's **"Academic or
  Non-Profit Organization Noncommercial Research Use Only"** license — not
  a standard OSI license (`GitHub license` field returns `NOASSERTION`
  because it isn't one). It explicitly prohibits commercial use, sale,
  sublicensing, or providing third-party access to the software or its
  outputs without a separate CMU commercial license, and the confidentiality/
  ownership-of-derivatives clauses are unusually restrictive for what looks,
  at a glance, like "just another open pose repo."
- Notable technical point: OpenPose's `BODY_25` keypoint set is one of the
  few models with native foot keypoints (heel, big toe, small toe) baked
  into the base model — this made it historically attractive for foot-adjacent
  work. That advantage is now redundant: MediaPipe BlazePose ships equivalent
  foot-region landmarks (`heel`, `foot_index`) under Apache-2.0, so there is
  no technical reason left to accept OpenPose's license risk.
- Verdict: REJECT — license (non-commercial research only) + superseded by
  a permissively-licensed peer with comparable coverage.

### 3.5 OpenCap — TRIAL, but weak exactly where posture needs it

- Canonical URL: https://github.com/stanfordnmbl/opencap-core — verified via
  `gh api` (2026-08-28): license **Apache-2.0**, 360 stars, 53 open issues,
  pushed **2026-08-27** (actively maintained, Stanford NMBL lab).
- Protocol: 2 synchronized iPhones + a laptop running the processing
  pipeline; outputs full OpenSim musculoskeletal model 3D kinematics.
  Two-camera requirement is non-trivial friction versus our single-phone
  ambition, but is still far lighter than a marker-based lab (no suits, no
  reflective markers, no calibration wands beyond a simple checkerboard).
- REPEATABILITY / VALIDITY, independently reported:
  - Squatting: mean joint-angle RMSE across joints **7.0°** (range 2.9°–13.6°)
    vs Vicon marker-based reference [independent, secondary search summary —
    not independently fetched in this session, flag for re-verification].
  - Overhead squat kinematics: lower-body waveform similarity CMC = 0.93,
    RMSE 5.45°; **upper-body CMC = 0.48, RMSE 36.7°** [independent, same
    caveat as above].
- **This upper-body/trunk result is the single most important finding for
  our posture use case specifically**: OpenCap (and by extension similar
  2-camera markerless pipelines built on generic 2D pose backbones lifted to
  3D) is validated well for lower-limb gait and squat kinematics but is
  reported as poor for exactly the trunk/shoulder/upper-body angles that
  matter for forward-head-posture, shoulder-obliquity, and thoracic-rotation
  tracking. Do not assume a system validated for "gait" or "squat" transfers
  to "posture."
- Capture friction: 2 phones + a laptop for processing — heavier than
  single-phone, lighter than a studio.
- What it eliminates: full lower-body 3D kinematics pipeline, permissively
  licensed, well maintained. What remains unsolved: trunk/upper-body
  accuracy, and porting the Python/OpenSim processing stack to run
  on-device in a browser (it does not currently run in-browser at all).

### 3.6 Pose2Sim — TRIAL

- Canonical URL: https://github.com/perfanalytics/pose2sim — verified via
  `gh api` (2026-08-28): license **BSD-3-Clause**, 787 stars, 12 open
  issues, pushed **2026-08-24** (actively maintained).
- Pipeline: any combination of phones/webcams/GoPros (2+) with a calibration
  step, 2D pose via **RTMPose** (Apache-2.0 — deliberately avoids the SMPL
  trap; no body-shape mesh model in the loop at all), triangulated to 3D,
  then fit to an **OpenSim** skeletal model (also open, not a SMPL-family
  model) for full joint angles.
- README claims (2026-08-28 fetch) "Research-Grade Accuracy (2-6° joint
  angle error, validated by peer-reviewed studies)" — **[vendor/README
  claim]**, backed by a published JOSS paper that we did not independently
  fetch in this session; treat the exact 2–6° figure as provisional pending
  that check.
- REPEATABILITY: no dedicated test-retest/TEM number found in this session
  beyond the accuracy figure above; the accuracy figure itself is not a
  repeatability figure.
- Capture friction: needs 2+ cameras and a calibration step — meaningfully
  higher friction than our single-phone target; better suited to a "personal
  home rig" or clinic use case than a daily selfie-style check-in.
- What it eliminates: an entire open, non-SMPL, non-copyleft 3D biomechanics
  pipeline exists and is maintained. What remains: multi-camera friction is
  a hard architectural mismatch with the product's stated friction budget
  unless reduced to Sports2D's monocular special case (below).

### 3.7 Sports2D — TRIAL, best friction match in the posture space

- Canonical URL: https://github.com/davidpagnon/Sports2D — verified via
  `gh api` (2026-08-28): license **BSD-3-Clause**, 289 stars, 3 open issues,
  pushed **2026-08-25** (actively maintained, same author/lab as Pose2Sim).
- Single monocular video or webcam feed, 2D joint and segment angle
  trajectories, with an explicit, self-documented limitation that "the
  motion must lie in the sagittal or frontal plane" — i.e., it is not
  attempting (and does not claim) transverse-plane accuracy, which is
  exactly the plane axial-trunk-rotation/scoliosis-screening measurements
  need. For sagittal-plane measures (forward head posture proxy, sagittal
  balance, knee/hip flexion angles during a squat or gait cycle) this is a
  strong, honest fit.
- REPEATABILITY: no dedicated number found in this session beyond the
  shared "2-6°" README claim inherited from the Pose2Sim/Sports2D family of
  papers; not independently verified here.
- Capture friction: **single phone, no markers, no calibration object** —
  matches our target friction budget better than any other posture-specific
  tool surveyed. The catch is architectural, not clinical: Sports2D is a
  Python desktop/CLI pipeline (uses RTMPose + OpenSim under the hood), not
  something that runs inside a browser tab today. The realistic path to
  value here is **not** "embed Sports2D," it's "reimplement its published
  joint/segment-angle formulas on top of MediaPipe's in-browser landmark
  output" — i.e., treat Sports2D as the algorithm reference/validation
  target, not as a dependency to ship.
- What it eliminates: gives us a peer-reviewed-adjacent, sagittal/frontal
  2D-angle formula set to copy. What remains: porting that math to
  TypeScript/WASM against MediaPipe landmarks, and establishing our own
  repeatability numbers for that reimplementation, since none of the
  upstream repeatability claims transfer automatically to a different
  landmark backbone.

### 3.8 Theia3D — ASSESS

- Vendor: Theia Markerless Inc. We could not reach either
  `theia-markerless.com` (DNS failure) or a `theiamarkerless.ca` variant in
  this session; commercial pricing/access model is **UNVERIFIED** as a
  result — this section relies entirely on independent academic validation
  papers found via search, not on vendor material.
- REPEATABILITY / VALIDITY, independently reported: RMSD 0.96°–3.71° across
  joints/planes for walking gait vs marker-based reference [independent,
  secondary summary]; hip flexion/extension and transverse-plane rotation
  show poor agreement (6.9°–13.6° RMSD for gait/running, up to 20.6° RMSD
  for jumping) [independent, secondary summary] — the same axial/transverse
  weakness pattern shows up here as in OpenCap, suggesting it may be a
  structural limitation of markerless video-based pose lifting in general,
  not a defect specific to one vendor's pipeline.
- Capture friction: multiple synchronized video cameras, described in the
  literature as usable with "regular video" rather than requiring
  studio-grade hardware, but still multi-camera — a meaningfully different
  friction class from single-phone capture.
- Verdict: ASSESS rather than REJECT because the independent validation
  literature is real and multi-paper, but it is a commercial, multi-camera,
  server/desktop-class tool that does not fit the on-device single-phone
  architecture; worth revisiting only if the product ever adds a
  "professional/clinic mode" with more hardware available.

### 3.9 SAPO / PAS (Postural Assessment Software) — ASSESS

- A free academic photogrammetry tool (Brazil, UNIFESP group) for measuring
  postural angles and distances from digital photographs with reflective
  skin markers placed at bony landmarks plus a plumb line for vertical
  reference.
- REPEATABILITY / VALIDITY [paper, secondary summary — not independently
  fetched in this session]: mean errors of 0.11° for angles and 1.8 mm for
  distances against manual goniometry/anthropometry; inter-rater reliability
  reported as excellent for 41% of measured variables, very good for 35%,
  acceptable for 10% — implying roughly 14% of its variable set falls below
  "acceptable," a real caveat glossed over by headline summaries. A
  30-second capture window from positioning is reported as acceptable for
  within-session measurement stability.
- License/maintenance: **UNVERIFIED**. We did not locate or fetch the
  software's own distribution site/license file in this session; treat as
  "free academic tool, license terms not confirmed" rather than assuming
  any OSI license.
- Capture friction: requires trained marker placement on skin — this is a
  clinic-grade protocol, not a passive selfie-style capture. Not a good fit
  for the product's stated friction budget as a primary pipeline, but its
  clinically-validated joint/landmark definitions and its documented
  mean-error numbers (0.11°/1.8mm) are a useful ground-truth reference to
  validate any camera-only, marker-free reimplementation against.
- What remains unsolved if we don't adopt it: reproducing SAPO's
  marker-based angle accuracy with a marker-free MediaPipe pipeline is an
  open, unvalidated step — see §7.

### 3.10 Craniovertebral angle (CVA) — ADOPT the protocol, with a hard number attached

This is the best-verified single fact in this entire dossier and the
clearest illustration of the mandate's Principle 2 (day-to-day noise vs.
effect size) actually biting.

- Protocol: CVA is the angle between (a) a horizontal line through the
  tragus of the ear and (b) a line from the tragus to the spinous process
  of C7, measured on a standardized lateral photograph. A smaller angle
  indicates more pronounced forward head posture.
- **Directly fetched primary source** (not a secondary search summary):
  Gallego-Izquierdo et al., "Psychometric Properties of a Mobile Application
  to Measure the Craniovertebral Angle," *Int J Environ Res Public Health*
  2020;17(18):6521, https://pmc.ncbi.nlm.nih.gov/articles/PMC7559098/,
  DOI 10.3390/ijerph17186521, fetched in full via NCBI E-utilities on
  2026-08-28 [paper]:
  - n = 44 subjects, standing position, **skin markers placed on the tragus
    and the C7 spinous process**, two experienced trained physiotherapists,
    a purpose-built "forward head posture" mobile app plus photogrammetry.
  - Intra-rater reliability: ICC = 0.88. Inter-rater reliability: ICC =
    0.83–0.89. Criterion validity: ICC > 0.82.
  - **Minimum Detectable Change (MDC): 4.96° intra-rater, 5.52°
    inter-rater.**
  - Sensitivity 94.4%, specificity 84.6% for classifying forward head
    posture against the reference standard.
- Independent corroborating numbers found via search (not independently
  fetched, listed for triangulation): a telehealth/cloud-video study
  reporting intra-rater ICC = 0.91 [paper, secondary summary]; an ImageJ-based
  study reporting within/between-day ICC 0.89–0.94 [paper, secondary
  summary]; other reported SEM values in the 1.0°–2.1° range across
  different software/platforms [paper, secondary summary, ranges not
  independently cross-checked against each individual source paper].
- **Why this matters for the product thesis**: published normal CVA is
  commonly cited in the clinical literature as roughly 48°–53°, with
  "forward head posture" flagged below thresholds in a similar range
  depending on the study population — i.e., the clinically meaningful
  *effect* the product would want to detect and the *noise floor* of a
  single well-executed, marker-assisted, two-trained-rater measurement
  (≈5° MDC) are the same order of magnitude. A camera-only, marker-free,
  single-untrained-user daily photo is very unlikely to beat a
  marker-assisted, physiotherapist-executed measurement's own MDC. This
  does not kill the feature, but it means: (a) a single photo's CVA reading
  should never be reported to the user as a precise number without averaging
  across many frames/sessions, (b) any "week over week" trend claim needs an
  explicit, quantified smallest-detectable-change gate before the UI is
  allowed to say "improving" or "worsening," and (c) fixed capture geometry
  (same phone height/angle/distance every time, ideally auto-verified) is
  not a nice-to-have here — it is the only lever available to close the gap
  between the ~5° clinical MDC and whatever larger noise a marker-free daily
  selfie protocol will add on top.
- Capture friction if reimplemented with MediaPipe (no skin markers, tragus
  and a C7-proxy approximated from shoulder/neck landmarks): almost
  certainly *worse* than the marker-assisted 4.96°–5.52° MDC above, because
  markerless landmark detection of C7 specifically (a point that is not a
  MediaPipe landmark at all — it must be inferred/approximated from
  neck/shoulder geometry) is itself an unvalidated substitution. This is an
  open gap, not a solved problem — see §7.

### 3.11 Footprint-based arch indices — ADOPT the protocol (Cavanagh-Rodgers Arch Index, Chippaux-Smirak, Staheli)

- **Cavanagh & Rodgers (1987), "The Arch Index: A Useful Measure from
  Footprints,"** *J Biomech* 20:547–551. Method: divide the footprint
  (excluding toes) into three equal-length bands (rearfoot, midfoot,
  forefoot); Arch Index = midfoot area / total area. Low arch: AI ≥ 0.26;
  high arch: AI ≤ 0.21. Still cited as the reference footprint method in
  current literature (e.g., it is the comparator "gold standard among
  footprint methods" in the 2026 Kartal et al. pes planus paper, §3.12
  below). REPEATABILITY [paper, secondary summary; **the original 1987
  paper was not independently fetched in this session — the specific
  within/between-day reliability numbers below should be re-verified against
  primary text before being treated as load-bearing**]: within-day
  reliability 0.96, between-day reliability 0.94, at 50% body-weight
  standing.
- **Chippaux-Smirak Index (CSI)** and **Staheli Index (SI)**: both derived
  from the same class of footprint, differing in which forefoot/midfoot/
  rearfoot width ratios they use. Diagnostic-accuracy comparisons in the
  literature are inconsistent between studies — one comparison [paper,
  PMC10326398, "Diagnostic Accuracy of Harris Imprint Index, Chippaux-Smirak
  Index, Staheli Index Compared with Talar-First Metatarsal Angle," secondary
  summary] reports Clarke's angle AUC 0.94 > CSI AUC 0.83 > SI AUC 0.80, sensitivity
  94.2% (CSI) vs 81.8% (SI); a different summary of what may be an overlapping
  or separate study reports CSI AUROC 0.73 as the best of the footprint
  indices. **We flag this discrepancy explicitly rather than silently
  picking one number** — the two figures likely come from different
  reference standards or populations conflated by search-engine
  summarization, and neither was independently verified against primary
  text in this session. General reliability characterization across the
  index family: "in general, the reliability of these measurements is
  poor" when different raters/scales are mixed [paper, secondary summary],
  though Staheli, Chippaux-Smirak, and Sztriter-Godunow indices are strongly
  correlated with each other (ρ > 0.84) [paper, secondary summary],
  suggesting they measure the same underlying construct even when their
  individual diagnostic-accuracy numbers disagree.
- **Why this is a genuinely high-value trick for our product** (per the
  mandate's own hint): all three indices only need a **top-down image of a
  footprint** — inked paper, a pressure mat printout, or (untested but
  physically plausible) a phone photo of a bare foot pressed against glass
  with the camera underneath, or a photo of a wet-foot print on a dry floor.
  This is dramatically lower friction than any 3D scan: one photo, no
  special hardware, and the arithmetic (three-band area ratio) is exactly
  the kind of classical-CV area/ratio computation the existing
  `src/analysis/` pipeline already does for other targets (Ramanujan ellipse
  from silhouette width). Capture friction: seconds, single phone, ambient
  lighting, no markers.
- Known failure modes: footprint methods conflate weight-bearing arch
  *shape* with arch *height* (a wide, splayed-but-not-flat foot can look
  similar to a genuinely low-arched one on a 2D footprint); barefoot-on-glass
  photography (rather than inked paper) is our own untested extrapolation
  from the mandate's hint, not something found validated in the literature
  in this session — flag as [inference].
- What this eliminates: a full arch-classification metric with a
  well-established, decades-old clinical protocol and a plausible
  near-zero-friction capture method. What remains: (a) resolving the
  CSI/SI diagnostic-accuracy discrepancy noted above against primary
  sources, (b) validating that a phone-photo-of-a-footprint (vs. inked
  paper) preserves the same reliability, which nobody has published as far
  as this session's research could determine.

### 3.12 Arch Height Index (AHI) — ADOPT the digital-photography protocol

- Manual/instrumented gold standard: Williams & McClay determined that
  dorsum height at 50% of **truncated** foot length (heel to first
  metatarsal head, not heel to longest toe), divided by truncated foot
  length, is the most valid and reliable individual AHI formulation.
  Intertester ICC 0.811 (10% weight-bearing) – 0.848 (90% weight-bearing);
  validity ICC 0.844–0.851 [paper, secondary summary].
- **Directly fetched primary source**: Pohl & Farr, "A comparison of foot
  arch measurement reliability using both digital photography and calliper
  methods," *J Foot Ankle Res* 2010;3:14,
  https://pmc.ncbi.nlm.nih.gov/articles/PMC2914096/, DOI
  10.1186/1757-1146-3-14, fetched in full via NCBI E-utilities on
  2026-08-28 [paper]:
  - n = 20, measured on **two separate days**, sitting and standing, single
    tester, comparing a dedicated caliper device (AHIMS) against a **digital
    photographic method**.
  - Both methods: ICC **> 0.86**, SEM **< 0.009** (AHI is a dimensionless
    ratio typically in the 0.2–0.4 range, so an SEM of 0.009 is small
    relative to the range that separates low/normal/high arch
    classifications).
  - "Digital photographic methods offer equivalent intra-tester reliability
    to previously established calliper methods." Photographic AHI values
    ran systematically higher than caliper-derived AHI (a stable,
    directional bias — again the "fine if stable" pattern from Principle 1),
    not a random one.
- **This is the strongest positive repeatability result for any
  camera-based foot measurement found in this entire session**, and it is
  a two-separate-days test-retest design (not just a same-session
  repeated-measurement design), which is exactly the kind of longitudinal
  evidence the mandate asks us to prioritize over absolute accuracy.
- Capture friction: single sagittal-plane photo of the foot's dorsum at
  50% of truncated foot length, standing — needs a stable reference for
  the 50%-length point and the floor plane, but no markers, no special
  hardware, no calibration object beyond knowing the foot's own length
  (which our repo's existing silhouette pipeline can already estimate).
- What this eliminates: a full, well-characterized arch-height metric with
  genuine cross-day repeatability evidence, ready to reimplement on top of
  our existing per-row silhouette analysis. What remains: the original
  study used a single trained tester taking a single photo per session —
  it does not tell us what happens when an untrained user takes their own
  photo at a self-selected angle/distance, which is the real deployment
  condition; see §7.

### 3.13 Smartphone photogrammetric arch-pitch angle (pes planus surrogate) — TRIAL, the clearest case study of reliability ≠ accuracy

- **Directly fetched primary source**: Kartal et al., "Smartphone
  Photogrammetry as a Tool for Pes Planus Assessment: Reliability and
  Agreement with Radiographic Measurements," *Diagnostics* 2026;16(2):253,
  https://pmc.ncbi.nlm.nih.gov/articles/PMC12840131/, DOI
  10.3390/diagnostics16020253, fetched in full via NCBI E-utilities on
  2026-08-28 [paper]. Published January 2026 — this is current literature,
  not dated background.
- Design: n = 100 skeletally mature patients (50M/50F, mean age 43.4),
  standardized lateral weight-bearing foot radiograph (calcaneal pitch
  angle, CPA — the reference standard) vs. a standardized smartphone photo
  measured with a commercial angle-measurement app ("Angle Meter iOS
  v1.9.8") to derive a photographic arch pitch angle (P-APA). **Three
  independent observers, two repetitions each.**
- Results:
  - Intra- and inter-observer reliability: **ICC ≥ 0.900 for all
    measurements** — i.e., the photographic measurement technique itself is
    excellently reproducible.
  - Agreement with the radiographic gold standard: P-APA systematically
    higher than radiographic CPA (31.8° ± 4.3° vs. 21.8° ± 5.5°, p<0.001).
    Strong correlation (Pearson r = 0.799) but **poor concordance** (Lin's
    CCC = 0.222) because of the large, systematic offset. Bland–Altman mean
    bias **+10.1°**, 95% limits of agreement **3.8° to 16.4°**. A Deming
    regression calibration equation is provided (Radiographic CPA =
    P-APA × 1.371 − 21.883). After calibration, ROC AUC for pes planus
    classification = 0.885.
  - Authors' own conclusion: the photographic method "cannot replace
    weight-bearing radiographs" for diagnosis, but "may be used only as a
    complementary tool for preliminary screening or telemedicine support."
- **Why we rank this TRIAL rather than REJECT despite the authors'
  diagnostic caveat**: read through the lens of Principle 1
  (longitudinal sensitivity beats absolute accuracy), this paper is close to
  a textbook positive result for *our* use case, not a negative one. The
  measurement is highly reproducible (ICC ≥ 0.9 across three independent
  raters) and its disagreement with the radiographic gold standard is a
  **large but apparently stable, calibratable additive bias** (mean +10.1°,
  not a randomly-varying one) — exactly the `estimate(t) = truth(t) + 2cm`
  case the mandate says is fine, as opposed to the fatal
  `estimate(t) = truth(t) + epsilon(t)` case. If a single user's own
  camera/phone/distance setup stays roughly constant across a
  season, tracking their own P-APA trend over weeks should meaningfully
  reflect a real change in their own arch pitch, even though the absolute
  number is not clinically interchangeable with a radiograph. The paper
  does **not** test this directly (it is a cross-sectional single-timepoint
  comparison, not a longitudinal within-subject study) — so this is our own
  [inference] built on their reliability numbers, not something the authors
  themselves claim.
- Known failure modes / caveats: the wide limits of agreement (3.8°–16.4°)
  mean the *bias itself* has substantial patient-to-patient variance — it is
  stable in direction and rough magnitude, but not perfectly constant, so a
  single calibration constant will not fully correct every individual.
  The protocol requires a "standardized" lateral photo — the paper does not
  specify how camera angle/distance was enforced for a self-capture
  (untrained, unsupervised) scenario, which is our deployment condition, not
  theirs (theirs is presumably clinician-supervised).
- Capture friction: single lateral phone photo, off-the-shelf angle
  measurement app, no markers, no radiograph equipment — very low friction,
  well within our budget.

### 3.14 OptiFit-style pixel-per-metric with a reference object — TRIAL

- **Directly fetched primary source**: Rafiq, Hoque, Kabir, Ahmed & Laird,
  "OptiFit: Computer-Vision-Based Smartphone Application to Measure the
  Foot from Images and 3D Scans," *Sensors* 2022;22(23):9554,
  https://pmc.ncbi.nlm.nih.gov/articles/PMC9739363/, DOI 10.3390/s22239554,
  fetched in full via NCBI E-utilities on 2026-08-28 [paper].
- Method: a **pixel-per-metric algorithm** — a coin or other circular object
  of known diameter is captured in the same image as the foot; a Hough
  circle transform locates the reference object, its pixel diameter is
  divided into its known real-world diameter to get a pixels-per-mm scale,
  and the same scale is applied to foot length/width/arch-height/instep-
  girth measured in the image. This is the same class of trick as the
  mandate's "A4 paper on the floor" note, just using a small circular
  object instead of a full sheet — lower friction (no need to find/print a
  full sheet of paper) but a smaller reference object means proportionally
  larger pixel-measurement error per mm of true error.
- Evaluation: **19 medical-grade silicon foot models** (12 male, 7 female
  molds across age groups) — **not live human feet, and not a
  test-retest/repeatability design.** Accuracy vs. manual caliper
  measurement of the same casts: length 95.23%, width 96.54%, arch height
  89.14%, instep girth 99.52% (accuracy expressed as a percentage of
  agreement, not an absolute mm error or an ICC). A two-tailed paired t-test
  found only the instep-girth dimension had a statistically significant
  discrepancy from manual measurement; a linear regression correction model
  was built for that dimension.
- REPEATABILITY: **no published data found** — this is a single-measurement
  accuracy-on-casts study, not a repeated-measures or test-retest design at
  all. This is an important gap: OptiFit's headline percentages are exactly
  the "vendor/paper headline MAE" the mandate warns is "nearly worthless to
  us on its own" without a companion repeatability number, and here there
  simply isn't one.
- The OptiFit app itself is a research prototype (iOS), not a published/
  distributed product we could adopt directly; the pixel-per-metric
  *technique* is the reusable asset, and it generalizes directly to our
  existing repo's silhouette-based pipeline (any reference object of known
  size in-frame gives a scale factor; we do not need OptiFit's code to use
  the idea).
- Capture friction: one or two images plus a small reference object (a
  coin) already in most people's environment — lower friction than needing
  a printed A4 sheet, though a coin's smaller pixel footprint likely
  increases the scale-factor's own error relative to a full sheet of paper,
  a real precision/friction trade-off worth bench-testing before committing.

### 3.15 Standard Cyborg SDK — ASSESS (abandoned but license-clean, genuinely relevant)

- Canonical URL: https://github.com/StandardCyborg/StandardCyborgSDK —
  verified via `gh api` (2026-08-28): license **MIT**, 70 stars, last push
  2024-11-18 (a dependency/packaging update, not active feature
  development — the README states the core algorithmic code was "developed
  ... primarily in 2018 and the middle of 2019" and development was
  "paused" when the company pivoted to horizontal tooling).
- We fetched the company's current site directly (`standardcyborg.com`,
  2026-08-28): it now states **"Standard Cyborg has been retired"** and
  points to the open-source GitHub org as the only remaining artifact — the
  company itself is confirmed defunct as a business, but its code survives
  as open source.
- We fetched the SDK's `README.md` directly (2026-08-28): a native
  iOS/macOS C++ library "for TrueDepth-based 3D scanning, meshing, and ML
  landmarking models + analysis for **face, foot, and ear**." It explicitly
  lists "shoe sizing" among the applications the company built with this
  code. License: MIT, "with the exception that commercial applications in
  the field of prosthetics are prohibited until Jan 1, 2023" — that
  carve-out has since **lapsed** (today is 2026-08-28), so the license is
  now effectively plain MIT for all fields of use, prosthetics included.
- REPEATABILITY / ACCURACY: **no published data found** in this session —
  there is no accompanying paper or benchmark, only the SDK and its README.
- Known failure modes / risk: ~7-year-old Objective-C/C++ codebase built
  against TrueDepth APIs and an Xcode/CocoaPods toolchain of that era; a
  real integration effort (likely non-trivial porting) would be needed
  before this could ship in a modern app, and TrueDepth is a front-camera
  depth sensor (used for Face ID), not the same as rear-facing LiDAR —
  worth confirming which capture geometry the foot-landmarking model
  actually assumes before investing further.
- Verdict: ASSESS rather than TRIAL because of the abandonment/porting risk,
  but flagged prominently because it is a genuinely rare thing — an
  open-source, permissively-licensed, purpose-built **foot landmarking ML
  model** shipped by a company that explicitly built shoe-sizing products
  with it, sitting almost unnoticed in a "retired" company's GitHub org.
  Worth a hands-on spike before writing it off.

### 3.16 Volumental — ASSESS as a reference, REJECT as an architecture

- Volumental sells both an in-store structured-light 3D scanning kiosk and
  a mobile-app phone-camera scanning mode; both feed a cloud backend used
  by shoe retailers for fit recommendation.
- **Independent test-retest study** (this is genuinely rare in this space —
  most vendors publish only absolute-accuracy or no numbers at all):
  Texas A&M University–San Antonio, n = 20, two testing sessions per
  participant (before/after jogging), six foot dimensions (length, ball
  width, girth, heel width, instep height, instep girth). Reliability
  (Cronbach's alpha) **> 0.90 for every dimension**. No statistically
  significant pre/post-jog differences for five of six dimensions; the one
  exception (left vs. right heel width, ~3 mm difference) was **consistent
  across both sessions**, i.e., a real bilateral anatomical asymmetry, not
  measurement noise [independent, WebFetch of Volumental's own blog post
  summarizing the study — the underlying study itself was not independently
  located/fetched in this session, so treat the exact numbers as
  vendor-relayed-independent, one level removed from primary]. A separate
  peer-reviewed analysis of 1.2 million Volumental foot scans exists in
  Scientific Reports (population-descriptive, not itself an accuracy/
  repeatability validation) [paper — not fetched in this session].
- Vendor accuracy claims (Fast Company interview with Volumental's NA GM,
  2024): "a majority of mobile scans hit sub-5-millimeter accuracy...
  in-store scans are closer to 1-millimeter accuracy" [vendor, via press
  interview, not a technical spec sheet].
- Capture friction: mobile mode is a phone-camera app scan (low friction,
  comparable to our target); in-store mode requires a dedicated kiosk with
  structured-light hardware (high friction, studio-equivalent, explicitly
  the kind of hardware the mandate says to penalize).
- Verdict: REJECT for direct adoption — proprietary, cloud-backend,
  B2B-licensed to retailers, not something we can embed on-device. ASSESS
  as a benchmark reference: their independently-measured reliability
  (>0.90 across dimensions, stable cross-session) is a useful target number
  for what "good" foot-scan repeatability looks like when we build and
  bench our own on-device pipeline.

## 4. Compositions

- **BEST MONOLITHIC**: There is no single existing product or model that
  covers feet + posture end-to-end on-device. The closest thing is
  **MediaPipe Pose Landmarker** alone: it gives whole-body landmarks
  including foot-region points, runs in-browser, and is the one piece both
  sub-areas can share, but it is a landmark detector, not a measurement
  system — everything from there to a reported metric (mm, degrees, an
  arch-height ratio) is unbuilt.
- **BEST COMPOSED (feet)**: MediaPipe Pose Landmarker (locate the
  foot region and provide a scale anchor via ankle-to-floor geometry) →
  our existing `src/analysis` silhouette pipeline (segment the foot outline)
  → **Cavanagh-Rodgers Arch Index / Chippaux-Smirak / Staheli** for arch
  classification from the plantar outline, **plus** the **Pohl & Farr
  digital-photography AHI protocol** (§3.12) for a cross-day-repeatable arch
  height number, calibrated with an in-frame reference object per the
  **OptiFit pixel-per-metric** trick (§3.14) for absolute scale. This
  composition uses only Apache/BSD/paper-only pieces, needs a single phone
  photo, and has the strongest independently-verified repeatability numbers
  found in this dossier (Pohl & Farr: ICC>0.86, SEM<0.009, across two
  separate days).
- **BEST COMPOSED (posture)**: MediaPipe Pose Landmarker for 2D landmarks
  → the **craniovertebral-angle protocol** (§3.10) reimplemented against
  approximate tragus/C7 landmark positions, with an explicit,
  UI-surfaced smallest-detectable-change gate derived from the
  marker-assisted 4.96°–5.52° MDC as a floor (our markerless version should
  be assumed no better than that until separately validated) → **Sports2D's
  published sagittal/frontal joint-angle formulas** (§3.7) reimplemented on
  the same MediaPipe landmarks for knee/hip/trunk sagittal angles, since
  Sports2D itself does not run in-browser.
- **BEST COMMERCIAL MVP**: None of the surveyed commercial products
  (Volumental, Aetrex Albert, Nike Fit, Snapfeet, Theia3D) are licensable in
  a way compatible with an on-device, no-egress, privacy-committed product —
  they are either cloud-backed B2B retail tooling or dedicated-hardware
  kiosks. There is no "buy an API key and ship it" option here; this
  capability has to be built.
- **BEST OPEN SELF-HOSTED**: For posture specifically, **Pose2Sim**
  (BSD-3-Clause, RTMPose + OpenSim, no SMPL anywhere in the stack) is the
  most complete open, license-clean, non-copyleft biomechanics pipeline
  found, if the product ever supports a multi-camera "home rig" or clinic
  mode. It is explicitly not a fit for single-phone daily use.
- **BEST MOBILE**: **Apple Vision Body Pose / Human Body Pose 3D** for
  iOS-only builds (zero license risk, OS-native, hardware-accelerated) with
  **MediaPipe Pose Landmarker** as the required cross-platform (Android/web)
  fallback if the product needs parity — accept maintaining two pose
  backbones as the cost of full-platform coverage, since no single backbone
  the researched here covers iOS + Android + web with best-in-class
  performance on each.

## 5. Longitudinal verdict

**Feet.** The two directly-verified, camera-based protocols with real
cross-day test-retest evidence — Pohl & Farr's digital-photography AHI
(ICC>0.86, SEM<0.009, two separate days) and, more provisionally, the
Cavanagh-Rodgers footprint Arch Index (within/between-day reliability
0.96/0.94, secondary-sourced) — both show that a **single, simple,
well-defined 2D photographic measurement of the foot can be highly
repeatable across days when capture geometry is reasonably controlled**.
The dominant error term is not the imaging itself but **capture-geometry
control**: the published protocols specify a precise photo angle/distance/
foot-loading condition, executed by a trained tester in Pohl & Farr's case.
Our deployment condition — an untrained user photographing their own foot —
has not been tested by anyone found in this session, so the honest answer is
that we do not yet know whether our friction-minimized version will match
these numbers or regress toward the noisier end (this is the single biggest
open empirical question for the feet sub-area; see §7). The pes-planus
photogrammetry paper (§3.13) additionally demonstrates that even a
measurement with a large, systematic absolute bias against a clinical gold
standard (mean +10.1°) can still be excellently *reproducible* (ICC≥0.9) —
i.e., bias and repeatability are genuinely independent axes here, exactly as
Principle 1 predicts, and our product should be built to report *trend*, not
*absolute agreement with a clinical instrument*.

**Posture.** This is where the mandate's suspicion is most directly
confirmed. The one number we could verify against primary literature with
full confidence — the **craniovertebral angle's own published Minimum
Detectable Change of ~5°** (Gallego-Izquierdo et al. 2020, marker-assisted,
two trained physiotherapists) — is on the same order of magnitude as the
clinical effect size the measurement exists to detect (typical
normal-vs-forward-head-posture cutoffs cluster within a similar few-degree
band across the literature). And this is the *best-case* number: it comes
from a protocol with skin markers placed by trained raters, which is
strictly more controlled than anything a consumer phone app can offer. The
markerless-motion-capture literature independently reinforces the same
concern from a different angle: both OpenCap and Theia3D — two of the most
rigorously validated markerless systems that exist — show their **worst**
agreement with marker-based ground truth specifically on **trunk/upper-body
and transverse-plane rotation** (OpenCap upper-body RMSE 36.7° vs. 5.45° for
lower body; Theia3D transverse-plane RMSD up to 20.6°), which are exactly
the movements posture assessment (shoulder rotation, thoracic rotation,
axial trunk rotation for scoliosis screening) most needs. Taken together:
**a naive "photograph yourself, get a posture score" feature is very likely
to have noise comparable to or larger than the real week-to-week change it
is trying to detect**, unless the product either (a) heavily constrains
capture geometry (fixed phone position/height/distance, ideally verified
automatically each time), (b) averages many frames per session and many
sessions per trend point rather than reporting single-shot numbers, or
(c) narrows its claims to the sagittal/frontal-plane movements where the
tooling (Sports2D-style formulas on MediaPipe landmarks) is at least
plausible, and explicitly avoids transverse-plane claims (axial rotation,
scoliosis-adjacent screening) where even research-grade markerless systems
struggle. The dominant error term for posture is therefore **not** any
single technical component (segmentation, pose-model accuracy) — it is the
combination of (i) genuine biological/positional variability the subject
introduces standing differently session to session, and (ii) the specific
weakness of monocular/2-camera pose lifting on exactly the trunk/transverse
measurements the domain cares about. This bias, unlike the feet-side pes
planus example, is not obviously stable — it depends on how differently the
subject happens to stand each time, which is not something the system
controls — making it closer to the mandate's "fatal" `epsilon(t)` case
unless capture protocol actively fights it.

## 6. Kill list

- **esize.me** — DEFUNCT/absorbed: the `esize.me` domain now 301-redirects
  to `eobuwie.com.pl`, a Polish online shoe retailer, as of 2026-08-28
  (verified via direct WebFetch); no independent standalone product remains
  to evaluate.
- **Feetz** — unreproducible: we could not independently verify a current,
  reachable product or technical documentation for Feetz in this session
  (WebSearch budget was exhausted before this could be chased down); flagged
  as UNVERIFIED status rather than asserted defunct, but not actionable
  without further research.
- **Mysize / MySizeID** — worse than OS primitive / off-target: the
  current company homepage (fetched 2026-08-28) describes MySizeID as part
  of a broader "omnichannel e-commerce platform and provider of AI-driven
  apparel sizing" with no foot-specific protocol or accuracy claim
  discoverable on the homepage; the product has generalized away from the
  foot-scanning niche this dossier needed.
- **Neatsy** — off-target pivot: the company (fetched as `neatsy.ai`,
  2026-08-28) has become "Neatsy Health," a remote orthopedic telehealth
  platform ("surgeons and physical therapists" consultations) with a
  general "patented AI computer vision" movement-analysis feature; no
  foot-scanning-specific protocol or accuracy number is published. Notable
  only as a market signal that a foot/shoe-fit CV startup pivoted toward
  our exact space (movement tracking for a telehealth product).
- **Aetrex Albert / Albert 2 Pro** — studio hardware: requires a dedicated
  kiosk with 4 Intel RealSense depth cameras; vendor claims "accuracy up to
  1mm" [vendor] with no independent validation found. Structurally
  incompatible with a phone-only, no-special-hardware product regardless of
  accuracy.
- **Nike Fit** — closed, unreproducible: proprietary in-app feature (from
  the Invertex/"Fitting Reality" acquisition), 13-point AR-based scan,
  vendor/press claim of "2mm accuracy" sourced only from launch-era press
  (Dezeen/Designboom, 2019) [vendor via secondary press, not primary Nike
  documentation]; no independent peer-reviewed validation found, and no
  public API to build against.
- **Snapfeet** — closed, unreproducible: proprietary B2B SDK, 4–5 photo
  multi-view protocol with on-device 3D reconstruction [vendor]; no
  independent accuracy or repeatability data found.
- **RTMPose, ViTPose used naively in-browser** — dependency hell /
  architecture mismatch: both are Apache-2.0 and technically strong, but
  neither ships a first-class WASM/TF.js browser deployment path the way
  MediaPipe/MoveNet do; using them in-browser would require a real ONNX
  Runtime Web or WebGPU port effort. Not rejected on license or accuracy —
  rejected as a *first* choice for the browser tier specifically; both
  remain reasonable for a server-side or native-app batch-analysis tier.
- **PoseNet (legacy tfjs-models)** — worse than OS primitive: superseded by
  MoveNet within the same `tensorflow/tfjs-models` repo/README; no reason
  to choose it over MoveNet today.
- **Generic ORB/SIFT feature-matching for footprint or foot-outline
  registration** — not evaluated in this session at all; this belongs more
  properly to `capabilities/registration/`, noted here only so the next
  agent doesn't assume it was covered.

## 7. Open gaps

1. **No one has tested "untrained user, unsupervised, single self-taken
   photo" repeatability for any foot or posture protocol in this dossier.**
   Every positive repeatability number found (Pohl & Farr's AHI, the pes
   planus photogrammetry ICC, the CVA mobile-app MDC) was produced by a
   trained tester or a physiotherapist executing a standardized protocol.
   Our actual deployment condition — a phone owner photographing their own
   foot or torso with no training, no assistant, and imperfect positioning —
   is untested by the literature. This is the single highest-priority
   empirical gap; a small internal pilot (a handful of users repeating a
   proposed protocol daily for two weeks) would be more valuable than
   further literature search.
2. **No published data connects any specific 2D pose-model output (MediaPipe,
   MoveNet, RTMPose, or Apple Vision) to any of the clinical protocols'
   own landmark definitions.** The CVA protocol needs a C7 spinous-process
   point that does not exist as a native landmark in any of the surveyed
   pose models; FPI-6 needs a rearfoot/forefoot view and manual palpation
   that a single photo cannot fully substitute for; navicular drop needs
   palpation of a specific bony prominence. Building a markerless
   approximation of any of these is a research task, not an integration
   task, and its accuracy/repeatability relative to the marker-based
   original is completely unpublished.
3. **Gait analysis from phone video was only partially covered.** Several
   promising leads surfaced but were not fetched/analyzed in depth in this
   session due to time and WebSearch-budget constraints: "Absolute
   Reliability of Gait Parameters Acquired With Markerless Motion Capture in
   Living Domains" (PMC9245068) and "Validation of Gait Kinematics With Ramp
   and Stair Ascent and Descent Revealed by Markerless Motion Capture ...
   Test-Retest Reliability Study" (PMC12097655) both look directly relevant
   and should be fetched and integrated before any gait feature is built.
4. **Pronation-from-rear-foot-video and pressure-mat alternatives were not
   independently researched in this session** beyond what is implied by the
   FPI-6/navicular-drop/arch-index literature above; the mandate explicitly
   asked for this and it remains a gap. A rear-foot video approach would
   need to solve camera-angle standardization (directly behind the walking
   subject) and is likely to inherit the same transverse/frontal-plane
   weaknesses documented for OpenCap/Theia3D above.
5. **The Chippaux-Smirak / Staheli diagnostic-accuracy discrepancy
   (§3.11) was not resolved** — two different AUC/AUROC number sets
   surfaced from what may be different underlying studies, conflated by
   search summarization. Needs a direct primary-source read before either
   number is used in a product accuracy claim.
6. **SAPO/PAS's actual license and current maintenance status were not
   confirmed** — we have its validation numbers but not its distribution
   terms or whether the tool is still actively developed. Low priority
   given it is a marker-based desktop tool unlikely to be adopted directly,
   but worth a five-minute check before citing it in any external-facing
   material.
7. **No independent validation of Apple's Vision Body Pose 3D API exists**
   that this session could locate — a real gap for an "ADOPT" candidate;
   worth an internal bench comparison against MediaPipe on the same footage
   before leaning on it for anything user-facing.
8. **The barefoot-on-glass / wet-footprint phone-photo capture idea (§3.11)
   is our own extrapolation from the mandate's A4-paper hint, not something
   found validated anywhere in the literature searched.** It should be
   treated as a hypothesis to bench-test, not an established technique.
9. **The medical-claims boundary for posture is drawn here from the FDA's
   January 2026 general-wellness guidance's general framework (physical
   fitness claims, no disease/diagnosis reference) rather than from any
   FDA statement specific to posture, scoliosis screening, or foot
   pronation** — the guidance document itself (fetched and read in full,
   §8) does not mention posture, gait, scoliosis, or feet even once. Our
   placement of "track your posture trend for fitness awareness" inside the
   safe harbor and "screen for / diagnose scoliosis, kyphosis, or flatfoot"
   outside it is this dossier's own [inference] applying the general
   framework, not a citable FDA determination — legal review is still
   advisable before shipping any claim that could be read as diagnostic
   (e.g., naming a specific condition, or a "consult a doctor" trigger tied
   to a threshold value).

## 8. Sources

All accessed 2026-08-28 unless noted otherwise.

**Directly fetched primary sources (full text via NCBI E-utilities, official
guidance PDF, or repo files):**
- Gallego-Izquierdo T, Arroba-Díaz E, García-Ascoz G, Val-Cano MdA, Pecos-Martin D,
  Cano-de-la-Cuerda R. "Psychometric Proprieties of a Mobile Application to
  Measure the Craniovertebral Angle." Int J Environ Res Public Health.
  2020;17(18):6521. https://pmc.ncbi.nlm.nih.gov/articles/PMC7559098/ — DOI
  10.3390/ijerph17186521
- Pohl MB, Farr L. "A comparison of foot arch measurement reliability using
  both digital photography and calliper methods." J Foot Ankle Res.
  2010;3:14. https://pmc.ncbi.nlm.nih.gov/articles/PMC2914096/ — DOI
  10.1186/1757-1146-3-14
- Kartal EM, Taskıran G, Cetin H, Yuncu M, Ertan MB, Kose O. "Smartphone
  Photogrammetry as a Tool for Pes Planus Assessment: Reliability and
  Agreement with Radiographic Measurements." Diagnostics. 2026;16(2):253.
  https://pmc.ncbi.nlm.nih.gov/articles/PMC12840131/ — DOI
  10.3390/diagnostics16020253
- Rafiq RB, Hoque KM, Kabir MA, Ahmed S, Laird C. "OptiFit:
  Computer-Vision-Based Smartphone Application to Measure the Foot from
  Images and 3D Scans." Sensors. 2022;22(23):9554.
  https://pmc.ncbi.nlm.nih.gov/articles/PMC9739363/ — DOI 10.3390/s22239554
- Kabir MA, Rahman S, Islam MM, Ahmed S, Laird C. "Mobile Apps for Foot
  Measurement: A Scoping Review." https://arxiv.org/pdf/2009.04198 (also
  published as PMC7974751)
- US FDA, Center for Devices and Radiological Health. "General Wellness:
  Policy for Low Risk Devices — Guidance for Industry and Food and Drug
  Administration Staff." Issued January 6, 2026 (supersedes the September
  27, 2019 version). https://www.fda.gov/media/90652/download
- GitHub API (`gh api repos/<org>/<repo>`) for: google-ai-edge/mediapipe,
  CMU-Perceptual-Computing-Lab/openpose, open-mmlab/mmpose,
  ViTAE-Transformer/ViTPose, ultralytics/ultralytics,
  stanfordnmbl/opencap-core, perfanalytics/pose2sim, davidpagnon/Sports2D,
  tensorflow/tfjs-models, StandardCyborg/* (license, last-push date, star
  count, open-issue count, archived status)
- Raw `LICENSE` files fetched directly: CMU-Perceptual-Computing-Lab/openpose
  (`raw.githubusercontent.com/.../master/LICENSE`), ultralytics/ultralytics
  (`raw.githubusercontent.com/.../main/LICENSE`), open-mmlab/mmpose
  (`raw.githubusercontent.com/.../main/LICENSE`)
- README files fetched directly: `StandardCyborg/StandardCyborgSDK`,
  `perfanalytics/pose2sim`, `davidpagnon/Sports2D`,
  `open-mmlab/mmpose/projects/rtmpose`, `tensorflow/tfjs-models/pose-detection`
- `standardcyborg.com` (company status, fetched directly), `esize.me`
  (redirect target, fetched directly), `mysizeid.com` (fetched directly),
  `neatsy.ai` (fetched directly), Volumental blog post
  ("independent-research-shows-the-volumental-3d-foot-scanner...", fetched
  directly), `developers.google.com/edge/mediapipe/solutions/vision/pose_landmarker`
  (fetched directly)

**Secondary sources (WebSearch result summaries, not independently fetched
in full — flagged inline wherever cited above; re-verify before treating as
load-bearing):** search syntheses covering Volumental/Aetrex/Nike Fit vendor
claims and the Texas A&M independent study; FPI-6 inter/intra-rater ICC
ranges across multiple named studies (Morrison 2009 JFAR; Frontiers in
Bioengineering 2024; Nature Scientific Reports 2022; PMC9889869); navicular
drop test ICC ranges (multiple ScienceDirect/ResearchGate sources, 2024–2025);
Cavanagh-Rodgers Arch Index within/between-day reliability figures;
Chippaux-Smirak/Staheli/Harris Imprint diagnostic-accuracy comparisons
(PMC10326398 and a second, possibly distinct, source with conflicting
numbers — see §7 gap #5); Williams & McClay AHI intertester ICC figures;
scoliometer/Adams forward bend ICC and SEM figures (multiple sources);
SAPO/PAS validation mean-error and inter-rater-reliability figures; OpenCap
squat/overhead-squat RMSE and CMC figures (ScienceDirect, Taylor & Francis);
Theia3D RMSD figures across multiple validation papers; MediaPipe-vs-Qualisys
correlation figures ("Accuracy Evaluation of 3D Pose Estimation with
MediaPipe Pose for Physical Exercises," ResearchGate); day-to-day standing
posture repeatability claims (ScienceDirect "Postural alignment in standing:
A repeatability study" and "Consistency of standing and seated posture of
asymptomatic male adults...", titles located but full text not independently
fetched — see §7).
