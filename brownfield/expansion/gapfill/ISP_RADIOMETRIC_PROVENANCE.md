# ISP / Radiometric Provenance — gap-fill dossier

Area: `isp` — phone image-signal-processor variability as a nuisance term in longitudinal
self-measurement.
Rated LOW saturation and "highest-uncertainty area in the entire product" by
`expansion/MISSING_CATEGORIES_AND_SATURATION.md`.

All web sources accessed **2026-08-28** unless otherwise noted.
Evidence tags: `[vendor]` `[paper]` `[independent]` `[anecdotal]` `[inference]`.

---

## 0. Headline

**The honest answer is: only via an in-frame reference — but the naive version of that
(a colour card in the corner of the frame) is also theatre, and the literature says why.**

Modern phone ISPs apply a **spatially varying** tone curve and a **spatially varying colour
correction matrix**. There is therefore no single global transform for an in-frame reference to
invert. The strongest single piece of evidence:

> "Every pair of dark and bright areas shows different brightness changes that cannot be
> predicted without a detailed model of the ISP algorithms."
> — ISP-Agnostic Image Reconstruction for Under-Display Cameras, on smartphone ISP multi-frame
> fusion. `[paper]` https://arxiv.org/abs/2111.01511

The reference must therefore be **co-located and luminance-matched with the region of interest**,
not merely present in the frame. The strongest quantitative confirmation of this comes from
skin colorimetry itself: a **region-specific** CCM beat a **global** CCM on the same images, and
the anatomical region contributed *more* variance than the source device
(η² = 0.177 vs 0.117) `[paper]`.

That last number is the same shape as the already-established corpus finding that
measurement-**site** localisation dominates error, not reconstruction quality. It reproduces
independently in the photometric domain. Treat this as a second, orthogonal confirmation of the
same law rather than a new one.

Second headline, and the one with a real product consequence:
**a browser PWA cannot do the two things that actually work.** No RAW, and effectively zero
photometric control on iOS. See §1.3 and §5.

Third headline, and the nastiest:
**at least three granted patents describe using the human face as the AWB white reference**, and
Google states publicly that Pixel's AWB is skin-tone-aware and *learns from the faces you
photograph most* `[vendor]`. Measuring skin colour through an AWB whose reference is skin is a
closed loop: part of the signal you want is exactly what the ISP is trying to cancel. See §2.4.

---

## 1. What an app can lock down, per platform, with named APIs

### 1.1 iOS — AVFoundation (native app only)

| Nuisance | API | Status |
|---|---|---|
| Auto exposure | `AVCaptureDevice.exposureMode = .locked` or `.custom`; `setExposureModeCustom(duration:ISO:completionHandler:)` | Lockable `[vendor]` |
| Auto white balance | `whiteBalanceMode = .locked`; `setWhiteBalanceModeLocked(with: AVCaptureWhiteBalanceGains)`; convert via `deviceWhiteBalanceGains(for: AVCaptureWhiteBalanceTemperatureAndTintValues)` / `chromaticityValues` | Lockable `[vendor]` |
| Autofocus | `focusMode = .locked`; `setFocusModeLocked(lensPosition:)` | Lockable `[vendor]` |
| Zoom / focal length | `videoZoomFactor`, pin `activeFormat`, select a *physical* `AVCaptureDevice` (`.builtInWideAngleCamera`) rather than `.builtInTripleCamera` | Lockable `[vendor]` |
| Torch | `torchMode`, `setTorchModeOn(level:)` | Lockable, level-settable `[vendor]` |
| **Multi-frame fusion (Deep Fusion / Smart HDR)** | `AVCapturePhotoSettings.photoQualityPrioritization` only | **Not directly lockable — see §2** |

All of the above require `lockForConfiguration()` / `unlockForConfiguration()`.

Three load-bearing details that most integration guides miss:

1. **Manual exposure is silently ignored unless you also opt out of the fusion path.** Apple's
   header text: *"To ensure that the receiver's ISO and exposureDuration values are honored while
   in AVCaptureExposureModeCustom or AVCaptureExposureModeLocked, you must set your
   AVCapturePhotoSettings.photoQualityPrioritization property to
   AVCapturePhotoQualityPrioritizationSpeed."* `[vendor]`
   (surfaced via the objc2-av-foundation header mirror and Apple developer docs,
   https://developer.apple.com/documentation/avfoundation/avcapturephotosettings/photoqualityprioritization)
   → `.speed` is the closest thing iOS has to a "give me the sensor, not the computation" switch.
   It is not documented *as* that, and Apple does not commit to what it disables.

2. **Apple deleted the previous off-switch.** `isAutoStillImageStabilizationEnabled` is deprecated,
   with the note: *"As of iOS 13 hardware, the AVCapturePhotoOutput is capable of applying a
   variety of multi-image fusion techniques to improve photo quality."* `[vendor]` The API surface
   moved from "on/off" to "state a preference", which is a deliberate removal of developer control
   over the photometric pipeline. Assume the direction of travel continues.

3. **Locks break on camera hand-off.** Apple documents that *exposure duration, ISO, aperture,
   white balance gains, and lens position may change when the device switches from one camera to
   the other* `[vendor]`. On a virtual multi-camera device the system may switch lens at a zoom or
   focus-distance threshold **while your locks are engaged**. Consequence: never bind a longitudinal
   series to `.builtInTripleCamera`/`.builtInDualWideCamera`. Bind to a single physical device and
   record which one in the capture record.

**Constant Color (iOS 18+, iPhone 14 and later) — the most relevant single API found in this
entire sweep.**

- `AVCapturePhotoOutput.isConstantColorSupported`, `AVCapturePhotoSettings.constantColorEnabled`,
  `AVCapturePhoto.constantColorConfidenceMap`,
  `constantColorCenterWeightedMeanConfidenceLevel`, `constantColorFallbackPhoto`.
- Fires the flash at a fixed spectrum and produces an image whose white balance is referenced to
  the flash rather than to the ambient illuminant — i.e. Apple shipped **active-illumination
  ambient cancellation as a first-class API**, plus a **per-pixel confidence map** telling you where
  the flash dominated the ambient. `[vendor]` / `[independent]`
  Review: https://www.it-jim.com/blog/constant-color-api-technology-review/
- Independent review's framing is exactly our problem statement: conventional *"3A, HDR fusion,
  denoising, and tone mapping are unsuitable for exact color measurement"* `[independent]`.
- Hard constraints: iPhone 14+, iOS 18+; **`constantColorEnabled` must be NO if
  `rawPhotoPixelFormatType` is non-zero** (verbatim header text `[vendor]`) — so you get Constant
  Color *or* RAW, never both; **manual exposure is disabled** while it is on `[independent]`;
  degrades when flash return is weak relative to ambient (which is what the confidence map is for).
- **REPEATABILITY: no published data found.** Apple publishes no colour-accuracy or test-retest
  figure. The independent reviewer explicitly declines to claim spectral correlation and reports
  an ROI-size sensitivity instead (20×20 px muted, 50×50+ px risks desaturation) `[independent]`.
- No Android equivalent was found. UNVERIFIED whether one exists.

**RAW on iOS:** `AVCapturePhotoSettings(rawPixelFormatType:)` with a Bayer format
(e.g. `kCVPixelFormatType_14Bayer_RGGB`) skips multi-exposure blending; sensor-domain corrections
(black level, defective pixel, lens shading, linearisation) still occur `[independent]`
(https://github.com/scodes73/rawPipeline). **Apple ProRAW is not this** — ProRAW deliberately keeps
the fusion, and permits `photoQualityPrioritization` `.balanced`/`.quality` precisely so you *get*
Apple's fusion into your RAW `[vendor]` (WWDC21 "Capture and process ProRAW images"). For
measurement, ProRAW is the wrong RAW.

### 1.2 Android — Camera2 / CameraX (native app only)

| Nuisance | Key(s) | Gating capability |
|---|---|---|
| AE | `CONTROL_AE_LOCK`; or `CONTROL_AE_MODE=OFF` + `SENSOR_EXPOSURE_TIME`, `SENSOR_SENSITIVITY`, `SENSOR_FRAME_DURATION` | `MANUAL_SENSOR` |
| AWB | `CONTROL_AWB_LOCK`; or `CONTROL_AWB_MODE=OFF` + `COLOR_CORRECTION_TRANSFORM`, `COLOR_CORRECTION_GAINS` | `MANUAL_POST_PROCESSING` |
| AF | `CONTROL_AF_MODE=OFF` + `LENS_FOCUS_DISTANCE` | `MANUAL_SENSOR` |
| Tone curve | `TONEMAP_MODE=CONTRAST_CURVE`/`GAMMA_VALUE` + `TONEMAP_CURVE` | `MANUAL_POST_PROCESSING` |
| Sharpening / NR | `EDGE_MODE=OFF`, `NOISE_REDUCTION_MODE=OFF` | `MANUAL_POST_PROCESSING` |
| Lens shading | `SHADING_MODE`, `STATISTICS_LENS_SHADING_MAP_MODE=ON` | `MANUAL_POST_PROCESSING` / `RAW` |
| Scene/effect meddling | `CONTROL_MODE=OFF`, `CONTROL_SCENE_MODE=DISABLED`, `CONTROL_EFFECT_MODE=OFF` | — |
| RAW | `REQUEST_AVAILABLE_CAPABILITIES_RAW` + `DngCreator`; CameraX ≥1.5 `OUTPUT_FORMAT_RAW` / `OUTPUT_FORMAT_RAW_JPEG` | `RAW` |

- CameraX **1.5, released 13 Nov 2025**, is the first CameraX to expose DNG, including
  simultaneous JPEG+DNG from one shutter `[vendor]`
  (https://developer.android.com/blog/posts/introducing-camera-x-powerful-video-recording-and-pro-level-image-capture).
  Simultaneous JPEG+DNG is directly useful to us: it gives a **paired linear/processed sample of
  the same photons**, which is the only cheap way to *measure* your own device's ISP transform in
  the field. See §5.4.
- Capability floor: *"All camera devices will support ON mode for auto-white-balance, and FULL mode
  camera devices will always support OFF mode"* `[vendor]`. So on a LIMITED-level device you may be
  able to **lock** AWB but not **set** it.
- **Fragmentation magnitude: UNVERIFIED.** No published statistic was found for what fraction of
  the live Android population reports `MANUAL_SENSOR`, `MANUAL_POST_PROCESSING`, or `RAW`. Google's
  own blog acknowledges the shape without a number: *"Not many devices output RAW over the camera2
  API"*, and it describes enabling RAW at the framework layer as ongoing work `[vendor]`
  (https://www.androidauthority.com/raw-photos-android-apps-3498039/). Treat any specific
  percentage you see elsewhere as unsourced. **This is the single most valuable thing left to
  measure ourselves** — see §7.

### 1.3 Web / PWA — which is what the existing prototype is

- Available in principle via `MediaStreamTrack.applyConstraints()`: `exposureMode`,
  `whiteBalanceMode`, `focusMode` (`"none" | "manual" | "single-shot" | "continuous"`),
  `exposureTime`, `exposureCompensation`, `iso`, `colorTemperature`, `brightness`, `contrast`,
  `saturation`, `sharpness`, `torch`, `zoom`, `pointsOfInterest` `[vendor]` (MDN / W3C
  mediacapture-image).
- **In practice on Chrome/Android**: device lottery. *"Manual exposure control with
  MediaStreamTrack is still limited and depends on your OS, browser, camera, and driver"*; *"On
  many devices, you cannot change exposureTime"*; and `exposureMode` and `exposureTime` must be
  set in **two separate `applyConstraints` calls** or the second is ignored `[independent]`
  (https://webrtchacks.com/bad-lighting-fix-with-javascript-webcam-exposure/).
- **On iOS: effectively nothing.** Safari does not implement `ImageCapture` on iOS or macOS, and
  because all iOS browsers are forced onto WKWebView, no iOS browser has it. `getCapabilities()`
  on iOS does not even report `zoom` or `torch` `[vendor]`/`[independent]`
  (Apple dev forums thread 724230; W3C implementation-status).
- **RAW in a browser: confirmed unavailable.** The W3C `mediacapture-image`
  implementation-status document contains **no mention of RAW** at all, and the spec's
  `PhotoSettings` dictionary has no format field — only `fillLightMode`, `imageHeight`,
  `imageWidth`, `redEyeReduction`. There is no standards-track proposal for sensor-domain output
  on the web. **Consequence: every technique in §4 that requires linear data is unavailable to the
  current PWA.** This is a hard architectural fork, not a tuning problem.
- One further browser-specific trap: on some Android drivers `takePhoto()` silently degrades to a
  grabbed video frame rather than a true still capture — the tell is file size (a real photo is
  typically >200 KB, a video frame ~30 KB) `[independent]`. A longitudinal series that silently
  mixes the two has mixed two different ISP paths. Gate on it.

---

## 2. What is categorically unlockable

### 2.1 Multi-frame fusion / HDR
No API on either platform turns it off by name. iOS offers only a *preference*
(`photoQualityPrioritization`) and removed the previous explicit toggle (§1.1). Its effect is not
a global gain: per the UDC paper, fusion changes brightness **differently in different regions of
the same frame**, unpredictably without a model of the vendor's algorithm `[paper]`. RAW is the
only exit, and RAW is unavailable on the web.

### 2.2 Local (spatially varying) tone mapping and spatially varying CCM
Apple's own ISP patents describe *"a spatially varying grid of lookup tables of tone curves indexed
by luminance"* together with *"spatially varying color correction matrices determined based on each
spatial location of each pixel"*, with local-tone-curve grid spacing on the order of ≥128 px
`[vendor, patent]` (US 9105078 and family). This is the formal death of the "one global transform,
invert it with a chart" model. A grey patch 400 px from the cheek is under a different LUT and a
different CCM than the cheek.

### 2.3 Semantic, face-aware, and skin-tone-specific processing
Google states for Pixel Real Tone `[vendor]`
(https://blog.google/products-and-platforms/devices/pixel/pixel-6s-camera-combines-hardware-software-and-ml/,
https://store.google.com/us/magazine/real-tone):
- an ML face-detection model drives auto-exposure specifically to expose darker skin better;
- *"auto-white-balance algorithm to detect and correct inaccurate skin tones"*;
- **"Frequent Faces"**: *"Pixel Camera learns how to better auto-white balance the people you
  photograph most frequently."*
- a stray-light algorithm specifically targeting washed-out darker skin tones.

The third bullet is the product-killer for the naive design. It is a **per-user, learned,
time-varying photometric transform that adapts to the exact subject we are longitudinally
measuring**. It violates Principle 1 by construction: the error term moves with the user, with
the number of photos they have taken, and with time.

### 2.4 Skin as the ISP's own white reference (the closed loop)
Granted patents describe AWB that uses facial colour as the reference surface:
- US 9565410 — *Automatic white balance with facial color features as reference color surfaces*
- USRE47960 — *Methods and devices of illuminant estimation referencing facial color features for
  automatic white balance*
- US 6975759 — *Method and system for white balancing images using facial color as a reference
  signal*
`[vendor, patent]` (all via image-ppubs.uspto.gov)

These describe segmenting *"the facial skin tone area, the eyeball white and the teeth"* and using
them as the illuminant estimate. **If the ISP normalises the image so that the user's skin lands
on a learned skin-tone prior, then a real change in the user's skin colour is partially
subtracted out before you ever see a pixel.** The measurement is self-cancelling, and the amount
of cancellation is unknown and vendor-specific.

Direct architectural consequence: **the in-frame reference must be something the ISP does not
treat as skin and does not treat as a face.** A card, or a body site the face-AWB pipeline does not
segment. A cheek-relative-to-forehead ratio is *not* safe against this failure mode; a
cheek-relative-to-a-grey-card is.

### 2.5 OS updates changing photometric output
- Documented functional change: **iOS 18 removed the ProRAW + Smart HDR hybrid mode on iPhone 14
  and earlier** `[independent]`. That is a vendor-side change to which photometric pipelines a
  developer may select, shipped in a point OS release.
- Beyond that: **user reports only.** iPhone 15 Pro cool-bias-after-update reports; an active
  Apple Community thread titled "ios 26.1 update radically changed certain…" (thread 256208082);
  iOS 17-era stronger noise reduction and increased saturation `[anecdotal]`.
- **REPEATABILITY: no published data found.** No before/after study measuring a photometric shift
  across an OS release on fixed targets was located, from any of the search vocabularies tried.
  DXOMARK re-tests devices after updates and is described as confirming shifts, but publishes no
  numbers `[independent, second-hand]`. This is a genuine hole in the world's literature, not just
  in our search.

### 2.6 What the industry reference lab does and does not publish
DXOMARK's protocol explicitly includes **exposure repeatability** and **white balance
repeatability** as scored criteria, and they *"take each picture at least five times to evaluate
both repeatability"*, over 4000 photos per device, in fixed-illuminant labs `[vendor]`
(https://www.dxomark.com/smartphone-camera-image-quality-test-protocol-a-closer-look/).
**They publish no repeatability numbers.** Only the fused score.

This is the eighth-plus independent confirmation of the corpus's established finding that nobody
publishes test-retest repeatability for image-based measurement — and it is the most damning
instance, because here the number demonstrably *exists inside a commercial lab* and is withheld.
Corollary for pricing/strategy: this number is not purchasable off the shelf, but it *is*
purchasable as bespoke lab work from DXOMARK (they sell "Camera Analyzer" lab installs and testing
services). That is the only route found in this sweep to buying rather than measuring it.
UNVERIFIED: cost, and whether they will scope a repeatability-only engagement.

---

## 3. Magnitude of residual photometric drift — every real number found

### 3.1 Skin, on faces, phone vs reference (the closest study to our product)
Kang & Kim, *Region-Specific Calibration Achieves Excellent Inter-Device Reliability for Smartphone
Dermatology*, arXiv:2512.21988v4 (2 Jul 2026). 965 Korean subjects, DSLR + tablet + smartphone,
43,424 records, 5 facial regions, 8-bit sRGB JPEG. `[paper]`

| Quantity | Value |
|---|---|
| Uncalibrated ΔE00, DSLR vs tablet | mean 13.27, SD 4.28, median 12.55, 95th %ile 21.30 |
| Uncalibrated ΔE00, DSLR vs smartphone | mean 10.63, SD 2.85, median 10.30, 95th %ile 15.73 |
| Uncalibrated ΔE00, tablet vs smartphone | mean 7.39, SD 3.81 |
| Minimum ΔE00 observed, any pair | 3.45 — **no pair achieved ΔE < 2** |
| After **global** linear CCM | 3.46 (tablet), 4.14 (smartphone) — 73.9% / 61.1% reduction |
| After **region-specific** CCM | 2.23 (tablet), 2.68 (smartphone) — further 36% / 35% |
| Smartphone post-regional ΔE00 vs ΔE<2 threshold | **still above 2 in all five regions** |
| Worst residual region | chin (3.45 tablet / 3.58 smartphone post-regional) |
| ICC(3,1), global CCM | Melanin Index 0.797, ITA 0.776, L* 0.783, a* 0.725, b* 0.713 |
| ICC(3,1), region-specific CCM | Melanin Index 0.946, ITA 0.926 |
| Variance decomposition (pre-calibration ΔE) | **facial region η²=0.1772 > source device η²=0.1165** > sex 0.0195 > age 0.0009 ≈ skin oiliness 0.0006 (n.s.) |
| DSLR self-agreement across 7 viewing angles | ICC 0.86–0.94 (reference's own noise floor) |
| Reference's own colorimetric error | ΔE ≈ 1–3, sets a ceiling on achievable ICC |

The raw channel offsets are worth stating separately because they show *what the consumer ISP is
actually doing to skin*: mean L* 53.2 (tablet) / 60.6 (smartphone) vs 64.9 (DSLR); mean a* 10.1–10.5
vs 17.9; mean b* 14.1–15.0 vs 29.1. **The consumer pipeline roughly halves facial chroma.** A
product that reports "your skin got less red" is reporting mostly ISP.

Bland-Altman showed the L*, a*, b* disagreements are **affine and consistent across the range** —
which is why a linear CCM works at all, and is the good news buried in the bad news.

Caveat kept deliberately: this is **inter-device reproducibility, not test-retest repeatability**,
and lighting is confounded with device (DSLR shot in a lit measurement room, consumer devices in a
waiting room under ceiling light). The authors say so. It bounds our nuisance term from above, not
from the side.

### 3.2 Same phone, fixed conditions — the good news
- **Sensor repeatability ΔE < 0.5** for repeated captures on the same phone under fixed
  illumination `[paper]` (RGB colour correction / gamut limitations in smartphone kinetic analysis,
  PMC12528221).
- But **colour error vs reference increases by up to 64% at oblique viewing angles** in the same
  study `[paper]`. Geometry, not the ISP, is the near-field enemy once the ISP is pinned.
- CCM with a colour reference chart reduced **inter-device and lighting-dependent variation by
  65–70%** `[paper]`, closely matching the 61–74% from the dermatology study — two independent
  domains agreeing on the achievable fraction. **Expect a linear in-frame CCM to remove roughly
  two-thirds of the photometric nuisance, and no more.**

### 3.3 Dentistry — the field that took phone colour repeatability seriously
Dang et al., *Repeatability of different mobile phone applications for color measurement in
dentistry*, J Prosthodont 2024, doi 10.1111/jopr.13959. Seven phone apps, CAD-CAM materials,
measured at Day 0, 1, 7. `[paper]`

| Quantity | Value |
|---|---|
| Best phone app (Optishade, iOS) same-day | ΔE00 = 0.2 (SD 0.1) |
| Same app, Day 0→1, 0→7, 1→7 | ΔE00 = 0.5 (SD 0.3) |
| Spectrophotometer | higher repeatability than any phone app |
| Clinical acceptability thresholds (dentistry) | ΔE00 ≈ 2.2; ΔE*ab ≈ 3.3–3.7 `[paper]` |

This is the **only clean same-device, across-days, phone-camera repeatability figure found in this
entire sweep**: roughly **ΔE00 0.5 across a week, best case, on a rigid flat target under a
controlled protocol with a purpose-built app.** Read it as an optimistic floor. Skin is curved,
specular, hydration-dependent and re-posed; expect worse.

Corroborating from the dentistry literature: DSLR beat smartphone on shade agreement; and the
recurring conclusion across studies is that *a standardised, reproducible workflow matters more
than which device* `[paper]` (systematic review, S030057122600179X; Appl Sci 15:8070).

### 3.4 Skin colour, session to session, in survey/field practice
- 95% CI of between-session RGB differences: **±2.8, ±2.6, ±2.1** (R, G, B, 0–255) across
  measurement protocols `[paper]` (Best Practices for Measuring Skin Color in Surveys,
  surveypractice.org).
- Contact-instrument test-retest is "excellent" for Konica Minolta; Nix and Labby show visibly more
  spread `[paper]` — i.e. even *contact spectrophotometers* differ in repeatability, so "buy a
  reference device" does not automatically solve the problem.
- Largest replicate variation observed when the subject was **supine** (SD 2) `[paper]` — posture
  changes perfusion and therefore skin colour. Physiology is a real term in the budget, not just
  optics.

### 3.5 Smartphone skin-colour apps validated against clinical instruments
YLGTD vs VISIA and DermaLab Combo `[paper]` (Dovepress CCID, "Bridging accessibility and
precision"): reliability ICC **0.85–0.95** (user self-assessment and physician modes); derived
indices ICC 0.89–0.95; criterion validity user-mode r = 0.71 (L*), −0.81 (ITA°), 0.78 (C*),
0.59 (b*), 0.57 (h°); physician-mode r = 0.77 / −0.87 / 0.84 / 0.75. VISIA itself correlated
*worse* than the phone app on L* (0.56) and ITA° (−0.68).
**UNVERIFIED: whether the reported ICCs are test-retest or inter-mode/inter-rater** — the article
body was behind a 403 and the abstract does not disambiguate. Do not cite this as a repeatability
number until resolved. Note also that it independently reproduces the corpus finding that VISIA is
not a strong reference instrument.

### 3.6 Screen-as-illuminant: bright enough, not repeatable enough
- **Bright enough at short range.** neoSCB used the phone screen at full white as the flash for
  sclera imaging at **10–20 cm** and got a usable signal `[paper]` (§4.2).
- **Not repeatable.** OLED **Automatic Brightness Limiter** reduces luminance as average picture
  level rises; a full-white screen is the *worst case* for ABL. Illustrative panel figures:
  **717 nits at 10% APL vs 152 nits at 100% APL** `[independent]` (tftcentral / ktcplay; these are
  monitor figures, not a phone measurement — the mechanism transfers, the magnitude may not).
  Sustained full-screen brightness typically runs **30–60% below advertised peak** `[independent]`.
  ABL is additionally modulated by thermal state and battery level, neither of which the app
  controls or can read reliably.
- Apple and others hold patents on *content-dependent brightness management* (US 11295703,
  US 12230191) `[vendor, patent]` — confirming screen output is a function of displayed content,
  by design.
- **Consequence: screen-as-flash cancels the *ambient*, and introduces a *new* nuisance of its own.
  The screen flash must itself be referenced against something in-frame.** Torch/LED flash is
  better behaved here than the screen (`setTorchModeOn(level:)` on iOS gives a nominal level) but
  LED flash output also drifts with thermal state and drive current. **REPEATABILITY: no published
  data found** for phone flash output stability across sessions, screen or LED. This is the second
  most valuable thing to measure ourselves (§7).

### 3.7 The cross-domain analogy with the best numbers: digital pathology
Ji et al., *Physical Color Calibration of Digital Pathology Scanners for Robust AI-Assisted Cancer
Diagnosis*, Modern Pathology 2025 / arXiv:2307.05519. Four labs, four scanner models, 1,161 WSIs,
Sierra physical calibration slide (FFEI Ltd) → per-scanner ICC profile → map to sRGB. `[paper]`

| Quantity | Without calibration | With physical calibration |
|---|---|---|
| Gleason grading Cohen's κ (Karolinska) | 0.354 | **0.738** |
| Gleason grading κ (Stavanger) | 0.439 | 0.619 |
| Cancer detection sensitivity at fixed operating point (Stavanger) | **51.8%** | **90.4%** |
| Cancer detection AUC (Karolinska) | 0.971 | 0.989 |

And the finding that matters most to us: **computational colour normalisation was inconsistent
where physical calibration was stable.** Macenko *improved* Karolinska (AUC 0.983) but *degraded*
Stavanger to AUC 0.787 and κ 0.281. cycle-GAN was excellent on Karolinska and mediocre on Aarhus
(AUC 0.918, κ 0.368). The authors: physical calibration *"consistently led to improved Gleason
grading performance on all three cohorts… the stable performance of the method is a crucial
advantage and contrasts to the unpredictable behavior of computational normalization algorithms."*
They also flag that learned normalisation *"risk[s] generating image artifacts commonly referred to
as 'hallucinations'"* and would need periodic retraining and revalidation per site.

Stability-over-time datapoint: the Sierra calibration held despite a **>1 year gap** between
calibration scan and specimen scan on two scanners `[paper]`. They still flag drift-from-factory as
requiring further investigation and do not give a recommended recalibration interval.

**Read-across: a physical in-frame reference beats a learned normaliser, not on peak accuracy but
on not-blowing-up-out-of-distribution.** That is precisely the property a longitudinal product
needs, and it is the strongest external evidence for the recommended architecture in §5. It also
independently reproduces the corpus's "the measurement algebra generalises; segmentation never
does" law, one domain further out.

### 3.8 Fields with numbers on in-frame reference vs no reference
- **BiliScreen** (scleral jaundice, 70 subjects): with a 3D-printed light-shielding box **plus
  paper glasses carrying coloured calibration squares**, Pearson r = 0.89, mean error
  −0.09 ± 2.76 mg/dL `[paper]` (ACM IMWUT 1(2), doi 10.1145/3090085). Note the accessory carries
  the reference *adjacent to the ROI*, on the face — co-location, again.
- **Nature Communications anemia app** (fingernail beds, 337 subjects): accuracy **±2.4 g/dL**
  generic; **±0.92 g/dL with personalised calibration** `[paper]`
  (https://www.nature.com/articles/s41467-018-07262-2). **A ~2.6× error reduction purely from a
  per-user baseline anchor.** This is the single most encouraging number in the dossier for a
  longitudinal product: our use case is the one that gets the personalised-calibration discount for
  free. The same paper notes fingernail beds, palmar creases and conjunctiva are melanin-free and
  therefore usable as internal references across skin tones.

---

## 4. ISP-independent measurement modalities — what actually works

### 4.1 Flash / no-flash (active illumination) differencing
Physics: capture I₁ (ambient) and I₂ (ambient + flash); Î = I₂ − I₁ is the scene under **flash
only**, with the unknown ambient illuminant algebraically removed rather than estimated
`[paper, patent]` (Practical Scene Illuminant Estimation via Flash/No-Flash Pairs, CIC14;
US 7457477; US 10219736 "Methods and arrangements concerning dermatology").

This is the **fifth independent field** converging on the corpus's established
"cancel the nuisance, do not estimate it" law, and the **fifth** on "measure the change directly".

### 4.2 The one fully worked precedent: neoSCB
*Smartphone screening for neonatal jaundice via ambient-subtracted sclera chromaticity*, PLOS ONE
14(3): e0216970. `[paper]` https://journals.plos.org/plosone/article?id=10.1371/journal.pone.0216970

Protocol, in full, because it is the reference design:
- LG Nexus 5X, **front camera**, 10–20 cm from the eye, ~1 s sequence.
- Two **raw DNG** captures in succession: screen full white at max brightness, then screen off.
  JPEG saved alongside.
- dcraw v9.27 → 16-bit **linear** TIFF, black-level subtraction only.
- ROI = sclera, avoiding vessels and specular highlights; **median** RGB in ROI.
- Subtract linear RGB; discard if the subtracted signal is <1% of sensor bit depth.
- Fixed linear 3×3 to XYZ, optimised for the **screen's** spectrum, from a **one-time colour-card
  characterisation performed by the user**.

Results: correlation with total serum bilirubin **r = 0.56 without ambient subtraction → r = 0.75
with it**; RMSE 54 µmol/L (LOO-CV); AUC 0.86 at the 250 µmol/L threshold; n = 37 usable of 51
enrolled (**12 failed capture — a 24% capture-failure rate, which is a Principle-2 datapoint in
its own right**).

Their stated validity conditions are the ones to steal wholesale:
1. linear camera response; 2. no saturation in either frame; 3. **identical exposure time in both
frames**; 4. ambient constant between frames; 5. identical ROI visibility in both (any motion
invalidates the pair).

Their stated blocker is ours: raw capture *"sidesteps software-specific post-processing algorithms
found in all smartphones"*, but *"only a few phones currently meet this requirement."*

**The load-bearing consequence for us: conditions 1 and 3 cannot be met in a browser.** Without RAW
the data is non-linear (tone-mapped), so I₂ − I₁ is not the flash-only image; and without exposure
lock the two frames are not comparable. **Flash differencing is a native-app-only capability. Doing
it on browser JPEGs is theatre.**

### 4.3 Cross-polarisation
Polarisers on both illuminant and lens; parallel isolates surface (texture, wrinkles), crossed
isolates subsurface (melanin, haemoglobin) `[paper]` (JACI-IP 2023; US 7400754; SpectraCam).
Deep-learned cross-polarised synthesis reports r = 0.942 haemoglobin / 0.922 melanin against
measured `[paper]` (PMID 39465115) — but that is *agreement with a model*, not repeatability.
**REPEATABILITY: no published data found** for cross-polarised smartphone skin imaging.
Practical cost: requires a physical accessory over lens and flash — a hard Principle-2 violation
for a consumer product. Park it.

### 4.4 Apple Constant Color
Effectively §4.1 productised, with a confidence map, and with the ISP cooperating instead of being
fought. Best available option **on iPhone 14+ / iOS 18+ native**. Mutually exclusive with RAW.
See §1.1.

---

## 5. Recommended architecture

Stated bluntly, then qualified.

> **Skin colour is comparable across sessions only when the comparison is made against a physical
> reference that is in the same frame, near the same image location, and at a similar luminance as
> the skin patch being measured. Everything else — locking AE/AWB, recording EXIF, "shoot in the
> same room", learned normalisation, VLM judgment of colour — is either a variance reducer at the
> margin or outright theatre.**

Qualifications that are not hedges:

**(a) "In-frame reference" is necessary but not sufficient; co-location is the missing word.**
Because tone mapping and the CCM are spatially varying (§2.2) and fusion changes brightness
region-by-region unpredictably (§0), a chart at the edge of the frame does not experience the
transform applied to the cheek. The dermatology paper *measured* this: region-specific CCM cut
residual ΔE by another 35–36% over global CCM and moved ICC from good (0.78–0.80) to excellent
(0.93–0.95) `[paper]`. Design implication: the reference must be **adjacent to the ROI** — held
against the cheek, on a headband, on a strap at the waist — not lying on the table.

**(b) The reference must not be skin, and must not be inside a face.** §2.4. Face-referenced AWB
means intra-face ratios are partially closed-loop. Use a spectrally flat physical patch, or a
melanin-free body site (nail bed, palmar crease, sclera, conjunctiva) that the face pipeline does
not treat as a skin-tone prior.

**(c) Budget: a linear in-frame CCM buys you about two-thirds, and no more.** 61–74% (skin,
n=965) and 65–70% (chemistry) `[paper]` × 2 independent domains. Residual after a *global* CCM is
ΔE00 ≈ 3.5–4.1 on faces; after region-specific ≈ 2.2–2.7; the clinical acceptability line is 2.
**Plan for a residual, do not plan for elimination.** Do not promise absolute skin-colour accuracy;
promise change detection above a stated ΔE floor. This is Principle 1 restated: a stable
2.5-ΔE bias is fine, a 2.5-ΔE wobble is fatal.

**(d) The longitudinal case gets a discount nobody else gets.** Per-user personalised calibration
took the anemia app from ±2.4 to ±0.92 g/dL `[paper]`. Our product is *by construction* the
personalised-calibration case: many captures of one subject, one device, one reference. Design the
calibration to be **per-(user × device × reference-card)**, fitted continuously from the user's own
history, not a factory constant.

**(e) Difference the change, do not difference two absolute measurements.** Already established in
the corpus from four fields; it applies here too. Fit the transform that maps session N's reference
patches onto session N−1's, apply it to the ROI, and report the residual. Do not compute
"L* at session N minus L* at session N−1" from two independently-absolutised numbers.

### 5.1 Concrete stack, by platform tier

**Tier 0 — Browser PWA (what exists today).**
Achievable: an in-frame reference card + global linear CCM in sRGB → CIELAB; `exposureMode` and
`whiteBalanceMode` set to `"manual"`/`"continuous"`-then-locked where `getCapabilities()` allows;
capability probing recorded per session; file-size gate against the grabFrame degradation (§1.3).
Not achievable: RAW, flash differencing, Constant Color, any control at all on iOS.
Honest positioning: **on iOS Safari this tier is a card-and-CCM-only system with an uncontrolled
ISP in front of it.** State the residual, do not claim colorimetry.

**Tier 1 — Native iOS.**
Single *physical* `AVCaptureDevice`; `lockForConfiguration`; `.custom` exposure with fixed
duration/ISO; `photoQualityPrioritization = .speed`; `whiteBalanceMode = .locked` with explicitly
set gains (not "whatever it locked to"); `focusMode = .locked`. **Then choose one of two paths:**
- *Constant Color path* (iPhone 14+/iOS 18+): `constantColorEnabled = true`, persist
  `constantColorCenterWeightedMeanConfidenceLevel` and the confidence map, reject captures below a
  confidence threshold. Gives ambient-independent colour with vendor support. No RAW.
- *Bayer RAW path*: `rawPhotoPixelFormatType` = Bayer, `.speed`, do the linearisation and CCM
  yourself. Gives linear data, enables flash/no-flash differencing (§4.1–4.2). No Constant Color.

Choose by device: Constant Color where supported (lower friction, vendor-maintained), RAW as the
fallback and as the ground truth for validating Constant Color. Record which path produced each
sample; **never mix paths within one trend line.**

**Tier 2 — Native Android.**
Camera2 with `MANUAL_SENSOR` + `MANUAL_POST_PROCESSING` + `RAW` where present: AE/AWB/AF off with
explicit values, `TONEMAP_MODE=GAMMA_VALUE` with a fixed gamma, `EDGE_MODE=OFF`,
`NOISE_REDUCTION_MODE=OFF`, `CONTROL_SCENE_MODE=DISABLED`. CameraX ≥1.5 `OUTPUT_FORMAT_RAW_JPEG`
for paired capture. Degrade gracefully down the capability ladder and **record the achieved tier
in every capture record**, because the tier is part of the measurement's provenance.

### 5.2 The one genuinely novel move this sweep suggests
**Use the reference patch's own trajectory as an ISP-change detector.** The reference is physically
constant. Any step change in its measured value that is not explained by the fitted transform is
an ISP regime change — an OS update, a camera hand-off, a firmware push, a new "Frequent Faces"
prior. Detect the step (a changepoint on the reference series is a trivially easy signal compared
to the biological one), and **segment the trend at the step rather than reporting through it.**

This is the only defence found anywhere against §2.5, and no published work does it. It converts
the unmeasurable OS-update risk from a silent bias into a visible, handleable event. It also gives
the product a truthful thing to say to the user: *"your phone's camera changed on 12 March; trends
are compared within segments."*

### 5.3 Paired JPEG+DNG as free self-characterisation
CameraX 1.5 and iOS both permit capturing the linear and the processed image of the same photons.
Every such pair is a labelled sample of *this device's current ISP transform*. Accumulated over a
user's history it is a personal, continuously-updated ISP model — and, per §5.2, a change detector
with far more power than a single reference patch. Cost: storage and one extra encode. `[inference]`

### 5.4 What to record in every capture (photometric provenance record)
Device model; OS build number; app version; which physical camera; achieved control tier; whether
locks were confirmed applied (read back, do not assume); exposure duration, ISO, aperture,
white-balance gains as *actually reported after* the capture; `photoQualityPrioritization` or
Camera2 keys used; flash/torch state and level; Constant Color confidence; ambient lux if the
sensor is readable; the reference patch's measured values; and file size / format.
Cheap, on-device, no egress, and it is the only thing that makes a five-year-old measurement
re-interpretable.

### 5.5 What is theatre — say so internally and do not ship it as a feature
- Locking AE/AWB and calling the result comparable **without** an in-frame reference.
- "Take the photo in the same place each time." Room illuminant is one of several nuisances and not
  the one that moves most.
- EXIF-only normalisation. EXIF tells you the exposure, not the tone curve, not the local CCM, not
  the fusion.
- Learned/CNN colour normalisation as the *primary* corrector. §3.7: it wins on the site it was
  trained on and degrades unpredictably elsewhere, and hallucinates.
- Asking a VLM whether the skin looks different. Already established in the corpus (DiffSpot 40.7%
  recall on small change); nothing here contradicts it.
- Flash/no-flash differencing on browser JPEGs. §4.2.

---

## 6. Licences (code vs weights, kept separate)

| Component | Code licence | Weights licence | Note |
|---|---|---|---|
| AVFoundation / Constant Color | Proprietary Apple SDK, platform-bundled | n/a (no separate weights) | Redistribution not applicable; API availability gated by device+OS |
| Camera2 / CameraX | CameraX under Apache-2.0 (AndroidX) | n/a | UNVERIFIED: exact SPDX string for the 1.5 artifacts |
| DngCreator | Part of the Android framework (AOSP, Apache-2.0) | n/a | |
| dcraw (used by neoSCB) | UNVERIFIED (historically a permissive/GPL-adjacent single-file licence) | n/a | Do not adopt without checking |
| LibRaw (the practical modern DNG decoder) | UNVERIFIED — believed dual LGPL-2.1 / CDDL-1.0 | n/a | **Potential landmine for a closed client; verify before depending on it** |
| colour-science, scikit-image, OpenCV | UNVERIFIED here; commonly BSD-3 / Apache-2.0 | n/a | Established elsewhere in the corpus |

No model weights are required by the recommended architecture. That is itself a finding: **the
photometric layer of this product can be built entirely from classical linear algebra and platform
APIs, with zero ML-weights licence exposure.** Given the established SMPL/SMPL-X non-commercial
problem elsewhere in the corpus, keeping one whole subsystem weights-free is worth protecting.

---

## 7. What remains unknown, and what to measure ourselves

Ranked by value.

1. **Session-to-session photometric repeatability of a fixed reference patch, on a fixed phone, in
   a real home, over weeks.** Nobody has published it (§2.6 — DXOMARK measures and withholds).
   Design: tape a matte grey/colour card somewhere fixed, capture on a schedule, plot ΔE00 of the
   card over time, per control tier. Cheap, decisive, and it directly parameterises the residual we
   must quote to users. Expect the answer to sit between the dentistry floor (ΔE00 ≈ 0.5/week,
   controlled, flat target) and the uncontrolled inter-device figures (ΔE00 ≈ 10).
2. **Phone flash/screen output stability across sessions** (§3.6). REPEATABILITY: no published data
   found, for either screen or LED, on any phone. This determines whether active-illumination
   differencing survives without an in-frame reference or requires one anyway. Measure LED and
   screen separately, cold and warm, at several battery levels.
3. **Camera2 capability distribution across the real device population** (§1.2). No published
   statistic exists. Determines what fraction of Android users get Tier 2 vs Tier 0. Measurable
   from our own telemetry-free client by having the app report its own tier locally and surfacing
   an aggregate only with consent — or, cheaper, from a device-lab matrix.
4. **A before/after OS-update photometric measurement** (§2.5). Nobody has published one.
   Falls out for free from (1) if the reference-patch series runs across an OS release. This is
   publishable and would be a differentiator in its own right.
5. **Whether Constant Color's confidence map is a usable rejection gate**, and what Constant Color's
   own test-retest ΔE is. Apple publishes neither.
6. **Whether an Android equivalent of Constant Color exists** (Samsung, Xiaomi, or a Camera2
   extension). Not found; UNVERIFIED rather than confirmed absent.
7. **The Dovepress YLGTD ICC ambiguity** (§3.5) — test-retest or not. One article fetch behind a
   403 stands between us and a real repeatability number for a phone skin-colour app.
8. **Quantifying the closed-loop AWB effect** (§2.4): does a real, physically-induced skin colour
   change get attenuated by a face-referencing AWB, and by how much? A tractable experiment
   (controlled induced erythema, or a physical skin-tone phantom moved through a face-shaped
   context) and, as far as this sweep can tell, an unasked question.

---

## 8. Confirmations of already-established corpus findings (recorded, not re-derived)

- Nobody publishes test-retest repeatability — reconfirmed from three new directions: DXOMARK
  measures it and withholds it; Apple publishes none for Constant Color; the cross-polarised skin
  literature publishes none.
- Cancel the nuisance against an in-frame reference, do not estimate it — flash/no-flash
  differencing is a **fifth** independent field converging on this.
- Measure the change directly rather than differencing two absolute measurements — reconfirmed
  by neoSCB (subtract in the image domain, not the estimate domain).
- Measurement-**site** localisation dominates — reconfirmed *in the photometric domain*: anatomical
  region η²=0.177 beat source device η²=0.117 on skin colour error.
- Physical/algebraic beats learned for cross-domain stability — digital pathology, with the
  hardest numbers yet (κ 0.354→0.738; sensitivity 51.8%→90.4%; learned normalisers degrading
  out-of-distribution).

---

## 9. Source list

Papers
- Kang S, Kim J-K. Region-Specific Calibration Achieves Excellent Inter-Device Reliability for
  Smartphone Dermatology. arXiv:2512.21988v4, 2 Jul 2026. https://arxiv.org/abs/2512.21988
- Ji X et al. Physical Color Calibration of Digital Pathology Scanners for Robust AI-Assisted
  Cancer Diagnosis. Modern Pathology 2025. https://arxiv.org/abs/2307.05519 ·
  https://www.modernpathology.org/article/S0893-3952(25)00011-0/fulltext
- Outlaw F et al. Smartphone screening for neonatal jaundice via ambient-subtracted sclera
  chromaticity. PLOS ONE 14(3):e0216970.
  https://journals.plos.org/plosone/article?id=10.1371/journal.pone.0216970
- Mannino RG et al. Smartphone app for non-invasive detection of anemia using only patient-sourced
  photos. Nature Communications 2018. https://www.nature.com/articles/s41467-018-07262-2
- Mariakakis A et al. BiliScreen: Smartphone-Based Scleral Jaundice Monitoring. ACM IMWUT 1(2).
  https://dl.acm.org/doi/10.1145/3090085
- Dang et al. Repeatability of different mobile phone applications for color measurement in
  dentistry. J Prosthodont 2024. https://pubmed.ncbi.nlm.nih.gov/39322974/
- Performance of smartphone cameras for measuring and analyzing dental shade: a systematic review.
  https://www.sciencedirect.com/science/article/pii/S030057122600179X
- RGB color correction and gamut limitations in smartphone-based kinetic analysis.
  https://pmc.ncbi.nlm.nih.gov/articles/PMC12528221/
- Accurate device-independent colorimetric measurements using smartphones. PLOS ONE 2020.
  https://journals.plos.org/plosone/article?id=10.1371/journal.pone.0230561
- ISP-Agnostic Image Reconstruction for Under-Display Cameras. https://arxiv.org/abs/2111.01511
- MetaISP: Exploiting Global Scene Structure for Accurate Multi-Device Color Rendition.
  https://arxiv.org/pdf/2401.03220 (fetch exceeded size limit — UNVERIFIED, revisit)
- Tracking Skin Colour and Wrinkle Changes During Cosmetic Product Trials Using Smartphone Images.
  https://arxiv.org/abs/2008.01483 (n=12, 4 weeks; **no colour-reference or ISP protocol reported**
  — an example of the standard of care we must beat)
- Practical Scene Illuminant Estimation via Flash/No-Flash Pairs. CIC14.
  https://library.imaging.org/admin/apis/public/api/ist/website/downloadArticle/cic/14/1/art00016
- Best Practices for Measuring Skin Color in Surveys.
  https://www.surveypractice.org/article/94628-best-practices-for-measuring-skin-color-in-surveys
- Bridging accessibility and precision (YLGTD vs VISIA/DermaLab). Dovepress CCID. (403 on fetch)

Platform / vendor
- Apple, photoQualityPrioritization.
  https://developer.apple.com/documentation/avfoundation/avcapturephotosettings/photoqualityprioritization
- Apple, AVCaptureDevice exposureMode/.locked, whiteBalanceMode/.locked.
  https://developer.apple.com/documentation/avfoundation/avcapturedevice/exposuremode-swift.enum/locked
- Apple, Capture and process ProRAW images, WWDC21.
  https://developer.apple.com/videos/play/wwdc2021/10160/
- Apple header text mirror (constantColor*, autoVirtualDeviceFusion*, deprecation of
  autoStillImageStabilization).
  https://docs.rs/objc2-av-foundation/latest/objc2_av_foundation/struct.AVCapturePhotoSettings.html
- it-jim, Constant Color API technology review.
  https://www.it-jim.com/blog/constant-color-api-technology-review/
- Android, Introducing CameraX 1.5 (13 Nov 2025).
  https://developer.android.com/blog/posts/introducing-camera-x-powerful-video-recording-and-pro-level-image-capture
- Android RAW framework-layer work. https://www.androidauthority.com/raw-photos-android-apps-3498039/
- Google, Pixel 6 camera / Real Tone.
  https://blog.google/products-and-platforms/devices/pixel/pixel-6s-camera-combines-hardware-software-and-ml/ ·
  https://store.google.com/us/magazine/real-tone
- DXOMARK protocol.
  https://www.dxomark.com/smartphone-camera-image-quality-test-protocol-a-closer-look/ ·
  https://www.dxomark.com/dxomark-mobile-testing-protocol-scores/
- W3C mediacapture-image implementation status.
  https://github.com/w3c/mediacapture-image/blob/main/implementation-status.md
- MDN, MediaStreamTrack.getCapabilities / Constraints.
  https://developer.mozilla.org/en-US/docs/Web/API/MediaStreamTrack/getCapabilities
- Apple Developer Forums 724230 (iOS Safari getCapabilities omits zoom/torch).
  https://developer.apple.com/forums/thread/724230
- webrtcHacks, JavaScript webcam exposure control in practice.
  https://webrtchacks.com/bad-lighting-fix-with-javascript-webcam-exposure/
- rawPipeline (iPhone Bayer RAW outside the ISP). https://github.com/scodes73/rawPipeline

Patents (vendor claims, not measurements)
- US 9105078 — Systems and methods for local tone mapping (spatially varying LUT + CCM)
- US 9565410 / USRE47960 / US 6975759 — AWB referencing facial colour features
- US 11295703 / US 12230191 — content-dependent display brightness management
- US 7457477 — digital photography with flash/no-flash extension
- US 10219736 — methods and arrangements concerning dermatology (flash-differenced skin imaging)
- US 7400754 — cross-polarised diffuse reflectance chromophore imaging
- US 11102399 / US 10547780 — body part colour measurement (screen as calibrated illuminant)

Standards / adjacent
- FDA WSI guidance (20 Apr 2016) and DICOM WSI ICC support; ICC Medical Imaging WG histopathology
  calibration slide. https://www.color.org/groups/medical/histopathology_calibration_slide.xalter
- OSAC 2021-S-0037 Standard Guide for Forensic Photogrammetry.
  https://www.nist.gov/system/files/documents/2023/04/04/OSAC%202021-S-0037%20Standard%20Guide%20for%20Forensic%20Photogrammetry.REGISTRY%20VERSION.pdf
- ASTM E2825, Standard Guide for Forensic Digital Image Processing (referenced by the above).
  SWGIT dissolved 2015; functions absorbed into NIST OSAC / ANSI-ASB. `[independent]`
- ATA teledermatology quality standards; dermoscopy telemedicine practice guidelines.
  https://www.nature.com/articles/s41746-022-00587-9
- Image quality assessment for teledermatology, SPIE 10056.
  https://www.spiedigitallibrary.org/conference-proceedings-of-spie/10056/100560L/
- TFTCentral, OLED dimming (APL/ABL/ASBL/TPC/GSR).
  https://tftcentral.co.uk/articles/oled-dimming-confusion-apl-abl-asbl-tpc-and-gsr-explained
