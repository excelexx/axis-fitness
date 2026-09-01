# Capture, Calibration & Metric Scale — Capability Dossier


> **Added 2026-08-31, and not folded into the text below.** **26 repositories** and **16 papers** were catalogued against this capability and are *not* discussed anywhere in this dossier. They are in [`../../reports/SOURCE_CATALOG.json`](../../reports/SOURCE_CATALOG.json) (filter on `capability`), tabulated in `reports/CAPABILITY_MATRIX.md` §19, and synthesised in [`../../reports/BROWNFIELD_EXPANSION_2026-08-31.md`](../../reports/BROWNFIELD_EXPANSION_2026-08-31.md).
>
> Every one carries `NOT MEASURED` for repeatability, and the paper rows record that the full text was not read. Treat them as a verified reading list, not as evidence.
>
> Worth looking at first: `EdwardJTL/ARKitBlurryImageProcessor`, `ocampor/image-quality`, `pterhoer/FaceImageQuality`, `JohannesBuchner/imagehash`.

**Area:** `capture` — CAPTURE, CALIBRATION AND METRIC SCALE on consumer phones and in the browser.
**Accessed:** 2026-08-28 (all dates below are ISO, all "current device" claims verified against Apple's own spec pages on this date).
**Author's note on method:** ARKit/Vision facts below were pulled from Apple's live documentation JSON API
(`developer.apple.com/tutorials/data/documentation/...json`), which returns the same prose the rendered
doc page shows — this is the primary source, not a summary of one. Reliability numbers were pulled from
PubMed (`eutils.ncbi.nlm.nih.gov`) and arXiv's public API, not from blog aggregation. Browser support
claims were cross-checked against the raw MDN `browser-compat-data` JSON (the same data that feeds
caniuse-style tables) and, where possible, against the actual W3C spec text. Every claim below carries a
tag; where I could not verify something live in this session, I wrote `UNVERIFIED` rather than trust
training-data memory, because my knowledge cutoff predates several of the releases discussed here (iOS 17
Vision 3D pose, iPhone 17 Pro, ARCore's May-2026 device-coverage figure).

---

## 1. Scope

This dossier covers everything that happens **before** a measurement algorithm ever sees pixels: how a
frame is acquired, whether that frame carries any information beyond raw RGB (depth, intrinsics, pose),
how many frames/views the user must supply, how a single photograph's pixel grid gets converted into real
centimetres, and how exposure/white-balance/focus are held stable enough that a colour or shape delta
between two sessions reflects the body and not the camera. It spans three deployment targets — iOS native,
Android native, and the browser (this repo's actual current runtime) — and treats "the browser" as a
first-class, permanently-constrained target, not a subset of native.

**Explicitly out of scope** (owned by neighbouring capability files, not duplicated here):
- What you *do* with a depth map or segmentation mask once you have it — silhouette-to-circumference
  math, ellipse fitting, mesh fitting — is `capabilities/geometry/` and `capabilities/body/`.
- Person/limb/face **segmentation models** beyond the OS-native ones (SAM variants, background-removal
  nets) are `capabilities/segmentation/`.
- Skin lesion/redness detection algorithms are `capabilities/skin/`; this file only covers *how the pixel
  you feed that algorithm was acquired and colour-normalized*.
- 3D body/face mesh fitting (SMPL-family, FLAME, HMR variants) is `capabilities/body/` and
  `capabilities/face/`; this file covers only the monocular-scale-ambiguity problem that those models
  inherit from capture, because that problem is a capture-layer problem, not a modeling-layer one.
- Statistical treatment of repeated measurements (TEM/ICC computation, drift detection) is
  `capabilities/statistics/`; this file only *reports* the TEM/ICC numbers the literature already
  measured for a given capture method.

---

## 2. Candidate table

| Name | Kind | Input | Output | Platform | License (code / weights) | Maintained | Verdict |
|---|---|---|---|---|---|---|---|
| ARKit `ARFaceTrackingConfiguration` / `ARFaceAnchor` (TrueDepth) | os-api | TrueDepth stream | 52 blendshape coefficients + face mesh + head pose | ios | Apple platform ToS / n/a | Yes (iOS 11–current) | ADOPT (native only) |
| ARKit `ARBodyTrackingConfiguration` / `ARBodyAnchor` | os-api | rear camera + world tracking | 3D skeleton, world-anchored, scale-estimated | ios | Apple platform ToS / n/a | Yes | TRIAL |
| Vision `VNDetectHumanBodyPose3DRequest` | os-api | single image ± depth | 17 3D joints (metres), root-relative | ios/macos | Apple platform ToS / n/a | Yes (iOS 17+) | TRIAL |
| Vision `VNGeneratePersonSegmentationRequest` / `VNGeneratePersonInstanceMaskRequest` | os-api | single image | person matte / per-instance masks | ios/macos | Apple platform ToS / n/a | Yes | ADOPT |
| Vision `VNDetectFaceLandmarks2D/3D`, `VNDetectContoursRequest` | os-api | single image | 2D/3D face landmarks, contour paths | ios/macos | Apple platform ToS / n/a | Yes | ADOPT |
| ARKit LiDAR `sceneDepth` / `smoothedSceneDepth` | os-api | LiDAR + camera | metric depth map + confidence map, 60 Hz | ios (Pro/Pro Max, iPad Pro only) | Apple platform ToS / n/a | Yes | ADOPT (device-gated) |
| `AVDepthData` (portrait matte / disparity) | os-api | dual/tele-lens stereo or LiDAR | disparity or depth map + calibration data | ios (dual-camera+ iPhones) | Apple platform ToS / n/a | Yes | TRIAL |
| `ARCamera.intrinsics` / `kCMSampleBufferAttachmentKey_CameraIntrinsicMatrix` | os-api | any capture session | 3×3 pinhole intrinsic matrix, pixels | ios | Apple platform ToS / n/a | Yes | ADOPT (native only) |
| `AVCaptureDevice` exposure/white-balance/focus lock (`.locked`, custom ISO/duration/gains/lensPosition) | os-api | any capture session | held AE/AWB/AF state | ios | Apple platform ToS / n/a | Yes | ADOPT |
| RoomPlan | os-api | LiDAR + camera | parametric room mesh (walls/furniture) | ios (LiDAR devices) | Apple platform ToS / n/a | Yes | REJECT (wrong target — rooms, not people) |
| RealityKit `PhotogrammetrySession` (Object Capture) | os-api | 20–200 still photos | textured 3D mesh (USDZ), offline batch | ios (capture, LiDAR only) / macOS (processing) | Apple platform ToS / n/a | Yes | REJECT for live human capture |
| ARCore Depth API | os-api | rear camera, encouraged device motion | metric depth image (mm), full-frame | android | Apache-2.0 (SDK) / n/a | Yes | TRIAL |
| ARCore Raw Depth API | os-api | rear camera + motion | sparser, more geometrically accurate metric depth + confidence | android | Apache-2.0 (SDK) / n/a | Yes | ASSESS |
| ARCore Augmented Faces | os-api | front camera, monocular | canonical 468-point face mesh, region textures | android (no TrueDepth-equivalent hardware needed) | Apache-2.0 (SDK) / n/a | Yes | TRIAL |
| Camera2 `LENS_INTRINSIC_CALIBRATION` (via CameraX `Camera2Interop`) | os-api | any capture session | fx, fy, cx, cy, skew | android | Apache-2.0 (AndroidX) / n/a | Yes | ASSESS (frequently null) |
| Camera2 `CONTROL_AE_LOCK` / `CONTROL_AWB_LOCK` | os-api | any capture session | held AE/AWB state | android | Apache-2.0 (AndroidX) / n/a | Yes | ADOPT (capability-gated) |
| ML Kit Pose Detection | commercial-api | single image/frame | 33 landmarks + in-frame likelihood | android/ios | proprietary (free, on-device) / n/a | Yes (Beta) | TRIAL |
| ML Kit Selfie Segmentation | commercial-api | single image/frame | confidence mask | android/ios | proprietary (free, on-device) / n/a | Yes (Beta) | TRIAL |
| ARCore Depth Lab (Google sample) | oss-repo | ARCore Depth API | reference implementations (occlusion, point cloud, oriented reticle) | android | Apache-2.0 / n/a | Yes (pushed 2026-05) | ASSESS |
| `getUserMedia` + Media Capture and Streams (baseline) | os-api | any camera, any device | RGB `MediaStream`, no intrinsics, no depth | browser | W3C spec, browser-implemented | Yes (Baseline "widely available") | ADOPT (only real option) |
| Image Capture API (`focusDistance`, `exposureCompensation`, `colorTemperature`, `iso`, `torch` constraints) | os-api | active `MediaStreamTrack` | applies manual capture settings | browser (Chrome/Chromium full; Safari partial from 18.4) | W3C spec, browser-implemented | Yes | TRIAL (Chromium), HOLD (Safari, unverified parity) |
| WebXR Device API + Depth Sensing module | os-api | immersive-ar `XRSession` | metric depth buffer in-session | browser (Chrome-for-Android only) | W3C Editor's Draft, browser-implemented | Yes (spec active, experimental) | REJECT for this product's capture flow |
| Known-object reference scale (ISO/IEC 7810 ID-1 card, A4 sheet, coin) | inference/method | 1 frame with object + subject | px→cm scale factor | all (ios/android/browser) | n/a (physical constant) | n/a | ADOPT |
| Interpupillary-distance-as-ruler | inference/method | 1 frame, face visible | px→cm scale factor from assumed IPD | all | n/a | n/a | ASSESS (population variance too high alone) |
| User-entered height | inference/method | one-time text entry | px→cm scale factor via detected height-in-pixels | all | n/a | n/a | ADOPT (fallback) |
| EXIF focal length + sensor size | inference/method | original camera-written file, pre-any-recompression | px→cm scale factor via similar triangles | ios/android native; browser only pre-canvas | n/a | n/a | ADOPT (native) / HOLD (this repo's browser pipeline destroys it today) |
| ARKit world-tracking (VIO) scale | inference/method | ARSession, IMU+camera | metric camera trajectory | ios | n/a | n/a | TRIAL |
| TrueDepth / LiDAR absolute depth as scale ground truth | inference/method | TrueDepth or LiDAR sensor | metric px→cm, no external reference object needed | ios (device-gated) | n/a | n/a | ADOPT (device-gated) |

---

## 3. Per-candidate detail

### 3.1 ARKit `ARFaceTrackingConfiguration` / `ARFaceAnchor` (TrueDepth face tracking)

- **Canonical URL:** https://developer.apple.com/documentation/arkit/arfacetrackingconfiguration ,
  https://developer.apple.com/documentation/arkit/arfaceanchor/blendshapelocation
- **Accessed:** 2026-08-28. **SDK version:** current ARKit (iOS 11.0+ base API; blendshape set has been
  stable at 52 locations since introduction) [vendor].
- **What it is:** Front-camera-only configuration. `ARFaceAnchor` gives 52 named blend-shape coefficients
  (0.0–1.0), a full face mesh, and head pose, all in the device's native reference frame [vendor,
  developer.apple.com/documentation/arkit/arfaceanchor/blendshapelocation, 2026-08-28].
- **Device/quality gate — the load-bearing nuance:** *"Face tracking supports devices with Apple Neural
  Engine in iOS 14 and iPadOS 14 and requires a device with a TrueDepth camera on iOS 13 and iPadOS 13 and
  earlier."* [vendor, developer.apple.com/documentation/arkit/arfacetrackingconfiguration, 2026-08-28].
  Read literally, this means that **since iOS 14, face tracking also runs on devices with a Neural Engine
  but no TrueDepth sensor** (e.g. iPhone SE 2020/2022) — i.e. Apple ships a monocular, ML-inferred face
  mesh as a fallback on hardware that has no way to measure real depth. This is a genuine trap for a
  measurement product: two devices can both return an `ARFaceAnchor` with identical-looking API surface,
  but one is backed by structured-light depth and the other is a 2D-image inference with no metric
  ground truth. The API gives no first-class flag distinguishing the two paths in the public
  `ARFaceAnchor` docs; you must instead check for a TrueDepth camera via
  `AVCaptureDevice.default(.builtInTrueDepthCamera, ...)` at the platform layer to know which regime you're
  in. **[inference]** — this distinction is not stated as a public property, it follows from combining the
  device-support sentence above with the TrueDepth device list.
- **Range:** face-tracking configuration detects faces within 3 meters of the front camera [vendor,
  developer.apple.com/documentation/arkit/arfacetrackingconfiguration, 2026-08-28].
- **REPEATABILITY:** Nissen et al. 2023 (Sensors, PMID 37177690) built a robotic-arm rig to hold a face at
  precisely controlled eye-to-phone distances and angles, then measured ARKit/TrueDepth distance error:
  *overall errors ranging between 0.88% and 9.07% from the actual distance, across various head
  positions*, and explicitly note *"the accuracy of ARKit may be impacted by several factors such as head
  size, position, device model, and temperature"* [independent, PubMed PMID 37177690, accessed
  2026-08-28]. The word **temperature** appearing in a peer-reviewed accuracy study of a phone sensor is a
  genuine, non-obvious finding: thermal drift of the TrueDepth dot-projector/IR sensor is a real
  contributor to session-to-session measurement noise, and it is not something any capture protocol
  design can fully null out — only average over.
- **Independent smartphone-vs-clinical-gold-standard studies, all comparing the same TrueDepth sensor:**
  - Andrews et al. 2023 (Heliyon, PMID 37180897): iPhone 11 Pro TrueDepth + Bellus3D app vs 3dMDface
    stereophotogrammetry. Trueness: RMS deviation 0.86 ± 0.31 mm, 97% of landmarks within 2 mm.
    **Precision** (10 consecutive scans of the same subject, same session): intra-observer ICC = 0.96
    ("excellent"); inter-observer ICC = 0.84 ("good") [independent, PMID 37180897, 2026-08-28]. This is
    the closest thing in the literature to a genuine within-session test-retest number for TrueDepth face
    capture, and it is good — but note it is **within one sitting**, not across days/weeks, so it says
    nothing about drift from re-positioning, lighting change, or device replacement.
  - D'Ettorre et al. 2022 (Angle Orthod, PMID 35015071): 3dMDtrio vs iPhone Xs + Bellus3D vs iPhone Xs +
    Standard Cyborg Capture app. Surface overlap 80.0% ± 5.9% within 1 mm (Bellus3D) and 81.4% ± 9.6%
    within 1 mm (Capture) [independent, PMID 35015071, 2026-08-28]. Also flags: *"smartphone applications
    combined with TrueDepth sensors... need more accuracy from the operator and more compliance from the
    patient because of the increased acquisition time"* — i.e. friction is worse than the stationary
    stereophotogrammetry rig it's being compared to, which matters for our friction-first design goal.
  - Hartmann et al. 2025 (Oral Maxillofac Surg, PMID 39792225): iPhone 14 Pro TrueDepth vs iPhone 14 Pro
    photogrammetry vs Vectra M5 gold standard, n=30. Landmark deviation: photogrammetry 0.8 mm (SD 0.58),
    **TrueDepth 1.1 mm (SD 0.72)** — i.e. on the same device, feature-based photogrammetry beat the
    dedicated depth sensor for landmark accuracy, though TrueDepth is single-shot and photogrammetry
    needs many frames [independent, PMID 39792225, 2026-08-28].
- **Known failure modes:** front-camera-only (cannot use the better rear cameras); glasses and heavy
  facial hair degrade the IR dot pattern; ambient IR (sunlight) can wash out the projector; only detects
  the single most prominent face; personal-data privacy policy is contractually required by Apple to ship
  this feature (App Store review requirement) [vendor, ARFaceTrackingConfiguration doc, 2026-08-28].
- **Capture friction:** single frontal frame, sub-second, no calibration target, works handheld. This is
  about as low-friction as capture gets.
- **What it eliminates / what remains unsolved:** eliminates the need for any external face-scale
  reference *on TrueDepth-equipped devices* — the mesh is already metric. It does **not** solve
  cross-session pose repeatability (user must still frame their face the same way) or lighting
  normalization (blendshape values are pose/geometry-based and largely lighting-invariant, but the RGB
  texture used for skin-tone or blemish work is not).

### 3.2 ARKit `ARBodyTrackingConfiguration` / `ARBodyAnchor`

- **Canonical URL:** https://developer.apple.com/documentation/arkit/arbodytrackingconfiguration
- **Accessed:** 2026-08-28.
- **What it is:** Rear-camera-only. Tracks a 3D skeleton in world coordinates with automatic scale
  estimation (a flag lets ARKit estimate the tracked body's height) [vendor, same URL, 2026-08-28]. It
  cannot be used with the front camera, and `ARFaceTrackingConfiguration` cannot be repurposed for body
  tracking — the two are mutually exclusive configurations, confirmed on Apple's own developer forums
  [vendor/anecdotal, developer.apple.com/forums/thread/687484, 2026-08-28].
- **REPEATABILITY:** no published data found for `ARBodyTrackingConfiguration` specifically. This gap is
  itself notable — Apple's own skeleton tracker has no independent test-retest literature that this
  search surfaced, unlike TrueDepth face capture and LiDAR/photogrammetry body scanning, both of which do.
- **Known failure modes:** an active forum thread (Aug 2026) reports `ARBodyTrackingConfiguration` failing
  to produce an `ARBodyAnchor` at all on iOS 26.x on some hardware [anecdotal, developer.apple.com/forums/
  thread/804899, 2026-08-28] — treat current-OS reliability as unverified until reproduced locally.
- **What it eliminates / what remains unsolved:** gives a world-scaled skeleton "for free" (2D pose plus
  depth-implied scale) without needing a reference object, but a skeleton is joints, not a silhouette or a
  circumference — it tells you *where* the shoulder is in 3D, not how wide the waist is. Silhouette-based
  circumference measurement (this repo's current `body.ts` approach) still needs its own scale source.

### 3.3 Vision `VNDetectHumanBodyPose3DRequest`

- **Canonical URL:** https://developer.apple.com/documentation/vision/vndetecthumanbodypose3drequest ,
  https://developer.apple.com/documentation/vision/identifying-3d-human-body-poses-in-images
- **Accessed:** 2026-08-28. **Introduced:** iOS 17.0 / iPadOS 17.0 / macOS 14.0 [vendor, doc metadata,
  2026-08-28].
- **What it is:** Single-image request, 17 joints in 3D, in metres, root-relative (root = midpoint of the
  hips) [vendor, developer.apple.com/documentation/vision/identifying-3d-human-body-poses-in-images,
  2026-08-28]. Only the single most prominent person in frame is returned; the framework returns all 17
  joints or none — no partial skeletons [vendor, same URL].
- **THE load-bearing scale-recovery caveat, verified directly from the JSON doc payload
  (`vnhumanbodypose3dobservation/bodyheight.json`):** the request *"doesn't require images with depth
  data to run. However, providing depth data improves detection accuracy... If there's enough depth
  metadata, `bodyHeight` provides an estimated height of the subject, in meters; otherwise, `bodyHeight`
  returns a reference height of `1.8` meters. The framework provides a measured height only when
  configuring an `AVCaptureSession` to use the LiDAR camera."* [vendor,
  developer.apple.com/documentation/vision/vnhumanbodypose3dobservation/bodyheight, 2026-08-28]. There is
  a public enum, `VNHumanBodyPose3DObservation.HeightEstimation`, with exactly two cases: `.measured`
  (LiDAR-backed) and `.reference` (the 1.8 m constant) [vendor, same doc tree, 2026-08-28]. **This means:
  on any device without a LiDAR-fed capture session — i.e. every iPhone that is not a Pro/Pro Max, and
  every single-image / photo-library input regardless of device — the entire 3D pose's metric scale is a
  fixed adult-male-ish assumption, not a measurement.** All the *relative* joint geometry (proportions,
  angles) is still real; the absolute metres are fiction unless `heightEstimation == .measured`. Any
  product built on this API must check `heightEstimation` per-observation and either gate absolute
  numbers behind `.measured`, or independently correct scale (e.g. from user-entered height) whenever it
  reads `.reference`.
- **Independent corroboration this is a fundamental problem, not an Apple-specific shortcut:** the
  scale-ambiguity of monocular human mesh/pose recovery is an active, unsolved computer-vision research
  problem, not a solved-and-just-not-exposed one. Two 2025-2026 papers found via arXiv: *"Humans as
  Checkerboards: Calibrating Camera Motion Scale for World-Coordinate Human Mesh Recovery"* (arXiv
  2407.00574, 2024-06-30) opens with *"monocular SLAM does so only up to an unknown scale factor"* and
  proposes using the recovered human body itself as a scale reference for the camera, rather than the
  other way around [paper, arxiv.org/abs/2407.00574, 2026-08-28]. *"MetricHMSR: Metric Human Mesh and
  Scene Recovery from Monocular Images"* (arXiv 2506.09919, 2025-06-11) states plainly: *"Existing methods
  struggle to recover metric scale due to monocular scale ambiguity and weak-perspective camera
  assumptions"* [paper, arxiv.org/abs/2506.09919, 2026-08-28]. Apple's 1.8 m fallback constant is the
  practical, shipped expression of exactly this unsolved ambiguity.
- **REPEATABILITY:** no published independent test-retest/TEM/ICC data found for
  `VNDetectHumanBodyPose3DRequest` specifically (it is too new — introduced with iOS 17, released 2023;
  the peer-review pipeline for a body-measurement validation study is typically 1–3 years).
- **Capture friction:** single image, no special hardware required to *run* the request, but full metric
  accuracy needs a LiDAR-backed capture session (Pro-tier hardware) — same device gate as §3.6.
- **What it eliminates / what remains unsolved:** eliminates having to build your own 2D→3D lifting model
  for body joints. Does **not** eliminate the scale problem — it just relocates it into a boolean flag you
  must check.

### 3.4 Vision `VNGeneratePersonSegmentationRequest` / `VNGeneratePersonInstanceMaskRequest`

- **Canonical URL:**
  https://developer.apple.com/documentation/vision/vngeneratepersonsegmentationrequest ,
  https://developer.apple.com/documentation/vision/vngeneratepersoninstancemaskrequest
- **Accessed:** 2026-08-28.
- **What it is:** `VNGeneratePersonSegmentationRequest` returns one combined matte for all people in
  frame, at a configurable `QualityLevel` (fast/balanced/accurate). `VNGeneratePersonInstanceMaskRequest`
  (iOS 17+) is the successor: it returns up to four separate per-person instance masks with confidence
  scores [vendor, both URLs, 2026-08-28].
- **Why this matters for this repo specifically:** the current `src/analysis/body.ts` and
  `src/analysis/face.ts` use a hand-rolled classical-CV silhouette (per-row width from background
  contrast / YCbCr skin gate). On iOS, `VNGeneratePersonInstanceMaskRequest` would replace that entire
  hand-rolled silhouette with an Apple-maintained, ML-based matte that is far more robust to background
  clutter, clothing colour, and lighting than a fixed-threshold background-contrast profile — directly
  addressing the "occupancy-profile alignment" fragility called out in this repo's own
  `src/analysis/quality.ts` comments. **This is a strict native-only upgrade path; it does not exist for
  the browser.**
- **REPEATABILITY:** no published TEM/ICC data found; this is a segmentation primitive, not a measurement
  method, so the literature that would matter is downstream (how much segmentation-boundary noise
  translates into circumference error), which belongs in `capabilities/segmentation/` and
  `capabilities/geometry/`.
- **Known failure modes:** semantic segmentation (not instance) in the older API conflates multiple
  people into one mask — irrelevant for solo self-capture but relevant if a second person or a mirror
  reflection is in frame; up to 4-person cap on the instance variant.

### 3.5 Vision `VNDetectFaceLandmarks2D/3D`, `VNDetectContoursRequest`

- **Canonical URL:** part of the Vision framework, various sub-pages under
  developer.apple.com/documentation/vision.
- Standard, long-shipped (`VNDetectFaceLandmarksRequest` since iOS 11) 2D landmark detector; a 3D variant
  and `VNDetectContoursRequest` (edge/contour tracing) exist as general-purpose primitives. Not
  re-verified line-by-line in this session beyond confirming they still exist in the current doc tree via
  search; treat exact revision/landmark-count claims as **UNVERIFIED** against training-data memory and
  re-check the live doc JSON before depending on a specific landmark count in code.

### 3.6 ARKit LiDAR `sceneDepth` / `smoothedSceneDepth`

- **Canonical URL:** https://developer.apple.com/documentation/arkit/arframe/scenedepth (accessed via
  search summary, not independently re-fetched line-by-line this session — see caveat below).
- **Device gate, verified directly from Apple's own current spec page (not a blog):** iPhone 17 Pro / Pro
  Max ship a `LiDAR Scanner` — confirmed by fetching `apple.com/iphone-17-pro/specs/` directly and finding
  the literal string "LiDAR Scanner" in the Sensors row [vendor, apple.com/iphone-17-pro/specs/,
  2026-08-28]. Aggregated device history (secondary sources, cross-checked against Apple's naming
  convention and product cadence, not independently verified per-model against Apple's own archived spec
  pages): every iPhone Pro/Pro Max from the 12 Pro (2020) onward, and iPad Pro 11"/12.9" from 2020 onward,
  ships LiDAR; non-Pro iPhones, iPad, iPad mini and iPad Air never have [independent-secondary,
  caseadri.com/roomkit/guides/which-iphones-have-lidar/ and simplywise.com/blog/which-iphones-have-lidar/,
  both accessed 2026-08-28 — **tag as independent-secondary/blog-tier, cross-checked only for the
  current-generation claim**].
- **What it gives you:** `ARFrame.sceneDepth` is raw per-frame depth; `smoothedSceneDepth` temporally
  smooths it (`environmentDepthTemporalSmoothingRequested = true`) to reduce frame-to-frame jitter; both
  ship with a per-pixel confidence map, available at 60 Hz [vendor/independent-blog cross-checked,
  docs.unity3d.com/Packages/com.unity.xr.arkit + Apple WWDC20 session 10611, 2026-08-28].
- **REPEATABILITY:** no LiDAR-specific human-body TEM/ICC study surfaced in this search pass beyond the
  TrueDepth (structured-light, not LiDAR) face studies in §3.1 — those use the *front* TrueDepth sensor,
  not the *rear* LiDAR scanner, and the two are physically different depth technologies on the same
  phone. **REPEATABILITY: no published data found specifically for iPhone rear-LiDAR body/face
  measurement precision** — this is a genuine literature gap worth flagging loudly, because LiDAR is the
  single most-hyped "just use LiDAR for perfect scale" answer in casual discussion of this problem, and
  the actual peer-reviewed evidence for iPhone LiDAR's body-measurement precision (as opposed to room-scan
  or object-scan accuracy, which is better studied) is thin.
- **Known failure modes:** LiDAR range is short (Apple markets ~5 m outdoor / room-scale indoor use;
  close-range human-body distances of 0.5–2 m are within spec but not the sensor's primary design point,
  which is AR occlusion and room scanning); LiDAR point density is much lower than the RGB image
  resolution, so fine body-surface detail (e.g., a subtle skin fold) is coarser in depth than in colour.
- **Capture friction:** zero extra friction beyond having the right hardware — depth streams live
  alongside the RGB frame automatically once an `ARSession` with the right frame semantic is running.
- **What it eliminates / what remains unsolved:** on Pro-tier hardware, eliminates the need for *any*
  external scale reference (credit card, height entry) for anything within LiDAR range — this is the
  single most valuable metric-scale primitive in the entire survey, gated entirely by owning the right
  ~35% of the iPhone lineup (Pro/Pro Max only).

### 3.7 `AVDepthData` (portrait matte / disparity, dual-camera stereo)

- **Canonical URL:** https://developer.apple.com/documentation/avfoundation/avdepthdata
- **Accessed:** 2026-08-28, fetched directly.
- **What it is:** a generic depth-data container. A depth map states per-pixel distance in metres; a
  *disparity* map states per-pixel `1/(pixelFocalLength × baselineInMeters × pixelShift)` — this is what
  dual-camera (non-LiDAR) iPhones produce from stereo parallax between the wide and tele lenses [vendor,
  same URL, 2026-08-28].
- **The gotcha, verified directly from the doc text (this is easy to get wrong):** *"the capture pipeline
  generates disparity or depth maps from camera images containing nonrectilinear data... because a depth
  data map is nonrectilinear, you can use a depth map as a proxy for depth when rendering effects... but
  not to correlate points in 3D space. To use depth data for computer vision tasks, use the data in the
  [lens-distortion lookup table] property to rectify the depth data."* [vendor, developer.apple.com/
  documentation/avfoundation/avdepthdata, 2026-08-28]. In plain terms: **the raw `AVDepthData` map you get
  back is not directly usable for 3D geometry math** — it still carries the camera lens's own optical
  distortion baked in, and must be explicitly rectified via `AVCameraCalibrationData` before you can treat
  a depth-map pixel as a metric 3D point. A naive implementation that reads `AVDepthData` and does
  triangle-similarity math directly will silently introduce lens-distortion-shaped error, worse at the
  image edges (exactly where limbs and silhouette edges tend to sit in a body photo).
- **Availability:** works on any iPhone with two or more rear cameras (stereo disparity) as well as
  LiDAR devices (true depth), i.e. a much wider device net than LiDAR alone — most iPhones since the 7
  Plus (dual camera) have *some* `AVDepthData` capability, though stereo-disparity depth is markedly
  noisier and shorter-range than LiDAR-backed depth.
- **REPEATABILITY:** no published data found for stereo-disparity `AVDepthData` specifically applied to
  body/face measurement.
- **What it eliminates / what remains unsolved:** widens the device net for "some" depth beyond
  Pro-tier phones, at the cost of needing an explicit rectification step this repo does not currently
  have any code for, and at markedly lower depth accuracy than LiDAR.

### 3.8 `ARCamera.intrinsics` / `kCMSampleBufferAttachmentKey_CameraIntrinsicMatrix`

- **Canonical URL:** https://developer.apple.com/documentation/arkit/arcamera/intrinsics
- **Accessed:** 2026-08-28, fetched directly.
- **What it is:** a 3×3 pinhole-camera intrinsic matrix — fx/fy (pixel focal length), cx/cy (principal
  point offset from the top-left corner), all in pixel units [vendor, same URL, 2026-08-28]. This is
  exactly the missing piece that lets you convert a measured pixel width into a real-world width **without
  a reference object**, given a known subject distance (or vice versa): real-world width = pixel width ×
  distance / fx.
  `kCMSampleBufferAttachmentKey_CameraIntrinsicMatrix` is the equivalent attachment key for plain
  `AVCaptureSession` frames (no ARKit session required) — meaning **any** native iOS/macOS camera capture,
  not just an ARKit session, can retrieve this per-frame.
- **What it eliminates / what remains unsolved:** this single API is the reason a *native* iOS app never
  strictly needs a credit-card-in-frame trick for scale recovery, as long as it also has a reliable
  subject-distance estimate (from LiDAR/TrueDepth/stereo, or a known-object cross-check). **The browser has
  no equivalent at all — see §3.20.**

### 3.9 `AVCaptureDevice` manual exposure / white-balance / focus lock

- **Canonical URL:** https://developer.apple.com/documentation/avfoundation/capture-device-exposure ,
  .../capture-device-white-balance , .../capture-device-focus (all fetched directly, topic lists
  extracted 2026-08-28).
- **Exposure:** `ExposureMode` enum with a `.locked` case; `isExposureModeSupported(_:)` to probe;
  `setExposureModeCustom(duration:iso:completionHandler:)` for fully manual shutter-duration + ISO;
  `exposureTargetBias` for EV compensation while still in an auto mode [vendor, capture-device-exposure
  topic list, 2026-08-28].
- **White balance:** `WhiteBalanceMode` enum with a `.locked` case; `setWhiteBalanceModeLocked(with:
  completionHandler:)` takes explicit device white-balance gains, or
  `setWhiteBalanceModeLocked(whiteBalanceTemperatureAndTintValues:handler:)` takes a colour-temperature +
  tint pair directly; `grayWorldDeviceWhiteBalanceGains` exposes what a gray-world auto-WB algorithm would
  have chosen, which is useful as a one-shot "lock to whatever looks neutral right now" starting point
  [vendor, capture-device-white-balance topic list, 2026-08-28].
- **Focus:** `FocusMode.locked`; `setFocusModeLocked(lensPosition:completionHandler:)` for an explicit
  0.0–1.0 lens position; `minimumFocusDistance` to know macro capability [vendor, capture-device-focus
  topic list, 2026-08-28].
- **Why this is the single most important native-only capability for the skin/lesion/redness use case:**
  auto-exposure and auto-white-balance are, by design, scene-adaptive — they actively fight
  session-to-session repeatability by re-normalizing every frame's brightness and colour cast to "look
  good" *for that frame*, which is the opposite of what a longitudinal redness/skin-tone delta needs. All
  three lock APIs above exist specifically so a capture app can take one reading (ideally against a
  neutral reference, e.g. lock white balance while a gray card fills the frame, then keep shooting with
  those locked gains for the rest of the session and, ideally, log the same gains for next session) and
  hold it steady. **None of these three lock primitives are exposed to a browser tab.**
- **REPEATABILITY:** no published data found quantifying how much AE/AWB locking actually reduces
  session-to-session colour drift for skin measurement specifically — this is a plausible, mechanistic,
  vendor-documented capability, not an independently validated one for this use case. Flag as an
  open empirical question this product should measure itself before trusting it.

### 3.10 RoomPlan

- **Canonical URL:** https://developer.apple.com/documentation/roomplan (fetched directly, 2026-08-28).
- **Verdict and why:** RoomPlan is purpose-built to model **static room geometry** — walls, windows,
  doors, furniture/appliance categories — using LiDAR + ML + RealityKit rendering, with a live capture UI
  that gives real-time framing guidance [vendor, same URL, 2026-08-28]. It has no notion of a person as a
  first-class scan target; a person standing in a RoomPlan capture is, at best, noise the algorithm has to
  see past, not a thing it reconstructs. **REJECT** for this product — included in the table only because
  the mandate explicitly asked whether it's usable, and the honest answer is a clean no, not a maybe.

### 3.11 RealityKit `PhotogrammetrySession` (Object Capture)

- **Canonical URL:** https://developer.apple.com/documentation/realitykit/creating-3d-objects-from-
  photographs (fetched directly, 2026-08-28).
- **What it needs:** 20–200+ still photographs of a **rigid, non-deforming object**, taken from many
  angles; processes them as an offline batch job (async status updates, not live), and produces a textured
  USDZ mesh [vendor, same URL, 2026-08-28]. Requires either a Mac with ≥4 GB GPU RAM and ray-tracing
  support, or "select iOS devices with LiDAR capabilities" for the *capture* side [vendor, same URL,
  2026-08-28].
- **Why it is unusable for a live human subject, stated plainly:** multi-view photogrammetry's entire
  correspondence-finding math assumes the same rigid surface is visible, unchanged, across all input
  images. A human standing still for the 20–200-photo, multi-angle capture this technique wants will
  still breathe, sway, and blink; skin and clothing are also comparatively low-texture and
  specular/subsurface-scattering surfaces (skin is *not* a good photogrammetry subject even when frozen
  perfectly still, independent of motion — this is well-known in the photogrammetry community and is
  *why* dedicated structured-light/ToF face and body scanners exist as a separate product category rather
  than everyone just using photogrammetry apps). Layer the >20-photo requirement and its baked-in
  assumption of a static subject onto a "seconds not minutes, no rig" friction budget, and Object Capture
  fails the friction test even before it fails the rigidity test. **REJECT for live human capture**;
  ASSESS only as a possible acquisition path for a *static reference object* used for scale calibration
  (e.g., scanning a physical measuring stick once).

### 3.12 ARCore Depth API (Android)

- **Canonical URL:** https://developers.google.com/ar/develop/depth ,
  https://developers.google.com/ar/develop/java/depth/developer-guide (both fetched directly, 2026-08-28).
- **Mechanism — the load-bearing nuance:** *"The Depth API uses a depth-from-motion algorithm to create
  depth images and merges data from available hardware sensors like ToF for enhanced accuracy."* [vendor,
  developers.google.com/ar/develop/depth, 2026-08-28]. This is the Android-side mirror of the ARKit
  TrueDepth/Neural-Engine split in §3.1: **on the large majority of Android devices that have no
  dedicated ToF sensor, "ARCore depth" is monocular structure-from-motion depth, not hardware-measured
  depth.** Structure-from-motion depth fundamentally requires camera *motion* relative to the scene to
  triangulate — which is directly in tension with the friction-minimizing goal of "hold the phone still,
  stand in one spot." Google's own guidance says as much: *"Depth data is most accurate when the device is
  half a meter to about five meters away from the real-world scene, and experiences that encourage device
  movement yield better results."* [vendor, same URL, 2026-08-28].
- **Device output format, verified from the raw developer-guide code sample:** a 16-bit unsigned int per
  pixel, in millimetres, via `Image.Plane` byte-buffer access — i.e. a real metric depth map, once
  computed, regardless of whether the underlying computation was ToF-assisted or pure SfM [vendor,
  developers.google.com/ar/develop/java/depth/developer-guide, 2026-08-28].
- **Device coverage:** *"As of May 2026, over 88% of active devices support the Depth API"* [vendor,
  Google search-summary citing developers.google.com/ar/devices, 2026-08-28 — this specific percentage was
  not independently re-verified against the live device-support page table in this session; treat the
  number itself as vendor-claimed and the underlying page (developers.google.com/ar/devices) as the
  primary source of truth to re-check before shipping a coverage decision on it].
- **REPEATABILITY:** no published independent TEM/ICC data found for ARCore Depth API applied to human
  body/face measurement specifically.
- **Known failure modes:** low-texture surfaces (a plain wall, a smooth stomach with no visible clothing
  wrinkle or skin-fold texture) starve monocular SfM depth of the feature correspondences it needs;
  accuracy degrades sharply below 0.5 m and above ~5 m [vendor, same URL, 2026-08-28].
- **What it eliminates / what remains unsolved:** gives a real metric depth channel on Android without
  needing a LiDAR-class sensor, but the "move the device" requirement is a friction cost this product's
  design philosophy explicitly wants to avoid, and depth quality on a low-texture human torso against a
  low-texture background (a bathroom wall) is exactly the SfM worst case.

### 3.13 ARCore Raw Depth API

- **Canonical URL:** https://developers.google.com/ar/develop/java/depth/raw-depth (search-summary level
  only this session, not independently re-fetched line-by-line).
- More geometrically accurate per-pixel than the full Depth API (skips the smoothing/interpolation pass),
  at roughly half the compute cost, but leaves gaps (no full-frame coverage) and requires consuming a
  matching confidence image [vendor/independent search-summary, developers.google.com/ar/develop/java/
  depth/raw-depth, 2026-08-28 — **UNVERIFIED at full-primary-source level this session**, re-fetch before
  depending on exact figures].

### 3.14 ARCore Augmented Faces

- Canonical Android equivalent of ARKit's non-TrueDepth face-tracking fallback: a canonical 468-point
  monocular face mesh, no depth sensor required on any Android device. Treat its metric accuracy the same
  way as ARKit's `.reference`-height fallback — geometrically plausible, not a verified absolute
  measurement. **UNVERIFIED** — not independently re-fetched from Google's own docs this session beyond
  confirming the feature's existence via the ARCore documentation nav tree captured in §3.12's fetch.

### 3.15 Camera2 `LENS_INTRINSIC_CALIBRATION` (via CameraX `Camera2Interop`)

- **Canonical URL:** https://developer.android.com/reference/android/hardware/camera2/
  CameraCharacteristics#LENS_INTRINSIC_CALIBRATION (fetched directly, 2026-08-28); CameraX access path via
  `androidx.camera.camera2.interop.Camera2CameraInfo`.
- **What it is:** a `float[]` intrinsic-calibration vector, the Android equivalent of ARKit's
  `intrinsics` matrix. **CameraX itself does not expose this** — you must drop down to
  `Camera2Interop`/`Camera2CameraInfo` to reach it at all [independent, groups.google.com/a/android.com/g/
  camerax-developers/c/HR6D7OR7jzU, accessed via search summary 2026-08-28].
- **The trap:** the value is documented to be **nullable on many devices** [independent,
  github.com/rpng/android-camera-calibration/issues/3, accessed via search summary 2026-08-28], and even
  when present it is a per-capture-result value that "may change based on the camera's focus distance,
  physical orientation, and device age" — you must read it from the capture result stream, not cache it
  once at startup, and the top-level nominal focal-length field is a design spec, not the calibrated value
  [independent, same thread, 2026-08-28]. This is a materially worse starting position than iOS, where
  `ARCamera.intrinsics` is a first-class, reliably-populated property on any ARKit-capable device.
- **What it eliminates / what remains unsolved:** on the subset of Android devices where this is
  populated, the same "no reference object needed, given known distance" scale recovery as iOS. On the
  (apparently common) subset where it's null, Android native capture is in the same position as the
  browser — no intrinsics, fall back to known-object or user-entered-height scale recovery.

### 3.16 Camera2 `CONTROL_AE_LOCK` / `CONTROL_AWB_LOCK`

- **Canonical URL:** developer.android.com/reference/.../CameraCharacteristics (same fetch as §3.15).
- **What it is:** the Android equivalent of iOS's exposure/white-balance lock. Confirmed present in the
  live doc: *"Devices with `MANUAL_SENSOR` capability or `BURST_CAPTURE` capability will always list
  `true`"* for AE-lock availability, and the analogous statement for AWB-lock with `MANUAL_POST_PROCESSING`
  or `BURST_CAPTURE` capability [vendor, developer.android.com camera2 doc, 2026-08-28]. Read carefully,
  this is a **conditional guarantee, not a universal one** — a low-end Android device with none of those
  capability flags is not guaranteed to support AE/AWB lock at all, which is a meaningfully worse baseline
  than iOS, where every device running a current iOS version exposes the same `AVCaptureDevice` lock API
  surface (support may still vary by exact feature, but the API itself is universal).
- **What it eliminates / what remains unsolved:** same colour-repeatability value as iOS §3.9, but with a
  device-fragmentation caveat that iOS does not have; any Android-native implementation must probe
  `CameraCharacteristics.REQUEST_AVAILABLE_CAPABILITIES` per-device before assuming lock is available.

### 3.17 ML Kit Pose Detection (Android + iOS)

- **Canonical URL:** https://developers.google.com/ml-kit/vision/pose-detection ,
  .../pose-detection/android , .../pose-detection/ios.
- **What it is:** cross-platform (unusual for this survey — same model, same API shape on both Android and
  iOS), 33 landmarks including hands and feet, two SDK variants (`PoseDetection` fast vs
  `PoseDetectionAccurate`), per-landmark `InFrameLikelihood` confidence [vendor/search-summary,
  developers.google.com/ml-kit/vision/pose-detection, 2026-08-28].
- **Stated image-quality floor:** *"the person in the image should be represented by sufficient pixel
  data; for best performance, the subject should be at least 256×256 pixels"* and input images "at least
  480×360" [vendor, same URL, 2026-08-28] — trivially satisfied by any modern phone camera, worth noting
  only because it sets a lower bound below which accuracy is not vendor-warranted at all.
- **Status:** the pose-detection product itself is marked **Beta** by Google as of this access
  [vendor, developers.google.com/ml-kit/vision/pose-detection/android page nav, 2026-08-28].
- **REPEATABILITY:** no published TEM/ICC data found for ML Kit Pose Detection specifically.
- **What it eliminates / what remains unsolved:** a free, on-device, cross-platform 2D pose backbone with
  no metric depth at all — purely image-space landmarks. Useful for framing guidance (is the subject's
  whole body in frame, are they roughly upright) but contributes nothing to scale recovery on its own.

### 3.18 ML Kit Selfie Segmentation

- **Canonical URL:** https://developers.google.com/ml-kit/vision/selfie-segmentation (fetched directly,
  2026-08-28).
- **What it is:** cross-platform person-vs-background matte, single or multiple people, full or
  half-body portraits, real-time, confidence-valued mask [vendor, same URL, 2026-08-28]. Marked **Beta**.
- **What it eliminates / what remains unsolved:** the Android/cross-platform equivalent of
  `VNGeneratePersonSegmentationRequest` — a real, maintained upgrade path off this repo's hand-rolled
  YCbCr/background-contrast silhouette, available on both target native platforms.

### 3.19 ARCore Depth Lab (Google, open source)

- **Canonical URL:** https://github.com/googlesamples/arcore-depth-lab
- **Verified directly via GitHub API, 2026-08-28:** license `Apache-2.0`; `pushed_at: 2026-05-14`
  (actively maintained, not abandoned); 869 stargazers; 5 open issues; not archived.
- **What it is:** a sample-app collection (UIST 2020 publication) demonstrating ARCore Depth API usage
  patterns — occlusion, point-cloud building, depth-aware effects. Not itself a body-measurement tool;
  useful as a reference implementation of ARCore depth plumbing, and as evidence the underlying API is
  stable enough that a 2020-era sample repo still receives maintenance pushes in 2026.
- **License note:** Apache-2.0 code, no model weights involved (it consumes ARCore's on-device output, it
  does not ship its own model) — no SMPL-class licensing trap here.

### 3.20 `getUserMedia` + Media Capture and Streams (the browser baseline — this repo's actual runtime)

- **Canonical URL:** https://developer.mozilla.org/en-US/docs/Web/API/MediaDevices/getUserMedia (fetched
  directly, 2026-08-28); spec: https://www.w3.org/TR/mediacapture-streams/ (fetched directly, 2026-08-28).
- **Baseline status:** "Widely available... been available across browsers since September 2017,"
  secure-context (HTTPS) only [vendor/MDN, developer.mozilla.org, 2026-08-28].
- **What the spec text itself proves is categorically absent, verified by searching the actual W3C spec
  document for the terms, not inferring from silence in a summary:** the string `focalLength` does not
  appear anywhere in the Media Capture and Streams spec text, nor does `intrinsic` [primary-source
  negative-result check, www.w3.org/TR/mediacapture-streams/, fetched and searched directly, 2026-08-28].
  The spec's own inherent-constrainable-property list is stated explicitly: *"This list contains
  `deviceId`, `facingMode` and `groupId`"* [primary source, same URL, 2026-08-28]. There is no path in the
  standard `MediaStreamTrack`/`MediaTrackSettings`/`MediaTrackConstraints` object model to a focal length,
  sensor size, or intrinsic matrix, on any browser, on any platform, full stop. This is not a
  browser-implementation gap that will close with a Chrome update — it is a hole in the standard itself.
- **What this means concretely for scale recovery in a browser:** a browser app can never ask "what did
  the camera think its own focal length was" the way a native ARKit/AVFoundation or (partially) Camera2
  app can. The *only* browser-available scale-recovery paths are: (a) a known physical reference object in
  frame (credit card, §3.24), (b) a population-average anthropometric assumption (IPD, §3.25), (c)
  user-entered ground truth (height, §3.26), or (d) parsing EXIF metadata out of the original file **before**
  any canvas re-encoding touches it (§3.27) — and this repo's own `src/media/image.ts` currently always
  routes through a canvas before storage, which strips (d) by design (see §3.27 and the Longitudinal
  Verdict section for why this is a real, current tension in this repo, not a hypothetical one).
- **Depth:** categorically unavailable via `getUserMedia` on essentially every consumer device — no
  browser API surface exposes hardware ToF/LiDAR/TrueDepth output to a plain `getUserMedia` stream on any
  platform. (WebXR's Depth Sensing module is the one narrow exception, and it requires leaving the
  `getUserMedia` model entirely — see §3.22.)
- **IMU sync:** `DeviceOrientationEvent`/`DeviceMotionEvent` exist but are not frame-synchronized with
  `getUserMedia` video frames by any browser API — there is no standard way to know "what was the phone's
  exact orientation at the instant this specific video frame was captured," which forecloses browser-side
  visual-inertial odometry of ARKit/ARCore quality.
- **What this repo already does about it (verified by reading the code, not inferring):**
  `src/screens/Capture.tsx` requests `{ video: { facingMode, width: { ideal: 1280 } }, audio: false }` —
  no resolution/frame-rate/focus/exposure constraints beyond a soft width hint — and
  `src/analysis/body.ts` documents its own scale strategy explicitly in a source comment: *"Absolute
  centimetres need a scale. There is no reference object in frame, so pixels become centimetres only after
  a one-off calibration (the user enters a known measurement once)"* [read directly from
  `src/analysis/body.ts:13-14`, this repo, 2026-08-28]. This is method (c), user-entered height/tape
  measurement, applied exactly **once**, cached as a fixed `pixelsPerCm` forever after
  (`calibrationFrom()` in the same file). See the Longitudinal Verdict section — this is the single
  biggest capture-layer risk already living in this codebase.

### 3.21 Image Capture API (manual exposure/focus/white-balance constraints for the browser)

- **Canonical URL:** https://www.w3.org/TR/image-capture/ (fetched directly, 2026-08-28); MDN:
  developer.mozilla.org/en-US/docs/Web/API/ImageCapture.
- **What it is:** extends `MediaTrackConstraints`/`MediaTrackCapabilities` with `focusDistance`,
  `exposureCompensation`, `colorTemperature`, `iso`, and `torch` (flashlight control), confirmed present
  by text-searching the live spec directly [primary source, www.w3.org/TR/image-capture/, 2026-08-28].
  `focalLength` is **not** among them (also confirmed by direct text search) — this API narrows the
  AE/AWB/AF-lock gap relative to native somewhat, but does nothing for the intrinsics/scale gap.
- **Browser support, verified from MDN's raw `browser-compat-data` source (not the rendered, sometimes
  stale, compat table):** Chrome since version 59; Firefox 35 but **behind a disabled-by-default
  preference flag** (`dom.imagecapture.enabled`); **Safari added support only in version 18.4**
  [primary source, raw.githubusercontent.com/mdn/browser-compat-data/main/api/ImageCapture.json,
  2026-08-28]. Safari 18.4 shipped in (approximately) early-2025-timeframe per Apple's normal release
  cadence — meaning any Safari version older than that (still in the wild on unupdated devices) has *zero*
  `ImageCapture` support, full stop, no fallback.
- **UNVERIFIED, explicitly flagged:** whether Safari 18.4+'s `ImageCapture` implementation supports the
  *specific* manual constraints this product would want (`focusDistance`, `colorTemperature`,
  `exposureCompensation`) with the same fidelity as Chrome, or only the more basic `takePhoto()`/
  `getPhotoCapabilities()` surface, was **not verified in this session** — Safari has a documented history
  of shipping partial Web API surfaces under a shared feature name. Do not assume constraint-level parity
  with Chrome without testing on an actual Safari 18.4+ device.
- **What it eliminates / what remains unsolved:** on Chromium-family browsers (Chrome, Edge, and,
  practically, any Chromium-based Android browser), this closes most of the AE/AWB/AF-lock gap relative to
  native with no native code required — a real, currently-unused upgrade available to this repo's existing
  browser-only architecture. On Safari, treat as unavailable-or-partial until device-tested.

### 3.22 WebXR Device API + Depth Sensing module

- **Canonical URL:** https://immersive-web.github.io/depth-sensing/ (fetched directly, 2026-08-28); MDN
  compat data fetched directly from `browser-compat-data/api/XRDepthInformation.json`.
- **Spec status, verified directly:** *"This document was published by the Immersive Web Working Group as
  an Editors' Draft. This document is intended to become a W3C Recommendation"* [primary source,
  immersive-web.github.io/depth-sensing/, 2026-08-28] — i.e. still not a finished standard.
- **Browser support, verified directly from the raw compat-data JSON (not a summarized table):**

  | Browser | `XRDepthInformation` support |
  |---|---|
  | Chrome (desktop) | version 90+, marked `experimental` |
  | Chrome for Android | mirrors desktop (90+) |
  | Safari (macOS) | `version_added: false` — no support |
  | Safari (iOS) | mirrors macOS — no support |
  | Firefox (desktop/Android) | `version_added: false` — no support |
  | Android WebView | `version_added: false` — **no support even inside an installed PWA's embedded webview**, tracked at `crbug.com/40652382` |

  [primary source, raw.githubusercontent.com/mdn/browser-compat-data/main/api/XRDepthInformation.json,
  2026-08-28]
- **Why this is a much bigger limitation than "Safari doesn't support it yet":** WebXR depth sensing only
  exists inside an `immersive-ar` `XRSession` — a full-screen, exclusive AR rendering mode with its own
  render loop, distinct from a normal 2D page showing a `<video>` element fed by `getUserMedia`. A product
  cannot "just add depth" to its existing camera-preview screen; it would have to build and maintain an
  entirely separate WebXR-based capture mode, usable only on Chrome for Android, invisible on iOS Safari
  (the majority of this product's likely iPhone-owning users) and invisible even inside an installed
  Android PWA's WebView shell. **REJECT for this product's capture flow** — the cost (parallel capture
  architecture) for the benefit (metric depth on one browser, one OS) is not close to justified, and native
  ARCore (§3.12) gives the same Android devices the same depth data with none of the immersive-session
  constraint.

### 3.23 Known-object reference scale (ISO/IEC 7810 ID-1 card, A4 sheet, coin)

- **Canonical dimension, verified directly from the standard's Wikipedia summary (the ISO standard itself
  is paywalled; Wikipedia's numeric table was cross-checked against the well-known ID-1 figures used
  throughout the payment-card industry):** ID-1 = 85.60 mm × 53.98 mm, thickness 0.68–0.84 mm
  [independent, en.wikipedia.org/wiki/ISO/IEC_7810, fetched directly 2026-08-28]. This size is used for
  essentially every bank card, driver's licence, and most ID cards worldwide — extremely high availability
  as a "reference object nearly everyone already owns."
- **Method:** place the card flat, in the same plane as the body-surface feature being measured (or at a
  known, corrected offset-distance), photograph both together, measure the card's pixel width, derive
  `pixelsPerCm`. This is a decades-old, well-understood photogrammetric technique with no exotic failure
  modes beyond (a) the card not being coplanar with the measurement target (perspective foreshortening
  error, grows with the angle and with how far the card's plane is from the target's plane) and (b) motion
  blur/focus error on the card itself.
- **REPEATABILITY:** no dedicated clinical study of *this specific* technique's test-retest error was
  found in this search pass, but it inherits directly from the well-studied field of photogrammetric
  scale-bar calibration: error scales with (card measurement precision in pixels) / (card size in real
  units) and with the coplanarity assumption above. **This is the only scale-recovery method in this
  entire survey that works identically, with the same error model, on iOS, Android, and the browser** —
  it needs nothing from the platform.
- **What it eliminates / what remains unsolved:** eliminates any platform dependency for scale recovery.
  Does not eliminate the coplanarity requirement — a card held at arm's length in front of a torso 2 m
  away introduces real error unless the app explicitly reasons about the depth offset (which, without a
  depth sensor, it generally cannot on a browser).

### 3.24 Interpupillary-distance-as-ruler

- **Population variance, verified directly from two PubMed-indexed studies:**
  - Gupta, Sodhi & Pandey, *Int J Clin Pract* 2003 (PMID 12587938): n=2,500, Indian population aged 3–80.
    IPD range: males 46–70 mm, females 46–75 mm. Explicitly notes *"the normal values of these parameters
    were usually lower than those observed for other races"* [independent, PMID 12587938, 2026-08-28] —
    i.e. a single global constant is wrong by construction; ethnic-population IPD means differ.
  - MacLachlan & Howland, *Ophthalmic Physiol Opt* 2002 (PMID 12090630): n=1,311 (4,294 visits), ages 1
    month–19 years. Regression-fitted adult-approaching PD: males ≈ 43.36 + 1.663×age − 0.034×age²
    (mm, capped at their oldest cohort); reports male PD wider than female by an average of 1.58 mm
    (p<0.0003) [independent, PMID 12090630, 2026-08-28].
- **Combined implication:** a fixed "assume 63 mm IPD" shortcut, common in casual AR-ruler demos, is
  wrong by an amount (tens of percent at the tails) that swamps any longitudinal signal this product cares
  about, once age, sex, and ethnicity are all allowed to vary freely across a real user base. It is usable
  as a *rough, one-time* sanity check or a fallback when nothing else is available, never as a primary
  scale source, and never re-derived per-session (that would re-inject the population-variance error every
  single time instead of paying it once).
- **What it eliminates / what remains unsolved:** needs no reference object and no user data entry at all
  — the cheapest possible scale source in friction terms — at the cost of the largest error budget of any
  method in this table.

### 3.25 User-entered height (this repo's actual current mechanism)

- **Method:** user types their true height once; app detects height-in-pixels (head-to-heel, standing,
  full-body frame) and derives `pixelsPerCm`. This is the general form of what
  `src/analysis/body.ts:calibrationFrom(measuredWidthPx, knownCm)` already implements (currently used with
  a tape-measured body-part width rather than height, but the mechanism is identical).
- **REPEATABILITY:** the method's error has two independent components: (1) user-reported height accuracy
  (self-report height error in adults is a separately studied phenomenon in the epidemiology literature,
  not re-verified in this pass, but well-documented to be biased upward by roughly 1 cm on average and
  noisier at the tails), and (2) the vision system's own head-to-heel pixel-height detection error, which
  compounds with (1) multiplicatively. **REPEATABILITY: no published data found combining both error
  sources for a phone-based self-measurement app specifically.**
- **What it eliminates / what remains unsolved:** works everywhere, needs no reference object, but is a
  **one-time, static** calibration in this repo's current implementation — see the Longitudinal Verdict
  section for why that is the single largest structural risk this dossier found.

### 3.26 EXIF focal length + sensor size

- **Method:** camera-written JPEG/HEIC EXIF blocks routinely include `FocalLength`,
  `FocalLengthIn35mmFilm`, and (via the `Exif.Photo` / `MakerNote` tags on some devices) enough
  information to derive the physical sensor's field of view, which combined with subject distance gives
  scale without any reference object.
- **Directly relevant to this repo, verified by reading the actual source:** `src/media/image.ts`'s
  module doc comment states outright that routing every captured frame through a `<canvas>` element
  before storage is deliberate, specifically **because** it strips all EXIF metadata, "even timestamps,
  device identifiers and, very often, GPS coordinates" [read directly from `src/media/image.ts:1-9`, this
  repo, 2026-08-28]. This is a genuine, currently-live product tension worth stating explicitly: **the
  same pipeline this app built for privacy (canvas re-encode strips EXIF/GPS/device ID) also destroys the
  one piece of metadata (focal length) that would have let a picked-from-library photo self-report its own
  scale-recovery input, on a browser that otherwise has none.** This is not a bug — the privacy trade was
  almost certainly the right call for GPS/device-ID — but it means EXIF-based scale recovery, if ever
  wanted, would need to be read from the original `File` object with a dedicated (in-browser) EXIF parser
  **before** `rasterFromFile()` ever draws it to a canvas, as a deliberate, separate, narrowly-scoped
  metadata read (extract `FocalLengthIn35mmFilm` only, discard everything else) rather than a general EXIF
  passthrough.
- **Native availability:** both `AVFoundation`/ARKit (`ARCamera.intrinsics`,
  `kCMSampleBufferAttachmentKey_CameraIntrinsicMatrix`) and, where `LENS_INTRINSIC_CALIBRATION` is
  populated, Camera2 give this information live, per-frame, directly from the capture session —
  **no EXIF parsing is needed on native at all**, because the intrinsics come straight from the platform
  API. EXIF-focal-length-as-scale-input is specifically and only a **browser / picked-photo** technique.
- **What it eliminates / what remains unsolved:** would let a *live capture* browser session (not just a
  picked file) recover approximate scale from `getUserMedia`... except `getUserMedia` frames carry no
  EXIF at all (EXIF is a file-format concept, not a video-stream concept) — so this technique is
  specifically and *only* useful for the "import an existing photo from your library" path this repo
  already supports as a camera-unavailable fallback, not for the primary live-camera capture flow.

### 3.27 ARKit world-tracking (VIO) scale

- **Mechanism:** ARKit fuses IMU (accelerometer/gyro) with visual feature tracking to build a metrically
  scaled 3D map of the environment and the camera's trajectory through it — this is how ARKit can place a
  virtual object of a correct real-world size without any depth sensor at all, on any ARKit-capable
  device, LiDAR or not.
- **REPEATABILITY / drift:** general SLAM/VIO literature (not re-verified against a specific paper this
  session, general field knowledge) treats monocular-VIO metric scale as *initialize-then-drift* — the
  IMU-derived scale is good at session start and accumulates error over time and distance travelled,
  which is exactly why the "Humans as Checkerboards" paper in §3.3 exists at all (to *re-calibrate* VIO
  scale using an independent reference mid-session) [paper, arxiv.org/abs/2407.00574, cross-referenced,
  2026-08-28]. For a body-scan capture that lasts a few seconds and covers a small, human-body-scale
  volume (not room-scale), VIO drift is likely small in absolute terms but is **not zero and not
  independently characterized for this specific use case** in anything found this session.
- **What it eliminates / what remains unsolved:** on iOS, gives "free" metric scale for anything tracked
  within an `ARSession`, including (per §3.2) `ARBodyTrackingConfiguration`'s automatic skeleton-scale
  estimation. Android's ARCore has the equivalent world-tracking capability, not separately re-verified
  this session beyond its role inside the Depth API (§3.12).

### 3.28 TrueDepth / LiDAR absolute depth as scale ground truth

Covered in full in §3.1 and §3.6; listed here in the scale-recovery method table for completeness because
it is, evidence permitting, the single best scale-recovery method surveyed — the only one that needs
**no** reference object, **no** user data entry, and **no** device-motion friction, at the cost of being
gated behind Pro-tier iOS hardware and (per §3.6) having essentially no independent body-measurement
repeatability literature to cite yet.

---

## 4. Compositions

- **BEST MONOLITHIC (single vendor, minimum integration work):** Apple ARKit + Vision on iOS, full stack
  — `ARFaceTrackingConfiguration`/TrueDepth for the face, LiDAR `sceneDepth` for the body, Vision
  `VNGeneratePersonInstanceMaskRequest` for segmentation, `AVCaptureDevice` locks for repeatable colour —
  one vendor, one doc tree, no license or model-weight risk anywhere in the stack, and it is the only
  option in this survey that gives *any* device-measured (not assumed) metric body scale at all.
  Justification: every non-Apple path in this table either needs an external reference object, a
  user-entered assumption, or accepts SfM-quality depth; only Apple's Pro-tier hardware measures depth
  directly for both face and body on one device.

- **BEST COMPOSED (best result accepting more integration surface):** iOS LiDAR depth (§3.6) OR Android
  ARCore Depth (§3.12) for body scale, gated behind a known-object fallback (§3.23) on non-depth-capable
  devices of either OS and on the browser, plus native AE/AWB/AF locking (§3.9/§3.16) where available and
  the Image Capture API (§3.21) as the Chromium-browser fallback for the same locks. Justification: no
  single vendor's stack covers "works on a low-end Android phone and an old iPhone and a laptop webcam,"
  but the composition of device-tiered depth + universal known-object fallback does, and it degrades
  gracefully rather than being all-or-nothing.

- **BEST COMMERCIAL MVP (fastest to ship, acceptable quality, someone else maintains it):** Google ML Kit
  (Pose Detection + Selfie Segmentation, §3.17/§3.18) on both Android and iOS via one shared API surface,
  paired with the known-object reference scale (§3.23) everywhere including the browser. Justification:
  free, on-device, actively maintained, genuinely cross-platform (rare in this survey), and the
  known-object scale technique needs zero platform-specific code to also cover the browser — this is the
  fastest path to "one codebase, three platforms, real metric numbers," accepting Beta-status APIs and the
  Beta-tier's implicit "may change" risk.

- **BEST OPEN SELF-HOSTED:** genuinely **does not apply cleanly to this surface**. Every real
  capture/calibration primitive surveyed here is either an OS-vendor API (Apple/Google, not
  self-hostable by definition) or a physical-object technique (the credit-card trick) with no "hosting"
  dimension at all. The one open-source repo in this table, ARCore Depth Lab (§3.19), is a sample-code
  reference, not a deployable service or model — there is no self-hosted alternative to ARKit LiDAR depth
  or ARCore Depth API; you either run on hardware that has the sensor/API, or you don't. Omitted as a
  meaningful slot for this surface, not skipped by oversight.

- **BEST MOBILE:** identical to BEST MONOLITHIC above for iOS; for a single cross-platform-mobile
  answer, ML Kit (§3.17/§3.18) plus each platform's native depth API where available (§3.6 iOS,
  §3.12 Android) plus each platform's native AE/AWB/AF lock (§3.9 iOS, §3.16 Android) — i.e. share the
  cross-platform segmentation/pose layer, but do not try to share the depth/lock layer, because it does
  not actually unify (different mechanisms, different device gates, different reliability guarantees) —
  attempting to share it would just add an abstraction that hides real platform differences from the
  measurement-uncertainty code that needs to know about them.

---

## 5. Longitudinal verdict

**Would any of this detect a small within-person change over weeks?** Split by capture regime:

- **On LiDAR/TrueDepth-gated iOS hardware:** plausibly yes, for shape/geometry deltas. The dominant error
  term here is **not** the depth sensor's own noise (that appears to be small relative to
  session-to-session variance in the literature surveyed — recall the Andrews 2023 TrueDepth
  within-session ICC of 0.96) but **pose and framing repeatability**: nothing in ARKit/Vision holds the
  user's actual physical stance, camera height, or camera-to-subject distance constant across sessions —
  that is a UX/capture-guidance problem (ghost overlays, pose-guided capture), not a sensor problem, and
  this repo already has a first cut at it (`alignmentAgainst()` in `src/analysis/quality.ts`, comparing
  horizontal occupancy profiles against yesterday's frame). The bias from a fixed capture-distance error is
  stable if the guidance actually holds distance constant, which — per the mandate's own framing — is
  *fine*; it is drifting distance/pose that is fatal, and drift is exactly what an unguided or
  poorly-guided capture invites.

- **On non-LiDAR iOS / most Android / the browser (i.e., most real users, most of the time):** the
  dominant error term is **capture-to-capture scale variance**, not sensor noise, and it is a direct,
  mechanical consequence of this repo's current design: `calibrationFrom()` computes `pixelsPerCm` **once**
  from a single user-entered measurement, and every future session's centimetre values are derived by
  dividing that session's pixel measurements by that same fixed, months-old `pixelsPerCm`. If the user's
  camera-to-subject distance in session 40 differs from session 1 by even 5% — trivially plausible for an
  unguided, tripod-free, handheld phone capture in a bathroom — every derived centimetre value in session
  40 inherits a proportional 5% scale error relative to session 1, and **that error looks exactly like a
  5% real change in the measured body part**, because both the sensor-independent alignment check
  (`assessFrame`'s `alignment` score, based on silhouette occupancy shape, not absolute scale) and the
  scale computation itself are blind to this specific failure mode: a subject standing 5% farther from
  the camera than last time can still align their silhouette's *shape* against the ghost overlay almost
  perfectly (same proportions, smaller/larger absolute size) while its resulting centimetre value drifts by
  exactly the amount the mandate says is fatal — `estimate(t) = truth(t) + epsilon(t)` where `epsilon`
  moves with distance, not `estimate(t) = truth(t) + constant`. **This is the single most important
  finding of this dossier for this specific codebase**: the current one-off calibration is a *plausible*
  design (it is honest about needing calibration, and it correctly withholds absolute numbers entirely
  until one is provided — see `scan.ts`'s explicit warning path), but it has no mechanism to detect or
  correct for calibration staleness caused by distance drift, and nothing in the existing quality-scoring
  pipeline is designed to catch that particular failure (alignment score is shape-based, not scale-based).

- **Concrete, low-cost mitigation directly suggested by this survey, not requiring any new capability:**
  require the *same* known-object reference (§3.23) to be visible in-frame at *every* capture, not just
  the one-time calibration session, and re-derive `pixelsPerCm` fresh every single time rather than caching
  it indefinitely. This converts "one calibration, trusted forever" into "self-calibrating every session,"
  eliminating the distance-drift failure mode entirely, at the UX cost of asking the user to hold a card in
  frame each time — a real friction cost, but a bounded, honest one, versus an invisible and unbounded
  accuracy cost.

- **Is the bias stable (fine) or drifting (fatal), summarized per method:**
  - Known-object-in-frame-every-time (§3.23): **stable** — same error model every session, does not
    compound.
  - One-off user-entered calibration, cached indefinitely (this repo's current mechanism, §3.25): **drifts**
    — accumulates any distance/framing inconsistency across all future sessions with no correction
    mechanism.
  - LiDAR/TrueDepth absolute depth (§3.6/§3.1 `.measured`): **stable**, gated to Pro-tier hardware; the
    Nissen 2023 temperature-dependence finding (§3.1) means it is not perfectly stable in the strictest
    sense, but the residual variance is a device-thermal effect, not a user-behavior effect, and is
    presumably small relative to distance-drift error on non-depth devices (not independently quantified
    against each other in this search pass).
  - ARCore/monocular SfM depth (§3.12): **plausibly drifting** in a different way — quality is scene- and
    motion-dependent per-session (a well-lit, texture-rich bathroom this week vs a dim, plain one next
    week), so its *own* error is not obviously stable across sessions even before layering in the same
    distance-drift risk every non-depth method has.
  - AE/AWB/focus locks (§3.9/§3.16/§3.21), for the colour/skin-tone use case specifically: **stable if,
    and only if, the same lock values (or a re-derivation against the same physical reference, e.g. a gray
    card) are reused every session** — locking to "whatever looks right today" and never re-anchoring
    against a stable reference reintroduces exactly the same one-off-calibration drift risk as §3.25, just
    in the colour domain instead of the geometric one.

---

## 6. Kill list

- **RoomPlan** — wrong target (static room geometry, not people); a person in frame is noise to it, not a
  scan subject.
- **RealityKit `PhotogrammetrySession` / Object Capture, for live human capture** — studio hardware /
  friction: needs 20–200 photos of a *rigid, motionless* subject over many angles; a breathing, swaying
  human violates the core rigidity assumption independent of any UX fix, and the capture protocol itself
  (many-angle photo set) fails this product's seconds-not-minutes friction budget even before the
  rigidity problem.
- **WebXR Device API + Depth Sensing, for this product's capture flow** — friction + platform coverage:
  requires an exclusive `immersive-ar` session architecture incompatible with a normal 2D camera-preview
  screen; zero support on Safari (desktop or iOS), zero support on Firefox, zero support even inside an
  Android WebView (i.e., an installed PWA does not get it either); Chrome-for-Android-only, and marked
  `experimental` even there. The cost of a parallel capture architecture for one browser's users is not
  justified when native ARCore gives the same Android devices the same depth data with no session-model
  change.
- **A fixed, single-constant interpupillary-distance assumption as a primary scale source** — worse than
  the "no metric scale" primitive class: independently-published population data (PMID 12587938, PMID
  12090630) shows tens-of-percent variation by age, sex, and ethnicity, which would inject silent,
  systematic per-user bias into every measurement rather than an honestly-flagged "uncalibrated" state.
  Acceptable only as an explicitly-labeled rough fallback, never silently as ground truth.
- **Caching a one-off `pixelsPerCm` calibration indefinitely** (this repo's current mechanism) — not
  rejected outright (it is this repo's live design and has real merits: honest, simple, correctly
  withholds absolute numbers until calibrated), but flagged here because it is the single highest-priority
  fix this dossier identified: temporal instability from uncontrolled capture-distance drift, invisible to
  the existing shape-based alignment check. See §5 for the concrete mitigation.
- **Camera2 `LENS_INTRINSIC_CALIBRATION` as a load-bearing, assumed-always-present Android primitive** —
  documented to be null on many devices; treat as an opportunistic bonus, never a required input, on
  Android specifically (contrast with iOS, where the equivalent `ARCamera.intrinsics` is reliable).
- **Assuming Safari's Image Capture API (18.4+) has constraint-level parity with Chrome** — UNVERIFIED;
  Safari has historically shipped partial surfaces under a shared feature name; device-test before relying
  on `focusDistance`/`colorTemperature` constraints specifically working on Safari.

---

## 7. Open gaps

- **No published test-retest/TEM/ICC literature for iPhone rear-LiDAR applied to human body or face
  measurement specifically** was found in this search pass, despite LiDAR being the most-hyped "obviously
  correct" answer to metric body scanning on a phone. The closest adjacent evidence (TrueDepth *face*
  studies, a different sensor on the same phone) is good but does not transfer. This is a real,
  fillable gap: this product could become one of the few sources of that exact number by running its own
  same-day repeat-capture protocol on LiDAR devices and computing TEM/ICC directly, using the statistics
  methodology already scoped to `capabilities/statistics/`.
- **No published data anywhere found on how much AE/AWB locking (native or Image Capture API) actually
  reduces session-to-session colour drift for a skin-tone/redness measurement use case.** The mechanism is
  vendor-documented and mechanistically sound, but its real-world payoff for *this specific* measurement
  target is an open empirical question, not a settled one — worth a small internal experiment before
  betting the skin-tracking feature's accuracy story on it.
- **No standard way exists, on any platform surveyed, to combine a known-object reference with a depth
  sensor's absolute scale as a cross-check** (i.e., use the credit card to sanity-check LiDAR's own scale,
  or vice versa) — every method in this table is treated as a standalone primitive in its own
  documentation; a product wanting genuinely robust scale recovery would need to build that
  cross-validation logic itself, and this dossier found no prior art (open-source or academic) doing it
  for a phone-based human-measurement use case specifically.
- **Self-report height error, combined with vision-detected height-in-pixels error, has no published
  combined-error study** for a phone self-measurement context — each half of that error chain is
  separately studied (self-report height bias is an epidemiology-literature topic; pixel-height detection
  accuracy is a computer-vision-literature topic) but this dossier found no paper multiplying the two
  together for this exact use case.
- **Android device fragmentation for both `LENS_INTRINSIC_CALIBRATION` availability and AE/AWB-lock
  capability-gating** means there is no single Android answer to "does scale-from-intrinsics work" or
  "does colour-lock work" — only a per-device-capability-flag answer discoverable at runtime. Building a
  reliable device-capability matrix for the actual Android devices this product's users own is unsolved
  and not attempted in this pass (would require either a live device lab or a large-scale crowd-sourced
  capability-probe telemetry pipeline, itself in tension with the product's no-egress privacy commitment).
- **EXIF-based scale recovery for browser-imported photos is architecturally unimplemented** in this
  repo today — `rasterFromFile()` in `src/media/image.ts` decodes straight to a canvas with no EXIF read
  step at all, so even the one browser-available metadata-based scale hint is currently thrown away by
  design (for good, unrelated privacy reasons) rather than by omission; adding it back narrowly (parse
  only `FocalLengthIn35mmFilm`, before any canvas touch, discard the rest) is unstarted work.

---

## 8. Sources

All URLs fetched directly in this session on 2026-08-28 unless marked "search-summary" (surfaced only via
a search-engine result summary, not independently re-fetched and read in full this session) or
"secondary/blog" (a non-primary aggregator, used only where no primary source was reachable).

**Apple — primary (fetched via `developer.apple.com/tutorials/data/documentation/.../*.json`, the live
documentation API, or the equivalent rendered page):**
1. ARFaceAnchor.BlendShapeLocation — https://developer.apple.com/documentation/arkit/arfaceanchor/blendshapelocation
2. ARFaceTrackingConfiguration — https://developer.apple.com/documentation/arkit/arfacetrackingconfiguration (fetched directly)
3. ARBodyTrackingConfiguration — https://developer.apple.com/documentation/arkit/arbodytrackingconfiguration
4. ARBodyAnchor forum note (front-camera exclusivity) — https://developer.apple.com/forums/thread/687484
5. ARBodyTrackingConfiguration iOS 26.x forum bug report — https://developer.apple.com/forums/thread/804899
6. VNDetectHumanBodyPose3DRequest — https://developer.apple.com/documentation/vision/vndetecthumanbodypose3drequest (fetched directly)
7. Identifying 3D human body poses in images — https://developer.apple.com/documentation/vision/identifying-3d-human-body-poses-in-images (fetched directly)
8. VNHumanBodyPose3DObservation.bodyHeight — https://developer.apple.com/documentation/vision/vnhumanbodypose3dobservation/bodyheight (fetched directly)
9. VNHumanBodyPose3DObservation.HeightEstimation — https://developer.apple.com/documentation/vision/vnhumanbodypose3dobservation/heightestimation (fetched directly)
10. VNGeneratePersonSegmentationRequest — https://developer.apple.com/documentation/vision/vngeneratepersonsegmentationrequest
11. VNGeneratePersonInstanceMaskRequest — https://developer.apple.com/documentation/vision/vngeneratepersoninstancemaskrequest
12. AVDepthData — https://developer.apple.com/documentation/avfoundation/avdepthdata (fetched directly)
13. ARCamera.intrinsics — https://developer.apple.com/documentation/arkit/arcamera/intrinsics (fetched directly)
14. AVCaptureDevice exposure article (topic list) — https://developer.apple.com/documentation/avfoundation/capture-device-exposure (fetched directly)
15. AVCaptureDevice white-balance article (topic list) — https://developer.apple.com/documentation/avfoundation/capture-device-white-balance (fetched directly)
16. AVCaptureDevice focus article (topic list) — https://developer.apple.com/documentation/avfoundation/capture-device-focus (fetched directly)
17. RoomPlan — https://developer.apple.com/documentation/roomplan (fetched directly)
18. Creating 3D objects from photographs (Object Capture) — https://developer.apple.com/documentation/realitykit/creating-3d-objects-from-photographs (fetched directly)
19. Apple iPhone 17 Pro tech specs (LiDAR Scanner, TrueDepth confirmation) — https://www.apple.com/iphone-17-pro/specs/ (fetched directly)

**Apple — search-summary only (not independently re-fetched in full):**
20. ARKit sceneDepth/smoothedSceneDepth mechanics — via Unity ARKit XR Plugin docs (docs.unity3d.com/Packages/com.unity.xr.arkit) and Apple WWDC20 session 10611 ("Explore ARKit 4"), https://developer.apple.com/videos/play/wwdc2020/10611/

**Google/Android — primary (fetched directly):**
21. Depth adds realism (ARCore Depth API overview, depth-from-motion + ToF fusion statement) — https://developers.google.com/ar/develop/depth
22. Use Depth in your Android app (developer guide, millimetre depth format code sample) — https://developers.google.com/ar/develop/java/depth/developer-guide
23. android.hardware.camera2.CameraCharacteristics (LENS_INTRINSIC_CALIBRATION, CONTROL_AE_LOCK, CONTROL_AWB_LOCK) — https://developer.android.com/reference/android/hardware/camera2/CameraCharacteristics
24. ML Kit Selfie Segmentation — https://developers.google.com/ml-kit/vision/selfie-segmentation
25. ML Kit Pose Detection (Android) — https://developers.google.com/ml-kit/vision/pose-detection/android
26. ARCore Depth Lab GitHub repo metadata (license, last push, star count) — https://github.com/googlesamples/arcore-depth-lab (verified via GitHub API)

**Google/Android — search-summary only:**
27. ARCore Raw Depth API — https://developers.google.com/ar/develop/java/depth/raw-depth
28. ARCore Depth API device-coverage claim ("88% of active devices, May 2026") — via developers.google.com/ar/devices (page itself not re-fetched this session)
29. CameraX Camera2Interop / LENS_INTRINSIC_CALIBRATION nullability discussion — https://groups.google.com/a/android.com/g/camerax-developers/c/HR6D7OR7jzU and https://github.com/rpng/android-camera-calibration/issues/3

**Web standards — primary (fetched and text-searched directly):**
30. MediaDevices.getUserMedia() — https://developer.mozilla.org/en-US/docs/Web/API/MediaDevices/getUserMedia
31. Media Capture and Streams spec (W3C) — https://www.w3.org/TR/mediacapture-streams/
32. Image Capture spec (W3C) — https://www.w3.org/TR/image-capture/
33. Depth Sensing API spec (Immersive Web / WebXR module, Editor's Draft) — https://immersive-web.github.io/depth-sensing/
34. MDN browser-compat-data, XRSystem.json — https://raw.githubusercontent.com/mdn/browser-compat-data/main/api/XRSystem.json
35. MDN browser-compat-data, XRDepthInformation.json — https://raw.githubusercontent.com/mdn/browser-compat-data/main/api/XRDepthInformation.json
36. MDN browser-compat-data, ImageCapture.json — https://raw.githubusercontent.com/mdn/browser-compat-data/main/api/ImageCapture.json

**Peer-reviewed literature (fetched via PubMed E-utilities, `eutils.ncbi.nlm.nih.gov`, directly):**
37. Nissen et al., "Towards Preventing Gaps in Health Care Systems through Smartphone Use: Analysis of ARKit for Accurate Measurement of Facial Distances in Different Angles," Sensors 2023, PMID 37177690
38. Andrews et al., "Validation of three-dimensional facial imaging captured with smartphone-based photogrammetry application in comparison to stereophotogrammetry system," Heliyon 2023, PMID 37180897
39. D'Ettorre et al., "A comparison between stereophotogrammetry and smartphone structured light technology for three-dimensional face scanning," Angle Orthod 2022, PMID 35015071
40. Hartmann et al., "Evaluating smartphone-based 3D imaging techniques for clinical application in oral and maxillofacial surgery: A comparative study with the Vectra M5," Oral Maxillofac Surg 2025, PMID 39792225
41. Tinsley et al., "Mobile phone applications for 3-dimensional scanning and digital anthropometry: a precision comparison with traditional scanners," Eur J Clin Nutr 2024, PMID 38454153
42. Kordi et al., "Reliability and validity of depth camera 3D scanning to determine thigh volume," J Sports Sci 2019, PMID 29851357
43. Koepke et al., "Comparison of 3D laser-based photonic scans and manual anthropometric measurements of body size and shape in a validation study of 123 young Swiss men," PeerJ 2017, PMID 28289559
44. Gupta, Sodhi & Pandey, "Normal values for inner intercanthal, interpupillary, and outer intercanthal distances in the Indian population," Int J Clin Pract 2003, PMID 12587938
45. MacLachlan & Howland, "Normal values and standard deviations for pupil diameter and interpupillary distance in subjects aged 1 month to 19 years," Ophthalmic Physiol Opt 2002, PMID 12090630

**arXiv preprints (fetched via arXiv public API, `export.arxiv.org/api/query`, directly):**
46. "Humans as Checkerboards: Calibrating Camera Motion Scale for World-Coordinate Human Mesh Recovery," arXiv:2407.00574
47. "MetricHMSR: Metric Human Mesh and Scene Recovery from Monocular Images," arXiv:2506.09919

**Physical/industry standard (fetched directly, standard itself paywalled, figures cross-checked against
widely-used payment-card-industry values):**
48. ISO/IEC 7810 (card sizes, ID-1 = 85.60mm × 53.98mm) — https://en.wikipedia.org/wiki/ISO/IEC_7810

**This repository (read directly, not a web source):**
49. `src/media/image.ts` (EXIF-stripping canvas re-encode design, lines 1–9)
50. `src/analysis/body.ts` (one-off calibration design and rationale, `calibrationFrom()`)
51. `src/analysis/scan.ts` (uncalibrated-state warning path)
52. `src/analysis/quality.ts` (shape-based, non-scale-aware alignment scoring)
53. `src/screens/Capture.tsx` (actual `getUserMedia` constraints in use, ghost-overlay ghosting mechanism)

**Secondary/blog-tier (used only for the current-iPhone-generation LiDAR device list, cross-checked
against Apple's own spec page for the current top-of-line model only — source #19 above):**
54. https://caseadri.com/roomkit/guides/which-iphones-have-lidar/
55. https://www.simplywise.com/blog/which-iphones-have-lidar/
