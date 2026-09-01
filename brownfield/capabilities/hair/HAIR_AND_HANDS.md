# Hair and Hands — Capability Dossier


> **Added 2026-08-31, and not folded into the text below.** **2 papers** were catalogued against this capability and are *not* discussed anywhere in this dossier. They are in [`../../reports/SOURCE_CATALOG.json`](../../reports/SOURCE_CATALOG.json) (filter on `capability`), tabulated in `reports/CAPABILITY_MATRIX.md` §19, and synthesised in [`../../reports/BROWNFIELD_EXPANSION_2026-08-31.md`](../../reports/BROWNFIELD_EXPANSION_2026-08-31.md).
>
> Every one carries `NOT MEASURED` for repeatability, and the paper rows record that the full text was not read. Treat them as a verified reading list, not as evidence.

Accessed date for all live checks in this document: **2026-08-28**, unless a
different accessed-date is stamped next to a specific citation.

---

## 1. Scope

This dossier covers two lower-leverage, frequently-requested measurement
surfaces for the universal longitudinal human measurement system:

**HAIR**: hair region segmentation (scalp hair, not clothing/background),
hairline geometry and its registration across sessions, scalp visibility /
density estimation from consumer photos, the clinical gold-standard
(trichoscopy / phototrichogram / TrichoScan), the standard clinical severity
scales (Norwood-Hamilton, Ludwig/Savin) and their inter-rater reliability,
hair-count algorithms, consumer hair-tracking apps, and facial/eyebrow hair
density as a sibling problem to scalp hair.

**HANDS**: monocular 2D and 3D hand landmark/pose estimation (MediaPipe Hand
Landmarker, Apple Vision `VNDetectHumanHandPoseRequest`), 3D hand mesh
recovery and the MANO parametric hand model family (HaMeR and descendants),
hand anthropometry and photogrammetry, commercial ring/glove-sizing apps as
existence proofs for metric hand measurement from images, nail segmentation,
hand/finger swelling and volume measurement (mined from the rheumatology and
lymphedema literature), and hand vein/vascularity imaging.

**Explicitly out of scope** (boundary against neighbouring capability areas):
face geometry generally (`brownfield/capabilities/face/`), general body
segmentation and silhouette-to-circumference pipelines already implemented in
`src/analysis/body.ts` (`brownfield/capabilities/body/`), generic skin lesion
/ redness blob detection already implemented in `src/analysis/pixels.ts` and
covered by `brownfield/capabilities/skin/`, generic image registration
methodology (`brownfield/capabilities/registration/`), and depth sensing
hardware (`brownfield/capabilities/depth/`). Where hair or hand measurement
depends on those neighbouring capabilities (e.g. hairline registration needs
the same face-anchor logic as the face surface, hand swelling needs the same
per-row silhouette technique as body circumference), this document says so
but does not re-derive it.

---

## 2. Candidate table

| Name | Kind | Input | Output | Platform | License (code / weights) | Maintained | Verdict |
|---|---|---|---|---|---|---|---|
| MediaPipe Hair Segmenter | oss-model | single RGB image, 512×512 | binary hair/background mask | browser (WASM/WebGL), android, ios (via MediaPipe Tasks), python | Apache-2.0 (code) / Apache-2.0, redistributable `.tflite` weights (model card CC-BY-4.0 doc) | Active — parent repo pushed 2026-08-28 | **ADOPT** |
| MediaPipe Hand Landmarker | oss-model | single RGB image | 21 2D + 21 "world" 3D landmarks per hand, handedness | browser, android, ios, python | Apache-2.0 code / Apache-2.0 weights | Active — parent repo pushed 2026-08-28 | **ADOPT** |
| Apple Vision `VNDetectHumanHandPoseRequest` | os-api | single RGB image or video frame | 21 joint points per hand, per-point confidence | ios, macos (Vision framework) | Apple platform SDK — no separate license, bundled with OS | Active, part of iOS/macOS since iOS 14 | **ADOPT** (iOS-only fallback / cross-check) |
| face-parsing.PyTorch (BiSeNet on CelebAMask-HQ) | oss-model | single RGB face image | 19-class semantic parse incl. `hair` class | server-gpu / server-cpu (PyTorch); portable to ONNX/TFLite with work | MIT (code) / **weights trained on a non-commercial-only dataset — tainted** | Stale — last push 2023-05-21 | **HOLD** |
| CelebAMask-HQ (dataset) | dataset | — | 30k face images w/ 19-class masks incl. hair | n/a | **No repo-level code license; dataset license text is explicitly non-commercial-research-only** | Last push 2024-06-20 (repo housekeeping, not new data) | **REJECT** for any commercial product; usable only to independently retrain if you can source a commercially-licensed hair dataset instead |
| MODNet | oss-model | single RGB portrait | trimap-free alpha matte (whole person/portrait, not hair-specific) | server-gpu/cpu, portable to mobile via ONNX | Apache-2.0 code and weights | Stale-ish — last push 2024-05-06, but license is clean | **ASSESS** — usable as a general portrait matte if hair-specific segmentation under-performs on flyaways, not a hair-specific answer |
| MANO (parametric hand model) | oss-model | shape/pose parameters -> triangulated hand mesh | 3D hand mesh + implicit joint locations | server-gpu/cpu (research code), any platform if you strip to a static rig | Research code varies by wrapper repo (MIT-style) / **weights and topology are Max-Planck non-commercial-research-only, commercial license required, contact ps-license@tue.mpg.de** | Original repo (`otaheri/MANO`) last push 2023-08-31 | **HOLD** — same trap family as SMPL; only relevant if the product ever needs a full parametric hand mesh, and even then requires a paid MPI license |
| HaMeR (Hand Mesh Recovery via transformer) | oss-model | single RGB image (monocular, single view) | full 3D hand mesh + MANO pose/shape params + 2D/3D keypoints | server-gpu (needs a GPU for practical latency; not shown to run on-device) | MIT (code, `geopavlakos/hamer`) / **weights fine-tuned on MANO topology, so hand geometry output is derivative of MANO's non-commercial license and requires the same MPI commercial arrangement to ship** | Active — last push 2026-02-07 | **ASSESS** — powerful monocular sparse-view capability, but (a) inherits MANO's license trap, (b) is a research codebase needing a CUDA GPU, not shown to run in-browser or on a phone, which conflicts with the on-device/no-egress commitment |
| Ring-sizing camera apps (e.g. "Ring Sizer" class, screen-calibration method) | commercial-api / app pattern | finger photo held against phone screen, or a physical ring photographed against a calibration reference (credit card) | ring size / finger diameter in mm | ios, android (native apps, not SDKs) | Proprietary, closed apps — no code or weights to inspect | Actively sold on App Store / Play Store as of 2026 | **ASSESS** (as a proof-of-concept for the *capture protocol*, not adoptable as a library) |
| Water-displacement / disk-model hand volumetry (clinical methodology, not software) | paper-only | physical volumeter measurement | hand or limb volume in mL | n/a (clinical device) | n/a | Long-standing clinical standard | **ASSESS** — not a software candidate, but its **protocol and reported ICC values are the repeatability benchmark any camera-based swelling metric must beat or approximate** |
| Nail segmentation U-Net / DeepLabV3+ / YOLOv8 repos (NailApp, nails_segmentation, Fingernails-Segmentation) | oss-repo | single RGB hand image | binary nail mask per finger | server (training), portable to mobile via TFLite export (one repo already does this) | Mixed — most unlicensed or student projects, no formal LICENSE file found | Small, low-star, largely single-author, sporadic commits | **HOLD** — none individually vetted enough to adopt; treat as a existence-proof + starting point for retraining, not a drop-in dependency |

---

## 3. Per-candidate detail

### 3.1 MediaPipe Hair Segmenter — ADOPT

- **Canonical URL**: https://developers.google.com/edge/mediapipe/solutions/vision/image_segmenter (task page); model card at
  https://storage.googleapis.com/mediapipe-assets/Model%20Card%20-%20Hair%20Segmentation.pdf ;
  weight file at https://storage.googleapis.com/mediapipe-models/image_segmenter/hair_segmenter/float32/latest/hair_segmenter.tflite
- **Repo / version**: lives inside `google-ai-edge/mediapipe` (formerly
  `google/mediapipe`); parent monorepo confirmed via GitHub API `pushed_at:
  2026-08-28T03:00:01Z`, 36,759 stars, 549 open issues — clearly actively
  maintained as a whole, though the hair-specific model itself does not carry
  its own changelog. [independent, GitHub API, accessed 2026-08-28]
- **Accessed**: 2026-08-28.
- **What it is**: a single-class (hair vs. background) binary segmenter,
  input 512×512, float32 (no int8 quantized variant published), output is a
  per-pixel confidence/category mask. [vendor, developers.google.com,
  accessed 2026-08-28]
- **Platforms**: Android, Python, Web (WASM/WebGL via MediaPipe Tasks Web) —
  the task page does not list iOS for this specific hair-segmenter model
  the way it lists iOS for Hand Landmarker; **UNVERIFIED whether an iOS Tasks
  binding ships for `image_segmenter`/hair specifically** — the general
  Image Segmenter task does list iOS elsewhere in MediaPipe's docs, so this
  is plausibly available but not confirmed for the hair category weight
  specifically. [inference]
- **License**: content CC-BY-4.0, code samples Apache-2.0, and the `.tflite`
  weight file is distributed from Google's own `mediapipe-models` GCS bucket
  under the same terms as the rest of MediaPipe Solutions (Apache-2.0) — no
  separate non-commercial weight license was found, unlike the MANO/SMPL
  trap. This is a clean candidate. [vendor, accessed 2026-08-28]
- **Accuracy claims**: none published as IoU/F1 in the fetched documentation
  — the model card PDF was not fetched in full (only linked); treat any
  headline accuracy number for this model as `UNVERIFIED` until the model
  card PDF itself is pulled and read.
- **REPEATABILITY**: no published test-retest, CV, or TEM data found for the
  hair segmenter specifically. `REPEATABILITY: no published data found.`
  This is a per-frame semantic segmenter with no temporal or multi-shot
  consistency guarantee built in — session-to-session stability for a
  "hairline" or "scalp coverage" metric derived from it depends entirely on
  how consistently the *pose, framing, and lighting* are reproduced by the
  capture protocol, not on any property of the model itself.
- **Model size / latency**: Pixel 6 benchmark — CPU 57.90 ms, GPU 52.14 ms
  per frame. [vendor, accessed 2026-08-28] That is fast enough for
  interactive, real-time-ish capture guidance on a mid-tier 2021 Android
  phone; modern phones (2025-2026) should comfortably clear 30 fps.
- **Known failure modes** [inference, standard semantic-segmentation
  failure modes]: thin flyaway hairs and fine baby-hair at the hairline are
  systematically under-segmented by any coarse binary mask at 512×512 —
  exactly the region a hairline-recession or scalp-visibility metric cares
  about most. Dyed/very light or very dark hair against similarly-toned
  skin or background will shift the decision boundary. Braids, buns, wigs,
  hats, and product (gel, hair spray sheen) are outside the presumed
  training distribution and are a likely source of drift if a user changes
  styling between sessions — see §5.
- **Capture friction**: single frontal (or fixed-angle) selfie/photo,
  seconds, no special hardware. This is about as low-friction as any vision
  candidate in this whole dossier.
- **What it eliminates**: the segmentation step needed to isolate "hair
  pixels" for downstream density/coverage/hairline metrics. **What remains
  unsolved**: (a) turning a hair mask into a clinically meaningful density
  or count number — the model gives you an area, not a hair-shaft count;
  (b) registering the *same physical patch of scalp/hairline* across
  sessions when hair itself, by definition, changes its visual boundary
  with styling, wetness, and growth, independent of any true loss/gain
  signal (see §5, this is the central problem of the hair surface).

### 3.2 MediaPipe Hand Landmarker — ADOPT

- **Canonical URL**: https://developers.google.com/edge/mediapipe/solutions/vision/hand_landmarker
- **Paper**: Zhang et al., "MediaPipe Hands: On-device Real-time Hand
  Tracking," arXiv:2006.10214. [paper]
- **Repo / version**: `google-ai-edge/mediapipe`, same repo as above,
  confirmed active 2026-08-28. Model file:
  `storage.googleapis.com/mediapipe-models/hand_landmarker/hand_landmarker/float16/latest/hand_landmarker.task`
  (float16 quantized). [vendor, accessed 2026-08-28]
- **What it outputs**: 21 hand-knuckle landmarks in normalized image
  coordinates (x, y, relative z), **plus a second "world landmarks" output
  in real-world 3D coordinates in meters, origin at the hand's approximate
  geometric center** — this is the critical primitive for any metric hand
  measurement (finger length ratios, span, joint circumference proxies)
  because it partially factors out camera distance, unlike raw pixel
  coordinates. [vendor, accessed 2026-08-28]
- **Platforms**: Android, Web (JS), Python, iOS — confirmed on the same
  task page (all four listed explicitly, unlike the hair segmenter).
  [vendor, accessed 2026-08-28]
- **License**: Apache-2.0 code, CC-BY-4.0 docs; weights are Google's own
  training run on ~30k real images plus synthetic renders, no third-party
  dataset license entanglement found. [vendor, accessed 2026-08-28]
- **Accuracy claims**: the original paper [paper, arXiv:2006.10214] reports
  detection/tracking quality against a hand-crafted annotated dataset but
  the headline PCK/error numbers were not independently re-extracted in
  this pass — treat as `UNVERIFIED` pending a direct read of the PDF.
  Vendor's own framing is "comparatively accurate and consistent" versus
  OpenPose in informal comparisons; that is marketing language, not a
  number, and is tagged `[vendor]` accordingly.
- **REPEATABILITY**: `REPEATABILITY: no published data found` for
  test-retest / TEM / ICC on the *landmark positions themselves*. This is
  an ML keypoint detector, not a validated clinical measurement instrument
  — nobody has published a scan-rescan reliability study on MediaPipe Hand
  Landmarker world-coordinate outputs specifically. This is a real gap: any
  downstream "finger is swelling" or "hand is getting bigger" claim built
  on this landmarker inherits unknown and unbounded frame-to-frame jitter,
  which must be characterized in-house (e.g. by repeat-capturing a
  stationary hand and computing empirical CV of derived measurements)
  before shipping a trend claim to a user.
- **Latency**: Pixel 6, CPU 17.12 ms, GPU 12.27 ms — comfortably real-time.
  [vendor, accessed 2026-08-28]
- **Known failure modes** [inference / general ML-keypoint failure modes]:
  self-occlusion (fingers crossed, fist, hand partially behind object),
  motion blur, extreme lighting, non-human/gloved hands, landmark placement
  is trained for "plausible hand pose" — under occlusion the model will
  hallucinate an anatomically plausible but *wrong* joint location rather
  than reporting missing data by default (needs explicit confidence
  thresholding by the caller). z/depth ("world") coordinates are the least
  validated axis — 2D image-plane (x,y) landmark quality is far more
  battle-tested across the ecosystem than the world-coordinate 3D outputs.
- **Capture friction**: single monocular frame, no markers, no calibration
  target, sub-50ms — best-in-class on the friction axis.
- **What it eliminates**: hand/finger keypoint localization entirely, for
  free, in-browser, no server round-trip. **What remains unsolved**:
  converting landmarks to *metric* (mm/cm) measurements requires a scale
  reference (see §3.7 ring-sizer pattern) or a stereo/depth cue this model
  does not provide; finger circumference and volume (the actual clinical
  quantities for swelling) are not landmark outputs at all — you need
  silhouette width along the finger axis (reusable from
  `src/analysis/body.ts`'s per-row silhouette approach) anchored to the
  landmark skeleton.

### 3.3 Apple Vision `VNDetectHumanHandPoseRequest` — ADOPT (iOS-only cross-check / fallback)

- **Canonical URL**: https://developer.apple.com/documentation/vision/detecting-hand-poses-with-vision
  and WWDC20 session 10653, "Detect Body and Hand Pose with Vision."
- **What it is**: Apple's first-party on-device hand pose API, part of the
  Vision framework since iOS 14 / macOS 11. Returns 21 points per detected
  hand (4 joints × 4 fingers + 5 thumb points, matching the same anatomical
  scheme as MediaPipe's 21-point convention) via `VNHumanHandPoseObservation`,
  each point with a per-point confidence score. [vendor, Apple Developer
  Documentation]
- **Platforms**: iOS, iPadOS, macOS only — no Android, no Web. This is a
  strict subset of MediaPipe's platform coverage.
- **License**: bundled with the OS; no separate license text, standard
  Apple platform SDK terms.
- **Accuracy / repeatability**: `REPEATABILITY: no published data found`.
  No Apple model card with quantitative accuracy was located; third-party
  blog posts report qualitative "works well in good lighting" experience
  reports only — tagged `[anecdotal]` and not load-bearing.
- **Capture friction**: identical to MediaPipe Hand Landmarker — single
  frame, no markers.
- **Why ADOPT despite redundancy with MediaPipe**: it is free, requires no
  model download (ships in the OS, zero binary size cost, no CDN/model-file
  no-egress question at all since there is no network fetch of weights),
  and gives an independent second estimator on iOS that can be used for
  agreement-based confidence gating (if MediaPipe and Vision agree closely
  on a frame, trust the landmark; if they diverge, flag low-confidence)
  without any additional licensing or privacy cost. This is a pure upside
  addition on Apple platforms specifically.
- **What remains unsolved**: same as MediaPipe — no metric scale, no 3D
  world coordinates (Vision's hand pose is 2D image-plane only, no
  z/depth), no repeatability literature.

### 3.4 face-parsing.PyTorch (BiSeNet / CelebAMask-HQ) — HOLD

- **Canonical URL**: https://github.com/zllrunning/face-parsing.PyTorch
- **Repo state**: confirmed via GitHub API `pushed_at: 2023-05-21T14:00:45Z`,
  2,586 stars, 43 open issues, not archived. [independent, GitHub API,
  accessed 2026-08-28] — over three years stale as of today.
- **Code license**: MIT, confirmed by directly fetching the repo's LICENSE
  file raw content. [independent, accessed 2026-08-28]
- **Weights / training-data license — the trap**: the shipped pretrained
  weights are trained on CelebAMask-HQ, whose dataset license explicitly
  states (quoted from the dataset repo, `switchablenorms/CelebAMask-HQ`):
  *"The CelebAMask-HQ dataset is available for non-commercial research
  purposes only"* and *"You agree not to reproduce, duplicate, copy, sell,
  trade, resell or exploit for any commercial purposes, any portion of the
  images and any portion of derived data."* [vendor, dataset license text,
  accessed 2026-08-28]. A model's weights are themselves "derived data"
  from the training images under most reasonable readings of that clause,
  which means **the MIT code license does not launder the non-commercial
  restriction on the pretrained checkpoint** — same trap class as SMPL,
  flagged per the mandate. Using this specific pretrained checkpoint in a
  commercial product is a real legal risk; retraining BiSeNet's
  architecture (which is MIT and fine) from scratch on a commercially
  licensed or self-collected face dataset would clear the trap, at the
  cost of doing your own data collection and labeling.
- **Why HOLD not REJECT**: the *architecture* is legitimate open-source and
  the 19-class parsing scheme (including a `hair` class, plus separate
  `l_brow`/`r_brow` classes usable for eyebrow density) is exactly the
  granularity this product wants for hairline + eyebrow work. It's a good
  reference architecture to retrain, not a deployable checkpoint.
- **REPEATABILITY**: no published data found, and moot given the license
  block on the shipped weights.

### 3.5 MANO parametric hand model — HOLD

- **Canonical URL**: https://mano.is.tue.mpg.de/ ; license page
  https://mano.is.tue.mpg.de/license.html
- **What it is**: a low-dimensional (shape + pose parameter) statistical
  hand mesh model from Max Planck Institute (Romero, Tzionas, Black,
  SIGGRAPH Asia 2017), the hand analogue of SMPL for bodies — this is
  explicitly the trap family the mandate calls out.
- **License — verified directly from the license page**: *"Any other use,
  in particular any use for commercial, pornographic, military, or
  surveillance, purposes is prohibited"* and the permitted use is *"the
  sole purpose of performing non-commercial scientific research,
  non-commercial education, or non-commercial artistic projects."*
  Commercial licensing requires contacting `ps-license@tue.mpg.de`
  directly — no public price list found. [vendor, mano.is.tue.mpg.de,
  accessed 2026-08-28]
- **Downstream consequence**: every hand-mesh-recovery repo in the current
  research ecosystem (HaMeR, MANOTorch, OakInk-HMR, Dyn-HaMR, etc.) requires
  the user to separately register at mano.is.tue.mpg.de and download
  `MANO_RIGHT.pkl`/`MANO_LEFT.pkl` at install time — the MIT license on the
  *code* of these repos is real, but the model topology and blend-shape
  basis they operate on is not redistributable and is non-commercial-only.
  Confirmed directly in the HaMeR repo's own install instructions
  ("you also need to download the MANO model... register to get access").
  [independent, GitHub, accessed 2026-08-28]
- **Verdict rationale**: HOLD rather than REJECT because a full
  parametric 3D hand mesh (versus sparse 21-point landmarks) genuinely adds
  value for volume/swelling estimation (mesh gives an enclosed volume;
  landmarks alone do not) — but shipping it commercially needs either (a) a
  paid MPI commercial license, or (b) waiting for/adopting a
  permissively-licensed MANO-alternative hand model (none identified in
  this pass — this is an open gap, see §7).

### 3.6 HaMeR (Hand Mesh Recovery via transformers) — ASSESS

- **Canonical URL**: https://geopavlakos.github.io/hamer/ ; repo
  `geopavlakos/hamer` (canonical; other GitHub accounts host forks/mirrors
  under similar names — verify you're pointed at the geopavlakos org before
  trusting any fork).
- **Repo state**: confirmed via GitHub API `pushed_at: 2026-02-07T18:04:04Z`,
  1,124 stars, 29 open issues, not archived — actively maintained.
  [independent, GitHub API, accessed 2026-08-28]
- **Code license**: MIT, confirmed present as `LICENSE.md` in repo.
  [independent, accessed 2026-08-28]
- **Weights license**: the pretrained HaMeR checkpoint itself is not
  separately licensed in the repo docs, but it is fine-tuned to emit MANO
  pose/shape parameters and depends on the MANO topology file
  (`MANO_RIGHT.pkl`) at inference time — so even though HaMeR's *own* code
  and its *own* trained weights carry MIT, you cannot run inference or use
  the mesh output without agreeing to MANO's non-commercial license for
  the topology file it deforms. **Net effective license for shipping a
  HaMeR-derived hand mesh in a commercial product: blocked by MANO, same
  as §3.5.**
- **Input / output**: single RGB image, monocular, single view — this is
  exactly the "information-gained per friction" sweet spot the product
  brief wants (no multi-view rig). Output: full 3D hand mesh + MANO
  pose/shape parameters + 2D/3D keypoints.
- **Accuracy claims**: paper claims "significantly increased accuracy and
  robustness compared to previous work" on standard 3D hand pose
  benchmarks (FreiHAND, HO3D). [vendor/paper framing — exact MPJPE numbers
  were not independently re-extracted in this pass; `UNVERIFIED` pending a
  direct read of the CVPR 2024 paper's tables]
- **REPEATABILITY**: `REPEATABILITY: no published data found.` Like every
  other single-view mesh-recovery model in this space, HaMeR is evaluated
  on absolute pose accuracy against ground-truth-annotated benchmark
  frames, never on repeat-capture-of-the-same-hand stability. This is a
  structural gap across the entire 3D hand mesh literature, not specific
  to HaMeR.
- **Hardware**: research repo, PyTorch, designed and benchmarked on
  server-class GPUs; no evidence found of a shipped mobile/on-device
  (CoreML/TFLite/ONNX-mobile) export, which is a serious mismatch against
  this product's on-device, no-egress architecture. Running HaMeR would
  mean either (a) shipping user hand images to a server (architectural
  cost the product brief explicitly flags as large), or (b) a nontrivial
  unowned engineering effort to distill/export/quantize it for on-device
  use, with no guarantee that would preserve accuracy.
- **Capture friction**: excellent in principle (monocular, single frame) —
  but the on-device requirement and MANO license both currently block
  adoption in this product's architecture.

### 3.7 Ring-sizing camera apps (existence proof, not a library) — ASSESS

- **Pattern observed**: the dominant consumer technique is *not* general
  photogrammetry — it is **screen-calibrated overlay measurement**. The
  user places a physical ring flat against the phone's screen, and either
  (a) the app has the user calibrate pixel-to-mm using a known reference
  object (a credit card, 85.6 mm standard width, placed on the same
  screen), then measures the ring's inner diameter in screen pixels
  converted through that calibration, or (b) the user matches an
  on-screen adjustable digital circle to the ring's inner edge by eye/touch
  and reads off the size from the slider position. [independent, multiple
  app-store listings and vendor blog posts describing the same technique,
  accessed 2026-08-28 — tagged `[vendor]`/`[anecdotal]` since these are
  marketing pages, not validated studies]
- **Claimed accuracy**: one vendor claims "within ±0.2mm... comparable to a
  jeweler's physical sizing mandrel." [vendor, DHB Apps blog, accessed
  2026-08-28] — no independent validation study located; treat as
  unverified marketing.
- **Why this matters for the product**: this is the cleanest available
  demonstration that *metric* (not just relative) measurement from a phone
  camera/screen is commercially viable **only when a known physical
  reference object or a screen-calibrated geometry is in the frame or in
  contact with the device**. It is NOT evidence that unconstrained
  markerless monocular photos (e.g. a photo of a bare hand from arbitrary
  distance) can yield ring-size-grade metric accuracy — none of the apps
  surveyed attempt that; they all require either screen contact or a
  reference object. This directly informs the hand-swelling/finger-girth
  capture protocol below (§4): if the product wants millimeter-grade
  finger circumference trending, it likely needs the same screen-contact
  or reference-card trick, not bare-handed MediaPipe landmarks alone.
- **Verdict**: ASSESS as a *capture-protocol pattern* to borrow, not an
  adoptable SDK — these are closed consumer apps with no public API,
  library, or license to depend on.

### 3.8 Clinical hand/finger swelling literature (rheumatology + lymphedema) — mined for methodology

- **Finger joint circumference in rheumatoid arthritis**: classic
  methodology papers (Hart/Huskisson-era, e.g. "Measurement of proximal
  interphalangeal joint circumference in rheumatoid arthritis: one joint or
  ten?" and "Evaluation of digital joint circumference measurements in
  rheumatoid arthritis") establish that **serial jeweler's-ring-gauge or
  tape circumference measurement of a single representative PIP joint
  tracks disease activity about as well as measuring all ten**, i.e. the
  clinical literature already validated "measure the worst/most
  representative digit, not the whole hand" as a friction-reducing
  protocol decades before this product's design principle existed. [paper,
  PubMed abstracts, accessed 2026-08-28 — exact ICC/CV numbers not
  independently re-extracted from full text in this pass, `UNVERIFIED`
  pending full-text access]
- **Hand volume for lymphedema — water displacement is the historical gold
  standard, with excellent published reliability**: intrarater ICC
  0.98–0.99 and interrater ICC 0.99 for a simplified water-displacement
  instrument in upper-extremity volumetry; standard error of measurement
  for water volumetry reported at 3.6% (σ = 0.7%) in one source; Perometer
  (optoelectronic, contactless) vs. water volumetry concordance Rc = 0.88
  in a hand-volume-specific comparison (Lee et al., "Reliability and
  Concurrent Validity of the Perometer for Measuring Hand Volume in Women
  With and Without Lymphedema"). [independent/paper, multiple PubMed/PMC
  sources surfaced via search, accessed 2026-08-28 — full-text figures not
  independently re-verified, treat headline ICC numbers as `[paper]`-tagged
  pending direct full-text confirmation]
- **What this means for a camera-only system**: this is the single
  strongest repeatability benchmark in the entire hands surface — ICC ≥
  0.98 for volume, achieved with a physical displacement tank. A
  camera-based volume/girth estimate (silhouette-width-around-the-finger,
  the same technique already implemented for limbs in `src/analysis/body.ts`)
  should be validated against this bar, not against an absolute-accuracy
  number. No published study was found benchmarking a monocular
  camera-based hand/finger volumetry pipeline against water displacement —
  **this is an open gap**, and represents a legitimate, differentiated
  research contribution the product could make itself (capture two
  photos, derive a girth trend, and internally validate scan-rescan CV
  against a own water-displacement or tape-measure calibration set).

### 3.9 Trichoscopy / phototrichogram / TrichoScan — clinical gold standard, mined for protocol and repeatability

- **What it requires** (this is the "studio hardware" comparison point the
  mandate wants stated explicitly): a dermatoscope/macro lens attachment
  (10–70× magnification), for full phototrichogram protocol a **small
  area of scalp is shaved or hair-dyed** to make individual hair shafts
  countable and to distinguish anagen/telogen phase by regrowth over 2–3
  days, then two photographs are taken of the *same marked spot* days
  apart. [paper/independent, Indian Journal of Dermatology, Venereology
  and Leprology review article on phototrichogram methodology, accessed
  2026-08-28] This is dramatically higher friction than anything else in
  this dossier — shaving/dyeing a scalp patch and a multi-day protocol is
  simply not compatible with a daily/weekly consumer check-in, and is
  flagged loudly per the mandate's friction principle: **this gold
  standard is fundamentally incompatible with the product's capture-
  friction budget** and should be treated as a validation reference only
  (e.g. to spot-check the consumer pipeline once), never as the shipped
  consumer protocol.
- **Reported accuracy/repeatability of automated variants**: one
  comparative study found automatic (TrichoScan-style) measurement
  deviates from ground truth by an average of 12% ± 2%, and mean total
  hair density was significantly *underestimated* by phototrichogram
  relative to a manual reference (181 vs. 237 hairs/cm²) in one dataset.
  For trichoscopy image analysis specifically, average error in
  determining *terminal hair count change* was 9% ± 1% for automatic
  assessment with manual correction, and improved to 0.4% ± 0.2% for
  **hair-to-hair matched** images — i.e., when the *exact same follicles*
  are re-identified frame to frame (the "match this exact patch of scalp"
  registration problem), error collapses by roughly 20×. [paper,
  "Efficiency of Hair Detection in Hair-to-Hair Matched Trichoscopy," PMC,
  accessed 2026-08-28] **This is the single most load-bearing repeatability
  number in this dossier**: it is direct, quantitative, published evidence
  that longitudinal sensitivity for hair-count/density change is
  overwhelmingly a *registration* problem (can you re-find the same
  follicles/patch?), not a *segmentation-model-accuracy* problem — exactly
  principle #1 in the product brief, independently validated by dermatology
  literature.
- **REPEATABILITY, summarized explicitly per the mandate**:
  - Hair-to-hair matched trichoscopy, automatic count-change error: **0.4%
    ± 0.2%** [paper, PMC9485951]
  - Unmatched/naively re-photographed automatic assessment: **9% ± 1%**
    error [paper, same source]
  - Fully automatic (no manual correction) phototrichogram vs. ground
    truth: **~12% ± 2%** deviation, with a systematic underestimation bias
    of total density (181 vs. 237 hairs/cm² in one dataset) [paper,
    secondary source citing the same literature]
  - Interpretation for this product: a consumer app that cannot guarantee
    hair-to-hair (i.e. exact-patch) registration between sessions should
    expect roughly **20× worse** longitudinal sensitivity than the
    clinical best case, and should budget its trend-detection thresholds
    (smallest detectable change) accordingly rather than assuming
    clinical-grade precision.

### 3.10 Norwood-Hamilton scale and Ludwig scale — clinical severity scales, inter-rater reliability

- **Norwood-Hamilton**: one cited reliability study (Guarrera et al. style
  design — 7 dermatologists + 16 residents classifying 43 photographs,
  then a follow-up with 8 appraisers on 56 photographs repeated 3 months
  later) found **ICC = 0.63–0.68** for inter-rater concordance in the
  first study, and **poor repeatability** on 3-month test-retest in the
  second, "without any significant difference between dermatologists and
  dermatology residents." Conclusion as summarized: "reliability of [the
  Hamilton-Norwood scale] is unsatisfactory even in the hands of expert
  appraisers." [independent, summarized from PMC2938573 via search
  snippet — the full paper itself could not be directly fetched in this
  pass due to a cookie-consent wall; treat the ICC figures as `[paper]`
  pending direct full-text confirmation, but the qualitative conclusion is
  corroborated by the general dermatology-literature consensus surfaced
  independently, e.g. the Wikipedia summary of Guarrera et al. 2009 stating
  "only moderate agreement among dermatologists classifying the same
  patients."]
- **Ludwig scale (female pattern)**: search results independently and
  consistently describe "modest inter-rater reliability" and specific
  difficulty at the Stage I/II boundary, with commentary suggesting
  "refined protocols or potential AI-driven evaluations" are needed — no
  specific ICC/kappa number was located for Ludwig specifically in this
  pass. `UNVERIFIED` for a precise numeric value; qualitative consensus
  (limited reliability) is corroborated across multiple independent
  sources.
- **Why this matters**: **an ordinal clinical scale with human-rater ICC
  of ~0.63–0.68 is a *worse* longitudinal instrument than a continuous,
  automated pixel-based coverage/density metric could in principle be**,
  provided the automated metric's own scan-rescan noise is characterized
  and is smaller than the scale's inter-rater noise floor. This argues for
  building a continuous scalp-coverage-percentage or hair-density-per-cm²
  metric rather than trying to have the system output a discrete
  Norwood/Ludwig stage — a discrete stage output would inherit the scale's
  own ~0.65 ICC ceiling even with a perfect underlying model, whereas a
  continuous metric is not bounded by that human-rater noise floor.

### 3.11 HairMetrix (Canfield Scientific) — commercial-sdk/device, reference point only

- **Canonical URL**: https://www.canfieldsci.com/imaging-systems/hairmetrix/
- **What it is**: an AI-driven clinical trichoscopy device/software
  ("VEOS HairMetrix") offering unclipped (no-shave) trichoscopy analysis —
  hair count, follicle count, average hair width, terminal-to-vellus
  ratio — at 15×–200× magnification with a dedicated 5-megapixel imaging
  head. [vendor, canfieldsci.com and App Store listing, accessed
  2026-08-28]
- **Why this is not adoptable**: it is a **dedicated hardware imaging
  device** (a handheld dermatoscope-class camera head), not a phone-camera
  software pipeline — it removes the shaving/dyeing requirement of
  classic phototrichogram (genuine friction improvement over the clinical
  gold standard) but still requires purchasing Canfield's proprietary
  imaging hardware and is priced/positioned for clinics, not consumers.
  No independent peer-reviewed validation study was located in this pass;
  all accuracy framing found is vendor marketing copy and is tagged
  `[vendor]` accordingly.
- **Relevance to this product**: useful as a **ceiling reference** — it
  represents what's achievable with a dedicated macro lens and controlled
  magnification, useful for framing how much accuracy/precision a
  phone-only pipeline is necessarily giving up. Not a candidate to adopt
  or integrate.

---

## 4. Compositions

- **BEST MONOLITHIC**: MediaPipe Tasks (Hair Segmenter + Hand Landmarker)
  alone. Both ship from the same Apache-2.0 monorepo, both run in-browser
  via the same WASM runtime already presumably used elsewhere in this
  codebase for on-device CV, and both avoid any licensing trap. This single
  vendor covers segmentation-for-hair and landmarks-for-hands with one
  dependency family and zero server calls.

- **BEST COMPOSED**: MediaPipe Hair Segmenter (hair mask) feeding a
  custom hairline-extraction routine (topmost hair-mask boundary per
  column, the same "per-row silhouette" idea already used for body
  circumference in `src/analysis/body.ts`, just transposed to columns) +
  MediaPipe Hand Landmarker (skeleton) feeding a custom per-row silhouette
  width measurement anchored between landmark pairs (reusing the existing
  ellipse-circumference math in `src/analysis/body.ts` at finger/wrist
  scale) for hand/finger girth and swelling trends. This composition
  reuses the repo's own existing classical-CV primitives rather than
  adopting any new heavyweight dependency, and keeps everything on-device.

- **BEST COMMERCIAL MVP**: none of the surveyed commercial SDKs (HairMetrix,
  ring-sizer apps) are integrable APIs — they are closed consumer
  apps/hardware. There is no commercial SDK candidate to recommend here;
  the honest answer is that MediaPipe (free, Apache-2.0) is *already* the
  fastest path to an MVP, so "commercial MVP" and "best composed" converge
  on the same answer for this surface.

- **BEST OPEN SELF-HOSTED**: HaMeR, if and only if (a) a commercial MANO
  license is separately negotiated with MPI, and (b) the product accepts a
  server-GPU architecture for the hand-mesh path specifically (breaking
  the no-egress commitment for that one feature, or running a
  user-controlled/self-hosted GPU inference box). Given the product's
  stated privacy posture, this is a real architectural cost to flag, not a
  free upgrade — recommend treating this as a future/optional enhancement
  behind an explicit, separately-consented "cloud hand-mesh" opt-in
  feature, not a default pipeline component.

- **BEST MOBILE**: Apple Vision `VNDetectHumanHandPoseRequest` on iOS
  (zero download, ships in-OS) composed with MediaPipe Hand Landmarker on
  Android/Web where Vision isn't available — i.e. platform-branch the hand
  pose source, keep MediaPipe as the universal hair segmenter on all
  platforms since Apple has no equivalent first-party hair API.

---

## 5. Longitudinal verdict

**Hair.** Would this detect a small within-person change over weeks? —
**Only if registration is solved; otherwise no.** The trichoscopy
literature gives a direct, quantitative answer to this exact question: the
same underlying image-analysis approach goes from ~9% error to ~0.4% error
purely by matching the *exact same hair follicles* frame to frame instead
of re-detecting hair generically each time (§3.9). The dominant error term
for hair is **not** the segmentation model — MediaPipe's hair mask is a
solved, fast, cheap primitive — it is **registration** (can the system
re-find the identical patch of scalp/hairline across sessions?) confounded
by **styling** (wet vs. dry hair, product, parting, recent haircut) which
changes the *visible* hair boundary independent of any true gain/loss
signal, by **hairstyle changes** the user makes intentionally, and by
**capture pose/lighting/hair-wetness** at time of photo. This bias is
**not stable, it actively drifts** with every haircut, hair-wash, and
change in overhead-vs-frontal lighting — this is the "epsilon(t) moves"
fatal case flagged in the product brief's principle #1, not the benign
constant-offset case. A workable hair-tracking feature therefore needs an
explicit, enforced capture protocol (same time-since-wash, same parting,
same fixed head pose relative to camera, ideally using face landmarks as a
stable anchor to re-derive the hairline search region every time) far more
than it needs a better segmentation model.

**Hands.** Would this detect a small within-person change over weeks? —
**Landmark position: yes, for pose/gesture tasks, but with unknown jitter
magnitude (no published repeatability data — a real gap that should be
measured in-house before shipping any hand-size trend claim).** **Metric
girth/volume (the actual "are my hands/fingers swelling" question): not
reliably, without either (a) a fixed physical scale reference in-frame
(ring-sizer-style screen calibration, or a credit-card-sized reference
card, see §3.7) or (b) stereo/multi-frame depth recovery not provided by
any monocular landmark model here.** The dominant error term for
camera-based hand-girth measurement is **scale ambiguity** (a monocular
camera cannot tell a large hand far away from a small hand close up
without a reference object) compounded by **hand pose** (fingers spread
vs. together changes apparent silhouette width at a joint) and
**segmentation boundary noise** at the finger-background edge, which
matters disproportionately at the sub-centimeter scale that clinically
meaningful finger swelling actually occurs at (compare: the clinical
water-displacement literature achieves ICC 0.98–0.99, a bar no monocular
camera pipeline surveyed here has been shown to approach). Bias here is
potentially **stable** if capture distance and hand pose are rigidly
standardized by the capture UI (e.g., "place your hand flat on a table,
palm down, at a fixed marked distance from the phone propped in a
consistent stand") — but is **fatally unstable** if the user free-hands
the photo at varying distance and pose session to session, which is the
default/likely behavior without an enforced protocol.

---

## 6. Kill list

- **MANO (raw, `otaheri/MANO` and upstream MPI release)** — research-only
  weights license family (SMPL trap); requires paid commercial license
  from Max Planck Institute for any commercial shipping; also stale
  (last push 2023-08-31).
- **HaMeR (as a shipped feature)** — inherits the MANO license block via
  its dependency on `MANO_RIGHT.pkl`/`MANO_LEFT.pkl`; also server-GPU-class
  compute, not shown to run on-device, conflicting with the no-egress
  architecture commitment. Kept at ASSESS not REJECT because a future
  paid-license, server-opt-in path is conceivable, but not adoptable as-is.
- **face-parsing.PyTorch pretrained checkpoint** — abandoned (last push
  2023-05-21) and its weights are derived from CelebAMask-HQ, whose
  license explicitly forbids commercial exploitation of "derived data."
  Architecture is fine to reimplement from scratch on different data;
  the shipped checkpoint is not.
- **CelebAMask-HQ dataset** — explicitly non-commercial-research-only by
  its own license text; unusable to source training data for a commercial
  hair/face-parsing model without a separate commercially licensed dataset.
- **ML Kit "hair segmentation"** — does not exist as advertised; ML Kit's
  actual offering is general selfie/person segmentation (foreground vs.
  background), not a hair-specific class. Worse than MediaPipe's dedicated
  Hair Segmenter for this exact task — no metric scale, no hair class.
- **Nail segmentation student/hobby repos (NailApp, nails_segmentation,
  Fingernails-Segmentation, sumamCodes/Nail-Segmentation)** — no
  independently verifiable license, tiny/single-author repos with no
  evidence of active maintenance or production hardening; usable only as
  architecture reference for an in-house retrain, not as a dependency.
  Reason: unreproducible / license unclear / no metric scale on their own.
- **HairMetrix (Canfield)** — studio/clinical hardware (dedicated
  dermatoscope camera head), priced and positioned for clinics; not a
  software library or SDK integrable into a phone-camera consumer product.
  Reason: studio hardware.
- **Full phototrichogram / classic TrichoScan protocol** — requires
  shaving or dyeing a scalp patch and a multi-day (2–3 day) regrowth
  interval between the two reference photos. Reason: friction — flatly
  incompatible with a consumer daily/weekly check-in product, useful only
  as an occasional independent validation reference, never as the shipped
  protocol.
- **Water-displacement volumetry (as a shipped feature)** — requires a
  physical volumeter tank; not a camera-based technique at all. Reason:
  studio/clinical hardware — retained only as the repeatability benchmark
  a camera-based technique should be validated against, not as something
  to ship.
- **MODNet** — clean license (Apache-2.0 both code and weights) but is a
  general portrait/person matting model, not hair-specific, and is
  somewhat stale (last push 2024-05-06); MediaPipe's dedicated Hair
  Segmenter is a better fit for the specific hair-class task. Kept at
  ASSESS rather than REJECT only as a fallback for flyaway-hair matting
  quality if MediaPipe's binary mask proves too coarse in practice.

---

## 7. Open gaps

1. **No permissively-licensed parametric hand mesh model exists.** Every
   MANO-topology-based mesh recovery method (HaMeR and its many
   derivatives) inherits the MANO non-commercial license. If the product
   ever needs true 3D hand volume (not just 2D silhouette-derived proxy
   volume), this is a hard blocker requiring either a paid MPI license or
   a wait for/investment in an alternative permissively-licensed hand mesh
   topology — none was identified in this research pass.

2. **No published repeatability/TEM/CV data exists for any monocular
   camera-based hand girth or volume measurement pipeline against a
   clinical reference (water displacement, Perometer).** This is a
   genuine, fillable research gap the product itself is positioned to
   close — but it means today there is no third-party number to cite for
   "how good could a phone-camera swelling tracker be," only the clinical
   instrument's own reliability (ICC 0.98–0.99) as an upper-bound target.

3. **No published test-retest/jitter characterization exists for
   MediaPipe Hand Landmarker or Apple Vision hand-pose landmark positions**
   under controlled repeat-capture of a stationary hand. This needs to be
   measured in-house (repeat-photograph a hand on a fixed rig N times,
   compute per-landmark coordinate CV) before any trend claim built on
   raw landmark distances is exposed to a user as meaningful.

4. **Hairline/scalp registration across styling changes is unsolved by any
   surveyed technology.** No segmentation model, scale, or app in this
   dossier addresses "the user got a haircut / changed their part / wore
   their hair wet vs. dry between scan A and scan B" — this is a capture-
   protocol and possibly a face-landmark-anchoring problem (borrow from
   `brownfield/capabilities/face/`), not a segmentation-model problem, and
   remains fully open.

5. **Visible-light hand/finger vascularity assessment is essentially
   unstudied**, confirming the mandate's own framing — the vein-imaging
   literature located during this pass is overwhelmingly NIR
   (near-infrared, requires dedicated NIR illumination/sensor hardware not
   present on a standard phone), and no visible-light-RGB vascularity
   measurement technique with any repeatability data was found. This
   remains a genuine open research gap, not merely an unadopted-but-solved
   problem.

6. **Beard and eyebrow density as distinct measurement targets were not
   found to have any dedicated published methodology** beyond generically
   reusing a face-parsing model's eyebrow/facial-hair class masks (e.g.
   the `l_brow`/`r_brow`/hypothetical beard classes in BiSeNet-style face
   parsers) and applying the same pixel-density logic as scalp hair. No
   validation, repeatability, or consumer-app precedent specific to beard
   or eyebrow density tracking was located in this pass — treat as an
   unvalidated extrapolation of the scalp-hair approach, not a separately
   evidenced capability.

7. **iOS availability of the MediaPipe hair-segmenter model specifically**
   was not conclusively confirmed (the Hand Landmarker task page lists iOS
   explicitly; the Image Segmenter/hair page listed Android/Python/Web but
   iOS was not confirmed in the same fetch) — needs a direct check of
   MediaPipe's iOS Tasks API coverage before assuming parity across
   platforms.

---

## 8. Sources

- MediaPipe Hand Landmarker task guide — https://developers.google.com/edge/mediapipe/solutions/vision/hand_landmarker (accessed 2026-08-28)
- MediaPipe Image Segmenter / Hair Segmenter task guide — https://developers.google.com/edge/mediapipe/solutions/vision/image_segmenter (accessed 2026-08-28)
- MediaPipe Hair Segmentation model card (PDF, linked not fully fetched) — https://storage.googleapis.com/mediapipe-assets/Model%20Card%20-%20Hair%20Segmentation.pdf (linked, accessed 2026-08-28)
- MediaPipe Hands paper — Zhang et al., "MediaPipe Hands: On-device Real-time Hand Tracking," arXiv:2006.10214 — https://arxiv.org/pdf/2006.10214 (accessed 2026-08-28)
- `google-ai-edge/mediapipe` GitHub repo metadata via GitHub API — https://api.github.com/repos/google-ai-edge/mediapipe (accessed 2026-08-28)
- Apple Vision hand pose documentation — https://developer.apple.com/videos/play/wwdc2020/10653/ and https://www.createwithswift.com/detecting-hand-pose-with-the-vision-framework/ (accessed 2026-08-28)
- face-parsing.PyTorch repo — https://github.com/zllrunning/face-parsing.PyTorch and its raw LICENSE file — https://raw.githubusercontent.com/zllrunning/face-parsing.PyTorch/master/LICENSE (accessed 2026-08-28); GitHub API metadata via https://api.github.com/repos/zllrunning/face-parsing.PyTorch (accessed 2026-08-28)
- CelebAMask-HQ dataset repo and license text — https://github.com/switchablenorms/CelebAMask-HQ (accessed 2026-08-28); GitHub API metadata via https://api.github.com/repos/switchablenorms/CelebAMask-HQ (accessed 2026-08-28)
- MODNet repo — https://github.com/ZHKKKe/MODNet and its LICENSE — https://github.com/ZHKKKe/MODNet/blob/master/LICENSE (accessed 2026-08-28); GitHub API metadata via https://api.github.com/repos/ZHKKKe/MODNet (accessed 2026-08-28)
- MANO model and license — https://mano.is.tue.mpg.de/ and https://mano.is.tue.mpg.de/license.html (accessed 2026-08-28); `otaheri/MANO` GitHub API metadata via https://api.github.com/repos/otaheri/MANO (accessed 2026-08-28)
- HaMeR repo and project page — https://geopavlakos.github.io/hamer/ and https://github.com/geopavlakos/hamer (accessed 2026-08-28); GitHub API metadata via https://api.github.com/repos/geopavlakos/hamer (accessed 2026-08-28)
- Phototrichogram methodology review — Indian Journal of Dermatology, Venereology and Leprology, "Phototrichogram" — https://ijdvl.com/phototrichogram/ (accessed 2026-08-28)
- Hair-to-hair matched trichoscopy repeatability study — "Efficiency of Hair Detection in Hair-to-Hair Matched Trichoscopy," PMC9485951 — https://www.ncbi.nlm.nih.gov/pmc/articles/PMC9485951/ (accessed 2026-08-28)
- TrichoScan automated digital image analysis critique — "Automated Digital Image Analysis (TrichoScan®) for Human Hair Growth Analysis: Ease versus Errors," PMC3002414 (accessed 2026-08-28)
- Norwood scale reliability — Wikipedia summary of Guarrera et al. reliability findings, https://en.wikipedia.org/wiki/Norwood_scale (accessed 2026-08-28), and PMC2938573, "Reliability of Hamilton-Norwood Classification" — https://pmc.ncbi.nlm.nih.gov/articles/PMC2938573/ (linked, full text blocked by cookie wall at fetch time, accessed 2026-08-28)
- Ludwig scale reliability commentary — aggregated from multiple secondary sources (Shapiro Medical, Solve Clinics, Cosmedica) describing modest inter-rater reliability; no primary study located — all tagged `[anecdotal]`/secondary (accessed 2026-08-28)
- HairMetrix (Canfield Scientific) — https://www.canfieldsci.com/imaging-systems/hairmetrix/ and App Store listing https://apps.apple.com/us/app/veos-hairmetrix/id6746340298 (accessed 2026-08-28)
- ML Kit selfie segmentation documentation — https://developers.google.com/ml-kit/vision/selfie-segmentation (accessed 2026-08-28)
- Ring-sizing camera app pattern — DHB Apps blog, "How to Measure Ring Size With Phone App" — https://dhb-apps.com/blog/how-to-measure-ring-size-with-phone-app (accessed 2026-08-28, vendor/anecdotal)
- Finger joint circumference methodology in RA — PubMed abstracts, "Measurement of proximal interphalangeal joint circumference in rheumatoid arthritis: one joint or ten?" https://pubmed.ncbi.nlm.nih.gov/3828663/ and "Evaluation of digital joint circumference measurements in rheumatoid arthritis" https://pubmed.ncbi.nlm.nih.gov/4769065/ (accessed 2026-08-28)
- Hand volume / lymphedema volumetry reliability — Lee et al., "Reliability and Concurrent Validity of the Perometer for Measuring Hand Volume in Women With and Without Lymphedema," https://journals.sagepub.com/doi/abs/10.1089/lrb.2010.0021 ; simplified water displacement instrument reliability, Archives of Physical Medicine and Rehabilitation, https://www.archives-pmr.org/article/S0003-9993(04)00286-2/fulltext ; upper-limb lymphedema reliability/limits-of-agreement study, https://pubmed.ncbi.nlm.nih.gov/17539462/ (linked, full text blocked by cookie wall at fetch time, accessed 2026-08-28)
- Nail segmentation repos — https://github.com/ZariaRiv/NailApp, https://github.com/ademakdogan/nails_segmentation, https://github.com/sumamCodes/Nail-Segmentation, https://github.com/Golbstein/Fingernails-Segmentation (accessed 2026-08-28)
- Smartphone photogrammetry anthropometry accuracy review — "Smartphone and tablet-based 3D scanner for anthropometric assessments in adults: a systematic review," BioMedical Engineering OnLine, https://link.springer.com/article/10.1186/s12938-025-01480-8 (accessed 2026-08-28); "Are different photogrammetry applications on smartphones sufficiently reliable?" PMC11788182 (accessed 2026-08-28)
