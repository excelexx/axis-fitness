# Capability Matrix

Sections 1–18 were generated 2026-08-28 from the full `brownfield/` corpus (13 capability
dossiers, 2 competitor sweeps, 2 licence/patent audits, 1 dataset survey, 11 expansion axes
+ 6 personas + 8 gap-fill dossiers, synthesised in
`expansion/MISSING_CATEGORIES_AND_SATURATION.md`). Machine-readable companion:
[`SOURCE_CATALOG.json`](./SOURCE_CATALOG.json), which carries stable `id`s.

> **Two corrections to what this file used to claim about itself.**
>
> **It is not the same rows as `SOURCE_CATALOG.json`.** It said so until
> 2026-08-31 and it had not been true since the day it was written: the curated
> sections below hold 399 rows fixed at 2026-08-28, while the catalogue kept
> growing. The JSON is the complete record; sections 1–18 are a curated
> synthesis of a subset, with judgement in them, and are not regenerable.
> Everything added since is in **§19**, which *is* generated from the JSON and is
> checked by `probes/check-matrix-appendix.sh` — so that half can no longer
> drift silently. Two hand-maintained lists that are supposed to agree do not
> stay agreeing; this workspace has now been bitten by that three times.
>
> **Sections 12, and parts of 1 and 10, describe a product that no longer
> exists.** They evaluate browser/WASM/npm options for the React web app, which
> was archived at the `web-final` tag. `ios/` is the product. Those rows are
> kept because the reasoning is still good research — colour science, EXIF
> provenance, numerics — but **no browser or npm row describes a shipping
> dependency**, and a verdict of ADOPT in those rows means "adopt for the web
> app", which is not a thing anyone can do now.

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

<!-- BEGIN GENERATED APPENDIX — do not edit by hand; see probes/generate_matrix_appendix.py -->

## 19. Rows added 2026-08-31 (generated)

453 rows, every one resolved first-hand against a live API on 2026-08-31 — repositories through the GitHub REST API, literature through PubMed E-utilities, Crossref or arXiv. Re-check them with `probes/verify-sources-2026-08-31.sh --papers`.

**These rows carry no performance numbers.** Repository rows say `NOT MEASURED` and literature rows say the full text was not read. That is the honest state of them, and it is recorded per row rather than left for a reader to assume otherwise.

This section is generated from `SOURCE_CATALOG.json`. Edit the JSON, then re-run `probes/check-matrix-appendix.sh --write`. Hand edits here are overwritten.

### 19.body (28 rows)

| Candidate | Kind | Role | Code licence | Licence verdict | Maintained | Verdict | What it is for |
| --- | --- | --- | --- | --- | --- | --- | --- |
| [Artificial intelligence in three-dimensional total-body photography for skin cancer surveillance](https://pubmed.ncbi.nlm.nih.gov/42519779/) | paper-only | literature | — | GREEN | 2026 | **ASSESS** | AI applied to 3D total-body photography for skin-cancer surveillance. The same surveillance problem at scale. |
| [CGAL/cgal](https://github.com/CGAL/cgal) | oss-repo | offline-tooling | NOASSERTION | YELLOW | active | **ASSESS** | Computational geometry, with exact predicates. Mixed licensing, much of it GPL. Exact predicates matter when a measurement must be reproducible bit-for-bit. |
| [CMU-Perceptual-Computing-Lab/openpose](https://github.com/CMU-Perceptual-Computing-Lab/openpose) | oss-repo | prior-art | Other — LICENSE text restricts to non-commercial/research use | RED | stale | **REJECT-license** | commercial use requires a paid CMU licence |
| [DavidBoja/SMPL-Anthropometry](https://github.com/DavidBoja/SMPL-Anthropometry) | oss-repo | port-reference | MIT | GREEN | active | **TRIAL** | Measures circumferences and lengths on a posed SMPL mesh, with a defined landmark protocol. The measurement protocol is the transferable part -- it names where a circumference is… |
| [ervwalter/trendweight](https://github.com/ervwalter/trendweight) | oss-repo | offline-tooling | MIT | GREEN | active | **ADOPT-reference** | Exponentially-smoothed weight trend, following the Hacker's Diet method. The clearest small example of this product's whole thesis in a different measurand: daily weight is mostly… |
| [Expressive Body Capture: 3D Hands, Face, and Body from a Single Image](https://arxiv.org/abs/1904.05866) | paper-only | literature | — | GREEN | 2019 | **ASSESS** | SMPL-X: expressive body, face and hands from one image. The model behind most of the body repos above, and the source of their licence restrictions. |
| [Humans in 4D: Reconstructing and Tracking Humans with Transformers](https://doi.org/10.1109/iccv51070.2023.01358) | paper-only | literature | — | GREEN | 2023 | **ASSESS** | Humans in 4D: reconstruction and tracking with transformers. Current strong baseline for body recovery. |
| [HybrIK: A Hybrid Analytical-Neural Inverse Kinematics Solution for 3D Human Pose and Shape Estimation](https://doi.org/10.1109/cvpr46437.2021.00339) | paper-only | literature | — | GREEN | 2021 | **ASSESS** | HybrIK: analytical inverse kinematics bridging keypoints and mesh. The analytical step is auditable, which matters for a measurement. |
| [jeffffffli/HybrIK](https://github.com/jeffffffli/HybrIK) | oss-repo | prior-art | MIT | RED | active | **REJECT-weights-ASSESS-code** | Analytical inverse kinematics bridging 3D keypoints and mesh recovery. The analytical step is auditable in a way a regression net is not. |
| [libigl/libigl](https://github.com/libigl/libigl) | oss-repo | prior-art | GPL-3.0 | RED | active | **REJECT-license-ASSESS-reference** | Geometry-processing algorithms. GPL-3.0 -- RED for shipping. Algorithms are readable and often reimplemented. |
| [marcomusy/vedo](https://github.com/marcomusy/vedo) | oss-repo | offline-tooling | MIT | GREEN | active | **ASSESS** | Mesh analysis and visualisation. Good for eyeballing whether a measurement protocol lands where it should. |
| [mikedh/trimesh](https://github.com/mikedh/trimesh) | oss-repo | offline-tooling | MIT | GREEN | active | **ASSESS** | Mesh loading, repair and measurement in Python. Measuring a circumference on a mesh is a geometry problem, and this is where the reliable primitives are. |
| [mkocabas/VIBE](https://github.com/mkocabas/VIBE) | oss-repo | prior-art | NOASSERTION | RED | stale | **REJECT-weights-ASSESS-code** | Video inference for body pose and shape. Temporal smoothing over frames is relevant to reducing per-frame noise. |
| [Monitoring of Pigmented Skin Lesions Using 3D Whole Body Imaging](https://pubmed.ncbi.nlm.nih.gov/36893580/) | paper-only | literature | — | GREEN | 2023 | **ASSESS** | Monitoring pigmented lesions with 3D whole-body imaging. Longitudinal monitoring as a system, including the registration problem between sessions. |
| [MPI-IS/mesh](https://github.com/MPI-IS/mesh) | oss-repo | offline-tooling | NOASSERTION | YELLOW | stale | **ASSESS** | The mesh library the SMPL ecosystem is built on. Needed to run most of the body repos already catalogued. |
| [nmwsharp/polyscope](https://github.com/nmwsharp/polyscope) | oss-repo | offline-tooling | MIT | GREEN | active | **ASSESS** | Fast viewer for meshes and point clouds. Debug visualisation. |
| [open-mmlab/mmhuman3d](https://github.com/open-mmlab/mmhuman3d) | oss-repo | offline-tooling | Apache-2.0 | RED | stale | **REJECT-weights-ASSESS-code** | Human mesh recovery framework with consistent benchmarks. Its value is comparability between methods, which is hard to get otherwise. |
| [open-mmlab/mmpose](https://github.com/open-mmlab/mmpose) | oss-repo+model | port-reference | Apache-2.0 | YELLOW | stale | **HOLD** | outside the skin surface; recorded because the repo has a body capability |
| [openfoodfacts/openfoodfacts-ios](https://github.com/openfoodfacts/openfoodfacts-ios) | oss-repo | ship-ios | Apache-2.0 | GREEN | **archived** | **HOLD-abandoned** | Open food database client. ARCHIVED. Recorded because nutrition is the obvious adjacent surface and this is the open data source for it. |
| [pyvista/pyvista](https://github.com/pyvista/pyvista) | oss-repo | offline-tooling | MIT | GREEN | active | **ASSESS** | VTK with a usable interface. Same role. |
| [shubham-goel/4D-Humans](https://github.com/shubham-goel/4D-Humans) | oss-repo | prior-art | MIT | RED | active | **REJECT-weights-ASSESS-code** | Transformer-based human mesh recovery and tracking. MIT code over research-only body models -- the split this workspace warns about. |
| [Single camera multi-view anthropometric measurement of human height and mid-upper arm circumference using linear regression](https://pubmed.ncbi.nlm.nih.gov/29649306/) | paper-only | literature | — | GREEN | 2018 | **ASSESS** | Single-camera multi-view anthropometry for height and mid-upper-arm circumference. Multi-view from one camera is our capture pattern exactly. |
| [StanfordBDHG/HealthKitOnFHIR](https://github.com/StanfordBDHG/HealthKitOnFHIR) | oss-repo | ship-ios | MIT | GREEN | active | **ASSESS** | Maps HealthKit samples to FHIR resources. Relevant only if data ever needs to leave in a clinical format. |
| [StanfordSpezi/Spezi](https://github.com/StanfordSpezi/Spezi) | oss-repo | ship-ios | MIT | GREEN | active | **ASSESS** | A framework for digital-health applications. Recorded because it encodes conventions -- consent, data provenance, onboarding -- that this app improvises. |
| [StanfordSpezi/SpeziHealthKit](https://github.com/StanfordSpezi/SpeziHealthKit) | oss-repo | ship-ios | MIT | GREEN | active | **ASSESS** | Typed HealthKit access with explicit authorisation handling. Weight and body-composition history live in HealthKit and would give the Body surface a longitudinal series it does… |
| [tucan9389/PoseEstimation-CoreML](https://github.com/tucan9389/PoseEstimation-CoreML) | oss-repo | ship-ios | MIT | GREEN | stale | **HOLD** | Real-time pose estimation on iOS with Core ML. Swift; a concrete latency reference for on-device keypoints. |
| [vchoutas/smplx](https://github.com/vchoutas/smplx) | oss-repo | prior-art | NOASSERTION | RED | stale | **REJECT-weights-ASSESS-code** | SMPL-X body/face/hand model and its Python API. Model licence is research-only and explicitly not for commercial use. RED for shipping. |
| [wger-project/wger](https://github.com/wger-project/wger) | oss-repo | prior-art | AGPL-3.0 | RED | active | **REJECT-license-ASSESS-reference** | Self-hosted workout and nutrition manager. AGPL-3.0, so RED for shipping. Its exercise and measurement schema is the reusable part. |

### 19.capture (49 rows)

| Candidate | Kind | Role | Code licence | Licence verdict | Maintained | Verdict | What it is for |
| --- | --- | --- | --- | --- | --- | --- | --- |
| [albumentations-team/albumentations](https://github.com/albumentations-team/albumentations) | oss-repo | offline-tooling | MIT | GREEN | **archived** | **HOLD-abandoned** | ARCHIVED 2025-06-25 at 15.3k stars; corpus augmentation is synthetic here anyway |
| [andrewekhalel/sewar](https://github.com/andrewekhalel/sewar) | oss-repo | port-reference | MIT | GREEN | active | **ASSESS-reference** | simple, readable full-reference metrics; useful to validate a Swift port |
| [Application of Laser Level in Standardized Facial Medical Photography](https://pubmed.ncbi.nlm.nih.gov/41820613/) | paper-only | literature | — | GREEN | 2026 | **ASSESS** | Using a laser level to standardise facial medical photography. A physical, cheap answer to head-pose repeatability. Worth reading precisely because it is not a software answer --… |
| [Assessment of Quality and Utility of Patient-Taken Smartphone Photographs of Atopic Dermatitis: Clinical Survey Study](https://pubmed.ncbi.nlm.nih.gov/41592324/) | paper-only | literature | — | GREEN | 2026 | **ASSESS** | Quality and utility of patient-taken smartphone photographs in atopic dermatitis. Measures how often a photo taken by the person themselves is actually usable. That base rate is… |
| [buyizhiyou/NRVQA](https://github.com/buyizhiyou/NRVQA) | oss-repo | offline-tooling | NOASSERTION | YELLOW | stale | **ASSESS** | BRISQUE / NIQE / PIQE / DIQA in one place. Licence NOASSERTION -- read before lifting anything. |
| [chaofengc/IQA-PyTorch](https://github.com/chaofengc/IQA-PyTorch) | oss-repo+model | prior-art | Other — LICENSE text restricts to non-commercial/research use | RED | active | **REJECT-shipping-ASSESS-benchmark** | broadest NR-IQA collection but the licence forbids commercial use of the code itself |
| [clks-wzz/FAS-SGTD](https://github.com/clks-wzz/FAS-SGTD) | oss-repo | offline-tooling | MIT | GREEN | stale | **HOLD** | Spatio-temporal anti-spoofing using depth cues across frames. Multi-frame, which matches our multi-pose capture. |
| [CR-FIQA: Face Image Quality Assessment by Learning Sample Relative Classifiability](https://doi.org/10.1109/cvpr52729.2023.00565) | paper-only | literature | — | GREEN | 2023 | **ASSESS** | CR-FIQA: quality from sample relative classifiability. Third member of the SER-FIQ/MagFace family. |
| [devicekit/DeviceKit](https://github.com/devicekit/DeviceKit) | oss-repo | ship-ios | MIT | GREEN | active | **TRIAL** | Identifies the exact device model at runtime. Camera hardware differs by model, and a measurement compared across two devices is a different measurement. We do not record the… |
| [drewnoakes/metadata-extractor](https://github.com/drewnoakes/metadata-extractor) | oss-repo | offline-tooling | Apache-2.0 | GREEN | active | **ASSESS** | EXIF/XMP/maker-note extraction, Java with a well-documented tag model. The tag semantics are the reusable part; the code is not migratable to Swift. |
| [EadCat/NIQA](https://github.com/EadCat/NIQA) | oss-repo | offline-tooling | NOASSERTION | YELLOW | stale | **HOLD** | BRISQUE, NIQE, PIQE, RankIQA, MetaIQA under a common interface. Small and unmaintained since 2022-05; a reading source, not a dependency. |
| [EdwardJTL/ARKitBlurryImageProcessor](https://github.com/EdwardJTL/ARKitBlurryImageProcessor) | oss-repo | ship-ios | MIT | GREEN | stale | **ADOPT-reference** | Variance-of-Laplacian sharpness on the GPU via MPSImageLaplacian + MPSImageStatisticsMeanAndVariance. Swift, and the closest existing thing to QualityFocus. Five stars and… |
| [Face Image Quality Assessment: A Literature Survey](https://doi.org/10.1145/3507901) | paper-only | literature | — | GREEN | 2022 | **ASSESS** | A survey of face image quality assessment. The map of this area, including how these methods are evaluated -- which is where most of them are weakest. |
| [fdbtrs/CR-FIQA](https://github.com/fdbtrs/CR-FIQA) | oss-repo | port-reference | NOASSERTION | YELLOW | active | **ASSESS** | Face image quality from sample relative classifiability. Same family as SER-FIQ/MagFace; useful as a third opinion in a comparability gate. |
| [GuidoBartoli/sherloq](https://github.com/GuidoBartoli/sherloq) | oss-repo | prior-art | GPL-3.0 | RED | active | **REJECT-license-ASSESS-reference** | An image-forensics toolset: ELA, quantisation tables, noise and metadata analysis. GPL-3.0, so RED for shipping -- but the JPEG quantisation-table analysis is exactly how you tell… |
| [How well does quantitative measurements of the lip and panel ratings of the lip outcomes correlate in adults treated for unilateral cleft, lip, and palate with Skoog lip repair in childhood](https://pubmed.ncbi.nlm.nih.gov/41338051/) | paper-only | literature | — | GREEN | 2026 | **ASSESS** | Quantitative lip measurement against panel ratings of the same lips. Instrument-versus-perception, which is the gap between what we measure and what someone notices. |
| [ianare/exif-py](https://github.com/ianare/exif-py) | oss-repo | offline-tooling | BSD-3-Clause | GREEN | active | **ASSESS** | Pure-Python EXIF reader. Capture provenance -- focal length, exposure, device -- is what tells you whether two frames were comparable. |
| [idealo/image-quality-assessment](https://github.com/idealo/image-quality-assessment) | oss-repo | offline-tooling | Apache-2.0 | GREEN | **archived** | **REJECT-product-ADOPT-reference** | NIMA -- predicts a distribution of human quality ratings rather than a scalar. ARCHIVED. NIMA scores aesthetics as well as technical quality, which is the wrong target for a… |
| [idealo/imagededup](https://github.com/idealo/imagededup) | oss-repo | offline-tooling | Apache-2.0 | GREEN | active | **ASSESS** | Near-duplicate detection with hashing and CNN embeddings. Same use: a harvested pair of one photo uploaded twice would put a zero into the noise floor and shrink it. |
| [Image quality assessment: from error visibility to structural similarity](https://doi.org/10.1109/tip.2003.819861) | paper-only | literature | — | GREEN | 2004 | **ADOPT-reference** | SSIM: quality from structural similarity rather than error visibility. The reference full-reference metric; relevant when comparing a capture against the person's own prior frame. |
| [Innovative Protocol for Consistent Facial Photography in Aesthetic Surgery: A Cost-Effective Solution](https://pubmed.ncbi.nlm.nih.gov/40988661/) | paper-only | literature | — | GREEN | 2025 | **ASSESS** | A low-cost protocol for consistent facial photography in aesthetic surgery. A concrete, cheap standardisation procedure -- the kind of thing our guided capture could adopt… |
| [IrvingMeng/MagFace](https://github.com/IrvingMeng/MagFace) | oss-repo | port-reference | Apache-2.0 | GREEN | stale | **ASSESS** | Face embedding whose magnitude encodes image quality. One forward pass yields both identity and a usability scalar. Weights licence must be read separately from the Apache-2.0… |
| [JohannesBuchner/imagehash](https://github.com/JohannesBuchner/imagehash) | oss-repo | offline-tooling | BSD-2-Clause | GREEN | active | **TRIAL** | Perceptual hashes (aHash/pHash/dHash/wHash). Cheap detection of the same photograph submitted twice -- which a test-retest pair must never be. |
| [krshrimali/No-Reference-Image-Quality-Assessment-using-BRISQUE-Model](https://github.com/krshrimali/No-Reference-Image-Quality-Assessment-using-BRISQUE-Model) | oss-repo | port-reference | MIT | GREEN | stale | **HOLD** | BRISQUE in C++/OpenCV, tracking the Mittal 2012 paper. C++ port is the migratable one -- BRISQUE needs a trained SVM; check the shipped model file's provenance before trusting a… |
| [MagFace: A Universal Representation for Face Recognition and Quality Assessment](https://arxiv.org/abs/2103.06627) | paper-only | literature | — | GREEN | 2021 | **ASSESS** | MagFace: embedding magnitude as an image-quality signal. One pass gives identity and usability together. |
| [Making a “Completely Blind” Image Quality Analyzer](https://doi.org/10.1109/lsp.2012.2227726) | paper-only | literature | — | GREEN | 2013 | **ADOPT-reference** | NIQE: a completely blind quality analyser, needing no human scores. Needs no training labels, which suits a gate that must work on faces nobody rated. |
| [minivision-ai/Silent-Face-Anti-Spoofing](https://github.com/minivision-ai/Silent-Face-Anti-Spoofing) | oss-repo | offline-tooling | Apache-2.0 | GREEN | stale | **TRIAL** | Detects a printed or replayed face without asking the user to act. QualityAssessor already has a screen detector that fired on motion blur. This is the literature-backed version… |
| [MUSIQ: Multi-scale Image Quality Transformer](https://doi.org/10.1109/iccv48922.2021.00510) | paper-only | literature | — | GREEN | 2021 | **ASSESS** | MUSIQ: multi-scale image quality transformer handling native resolutions. Avoids the resize that ordinary IQA models force, which itself destroys the high-frequency content we… |
| [Netflix/vmaf](https://github.com/Netflix/vmaf) | oss-repo+model | prior-art | BSD-style (read from LICENSE; BSD+Patent per project docs, NOT CONFIRMED) | GREEN | active | **HOLD** | video-quality oriented; the skin surface scores single frames |
| [NextLevel/NextLevel](https://github.com/NextLevel/NextLevel) | oss-repo | ship-ios | MIT | GREEN | active | **ASSESS** | AVFoundation camera system with explicit exposure, focus and format control. Our capture needs deterministic exposure and focus, because auto everything is what makes two sessions… |
| [No-Reference Image Quality Assessment in the Spatial Domain](https://doi.org/10.1109/tip.2012.2214050) | paper-only | literature | — | GREEN | 2012 | **ADOPT-reference** | BRISQUE: no-reference quality from natural-scene statistics in the spatial domain. The canonical NR-IQA baseline and the one most implementations reproduce. |
| [ocampor/image-quality](https://github.com/ocampor/image-quality) | oss-repo | offline-tooling | Apache-2.0 | GREEN | stale | **ADOPT-reference** | BRISQUE and SSIM in pure Python with the reference SVM model. Useful as an oracle for a Swift reimplementation the way Tools/verify-stats.sh uses SciPy. |
| [photosynthesis-team/piq](https://github.com/photosynthesis-team/piq) | oss-repo | port-reference | Apache-2.0 | GREEN | stale | **ASSESS-reference** | BRISQUE/NIQE reference implementations for the capture-quality gate STATE.md lists as missing |
| [pterhoer/FaceImageQuality](https://github.com/pterhoer/FaceImageQuality) | oss-repo | port-reference | NOASSERTION | YELLOW | stale | **TRIAL** | SER-FIQ: face image utility from the variance of stochastic embeddings, no quality labels needed. Directly the shape of our problem -- it asks whether a face image is usable for… |
| [Quantifying Facial Distortion in Modern Digital Photography](https://pubmed.ncbi.nlm.nih.gov/37543968/) | paper-only | literature | — | GREEN | 2024 | **ASSESS** | Quantifying facial distortion introduced by ordinary digital photography. Camera-to-subject distance changes facial proportions. A selfie at arm's length and one at a metre are… |
| [Remote Monitoring of Cryosurgery Response Using a Smartphone App: Prospective Study](https://pubmed.ncbi.nlm.nih.gov/41849641/) | paper-only | literature | — | GREEN | 2026 | **ASSESS** | Remote monitoring of treatment response through a smartphone app, prospectively. Change measured over time from patient-taken photos -- our shape of problem, with an outcome. |
| [Richard Zhang et al. (2018) — The Unreasonable Effectiveness of Deep Features as a Perceptual Metric](https://arxiv.org/abs/1801.03924) | paper-only | literature | — | GREEN | 2018 | **ASSESS** | Deep features are a better perceptual distance than any pixel metric. The candidate measure for 'are these two captures too similar to be an independent reading?' — the… |
| [richzhang/PerceptualSimilarity](https://github.com/richzhang/PerceptualSimilarity) | oss-repo+model | port-reference | BSD-2-Clause | YELLOW | stale | **ASSESS-reference** | LPIPS; a perceptual distance for the duplicate-capture question, not a skin measurement |
| [ryanxingql/image-quality-assessment-toolbox](https://github.com/ryanxingql/image-quality-assessment-toolbox) | oss-repo | offline-tooling | Apache-2.0 | GREEN | **archived** | **HOLD-abandoned** | Reference implementations of common IQA metrics. ARCHIVED 2023-11. Frozen is fine for an oracle; do not adopt. |
| [shu223/ARKit-Sampler](https://github.com/shu223/ARKit-Sampler) | oss-repo | ship-ios | MIT | GREEN | stale | **ASSESS** | Same, for ARKit features. Same role. |
| [shu223/iOS-Depth-Sampler](https://github.com/shu223/iOS-Depth-Sampler) | oss-repo | ship-ios | MIT | GREEN | stale | **ASSESS** | Working samples of every iOS depth API. The fastest way to see what TrueDepth and LiDAR actually return on a device, which is otherwise doc-reading. |
| [Smartphone applications for triaging adults with skin lesions that are suspicious for melanoma](https://pubmed.ncbi.nlm.nih.gov/30521685/) | paper-only | literature | — | GREEN | 2018 | **ASSESS** | Systematic assessment of smartphone apps triaging suspicious skin lesions. A negative-leaning review of exactly our product category. |
| [The Agreement between Consumer-Driven Self-Assessment of Psoriasis Severity and Physician-Assessed Severity Based on Patient-Taken Photographs Is Weak: A Cross-Sectional Study](https://pubmed.ncbi.nlm.nih.gov/38198756/) | paper-only | literature | — | GREEN | 2024 | **ASSESS** | Agreement between consumer self-assessment of psoriasis severity and physician assessment. The self-assessment arm is our user. Quantifies how far a person's own reading drifts… |
| [TimOliver/TOCropViewController](https://github.com/TimOliver/TOCropViewController) | oss-repo | ship-ios | MIT | GREEN | active | **ASSESS** | Cropping UI. Cropping changes framing, and framing is a comparability variable. Recorded so the hazard is attached to the obvious library. |
| [titu1994/neural-image-assessment](https://github.com/titu1994/neural-image-assessment) | oss-repo | offline-tooling | MIT | GREEN | stale | **HOLD** | NIMA in Keras with published weights. Last push 2019-07. |
| [Validity and Inter-Device Reliability of an Artificial Intelligence App for Real-Time Assessment of 505 Change of Direction Tests](https://pubmed.ncbi.nlm.nih.gov/39808165/) | paper-only | literature | — | GREEN | 2025 | **ASSESS** | Validity and inter-device reliability of an AI phone app. Inter-device reliability is the number we most need and least have: two phones measuring one person is a different… |
| [WillBrennan/BlurDetection2](https://github.com/WillBrennan/BlurDetection2) | oss-repo | offline-tooling | MIT | GREEN | stale | **ASSESS** | Laplacian blur detection with a threshold sweep over a corpus. Its value is the sweep harness, not the operator: our own threshold is the number that has never been fitted to real… |
| [Yummypets/YPImagePicker](https://github.com/Yummypets/YPImagePicker) | oss-repo | ship-ios | MIT | GREEN | active | **ASSESS** | Camera and library picker with a configurable flow. Reference for the picker half of capture. |
| [ZitongYu/CDCN](https://github.com/ZitongYu/CDCN) | oss-repo | offline-tooling | NOASSERTION | YELLOW | stale | **ASSESS** | Central-difference convolution for presentation-attack detection. The method behind much of this area. Licence NOASSERTION. |

### 19.datasets-body (1 rows)

| Candidate | Kind | Role | Code licence | Licence verdict | Maintained | Verdict | What it is for |
| --- | --- | --- | --- | --- | --- | --- | --- |
| [jin-s13/COCO-WholeBody](https://github.com/jin-s13/COCO-WholeBody) | dataset | dataset | CC BY-NC 4.0 — README prose says 'Attribution 4.0' but links the by-nc deed; annotations owned by SenseTime Research | RED | stale | **REJECT-commercial** | README says 'Attribution 4.0' in prose while linking the by-nc-4.0 deed, and states research/non-commercial only; the prose cannot be relied on |

### 19.datasets-skin (2 rows)

| Candidate | Kind | Role | Code licence | Licence verdict | Maintained | Verdict | What it is for |
| --- | --- | --- | --- | --- | --- | --- | --- |
| [ImageMarkup/isic-cli](https://github.com/ImageMarkup/isic-cli) | oss-repo | offline-tooling | Apache-2.0 | GREEN | active | **ASSESS-tool-REJECT-assumption** | Apache-2.0 CLI, but the archive it downloads is per-collection licensed; the tool being GREEN says nothing about the data |
| [mattgroh/fitzpatrick17k](https://github.com/mattgroh/fitzpatrick17k) | dataset | dataset | CC BY-NC-SA 3.0 (stated in README §Licensing) | RED | active | **REJECT-commercial-ASSESS-research** | CC BY-NC-SA 3.0: non-commercial AND share-alike. The reflex choice for skin-tone-diverse data cannot be used in a paid product, and images are re-hosted from two dermatology… |

### 19.depth (12 rows)

| Candidate | Kind | Role | Code licence | Licence verdict | Maintained | Verdict | What it is for |
| --- | --- | --- | --- | --- | --- | --- | --- |
| [apple/ml-depth-pro](https://github.com/apple/ml-depth-pro) | oss-repo+model | port-reference | Apple sample-code licence (permissive redistribution; no explicit patent grant) | YELLOW | stale | **ASSESS** | metric depth from one image; TrueDepth already gives this on the devices that matter |
| [Depth Anything V2](https://arxiv.org/abs/2406.09414) | paper-only | literature | — | GREEN | 2024 | **ASSESS** | Depth Anything V2. Already adopted in the catalogue; the paper is recorded here for the training-data argument, which is the interesting part. |
| [Depth Pro: Sharp Monocular Metric Depth in Less Than a Second](https://arxiv.org/abs/2410.02073) | paper-only | literature | — | GREEN | 2024 | **ASSESS** | Depth Pro: metric monocular depth in under a second. Metric output and a latency budget that is plausible on device. |
| [DepthAnything/Depth-Anything-V2](https://github.com/DepthAnything/Depth-Anything-V2) | oss-repo+model | port-reference | Apache-2.0 | YELLOW | active | **ASSESS** | strongest open monocular depth; still relative unless the metric variant is used |
| [isl-org/MiDaS](https://github.com/isl-org/MiDaS) | oss-repo+model | port-reference | MIT | YELLOW | **archived** | **HOLD-abandoned** | ARCHIVED; relative depth only, no metric scale |
| [isl-org/Open3D](https://github.com/isl-org/Open3D) | oss-repo | offline-tooling | NOASSERTION | YELLOW | active | **ASSESS** | Point cloud and mesh processing, including ICP registration. ICP is the classical answer to aligning two depth captures of the same face. |
| [isl-org/ZoeDepth](https://github.com/isl-org/ZoeDepth) | oss-repo | port-reference | MIT | GREEN | **archived** | **HOLD-abandoned** | Metric depth by combining relative depth with metric bins. ARCHIVED 2025-05. Metric, not relative, is what a size claim needs. |
| [LiheYoung/Depth-Anything](https://github.com/LiheYoung/Depth-Anything) | oss-repo | port-reference | Apache-2.0 | GREEN | stale | **ASSESS** | V1 of the model whose V2 is already catalogued. Kept for the V1/V2 comparison, not as a separate adoption. |
| [NVlabs/instant-ngp](https://github.com/NVlabs/instant-ngp) | oss-repo | prior-art | Other — LICENSE text restricts to non-commercial/research use | RED | active | **REJECT-license** | non-commercial; also multi-view, which the capture flow is not |
| [PointCloudLibrary/pcl](https://github.com/PointCloudLibrary/pcl) | oss-repo | offline-tooling | NOASSERTION | YELLOW | active | **ASSESS** | The large classical point-cloud library. Same role, heavier, C++. |
| [prs-eth/Marigold](https://github.com/prs-eth/Marigold) | oss-repo | port-reference | Apache-2.0 | GREEN | active | **ASSESS** | Monocular depth by repurposing a diffusion image prior. Strong detail, slow; an offline reference rather than an on-device path. |
| [Repurposing Diffusion-Based Image Generators for Monocular Depth Estimation](https://doi.org/10.1109/cvpr52733.2024.00907) | paper-only | literature | — | GREEN | 2024 | **ASSESS** | Marigold: diffusion priors repurposed for monocular depth. High detail, high cost; an offline reference. |

### 19.face (42 rows)

| Candidate | Kind | Role | Code licence | Licence verdict | Maintained | Verdict | What it is for |
| --- | --- | --- | --- | --- | --- | --- | --- |
| [1adrianb/face-alignment](https://github.com/1adrianb/face-alignment) | oss-repo+model | port-reference | BSD-3-Clause | YELLOW | active | **REJECT-worse-than-OS-primitive** | Vision's landmark request already ships, is free, and needs no weights |
| [3D Gaussian Splatting vs. 2D Photogrammetry and Direct Anthropometry for Facial Measurements](https://pubmed.ncbi.nlm.nih.gov/41859786/) | paper-only | literature | — | GREEN | 2026 | **ASSESS** | 3D Gaussian splatting against 2D photogrammetry and direct anthropometry for facial measurement. A three-way comparison including the physical ruler, which is the only real ground… |
| [610265158/face_landmark](https://github.com/610265158/face_landmark) | oss-repo | port-reference | Apache-2.0 | GREEN | stale | **ASSESS** | Practical landmark detector with training and export scripts. Apache-2.0. |
| [610265158/Peppa_Pig_Face_Landmark](https://github.com/610265158/Peppa_Pig_Face_Landmark) | oss-repo | port-reference | Apache-2.0 | GREEN | stale | **ASSESS** | Landmark + pose pipeline aimed at real-time use. Apache-2.0; includes a tracking-stabilised mode, relevant to frame-to-frame jitter. |
| [A quantitative three-dimensional assessment of soft tissue facial asymmetry of cleft lip and palate adult patients](https://pubmed.ncbi.nlm.nih.gov/14501340/) | paper-only | literature | — | GREEN | 2003 | **ASSESS** | Quantitative 3D assessment of soft-tissue facial asymmetry. Same, with an explicit measurement protocol. |
| [ageitgey/face_recognition](https://github.com/ageitgey/face_recognition) | oss-repo | port-reference | MIT | GREEN | active | **ASSESS** | dlib face embeddings behind a simple API. Identity continuity: confirming a new capture is the same person as the history it is compared against. We do not check this today. |
| [ascust/3DMM-Fitting-Pytorch](https://github.com/ascust/3DMM-Fitting-Pytorch) | oss-repo | port-reference | NOASSERTION | YELLOW | stale | **ASSESS** | 3DMM fitting to a single image or a multi-view set. Multi-view fitting maps onto our three-pose capture. |
| [cleardusk/3DDFA_V2](https://github.com/cleardusk/3DDFA_V2) | oss-repo+model | port-reference | MIT | YELLOW | stale | **ASSESS** | fast dense 3DMM fit; only useful if pose normalisation is added |
| [cunjian/pytorch_face_landmark](https://github.com/cunjian/pytorch_face_landmark) | oss-repo | port-reference | NOASSERTION | YELLOW | stale | **HOLD** | Several lightweight landmark models with CPU benchmarks and ONNX export. Export path is what makes it usable on iOS. |
| [davisking/dlib](https://github.com/davisking/dlib) | oss-repo | port-reference | BSL-1.0 | GREEN | active | **ASSESS** | Landmarks, embeddings, and classical CV in C++ under the Boost licence. BSL-1.0 is genuinely permissive and the C++ is portable to iOS. The 68-point predictor's own model file has… |
| [deepinsight/insightface](https://github.com/deepinsight/insightface) | oss-repo+model | prior-art | MIT for code (README §License: 'no limitation for both academic and commercial usage') | RED | active | **REJECT-weights-ASSESS-code** | canonical split-licence trap: README states code is MIT with no commercial limitation, and in the same section restricts every published model to non-commercial research |
| [EMOCA: Emotion Driven Monocular Face Capture and Animation](https://arxiv.org/abs/2204.11312) | paper-only | literature | — | GREEN | 2022 | **ASSESS** | EMOCA: expression-aware monocular capture. Relevant as a confound model: expression differences between sessions are not change. |
| [Evaluation of reproducibility and reliability of 3D soft tissue analysis using 3D stereophotogrammetry](https://pubmed.ncbi.nlm.nih.gov/19167191/) | paper-only | literature | — | GREEN | 2009 | **ASSESS** | Reproducibility and reliability of 3D soft-tissue facial analysis. Landmark identification error is the floor under every derived facial measure. This quantifies it for a… |
| [FacePerceiver/facer](https://github.com/FacePerceiver/facer) | oss-repo | port-reference | MIT | GREEN | active | **ASSESS** | Detection, alignment, parsing and attributes behind one API. Convenient for building a comparison oracle offline. |
| [hhj1897/face_alignment](https://github.com/hhj1897/face_alignment) | oss-repo | port-reference | MIT | GREEN | stale | **ASSESS** | iBUG's 2D/3D alignment with published models. Small but from the group behind the 300-W annotations our landmark conventions descend from. |
| [hhj1897/face_parsing](https://github.com/hhj1897/face_parsing) | oss-repo | port-reference | MIT | GREEN | stale | **HOLD** | Face part segmentation with published weights. A second opinion on SkinRegions boundaries. |
| [ibug-group/face_detection](https://github.com/ibug-group/face_detection) | oss-repo | port-reference | MIT | GREEN | stale | **ASSESS** | RetinaFace/S3FD detectors under one API. Detection is upstream of everything; a missed face is a refused scan. |
| [jhb86253817/PIPNet](https://github.com/jhb86253817/PIPNet) | oss-repo | port-reference | MIT | GREEN | stale | **ASSESS** | Heatmap-free landmark regression, fast on CPU. MIT and self-contained; a realistic candidate if Vision's landmarks are ever not enough. |
| [MarekKowalski/DeepAlignmentNetwork](https://github.com/MarekKowalski/DeepAlignmentNetwork) | oss-repo | port-reference | MIT | GREEN | stale | **ASSESS** | Cascaded alignment refining a landmark estimate over stages. Historical but clearly written. |
| [natanielruiz/deep-head-pose](https://github.com/natanielruiz/deep-head-pose) | oss-repo | port-reference | NOASSERTION | YELLOW | stale | **ASSESS** | Head pose by binned classification plus regression. Same motivation; widely reproduced baseline. |
| [patrikhuber/eos](https://github.com/patrikhuber/eos) | oss-repo | port-reference | Apache-2.0 | YELLOW | stale | **ASSESS** | the only C++ 3DMM fitter here that could realistically link into iOS |
| [Pixel-in-Pixel Net: Towards Efficient Facial Landmark Detection in the Wild](https://doi.org/10.1007/s11263-021-01521-4) | paper-only | literature | — | GREEN | 2021 | **ASSESS** | Pixel-in-Pixel Net: efficient landmark detection in the wild. Heatmap-free and fast enough to be plausible on device. |
| [polarisZhao/PFLD-pytorch](https://github.com/polarisZhao/PFLD-pytorch) | oss-repo | port-reference | NOASSERTION | YELLOW | stale | **HOLD** | PFLD, designed for mobile; predicts an auxiliary head-pose branch. The auxiliary branch is the interesting part -- it is the yaw/roll estimate our quality gate needs and had wrong. |
| [protossw512/AdaptiveWingLoss](https://github.com/protossw512/AdaptiveWingLoss) | oss-repo | port-reference | Apache-2.0 | GREEN | stale | **ASSESS** | Adaptive Wing loss for heatmap landmark regression. A loss, not a product -- the reason to read it is landmark precision, which sets the floor on every geometric measure we derive. |
| [radekd91/emoca](https://github.com/radekd91/emoca) | oss-repo | prior-art | NOASSERTION | RED | stale | **REJECT-weights-ASSESS-code** | Expression-aware monocular face capture. Relevant inverted: expression is the confound that makes two sessions incomparable. |
| [Rubikplayer/flame-fitting](https://github.com/Rubikplayer/flame-fitting) | oss-repo | prior-art | NOASSERTION | RED | stale | **REJECT-weights-ASSESS-code** | Fits the FLAME head model to scans or landmarks. FLAME model weights are research-only and separately licensed. RED for shipping. |
| [serengil/deepface](https://github.com/serengil/deepface) | oss-repo | prior-art | MIT | GREEN | active | **REJECT** | identity recognition, not measurement; wrong problem and an egress/privacy liability |
| [sicxu/Deep3DFaceRecon_pytorch](https://github.com/sicxu/Deep3DFaceRecon_pytorch) | oss-repo+model | port-reference | MIT | RED | stale | **HOLD** | MIT code but the 3DMM basis is not in the repo and is the licence-bearing part |
| [Spatially-dense 3D facial asymmetry assessment in both typical and disordered growth](https://pubmed.ncbi.nlm.nih.gov/21740426/) | paper-only | literature | — | GREEN | 2011 | **ASSESS** | Spatially dense 3D facial asymmetry assessment in typical and disordered growth. Establishes that healthy faces are measurably asymmetric, which is the baseline any left-right… |
| [TadasBaltrusaitis/OpenFace](https://github.com/TadasBaltrusaitis/OpenFace) | oss-repo | prior-art | Other — LICENSE text restricts to non-commercial/research use | RED | stale | **REJECT-license** | explicitly non-commercial in LICENSE text; academic use only |
| [ternaus/retinaface](https://github.com/ternaus/retinaface) | oss-repo+model | port-reference | MIT | YELLOW | stale | **REJECT-worse-than-OS-primitive** | same: Vision detects faces on device |
| [thohemp/6DRepNet](https://github.com/thohemp/6DRepNet) | oss-repo | port-reference | MIT | GREEN | stale | **TRIAL** | 6D rotation-representation head pose, avoiding Euler discontinuities. The rotation representation is the lesson: Euler angles are where our roll bug lived. |
| [Three-Dimensional Morphometric Trajectories Following Lip Lift With or Without Fat Grafting in Facial Feminization Patients](https://pubmed.ncbi.nlm.nih.gov/42445689/) | paper-only | literature | — | GREEN | 2026 | **ASSESS** | 3D morphometric trajectories after a lip procedure, followed over time. A published example of the longitudinal trajectory shape we want to draw. |
| [Three-dimensional video analysis of the paralyzed face reanimated by cross-face nerve grafting and free gracilis muscle transplantation: quantification of the functional outcome](https://pubmed.ncbi.nlm.nih.gov/19050523/) | paper-only | literature | — | GREEN | 2008 | **ASSESS** | 3D video analysis of facial movement in a paralysed and reanimated face. Longitudinal facial change measured over a treatment course. |
| [Towards Metrical Reconstruction of Human Faces](https://arxiv.org/abs/2204.06607) | paper-only | literature | — | GREEN | 2022 | **ASSESS** | MICA: metrical face reconstruction, in real millimetres. Metric scale is what turns a pixel difference into a claim about a face. |
| [Validation of Consumer-Grade 3D Scanners for Clinical Facial Reconstruction: Comparison with a Professional Structured-Light Reference System](https://pubmed.ncbi.nlm.nih.gov/42649830/) | paper-only | literature | — | GREEN | 2026 | **ASSESS** | Validation of consumer-grade 3D scanners for facial reconstruction against a reference. Tells us what consumer hardware actually achieves, as opposed to what it claims. |
| [vitoralbiero/img2pose](https://github.com/vitoralbiero/img2pose) | oss-repo | port-reference | NOASSERTION | YELLOW | stale | **TRIAL** | Direct 6DoF face pose without landmarks. Pose without landmarks is the right shape for a gate: our doubled-roll and nose-tip-yaw defects both came from deriving pose from landmark… |
| [yfeng95/DECA](https://github.com/yfeng95/DECA) | oss-repo+model | prior-art | Other — LICENSE text restricts to non-commercial/research use | RED | stale | **REJECT-license** | verified: LICENSE restricts to non-commercial research (code and weights) SUPERSEDES the earlier unverified entry (which recorded licence 'non-commercial research', no URL and no… |
| [yfeng95/PIXIE](https://github.com/yfeng95/PIXIE) | oss-repo | prior-art | NOASSERTION | RED | stale | **REJECT-weights-ASSESS-code** | Whole-body reconstruction with a face-aware moderator. SMPL-X terms apply; research-only. |
| [yfeng95/PRNet](https://github.com/yfeng95/PRNet) | oss-repo | port-reference | MIT | GREEN | stale | **HOLD** | Joint 3D reconstruction and dense alignment via a UV position map. A dense correspondence across sessions is what a same-region comparison actually needs. |
| [Zielon/MICA](https://github.com/Zielon/MICA) | oss-repo | prior-art | NOASSERTION | RED | active | **REJECT-weights-ASSESS-code** | Metrical -- actual-scale -- face reconstruction from one image. Metric scale is the missing ingredient in turning a pixel change into a millimetre change. Model terms are… |
| [zllrunning/face-parsing.PyTorch](https://github.com/zllrunning/face-parsing.PyTorch) | oss-repo+model | port-reference | MIT | YELLOW | stale | **ASSESS** | 19-class face parsing would replace the hand-built SkinRegions polygons; weights unverified |

### 19.feet/posture (2 rows)

| Candidate | Kind | Role | Code licence | Licence verdict | Maintained | Verdict | What it is for |
| --- | --- | --- | --- | --- | --- | --- | --- |
| [Manual and Visual Assessment of Foot Type and Posture Correlate Poorly With Radiographic Assessment: A Cross-Sectional Study](https://pubmed.ncbi.nlm.nih.gov/42027406/) | paper-only | literature | — | GREEN | 2026 | **ASSESS** | Manual and visual foot posture assessment correlates poorly with radiographic measurement. Visual assessment of a body property disagreeing with the instrument -- the exact error… |
| [Utilization of artificial intelligence in the diagnosis of pes planus and pes cavus with a smartphone camera](https://pubmed.ncbi.nlm.nih.gov/39744730/) | paper-only | literature | — | GREEN | 2024 | **ASSESS** | AI diagnosis of pes planus and pes cavus from a smartphone. A phone-camera foot measurement with a reported accuracy. |

### 19.hair (2 rows)

| Candidate | Kind | Role | Code licence | Licence verdict | Maintained | Verdict | What it is for |
| --- | --- | --- | --- | --- | --- | --- | --- |
| [Automated measurement of hair density and projected apparent width via deep learning-based phototrichogram analysis](https://pubmed.ncbi.nlm.nih.gov/42509711/) | paper-only | literature | — | GREEN | 2026 | **ASSESS** | Automated hair density and apparent width measurement by deep learning. The automated counterpart, recent. |
| [Contrast enhanced phototrichogram pinpoints scalp hair changes in androgen sensitive areas of male androgenetic alopecia](https://pubmed.ncbi.nlm.nih.gov/12060475/) | paper-only | literature | — | GREEN | 2002 | **ASSESS** | Contrast-enhanced phototrichogram detecting scalp hair change. Hair is a catalogued capability with thin evidence; this is the reference method for measuring density change over… |

### 19.infra-runtime (126 rows)

| Candidate | Kind | Role | Code licence | Licence verdict | Maintained | Verdict | What it is for |
| --- | --- | --- | --- | --- | --- | --- | --- |
| [1024jp/GzipSwift](https://github.com/1024jp/GzipSwift) | oss-repo | ship-ios | MIT | GREEN | active | **ASSESS** | zlib wrapper for Swift Data. Cheaper than zip if only compression is wanted. |
| [airbnb/lottie-ios](https://github.com/airbnb/lottie-ios) | oss-repo | ship-ios | Apache-2.0 | GREEN | active | **ASSESS** | Vector animation playback. Capture guidance is the one place an animation would beat a sentence. |
| [alibaba/MNN](https://github.com/alibaba/MNN) | oss-repo | port-reference | Apache-2.0 | GREEN | active | **ASSESS** | Mobile inference engine with a Metal backend. Same role as ncnn. |
| [apple/coremltools](https://github.com/apple/coremltools) | oss-repo | offline-tooling | BSD-3-Clause | GREEN | active | **ADOPT** | the only supported path from a trained net to a .mlpackage; already the implied target for SkinWeights |
| [apple/ml-ane-transformers](https://github.com/apple/ml-ane-transformers) | oss-repo | port-reference | Apple sample-code licence (permissive redistribution; no explicit patent grant) | YELLOW | stale | **ASSESS** | Apple sample-code licence (permissive redistribution, no explicit patent grant); the ANE-shaped attention tricks matter only if a transformer is ever run on device |
| [apple/ml-fastvit](https://github.com/apple/ml-fastvit) | oss-repo | port-reference | NOASSERTION | YELLOW | stale | **ASSESS** | Hybrid vision transformer designed for mobile latency, with Core ML export. Apple's own licence, not OSI -- read it. The Core ML export path is the point. |
| [apple/ml-mobileclip](https://github.com/apple/ml-mobileclip) | oss-repo | port-reference | NOASSERTION | YELLOW | active | **ASSESS** | Fast image-text models with published Core ML variants. Relevant only if we ever want text-conditioned retrieval; catalogued for the export tooling. |
| [apple/ml-mobileone](https://github.com/apple/ml-mobileone) | oss-repo | ship-ios | NOASSERTION | YELLOW | stale | **HOLD** | Backbone designed around real iPhone latency rather than FLOPs. Swift sample included. Measuring latency on device rather than in theory is the transferable habit. |
| [apple/swift-algorithms](https://github.com/apple/swift-algorithms) | oss-repo | ship-ios | Apache-2.0 | GREEN | active | **TRIAL** | chunked/windows would simplify SkinRaster tiling |
| [apple/swift-argument-parser](https://github.com/apple/swift-argument-parser) | oss-repo | ship-ios | Apache-2.0 | GREEN | active | **ADOPT** | Argument parsing for Swift command-line tools. Our Tools/*.swift harnesses parse argv by hand today. |
| [apple/swift-async-algorithms](https://github.com/apple/swift-async-algorithms) | oss-repo | ship-ios | Apache-2.0 | GREEN | active | **ASSESS** | Async sequence operators. Relevant to the capture pipeline's frame handling. |
| [apple/swift-atomics](https://github.com/apple/swift-atomics) | oss-repo | ship-ios | Apache-2.0 | GREEN | active | **ASSESS** | Atomic operations. Low-level; recorded for completeness. |
| [apple/swift-collections](https://github.com/apple/swift-collections) | oss-repo | ship-ios | Apache-2.0 | GREEN | active | **ADOPT** | Deque, OrderedSet, OrderedDictionary and friends. OrderedDictionary would tidy several ad-hoc keyed structures in the measurement layer. |
| [apple/swift-crypto](https://github.com/apple/swift-crypto) | oss-repo | port-reference | Apache-2.0 | GREEN | active | **ASSESS** | CryptoKit's API on non-Apple platforms. Our SHA-256 use is satisfied by CryptoKit on device; this matters only if a gate ever needs the same hash off-device -- which… |
| [apple/swift-log](https://github.com/apple/swift-log) | oss-repo | ship-ios | Apache-2.0 | GREEN | active | **TRIAL** | Logging API with pluggable backends. SECURITY.md forbids logging a token, key or account identifier. A structured logger with redaction is how that becomes enforceable rather than… |
| [apple/swift-metrics](https://github.com/apple/swift-metrics) | oss-repo | ship-ios | Apache-2.0 | GREEN | active | **ASSESS** | Metrics API. Only if telemetry is ever wanted; see the privacy hazard above. |
| [apple/swift-nio](https://github.com/apple/swift-nio) | oss-repo | ship-ios | Apache-2.0 | GREEN | active | **ASSESS** | Event-driven network application framework. Underlies the above; not an app dependency. |
| [apple/swift-numerics](https://github.com/apple/swift-numerics) | oss-repo | ship-ios | Apache-2.0 | GREEN | active | **TRIAL** | would replace hand-rolled math in Skin/*; adds a SwiftPM dep to a target that currently has none |
| [apple/swift-protobuf](https://github.com/apple/swift-protobuf) | oss-repo | ship-ios | Apache-2.0 | GREEN | active | **ASSESS** | Protocol buffers for Swift. A versioned binary format for the vault. Recorded because forward compatibility is already a stated contract here and protobuf's answer to it is the… |
| [apple/swift-system](https://github.com/apple/swift-system) | oss-repo | ship-ios | Apache-2.0 | GREEN | active | **ASSESS** | Typed system-call interfaces. Relevant to file protection flags on the vault, which are currently set through Foundation. |
| [argmaxinc/argmax-oss-swift](https://github.com/argmaxinc/argmax-oss-swift) | oss-repo | ship-ios | MIT | GREEN | active | **ASSESS** | On-device inference components in Swift for Apple silicon. Same direction, Swift-native. |
| [BradLarson/GPUImage2](https://github.com/BradLarson/GPUImage2) | oss-repo | ship-ios | BSD-3-Clause | GREEN | stale | **ASSESS** | GPU image processing pipeline in Swift. The filter implementations are a reference for writing our own Metal kernels. |
| [BradLarson/GPUImage3](https://github.com/BradLarson/GPUImage3) | oss-repo | ship-ios | BSD-3-Clause | GREEN | stale | **ASSESS** | The Metal-based successor. Last push 2024-07; treat as reference. |
| [cashapp/AccessibilitySnapshot](https://github.com/cashapp/AccessibilitySnapshot) | oss-repo | ship-ios | Apache-2.0 | GREEN | active | **TRIAL** | Snapshot tests of VoiceOver output for a view. CLAUDE.md says accessibility is not a later pass and names descriptive VoiceOver labels as the standard. This is how that standard… |
| [ChartsOrg/Charts](https://github.com/ChartsOrg/Charts) | oss-repo | ship-ios | Apache-2.0 | GREEN | active | **REJECT-worse-than-OS-primitive** | The long-standing iOS charting library. Swift Charts covers our needs on iOS 16+; recorded so the choice is documented. |
| [CoreOffice/CoreXLSX](https://github.com/CoreOffice/CoreXLSX) | oss-repo | ship-ios | Apache-2.0 | GREEN | stale | **ASSESS** | Reads and writes xlsx. Heavier than CSV and rarely worth it; recorded so the comparison is not re-derived. |
| [cpisciotta/xcbeautify](https://github.com/cpisciotta/xcbeautify) | oss-repo | ship-ios | MIT | GREEN | active | **TRIAL** | Formats xcodebuild output. make verify's output is currently raw xcodebuild; the failures we care about are hard to find in it. |
| [cszn/KAIR](https://github.com/cszn/KAIR) | oss-repo | offline-tooling | MIT | GREEN | stale | **ASSESS** | Training/testing framework for restoration models. Reference implementations of denoisers used as preprocessing elsewhere. |
| [davedelong/time](https://github.com/davedelong/time) | oss-repo | ship-ios | MIT | GREEN | active | **TRIAL** | Calendar arithmetic with types that make time-zone errors unrepresentable. Directly relevant: reference epochs, capture intervals and 'same time of day' comparisons are all… |
| [DINOv2: Learning Robust Visual Features without Supervision](https://arxiv.org/abs/2304.07193) | paper-only | literature | — | GREEN | 2023 | **ASSESS** | DINOv2: self-supervised features that transfer without fine-tuning. A frozen backbone usable as a same-region descriptor without any labelled skin data. |
| [evgenyneu/keychain-swift](https://github.com/evgenyneu/keychain-swift) | oss-repo | ship-ios | MIT | GREEN | stale | **ASSESS** | A smaller keychain wrapper. The lighter alternative. |
| [facebookresearch/pytorch3d](https://github.com/facebookresearch/pytorch3d) | oss-repo | offline-tooling | NOASSERTION | YELLOW | active | **ASSESS** | Differentiable 3D operators. Needed by most mesh-fitting work above. |
| [fastlane/fastlane](https://github.com/fastlane/fastlane) | oss-repo | offline-tooling | MIT | GREEN | active | **ASSESS** | Build, sign and release automation. There is no CI here. If that ever changes this is the usual first step. |
| [FastViT: A Fast Hybrid Vision Transformer using Structural Reparameterization](https://doi.org/10.1109/iccv51070.2023.00532) | paper-only | literature | — | GREEN | 2023 | **ASSESS** | FastViT: hybrid vision transformer with structural reparameterisation. Designed against measured mobile latency rather than FLOPs. |
| [firebase/firebase-ios-sdk](https://github.com/firebase/firebase-ios-sdk) | oss-repo | offline-tooling | Apache-2.0 | GREEN | active | **ASSESS** | The SDK the app is written against but not configured for. docs/FIREBASE_SETUP.md covers this; the row records the actual dependency and its Apache-2.0 licence. |
| [Flight-School/AnyCodable](https://github.com/Flight-School/AnyCodable) | oss-repo | ship-ios | MIT | GREEN | **archived** | **HOLD-abandoned** | Type-erased Codable for heterogeneous JSON. ARCHIVED. AccountStoreData already solves the same problem with its own PreservedJSONValue; this is the prior art for that decision. |
| [getsentry/sentry-cocoa](https://github.com/getsentry/sentry-cocoa) | oss-repo | ship-ios | MIT | GREEN | active | **HOLD-legal-review** | Crash and error reporting. Catalogued with a hazard: this app holds intimate photographs, and a crash reporter that captures a screenshot or a view hierarchy would exfiltrate… |
| [gonzalezreal/swift-markdown-ui](https://github.com/gonzalezreal/swift-markdown-ui) | oss-repo | ship-ios | MIT | GREEN | active | **ASSESS** | Renders Markdown in SwiftUI. Relevant to long-form explanation screens like the refusal list. |
| [google-ai-edge/LiteRT](https://github.com/google-ai-edge/LiteRT) | oss-repo | ship-ios | Apache-2.0 | YELLOW | active | **HOLD** | Google's TFLite successor; Core ML is the native path on the only platform shipped |
| [google/differential-privacy](https://github.com/google/differential-privacy) | oss-repo | offline-tooling | Apache-2.0 | GREEN | active | **ASSESS** | Differentially private aggregation primitives. Only relevant if aggregate statistics ever leave the device. THREAT_MODEL.md's position is that they do not, so this is catalogued… |
| [google/GoogleSignIn-iOS](https://github.com/google/GoogleSignIn-iOS) | oss-repo | ship-ios | Apache-2.0 | GREEN | active | **ASSESS** | Google sign-in. The other half of the auth path that MockAuthenticationService stands in for. |
| [groue/GRDB.swift](https://github.com/groue/GRDB.swift) | oss-repo | ship-ios | MIT | GREEN | active | **ASSESS** | SQLite with a typed Swift interface and migrations. The vault is one JSON blob rewritten whole. That is fine at current size and will not stay fine; this is the usual next step,… |
| [hollance/CoreMLHelpers](https://github.com/hollance/CoreMLHelpers) | oss-repo | ship-ios | MIT | GREEN | stale | **ASSESS** | small MLMultiArray conveniences; vendor-in rather than depend, the repo is a personal project |
| [huggingface/pytorch-image-models](https://github.com/huggingface/pytorch-image-models) | oss-repo | offline-tooling | Apache-2.0 | GREEN | active | **ASSESS** | timm: a very large collection of vision backbones with consistent training and benchmarks. Consistent benchmarking is the value; picking a backbone from a paper's own numbers is… |
| [huggingface/swift-transformers](https://github.com/huggingface/swift-transformers) | oss-repo | ship-ios | Apache-2.0 | YELLOW | active | **HOLD** | tokeniser/generation stack; nothing in the skin surface needs an LM on device |
| [hyperoslo/Cache](https://github.com/hyperoslo/Cache) | oss-repo | ship-ios | NOASSERTION | YELLOW | active | **ASSESS** | Typed memory and disk caching. Relevant to photo thumbnails on the Today tracker. |
| [imageio/imageio](https://github.com/imageio/imageio) | oss-repo | offline-tooling | BSD-2-Clause | GREEN | active | **ASSESS** | fixture IO for offline validation |
| [imazen/imageflow](https://github.com/imazen/imageflow) | oss-repo | prior-art | AGPL-3.0 | RED | active | **REJECT-license-ASSESS-reference** | Correctness-focused image processing server. AGPL-3.0 -- RED for shipping. Its documentation of resampling errors in common libraries is the reason to keep it. |
| [iwill/generic-json-swift](https://github.com/iwill/generic-json-swift) | oss-repo | ship-ios | MIT | GREEN | stale | **HOLD** | A JSON value type for Codable. Same prior art, still maintained-ish. |
| [john-rocky/CoreML-Models](https://github.com/john-rocky/CoreML-Models) | oss-repo | ship-ios | NOASSERTION | YELLOW | active | **ASSESS** | A large index of converted Core ML models with usage snippets. Index, not a library; each model carries its own licence and most are research-only. |
| [JohnSundell/Files](https://github.com/JohnSundell/Files) | oss-repo | ship-ios | MIT | GREEN | active | **ASSESS** | Ergonomic filesystem access. The vault's snapshot ring is filesystem code and its failures are filesystem failures. |
| [jpsim/SourceKitten](https://github.com/jpsim/SourceKitten) | oss-repo | ship-ios | MIT | GREEN | active | **TRIAL** | SourceKit as a command-line tool producing JSON. Same motivation, lower effort than swift-syntax for a shell gate. |
| [kean/Nuke](https://github.com/kean/Nuke) | oss-repo | ship-ios | MIT | GREEN | active | **ASSESS** | Image loading and caching with a documented performance story. Photo thumbnails on the Today tracker are the use. |
| [kishikawakatsumi/KeychainAccess](https://github.com/kishikawakatsumi/KeychainAccess) | oss-repo | ship-ios | MIT | GREEN | stale | **ASSESS** | Keychain wrapper with explicit accessibility and access-control options. The credential tests already showed that entitlements and keychain behaviour are easy to get wrong; this… |
| [kornia/kornia](https://github.com/kornia/kornia) | oss-repo | port-reference | Apache-2.0 | GREEN | active | **ASSESS-reference** | differentiable CV ops; useful if any filter is ever learned |
| [kornia/kornia-rs](https://github.com/kornia/kornia-rs) | oss-repo | port-reference | Apache-2.0 | GREEN | active | **ASSESS** | Low-level image ops in Rust with an emphasis on correctness. Rust, so not directly linkable, but the op semantics are precisely documented. |
| [krzysztofzablocki/Sourcery](https://github.com/krzysztofzablocki/Sourcery) | oss-repo | ship-ios | MIT | GREEN | active | **ASSESS** | Swift code generation from templates over parsed source. QuestionCatalogue.generated.swift-style generation with a maintained engine behind it. |
| [krzyzanowskim/CryptoSwift](https://github.com/krzyzanowskim/CryptoSwift) | oss-repo | ship-ios | NOASSERTION | YELLOW | active | **REJECT-worse-than-OS-primitive** | Cryptographic primitives in pure Swift. CryptoKit already covers our SHA-256 use; catalogued so the comparison is recorded rather than re-derived. |
| [libjpeg-turbo/libjpeg-turbo](https://github.com/libjpeg-turbo/libjpeg-turbo) | oss-repo | port-reference | NOASSERTION | YELLOW | active | **ASSESS** | SIMD JPEG codec. JPEG recompression between sessions is a silent source of texture differences; this is where the quantisation behaviour is defined. |
| [libvips/libvips](https://github.com/libvips/libvips) | oss-repo | prior-art | LGPL-2.1 | YELLOW | active | **REJECT-license-for-static-link** | LGPL-2.1 — dynamic linking only, which an App Store binary makes awkward |
| [Lightning-AI/pytorch-lightning](https://github.com/Lightning-AI/pytorch-lightning) | oss-repo | offline-tooling | Apache-2.0 | GREEN | active | **HOLD** | the trainer here is Swift and deterministic; a training framework buys nothing |
| [mac-cain13/R.swift](https://github.com/mac-cain13/R.swift) | oss-repo | ship-ios | MIT | GREEN | active | **ASSESS** | Same idea, different generator. Recorded as the alternative. |
| [marmelroy/Zip](https://github.com/marmelroy/Zip) | oss-repo | ship-ios | MIT | GREEN | stale | **ASSESS** | Zip archives in Swift. Alternative to ZIPFoundation for the vault export. |
| [matomo-org/matomo-sdk-ios](https://github.com/matomo-org/matomo-sdk-ios) | oss-repo | ship-ios | MIT | GREEN | active | **HOLD-legal-review** | Self-hosted analytics. The least-bad of the three if any analytics is ever wanted, because the data need not leave infrastructure we control. |
| [microsoft/onnxruntime](https://github.com/microsoft/onnxruntime) | oss-repo | ship-ios | MIT | YELLOW | active | **ASSESS** | portable fallback if a model must run identically on iOS and a server |
| [ml-explore/mlx](https://github.com/ml-explore/mlx) | oss-repo | port-reference | MIT | GREEN | active | **ASSESS** | Array framework for Apple silicon with a unified-memory design. MIT. |
| [ml-explore/mlx-swift](https://github.com/ml-explore/mlx-swift) | oss-repo | port-reference | MIT | GREEN | active | **ASSESS** | Swift API for MLX. The realistic route to on-device training or fine-tuning in Swift rather than Python. |
| [ml-explore/mlx-swift-examples](https://github.com/ml-explore/mlx-swift-examples) | oss-repo | ship-ios | MIT | GREEN | active | **ASSESS** | Working Swift examples including model loading on iOS. Fastest way to judge feasibility. |
| [nalexn/ViewInspector](https://github.com/nalexn/ViewInspector) | oss-repo | ship-ios | MIT | GREEN | active | **TRIAL** | Runtime inspection of SwiftUI view hierarchies from XCTest. check-surfaces-ui.sh proves a screen typechecks and check-reachable-ui.sh proves something constructs it. Neither… |
| [nicklockwood/SwiftFormat](https://github.com/nicklockwood/SwiftFormat) | oss-repo | ship-ios | MIT | GREEN | active | **ASSESS** | Swift formatter. Companion to the above. |
| [numpy/numpy](https://github.com/numpy/numpy) | oss-repo | offline-tooling | BSD-style (read from LICENSE.txt) | GREEN | active | **ADOPT** | the substrate for every offline check |
| [NVIDIA/DALI](https://github.com/NVIDIA/DALI) | oss-repo | offline-tooling | Apache-2.0 | GREEN | active | **ASSESS** | GPU data-loading and augmentation pipeline. Only relevant if training moves off a laptop. |
| [NVlabs/nvdiffrast](https://github.com/NVlabs/nvdiffrast) | oss-repo | offline-tooling | NOASSERTION | YELLOW | active | **ASSESS** | High-performance differentiable rasterisation. Same role; licence is NVIDIA's own -- read it. |
| [onevcat/Kingfisher](https://github.com/onevcat/Kingfisher) | oss-repo | ship-ios | MIT | GREEN | active | **ASSESS** | The other major Swift image-loading library. Alternative. |
| [onnx/onnx](https://github.com/onnx/onnx) | oss-repo | offline-tooling | Apache-2.0 | GREEN | active | **ASSESS** | interchange format; only needed if a third-party model is converted to Core ML |
| [onnx/tensorflow-onnx](https://github.com/onnx/tensorflow-onnx) | oss-repo | offline-tooling | Apache-2.0 | GREEN | active | **ASSESS** | TensorFlow to ONNX conversion. The first leg of the path to Core ML for TF-based models. |
| [onnxsim/onnxsim](https://github.com/onnxsim/onnxsim) | oss-repo | offline-tooling | Apache-2.0 | GREEN | active | **ASSESS** | Simplifies ONNX graphs. Core ML conversion usually fails on graph constructs this removes. |
| [opencv/opencv](https://github.com/opencv/opencv) | oss-repo | port-reference | Apache-2.0 | GREEN | active | **ASSESS** | linkable on iOS but adds ~40MB; the skin pipeline is deliberately dependency-free |
| [opencv/opencv-python](https://github.com/opencv/opencv-python) | oss-repo | offline-tooling | MIT | GREEN | active | **ADOPT** | Prebuilt OpenCV bindings. How our offline harnesses get OpenCV without building it. |
| [opencv/opencv_contrib](https://github.com/opencv/opencv_contrib) | oss-repo | port-reference | Apache-2.0 | GREEN | active | **HOLD** | extra modules, same size objection amplified |
| [openvinotoolkit/open_model_zoo](https://github.com/openvinotoolkit/open_model_zoo) | oss-repo | offline-tooling | Apache-2.0 | GREEN | active | **ASSESS** | Pre-trained models with documented accuracy and conversion recipes. The documented-accuracy part is what distinguishes it from a model dump. |
| [peripheryapp/periphery](https://github.com/peripheryapp/periphery) | oss-repo | ship-ios | MIT | GREEN | **archived** | **HOLD-abandoned** | Finds unused Swift declarations across a whole project. Directly the `make reachable` problem: six screens compile and nothing constructs them. This finds that class of thing… |
| [PINTO0309/PINTO_model_zoo](https://github.com/PINTO0309/PINTO_model_zoo) | oss-repo | offline-tooling | MIT | GREEN | active | **TRIAL** | Thousands of models pre-converted between formats, including Core ML. The single most useful shortcut for getting a research model onto a phone. Each model keeps its own upstream… |
| [pointfreeco/swift-composable-architecture](https://github.com/pointfreeco/swift-composable-architecture) | oss-repo | ship-ios | MIT | GREEN | active | **REJECT-product-reference-only** | State-management architecture with exhaustive testing. Recorded as the road not taken: the app is plain SwiftUI with an AppModel, and that is a defensible choice worth having… |
| [pointfreeco/swift-custom-dump](https://github.com/pointfreeco/swift-custom-dump) | oss-repo | ship-ios | MIT | GREEN | active | **ASSESS** | Readable structural diffs in test failures. A failing comparison of two SkinProfiles is currently unreadable. |
| [pointfreeco/swift-dependencies](https://github.com/pointfreeco/swift-dependencies) | oss-repo | ship-ios | MIT | GREEN | active | **ASSESS** | Dependency injection with test overrides. JudgeSettings.store and the mock auth service are hand-rolled instances of this. |
| [pointfreeco/swift-issue-reporting](https://github.com/pointfreeco/swift-issue-reporting) | oss-repo | ship-ios | MIT | GREEN | active | **ASSESS** | Reports issues in a way tests can assert on. Relevant to asserting that a refusal happened. |
| [pointfreeco/swift-perception](https://github.com/pointfreeco/swift-perception) | oss-repo | ship-ios | MIT | GREEN | active | **ASSESS** | Observation back-deployed to older OS versions. Only relevant if the deployment target drops. |
| [pointfreeco/swift-snapshot-testing](https://github.com/pointfreeco/swift-snapshot-testing) | oss-repo | ship-ios | MIT | GREEN | active | **TRIAL** | Snapshot assertions for views, data and text. Would catch silent UI regressions the compile-only gates cannot see. |
| [PostHog/posthog-ios](https://github.com/PostHog/posthog-ios) | oss-repo | ship-ios | NOASSERTION | YELLOW | active | **HOLD-legal-review** | Product analytics with a self-host option. Same hazard, same reason it is recorded rather than recommended: session replay on this app would be a privacy incident. |
| [pytorch/executorch](https://github.com/pytorch/executorch) | oss-repo | ship-ios | BSD-style (read from LICENSE) | YELLOW | active | **ASSESS** | PyTorch-native on-device runtime; only relevant if a torch model is ever adopted |
| [pytorch/pytorch](https://github.com/pytorch/pytorch) | oss-repo | offline-tooling | NOASSERTION | YELLOW | active | **ASSESS** | The framework nearly every catalogued model is written in. Recorded so the dependency is explicit. |
| [pytorch/vision](https://github.com/pytorch/vision) | oss-repo | offline-tooling | BSD-3-Clause | GREEN | active | **ASSESS** | torchvision — training-side only |
| [Quick/Nimble](https://github.com/Quick/Nimble) | oss-repo | ship-ios | Apache-2.0 | GREEN | active | **ASSESS** | Matcher library with better failure messages. The matchers are usable without the BDD framework. |
| [Quick/Quick](https://github.com/Quick/Quick) | oss-repo | ship-ios | Apache-2.0 | GREEN | active | **ASSESS** | BDD test framework for Swift. Recorded as the alternative to XCTest; swift-testing is the likelier direction. |
| [realm/realm-swift](https://github.com/realm/realm-swift) | oss-repo | ship-ios | Apache-2.0 | GREEN | active | **REJECT-product-reference-only** | Object database with change notifications. Recorded as the road not taken -- it owns the file format, which is a poor fit for a vault we must be able to export verbatim. |
| [realm/SwiftLint](https://github.com/realm/SwiftLint) | oss-repo | ship-ios | MIT | GREEN | active | **ASSESS** | Swift linting with configurable rules. Could encode conventions CLAUDE.md states in prose -- the AxisTab shadowing rule, the test-helper prefixes -- as rules that fail rather than… |
| [Restormer: Efficient Transformer for High-Resolution Image Restoration](https://doi.org/10.1109/cvpr52688.2022.00564) | paper-only | literature | — | GREEN | 2022 | **ASSESS** | Restormer: efficient transformer for image restoration. Catalogued with the same warning as the repo -- restoration invents detail, and measuring restored texture measures the… |
| [scikit-image/scikit-image](https://github.com/scikit-image/scikit-image) | oss-repo | port-reference | BSD-style (read from LICENSE.txt) | GREEN | active | **ADOPT-reference-REJECT-runtime** | the clearest readable source for the morphology and ridge filters SkinMorphology implements |
| [SDWebImage/SDWebImage](https://github.com/SDWebImage/SDWebImage) | oss-repo | ship-ios | MIT | GREEN | active | **ASSESS** | The long-standing Objective-C image library. Its decoder handling is the part still worth reading, particularly for HEIC. |
| [SDWebImage/SDWebImageSwiftUI](https://github.com/SDWebImage/SDWebImageSwiftUI) | oss-repo | ship-ios | MIT | GREEN | active | **ASSESS** | SwiftUI bindings for the above. Alternative. |
| [sindresorhus/Defaults](https://github.com/sindresorhus/Defaults) | oss-repo | ship-ios | MIT | GREEN | active | **ASSESS** | Type-safe UserDefaults with a testable store. JudgeSettings.store is injectable precisely because the test host shares UserDefaults.standard with the installed app. This is that… |
| [siteline/swiftui-introspect](https://github.com/siteline/swiftui-introspect) | oss-repo | ship-ios | MIT | GREEN | active | **ASSESS** | Reaches the UIKit view behind a SwiftUI one. An escape hatch, and a fragile one. |
| [stephencelis/SQLite.swift](https://github.com/stephencelis/SQLite.swift) | oss-repo | ship-ios | MIT | GREEN | active | **ASSESS** | Type-safe SQLite query builder. The alternative. |
| [strukturag/libheif](https://github.com/strukturag/libheif) | oss-repo | port-reference | NOASSERTION | YELLOW | active | **ASSESS** | HEIF/HEIC decoding. HEIC is what an iPhone actually writes, and 10-bit HEIC is not the same signal as an 8-bit JPEG. |
| [swiftcsv/SwiftCSV](https://github.com/swiftcsv/SwiftCSV) | oss-repo | ship-ios | MIT | GREEN | active | **ASSESS** | The other Swift CSV library. Alternative. |
| [SwifterSwift/SwifterSwift](https://github.com/SwifterSwift/SwifterSwift) | oss-repo | ship-ios | MIT | GREEN | active | **REJECT-product-reference-only** | A large collection of standard-library extensions. Recorded and not recommended: broad extension packs make ownership boundaries harder to keep, and three people work in this repo. |
| [SwiftGen/SwiftGen](https://github.com/SwiftGen/SwiftGen) | oss-repo | ship-ios | MIT | GREEN | active | **ASSESS** | Type-safe accessors for assets, colours and strings. Removes stringly-typed asset lookups, which fail at runtime rather than at build. |
| [swiftlang/swift-format](https://github.com/swiftlang/swift-format) | oss-repo | ship-ios | Apache-2.0 | GREEN | active | **ASSESS** | Apple's own Swift formatter. The alternative; recorded so the choice between them is a documented one. |
| [swiftlang/swift-markdown](https://github.com/swiftlang/swift-markdown) | oss-repo | ship-ios | Apache-2.0 | GREEN | active | **ASSESS** | Apple's Markdown parser. The parsing half. |
| [swiftlang/swift-syntax](https://github.com/swiftlang/swift-syntax) | oss-repo | ship-ios | Apache-2.0 | GREEN | active | **TRIAL** | Parses Swift into a typed syntax tree. The right foundation for the repo's home-grown gates: check-reachable-ui.sh and check-shim-drift.sh both parse Swift with regexes today,… |
| [swiftlang/swift-testing](https://github.com/swiftlang/swift-testing) | oss-repo | ship-ios | Apache-2.0 | GREEN | active | **ADOPT** | The Swift testing library with parameterised tests and better failure messages. Parameterised tests fit our fixture-per-face harnesses. Adopting it alongside XCTest is incremental. |
| [SwiftUIX/SwiftUIX](https://github.com/SwiftUIX/SwiftUIX) | oss-repo | ship-ios | MIT | GREEN | active | **ASSESS** | Extensions filling SwiftUI gaps. Catalogued with a caution: the design system here was deliberately forked three ways, and a broad extension library cuts across that. |
| [swz30/Restormer](https://github.com/swz30/Restormer) | oss-repo | port-reference | MIT | GREEN | active | **ASSESS** | Efficient transformer for image restoration. Catalogued with a warning: restoration invents plausible detail, and a texture metric run on a restored image measures the restorer. |
| [Tencent/ncnn](https://github.com/Tencent/ncnn) | oss-repo | port-reference | NOASSERTION | YELLOW | active | **ASSESS** | Mobile-first inference runtime with no third-party dependencies. A fallback where Core ML conversion fails. Licence NOASSERTION -- BSD-3 in practice, but read it. |
| [Tencent/TNN](https://github.com/Tencent/TNN) | oss-repo | offline-tooling | NOASSERTION | YELLOW | active | **ASSESS** | Mobile inference engine. Third option alongside ncnn and MNN. |
| [tensorflow/privacy](https://github.com/tensorflow/privacy) | oss-repo | offline-tooling | Apache-2.0 | GREEN | active | **ASSESS** | DP training and privacy accounting. Same conditional. |
| [tensorflow/tflite-support](https://github.com/tensorflow/tflite-support) | oss-repo | offline-tooling | Apache-2.0 | GREEN | active | **ASSESS** | Metadata and helpers for TFLite models. Relevant to MediaPipe-derived models, which arrive as TFLite. |
| [tuist/tuist](https://github.com/tuist/tuist) | oss-repo | ship-ios | NOASSERTION | YELLOW | active | **ASSESS** | Project generation and module management at scale. The heavier alternative to XcodeGen; recorded as the road not taken. |
| [typelift/SwiftCheck](https://github.com/typelift/SwiftCheck) | oss-repo | ship-ios | MIT | GREEN | stale | **TRIAL** | Property-based testing for Swift. The right tool for the invariants this codebase already asserts by hand -- mirror invariance, monotonicity, the box-blur-versus-naive equivalence. |
| [wandb/wandb](https://github.com/wandb/wandb) | oss-repo | offline-tooling | MIT | GREEN | active | **REJECT** | experiment tracking would send training data off-machine for no benefit at this scale |
| [weichsel/ZIPFoundation](https://github.com/weichsel/ZIPFoundation) | oss-repo | ship-ios | MIT | GREEN | active | **ADOPT** | Zip archives in Swift. The vault export is a single JSON blob; a zip container would let blobs travel with it. |
| [XiaoMi/mace](https://github.com/XiaoMi/mace) | oss-repo | offline-tooling | Apache-2.0 | GREEN | stale | **ASSESS** | Mobile inference framework. Last push 2024-06; recorded for completeness. |
| [yannickl/DynamicColor](https://github.com/yannickl/DynamicColor) | oss-repo | ship-ios | MIT | GREEN | stale | **ASSESS** | Colour manipulation and interpolation in Swift, including Lab. Lab conversions in Swift are directly relevant to presenting skin colour differences. |
| [yaslab/CSV.swift](https://github.com/yaslab/CSV.swift) | oss-repo | ship-ios | MIT | GREEN | stale | **ASSESS** | CSV reading and writing in Swift. A vault export a person can open in a spreadsheet is a different promise from a JSON blob, and a stronger one. |
| [yonaskolb/XcodeGen](https://github.com/yonaskolb/XcodeGen) | oss-repo | ship-ios | MIT | GREEN | active | **ADOPT** | Generates project.pbxproj from project.yml. Already in use -- every make target depends on `gen`. Catalogued so the dependency is a recorded row rather than folklore in a Makefile… |

### 19.judge (22 rows)

| Candidate | Kind | Role | Code licence | Licence verdict | Maintained | Verdict | What it is for |
| --- | --- | --- | --- | --- | --- | --- | --- |
| [Alamofire/Alamofire](https://github.com/Alamofire/Alamofire) | oss-repo | ship-ios | MIT | GREEN | active | **ASSESS** | HTTP networking with retry, validation and multipart. JudgeTransport is URLSession by hand. The multipart and retry behaviour are the parts worth comparing against. |
| [AliSoftware/OHHTTPStubs](https://github.com/AliSoftware/OHHTTPStubs) | oss-repo | ship-ios | MIT | GREEN | stale | **ASSESS** | Stubs HTTP responses in tests. The mechanism behind fixture-answered provider tests. |
| [apple/swift-openapi-generator](https://github.com/apple/swift-openapi-generator) | oss-repo | ship-ios | Apache-2.0 | GREEN | active | **ASSESS** | Generates a typed client from an OpenAI-style spec. Provider adapters are hand-written and drift; a generated client cannot silently disagree with the spec. |
| [Artificial intelligence-based smartphone application for skin cancer detection: a prospective diagnostic accuracy study](https://pubmed.ncbi.nlm.nih.gov/41701029/) | paper-only | literature | — | GREEN | 2026 | **ASSESS** | Prospective evaluation of an AI smartphone app for skin-cancer detection. Prospective, which is rarer and harder than the retrospective norm. |
| [ashleymills/Reachability.swift](https://github.com/ashleymills/Reachability.swift) | oss-repo | ship-ios | MIT | GREEN | stale | **ASSESS** | Network reachability. docs/JUDGE.md says there is deliberately no automatic fallback; knowing you are offline is different from failing over, and this is how you tell. |
| [Assessment of a Smartphone-Based Neural Network Application for the Risk Assessment of Skin Lesions under Real-World Conditions](https://pubmed.ncbi.nlm.nih.gov/40790443/) | paper-only | literature | — | GREEN | 2025 | **ASSESS** | Smartphone neural-network app for skin-lesion risk assessment, assessed independently. Independent assessment of a shipped consumer product. |
| [Clinical Failure of General-Purpose AI in Photographic Scoliosis Assessment: A Diagnostic Accuracy Study](https://pubmed.ncbi.nlm.nih.gov/40870387/) | paper-only | literature | — | GREEN | 2025 | **ASSESS** | General-purpose AI fails at photographic scoliosis assessment -- a diagnostic accuracy study. The single most on-point paper in this batch. A general model, a photograph, a… |
| [Development and Clinical Evaluation of an Artificial Intelligence Support Tool for Improving Telemedicine Photo Quality](https://pubmed.ncbi.nlm.nih.gov/36920380/) | paper-only | literature | — | GREEN | 2023 | **ASSESS** | Development and clinical evaluation of an AI support tool. Includes the clinical-evaluation half most such papers omit. |
| [Equity and Generalizability of Artificial Intelligence for Skin-Lesion Diagnosis Using Clinical, Dermoscopic, and Smartphone Images: A Systematic Review and Meta-Analysis](https://pubmed.ncbi.nlm.nih.gov/41470188/) | paper-only | literature | — | GREEN | 2025 | **ASSESS** | Equity and generalisability of AI for skin-lesion diagnosis across populations. Performance measured where it is usually not: outside the training distribution. |
| [ggml-org/llama.cpp](https://github.com/ggml-org/llama.cpp) | oss-repo | offline-tooling | MIT | GREEN | active | **ASSESS** | CPU/Metal inference for local models. The only route to a judge that never egresses. EGRESS_AND_COST.md's whole argument changes if the model is local. |
| [google-gemini/deprecated-generative-ai-swift](https://github.com/google-gemini/deprecated-generative-ai-swift) | oss-repo | port-reference | NOASSERTION | YELLOW | **archived** | **HOLD-abandoned** | The former Google Swift SDK. ARCHIVED and renamed to `deprecated-`, which is itself the finding: a vendor SDK we might have taken a dependency on is gone. docs/JUDGE.md's reason… |
| [huggingface/transformers](https://github.com/huggingface/transformers) | oss-repo+model | offline-tooling | Apache-2.0 | GREEN | active | **HOLD** | the judge is a remote API; no local LM is needed |
| [jamesrochabrun/SwiftAnthropic](https://github.com/jamesrochabrun/SwiftAnthropic) | oss-repo | ship-ios | MIT | GREEN | active | **ASSESS** | Swift client for the Anthropic API. Same role for the other provider. |
| [MacPaw/OpenAI](https://github.com/MacPaw/OpenAI) | oss-repo | ship-ios | MIT | GREEN | active | **ASSESS** | Swift client for the OpenAI API. A maintained reference for the request shape our adapter builds by hand -- including the vision message format, which is where an adapter silently… |
| [mlfoundations/open_clip](https://github.com/mlfoundations/open_clip) | oss-repo+model | port-reference | MIT-style (read from LICENSE) | YELLOW | active | **ASSESS** | better-documented training provenance than the original |
| [Moya/Moya](https://github.com/Moya/Moya) | oss-repo | ship-ios | MIT | GREEN | active | **ASSESS** | Typed network abstraction over Alamofire, with stubbing built in. The stubbing is the interesting half: the judge suite answers from recorded fixtures, which is exactly this… |
| [openai/CLIP](https://github.com/openai/CLIP) | oss-repo+model | port-reference | MIT | YELLOW | active | **ASSESS** | an embedding distance is a cheap comparability check for the photo-comparison flow |
| [Reducing skin tone bias in dermatology AI via sketch-guided multimodal fusion](https://pubmed.ncbi.nlm.nih.gov/42386833/) | paper-only | literature | — | GREEN | 2026 | **ASSESS** | Reducing skin-tone bias in dermatology AI. States the bias plainly and attempts a remedy. |
| [Selfie Telemedicine - What Are the Legal and Regulatory Issues?](https://pubmed.ncbi.nlm.nih.gov/30306957/) | paper-only | literature | — | GREEN | 2018 | **ASSESS** | Selfie telemedicine: the legal and regulatory questions. The regulatory framing of exactly our interaction. Relevant to the medicalDevice rows in the question corpus and to what a… |
| [swift-server/async-http-client](https://github.com/swift-server/async-http-client) | oss-repo | ship-ios | Apache-2.0 | GREEN | active | **ASSESS** | Async HTTP client on NIO. Server-side shape; recorded for completeness. |
| [WeTransfer/Mocker](https://github.com/WeTransfer/Mocker) | oss-repo | ship-ios | MIT | GREEN | stale | **ASSESS** | URLSession-level mocking. The modern equivalent, and closer to how JudgeTransport is written. |
| [When Jack of All Trades Is a Master of None: Comparing the Performance of GPT-4 Omni against Specialised Neural Networks in Identifying Malignant Dermatological Lesions from Smartphone Images and Structured Clinical Data](https://pubmed.ncbi.nlm.nih.gov/41411218/) | paper-only | literature | — | GREEN | 2026 | **ASSESS** | A general multimodal model compared against task-specific ones on dermatological tasks. Evidence on whether a general judge is adequate for a specific measurement -- our JUDGE.md… |

### 19.registration (21 rows)

| Candidate | Kind | Role | Code licence | Licence verdict | Maintained | Verdict | What it is for |
| --- | --- | --- | --- | --- | --- | --- | --- |
| [airlab-unibas/airlab](https://github.com/airlab-unibas/airlab) | oss-repo | offline-tooling | Apache-2.0 | GREEN | stale | **HOLD** | Autograd image registration laboratory. Research code, last push 2020-10. |
| [ANTsX/ANTs](https://github.com/ANTsX/ANTs) | oss-repo | port-reference | Apache-2.0 | GREEN | active | **ASSESS-reference** | SyN is the best-validated deformable method; medical-imaging provenance |
| [ANTsX/ANTsPy](https://github.com/ANTsX/ANTsPy) | oss-repo | offline-tooling | Apache-2.0 | GREEN | active | **ASSESS** | Python interface to ANTs. ANTs is already catalogued; this is how a harness would drive it. |
| [cvg/LightGlue](https://github.com/cvg/LightGlue) | oss-repo | port-reference | Apache-2.0 | GREEN | active | **ASSESS** | SuperGlue's successor -- faster, adaptive depth. Apache-2.0 code; check each pretrained matcher's terms separately. |
| [InsightSoftwareConsortium/ITK](https://github.com/InsightSoftwareConsortium/ITK) | oss-repo | port-reference | Apache-2.0 | GREEN | active | **ASSESS-reference** | the reference for deformable registration; the correct source for a same-face-over-time aligner |
| [InsightSoftwareConsortium/ITKElastix](https://github.com/InsightSoftwareConsortium/ITKElastix) | oss-repo | offline-tooling | Apache-2.0 | GREEN | active | **ASSESS** | Python bindings for elastix. The usable interface for an offline probe. |
| [LightGlue: Local Feature Matching at Light Speed](https://arxiv.org/abs/2306.13643) | paper-only | literature | — | GREEN | 2023 | **ASSESS** | LightGlue: adaptive-depth matching, faster and Apache-licensed. The realistic version of the same idea. |
| [LoFTR: Detector-Free Local Feature Matching with Transformers](https://doi.org/10.1109/cvpr46437.2021.00881) | paper-only | literature | — | GREEN | 2021 | **ASSESS** | LoFTR: detector-free matching that works where keypoints fail. Skin has few corners; this is the class of method that can still match it. |
| [magicleap/SuperGluePretrainedNetwork](https://github.com/magicleap/SuperGluePretrainedNetwork) | oss-repo | prior-art | NOASSERTION | RED | stale | **REJECT-weights-ASSESS-code** | Learned matcher over SuperPoint keypoints. Weights are explicitly non-commercial. RED for shipping; fine for offline analysis. |
| [matejak/imreg_dft](https://github.com/matejak/imreg_dft) | oss-repo | offline-tooling | NOASSERTION | YELLOW | stale | **TRIAL** | FFT-based translation/rotation/scale registration. Classical, small, and enough for a rigid pre-alignment -- likely the right first step before anything learned. |
| [nipy/nibabel](https://github.com/nipy/nibabel) | oss-repo | offline-tooling | NOASSERTION | YELLOW | active | **ASSESS** | Reads and writes neuroimaging formats. Relevant for its careful treatment of an affine as data, which is what a session-to-session alignment is. |
| [open-mmlab/mmflow](https://github.com/open-mmlab/mmflow) | oss-repo | offline-tooling | Apache-2.0 | GREEN | stale | **ASSESS** | Optical flow algorithms under one framework. Dense flow between two sessions is one way to ask whether a difference is motion or change. |
| [princeton-vl/RAFT](https://github.com/princeton-vl/RAFT) | oss-repo+model | port-reference | BSD-3-Clause | YELLOW | stale | **ASSESS** | optical flow; the honest way to test whether two captures are comparable at all |
| [Project-MONAI/MONAI](https://github.com/Project-MONAI/MONAI) | oss-repo | offline-tooling | Apache-2.0 | GREEN | active | **ASSESS** | Medical imaging framework with registration, metrics and reproducibility tooling. The transforms and metrics are the reusable half; the domain conventions around longitudinal… |
| [rpautrat/SuperPoint](https://github.com/rpautrat/SuperPoint) | oss-repo | port-reference | MIT | GREEN | active | **ASSESS** | Self-supervised keypoint detector and descriptor. MIT reimplementation, unlike the non-commercial original release. |
| [SimpleITK/SimpleITK](https://github.com/SimpleITK/SimpleITK) | oss-repo | offline-tooling | Apache-2.0 | GREEN | active | **ASSESS-reference** | usable ITK surface for offline validation of an alignment |
| [SuperElastix/elastix](https://github.com/SuperElastix/elastix) | oss-repo | offline-tooling | Apache-2.0 | GREEN | active | **ASSESS** | Intensity-based medical image registration, the reference implementation. Decades of longitudinal registration practice; the parameter files encode what actually works. |
| [SuperGlue: Learning Feature Matching with Graph Neural Networks](https://arxiv.org/abs/1911.11763) | paper-only | literature | — | GREEN | 2019 | **ASSESS** | SuperGlue: attention-based matching between two images' keypoints. The matcher whose pretrained weights are non-commercial. Read the method, not the checkpoint. |
| [SuperPoint: Self-Supervised Interest Point Detection and Description](https://doi.org/10.1109/cvprw.2018.00060) | paper-only | literature | — | GREEN | 2018 | **ASSESS** | SuperPoint: self-supervised keypoints and descriptors. The detector under most of the above. |
| [voxelmorph/voxelmorph](https://github.com/voxelmorph/voxelmorph) | oss-repo+model | port-reference | Apache-2.0 | YELLOW | active | **HOLD** | learned registration trained on volumes, not faces |
| [zju3dv/LoFTR](https://github.com/zju3dv/LoFTR) | oss-repo | port-reference | Apache-2.0 | GREEN | stale | **TRIAL** | Detector-free dense matching that works on low-texture surfaces. Skin is low-texture, which is where keypoint detectors fail. The most promising route to same-patch comparison. |

### 19.segmentation (20 rows)

| Candidate | Kind | Role | Code licence | Licence verdict | Maintained | Verdict | What it is for |
| --- | --- | --- | --- | --- | --- | --- | --- |
| [Alexander Kirillov et al. (2023) — Segment Anything](https://arxiv.org/abs/2304.02643) | paper-only | literature | — | GREEN | 2023 | **ASSESS** | Segment Anything. Promptable segmentation and, more usefully here, the data-engine methodology for bootstrapping masks without a labelled corpus. STATUS IN THIS REPO: NOT… |
| [danielgatis/rembg](https://github.com/danielgatis/rembg) | oss-repo | port-reference | MIT | GREEN | active | **ASSESS** | Background removal as a packaged tool. Useful for producing the isolated subject a body measure needs. |
| [facebookresearch/detectron2](https://github.com/facebookresearch/detectron2) | oss-repo | offline-tooling | Apache-2.0 | GREEN | active | **ASSESS** | Detection and segmentation framework. Reference implementations and a consistent benchmark. |
| [facebookresearch/dinov2](https://github.com/facebookresearch/dinov2) | oss-repo+model | port-reference | Apache-2.0 | YELLOW | active | **ASSESS** | self-supervised features; a plausible backbone if the corpus ever becomes real photographs |
| [facebookresearch/sam2](https://github.com/facebookresearch/sam2) | oss-repo+model | port-reference | Apache-2.0 | YELLOW | active | **ASSESS** | video-capable successor; relevant only if capture becomes a clip |
| [facebookresearch/segment-anything](https://github.com/facebookresearch/segment-anything) | oss-repo+model | port-reference | Apache-2.0 | YELLOW | stale | **ASSESS** | promptable masks; face regions here are landmark-derived, so the win is small |
| [IDEA-Research/DINO](https://github.com/IDEA-Research/DINO) | oss-repo | offline-tooling | Apache-2.0 | GREEN | stale | **ASSESS** | DETR-family detector. Recorded as a strong detection baseline. |
| [IDEA-Research/Grounded-Segment-Anything](https://github.com/IDEA-Research/Grounded-Segment-Anything) | oss-repo+model | prior-art | Apache-2.0 | GREEN | stale | **HOLD** | text-prompted segmentation; composite repo with mixed upstream licences |
| [Kaiming He et al. (2015) — Deep Residual Learning for Image Recognition](https://arxiv.org/abs/1512.03385) | paper-only | literature | — | GREEN | 2015 | **ASSESS** | Residual learning. The backbone almost every candidate model in the repo table is built on; recorded so the catalogue's model entries have a citable architectural root. STATUS IN… |
| [MODNet: Real-Time Trimap-Free Portrait Matting via Objective Decomposition](https://doi.org/10.1609/aaai.v36i1.19999) | paper-only | literature | — | GREEN | 2022 | **ASSESS** | MODNet: trimap-free portrait matting. Already catalogued as a repo; the paper records the objective decomposition that makes it work. |
| [Olaf Ronneberger et al. (2015) — U-Net: Convolutional Networks for Biomedical Image Segmentation](https://arxiv.org/abs/1505.04597) | paper-only | literature | — | GREEN | 2015 | **ASSESS** | U-Net. The default answer for dense segmentation of faces or lesions if the region masks ever stop being landmark-derived. STATUS IN THIS REPO: NOT IMPLEMENTED — regions are… |
| [open-mmlab/mmsegmentation](https://github.com/open-mmlab/mmsegmentation) | oss-repo+model | port-reference | Apache-2.0 | YELLOW | stale | **HOLD** | same — a training framework, not a shippable component |
| [PaddlePaddle/PaddleSeg](https://github.com/PaddlePaddle/PaddleSeg) | oss-repo+model | port-reference | Apache-2.0 | YELLOW | active | **HOLD** | large framework; dependency weight far exceeds the need |
| [PeterL1n/RobustVideoMatting](https://github.com/PeterL1n/RobustVideoMatting) | oss-repo+model | prior-art | GPL-3.0 | YELLOW | stale | **REJECT-license** | GPL-3.0 code is incompatible with a closed iOS binary |
| [tucan9389/SemanticSegmentation-CoreML](https://github.com/tucan9389/SemanticSegmentation-CoreML) | oss-repo | ship-ios | MIT | GREEN | stale | **HOLD** | Working Core ML segmentation on iOS with timing. Swift, and shows the DeepLab-to-Core-ML path end to end. |
| [U2-Net: Going deeper with nested U-structure for salient object detection](https://doi.org/10.1016/j.patcog.2020.107404) | paper-only | literature | — | GREEN | 2020 | **ASSESS** | U2-Net: nested U-structure for salient object detection. Small, convertible, and the basis of much matting work. |
| [ultralytics/ultralytics](https://github.com/ultralytics/ultralytics) | oss-repo+model | prior-art | AGPL-3.0 | RED | active | **REJECT-license** | AGPL-3.0 is disqualifying for a shipped app; the paid licence is the only route |
| [ultralytics/yolov5](https://github.com/ultralytics/yolov5) | oss-repo | prior-art | AGPL-3.0 | RED | active | **REJECT-license-ASSESS-reference** | Widely deployed detector with export paths including Core ML. AGPL-3.0 -- RED for shipping without a commercial licence, and the export path makes it easy to adopt that licence by… |
| [xuebinqin/U-2-Net](https://github.com/xuebinqin/U-2-Net) | oss-repo | port-reference | Apache-2.0 | GREEN | stale | **ASSESS** | Nested U-structure salient object detection. Small enough to convert to Core ML; the architecture behind much of the matting work. |
| [ZHKKKe/MODNet](https://github.com/ZHKKKe/MODNet) | oss-repo+model | port-reference | Apache-2.0 | YELLOW | stale | **HOLD** | portrait matting — background removal, not a skin-region problem |

### 19.skin (72 rows)

| Candidate | Kind | Role | Code licence | Licence verdict | Maintained | Verdict | What it is for |
| --- | --- | --- | --- | --- | --- | --- | --- |
| [A. CHARDON et al. (1991) — Skin colour typology and suntanning pathways](https://doi.org/10.1111/j.1467-2494.1991.tb00561.x) | paper-only | literature | — | GREEN | 1991 | **ADOPT** | Defines the Individual Typology Angle from CIE L*b*. ITA is how `SkinColor` places a reading on a constitutional-pigmentation axis instead of an RGB one. STATUS IN THIS REPO:… |
| [A. Gijsenij et al. (2011) — Computational Color Constancy: Survey and Experiments](https://doi.org/10.1109/tip.2011.2118224) | paper-only | literature | — | GREEN | 2011 | **ADOPT** | Survey of computational colour constancy with an honest verdict: no single algorithm wins across datasets. This is the argument against shipping one white-balance heuristic and… |
| [AcademySoftwareFoundation/OpenColorIO](https://github.com/AcademySoftwareFoundation/OpenColorIO) | oss-repo | port-reference | BSD-3-Clause | GREEN | active | **ASSESS** | Colour-managed transforms between spaces, an industry standard. The vocabulary for saying which space a stored pixel is in. We currently do not record that anywhere. |
| [AIM-Harvard/pyradiomics](https://github.com/AIM-Harvard/pyradiomics) | oss-repo | offline-tooling | BSD-3-Clause | GREEN | active | **TRIAL** | Standardised radiomic feature extraction with explicit attention to reproducibility across acquisition settings. The most relevant part is cultural: this community measured which… |
| [Alejandro F. Frangi et al. (1998) — Multiscale vessel enhancement filtering](https://doi.org/10.1007/bfb0056195) | paper-only | literature | — | GREEN | 1998 | **ADOPT** | The ridge filter `SkinMorphology` uses for lines and vessels. The paper's beta/c constants are the absolute contrast floor that fixed the relative-threshold bug: without a fixed… |
| [aleju/imgaug](https://github.com/aleju/imgaug) | oss-repo | offline-tooling | MIT | GREEN | stale | **ASSESS** | Image augmentation with a large transform library. Augmentation is how a perturbation test gets built: the question is which transforms a skin metric must survive. |
| [Andre Esteva et al. (2017) — Dermatologist-level classification of skin cancer with deep neural networks](https://doi.org/10.1038/nature21056) | paper-only | literature | — | GREEN | 2017 | **REJECT-for-product-ADOPT-as-boundary** | The dermatologist-level classification result. Catalogued mainly as the boundary this product must not cross: it is a CLASSIFICATION-OF-DISEASE result on curated clinical images,… |
| [Assessment of inter-rater reliability of clinical hidradenitis suppurativa outcome measures using ultrasonography](https://pubmed.ncbi.nlm.nih.gov/34388853/) | paper-only | literature | — | GREEN | 2022 | **ASSESS** | Inter-rater reliability of clinical outcome measures in hidradenitis suppurativa. Same question, reported with ICCs. |
| [Automated Facial Acne Lesion Detecting and Counting Algorithm for Acne Severity Evaluation and Its Utility in Assisting Dermatologists](https://pubmed.ncbi.nlm.nih.gov/37160644/) | paper-only | literature | — | GREEN | 2023 | **ASSESS** | Automated facial acne lesion detection and counting for severity grading. The modern version, with a grading endpoint. |
| [Automatic facial pore analysis system using multi-scale pore detection](https://pubmed.ncbi.nlm.nih.gov/27800641/) | paper-only | literature | — | GREEN | 2017 | **ASSESS** | Automatic facial pore analysis with multi-scale detection. A published method against which our multi-scale pore detector can be compared. |
| [Better understanding of digital photography for skin color measurement: With a special emphasis on light characteristics](https://pubmed.ncbi.nlm.nih.gov/20923467/) | paper-only | literature | — | GREEN | 2011 | **ASSESS** | Digital photography for skin colour measurement, with attention to what the camera pipeline does to the number. Directly the hazard our SkinFeatureExtractor lives inside. |
| [Camera-based colour measurement](https://doi.org/10.1533/9780857090195.1.147) | paper-only | literature | — | GREEN | 2010 | **ASSESS** | Camera-based colour measurement, as a book chapter treatment. The systematic account of turning a consumer camera into a colorimeter, which is what SkinFeatureExtractor implicitly… |
| [Characterization and quantification of the skin radiance through new digital image analysis](https://pubmed.ncbi.nlm.nih.gov/17026656/) | paper-only | literature | — | GREEN | 2006 | **ASSESS** | Characterising and quantifying skin radiance through digital imaging. Radiance/gloss is a signal our extractor touches through shadow and specularity but never names. |
| [Clinical assessment of rosacea severity: oriental score vs. quantitative assessment method with imaging and biomedical tools](https://pubmed.ncbi.nlm.nih.gov/27514310/) | paper-only | literature | — | GREEN | 2017 | **ASSESS** | Rosacea severity: clinical score against a quantitative imaging method. An instrument-versus-rater comparison of the kind we have never run. |
| [Clinical evaluation of skin aging: a systematic review](https://pubmed.ncbi.nlm.nih.gov/40876206/) | paper-only | literature | — | GREEN | 2025 | **ASSESS** | Systematic review of clinical skin-ageing evaluation methods. A map of the instruments and scales, and of which have reliability data. |
| [colour-science/colour](https://github.com/colour-science/colour) | oss-repo | port-reference | BSD-3-Clause | GREEN | active | **ADOPT-reference-REJECT-runtime** | authoritative CIE implementations; SkinColor's Lab/ITA maths should be diffed against it |
| [colour-science/colour-checker-detection](https://github.com/colour-science/colour-checker-detection) | oss-repo | port-reference | BSD-3-Clause | YELLOW | active | **ASSESS-reference** | automatic ColorChecker location; relevant only if a physical chart is ever added to capture |
| [Comparative analysis of skin characteristics evaluation by a dermatologist and the Janus-III measurement system](https://pubmed.ncbi.nlm.nih.gov/32681600/) | paper-only | literature | — | GREEN | 2021 | **ASSESS** | Dermatologist assessment compared against an instrument, across several skin characteristics. The comparison structure we would need before claiming our readout means anything. |
| [Comparison of narrow-band reflectance spectrophotometric and tristimulus colorimetric measurements of skin color. Twenty-three anatomical sites evaluated by the Dermaspectrometer and the Chroma Meter CR-200](https://pubmed.ncbi.nlm.nih.gov/8024803/) | paper-only | literature | — | GREEN | 1994 | **ASSESS** | Narrow-band reflectance versus tristimulus colorimetry, compared directly. The comparison that says what a three-channel camera can and cannot recover. |
| [Consensus and Subjectivity of Skin Tone Annotation for ML Fairness](https://doi.org/10.52202/075280-1320) | paper-only | literature | — | GREEN | 2023 | **ASSESS** | Consensus and subjectivity of skin-tone annotation for ML fairness. The Monk Skin Tone work. Relevant twice over: as a scale less crude than Fitzpatrick, and for measuring how… |
| [Creation and Validation of a Photonumeric Scale for Assessment of Infraorbital Hollows](https://pubmed.ncbi.nlm.nih.gov/37523595/) | paper-only | literature | — | GREEN | 2023 | **ASSESS** | Photonumeric scale for infraorbital hollowing. Directly adjacent to our eye-bag readout, which currently has no anchor at all. |
| [Creation and validation of a photonumeric scale for assessment of lip fullness](https://pubmed.ncbi.nlm.nih.gov/35049135/) | paper-only | literature | — | GREEN | 2022 | **ASSESS** | Creation and validation of a photonumeric scale for lip fullness. Included for the validation methodology, which is the reusable part. |
| [Deep White-Balance Editing](https://doi.org/10.1109/cvpr42600.2020.00147) | paper-only | literature | — | GREEN | 2020 | **ASSESS** | Deep white-balance editing. White balance as a learned post-capture correction -- our cross-session colour comparability problem. |
| [Development and evaluation of an automatic acne lesion detection program using digital image processing](https://pubmed.ncbi.nlm.nih.gov/22891680/) | paper-only | literature | — | GREEN | 2013 | **ASSESS** | An automatic acne lesion detection program, developed and evaluated. Lesion counting is a discrete measurand with a countable ground truth, which makes it one of the few skin… |
| [Development and validation of a global photonumeric scale for evaluating skin quality of aged female facial skin](https://pubmed.ncbi.nlm.nih.gov/33690945/) | paper-only | literature | — | GREEN | 2021 | **ASSESS** | A validated global photonumeric scale for skin quality. Photonumeric scales are how this field turns appearance into an ordinal number defensibly. Our severities have no such… |
| [Development and Validation of a Photonumeric Scale to Assess Marionette Lines](https://pubmed.ncbi.nlm.nih.gov/38100623/) | paper-only | literature | — | GREEN | 2024 | **ASSESS** | Photonumeric scale for marionette lines. Same family; adjacent to our smile-line measure. |
| [Development and Validation of Photonumeric Scales for Glabellar, Lateral Canthal, and Forehead Lines](https://pubmed.ncbi.nlm.nih.gov/41245226/) | paper-only | literature | — | GREEN | 2025 | **ASSESS** | Photonumeric scales for glabellar, lateral canthal and forehead lines. Region-specific, which matches how we report. |
| [Do Differences in Skin Pigmentation Affect Detection of Hypoxemia by Pulse Oximetry: A Systematic Review of the Literature](https://pubmed.ncbi.nlm.nih.gov/41045137/) | paper-only | literature | — | GREEN | 2025 | **ASSESS** | Whether skin pigmentation affects detection of hypoxemia by pulse oximetry. The systematic follow-up. |
| [Edward A. Thibodeau et al. (1997) — Measurement of lip and skin pigmentation using reflectance spectrophotometry](https://doi.org/10.1111/j.1600-0722.1997.tb00255.x) | paper-only | literature | — | GREEN | 1997 | **ASSESS** | Reflectance spectrophotometry of lip and skin pigmentation. A primary source for what the reflectance of real skin actually looks like, against which a synthetic corpus can be… |
| [Edwin H. Land et al. (1971) — Lightness and Retinex Theory](https://doi.org/10.1364/josa.61.000001) | paper-only | literature | — | GREEN | 1971 | **ADOPT** | Lightness is recovered from ratios across edges, not absolute flux. The reason a per-capture in-frame reference beats any attempt to calibrate the camera absolutely. STATUS IN… |
| [EEMCO guidance for the assessment of transepidermal water loss in cosmetic sciences](https://pubmed.ncbi.nlm.nih.gov/11316970/) | paper-only | literature | — | GREEN | 2001 | **ASSESS** | EEMCO guidance for assessing transepidermal water loss. Catalogued for its protocol discipline: acclimatisation, room conditions, probe timing. Our capture has no equivalent. |
| [Effect of Age, Gender, and Sun Exposure on Ethnic Skin Photoaging: Evidence Gathered Using a New Photonumeric Scale](https://pubmed.ncbi.nlm.nih.gov/29580452/) | paper-only | literature | — | GREEN | 2018 | **ASSESS** | Photoaging by age, gender and sun exposure across ethnic groups. Evidence that the visible ageing signal differs systematically by group, which is a confound for any single… |
| [giakoumoglou/pyfeats](https://github.com/giakoumoglou/pyfeats) | oss-repo | offline-tooling | MIT | GREEN | stale | **ASSESS** | ~30 families of texture features (GLCM, GLRLM, LBP, fractal, Law's) in one interface. A menu for texture work, and a way to check whether our roughness measure is capturing… |
| [ImageMarkup/isic-archive](https://github.com/ImageMarkup/isic-archive) | oss-repo | dataset | Apache-2.0 | GREEN | stale | **HOLD** | The ISIC archive's own tooling. Last push 2022-04. The archive itself is already catalogued; this is the access layer. |
| [Inter-observer agreement on acne severity based on facial photographs](https://pubmed.ncbi.nlm.nih.gov/19486229/) | paper-only | literature | — | GREEN | 2010 | **ASSESS** | Inter-observer agreement on acne severity from facial photographs. How much trained humans disagree from a photograph -- the ceiling on what any automated reading can claim. |
| [International guidelines for the in vivo assessment of skin properties in non-clinical settings: Part 2. transepidermal water loss and skin hydration](https://pubmed.ncbi.nlm.nih.gov/23331328/) | paper-only | literature | — | GREEN | 2013 | **ASSESS** | International guidelines for in vivo assessment of skin properties in non-clinical settings. The standard reference for how these measurements are supposed to be conditioned. |
| [Intra- and inter-rater reliabilities of skin mechanical properties measured in healthy individuals using skin elasticity meter](https://pubmed.ncbi.nlm.nih.gov/37967233/) | paper-only | literature | — | GREEN | 2023 | **ASSESS** | Intra- and inter-rater reliability of skin mechanical property measurement. A reliability study on a skin instrument, reported the way ours should be. |
| [J B Dawson et al. (1980) — A theoretical and experimental study of light absorption and scattering by in vivo skin](https://doi.org/10.1088/0031-9155/25/4/008) | paper-only | literature | — | GREEN | 1980 | **ADOPT** | The optical-density basis for separating melanin from haemoglobin in reflectance. The erythema and melanin indices computed here are log-inverse-reflectance integrals of this… |
| [jeremykawahara/derm7pt](https://github.com/jeremykawahara/derm7pt) | oss-repo | dataset | NOASSERTION | RED | active | **REJECT-weights-ASSESS-code** | Seven-point-checklist dermoscopy dataset with clinical and dermoscopic images. Dataset. Clinical images are closer to phone captures than dermoscopy is. |
| [Leslie Baumann (2008) — Understanding and Treating Various Skin Types: The Baumann Skin Type Indicator](https://doi.org/10.1016/j.det.2008.03.007) | paper-only | literature | — | GREEN | 2008 | **ADOPT** | The 16-type framework the four classification heads emit: oily/dry x sensitive/resistant x pigmented/non x wrinkled/tight. Chosen over Fitzpatrick because it is the axis a… |
| [luispedro/mahotas](https://github.com/luispedro/mahotas) | oss-repo | offline-tooling | NOASSERTION | YELLOW | active | **ASSESS** | Haralick texture features, LBP, Zernike moments in C++ with a Python API. Haralick over a fixed region is a credible companion to SkinTexture; the C++ core is portable. |
| [mahmoudnafifi/C5](https://github.com/mahmoudnafifi/C5) | oss-repo | port-reference | Apache-2.0 | GREEN | stale | **ASSESS** | Cross-camera convolutional colour constancy: few-shot to an unseen camera. Matters because our corpus spans phone models; a constancy model fitted to one sensor is a confound with… |
| [mahmoudnafifi/CIE_XYZ_NET](https://github.com/mahmoudnafifi/CIE_XYZ_NET) | oss-repo | port-reference | NOASSERTION | YELLOW | stale | **TRIAL** | Unprocesses an sRGB image back toward device-independent CIE XYZ. The principled route to comparing skin colour across devices. MATLAB, so it is a method to port, not code to take. |
| [mahmoudnafifi/Deep_White_Balance](https://github.com/mahmoudnafifi/Deep_White_Balance) | oss-repo | port-reference | NOASSERTION | YELLOW | stale | **ASSESS** | Deep AWB producing correct/incandescent/daylight renderings from one sRGB input. Same problem, learned. Weights licence NOASSERTION -- read before shipping. |
| [mahmoudnafifi/WB_color_augmenter](https://github.com/mahmoudnafifi/WB_color_augmenter) | oss-repo | offline-tooling | MIT | GREEN | stale | **TRIAL** | Augments training data with realistic WB errors. Directly usable to test whether a skin metric survives a white-balance shift -- the perturbation test VerifyAgainstPhotographs… |
| [mahmoudnafifi/WB_sRGB](https://github.com/mahmoudnafifi/WB_sRGB) | oss-repo | port-reference | NOASSERTION | YELLOW | stale | **TRIAL** | Post-capture white-balance correction for already-sRGB images via a KNN over a large WB-augmented corpus. The most directly load-bearing repo in this batch. SkinFeatureExtractor's… |
| [mdbloice/Augmentor](https://github.com/mdbloice/Augmentor) | oss-repo | offline-tooling | MIT | GREEN | stale | **ASSESS** | Pipeline-style augmentation. Alternative. |
| [Measurement of color parameters of psoriatic plaques by narrow-band reflectance spectrophotometry and tristimulus colorimetry](https://pubmed.ncbi.nlm.nih.gov/8003336/) | paper-only | literature | — | GREEN | 1994 | **ASSESS** | Colour parameters of psoriatic plaques by narrow-band reflectance spectrophotometry. Narrow-band is the instrument our broadband RGB ratio is standing in for; the gap is the size… |
| [Multiparametric Quantitative Analysis of Photodamage to Skin Using Optical Coherence Tomography](https://pubmed.ncbi.nlm.nih.gov/37050649/) | paper-only | literature | — | GREEN | 2023 | **ASSESS** | Multiparametric quantitative analysis of photodamage. Multiparametric is the honest framing: no one parameter carries photodamage. |
| [Neonatal Pulse Oximetry Accuracy and Disparities by Skin Pigmentation (NeoPODS): A Prospective Study](https://pubmed.ncbi.nlm.nih.gov/42025790/) | paper-only | literature | — | GREEN | 2026 | **ASSESS** | Neonatal pulse oximetry accuracy and disparity by skin pigmentation. Quantifies the disparity prospectively. |
| [Novel facial cosmetic area 'O zone' shows unique characteristics in sebum excretion and acne lesion distribution](https://pubmed.ncbi.nlm.nih.gov/23981080/) | paper-only | literature | — | GREEN | 2014 | **ASSESS** | Regional differences in sebum excretion across facial zones. Evidence that a facial region is not exchangeable with another -- which is why a control region must be… |
| [Objective and quantitative measurement of skin micro-relief by image analysis and application in age-dependent changes](https://pubmed.ncbi.nlm.nih.gov/34117804/) | paper-only | literature | — | GREEN | 2021 | **ASSESS** | Objective quantification of skin micro-relief by image analysis. Micro-relief is what SkinTexture's roughness is reaching for. |
| [Objective measurements of skin surface roughness after microdermabrasion treatment](https://pubmed.ncbi.nlm.nih.gov/28083897/) | paper-only | literature | — | GREEN | 2017 | **ASSESS** | Objective skin surface roughness measurement before and after a procedure. A worked longitudinal roughness measurement with an intervention. |
| [P. Clarys et al. (2000) — Skin color measurements: comparison between three instruments: the Chromameter<sup>®</sup>, the DermaSpectrometer<sup>®</sup> and the Mexameter<sup>®</sup>](https://doi.org/10.1034/j.1600-0846.2000.006004230.x) | paper-only | literature | — | GREEN | 2000 | **ADOPT** | Compares three commercial skin-colour instruments against each other. The finding that matters is that DEDICATED CLINICAL DEVICES disagree with one another — which sets a… |
| [Pore volume is most highly correlated with the visual assessment of skin pores](https://pubmed.ncbi.nlm.nih.gov/24645873/) | paper-only | literature | — | GREEN | 2014 | **ASSESS** | Pore volume correlates best with visual assessment of pores among candidate measures. Directly relevant: our poreDensityNose and poreSizeNose were silent on nine of nine faces,… |
| [Pulse Oximetry and Arterial Blood Gas Agreement in an Outpatient Black Lung Clinic: Implications for Clinical Assessment and Decision Making](https://pubmed.ncbi.nlm.nih.gov/42664382/) | paper-only | literature | — | GREEN | 2026 | **ASSESS** | Pulse oximetry versus arterial blood gas agreement in a clinic population. Agreement analysis on the same bias, in the field rather than the laboratory. |
| [QiuJueqin/Reweight-CC](https://github.com/QiuJueqin/Reweight-CC) | oss-repo | port-reference | LGPL-2.1 | YELLOW | **archived** | **HOLD-abandoned** | Illuminant estimation by reweighting feature maps. ARCHIVED, LGPL-2.1. Reference only. |
| [Quantifying Color Variegation in Melanoma Lesions Using Shannon Entropy](https://pubmed.ncbi.nlm.nih.gov/41250739/) | paper-only | literature | — | GREEN | 2025 | **ASSESS** | Shannon entropy as a measure of colour variegation in lesions. An information-theoretic summary of a region's colour, computable from what we already extract. |
| [Quantifying Erythema and Skin Tone Variation in Cutaneous Rashes: A Colorimetric Approach](https://pubmed.ncbi.nlm.nih.gov/42153079/) | paper-only | literature | — | GREEN | 2026 | **ASSESS** | Colorimetric quantification of erythema and skin tone variation in rashes. Recent, and explicitly handles erythema measured across a range of skin tones -- the case where a single… |
| [Racial effects on Masimo pulse oximetry: a laboratory study](https://pubmed.ncbi.nlm.nih.gov/36370242/) | paper-only | literature | — | GREEN | 2023 | **ASSESS** | Racial effects on pulse oximetry, measured in a controlled laboratory study. Not our modality, but the cleanest available demonstration that an optical measurement through skin… |
| [Skin involvement is measurable in Dupuytrens' disease: Reliability of standardized skin elasticity measurements with Cutometer® MPA 580](https://pubmed.ncbi.nlm.nih.gov/41727349/) | paper-only | literature | — | GREEN | 2026 | **ASSESS** | Reliability of standardised skin elasticity measurement in a disease cohort. Same, in a longitudinal setting. |
| [Skin replica analysis of photodamaged skin after therapy with tretinoin emollient cream](https://pubmed.ncbi.nlm.nih.gov/1918458/) | paper-only | literature | — | GREEN | 1991 | **ASSESS** | Skin replica analysis of photodamaged skin over a course of treatment. Replica analysis is the physical reference method our texture measures approximate. |
| [Study of three complementary techniques for measuring cutaneous hydration in vivo in human subjects: NMR spectroscopy, transient thermal transfer and corneometry - application to xerotic skin and cosmetics](https://pubmed.ncbi.nlm.nih.gov/11428959/) | paper-only | literature | — | GREEN | 2000 | **ASSESS** | Three complementary techniques for measuring cutaneous hydration, compared. Method comparison on a skin property, and an honest account of why one instrument is not enough. |
| [switchablenorms/CelebAMask-HQ](https://github.com/switchablenorms/CelebAMask-HQ) | oss-repo | dataset | NOASSERTION | RED | stale | **REJECT-weights-ASSESS-code** | 30k face images with 19-class semantic part masks. Region definitions to compare against SkinRegions. Licence NOASSERTION and CelebA is research-only -- do not train a shipped… |
| [The challenge of objective scar colour assessment in a clinical setting: using digital photography](https://pubmed.ncbi.nlm.nih.gov/26562381/) | paper-only | literature | — | GREEN | 2015 | **ASSESS** | Objective scar colour assessment from clinical digital photographs. A worked account of getting a repeatable colour out of an ordinary camera in an ordinary room. |
| [The use of facial modeling and analysis to objectively quantify facial redness](https://pubmed.ncbi.nlm.nih.gov/26534767/) | paper-only | literature | — | GREEN | 2016 | **ASSESS** | Objective quantification of facial redness by facial modelling and analysis. The closest published analogue to what our erythema readout claims. |
| [The usefulness of reflectance spectrophotometric measurements during psoralens and ultraviolet A therapy for psoriasis](https://pubmed.ncbi.nlm.nih.gov/6630617/) | paper-only | literature | — | GREEN | 1983 | **ASSESS** | Reflectance spectrophotometry to track skin response over a treatment course. Early longitudinal use of the optical measure our erythema index approximates. |
| [Thomas B. Fitzpatrick (1988) — The Validity and Practicality of Sun-Reactive Skin Types I Through VI](https://doi.org/10.1001/archderm.1988.01670060015008) | paper-only | literature | — | GREEN | 1988 | **ASSESS** | The phototype scale. Recorded because it is what everyone reaches for and it is a SUN-REACTIVITY questionnaire, not a colour measurement — it cannot be read off a photograph, and… |
| [UNVERIFIED — Crossref returned no author list (2001) — Objective Methods for Assessment of Human Facial Wrinkles](https://doi.org/10.1201/9780824741396-71) | paper-only | literature | — | GREEN | 2001 | **ASSESS** | Survey of objective facial-wrinkle assessment methods — profilometry, replica, image analysis. The prior art for the line-severity score, and the source of the warning that… |
| [When Color Constancy Goes Wrong: Correcting Improperly White-Balanced Images](https://doi.org/10.1109/cvpr.2019.00163) | paper-only | literature | — | GREEN | 2019 | **ASSESS** | Correcting improperly white-balanced images after the fact. The sRGB-in, sRGB-out case, which is the only one we have. |
| [yuanming-hu/fc4](https://github.com/yuanming-hu/fc4) | oss-repo | port-reference | MIT | GREEN | stale | **HOLD** | Fully convolutional colour constancy with confidence-weighted pooling. The confidence output is the interesting half: it says where in the frame the illuminant estimate is… |
| [zhhoper/DPR](https://github.com/zhhoper/DPR) | oss-repo | port-reference | NOASSERTION | YELLOW | stale | **HOLD** | Deep portrait relighting with an explicit lighting representation. Read as illumination normalisation: the SH lighting estimate is a per-frame nuisance parameter we currently do… |

### 19.statistics (54 rows)

| Candidate | Kind | Role | Code licence | Licence verdict | Maintained | Verdict | What it is for |
| --- | --- | --- | --- | --- | --- | --- | --- |
| [A Guideline of Selecting and Reporting Intraclass Correlation Coefficients for Reliability Research](https://pubmed.ncbi.nlm.nih.gov/27330520/) | paper-only | literature | — | GREEN | 2016 | **ADOPT-reference** | Koo & Li: which ICC form to select and how to report it. The qualitative bands our ICC readout uses trace to here. Note what it actually says -- the bands are for a coefficient… |
| [AlexanderTar/LASwift](https://github.com/AlexanderTar/LASwift) | oss-repo | ship-ios | BSD-3-Clause | GREEN | stale | **ASSESS** | Linear algebra in Swift with a MATLAB-like surface. Relevant if the skin model ever needs more than dot products. |
| [arviz-devs/arviz](https://github.com/arviz-devs/arviz) | oss-repo | offline-tooling | Apache-2.0 | GREEN | active | **ASSESS** | only if pymc is adopted |
| [Bayesian Online Changepoint Detection](https://arxiv.org/abs/0710.3742) | paper-only | literature | — | GREEN | 2007 | **ADOPT-reference** | Adams & MacKay, Bayesian online changepoint detection. The method behind the online changepoint repos. Online is the right mode for an app that gains one capture at a time. |
| [blue-yonder/tsfresh](https://github.com/blue-yonder/tsfresh) | oss-repo | offline-tooling | MIT | GREEN | active | **ASSESS** | Automated time-series feature extraction with multiple-testing control. The multiple-testing control matters: we compute many measurands per capture and have no correction… |
| [bokeh/bokeh](https://github.com/bokeh/bokeh) | oss-repo | offline-tooling | BSD-3-Clause | GREEN | active | **ASSESS** | Interactive visualisation for larger series. Same role. |
| [Chuan Guo et al. (2017) — On Calibration of Modern Neural Networks](https://arxiv.org/abs/1706.04599) | paper-only | literature | — | GREEN | 2017 | **ADOPT** | Modern networks are overconfident; temperature scaling on a validation split largely fixes it. The single scalar the skin classifier fits after training. STATUS IN THIS REPO:… |
| [deepcharles/ruptures](https://github.com/deepcharles/ruptures) | oss-repo | offline-tooling | BSD-2-Clause | GREEN | active | **TRIAL** | Offline changepoint detection with several cost models and penalties. Directly applicable to a per-measurand series: 'when did this start changing' is the question a trend line… |
| [ejolly/pymer4](https://github.com/ejolly/pymer4) | oss-repo | offline-tooling | MIT | GREEN | active | **TRIAL** | Linear mixed models in Python via lme4. Repeated measures within a person is a mixed model; treating captures as independent understates the noise. |
| [Evaluation of Measurement Uncertainties of Immunoassays Analytes According to Biological Variation Databases](https://pubmed.ncbi.nlm.nih.gov/36125135/) | paper-only | literature | — | GREEN | 2022 | **ASSESS** | Evaluating measurement uncertainty for assay analytes to a published standard. The formal uncertainty-budget approach. Our confidence number is a product of coverage terms, not an… |
| [evgenyneu/SigmaSwiftStatistics](https://github.com/evgenyneu/SigmaSwiftStatistics) | oss-repo | ship-ios | MIT | GREEN | stale | **TRIAL** | Descriptive statistics, percentiles and normal distribution in pure Swift. Directly overlaps AxisStats. Worth reading for its percentile interpolation, which is the detail our own… |
| [facebook/prophet](https://github.com/facebook/prophet) | oss-repo | offline-tooling | MIT | GREEN | active | **ASSESS** | Decomposable trend/seasonality forecasting with changepoints. The changepoint half is the relevant half. Also a caution: it will happily fit a trend to noise, which is this… |
| [fairlearn/fairlearn](https://github.com/fairlearn/fairlearn) | oss-repo | offline-tooling | MIT | GREEN | active | **TRIAL** | Measures and mitigates performance disparity across groups. The gap this expansion recorded: our erythema index is an optical measurement through skin and nobody has checked… |
| [has2k1/plotnine](https://github.com/has2k1/plotnine) | oss-repo | offline-tooling | MIT | GREEN | active | **ASSESS** | Grammar of graphics in Python. Same role. |
| [hildensia/bayesian_changepoint_detection](https://github.com/hildensia/bayesian_changepoint_detection) | oss-repo | offline-tooling | MIT | GREEN | active | **TRIAL** | Adams & MacKay online changepoint detection plus offline variants. Online is the right mode for a running app: it updates per capture. |
| [holoviz/holoviews](https://github.com/holoviz/holoviews) | oss-repo | offline-tooling | BSD-3-Clause | GREEN | active | **ASSESS** | Declarative visualisation over several backends. Same role. |
| [interpretml/interpret](https://github.com/interpretml/interpret) | oss-repo | offline-tooling | MIT | GREEN | active | **ASSESS** | Glassbox models plus explanation tooling. The glassbox framing matches this codebase's preference for auditable arithmetic over a regression net. |
| [Intraclass correlations: uses in assessing rater reliability](https://pubmed.ncbi.nlm.nih.gov/18839484/) | paper-only | literature | — | GREEN | 1979 | **ADOPT-reference** | Shrout & Fleiss, the origin of the ICC forms and the reason there is more than one. AxisStats implements ICC(2,1) and ICC(3,1); this is the paper that says which one answers which… |
| [J. Martin Bland et al. (1986) — STATISTICAL METHODS FOR ASSESSING AGREEMENT BETWEEN TWO METHODS OF CLINICAL MEASUREMENT](https://doi.org/10.1016/s0140-6736(86)90837-8) | paper-only | literature | — | GREEN | 1986 | **ADOPT** | The method for agreement between two instruments. It is the correct analysis for 'does this app agree with a dermatologist', and STATE.md records that no such study exists for any… |
| [jaketmp/pyCompare](https://github.com/jaketmp/pyCompare) | oss-repo | offline-tooling | MIT | GREEN | stale | **ADOPT-reference** | Bland-Altman plots with confidence intervals, following the original method. A cross-check on our own Bland-Altman implementation, which is currently checked only against a… |
| [James Kirkpatrick et al. (2016) — Overcoming catastrophic forgetting in neural networks](https://arxiv.org/abs/1612.00796) | paper-only | literature | — | GREEN | 2016 | **ADOPT** | Elastic weight consolidation: anchor parameters by Fisher importance so new data does not erase old. On-device fine-tuning from a handful of user corrections is exactly the regime… |
| [Jounce/Surge](https://github.com/Jounce/Surge) | oss-repo | ship-ios | MIT | GREEN | stale | **TRIAL** | Swift wrapper over Accelerate for vector and matrix maths. Accelerate is already how the quality module stays fast; this is the ergonomic layer over it. |
| [marcotcr/lime](https://github.com/marcotcr/lime) | oss-repo | offline-tooling | BSD-2-Clause | GREEN | stale | **ASSESS** | Local surrogate explanations. Same question, different method. |
| [matplotlib/matplotlib](https://github.com/matplotlib/matplotlib) | oss-repo | offline-tooling | Matplotlib License (PSF-derived, BSD-compatible), at LICENSE/LICENSE | GREEN | active | **ADOPT** | figures for the validation reports; never ships |
| [maximtrp/scikit-posthocs](https://github.com/maximtrp/scikit-posthocs) | oss-repo | offline-tooling | MIT | GREEN | active | **ASSESS** | Post-hoc tests with multiple-comparison correction. Same gap as above. |
| [Measuring agreement in method comparison studies](https://pubmed.ncbi.nlm.nih.gov/10501650/) | paper-only | literature | — | GREEN | 1999 | **ADOPT-reference** | Bland & Altman's later treatment of agreement in method-comparison studies. Covers repeated measurements per subject, which is our case and not the simple one. |
| [meta-pytorch/captum](https://github.com/meta-pytorch/captum) | oss-repo | offline-tooling | BSD-3-Clause | GREEN | active | **ASSESS** | Attribution for PyTorch models. Relevant only if a neural component is ever adopted. |
| [mwaskom/seaborn](https://github.com/mwaskom/seaborn) | oss-repo | offline-tooling | BSD-3-Clause | GREEN | active | **ASSESS** | Statistical plotting with built-in estimation and error bars. Offline analysis of harvested pairs. |
| [pln-fing-udelar/fast-krippendorff](https://github.com/pln-fing-udelar/fast-krippendorff) | oss-repo | offline-tooling | GPL-3.0 | RED | active | **REJECT-license** | Krippendorff's alpha for agreement with missing data. GPL-3.0 -- RED for shipping. Relevant only offline, for rater agreement on any labelled corpus. |
| [plotly/plotly.py](https://github.com/plotly/plotly.py) | oss-repo | offline-tooling | MIT | GREEN | active | **ASSESS** | Interactive plots. Useful for eyeballing a per-measurand series before deciding what to compute. |
| [pymc-devs/pymc](https://github.com/pymc-devs/pymc) | oss-repo | offline-tooling | Apache-2.0 (read from LICENSE) | GREEN | active | **ASSESS** | a hierarchical model is the principled way to separate person from day; heavy |
| [Quantifying Test-Retest Reliability Using the Intraclass Correlation Coefficient and the SEM](https://doi.org/10.1519/15184.1) | paper-only | literature | — | GREEN | 2005 | **ADOPT-reference** | Weir: quantifying test-retest reliability with the ICC and the SEM. The canonical source for the standard error of measurement and the minimal detectable change, which is… |
| [raphaelvallat/pingouin](https://github.com/raphaelvallat/pingouin) | oss-repo | prior-art | GPL-3.0 | YELLOW | active | **REJECT-license-ASSESS-reference** | GPL-3.0; read its ICC implementation, do not link it |
| [Reference change values](https://pubmed.ncbi.nlm.nih.gov/21958344/) | paper-only | literature | — | GREEN | 2011 | **ADOPT-reference** | Reference change value: how large a difference between two serial results must be to mean anything. This is the clinical-chemistry name for exactly what Axis computes. That… |
| [Regression to the mean: what it is and how to deal with it](https://doi.org/10.1093/ije/dyh299) | paper-only | literature | — | GREEN | 2004 | **ADOPT-reference** | Barnett et al.: regression to the mean, what it is and how to handle it. Someone photographs themselves because they think something looks bad. The next reading is closer to their… |
| [Responsiveness, Smallest Detectable Change, and Minimal Important Change of the Turkish Pelvic Floor Distress Inventory-20 Following Pelvic Floor Muscle Training](https://pubmed.ncbi.nlm.nih.gov/42605162/) | paper-only | literature | — | GREEN | 2026 | **ASSESS** | Responsiveness, smallest detectable change and minimal important change, worked end to end. SDC is the quantity our per-user noise floor is trying to be. Worth copying the… |
| [scikit-learn-contrib/category_encoders](https://github.com/scikit-learn-contrib/category_encoders) | oss-repo | offline-tooling | BSD-3-Clause | GREEN | active | **ASSESS** | Encodings for categorical predictors. Relevant to the corrections corpus, where the labels are ordinal. |
| [scikit-learn-contrib/imbalanced-learn](https://github.com/scikit-learn-contrib/imbalanced-learn) | oss-repo | offline-tooling | MIT | GREEN | active | **ASSESS** | Resampling for imbalanced classes. The skin corpus is imbalanced by construction -- most faces are clear on most signs -- and a model trained without accounting for that reports… |
| [scikit-learn/scikit-learn](https://github.com/scikit-learn/scikit-learn) | oss-repo | offline-tooling | BSD-3-Clause | GREEN | active | **ADOPT-reference** | calibration curves and CV splitters that the Swift trainer reimplements |
| [scipy/scipy](https://github.com/scipy/scipy) | oss-repo | port-reference | BSD-3-Clause | GREEN | active | **ADOPT-reference-REJECT-runtime** | the reference for every statistic the change-detection story needs |
| [Selection and Reporting of Statistical Methods to Assess Reliability of a Diagnostic Test: Conformity to Recommended Methods in a Peer-Reviewed Journal](https://pubmed.ncbi.nlm.nih.gov/29089821/) | paper-only | literature | — | GREEN | 2017 | **ASSESS** | How reliability statistics are chosen and reported for a diagnostic test. A checklist to audit our own reporting against. |
| [Selective review of offline change point detection methods](https://doi.org/10.1016/j.sigpro.2019.107299) | paper-only | literature | — | GREEN | 2020 | **ADOPT-reference** | Truong, Oudre & Vayatis: selective review of offline changepoint detection. The paper behind ruptures, and the clearest account of choosing a cost function and a penalty. |
| [shap/shap](https://github.com/shap/shap) | oss-repo | offline-tooling | MIT | GREEN | active | **ASSESS** | Shapley-value attributions for a model's output. Our skin model is a small linear-ish model whose weights are trained from a corpus; attribution would say which feature drove a… |
| [sktime/sktime](https://github.com/sktime/sktime) | oss-repo | offline-tooling | BSD-3-Clause | GREEN | active | **ASSESS** | Unified time-series framework including annotation and segmentation. Mostly a comparison harness for us, not a dependency. |
| [Statistical methods for assessing agreement between two methods of clinical measurement](https://pubmed.ncbi.nlm.nih.gov/2868172/) | paper-only | literature | — | GREEN | 1986 | **ADOPT-reference** | Bland & Altman 1986, the original limits-of-agreement paper. Our Bland-Altman implementation is currently checked against a transcription of the formulas, not against this. |
| [statsmodels/statsmodels](https://github.com/statsmodels/statsmodels) | oss-repo | offline-tooling | BSD-3-Clause | GREEN | active | **ADOPT-reference** | mixed-effects models are how within-person change is actually estimated |
| [Terry K. Koo et al. (2016) — A Guideline of Selecting and Reporting Intraclass Correlation Coefficients for Reliability Research](https://doi.org/10.1016/j.jcm.2016.02.012) | paper-only | literature | — | GREEN | 2016 | **ADOPT** | Which of the ten ICC forms to report and how. Directly relevant to the repeatability study STATE.md says everything funnels into: ICC(2,1) absolute agreement is the form that… |
| [Trusted-AI/AIF360](https://github.com/Trusted-AI/AIF360) | oss-repo | offline-tooling | Apache-2.0 | GREEN | active | **ASSESS** | A larger battery of fairness metrics and mitigations. Same role; more metrics, heavier. |
| [uncertainty-toolbox/uncertainty-toolbox](https://github.com/uncertainty-toolbox/uncertainty-toolbox) | oss-repo | offline-tooling | MIT | GREEN | active | **TRIAL** | Calibration, sharpness and proper scoring for predictive uncertainty. We publish confidence numbers and have never checked whether they are calibrated. This is the toolkit that… |
| [Understanding Bland Altman analysis](https://pubmed.ncbi.nlm.nih.gov/26110027/) | paper-only | literature | — | GREEN | 2015 | **ASSESS** | A tutorial reading of Bland-Altman, including common misreadings. Useful precisely because the plot is easy to produce and easy to over-read. |
| [unit8co/darts](https://github.com/unit8co/darts) | oss-repo | offline-tooling | Apache-2.0 | GREEN | active | **ASSESS** | Forecasting and anomaly detection with backtesting built in. The backtesting discipline is the transferable part. |
| [When to use agreement versus reliability measures](https://doi.org/10.1016/j.jclinepi.2005.10.015) | paper-only | literature | — | GREEN | 2006 | **ADOPT-reference** | de Vet et al.: when to use agreement measures versus reliability measures. These are different questions and the literature conflates them constantly. Reliability is about telling… |
| [Yonatan Geifman et al. (2017) — Selective Classification for Deep Neural Networks](https://arxiv.org/abs/1705.08500) | paper-only | literature | — | GREEN | 2017 | **ADOPT** | Selective prediction with a coverage/risk trade-off. The basis for abstaining rather than guessing a skin type when entropy is high — the product needs 'I could not read this' to… |
| [zhaokg/Rbeast](https://github.com/zhaokg/Rbeast) | oss-repo | offline-tooling | NOASSERTION | YELLOW | active | **TRIAL** | Bayesian changepoint detection and decomposition; reports the probability a change is real. Reporting a probability rather than a point is the honest output for this product. C… |

<!-- END GENERATED APPENDIX -->
