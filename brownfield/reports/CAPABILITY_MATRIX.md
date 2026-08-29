# Capability Matrix

Generated 2026-08-28 from the full `brownfield/` corpus (13 capability dossiers, 2 competitor
sweeps, 2 licence/patent audits, 1 dataset survey, 11 expansion axes + 6 personas + 8 gap-fill
dossiers, synthesised in `expansion/MISSING_CATEGORIES_AND_SATURATION.md`). Companion file:
[`SOURCE_CATALOG.json`](./SOURCE_CATALOG.json) (machine-readable, same rows, stable `id`s).

**How to read this file.** One row = one candidate technology/method against one capability.
Verdicts follow Thoughtworks radar semantics (**ADOPT** / **TRIAL** / **ASSESS** / **HOLD** /
**REJECT**), applied to *"can and should we ship this in the product"*, not *"is it good
technology"* — several REJECTs are excellent tech disqualified by licence or architecture only.
**Licence verdict** (GREEN/YELLOW/RED) is a second, independent axis: GREEN = safe to ship
as-is; YELLOW = shippable with a specific condition (custom licence read, gated download,
narrow-only usage) that must be re-verified before release; RED = blocks shipping outright
without a paid/negotiated licence. `n/a` where there is no separate weights artefact (an OS API,
a standard, a maths method, a JS/WASM numerics library).

**The one fact that overrides every row in this document:** nobody — not one row in this table,
not the clinical reference instrument it would be benchmarked against (Canfield VISIA) — publishes
test-retest / session-to-session repeatability for an image-based human measurement method. Where
a row says "REPEATABILITY: none published", that is not a gap in this survey; it is the
saturated, corpus-wide finding of `expansion/MISSING_CATEGORIES_AND_SATURATION.md` §2.3. The
product's first deliverable is to measure this itself.

---

## Contents

1. [Capture, calibration & metric scale](#1-capture-calibration--metric-scale)
2. [Body — parametric models, mesh recovery, measurement](#2-body--parametric-models-mesh-recovery-measurement)
3. [Face](#3-face)
4. [Skin](#4-skin)
5. [Hair & hands](#5-hair--hands)
6. [Feet & posture](#6-feet--posture)
7. [Segmentation & correspondence](#7-segmentation--correspondence)
8. [Depth & 3D geometry](#8-depth--3d-geometry)
9. [Registration / longitudinal correspondence](#9-registration--longitudinal-correspondence)
10. [Statistics & uncertainty](#10-statistics--uncertainty)
11. [Measurement compiler / goal parsing](#11-measurement-compiler--goal-parsing)
12. [Client-side runtimes & numerics ecosystem (cross-cutting)](#12-client-side-runtimes--numerics-ecosystem-cross-cutting)
13. [Sensor space — non-vision & optical accessories](#13-sensor-space--non-vision--optical-accessories)
14. [Datasets & benchmarks](#14-datasets--benchmarks)
15. [Competitors & vendors (architecture/evidence reference)](#15-competitors--vendors-architectureevidence-reference)
16. [Standards, patents & legal instruments](#16-standards-patents--legal-instruments)
17. [Composed recommendations, per capability](#17-composed-recommendations-per-capability)
18. [Corpus contradictions and thin spots (read before trusting any single row)](#18-corpus-contradictions-and-thin-spots)

---

## 1. Capture, calibration & metric scale

Dossier: [`capabilities/capture/CAPTURE.md`](../capabilities/capture/CAPTURE.md) ·
gap-fill: [`expansion/gapfill/ISP_RADIOMETRIC_PROVENANCE.md`](../expansion/gapfill/ISP_RADIOMETRIC_PROVENANCE.md)

| Candidate | Kind | Input | Output | Platforms | Code licence | Weights licence | Licence verdict | Maintained | Accuracy claim [tag] | Repeatability | Capture friction | Verdict |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| ARKit `ARFaceTrackingConfiguration`/`ARFaceAnchor` (TrueDepth) | os-api | TrueDepth stream | 52 blendshapes + mesh + head pose | ios | Apple ToS | n/a | GREEN | yes, iOS 11+ | RMS 0.86±0.31mm vs 3dMDface, 97% landmarks <2mm [independent, PMID 37180897] | Within-session ICC 0.96 intra / 0.84 inter (PMID 37180897); no cross-day number; distance error 0.88–9.07% incl. **temperature** effect [independent, PMID 37177690] | single frontal frame, sub-second | **ADOPT** (native only) |
| ARKit `ARBodyTrackingConfiguration` | os-api | rear camera + world tracking | 3D skeleton, auto scale-estimated | ios | Apple ToS | n/a | GREEN | yes | n/a — skeleton, not circumference | none published; iOS 26.x forum reports of anchor-acquisition failure [anecdotal] | zero extra | **TRIAL** |
| Vision `VNDetectHumanBodyPose3DRequest` | os-api | 1 image ± depth | 17 3D joints, metres, root-relative | ios/macos 17+ | Apple ToS | n/a | GREEN | yes | Metric scale is a **fixed 1.8m fallback** unless `heightEstimation == .measured` (LiDAR-fed session only) [vendor, doc JSON] | none published | single image | **TRIAL** |
| Vision `VNGeneratePersonSegmentationRequest`/`InstanceMaskRequest` | os-api | 1 image | person matte / up to 4 instance masks | ios/macos | Apple ToS | n/a | GREEN | yes | n/a (segmentation primitive) | none published (belongs to `segmentation/`) | none extra | **ADOPT** |
| Vision `VNDetectFaceLandmarks2D/3D`, `VNDetectContoursRequest` | os-api | 1 image | 2D/3D landmarks, contours | ios/macos | Apple ToS | n/a | GREEN | yes | not independently re-verified this pass | — | none extra | **ADOPT** |
| ARKit LiDAR `sceneDepth`/`smoothedSceneDepth` | os-api | LiDAR + camera | metric depth + confidence, 60Hz | ios Pro/Pro Max, iPad Pro only | Apple ToS | n/a | GREEN | yes | n/a | **none published for iPhone rear-LiDAR body/face measurement specifically** — the most-hyped "obviously correct" answer has no evidence base | zero extra, hardware-gated (~35% of iPhone lineup) | **ADOPT** (device-gated) |
| `AVDepthData` (portrait/disparity, dual-camera stereo) | os-api | dual/tele stereo or LiDAR | disparity/depth map + calibration | ios (dual-camera+) | Apple ToS | n/a | GREEN | yes | requires explicit rectification via `AVCameraCalibrationData` before any 3D math — raw map is non-rectilinear | none published | zero extra | **TRIAL** |
| `ARCamera.intrinsics` / `kCMSampleBufferAttachmentKey_CameraIntrinsicMatrix` | os-api | any capture session | 3×3 pinhole intrinsic matrix (px) | ios | Apple ToS | n/a | GREEN | yes | reliable, first-class property on any ARKit-capable device | n/a | none extra | **ADOPT** (native only) |
| `AVCaptureDevice` AE/AWB/AF lock, custom ISO/duration/gains/lensPosition | os-api | any capture session | held exposure/WB/focus state | ios | Apple ToS | n/a | GREEN | yes | mechanistically sound; payoff for skin-colour drift **not independently measured for this use case** | none published | none extra | **ADOPT** |
| RoomPlan | os-api | LiDAR + camera | parametric room mesh | ios (LiDAR) | Apple ToS | n/a | GREEN | yes | — | — | — | **REJECT** (wrong target) |
| RealityKit `PhotogrammetrySession` (Object Capture) | os-api | 20–200+ stills of a rigid object | textured 3D mesh (USDZ) | ios (LiDAR capture)/macos (process) | Apple ToS | n/a | GREEN | yes | needs a static rigid subject; skin/clothing are poor photogrammetry surfaces even frozen | — | many photos, minutes | **REJECT** for live human capture; ASSESS for a one-off static scale reference |
| ARCore Depth API | os-api | rear camera, encouraged motion | metric depth (mm), full frame | android | Apache-2.0 (SDK) | n/a | GREEN | yes | "most accurate 0.5–5m", degrades on low-texture surfaces | none published | needs device motion — tension with "hold still" | **TRIAL** |
| ARCore Raw Depth API | os-api | rear camera + motion | sparser, more accurate metric depth | android | Apache-2.0 | n/a | GREEN | yes | UNVERIFIED at primary-source level this pass | none published | as above | **ASSESS** |
| ARCore Augmented Faces | os-api | front camera, monocular | 468-pt canonical face mesh | android | Apache-2.0 | n/a | GREEN | yes | UNVERIFIED (existence-only confirmed) | none published | none extra | **TRIAL** |
| Camera2 `LENS_INTRINSIC_CALIBRATION` (via `Camera2Interop`) | os-api | any session | fx,fy,cx,cy,skew | android | Apache-2.0 (AndroidX) | n/a | GREEN | yes | **documented nullable on many devices**, changes with focus/orientation/age | n/a | none extra | **ASSESS** (frequently null) |
| Camera2 `CONTROL_AE_LOCK`/`CONTROL_AWB_LOCK` | os-api | any session | held AE/AWB state | android | Apache-2.0 | n/a | GREEN | yes | conditional guarantee only (`MANUAL_SENSOR`/`BURST_CAPTURE`/`MANUAL_POST_PROCESSING` flags) | none published | none extra | **ADOPT** (capability-gated) |
| ML Kit Pose Detection | commercial-api | 1 image/frame | 33 landmarks + likelihood | android/ios | proprietary, free, on-device | n/a | GREEN | yes (Beta) | min 256×256px input | none published | none extra | **TRIAL** |
| ML Kit Selfie Segmentation | commercial-api | 1 image/frame | confidence mask | android/ios | proprietary, free, on-device | n/a | GREEN | yes (Beta) | — | none published | none extra | **TRIAL** |
| ARCore Depth Lab (Google sample) | oss-repo | ARCore Depth API | reference implementations | android | Apache-2.0 | n/a | GREEN | yes (push 2026-05) | sample code, not a model | n/a | — | **ASSESS** |
| `getUserMedia` + Media Capture and Streams | os-api | any camera | RGB `MediaStream`, no intrinsics/depth | browser | W3C spec | n/a | GREEN | yes, Baseline | spec has **no** `focalLength`/`intrinsic` field anywhere — a hole in the standard, not an implementation gap | n/a | zero | **ADOPT** (only real browser option) |
| Image Capture API (`focusDistance`,`exposureCompensation`,`colorTemperature`,`iso`,`torch`) | os-api | active `MediaStreamTrack` | applies manual capture settings | browser: Chromium full; Safari partial ≥18.4 | W3C spec | n/a | GREEN | yes | `focalLength` confirmed absent from spec | none published | zero extra | **TRIAL** (Chromium) / **HOLD** (Safari, unverified parity) |
| WebXR Device API + Depth Sensing module | os-api | `immersive-ar` XRSession | metric depth buffer, in-session only | Chrome-for-Android only; 0% Safari/Firefox/Android WebView | W3C Editor's Draft | n/a | GREEN | experimental | — | — | requires exclusive full-screen AR session | **REJECT** for this product's capture flow |
| Known-object reference scale (ISO/IEC 7810 ID-1 card / A4 / coin) | inference/method | 1 frame, object + subject | px→cm scale factor | all platforms | n/a (physical constant) | n/a | GREEN | n/a | error model = card-px-precision / card-size, same on every platform | **only scale method that is stable, not drifting, session over session** — if re-derived every capture, not cached | one physical prop, must stay coplanar | **ADOPT** |
| Interpupillary-distance-as-ruler | inference/method | 1 frame, face visible | px→cm via assumed IPD | all | n/a | n/a | GREEN | n/a | IPD varies 46–75mm by age/sex/ethnicity [independent, PMID 12587938, PMID 12090630] — a fixed constant injects silent systemic bias | n/a | zero | **ASSESS** (labelled fallback only, never silent ground truth) |
| User-entered height, cached once | inference/method | one-time text entry | px→cm via detected height-px | all | n/a | n/a | GREEN | n/a | combined self-report + vision-detection error **never jointly studied** | **drifts**: this repo's current mechanism (`calibrationFrom()`), no correction for capture-distance change across sessions | zero after setup | **ADOPT** (fallback), flagged as this repo's #1 capture-layer risk |
| EXIF focal length + sensor size | inference/method | original file, pre-recompression | px→cm via similar triangles | ios/android native; browser only pre-canvas | n/a | n/a | GREEN | n/a | — | — | zero (native); currently **destroyed by design** in this repo's canvas re-encode (`src/media/image.ts`) | **ADOPT** (native) / **HOLD** (browser, unimplemented) |
| ARKit world-tracking (VIO) scale | inference/method | ARSession, IMU+camera | metric camera trajectory | ios | n/a | n/a | GREEN | n/a | initialise-then-drift; not independently characterised for short human-scale captures | plausibly small over seconds, not zero | zero extra | **TRIAL** |
| TrueDepth/LiDAR absolute depth as scale ground truth | inference/method | TrueDepth/LiDAR | metric px→cm, no external reference | ios (device-gated) | n/a | n/a | GREEN | n/a | best scale-recovery method surveyed if it works | none published (see LiDAR row above) | zero extra, hardware-gated | **ADOPT** (device-gated) |

**Capture-layer verdict (from `CAPTURE.md` §5):** on non-LiDAR iOS / most Android / the browser —
i.e. most real users — the dominant error term is **capture-to-capture scale variance from a
one-off cached calibration**, not sensor noise. A 5% distance drift between sessions looks
exactly like a 5% real body change. Fix: require the known-object reference in every capture and
re-derive `pixelsPerCm` fresh each time, not once.

---

## 2. Body — parametric models, mesh recovery, measurement

Dossier: [`capabilities/body/BODY.md`](../capabilities/body/BODY.md)

### 2a. Parametric body models (the licensing gate)

| Candidate | Kind | Input | Output | Platforms | Code licence | Weights licence | Licence verdict | Maintained | Accuracy claim [tag] | Repeatability | Friction | Verdict |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| **Anny** (NAVER) | oss-model | phenotype params | posed metric mesh, differentiable | browser*/server | Apache-2.0 | **CC0-1.0** (MakeHuman/MPFB2) | GREEN | v0.6, 2026-08-06, 2 open issues | 3DBodyTex adults: 2.5mm vs SMPL-X 1.9mm [paper]; children n=3 2.0 vs 3.2mm | none published | n/a (shape space only) | **ADOPT** |
| **MHR** (Meta) | oss-model | 45 identity+204 pose+72 expr params | posed mesh, 7 LODs, NN correctives | server, TorchScript | Apache-2.0 | **Apache-2.0** | GREEN | push 2026-08-23 | anthropometric accuracy UNVERIFIED (abstract had no numbers) | none published | n/a | **ADOPT** |
| **SOMA/SOMA-X** (NVIDIA) | oss-repo+model | any of MHR/Anny/SMPL/SOMA-shape | canonical topology + rig, interop layer | server-gpu (Warp) | Apache-2.0 | Apache-2.0 | GREEN | push 2026-08-27 | n/a (converter) | — | — | **TRIAL** |
| SMPL / SMPL-X / SMPL+H | oss-model | β,θ(+ψ) | posed mesh | any | non-commercial research (MPG) | same; commercial only via Meshcapade/Epic, no published price | **RED** | maintained | industry standard benchmark shape | none published | — | **REJECT** (shipping) |
| STAR / SUPR / SKEL / BSM | oss-model | β,θ | posed mesh(+skeleton) | any | non-commercial (MPG) | same | **RED** | maintained | — | none published | — | **REJECT** |
| GHUM/GHUML (Google) | oss-model | shape+pose codes | mesh (10,168/3,194 verts) | any | form-gated, terms unread | UNVERIFIED | **YELLOW** | last research release 2020 | model card explicitly excludes "applications requiring metric accurate depth" [vendor] — direct conflict with this product's goal | none published | — | **HOLD** |
| GHUM as shipped inside MediaPipe (BlazePose-GHUM) | oss-model | image | 3D pose landmarks | browser/ios/android | Apache-2.0 | **Apache-2.0** per MediaPipe model card | GREEN | active | same metric-accuracy exclusion applies | none published | none extra | **TRIAL** (qualitative pose only, never as a ruler) |
| GarmentMeasurements (Botsch) | oss-model | PCA identity | CAESAR-trained PCA body | server | GPL-3.0 | derived from paid CAESAR | **RED** | push 2025-10-08 | — | — | — | **HOLD** |

\* Anny "browser" is `[inference]` — no existing JS/WebGPU port found; a port is a well-understood engineering task (LBS + blendshapes), not adopted off the shelf.

### 2b. Monocular / sparse-view mesh recovery (estimators)

| Candidate | Kind | Input | Output | Platforms | Code licence | Weights licence | Licence verdict | Maintained | Accuracy claim [tag] | Repeatability | Friction | Verdict |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| **SAM 3D Body (3DB)** (Meta) | oss-model | 1 image, promptable | MHR mesh: body+hands+feet | server-gpu | SAM License (commercial OK, AUP + trade controls, no MAU threshold) | same | **YELLOW** (custom, unilateral-modification clause) | push 2026-02-19, 3.5k★ | independent critique (arXiv:2601.06035) documents **regression-to-the-mean** on geriatric atrophy/scoliosis/pregnancy — signal-dependent shrinkage that under-reports real change | none published | 1 image, best-in-class | **TRIAL** as pose/coarse-shape initialiser only, never as the measurement |
| **GEM/GEM-X** (NVIDIA) | oss-model | monocular video + SLAM camera | SOMA 77-joint pose + 64-d identity shape + scale | server-gpu | Apache-2.0 | **NVIDIA Open Model License** (commercial OK, different terms than the code badge implies) | **YELLOW** | push 2026-04-27 | one of only two commercial estimators emitting metric identity shape; "produces point estimates without confidence scores" [vendor] | none published | video + SLAM-quality trajectory — high friction | **TRIAL**, second priority to SAM 3D Body |
| **Anny-Fit** (NAVER) | oss-model | 1 image + metric depth | Anny mesh, all-age, camera-space metric | server-gpu | NAVER Non-Commercial | same | **RED** | push 2026-06-08 | 2D reproj +13–16, 3D error −9 to −29, shape est. +25 to +82 vs baselines [paper abstract] | none published | 1 image | **REJECT** (shipping); **blueprint only** — reimplement the metric-depth-camera-space-fit idea against Anny |
| **NLF** | oss-model | 1 image | continuous point localisation → SMPL fit | server-gpu | MIT | **non-commercial research** | **RED** | push 2025-05-22 | eval on 3DPW/EMDB/EHF/SSP-3D/AGORA | none published | 1 image | **ASSESS** as an idea (continuous body-point field) to reimplement, not to adopt |
| HMR2.0/4DHumans | oss-model | image/video | SMPL pose+β | server-gpu | MIT | requires SMPL (non-commercial) | **RED** | push 2026-02-07 | — | — | — | **REJECT** (licence) |
| TokenHMR | oss-model | 1 image | SMPL pose+β | server-gpu | non-commercial (MPI+Meshcapade) | same | **RED** | push 2025-10-03 | — | — | — | **REJECT** |
| Multi-HMR (NAVER) | oss-model | 1 image | SMPL-X multi-person | server-gpu | NAVER non-commercial | same | **RED** | push 2026-03-03 | — | — | — | **REJECT** |
| SMPLer-X / GVHMR / WHAM / TRAM / OSX / PyMAF-X | oss-model | image/video | SMPL(-X) pose/motion | server-gpu | mixed (S-Lab/ZJU/MIT) | all require SMPL(-X), non-commercial | **RED** | mixed, WHAM stale (82 open issues) | — | — | — | **REJECT** (licence propagation) |

### 2c. Measurement-specific methods, datasets, standards

| Candidate | Kind | Input | Output | Platforms | Code licence | Weights/data licence | Licence verdict | Maintained | Accuracy claim [tag] | Repeatability | Friction | Verdict |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| **BMnet + BodyM** (Amazon) | paper-only+dataset | 1–2 silhouettes + height/weight | 14 circumferences, direct regression, mm | n/a, no weights released | — | dataset **CC BY-NC 4.0** | **RED** (dataset for training) | dataset static since 2022 | **Waist MAE 31.9mm single-view → 15.4mm multi-view+H+W**, vs mesh-then-measure SPIN 77.4mm/STRAPS 108mm [paper] — 2–5× accuracy gap from output representation alone; adversarial high-BMI bodies 34.8→92.2mm | none published (single capture/subject) | 1–2 photos + entered height/weight | **ASSESS** (method) / **REJECT** (dataset) |
| SHAPY + HBW | oss-repo+dataset | 1 image | SMPL-X β + measurements | server-gpu | MPI non-commercial | same | **RED** | push 2024-02-17, 41 open issues, 2.5yr stale | Waist MAE **69mm** (2022 SOTA) vs pose-focused HMR 78–309mm | none published — "the single best-known body-measurement paper contains no test-retest of any kind" | 1 image | **REJECT** (shipping) / **ASSESS** (accuracy benchmark protocol) |
| SMPL-Anthropometry (Bojanić) | oss-repo | SMPL/SMPL-X mesh | landmark-based circumferences | server | MIT | needs SMPL | **RED** (via dependency) | push 2025-04-11 | — | — | — | **ASSESS** (algorithm reference) |
| ANSUR II | dataset | — | 93 measures × 6,082 subjects | — | US Gov, public release | n/a | GREEN | static (2017) | population-prior only; US Army, not civilian-representative | n/a | n/a | **ADOPT** (plausibility priors) |
| CAESAR | dataset | — | 3D scans + measures | — | commercial, SAE/Humanetics, paid (5-figure USD typical) | n/a | **YELLOW** (cost) | static | underpins GarmentMeasurements, most shape-model literature | n/a | n/a | **HOLD** |
| 3DBodyTex v2 | dataset | — | textured 3D body scans | — | research licence, Univ. Luxembourg | n/a | **RED** | static | benchmark for Anny/SMPL-X | n/a | n/a | **HOLD** |
| ISO 20685-1 / ISO 8559 | standard | — | tolerance definitions | — | ISO paywall, not obtained | n/a | **YELLOW** (buy it) | 20685-1:2018 / EN 2019 | max permissible mean diff ≤4mm linear / ≤9mm circumference (via 3rd-party citation, PMC9961732) [independent-secondary] | n/a | n/a | **ADOPT** (buy it) |
| Fit3D ProScanner/mobile | commercial-sdk | turntable or phone | circumferences, body comp | kiosk+android | commercial | — | **YELLOW** | active | vendor claims "<0.4%" [vendor] vs independent phone-app TEM 0.9–1.5% relative — 2–4× gap, do not trust vendor numbers | Tinsley 2024: phone rotation-app TEM 0.5cm, ICC 0.986 | ~40s, tight clothing | **HOLD** (evidence source) |
| Styku S100 | commercial-sdk | turntable + sensor | circumferences, volumes | kiosk | commercial | — | **YELLOW** | active | cites real independent literature (rare) | Bennett 2022: WC/HC test-retest RMSE all <0.60cm, n=188 [independent] | turntable, kiosk | **HOLD** (evidence source) |
| Size Stream MeThreeSixty | commercial-api | phone, user rotates | circumferences, body comp | ios/android, **on-device claim** | commercial | — | **YELLOW** | active | Graybeal 2023: ICC≥0.93, RMS-%CV 0.5–2.5%, WC/HC precision 0.5–1.9cm, n=115 [independent] — but systematic WC under-/HC over-estimation | as above | phone, multi-angle | **ASSESS** (closest architectural analogue: on-device claim) |
| Bodygram | commercial-api | 2 photos | 35 measurements | cloud SDK | commercial | — | **RED** (egress) | active | no accuracy figures published anywhere | none published | 2 photos, <60s | **REJECT** (cloud egress) |
| 3DLOOK Mobile Tailor | commercial-api | 2 photos | 80+ measurements | cloud | commercial | — | **RED** (egress) | active | "higher/more consistent than tailors" [vendor], no 3rd-party validation | none published | 2 photos, <60s, tight clothing | **REJECT** (cloud egress) |
| Naked Labs | commercial-sdk | home mirror + turntable | circumferences, body comp | hardware | commercial | — | **YELLOW** | **service discontinued 2023-10-31** | — | — | hardware install | **REJECT** (defunct) |
| PolyCam (photogrammetry) vs Fit3D, longitudinal pregnancy cohort | paper-only (validation) | phone photogrammetry walk-around | 3D scan → landmarks | ios/android app | proprietary | — | **YELLOW** | — | 144 pregnant subjects, longitudinal: biases <16mm vs Fit3D, ICC>0.8, r>0.9; mannequin <3.5mm — **error localises to the human, not the pipeline** [paper, arXiv:2608.12827] | closest published analogue to this product's actual use case | walk-around capture, friction UNVERIFIED (full text not retrieved) | **ASSESS** — chase full text |
| Gryphon consecutive-scan trimmed mean (Parker et al. 2022) | paper-only (protocol) | 5 consecutive scans, same session | trimmed-mean measurement | any 3D scanner | n/a (method) | n/a | GREEN | canonical | commercial scanner alone: 1/121 ISO 20685 tolerances met; **with Gryphon: 118/121** [paper, PMID 34006206] | this **is** the repeatability fix, not a candidate needing its own repeatability number | 5 scans instead of 1, seconds | **ADOPT** — single highest-leverage, lowest-cost finding in the body dossier |

**Body longitudinal verdict (`BODY.md` §5):** on a **single** capture, every automated system in the
published literature — phone apps, turntables, a 20-sensor structured-light booth — has an
SDC₉₅ that **exceeds** a 1cm/month waist-change signal. This is not a phone-vs-hardware problem
(the best phone app, 0.5cm TEM, beats the turntable scanner, 0.8cm). The fix is `n≥3` (prefer 5,
Gryphon-trimmed) captures per session plus fitting a trend across ≥8 sessions, not a better
model. Dominant error terms ranked: (1) measurement-site localisation — a `registration/` problem,
not a `body/` problem, and the single largest lever; (2) posture/soft-tissue state; (3) scale/focal
length (needs a per-session anchor, not a one-off calibration); (4) model shrinkage toward the
population mean (deterministic, multiplicative, **not** fixable by repeat capture); (5)
segmentation/lighting; (6) cross-device/cross-version drift (Ashby 2023: same chest, two scanners,
+2.30 vs −5.60cm, 12cm-wide limits of agreement — pin the pipeline version to the series).

---

## 3. Face

Dossier: [`capabilities/face/FACE.md`](../capabilities/face/FACE.md)

| Candidate | Kind | Input | Output | Platforms | Code licence | Weights licence | Licence verdict | Maintained | Accuracy claim [tag] | Repeatability | Friction | Verdict |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| **MediaPipe Face Landmarker (Face Mesh)** | os-api/oss-model | 1 RGB frame | 478 3D landmarks (incl. iris), 52 blendshapes, transform matrix | browser(WASM), android, ios, python | Apache-2.0 | Apache-2.0 | GREEN | 36.8k★, active | — | none published | 1 frame | **ADOPT** |
| Apple Vision `VNDetectFaceLandmarksRequest` | os-api | 1 RGB frame | 65/76-pt 2D constellation | ios/ipados/macos | Apple EULA | n/a | GREEN | OS-bundled | — | — | 1 frame | **ADOPT** (iOS fallback/cross-check) |
| ARKit `ARFaceAnchor` | os-api | TrueDepth stream | 1220-vertex 3D mesh, 52 blendshapes, live | ios TrueDepth-only | Apple EULA | n/a | GREEN | OS-bundled | see capture-table row §1 | see §1 | 1 frame, device-gated | **TRIAL** (device-gated) |
| dlib 68-pt shape predictor | oss-model | 1 RGB frame + box | 68 2D landmarks | anywhere; WASM 3rd-party | Boost SLv1 (genuinely permissive) | Boost SLv1 | GREEN | stagnant but stable, legacy | — | — | 1 frame | **ASSESS** (fallback, inferior to MediaPipe) |
| MICA | oss-model | 1 image | FLAME identity shape, **metric cm** | server-gpu | non-commercial research | same, commercial by request | **RED** | 647★, sporadic | — | — | 1 image | **ASSESS** |
| DECA | oss-model | 1 near-frontal image | FLAME shape+expr+pose+detail | server-gpu | non-commercial research | same | **RED** | 2.5k★, infrequent | — | — | 1 image | **ASSESS** |
| EMOCA | oss-model | 1 image, expression-robust | FLAME shape+expr+detail | server-gpu | non-commercial | same | **RED** | **deprecated by authors** | — | — | 1 image | **HOLD** |
| SMIRK | oss-model | 1 image/video | FLAME shape+expr via analysis-by-synthesis | server-gpu | MIT | depends on FLAME weights (see trap) | **YELLOW** | 390★, active 2024–25 | — | — | 1 image | **TRIAL** |
| FaceVerse v4 | oss-model | RGB(-D) | full-head param model incl. eyeballs/teeth | server-gpu | BSD-2 + MIT + bundled 3rd-party | mixed | **YELLOW** | 530★, updated Dec 2024 | — | — | — | **ASSESS** |
| HRN | oss-model | 1 image, opt. multi-view | high-freq detailed geometry, de-retouched | server-gpu | UNVERIFIED | UNVERIFIED | **YELLOW** | unclear | — | — | — | **ASSESS** |
| NPHM/MonoNPHM | oss-model/paper | multi-scan (NPHM) / monocular video (MonoNPHM) | neural-field parametric head | server-gpu | UNVERIFIED | UNVERIFIED | **YELLOW** | 285★, low commits | — | — | — | **HOLD** (research-only maturity) |
| GaussianAvatars | oss-model | multi-view tracked-FLAME video | photoreal rigged 3D-Gaussian head | server-gpu | **CC-BY-NC-SA-4.0** | same | **RED** | CVPR 2024 | wrong optimisation target (photorealism, not metric geometry) | — | heavy multi-view capture | **HOLD** |
| BFM (Basel Face Model) | dataset/oss-model | — | PCA identity/texture basis | n/a | non-commercial, paid commercial via Unitectra | same | **RED**/**YELLOW** (paid) | maintained | — | — | — | **ASSESS** (dependency only) |
| **FLAME 2023 "Open"** | oss-model | fitted params | canonical head topology + UV | any | varies | **CC-BY-4.0** | GREEN | released 2025-11 | — | — | — | **TRIAL** — the one commercial-friendly MPI model |
| Pre-2023 FLAME (2017/2019/2020) | oss-model | fitted params | linear identity+expr+pose head model | any | non-commercial research | same | **RED** | maintained | — | — | — | **REJECT** |
| VisionMetric-class prior art (flagship-example precedent) | commercial-hw/paper | studio capture | facial measurements | clinic | proprietary | — | **YELLOW** | active | cited as existing precedent for the "track this face metric" example | — | high | **HOLD** (reference only) |
| Canfield VISIA/VISIA-CR (reference instrument) | commercial-hw | studio, 7 lighting modes | RBX decomposition, wrinkle/spot/pore counts, normative percentiles | clinic-only | proprietary | — | **YELLOW** | active, clinical gold standard | used as reference in 4/5 retrieved 2026 papers | **VISIA's own test-retest reliability is not published anywhere** — the single most saturated empty result in the corpus (`expansion/MISSING_CATEGORIES_AND_SATURATION.md` §5.7 / §2.3) | studio, clinic visit | **REJECT** (product use) / **ADOPT** (accuracy-and-protocol reference) |

**Face saturation note:** VECTRA M3's largest errors (~4–6%) fall on palpebral-fissure variables —
exactly the eye-bag region the product's own example targets — and the reference instrument's
ceiling is uncharacterised because it, too, publishes no repeatability.

---

## 4. Skin

Dossier: [`capabilities/skin/SKIN.md`](../capabilities/skin/SKIN.md) ·
gap-fill: [`expansion/gapfill/ISP_RADIOMETRIC_PROVENANCE.md`](../expansion/gapfill/ISP_RADIOMETRIC_PROVENANCE.md),
[`expansion/gapfill/BIOLOGICAL_VARIATION_PARAMETERS.md`](../expansion/gapfill/BIOLOGICAL_VARIATION_PARAMETERS.md)

| Candidate | Kind | Input | Output | Platforms | Code licence | Weights licence | Licence verdict | Maintained | Accuracy claim [tag] | Repeatability | Friction | Verdict |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Perfect Corp YouCam / Skin Analysis API | commercial-api | 1 selfie | 15+ scored concerns 0–100 | cloud+SDK | proprietary | — | **RED** (egress) | active (CES 2026) | — | none published | 1 photo | **ASSESS** |
| Haut.AI | commercial-api | 1 selfie | 150+ biomarkers, 94 algorithms | cloud | proprietary | — | **RED** (egress) | active | — | — | 1 photo | **ASSESS** |
| Revieve | commercial-sdk | 1 selfie | skin scores + product match | cloud only | proprietary | — | **RED** (egress) | active | — | — | 1 photo | **HOLD** |
| Orbo.ai | commercial-sdk | 1 selfie, 209 pts | 16+ params | edge/cloud SDK | proprietary | — | **YELLOW** | active | claims "limited connectivity" mode, core compute still vendor | — | 1 photo | **ASSESS** |
| ModiFace / L'Oréal SkinConsultAI | commercial-api | 1 selfie | 7 aging signs | cloud (L'Oréal ecosystem) | proprietary | — | **RED** (egress, not independently licensable) | active | — | — | 1 photo | **HOLD** |
| Skinive.Cloud | commercial-api | 1+ photos | 50+ condition classes, CE Class-marked | cloud | proprietary | — | **RED** | active | medical positioning, €400+/mo floor | — | — | **HOLD** |
| SkinVision | commercial-api/medical | 1 photo/mole | melanoma risk (CE Class IIa) | cloud | proprietary | — | **RED** | active | independent studies show poor accuracy [independent] | — | 1 photo + coin | **REJECT** (wrong problem: diagnosis, not tracking) |
| **Miiskin** | commercial-app | photos + coin-for-scale | mole size over time, side-by-side | on-device capture, cloud store/compare | proprietary | — | **YELLOW** | active | — | none published | multi-angle + close-up | **ASSESS** (closest existing product to "track this exact patch") |
| TroveSkin | commercial-app | multi-angle selfies | acne trigger correlation | cloud | proprietary, no public SDK | — | **RED** | active | — | — | multi-angle | **HOLD** (no integrable SDK) |
| Meitu/MTLab skin SDK | commercial-sdk | 1 selfie | wrinkles, pores, pigmentation, moisture | cloud/edge, China-centric | proprietary | — | **RED** (distribution/compliance) | active | — | — | 1 photo | **HOLD** |
| Canfield VISIA/VISIA-CR | commercial-hw | studio, 7 lighting modes | see §3 | clinic-only | proprietary | — | **YELLOW** | active | — | none published (see §3) | studio | **REJECT** (product) / **ADOPT** (reference) |
| Antera 3D (Miravex) | commercial-hw | tripod, multi-LED | 3D topography, wrinkle depth, melanin/hemoglobin maps | clinic/lab | proprietary | — | **YELLOW** | active | — | — | tripod capture | **REJECT** (product) / reference only |
| ACNE04 + AcneGrader/KIEGLFN/DED | dataset/paper | half-face photo | lesion boxes + 4-class Hayashi grade | n/a | dataset: research use; code repos unlicensed, stale | — | **YELLOW**/**RED** | mixed | — | — | 1 photo | **ASSESS** (dataset) / **REJECT** (found code) |
| face-parsing.PyTorch (BiSeNet, CelebAMask-HQ) | oss-model | 1 face photo | 19-class face/skin segmentation | browser(ONNX)/server | MIT (code) | MIT stated, but trained on non-commercial-only annotations — **verify before shipping** | **YELLOW** | stale (~2021-era) | — | — | 1 photo | **TRIAL** (ROI mask only, not the measurement) |
| Wound-measurement apps as methodology precedent (imito, eKare inSight) | commercial-app/paper | 1 photo + reference sticker | area, ICC 0.86–0.998 | mobile | proprietary apps; methodology published | — | **YELLOW** | active | ICC range spans 0.86–0.998 across studies — wide | — | 1 photo | **ASSESS** (methodology transplant only) |
| Screen-as-illuminant / flash-no-flash differencing on browser JPEGs | inference/method | 2 frames, flash/no-flash | ambient-subtracted signal | browser | n/a | n/a | GREEN | n/a | **theatre on browser JPEGs**: non-linear data, exposure not locked; native RAW needed (neoSCB: r 0.56→0.75 with ambient subtraction, but 24% capture failure, needs RAW DNG) [paper] | none published for this exact use | 2 frames | **HOLD** (browser); **TRIAL** (native RAW path only) |
| In-frame co-located reference patch + region-specific CCM | inference/method | reference patch touching ROI + 1 photo | colour-corrected ROI value | all platforms | n/a | n/a | GREEN | n/a | Residual ΔE00 **3.46 (tablet)/4.14 (phone)** with global CCM → **2.23/2.68** with region-specific CCM, vs ΔE<2 clinical line; 61–74% of photometric nuisance removed by a linear in-frame CCM [paper, arXiv:2512.21988v4] | reference patch's own trajectory is a **built-in ISP-change detector** — changepoint on it segments the user's trend at OS-update/hand-off boundaries (novel, unclaimed anywhere in prior art) | 1 physical patch, co-located with ROI (not corner-of-frame) | **ADOPT** — architecture-level, highest-value ISP finding in the corpus |
| Personalised (per-user) colour calibration, fit continuously from history | inference/method | user's own capture history | per-(user×device×card) transform | all | n/a | n/a | GREEN | n/a | Anemia analogue: ±2.4g/dL generic → ±0.92g/dL personalised (~2.6× reduction) [paper] | gets this "by construction" in a longitudinal product | none extra (uses existing history) | **ADOPT** |
| Native iOS RAW/Constant-Color capture path | os-api | single physical `AVCaptureDevice` (never `.builtInTripleCamera`), `.custom` exposure, `photoQualityPrioritization = .speed` | Constant Color (iOS18+/iPhone14+) OR Bayer RAW — mutually exclusive | ios | Apple ToS | n/a | GREEN | current | Apple publishes neither Constant Color's test-retest ΔE nor whether its confidence map works as a rejection gate | none published | native capture path, one extra lock step | **ADOPT** (native); record which path produced each sample, never mix in one series |
| Native Android Camera2 manual-sensor RAW path | os-api | `MANUAL_SENSOR`+`MANUAL_POST_PROCESSING`+RAW where present, AE/AWB/AF off | linear + processed paired capture (CameraX 1.5 `OUTPUT_FORMAT_RAW_JPEG`) | android | Apache-2.0 (AndroidX) | n/a | GREEN | CameraX 1.5, 2025-11-13 | free per-device ISP self-characterisation | none published | native capture path | **ADOPT** (native, capability-gated) |

**Skin/ISP verdict (gap-fill, `ISP_RADIOMETRIC_PROVENANCE.md`):** a browser PWA cannot do the two
things that actually work for skin-colour repeatability — no RAW anywhere on the web, zero
photometric control on iOS Safari (no `ImageCapture` in WKWebView, `getCapabilities` omits even
zoom/torch). **Fork the architecture by platform tier and say so honestly**: Tier 0 (browser) =
in-frame card + global CCM only, promise a ΔE00 ~3.5–4.1 floor; Tier 1/2 (native) = region-specific
CCM + RAW/Constant-Color paths, promise ΔE00 ~2.2–2.7. Never claim absolute colorimetry on any
tier — quote the change-detection floor.

---

## 5. Hair & hands

Dossier: [`capabilities/hair/HAIR_AND_HANDS.md`](../capabilities/hair/HAIR_AND_HANDS.md) ·
gap-fill: [`expansion/gapfill/HAIR_DEEP_AND_DEMAND.md`](../expansion/gapfill/HAIR_DEEP_AND_DEMAND.md)

| Candidate | Kind | Input | Output | Platforms | Code licence | Weights licence | Licence verdict | Maintained | Accuracy claim [tag] | Repeatability | Friction | Verdict |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| **MediaPipe Hair Segmenter** | oss-model | 1 RGB image, 512×512 | binary hair/background mask | browser/android/ios/python | Apache-2.0 | Apache-2.0, redistributable `.tflite` | GREEN | active, push 2026-08-28 | — | none published | 1 image | **ADOPT** |
| **MediaPipe Hand Landmarker** | oss-model | 1 RGB image | 21 2D + 21 "world" 3D landmarks/hand + handedness | browser/android/ios/python | Apache-2.0 | Apache-2.0 | GREEN | active | — | none published | 1 image | **ADOPT** |
| Apple Vision `VNDetectHumanHandPoseRequest` | os-api | 1 image/frame | 21 joints/hand + confidence | ios/macos | Apple SDK | n/a | GREEN | since iOS 14 | — | — | 1 image | **ADOPT** (iOS fallback) |
| face-parsing.PyTorch (BiSeNet on CelebAMask-HQ) | oss-model | 1 face image | 19-class parse incl. `hair` | server | MIT | **trained on non-commercial-only dataset — tainted** | **RED** | stale (2023-05) | — | — | — | **HOLD** |
| CelebAMask-HQ (dataset) | dataset | — | 30k images, 19-class masks incl. hair | n/a | no repo-level licence; dataset text explicitly non-commercial-research-only | same | **RED** | housekeeping only | — | — | — | **REJECT** commercial |
| MODNet | oss-model | 1 RGB portrait | trimap-free alpha matte (general, not hair-specific) | server, portable to ONNX | Apache-2.0 | Apache-2.0 | GREEN | stale (2024-05) but clean licence | — | — | — | **ASSESS** (fallback if hair-specific under-performs on flyaways) |
| MANO (parametric hand model) | oss-model | shape/pose params | 3D hand mesh + joints | any | MIT-style wrapper code | **MPI non-commercial**, paid commercial via `ps-license@tue.mpg.de` | **RED** | last push 2023-08 | — | — | — | **HOLD** — same trap family as SMPL |
| HaMeR (Hand Mesh Recovery) | oss-model | 1 RGB image | 3D hand mesh + MANO params + keypoints | server-gpu | MIT | derivative of MANO topology → same licence requirement | **RED** | active, push 2026-02-07 | — | — | needs CUDA GPU, no on-device path | **ASSESS** (idea only) |
| Ring-sizing camera apps (screen-calibration method) | commercial-api/pattern | finger photo vs phone screen, or ring + card | ring size/finger diameter, mm | ios/android | proprietary, closed | — | **YELLOW** | active (App/Play Store) | — | — | 1 photo | **ASSESS** (capture-protocol proof of concept only) |
| Water-displacement/disk-model hand volumetry | paper-only (clinical protocol) | physical volumeter | hand/limb volume, mL | n/a (device) | n/a | n/a | GREEN | long-standing clinical standard | — | its **ICC is the benchmark** any camera swelling metric must approach | manual, clinical | **ASSESS** (repeatability benchmark, not a software candidate) |
| Nail segmentation repos (U-Net/DeepLabV3+/YOLOv8 variants) | oss-repo | 1 hand image | binary nail mask/finger | server, some TFLite export | mixed, mostly unlicensed/student | — | **RED**/UNVERIFIED | small, sporadic | — | — | 1 image | **HOLD** — existence-proof only |
| Frontal-hairline / part-width metric (self-visible, reuses face-anchor infra) | inference/method | 1 frame, face+hairline visible | 1D coverage%/part-width change | all platforms | n/a | n/a | GREEN | n/a | should ship **as relative/ordinal trend only**, never absolute hairs/cm² or Norwood stage — no consumer app or study surveyed supports that precision from a bare phone photo | inter-method %CV 19.6–22% is a same-photo algorithmic-disagreement **floor**, not a real-world repeatability number [paper, DOI 10.7759/cureus.104173] | 1 self-capture | **ADOPT** (ship first, ahead of crown/vertex) |
| Vertex/crown density tracking | inference/method | multiple angled captures | density/coverage estimate | all | n/a | n/a | GREEN | n/a | **no validated solo self-capture protocol exists anywhere** — even the $10k+ clinical stereotactic rig pays a human to manually re-recreate hairstyle by eye | none published | high (multi-angle, hard to self-capture) | **HOLD** — do not build as a headline MVP feature |
| TrichoLAB Virtual Tattoo (anatomical-landmark registration, nasal-point+auricle-tip) | commercial method (unclaimed research opportunity) | phone photo | registered vertex-region tracking | — | proprietary | — | **YELLOW** | active | claimed ±1–3mm [vendor, no independent validation] | claimed reproducibility, unverified | — | **ASSESS** — the only registration mechanism found for solo vertex capture without dye/shaving/technician; unattempted on a phone-in-mirror |
| Norwood-Hamilton / Ludwig scale (trained raters) | paper-only (validated scale) | visual/photo assessment | ordinal stage | any | n/a (clinical scale) | n/a | GREEN | canonical | Fleiss κ 0.894 trained / ICC 0.63–0.68 untrained [paper vs paper] | rater-dependent, large trained/untrained gap | manual grading | **ASSESS** (as compiler output type, trained-rater only) |

**Hair demand verdict (gap-fill):** the "40% of demand is hair" hypothesis does **not** survive —
skin demand exceeds hair 5–15× and body/fitness demand is comparable, on market-spend and
subreddit-population proxies (hair loss market $3.1–5.5B vs skincare $55–91B vs acne $6.4–12.8B;
r/SkincareAddiction ~5M vs r/tressless+r/Hairloss ~615k, ~8×). Prioritise skin/body ahead of hair;
if shipping hair, ship frontal-hairline first.

---

## 6. Feet & posture

Dossier: [`capabilities/feet/FEET_AND_POSTURE.md`](../capabilities/feet/FEET_AND_POSTURE.md)

| Candidate | Kind | Input | Output | Platforms | Code licence | Weights licence | Licence verdict | Maintained | Accuracy claim [tag] | Repeatability | Friction | Verdict |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| **MediaPipe Pose Landmarker (BlazePose GHUM)** | oss-model | 1 frame | 33 landmarks incl. heel/foot-index | browser/ios/android/server | Apache-2.0 | Apache-2.0 | GREEN | active, push 2026-08-28 | GHUM's own card excludes "metric accurate depth" use | none published | 1 frame | **ADOPT** (posture backbone) / **TRIAL** (foot seed points) |
| MoveNet (TF.js pose-detection) | oss-model | 1 frame | 17 COCO keypoints, no foot detail | browser | Apache-2.0 | Apache-2.0 | GREEN | active (tfjs-models push 2026-06-23) | — | — | 1 frame | **TRIAL** |
| RTMPose (mmpose) | oss-model | 1 frame | 17–133 keypoints | server-gpu/cpu, android (ncnn/ONNX) | Apache-2.0 | Apache-2.0 | GREEN | frozen-but-usable, last push 2025-08-04 despite 7.9k★ | 35+ FPS on Snapdragon 865 [vendor] | — | 1 frame | **TRIAL** |
| ViTPose/ViTPose++ | oss-model | 1 frame | 17+ keypoints, SOTA | server-gpu | Apache-2.0 | Apache-2.0 | GREEN | push 2025-12-25 | — | — | 1 frame | **ASSESS** |
| Ultralytics YOLO-pose (v8/v11-pose) | oss-model | 1 frame | 17 COCO keypoints | browser(ONNX)/ios/android/server | **AGPL-3.0** | **AGPL-3.0** | **RED** | very active | — | — | 1 frame | **REJECT** (copyleft trap) |
| OpenPose (CMU) | oss-model | image/video, multi-view opt. | BODY_25 incl. heel/toe + hand/face | server-gpu | **CMU non-commercial research** ($25k/yr commercial, excludes "Sports") | same | **RED** | maintenance-only (2024-08) | — | — | — | **REJECT** (licence trap) |
| Apple Vision Body Pose / Human Body Pose 3D | os-api | 1 frame (iOS 17+) | 2D(17pt)/3D joints | ios only | Apple ToS | n/a | GREEN | maintained by OS releases | see §1 scale caveat | none published | 1 frame | **ADOPT** (iOS builds) |
| OpenCap | oss-repo | 2 synced phones + laptop | full-body OpenSim 3D kinematics | ios(capture)/server(process) | Apache-2.0 | n/a | GREEN | active, push 2026-08-27 | markerless-vs-marker: sagittal agrees, **frontal/transverse and depth-along-camera-axis disagree badly** — structurally what "rib flare"/torso asymmetry are | biomech persona: **did not measure between-session repeatability** despite marker-based ground truth available | 2 phones + laptop, setup-heavy | **TRIAL** (great lower-limb, weak trunk) |
| Pose2Sim | oss-repo | 2+ any cameras + calibration | full 3D OpenSim joint angles | server-cpu/gpu | BSD-3-Clause | n/a | GREEN | active, push 2026-08-24 | — | — | 2+ cameras, calibration | **TRIAL** |
| Sports2D | oss-repo | 1 video/webcam, monocular | 2D joint/segment angles, sagittal/frontal only | server-cpu | BSD-3-Clause | n/a | GREEN | active, push 2026-08-25 | — | — | 1 camera — best friction match | **TRIAL** |
| Theia3D | commercial-sdk | multiple synced cameras | 3D joint kinematics, markerless | server-gpu/desktop | proprietary, pricing UNVERIFIED | — | **YELLOW** | presumed maintained | — | — | multi-camera rig | **ASSESS** |
| SAPO/PAS (Postural Assessment Software) | oss-repo (academic freeware) | 1 calibrated photo + skin markers + plumb line | joint angles, segment distances | legacy Windows | licence UNVERIFIED | — | **YELLOW** | UNVERIFIED activity | — | — | markers + plumb line | **ASSESS** |
| Craniovertebral-angle (CVA) protocol | paper-only | 1 lateral photo + tragus/C7 landmarks | forward-head-posture angle | any | n/a (open clinical protocol) | n/a | GREEN | n/a | — | — | 1 photo | **ADOPT** (reimplement via pose landmarks) |
| Cavanagh-Rodgers Arch Index / Chippaux-Smirak / Staheli | paper-only | 1 top-down footprint image | arch classification ratio | any | n/a | n/a | GREEN | n/a | — | — | 1 image (ink/pressure-mat/barefoot-on-glass) | **ADOPT** (reimplement) |
| Arch Height Index — Pohl & Farr 2010 protocol | paper-only | 1 sagittal dorsum photo at 50% foot length | AHI ratio | any | n/a | n/a | GREEN | n/a | best-verified repeatability in this dossier's foot section | best-verified in the corpus for a foot metric | 1 photo | **ADOPT** (reimplement) |
| Smartphone photogrammetric arch-pitch-angle (P-APA) | paper-only | 1 standardised lateral foot photo | photographic arch pitch angle | any | n/a | n/a | GREEN | n/a | high reliability, calibratable bias | high | 1 photo | **TRIAL** (reimplement) |
| OptiFit-style pixel-per-metric + coin reference | paper-only (technique) | 1–2 images + circular reference | length/width/arch-height/instep-girth | any | n/a | n/a | GREEN | n/a | — | — | 1–2 photos + coin | **TRIAL** (reimplement) |
| Foot Posture Index-6 (FPI-6) | paper-only | visual/manual, partially photographable | 6-component score, −12..+12 | any | n/a (Redmond et al.) | n/a | GREEN | n/a | only 2–3/6 components camera-observable | — | manual + partial photo | **ASSESS** |
| Navicular drop test | paper-only | manual palpation + ruler, sit/stand | navicular height delta, mm | any | n/a | n/a | GREEN | n/a | poor camera-only fit (soft bony landmark palpation) | — | manual | **ASSESS** |
| Scoliometer / Adams forward bend | paper-only + phone-inclinometer | 1 handheld reading, forward-bend | angle of trunk rotation | any (phone accelerometer) | n/a | n/a | GREEN | n/a | device part reliable; positioning rater-dependent | — | manual positioning | **ASSESS** |
| Volumental (mobile+kiosk) | commercial-sdk/api | phone scan or structured-light kiosk | length/width/girth/instep, 6+ dims | ios/android app + server-gpu backend; kiosk hardware | proprietary | — | **YELLOW** | active | best independent repeatability data in foot-scanning space | best-in-class among reviewed | phone scan or in-store kiosk | **ASSESS** (data) / **REJECT** (architecture: cloud + B2B) |

**Feet/posture hard negative (biomech persona, generalises):** markerless-vs-marker validation
consistently shows sagittal-plane agreement while **frontal/transverse-plane and depth-along-
camera-axis measurements disagree badly** — a monocular geometric limitation, not a data gap, and
it maps directly onto "rib flare" / torso-asymmetry questions in the product's own example set.

---

## 7. Segmentation & correspondence

Dossier: [`capabilities/segmentation/SEGMENTATION_AND_CORRESPONDENCE.md`](../capabilities/segmentation/SEGMENTATION_AND_CORRESPONDENCE.md)

| Candidate | Kind | Input | Output | Platforms | Code licence | Weights licence | Licence verdict | Maintained | Accuracy claim [tag] | Repeatability | Friction | Verdict |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| **SAM 3 / 3.1** | oss-model | image/video + text/point/box/mask/exemplar | instance masks+IDs, tracked | server-gpu; browser (partial ONNX) | SAM License | SAM License (gated on HF) | **YELLOW** | active, push 2026-08-26 | — | — | — | **TRIAL** |
| **SAM 2.1** | oss-model | image/video + point/box/mask | mask + video propagation | server-gpu/cpu, browser (ONNX/WebGPU) | Apache-2.0 | **Apache-2.0** | GREEN | active, push 2026-05-30 | — | — | — | **ADOPT** |
| **MediaPipe Image Segmenter (SelfieMulticlass)** | os-api | image, 256×256 | 6-class mask incl. body-skin/face-skin/hair | browser/android/ios/server | Apache-2.0 | Apache-2.0 (bundle card unverified) | GREEN | active, push 2026-08-28 | — | — | — | **ADOPT** |
| MediaPipe Interactive Segmenter (MagicTouch) | os-api | image 768×768 + point/scribble | binary object mask | browser/android/python | Apache-2.0 | UNVERIFIED per-bundle | **YELLOW** | active | — | — | — | **TRIAL** |
| **DINOv2** | oss-model | image | dense patch features | server-gpu, browser (transformers.js) | Apache-2.0 | **Apache-2.0** | GREEN | active, push 2026-06-03 | — | — | — | **ADOPT** |
| DINOv3 | oss-model | image | dense patch features (Gram-anchored) | server-gpu, browser | custom "DINOv3 License" | same, gated on HF, attribution required | **YELLOW** | active, push 2026-07-15 | — | — | — | **TRIAL** |
| MobileSAM | oss-model | image + point/box | mask | browser/mobile/server-cpu | Apache-2.0 | Apache-2.0 | GREEN | active, push 2026-05-05 | 5M-param TinyViT vs SAM's 637M ViT-H | — | — | **TRIAL** — best candidate for interactive "select this patch" |
| DensePose (CSE + chart) | oss-repo | image | per-pixel → SMPL surface | server-gpu | Apache-2.0 (detectron2) | **derived from SMPL topology** | **RED** | project frozen since 2021-03 | — | — | — | **ASSESS** |
| Sapiens2 | oss-model | image 1K/4K | 29-class parts, 308kp, normals, matting | server-gpu | Sapiens2 License | same, **prohibits "biometric processing"** | **RED** | active, push 2026-05-24 | — | — | — | **HOLD** |
| TAPIR/BootsTAP (tapnet) | oss-model | video + query points | per-frame point tracks + occlusion | server-gpu | Apache-2.0 | Apache-2.0 | GREEN | active, push 2026-07-22 | — | — | — | **ASSESS** |
| SAM-HQ | oss-model | image + prompt | high-quality mask | server-gpu | Apache-2.0 | Apache-2.0 | GREEN | active, push 2025-09-12 | — | — | — | **ASSESS** |
| Grounding DINO 1.0 | oss-model | image + text | boxes | server-gpu, browser (transformers.js) | Apache-2.0 | Apache-2.0 | GREEN | stale, push 2024-08-12 | — | — | — | **ASSESS** |
| XFeat | oss-model | image pair | sparse/semi-dense matches | browser/mobile/server-cpu | Apache-2.0 | Apache-2.0 | GREEN | stale-ish, push 2025-01-15 | — | — | — | **ASSESS** |
| RAFT | oss-repo | image pair | dense optical flow | server-gpu | BSD-3-Clause | BSD-3-Clause | GREEN | active, push 2025-08-24 | — | — | — | **ASSESS** |
| SCHP (human parsing) | oss-repo | image | 20/18-class parsing | server-gpu | MIT | **weights licence unstated, Google Drive** | **RED** | stale, push 2024-08-30 | — | — | — | **HOLD** |
| SuperGlue | oss-model | image pair | learned feature matching | server-gpu | **academic/non-profit non-commercial** | same | **RED** | legacy | — | — | — | **REJECT** |
| LightGlue | oss-model | image pair | learned feature matching (SuperGlue successor) | server, browser-plausible | Apache-2.0 | Apache-2.0 | GREEN | — | — | — | — | **TRIAL** (verified via `licenses/VERIFIED_LICENSES.md`) |
| 3D-TBP lesion tracking (Huang et al. 2024) | paper-only | 2× 3D textured full-body meshes | lesion correspondences | server-gpu + studio rig | n/a | n/a | GREEN | n/a | lesion pairing across visits is **still an open 2026 research problem** — low pairing accuracy, no annotated datasets | none published | studio rig, high friction | **ASSESS** (evidence, not component) |

**Structural finding (3 independent reinventions — CellProfiler, QuPath, PlantCV):** the
measurement *algebra* generalises across domains; segmentation *never* does. Every shipped analogue
pairs a generic measurement library with a per-assay hand-tuned identification step. This is the
strongest empirical argument against effortless generality and it is saturated (§2.9 of the
synthesis). Consequence: budget segmentation as a per-target-class engineering cost, not a
one-time platform investment.

---

## 8. Depth & 3D geometry

Dossier: [`capabilities/depth/DEPTH_AND_GEOMETRY.md`](../capabilities/depth/DEPTH_AND_GEOMETRY.md)

| Candidate | Kind | Input | Output | Platforms | Code licence | Weights licence | Licence verdict | Maintained | Accuracy claim [tag] | Repeatability | Friction | Verdict |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Apple Depth Pro (`ml-depth-pro`) | oss-model | 1 RGB image | metric depth, sharp boundaries | server-gpu, ios (CoreML port needed) | Apple custom permissive (commercial OK), **no patent grant** | **`apple-amlr`: research purposes only, revocable** | **RED** | last push 2025-04-21, 5.7k★ | zero-shot best-in-class claimed [vendor] | — | — | **REJECT** (per `LICENSE_AND_PATENT_AUDIT.md`, confirmed licence) |
| Depth Anything V2 — Small | oss-model | 1 RGB image | relative depth | browser(ONNX/WebGPU)/ios/android/server | Apache-2.0 | **Apache-2.0** (Small only) | GREEN | active, push 2026-03-24, 8.7k★ | — | none published | — | **TRIAL** (relative-depth use cases; training-data provenance unresolved) |
| Depth Anything V2 — Base/Large/Giant | oss-model | 1 RGB image | metric depth (fine-tuned heads) | as above | Apache-2.0 | **CC-BY-NC-4.0** | **RED** | as above | — | — | — | **HOLD** |
| Depth Anything 3 (DA3) | oss-model | 1..N images, poses optional | consistent depth+pose+point map | server-gpu, edge (Qualcomm port) | Apache-2.0 | per-checkpoint, not fully re-verified | **YELLOW** | active, released 2025-11-14 | — | — | — | **ASSESS** |
| Metric3D v2 | oss-model | 1 RGB (+intrinsics) | metric depth + normals | server-gpu | BSD-2-Clause | commercial status ambiguous (README asks contact) | **YELLOW** | push 2025-03-13 | strong per paper | — | — | **ASSESS** |
| UniDepth v2 | oss-model | 1 RGB image | metric depth + intrinsics, no EXIF | server-gpu | **CC-BY-NC-4.0** | same | **RED** | push 2025-05-18 | — | — | — | **HOLD** |
| ZoeDepth | oss-model | 1 RGB image | metric depth | server-gpu | MIT | MIT | GREEN | **archived**, push 2025-05-05 | — | — | — | **HOLD** (superseded) |
| Marigold | oss-model | 1 RGB image | affine-invariant relative depth (diffusion) | server-gpu, slow | Apache-2.0 (v1-0); RAIL++-M (v1-1+) | mixed by version | **YELLOW** | active, push 2025-12-10 | not metric — needs a scale anchor | — | — | **ASSESS** (depth-completion prior only) |
| DepthCrafter | oss-model | video | temporally consistent relative depth | server-gpu | custom, **explicitly bars all commercial/production use** | same | **RED** | active, push 2025-11-30 | — | — | — | **HOLD** |
| Video Depth Anything | oss-model | video | temporally consistent metric-capable depth | server-gpu, edge | Apache-2.0 | Apache-2.0 | GREEN | active, push 2025-10-07 | — | — | — | **TRIAL** |
| **MoGe/MoGe-2** (Microsoft) | oss-model | 1 RGB image | metric-scale point map, depth, normals, FOV | server-gpu | MIT | Apache-2.0 (DINOv2 submodule) | GREEN | very active, push 2026-08-19 | — | none independently checked yet | — | **TRIAL** / leaning **ADOPT** pending accuracy check |
| VGGT | oss-model | 1..hundreds of images, no poses | camera poses, depth, point maps, 3D tracks | server-gpu | default: research/non-commercial | **separate VGGT-1B-Commercial checkpoint permits commercial use** | **YELLOW** | very active, push 2026-05-19 | — | — | — | **ASSESS** (commercial checkpoint path) |
| DUSt3R/MASt3R | oss-model | 2+ uncalibrated images | dense point maps, implicit pose | server-gpu | **CC BY-NC-SA 4.0** | same | **RED** | active | — | — | — | **HOLD** (production); **ASSESS** (internal R&D) |
| Apple ARKit LiDAR `AVDepthData`/`ARDepthData` | os-api | LiDAR (iPhone 12Pro+/iPad Pro 2020+) | metric depth + confidence | ios, LiDAR devices only | Apple platform API | n/a | GREEN | current OS | — | none published (see §1) | — | **ADOPT** (device subset) |
| ARCore Depth API | os-api | live camera, depth-from-motion(+ToF) | metric-ish depth, best 0.5–5m | android subset | Google platform API | n/a | GREEN | current | — | none published | requires device motion | **TRIAL** |
| COLMAP | oss-repo | 10s–100s images | sparse+dense point cloud, mesh, poses | server-cpu/gpu | BSD | n/a | GREEN | very active, push 2026-08-28 | — | — | ground-truth/offline tool only | **ASSESS** |
| Apple Object Capture | os-api | 20–200 images, HEIC+depth | textured 3D mesh, real scale if depth embedded | ios17+/macos | Apple platform API | n/a | GREEN | current | — | — | rigid objects only | **TRIAL** (rigid objects only) |
| Polycam/Luma AI/Scaniverse/KIRI Engine | commercial-sdk | phone(+LiDAR) | textured mesh/Gaussian splat | ios/android | proprietary, cloud round-trip required | — | **RED** (egress) | shipping | 2026 pricing verified for Polycam | — | — | **HOLD** (cloud egress) |
| 3D Gaussian Splatting for humans (GauHuman etc.) | paper-only | monocular video, per-subject optimisation | animatable Gaussian avatar | server-gpu, minutes-hours/subject | mixed research repos, not license-checked | — | UNVERIFIED | active research area, no canonical repo | — | — | wrong latency class for daily capture | **ASSESS** |
| ICON/ECON | oss-model | 1–2 images + SMPL-X fit | clothed human mesh | server-gpu | ECON: MPI non-commercial | same; **also requires SMPL-X** | **RED** | dormant (2023/2024) | — | — | — | **HOLD** (double non-commercial + dormant) |
| SIFU / PSHuman / SiTH | oss-model/paper | 1 image | textured human mesh | server-gpu | MIT (code, PSHuman/SiTH) | **built on SMPL-X and/or diffusion RAIL priors** | **RED** | mixed | — | — | — | **HOLD** (pipeline-level trap) |
| trimesh | oss-repo | mesh/point cloud | volume, area, cross-sections, hull, moments | browser (Pyodide/port), server | MIT | n/a | GREEN | very active, push 2026-08-26 | — | n/a | — | **ADOPT** (reference semantics) |
| Open3D | oss-repo | point cloud/mesh/RGB-D | ICP, manifold checks, TSDF fusion | server; immature web build | MIT | n/a | GREEN | very active | — | n/a | — | **TRIAL** (server-side only) |
| libigl | oss-repo | mesh (C++/Python) | geodesics, curvature, distance | server; DIY WASM | dual MPL-2.0/GPL-3.0 by module | n/a | **YELLOW** | active, push 2026-08-26 | — | n/a | — | **ASSESS** |
| CGAL | oss-repo | mesh/point set (C++) | mesh processing, Hausdorff distance | server, no browser path | dual GPL-3.0/commercial | n/a | **RED** (GPL) | active | — | n/a | — | **HOLD** |
| PyVista (VTK) | oss-repo | mesh/point cloud | slicing, contouring, boolean ops | server (Python) | MIT (PyVista), BSD-3 (VTK) | n/a | GREEN | very active | — | n/a | — | **ASSESS** (offline validation harness) |
| scikit-image (`regionprops`) | oss-repo | 2D/3D labelled arrays | area, perimeter, eccentricity, centroid | browser (Pyodide) or reimplement in TS | BSD-3-Clause | n/a | GREEN | very active | — | n/a | — | **ADOPT** (algorithm reference; keep native TS) |
| potpourri3d / pygeodesic | oss-repo | mesh/point cloud | geodesic distance (heat method / exact MMP) | server (Python bindings) | MIT | n/a | GREEN | active | — | n/a | — | **TRIAL**/**ASSESS** (server-only) |

**Depth relevance downgrade (`MISSING_CATEGORIES_AND_SATURATION.md` §3.5):** questions axis finds
**87.2% of product questions answerable in 2D, only 1.7% need true 3D** — deprioritise the mesh
stack entirely (declines the SMPL trap, defuses invalid-geometry criticism, sidesteps GHUM's own
metric-accuracy exclusion). The underserved tier is **2.5D surface normals** (11% of questions:
wrinkle depth, atrophic scar relief, pore texture) — no dossier owns it, and display photometric
stereo (phone screen as a programmable light source, ~2s, no accessory) is the largest **unclaimed**
capability area in the whole corpus.

---

## 9. Registration / longitudinal correspondence

Dossier: [`capabilities/registration/LONGITUDINAL_CORRESPONDENCE.md`](../capabilities/registration/LONGITUDINAL_CORRESPONDENCE.md) ·
gap-fill: [`expansion/gapfill/DEFORMATION_ANALYSIS_AND_CITATION_CHAINS.md`](../expansion/gapfill/DEFORMATION_ANALYSIS_AND_CITATION_CHAINS.md)

| Candidate | Kind | Input | Output | Platforms | Code licence | Weights licence | Licence verdict | Maintained | Accuracy claim [tag] | Repeatability | Friction | Verdict |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Unbiased within-subject template (FreeSurfer longitudinal design, Reuter 2012) | paper-only (pattern) | ≥2 observations, one subject | bias-free per-timepoint estimates | any | n/a | n/a | GREEN | canonical since 2012, still standard | processing timepoints independently injects a **directional bias masquerading as real change** [paper] | 2,498 forward citations, **zero non-neuro transfer in 14 years** [independent, OpenAlex] | build-once template | **ADOPT** (as architecture) |
| MediaPipe Face Landmarker + Face Geometry | os-api/oss-model | 1 RGB frame | 478 landmarks, canonical-face pose + metric mesh | browser/ios/android | Apache-2.0 | Apache-2.0 | GREEN | active, push 2026-08-28 | — | none published | 1 frame | **TRIAL** |
| FLAME 2023 Open | oss-model | fitted params | canonical head topology + UV | any | varies | **CC-BY-4.0** | GREEN | released 2025-11 | — | — | — | **TRIAL** |
| elastix (+ITK/SimpleITK) | oss-repo | 2 images | rigid/affine/B-spline deformation field | server-cpu, **WASM build exists** (`@itk-wasm/elastix`) | Apache-2.0 | n/a | GREEN | active, push 2026-08-24 | genuine browser demo confirmed [independent, package sweep] | — | — | **TRIAL** |
| ANTs/ANTsPy (SyN) | oss-repo | 2 images | diffeomorphic deformation field | server-cpu | Apache-2.0 | n/a | GREEN | active, push 2026-08-28 v2.6.5 | — | — | server-only, no browser build found | **TRIAL** |
| Template flow-field lesion correspondence (Huang et al.) | paper-only | 2 textured meshes | dense surface correspondence | server-gpu | n/a | n/a | GREEN | 2026 MedIA | — | — | — | **ASSESS** |
| VoxelMorph | oss-repo+model | 2 volumes | learned deformation field | server-gpu | Apache-2.0 | brain-MRI weights, not applicable to us | **YELLOW** | active, push 2026-08-17 | — | — | — | **ASSESS** |
| DensePose CSE (detectron2) | oss-model | 1 RGB frame | per-pixel embedding → SMPL vertex | server-gpu | Apache-2.0 | **weights fine; mesh asset is SMPL-derived** | **RED** | active, push 2026-08-19 | — | — | — | **ASSESS** |
| Skin3D annotations + 3DBodyTex | dataset | — | 25k lesion annotations | — | CC-BY-NC-ND (manuscript); 3DBodyTex research-only signed agreement | same | **RED** | 2025-08 | — | — | — | **ASSESS** (eval only) |
| SMPL/SMPL-X/SMPL+H UV space | oss-model | — | canonical body surface parameterisation | any | code MIT-ish | **non-commercial, viral training clause** | **RED** | stable; licensing in flux | — | — | — | **HOLD** |
| NICP/NSR | oss-repo | point cloud | SMPL-registered mesh | server-gpu | **no LICENSE file** | requires SMPL+H | **RED** | stale, push 2024-12-12, 47★ | — | — | — | **HOLD** |
| DiffusionNet / functional maps | oss-repo | 2 meshes | canonical embedding correspondence | server-gpu | MIT | n/a | GREEN | **stale**, push 2022-08-08 | — | — | — | **HOLD** |
| Canfield VECTRA WB360 | commercial-sdk | patient in 46-pod booth | 3D mesh + lesion map + markerless tracking | clinic hardware | proprietary | — | **RED** (egress+hardware) | active commercial | claim 1 of US9996923B2 (its US patent) is **satisfied by any two RGB photos differing in time** — see §16 | — | 46-pod booth | **REJECT** |
| Naive 3D Euclidean nearest-vertex matching | paper-only (baseline) | 2 meshes | point pairs | any | n/a | n/a | GREEN | n/a | baseline only, known-bad | — | — | **REJECT** |
| TEASER++ / FGR / RANSAC global registration | paper-only+oss | 2 point sets, no correspondence | rigid transform | server (Eigen header-only; WASM plausible, unconfirmed) | permissive (per project) | n/a | GREEN | active | TEASER++ 83.1–98.6%@0.059s vs RANSAC-10K 79.3–97.2%@0.074s (3DMatch, real data) [paper] | outlier breakdown 99% (Bunny) [paper] | assumes distinctive geometric keypoints — **do not exist on bare skin** | **ASSESS** — landmark-based (Umeyama+RANSAC over MediaPipe landmarks) preferred over descriptor-based for this product |
| M3C2 / M3C2-PM / M3C2-EP (geodetic point-cloud change detection) | paper-only (method) | 2 point clouds | signed change + per-point LoD95% | any (reference impl: `py4dgeo`, MIT, no WASM/browser build) | n/a (method); py4dgeo MIT | n/a | GREEN | py4dgeo v1.2.0, 2026-06-24 | LoD95% = ±0.33mm with ~100pts/cylinder (registration=0); field LoD down to **6mm** once registration error (2.34mm, ~87% of budget) is included [paper, Lague 2013] | **this is the correct output shape**: signed change map + co-registered per-location detection limit, not a scalar CV | server-side compute; needs a point cloud, so gated behind depth availability | **ADOPT** (architecture: measure the change directly, don't difference two absolutes) |
| Velsink congruency test / minimal detectable deformation (geodesy) | paper-only (method) | capture geometry (no pilot data needed) | smallest-detectable-change at design time | any | n/a (method) | n/a | GREEN | canonical since 2015 | gives |∇₀| from λ₀=17.075 (q=1,α=0.1%,power80%) [paper] | **this IS the repeatability answer at design time** — no pilot study required | compute-only | **ADOPT** — implement as the compiler's refusal criterion |
| Deformetrica (LDDMM/varifold toolkit) | oss-repo | meshes/point sets | correspondence-free shape dissimilarity | server | **LICENSE.txt: INRIA Non-Commercial — contradicts its own MIT badge** | same | **RED** | stale, PyPI last upload 2020-08-25 | — | — | — | **REJECT / KILL** — badge is simply wrong |
| Varifold data-attachment term (Charon & Trouvé, reimplemented) | paper-only (formula) | 2 meshes/point sets | correspondence-free scalar dissimilarity | any (browser-capable, ~30 lines, O(n·m)) | n/a | n/a | GREEN | canonical | no licence dependency at all — a formula, not a library | n/a | compute-only | **ADOPT** — build directly from the Cauchy-Binet kernel; use varifolds not currents (currents cancel on folded/apposed skin) |

**Registration is the single largest lever on the whole product's error budget** (`BODY.md` §5.3,
corroborated independently by geodesy: registration error was **87% of the detection budget** in
Lague 2013's own field study). `BODY.md` §7.4 states it outright: *"cross-session site localisation
is unsolved and is the dominant error term… this is the highest-value open problem."*

---

## 10. Statistics & uncertainty

Dossier: [`capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md`](../capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md) ·
gap-fill: [`expansion/gapfill/BIOLOGICAL_VARIATION_PARAMETERS.md`](../expansion/gapfill/BIOLOGICAL_VARIATION_PARAMETERS.md),
[`expansion/gapfill/DEFORMATION_ANALYSIS_AND_CITATION_CHAINS.md`](../expansion/gapfill/DEFORMATION_ANALYSIS_AND_CITATION_CHAINS.md)

Weights licence is `n/a` for every row in this section — a numerical-methods surface, no model
weights anywhere.

| Candidate | Kind | Input | Output | Platforms | Code licence | Licence verdict | Maintained | Accuracy/behaviour claim [tag] | Repeatability status | Friction | Verdict |
|---|---|---|---|---|---|---|---|---|---|---|---|
| Measurement-error formula sheet (TEM/CV/ICC/SEM/MDC/RC) | paper-only | repeat measurements | s_w, MDC, RC | any | n/a | GREEN | canonical | textbook formulas | n/a (this *is* how repeatability gets computed) | none | **ADOPT** |
| Slope power calculation | paper-only | σ, cadence, effect size | days-to-detect | any | n/a | GREEN | canonical | drives the D-study answer (§2/BODY.md tables): daily n=39/38 days, weekly n=11/70 days to detect 1cm/mo | n/a | none | **ADOPT** |
| OLS slope + t-interval | paper-only | (t,y) series | slope, CI, p | any | n/a | GREEN | canonical | — | n/a | none | **ADOPT** |
| Local level / local linear trend (Kalman) | paper-only | irregular series | filtered level, slope, variance | any | n/a | GREEN | canonical | — | n/a | none | **ADOPT** |
| `simple-statistics` 7.10.2 | oss-repo | arrays | descriptives, OLS, MAD, t-test | browser | ISC | GREEN | push 2026-08-27 | zero deps; **no changepoint, no ICC, no Bland-Altman** | not independently validated against scipy/statsmodels | none | **ADOPT** |
| `@stdlib/stats-*` 0.2.3 | oss-repo | scalars | t-quantile, t-test, 1-way ANOVA | browser | Apache-2.0 | GREEN | pub 2026-02-08 | closest JS "numerical stdlib"; **named statistics (ICC(2,1), Bland-Altman LoA) not pre-built anywhere** | as above | none | **ADOPT** |
| Theil–Sen + Mann–Kendall | paper-only | series | robust slope, monotone-trend p | any | n/a | GREEN | canonical | — | n/a | none | **TRIAL** |
| `ml-regression-theil-sen` 3.0.0 | oss-repo | (x,y) | robust slope/intercept | browser | MIT | GREEN | pub 2024-05-17 | — | not validated | none | **TRIAL** |
| `d3-regression` 2.2.0 | oss-repo | (x,y) | LOESS/poly fits + R² | browser | BSD-3-Clause | GREEN | push 2026-08-10 | trend-line only, no uncertainty | not validated | none | **TRIAL** |
| `jstat` 1.9.6 | oss-repo | scalars | distributions incl. `studentt.inv` | browser | MIT | GREEN | npm 2022-11 | — | not validated | none | **TRIAL** |
| Split conformal / EnbPI | paper-only | residuals | calibrated prediction intervals | any | n/a | GREEN | active research | — | n/a | none | **TRIAL** |
| PELT changepoint (own impl.) | paper-only | series | segment boundaries | any | n/a | GREEN | canonical | **no maintained JS package exists under any name** — a real ecosystem gap | n/a | none | **TRIAL** (own implementation required) |
| `statsmodels` 0.15.0 / `scipy` 1.18.1 | oss-repo | series/arrays | UnobservedComponents, `theilslopes`, `kendalltau` | server-cpu | BSD-3-Clause | GREEN | rel. 2026-08-27 / 2026-08-21 | — | n/a | server offline harness only | **ADOPT** (offline harness) |
| `ruptures` 1.1.10 | oss-repo | series | PELT/BinSeg/Window/Dynp | server-cpu | BSD-2-Clause | GREEN | push 2026-07-06 | — | n/a | offline harness | **TRIAL** (harness) |
| `MAPIE` 1.5.0 | oss-repo | model+data | conformal intervals | server-cpu | BSD-3-Clause | GREEN | rel. 2026-08-05 | — | n/a | offline harness | **TRIAL** (harness) |
| `pymannkendall` 1.4.3 | oss-repo | series | 11 MK variants + Sen slope | server-cpu | MIT | GREEN | rel. 2023-01, push 2025-03 | — | n/a | offline harness | **TRIAL** (harness) |
| `bayesian_changepoint_detection` v0.4 | oss-repo | series | BOCPD run-length posterior | server-cpu | MIT | GREEN | rel. 2022-04, push 2025-11 | — | n/a | offline harness | **ASSESS** |
| `kalman-filter` 2.3.0 (npm) | oss-repo | series | multi-dim KF/EKF | browser | MIT | GREEN | pub 2023-05-25, **3yr stale** | fine to vendor-and-freeze | n/a | none | **ASSESS** |
| `GPy`/`GPyTorch` | oss-repo | series | GP posterior + noise term | server-gpu/cpu | BSD-3/MIT | GREEN | active | — | n/a | offline harness | **ASSESS** |
| `PyMC`/`numpyro`/`cmdstanpy` | oss-repo | model spec | full posterior | server-cpu | Apache-2.0/Apache-2.0/BSD-3 | GREEN | active | — | n/a | offline harness | **ASSESS** |
| `pingouin` 0.6.1 (`intraclass_corr`) | oss-repo | long-form df | all 6 ICC forms + CI | server-cpu | **GPL-3.0** | **RED** | rel. 2026-03-28 | ships the exact ICC forms needed | n/a | — | **HOLD** (licence) |
| Pyodide 0.28.x (running scipy/statsmodels/pingouin client-side) | oss-repo (composition) | Python in browser | scipy/statsmodels/(pingouin?) in WASM | browser | MPL-2.0 | GREEN | rel. 2026-08-25 | **whether `statsmodels`/`pingouin` specifically ship as prebuilt Pyodide wheels was not confirmed this pass** — the load-bearing unknown for this composition | n/a | ~10–30s cold-start download, 4GB wasm32 heap ceiling | **HOLD** (32MB+, egress-adjacent risk, unconfirmed package availability) → **TRIAL** once confirmed |
| webR (running R `psych::ICC`/`geomorph` client-side) | oss-repo (composition) | R in browser | ICC/geometric-morphometrics in WASM | browser | MPL-2.0-class | GREEN | push 2026-06-23 | packages must be **pre-compiled to WASM**; `psych`/`geomorph`/`Morpho` availability as webR binaries **not confirmed** this pass | n/a | multi-MB one-time download, second language runtime | **ASSESS**, pending package-availability confirmation |
| `filterpy` | oss-repo | series | KF/UKF/particle | server-cpu | MIT | GREEN | **last commit 2022-08-22** | — | n/a | — | **HOLD** |
| `arquero`/`mathjs`/`ml-matrix` | oss-repo | tables/matrices | dataframe verbs / linalg | browser | BSD-3/Apache-2.0/MIT | GREEN | active | `ml-matrix`'s SVD is the basis for a 15-line Kabsch/Procrustes implementation (no maintained npm Procrustes package exists) | n/a | none | **ASSESS** |
| Velsink congruency test / Baarda B-method (see §9) | paper-only | capture geometry | smallest-detectable-change, no pilot data | any | n/a | GREEN | canonical since 2015 | — | this *produces* the repeatability floor | compute-only | **ADOPT** — compiler refusal criterion |
| Reference Change Value (RCV), fusing CV_A with within-subject CV_I | paper-only (clinical chemistry) | duplicate captures | per-metric detectable change | any | n/a | GREEN | canonical | RCV formula variant **unverified**; one worked example does not reconcile with the symmetric two-sided form | n/a | none | **ADOPT**, with the formula flagged for direct re-derivation |
| Cosinor rhythmometry (MESOR/amplitude/acrophase) | paper-only | periodic time series | rhythm-adjusted mean + amplitude + phase | any | n/a | GREEN | in current biomedical use | mixed-effects and single-subject variants both demonstrated [papers] | n/a | none | **ADOPT** — trend the MESOR, not the raw oscillating value, for diurnal/cycle-linked measurands |

**Statistics saturation (`MISSING_CATEGORIES_AND_SATURATION.md` §4):** **High** on framework — four
axes independently converged on G-theory ⊃ Gauge R&R ⊃ ICC, RCV, LSC, event-vs-trend, sequential
testing. **Low** on parameters — no within-subject biological-variation coefficient exists for
*any* anthropometric measure anywhere searched (EFLM/Westgard databases confirmed to contain **zero**
anthropometry/skin-colour analytes — a real negative, not an access failure). "We have the
framework and none of the numbers" (§4). Also: **never quote a borrowed ICC as evidence of
longitudinal sensitivity** — it is a variance ratio, inflated by cohort heterogeneity (eKare
example: ICC 0.997 across a 100× between-subject variance range, while still hiding a significant
p=0.049 device difference).

---

## 11. Measurement compiler / goal parsing

Dossier: [`capabilities/compiler/MEASUREMENT_COMPILER.md`](../capabilities/compiler/MEASUREMENT_COMPILER.md)

| Candidate | Kind | Input | Output | Platforms | Code licence | Weights/data licence | Licence verdict | Maintained | Accuracy claim [tag] | Repeatability | Friction | Verdict |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Anthropic tool use + `strict: true` | commercial-api | NL question + JSON schema | schema-conformant plan object | server-cpu (cloud) | proprietary | n/a | **YELLOW** (cloud, opt-in only) | yes (Opus 5 current) | — | no plan-level test-retest number exists anywhere in the field | authoring-time only | **ADOPT** (authoring-time / opt-in cloud tier only) |
| Chrome Prompt API (Gemini Nano) `responseConstraint` | os-api | NL question + schema | constrained JSON | browser | proprietary browser API | proprietary on-device weights | **YELLOW** | stable Chrome 148 | — | — | on-device, browser-native | **TRIAL** |
| WebLLM + XGrammar | oss-repo | NL question + schema | constrained JSON, in-browser | browser (WebGPU) | Apache-2.0 | per-model, varies | **YELLOW** | 18.6k★, active | — | — | WebGPU-dependent | **TRIAL** |
| MediaPipe Face Landmarker (reused as address space) | oss-model | face image | 478 3D landmarks + 52 blendshapes | browser/ios/android | Apache-2.0 | Apache-2.0 | GREEN | active | — | — | — | **ADOPT** (as the *face* target address space) |
| UBERON anatomy ontology | dataset | — | body-structure term graph + synonyms | any | CC-BY | n/a | GREEN | yes | — | n/a | — | **ADOPT** (vocabulary spine) |
| ANSUR II public data | dataset | — | 93 measurements × 6,082 subjects | any | Unlimited public release | n/a | GREEN | frozen 2017 | — | n/a | — | **ADOPT** (plausibility priors) |
| ISO 7250-1/8559-1/20685-1 | paper-only (standard) | — | landmark + measurement definitions | any | paywalled ISO copyright | n/a | **YELLOW** | 7250-1 corrected 2025-04 | — | n/a | — | **ADOPT** (definitions, re-expressed only, never copy text) |
| CellProfiler architecture | oss-repo | images + pipeline | per-object measurements | server-cpu | BSD-3-Clause | n/a | GREEN | yes | 20-year production architecture precedent | n/a | — | **TRIAL** (architecture only, not the code) |
| VisProg | oss-repo | NL instruction | executable module program | server-gpu | Apache-2.0 | n/a (external LMs) | GREEN | low (successor CodeNav) | prior art with a CVPR best-paper award — the compiler mechanism is **not novel** | n/a | — | **ASSESS** (prior-art architecture) |
| DSPy | oss-repo | declarative module graph | optimised prompts/weights | server-cpu | MIT | n/a | GREEN | 37.6k★, active | — | n/a | — | **ASSESS** (offline plan-optimiser) |
| Molmo 2 / MolmoPoint-8B | oss-model | image + phrase | point(s) | server-gpu | UNVERIFIED | UNVERIFIED | UNVERIFIED | active (Ai2, 2026) | PointBench: Molmo 39.0 steerable vs human 86.3 [paper] — **VLMs cannot point at body parts reliably** | n/a | — | **ASSESS** |
| SAM 3 (promptable concept segmentation) | oss-model | image + noun phrase | masks + instance IDs | server-gpu | SAM License | gated on HF | **YELLOW** | 11.5k★, 264 issues, active | — | — | — | **ASSESS** |
| Outlines | oss-repo | schema + LM | constrained decoding | server-cpu/gpu | Apache-2.0 | n/a | GREEN | 15.7k★, active | — | n/a | server tier only | **ASSESS** |
| BioImage.IO Chatbot / Omega | oss-repo | NL task | generated + executed analysis code | server-cpu | UNVERIFIED | UNVERIFIED | UNVERIFIED | active | precedent, not dependency | n/a | — | **ASSESS** (precedent only) |
| Gemini API detection + segmentation | commercial-api | image + phrase | boxes/masks, 0–1000 normalised | server (cloud) | proprietary | n/a | **RED** (egress) | active (gemini-3.7-flash) | — | — | — | **HOLD** (egress) |
| SNOMED CT body structure hierarchy | dataset | — | clinical anatomy terms | any | Affiliate licence; **extra fees for web apps/browsers** | n/a | **RED** | yes | — | n/a | — | **HOLD** (licence) |
| ViperGPT | oss-repo | NL query | Python program over vision APIs | server-gpu | **CC BY-NC 4.0** | n/a | **RED** | low (25 commits) | — | n/a | — | **REJECT** (non-commercial) |
| DiffSpot (benchmark) | dataset/benchmark | image pairs | change-detection eval | — | UNVERIFIED | — | UNVERIFIED | new (2026-05) | best model 40.7% recall — **VLMs cannot see small change** [paper] | n/a | — | **ASSESS** (adopt the finding, not the weights) |
| VLM-SubtleBench | dataset/benchmark | image pairs | subtle-comparison eval | — | UNVERIFIED | — | UNVERIFIED | new (2026-03) | — | n/a | — | **ASSESS** (evidence) |
| PointArena / Point-Bench | dataset/benchmark | image + phrase | pointing eval | — | paper CC BY 4.0; data UNVERIFIED | — | **YELLOW** | yes | — | n/a | — | **ASSESS** (must be re-cut for bodies) |
| Partonomy / PACO | dataset | images | part masks + attributes | — | PACO: MIT; Partonomy UNVERIFIED | — | **YELLOW** | yes | **no human parts in either dataset** — a human-body-part grounding benchmark does not exist anywhere | n/a | — | **ASSESS** (evidence: the gap itself) |

**Compiler verdict (`MISSING_CATEGORIES_AND_SATURATION.md` §3.6):** the compiler mechanism is prior
art (VisProg's CVPR best-paper award, ViperGPT, constrained JSON decoding now a stable Chrome-148
platform API, CellProfiler's catalogue architecture since 2005) — **it is not a moat.** The
defensible artefact is (a) the **human-body address space** (a canonical, dense, named,
cross-session-stable topology with a phrase→address catalogue) and (b) the **frozen, versioned,
replayable measurement contract** binding a question to an address, protocol, uncertainty model
and compiler version. Nothing in the prior art has a concept of the same physical target across
time — that is category #1 in the synthesis and it is why it ranks first.

---

## 12. Client-side runtimes & numerics ecosystem (cross-cutting)

Source: `expansion/PACKAGE_ECOSYSTEM_SWEEP.md` — infrastructure that every capability above sits
on top of. Not a "capability" per se, but load-bearing enough to break every row above it if
mis-chosen.

| Candidate | Kind | Role | Platforms | Code licence | Weights/model licence | Licence verdict | Maintained | Note | Verdict |
|---|---|---|---|---|---|---|---|---|---|
| ONNX Runtime Web | oss-repo | base inference runtime (WASM CPU + WebGPU JSEP) | browser | MIT | n/a | GREEN | npm 1.29.0, 2026-08-24 — healthiest cadence in the sweep | WebGPU/JSEP shows severe CPU/memory blow-up on Safari/WebKit 26 post-inference [independent, GH issue #26827] — WASM-first, WebGPU opportunistic | **ADOPT** |
| transformers.js (`onnx-community`/`Xenova` orgs) | oss-repo | pre-converted browser-tested model catalogue | browser | Apache-2.0 | per-model | GREEN | active | best source for a browser-ready checkpoint before doing your own ONNX export | **ADOPT** |
| TensorFlow.js (`@tensorflow/tfjs`) | oss-repo | legacy inference runtime | browser | Apache-2.0 | n/a | GREEN | **npm frozen at 4.22.0 since 2024-10-21** despite active-looking repo commits; `tfjs-models` (BodyPix etc.) archived | Google has moved investment to MediaPipe Tasks-for-Web | **HOLD** for new work; keep existing MediaPipe-legacy usage |
| MediaPipe Tasks for Web | oss-repo | WASM builds of Pose/Face/Hand/Holistic Landmarker | browser | Apache-2.0 | Apache-2.0 (GHUM model card explicit) | GREEN | active, npm 1.0.1, 2026-07-31 | GHUM card excludes "applications requiring metric accurate depth" — direct tension with product goal | **ADOPT** (qualitative pose only) |
| OpenCV.js — `@techstark/opencv-js` (community fork) | oss-repo | classical CV in WASM (SIFT/ORB/AKAZE/BRISK, `solvePnP`, `calibrateCamera`) | browser | Apache-2.0 | n/a | GREEN | npm 5.0.0-release.1, 2026-06-24 | official `opencv-wasm` npm channel is **dead since 2021** — a load-bearing "wrong package name" trap; SIFT patent expired 2020, now licence-clean | **ADOPT** (via the fork, not the official npm name) |
| Pyodide (CPython+scipy/numpy/pandas in WASM) | oss-repo | run real `scipy`/`statsmodels` client-side, no egress | browser | MPL-2.0 | n/a | GREEN | push 2026-08-27 | wasm32, 4GB heap ceiling, ~10–30s cold start; **`statsmodels`/`pingouin` wheel availability not confirmed this pass** | **TRIAL**, pending package confirmation |
| webR (R in WASM) | oss-repo | run `psych::ICC`/`geomorph` client-side | browser | MPL-2.0-class | n/a | GREEN | push 2026-06-23 | packages must be pre-compiled to WASM; `psych`/`geomorph`/`Morpho` WASM-binary availability unconfirmed | **ASSESS** |
| itk-elastix / itk-wasm | oss-repo | real image-to-image registration client-side | browser (`@itk-wasm/elastix`), Pyodide | Apache-2.0 | n/a | GREEN | active, push 2026-08-24 | one of few medical-registration toolkits with a **confirmed** client-side build | **TRIAL** |
| manifold-3d | oss-repo | guaranteed-manifold boolean mesh ops (CAD-grade) | browser (WASM) | Apache-2.0 | n/a | GREEN | npm 3.5.1, 2026-06-04 | relevant if the product ever needs volume-difference measures | **ASSESS** |
| `js-aruco2` | oss-repo | pure-JS ArUco marker detection | browser | **`NOASSERTION`** on GitHub — unclear terms | n/a | **YELLOW** | low activity, push 2023-08-10 | must read the raw repo files before shipping | **ASSESS** |
| `colorjs.io` | oss-repo | spec-grade colour science, ΔE2000, gamut mapping, CAT | browser | MIT | n/a | GREEN | npm 0.7.1, 2026-07-24 | built by CSS Color 4 spec editors; directly useful for skin-tone ΔE tracking | **ADOPT** |
| `ExifReader` | oss-repo | EXIF/IPTC/XMP/ICC parsing incl. HEIC | browser | MPL-2.0 | n/a | GREEN | push same-day, continuous since 2012 | preferred over `exifr` (unpublished to npm since 2021 despite live repo) | **ADOPT** |
| `colour-checker-detection` (Python, if a native/server path is ever used) | oss-repo | colour-reference-card detection | server (Python only) | BSD-3-Clause core | **YOLOv8 mode triggers AGPL-3.0** per maintainers' own README | **RED** (ML mode) / GREEN (classical mode) | active | second independent instance of the SMPL-pattern trap, this time via AGPL virality not a NC weights licence | **ASSESS** (classical mode only) |
| Ultralytics YOLO (any version, any use) | oss-repo+model | object/pose detection | any | **AGPL-3.0** | **AGPL-3.0** | **RED** | very active | obligates open-sourcing the entire derivative work, weights included, or an Enterprise licence | **REJECT** for a proprietary closed-source PWA |
| `RMBG-1.4/2.0` / BiRefNet (BRIA) | oss-model | background/matting | browser-viable (small, ONNX) | — | **non-commercial only**, paid commercial agreement required | **RED** | — | SMPL-pattern trap reproduced in matting | **REJECT** — use MobileSAM or MediaPipe selfie-seg instead |
| Core ML / coremltools | oss-repo | native iOS on-device model compression | ios/macos (dev tooling) | BSD-3-Clause | n/a | GREEN | current | palettization + quantization, jointly combinable; INT8 accelerated on Neural Engine ≥A17 Pro/M4 | **ADOPT** (native path) |
| ExecuTorch | oss-repo | PyTorch on-device runtime | ios/android/embedded | BSD-style (PyTorch project) | n/a | GREEN | active | 50KB base footprint claim [independent benchmark, arXiv:2605.08195] | **ASSESS** (native path) |

---

## 13. Sensor space — non-vision & optical accessories

Source: `expansion/SENSOR_SPACE_AND_NON_VISION.md`. These are candidates for **covariates, priors,
or alternative primary estimators**, not replacements for the vision pipeline, except where noted.

| Candidate | Kind | Input | Output/role | Platforms | Licence | Licence verdict | Maintained | Accuracy/behaviour claim [tag] | Repeatability | Friction | Verdict |
|---|---|---|---|---|---|---|---|---|---|---|---|
| Screen-as-flash / display photometric stereo | inference/method | sequenced display-lit frames, front camera | fine 3D surface detail, ambient-cancelling | any phone (zero extra hardware) | n/a | GREEN | active research (2025-26 papers) | can in principle **cancel ambient illumination almost entirely** [paper, arXiv:2502.05055; Optica SCIFI] | **none published for weeks/months, non-lab subjects** — TRIAL not ADOPT | 2 frames, front camera | **TRIAL** — strongest concrete candidate found for the skin-colour-over-time problem |
| Cross-polarization (clip-on polarizer + flash gel) | inference/method + $8–15 accessory | 2 polarized frames | removes specular glare, reveals subsurface structure | any phone | n/a (hardware) | GREEN | shipping consumer clip-ons exist (IBOOLO DE-300 class) | standard dermoscopy basis [paper]; CVPR 2023 facial-appearance capture on this exact rig [paper, arXiv:2212.01160] | not established for this product's protocol | one $8–15 accessory, ~0 extra session time | **TRIAL** — satisfies the "$20 accessory" bar directly |
| TrueDepth (iPhone, front) | os sensor | >30,000 IR dots | structured-light depth | ios (Face ID generation) | n/a | GREEN | current | 0.44mm straightness/0.41mm flatness but 0.82mm cylindricity/1.17mm roundness on reference geometry [independent-class, unconfirmed primary]; "~2mm" anecdotal | **single-shot only — no longitudinal repeatability found anywhere** | zero extra | **ADOPT** (device-gated; see §1) |
| iPhone LiDAR (rear) | os sensor | active IR ToF | metric depth | ios Pro/Pro Max | n/a | GREEN | current | **contradictory literature — do not report one number**: static ~1mm; dynamic handheld ~1cm; a separate study ±6–8cm; highly protocol-dependent | none published for body/face specifically | zero extra, hardware-gated | **ADOPT** (device-gated; protocol must be fixed and narrow) |
| Dual-pixel autofocus depth | os sensor (repurposed) | sensor-native, sub-mm stereo baseline | close-range depth only | most modern phones | n/a | GREEN | shipped since Pixel 3 | narrow baseline — **poor for whole-body/face, plausible for a single knuckle or forearm patch** [paper] | none published | zero extra | **ASSESS** — route depth strategy by capture distance |
| Depth-from-focus/defocus (focus bracketing) | inference/method | 3–5 tap-to-focus photos, no special hardware | metric depth in principle | any phone with a real lens, incl. budget Android | n/a | GREEN | active research | bokeh-stack metric depth demonstrated [paper, arXiv:2512.12425] | **none published for human-body measurement specifically** | multiple captures = more friction, still "seconds" | **ASSESS** — best "no-hardware" depth cue for the lowest Android tier |
| RAW (DNG) capture vs JPEG for skin-colour repeatability | inference/method | native RAW capture path | one fixed, versioned colour pipeline per user, decoupled from ISP tone-curve | ios (ProRAW/Bayer RAW) / android (Camera2 DNG) | n/a | GREEN | current | DNG showed **decreased median colour variability** vs JPEG across distance/angle; **angle affects chroma more than distance** [paper, PMID 36772956] | not independently quantified for weeks-apart sessions | larger files, slightly slower capture | **ADOPT** (native only — categorically unavailable in-browser) |
| UWB ranging (Apple U1, Nearby Interaction) | os sensor | second UWB device at known position | live camera-to-subject distance readout during guided capture | ios only, no Android equivalent | n/a | GREEN | current | vendor/best-case ~5mm; **independently measured real-world ~30cm** [independent, arXiv:2303.11220] — large optimistic/real gap | not established for this use | needs a second device | **ASSESS** |
| Barometer (on-device or weather-API) | os sensor / external API | pressure reading | **confound covariate**: flight/altitude-driven peripheral oedema persists days after travel [paper] | phones with barometer; iOS Safari sensor-API access is limited | n/a | GREEN | current | no evidence found for *routine* weather-driven pressure swings affecting body measurement — only the much larger cabin-pressure effect | n/a (covariate, not a measurement) | zero, background sensor | **ADOPT** (as covariate) — but iOS Safari Generic Sensor API support is limited, may need native wrapper |
| Ambient light sensor | os sensor | lux reading at capture time | illumination covariate, flags out-of-baseline lighting | browser (W3C Generic Sensor API — Chrome-led, partial Firefox/Edge, limited iOS Safari) | W3C spec | GREEN | Baseline-partial | — | n/a (covariate) | zero, background sensor | **ADOPT** (where available) |
| HealthKit (iOS) / Health Connect (Android) | os-api | sleep, weight, body-fat%, cycle data | **covariate / strong prior** — e.g. sleep debt explains eye-bag change without camera re-measurement | ios / android | Apple/Google platform API | GREEN | current | HealthKit is sandboxed to device, no Apple cloud aggregation — **fully compatible with a hard no-egress guard** [vendor/inference] | n/a | zero, one-time permission grant | **ADOPT** |
| BLE Body Composition Service 1.0 (smart scales) | os-api / hardware standard | Bluetooth GATT characteristic | weight, body-fat%, BMR, muscle/fat-free mass, water mass, impedance | any (BLE) | Bluetooth SIG royalty-free spec (reading, not manufacturing, needs no SIG membership) | GREEN | standard | household single-frequency BIA has **the same "moves with condition" problem as vision**, just different nuisance axes (hydration, exercise recency, time of day) — treat as a same-device same-time-of-day trend, not absolute truth | not independently re-verified this pass | zero, uses existing scale | **ADOPT** — lets vision spend its modelling budget on shape/distribution conditional on known mass |
| A-mode consumer ultrasound (subcutaneous fat/muscle) | hardware (accessory, ~$100s) | probe + gel | fat/muscle thickness | any (Bluetooth probe) | n/a (hardware) | GREEN | shipping ("ASFmeter"-class) | mean diff <0.91mm, ICC>0.95 vs B-mode reference [paper] | not established for weeks-apart, non-lab use | discrete probe + gel + learning curve — high friction | **HOLD** for current product shape / **ASSESS** premium tier |
| Thermal imaging (FLIR One-class) | hardware accessory ($150–250) | microbolometer | skin-temperature map | any (plug-in) | n/a (hardware) | GREEN | shipping | manufacturer ±3°C/±5% [vendor]; independent eval found it **poorly suited to sub-2°C differentials that clinically matter** [independent] | — | plug-in accessory | **HOLD** — physics don't support required precision, not a cost/friction rejection |
| Skin hydration / TEWL (corneometer-class, incl. NFC-powered battery-free tag) | hardware (research-stage) | capacitance sensor | stratum-corneum water content | Bluetooth (CM 825i) or NFC (battery-free, phone-powered) | n/a | GREEN | research prototypes exist, no mass-market NFC-tag product confirmed shipping | validated for at-home use vs lab conditions [paper] | not independently re-verified | near-zero marginal cost if NFC tag ships | **TRIAL** |
| Smartphone-camera ITA colorimetry, no accessory (flash off, controlled ambient) | inference/method | 1 photo, flash disabled | skin-tone Individual Typology Angle | any phone | n/a | GREEN | — | correlates well with industry colorimeters **without any auxiliary hardware** [paper, arXiv:2411.13832] | not independently established | zero extra hardware | **TRIAL** |
| Electrical Impedance Tomography (EIT) band | hardware (research-stage wearable) | 16-electrode band | spatiotemporal subcutaneous swelling, direct physical measurement | dedicated wearable, not phone-native | n/a | GREEN | research-stage | direct, non-optical local-swelling sensor — **the one category that could directly measure rather than infer knuckle/ankle swelling** [paper] | not established | dedicated wearable band | **ASSESS/HOLD** — revisit if a hardware-accessory tier is ever built |
| Wii Balance Board-class CoP platform | hardware (~$90) | 4 load cells | centre-of-pressure, postural sway | dedicated platform | n/a | GREEN | validated, off-the-shelf | calibration reduces CoP error 2–6mm → 0.5–2mm vs lab force plate; low inter-device variability across 12 units [paper] | validated cross-device | dedicated platform | **ASSESS** — cross-reference to feet/posture capability |
| rPPG (remote photoplethysmography) | inference/method | ordinary RGB face video | heart rate (not HRV) as covariate | any phone, >500lux, ≥30fps | n/a | GREEN | — | average HR reliable; **individual HRV estimation remains limited** [paper] | — | video capture, good lighting required | **ASSESS** (covariate fallback for users without a wearable) |
| Event cameras / DVS | hardware | asynchronous per-pixel brightness change | high-speed structural deformation | **not present on any consumer phone** | n/a | n/a | n/a | ~1µs latency, ~130dB dynamic range [vendor/paper] | n/a | n/a | **HOLD** — not shippable on this timeline |

---

## 14. Datasets & benchmarks

Dossier: [`datasets/DATASETS_AND_BENCHMARKS.md`](../datasets/DATASETS_AND_BENCHMARKS.md)

Verdict here means: **ADOPT** = use as-is for eval/fine-tune today; **TRIAL** = plausibly useful,
access friction or fit needs a pilot; **ASSESS** = worth a deeper look; **HOLD** = licence/access
blocks near-term use but keep on radar; **REJECT** = not useful for this product.

| Dataset | Domain | Content | Licence | Access | Longitudinal? | Verdict |
|---|---|---|---|---|---|---|
| BodyM | body | 8,978 silhouettes, 2,505 subjects, 14 measures + H/W | Amazon custom, **CC BY-NC 4.0**-flavoured | Public, AWS Open Data | No (1 capture/subject) | **TRIAL** |
| CAESAR | body | ~4,400 subjects, full 3D laser scans + ~40 measures | Commercial via SAE, 5-figure USD typical | Paid, restricted redistribution | No | **HOLD** (cost) |
| ANSUR II | body | 6,068 US Army, 93 measures + 3D scans (~half) | US Government work, public domain (17 U.S.C. §105) | Free public download | No | **ADOPT** (tape-measure ground truth stats, not imagery) |
| SHAPY / HBW | body | in-the-wild photos + 3D scans, known H/W/measurements | Custom MPI, SMPL/SMPL-X underlying | Free registration, non-commercial | No | **TRIAL** (eval only) |
| AGORA | body (synthetic) | ~14k SMPL-X-fitted renders (RenderPeople+AXYZ scans) | Custom MPI + SMPL-X non-commercial + vendor restrictive terms | Free registration, **no redistribution of rendered images** | No | **HOLD** (licence stack) |
| 3DPW | body pose | 60 outdoor sequences, IMU-fused pose, 18 SMPL fits | Custom free-for-research, no-retrain-on-eval clause | Free, citation required | Weakly (same actors, not genuine longitudinal design) | **ASSESS** (pose robustness eval) |
| Human3.6M | body pose | 3.6M frames, 11 actors, marker MoCap + 4 views | Historically most restrictive academic licence in the field; commercial barred | Free but heavy gatekeeping | No | **HOLD** (licence friction) |
| RenderPeople etc. | body (synthetic assets) | photogrammetry-scanned people, textured meshes | Commercial per-seat/per-asset; **raw scan redistribution not free** | Paid, per-asset | No | **HOLD** |
| THuman2.0/2.1 | body (3D scans, clothed) | 500–2,445 clothed scans + SMPL-X fits | Custom academic, non-commercial | Free registration | No | **ASSESS** |
| MultiHumanQ | body (multi-person 3D) | multi-person 3D scenes | UNVERIFIED — could not confirm hosting/licence | UNVERIFIED | UNVERIFIED | **HOLD** (verify first) |
| FaceScape | face | ~938 subjects, 3D scans × 20 expressions + texture | Custom academic, non-commercial | Free registration | No | **TRIAL** (eval only) |
| NoW Benchmark | face | 2,054 phone images, 100 subjects, professional 3D scan GT | Custom MPI | Free registration + eval server | No (single GT session, multiple casual photos) | **ADOPT** (best-fit accuracy benchmark, still not longitudinal) |
| Stirling/ESRC 3D Face | face | ~100+ subjects, high-res 3D + 2D | Free academic, registration | Free registration | No | **ASSESS** |
| FRGC | face | ~4,000+ 3D/2D scans, multi-session per subject over weeks | NIST/Notre Dame custom, export-control-flavoured, non-commercial | Application + agreement, slow | **Yes — closest semi-public repeated-measures face dataset**, but identity-verification ground truth, not shape-change | **TRIAL** (chase for repeatability protocol design) |
| MICC Florence 3D Faces | face | 53 subjects, high-res 3D + video, varying expression/lighting | Free academic, registration | Free registration | No | **ASSESS** |
| CelebAMask-HQ | face (2D, parsing) | 30,000 images, 19-class masks | Research-only/non-commercial (inherits CelebA terms) | Free download | No | **TRIAL** (segmentation training/eval only) |
| 300W / 300VW | face (2D landmarks) | 300W ~600 images 68-pt; 300VW ~114 videos per-frame tracking | Free academic, registration for full set | Free/registration | 300VW gives within-video tracking-stability, a jitter-noise proxy, not multi-day | **ADOPT** (300VW for landmark-tracker jitter benchmarking) |
| ACNE04 | skin | ~1,457 acne images, lesion counts + Hayashi grade | Free download, research-use implied | Free (GitHub mirrors) | No | **TRIAL** |
| Fitzpatrick17k | skin | 16,577 clinical images, 114 conditions, Fitzpatrick labels | **CC BY-NC-SA 3.0** | Free (images require broken-link workarounds) | No | **TRIAL** (fairness eval, non-commercial) |
| DDI (Diverse Dermatology Images) | skin | 656 images, 570 patients, biopsy-confirmed, Fitzpatrick I-VI | Stanford Research Use Agreement, non-commercial | Gated, signed agreement | No | **HOLD** (access friction) |
| ISIC Archive | skin (dermoscopic) | 100,000+ images, many sub-challenges | Mixed CC-0/CC-BY-NC, archive-wide UNVERIFIED | Free, API browsable | No | **ASSESS** — **domain mismatch**: dermoscopic (magnified lens, immersion fluid) ≠ consumer selfie |
| SD-198 | skin | 6,584 clinical images, 198 categories | Free academic, non-commercial implied | Free | No | **ASSESS** |
| **PAD-UFES-20** | skin | 2,298 clinical **smartphone-captured** lesion images, 1,373 patients + metadata | **CC BY 4.0** | Free, no registration | No | **ADOPT** — the one skin set actually captured on consumer smartphones |
| HAM10000 | skin (dermoscopic) | 10,015 images, 7 categories | **CC BY-NC 4.0** | Free (Harvard Dataverse/ISIC) | No | **TRIAL** |
| FreiHAND | hands | 32,560 train + 3,960 eval, MANO fits, green-screen | **Research-only, commercial explicitly prohibited** | Free download | No | **TRIAL** (eval only) |
| InterHand2.6M | hands | 2.6M images, two-hand interaction, MANO fits | **CC-BY-NC 4.0**, repo archived read-only 2025-09-01 | Free download | No | **HOLD** (archived, static eval only) |
| HanCo | hands | FreiHAND-style extension, cross-background compositing | Same research-only lineage | Free download | No | **ASSESS** |
| Public foot-scan datasets | feet | **effectively none at meaningful scale** | N/A | Largely none | No | **REJECT as category** — a real, flagged gap |
| CASIA Gait Database A/B/C | posture/gait | CASIA-B: 124 subjects, multi-view silhouette gait | Free academic, registration | Free | Same-session multi-view, not multi-week | **ASSESS** |
| OU-MVLP / OU-ISIR | posture/gait | ~10,000+ subjects, multi-view silhouettes | Free academic, registration | Free registration | No | **ASSESS** |
| OpenCap public data | posture/biomechanics | markerless 2–8 camera capture, public examples + validation data | Code Apache-2.0-class; dataset licence UNVERIFIED (fetch failed) | Public GitHub + linked validation data | **Some validation subjects scanned across multiple sessions — one of the only places in the entire survey with a published markerless test-retest number** | **TRIAL** — chase specifically for the repeatability numbers |

**Structural gap that spans every domain above:** there is **no public dataset of repeated
captures of the same unchanged person**, anywhere, in any domain (body, face, skin, hands, feet).
Every dataset is single-session by construction. The number this product lives or dies by —
test-retest repeatability — **cannot be computed from any public dataset**; the required design
(≥30 subjects × ≥5 within-session repeats × ≥2 same-day sessions with full repositioning) is
specified and cheap, and it must be run by this product itself.

---

## 15. Competitors & vendors (architecture/evidence reference)

Dossiers: [`competitors/VENDOR_AND_COMPETITOR_MAP.md`](../competitors/VENDOR_AND_COMPETITOR_MAP.md),
[`competitors/COMPETITOR_RESWEEP.md`](../competitors/COMPETITOR_RESWEEP.md)

These are not adoptable components (closed-source competitors) but are indexed here because each
carries an evidence claim, an architecture pattern, or a build-vs-partner decision that bears
directly on the technology choices above.

| Vendor/product | Category | Capture protocol (claimed) | Privacy model | Evidence value | Verdict |
|---|---|---|---|---|---|
| ZOZOFIT / ZOZOSUIT | body measurement | marker suit + phone, multi-angle, seconds | imagery + body data leave device, cross-border transfer | flagship ZOZO patent (EP3590373B1) is a **wearable stretch-sensor patent, not imaging** — de-escalates the earlier FTO alarm | **HOLD** |
| Bodygram | body measurement | 2 photos | server-side | no accuracy figures published anywhere | **ASSESS** |
| 3DLOOK Mobile Tailor | body measurement | 2 photos, guided real-time | server-side | no 3rd-party validation | **ASSESS** |
| Styku / Fit3D / Naked Labs / Visbody / Size Stream SS20 / Evolt 360 | body scan+composition | kiosk turntable/booth, tens of seconds | cloud-processed, gym/clinic-operated | independent validation exists (Bennett 2022, Tinsley 2020/2024) — see §2 | **HOLD** (studio hardware) |
| Prism Labs | monocular body scan+composition | short video, single phone, "10 seconds" | **imagery explicitly leaves device — contradicts "privacy-first" marketing** | best-in-class capture friction, worst-in-class privacy claim | **ASSESS** (friction) / not privacy-preserving |
| Amazon Body Labs / Made-to-Measure | body measurement | defunct as consumer product | N/A | tech absorbed into BMnet/BodyM research (§2) | **REJECT** (dead end) |
| Perfect Corp / Haut.AI / Revieve / Orbo AI | face skin analysis | single selfie | server-side | see §4 | **ASSESS** |
| Miiskin | mole/skin tracking | guided full-body + close-up, manual | app-local + optional teledermatology upload | **best-in-class alignment/comparison UX for this product's own longitudinal use case** | **TRIAL** |
| SkinVision | skin cancer risk screening | 1 lesion photo + ruler/coin | server-side AI + teledermatology | diagnostic, regulatory-class — wrong problem shape | **HOLD** |
| Canfield VISIA | clinical skin imaging | studio, controlled multispectral | on-premises | reference instrument, publishes **no test-retest** (§3/§4) | **HOLD** (studio) / reference only |
| Banuba / DeepAR Face AR SDKs | face tracking/landmarks | real-time video, on-device | on-device per vendor | primitives only, not measurement systems | **TRIAL** (primitive only) |
| Google ML Kit Face Detection/Mesh | face detection/mesh | real-time, on-device | fully on-device, no image leaves device | — | **ADOPT-adjacent** (primitive, see §3) |
| Apple Vision framework | face/body landmarks | still/live, on-device | fully on-device | — | **ADOPT-adjacent** (primitive, iOS-only) |
| Face++ (Megvii) | face recognition/attributes | single photo, server API | server-side, China-based | data-residency/geopolitical concern | **HOLD** |
| Aetrex Albert/Albert 2 Pro / Volumental | foot 3D scan | in-store kiosk, RealSense/structured-light, ~10s | retail-operated, cloud-synced | Volumental has the best independent foot-repeatability data found | **HOLD** (studio hardware, retail-only) |
| Nike Fit | foot sizing via AR | phone camera, AR overlay, ~13 pts, no hardware | server-side, model improves from aggregate scans | **best-in-class: monocular phone-only, no kiosk** | **ASSESS** |
| SMPL/SMPL-X (Meshcapade/MPI) as used by other vendors | underlying tech, not an app | N/A | N/A | flagged as the licence trap other vendors may be quietly resting on | **REJECT** (direct use); watch competitors' exposure |
| MyHealthPal / Post Op / mPOWEr | post-surgical wound tracking | daily→weekly photo, clinician review | cloud/clinician-facing | daily-tapering-to-periodic protocol ladder already in clinical use — validates the product's own proposed cadence pattern | reference only |
| **LymphaTech** | limb-volume measurement | depth-camera phone (+ historic Bluetooth tape) | vendor | **ICC ≥0.99 vs perometer, n=66** [paper]; 88.2s vs 293.8s vs manual tape — the **strongest independently-published phone-camera repeatability number found across the entire two-pass survey** | reference (structurally close to swelling/asymmetry questions) |
| ClinMAPS PRO | scar tracking | photo-matching against validated scales (MAPS/Vancouver/POSAS/JSW) | app, clinician-facing | intra-rater κ 0.43–0.90 [paper, PMID 32347998] — wide range even for a validated instrument | reference |
| **Growth Journey** (Novo Nordisk) | paediatric height (photo + in-frame reference adult) | 1 photo, known-height adult in frame | vendor app | independent real-world instance of "cancel the nuisance against an in-frame reference," unprompted by this project's own research; "98% accuracy" claim is **unquantified, UNVERIFIED** — chase GrowthMonitor (PMC10759636) and the Nepal validation instead | reference architecture pattern |

---

## 16. Standards, patents & legal instruments

Dossiers: [`licenses/LICENSE_AND_PATENT_AUDIT.md`](../licenses/LICENSE_AND_PATENT_AUDIT.md),
[`licenses/VERIFIED_LICENSES.md`](../licenses/VERIFIED_LICENSES.md),
[`patents/FREEDOM_TO_OPERATE_SURVEY.md`](../patents/FREEDOM_TO_OPERATE_SURVEY.md)

### 16a. Code/weights licence audit (`LICENSE_AND_PATENT_AUDIT.md` §2, cross-referenced against
`VERIFIED_LICENSES.md`'s first-hand fetches)

| Candidate | Code licence | Weights licence (separate) | Redistribute/bundle? | SaaS use? | Licence verdict | Verdict |
|---|---|---|---|---|---|---|
| MediaPipe Tasks (Pose/Face/Hand/Segmenter) | Apache-2.0 | Apache-2.0 in-repo; **separately-hosted `.task` bundles carry no inline licence** | Yes (repo models); bundles **YELLOW** | Yes | **YELLOW** | **ADOPT** |
| ONNX Runtime / ORT Web | MIT | n/a | Yes | Yes | GREEN | **ADOPT** |
| transformers.js | Apache-2.0 | n/a | Yes | Yes | GREEN | **ADOPT** |
| TensorFlow.js | Apache-2.0 | n/a | Yes | Yes | GREEN | **ADOPT** (existing usage only, see §12) |
| OpenCV 4.x (incl. opencv.js) | Apache-2.0 (4.5.0+) | n/a | Yes | Yes | GREEN | **ADOPT** (avoid `xfeatures2d` nonfree) |
| SAM 2/2.1 | Apache-2.0 | **Apache-2.0** (verified `facebook/sam2.1-hiera-large`) | Yes | Yes | GREEN | **ADOPT** |
| Depth Anything V2 — Small only | Apache-2.0 | **Apache-2.0** (Small only) | Yes | Yes | GREEN | **TRIAL** (training-data provenance unresolved) |
| LoFTR | Apache-2.0 | **UNVERIFIED** — trained on ScanNet/MegaDepth, ToU not Apache | YELLOW | YELLOW | **YELLOW** | **ASSESS** |
| Florence-2 | MIT | MIT | Yes | Yes | GREEN | **ASSESS** (size/friction) |
| Grounding DINO | Apache-2.0 | Apache-2.0 (HF card) | Yes | Yes | GREEN | **ASSESS** (stale, 2024-08-12) |
| SAM 3/3.1 | Custom "SAM License" | same, HF repo gated | Yes w/ conditions | Yes | **YELLOW** (custom = legal review) | **ASSESS** |
| DINOv3 | Custom "DINOv3 License" | same, gated + attribution required | Yes w/ conditions | Yes | **YELLOW** | **ASSESS** |
| DINOv2 | **Apache-2.0** | Apache-2.0 | Yes | Yes | GREEN | **TRIAL** — the quiet GREEN alternative to DINOv3 |
| Apple Depth Pro | Apple permissive-ish, **no patent grant** | **`apple-amlr` — research only, revocable** | **No** | **No** | **RED** | **REJECT** |
| Sapiens (Meta) | **CC-BY-NC-4.0** | CC-BY-NC-4.0 | No | No | **RED** | **REJECT** |
| DUSt3R/MASt3R | **CC-BY-NC-SA-4.0** | CC-BY-NC-SA-4.0 | No | No | **RED** | **REJECT** |
| SMPL/SMPL-X/MANO/STAR/SUPR | non-commercial research | same; commercial via Max Planck Innovation/Meshcapade (now Epic) | No w/o licence | No w/o licence | **RED** | **HOLD** (licence conversation) |
| FLAME 2023 "Open" | **CC-BY-4.0** | CC-BY-4.0 | Yes | Yes | GREEN | **TRIAL** — the one commercial-friendly MPI model |
| SPIN/OSX/Hand4Whole/NLF/SMPLer-X/TokenHMR/PIXIE/DECA/MICA | BSD/MIT/S-Lab/MPI-NC (mixed) | **all require MPI body-model files or ship NC weights** | No | No | **RED** | **REJECT** (propagation trap) |
| Ultralytics YOLO (v8/v11/v12/…) | **AGPL-3.0** | AGPL-3.0 | **fatal for a JS bundle** | requires source release | **RED** | **REJECT** (or paid Enterprise) |
| OpenPose | **non-commercial for commercial entities** | same | No | No | **RED** | **REJECT** |
| SuperPoint/SuperGlue | **non-commercial research only** | same | No | No | **RED** | **REJECT** |
| LightGlue | Apache-2.0 | Apache-2.0 | Yes | Yes | GREEN | **TRIAL** (SuperGlue's commercial-friendly successor) |
| Detectron2 | Apache-2.0 | per-model varies | Yes | Yes | GREEN | **ASSESS** |
| DensePose | **CC-BY-NC-4.0** | CC-BY-NC-4.0 | No | No | **RED** | **REJECT** |
| Depth-Anything-V2 (repo, first-hand verify) | Apache License | — | — | — | — | see per-variant rows above |
| CellProfiler | BSD-3-Clause | n/a | Yes | Yes | GREEN | **TRIAL** (architecture) |
| ANTsPy | Apache License | n/a | Yes | Yes | GREEN | **TRIAL** |

### 16b. Patents — Freedom to Operate (headline findings, `patents/FREEDOM_TO_OPERATE_SURVEY.md`)

| Finding | Detail | Product consequence |
|---|---|---|
| **Canfield US9996923B2** (US sibling of EP3286695B1) | Claim 1's "differ in imaging modality" limitation, in the **US** family member, is disjunctive: "differ in at least one of a **time**, a device, a field of view, a scale, an illumination and a modality" — two RGB photos weeks apart satisfy it by definition. The EP-only escape hatch the prior audit relied on **does not exist in the US**. Expiry 2036-08-03, priority 2015-04-24, **active**. | Highest-value item for privileged patent counsel review: claim construction on whether dense field-based registration (never enumerating a discrete feature) avoids the predict-then-search limitation. Hold the line on single-modality RGB, ambient-light capture — cross-polarisation/flash-no-flash/TrueDepth-alongside-RGB each turn a dormant Canfield claim live. |
| **ARANZ US10013527B2 / US11923073B2** | Claim 1 requires transmission to a remote server, remote storage, web-based interface. | **Zero-egress is a patent-avoidance architecture, not only a privacy one.** Never ship optional cloud sync — it moves the product from categorically-outside to arguably-inside this entire claim genus. |
| **US11244456B2** (Ohio State, lesion counting) | Claims a specific classical chain: hue-space normalisation → morphological open/close → iterative thresholding → composite by pixel-intensity averaging, count-based scoring. | "Classical therefore safe" is false — this is exactly the kind of pipeline our own team would write. Maintain a do-not-implement list of patented classical operator chains. Prefer continuous area/intensity measures over lesion counts (also independently better: counts are less longitudinally sensitive). |
| **Dental Monitoring SAS v. Align**, Fed. Cir. No. 24-2270 (2026-07-07, **nonprecedential**) | §101 ineligibility affirmed for "image + deep learning device" claims (US 11,049,248, US 10,755,409). | Devalues the deep-learning half of the thicket but is nonprecedential — do not over-read; does nothing against classical-operator or hardware claims. |
| **US 12,014,484** | Named-and-unread false positive: Sandia thermographic-phosphor DIC, **temperature** measurement, wrong field entirely. | Strike from the watch list. |
| **US 10,555,697** (MIT, BioSuit lineage, skin-strain DIC) | Claim 1 requires an **applied unique surface pattern** (speckle), 3D correlation, lines-of-non-extension. | 2D DIC on unmarked skin, one camera, no LoNEs — appears outside claim 1. Downgrade risk. |
| **ZOZO EP3590373B1** | Claims a **worn apparatus** with capacitive stretch sensors, not imaging. | Partial de-escalation of the 106-hit ZOZO family alarm; only one member sampled. |
| **US8428392B1** (reference-object-with-thickness homography) | Lapsed for non-payment, **expired 2017-04-23**. | Free technology directly applicable to the in-frame reference-scale approach (§1). |
| Lapsed/expiring: **US9955910B2** (ARANZ, 2005-priority foundational wound-measurement family) | Anticipated expiry **2026-10-13** — ~6 weeks from corpus date. | Watch for the claims becoming free; note expiry-date fields are unverified against USPTO Patent Center. |
| Never-searched exposure | CPC G06T 7/33 (image registration — where the core technique actually sits), A61B 5/107, A61B 5/441, G06T 7/0012, G16H 30/40, A45D 44/005; 12 named assignees never searched (Apple, Google, Samsung, Philips, J&J, Nike, Under Armour, Volumental, Neatsy, Aetrex, Unspun, Shiseido); all non-US/EP jurisdictions (JP, KR, CN, IN, BR). | Route the full dossier to privileged patent counsel; do not circulate further. Documented knowledge of a patent is itself an element of willful/induced infringement. |

### 16c. Standards & legal instruments (non-patent)

| Instrument | Kind | Access | Verdict |
|---|---|---|---|
| ISO 20685-1:2018 / ISO 8559 | standard | paywalled, not obtained; ≤4mm linear / ≤9mm circumference max permissible mean diff via 3rd-party citation | **ADOPT** (buy it) |
| ISO 7250-1 (corrected 2025-04) | standard | paywalled | **ADOPT** (buy it; re-express, never copy text) |
| ISO/IEC 7810 ID-1 card dimensions | standard (dimension only) | freely known, 85.60×53.98mm | **ADOPT** |
| SNOMED CT body structure hierarchy | terminology licence | Affiliate licence; **extra fees for web apps/browsers** | **HOLD** |
| UBERON anatomy ontology | terminology licence | CC-BY | **ADOPT** |
| Bluetooth SIG Body Composition Service 1.0 | GATT spec | royalty-free for reading (not manufacturing) | **ADOPT** |
| EU AI Act (biometric categorisation) | regulation | applies **this month** per privacy persona | legal review before EU launch |
| Washington My Health My Data Act | regulation | Consumer Protection Act enforcement, covers exactly this use case | legal review before WA-facing launch |
| BIPA-style state biometric statutes | regulation | trigger on **derived geometry**, often exempt the source photograph | architecture consequence: deprioritising the mesh/landmark stack (§8) also defers the artefact that triggers these statutes |
| 21 CFR 878.4160, product code FXN ("Tape, Camera, Surgical") | US device regulation | Class I, only four 510(k)s ever | not the binding US constraint — see privacy-law row above for what actually bites |

---

## 17. Composed recommendations, per capability

Compositions beat single-vendor adoption everywhere in this corpus. Summarised from each
dossier's own §4:

| Capability | Best composed recommendation |
|---|---|
| Capture/scale | Device-tiered depth (iOS LiDAR / Android ARCore Depth) + known-object fallback on non-depth devices and browser + native AE/AWB/AF locks where available + Image Capture API on Chromium as the browser fallback. Re-derive scale every capture; never cache indefinitely. |
| Body | `Anny or MHR` (permissive metric prior) + `SAM 3D Body` (pose/coarse-shape init only) + `silhouette-based direct measurement regression` (BMnet-style, conditioned on user height+weight) + `Gryphon N=5 trimmed-mean` capture protocol + canonical re-posing before any cross-session comparison. |
| Face | MediaPipe Face Landmarker as the primary address space and estimator; Apple Vision/ARKit as an iOS-only cross-check; FLAME 2023 Open if a parametric fit is ever needed. |
| Skin | In-frame co-located reference patch + region-specific CCM (browser: global CCM only, honest ΔE floor ~3.5–4.1) + personalised per-user calibration fit continuously from history + reference-patch changepoint detection as an ISP-drift alarm. Native RAW/Constant-Color paths where available, never mixed within one series. |
| Hair | Frontal-hairline/part-width metric first (reuses face-anchor infra); vertex/crown withheld until an in-house validated solo-capture protocol exists. |
| Feet/posture | MediaPipe Pose Landmarker backbone + Sports2D-style monocular sagittal/frontal angles for the best friction match; treat frontal/transverse/depth-axis measurements (rib flare, torso asymmetry) as structurally unreliable from a single monocular view. |
| Segmentation | SAM 2.1 (Apache-2.0, ADOPT) + MediaPipe SelfieMulticlass for the always-on ROI mask; MobileSAM for interactive "select this patch." Budget a hand-tuned identification step per target class — the algebra generalises, segmentation never does. |
| Depth/geometry | Deprioritise the mesh stack (87.2% of questions are 2D-answerable). Open a 2.5D surface-normals workstream (display photometric stereo) instead — the largest unclaimed capability area in the corpus. |
| Registration | Unbiased within-subject template (architecture) + landmark-based global registration (Umeyama+RANSAC over MediaPipe landmarks, not descriptor-based) + M3C2-style signed-change-map-with-per-location-detection-limit as the output shape + Velsink minimal-detectable-deformation as the compiler's refusal criterion. |
| Statistics | TEM/SEM/MDC/RC formula sheet + slope power calc + Kalman local-linear-trend, all hand-rolled and validated against a `scipy`/`statsmodels` Pyodide offline harness before trusting any JS-native implementation. Cosinor MESOR for periodic covariates. |
| Compiler | Not a moat — the human-body address space and the frozen/versioned/replayable measurement contract are. Cloud LLM tool-use for authoring-time plan generation only; on-device constrained decoding (Chrome Prompt API / WebLLM+XGrammar) for the runtime path. |

---

## 18. Corpus contradictions and thin spots

Read in full at `expansion/MISSING_CATEGORIES_AND_SATURATION.md` §3 and §5; summarised for anyone
using this matrix to make a build decision:

- **Capture friction is not uniform** — front-load it (a per-subject template, once) rather than
  spending it evenly, and every unit removed from the daily loop needs a named compensating
  mechanism (in-frame reference, per-subject template, quality gating).
- **Personalisation buys stability, not accuracy** — reword any pitch that claims otherwise.
- **Unknown focal length is not the dominant longitudinal error term** — undetected protocol
  change (lens hand-off, new phone) is, and detecting it requires an image-derived changepoint on
  a stable in-frame reference, because the browser and much of Android cannot pin a lens via
  metadata alone.
- **Never quote a borrowed ICC as evidence of longitudinal sensitivity.**
- **3D is largely a distraction** — 87.2% of questions are 2D; the underserved tier is 2.5D
  surface normals, not full mesh.
- **The compiler mechanism is prior art; the address space and measurement contract are not.**
- **On-device-only forfeits the entire external evidence base** — every published body/skin
  repeatability number this corpus found came from a cloud pipeline. This product must generate
  its own numbers before making any accuracy claim.
- **Daily self-measurement is not uniformly safe** — RCT evidence (Pacanowski 2023) shows harm
  concentrated in younger/college-age women; population-average safety (Doody 2025, n=1,607) does
  not license per-user safety. Rate-limit re-measurement; never a loss-framed streak counter.
- **The product's own storage layer is currently unsafe for its own promise**: `navigator.storage.persist()`
  is never called anywhere in `src/`, and Safari's 7-day ITP wipe hits non-installed PWAs; there is
  no backup/export/recovery path anywhere in the corpus's review of `src/`. This is a data-durability
  defect, not a capability gap, and it is scored **Low saturation, product-destroying if ignored**
  in the synthesis (§5.1).
