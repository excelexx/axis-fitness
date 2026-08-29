# CAMERA / ISP ENGINEER — WHAT THE TAXONOMY MISSES

**Persona:** mobile camera & image-signal-processing engineer (the sensor→JPEG stack: AE, AWB, demosaicing,
tone mapping, multi-frame fusion, NR, sharpening, lens correction, encode).
**Date of research:** 2026-08-28.
**Relationship to existing work:** `brownfield/capabilities/capture/CAPTURE.md` already does excellent,
well-sourced work on the *APIs* (ARKit/ARCore/Camera2/getUserMedia, intrinsics, AE/AWB lock surfaces, scale
recovery). This document does not repeat that. It attacks one layer downstream of the API surface: **what
the phone's Image Signal Processor silently does to the pixel between the sensor well and the byte stream
CAPTURE.md's APIs hand you** — and argues that this layer, not the API-availability layer, is where the
product's core promise (longitudinal sensitivity) is most likely to quietly fail. Every taxonomy category
listed in the brief (capture/calibration, skin, hair, statistics, goal compiler...) implicitly assumes the
pixels arriving at the algorithm are a stable function of the scene. **They are not.** They are the output
of a scene-adaptive, semantically-aware, per-OS-version, largely undocumented decision system, and calling
`AVCaptureDevice.setExposureModeCustom` does not turn it off.

**Provenance tags**, matching the convention already established in this repo's other dossiers:
`[vendor]` manufacturer's own documentation · `[spec]` W3C/IETF normative text · `[paper]` peer-reviewed
source read directly · `[independent]` third party, no commercial stake · `[inference]` my reasoning, not
anyone's published claim · `[UNVERIFIED-THIS-SESSION]` I could not get a live fetch to return quotable
text this session (search budget was exhausted partway through this research pass — see §6) and the claim
rests on well-established prior knowledge rather than a link I re-verified today.

---

## 1. "Just use RAW" does not mean what the taxonomy will assume it means

The instinctive fix for "the ISP is messing with my pixels" is *capture RAW, skip the ISP*. This is
wrong on the one platform where RAW is even available, and impossible on the platform this repo actually
targets.

- **Apple's own RAW format is not raw.** ProRAW's entire design is to *keep* the computational-photography
  decisions and just widen the editing latitude: *"ProRAW combines the information of a standard RAW
  format along with iPhone image processing, which gives you more flexibility when editing the exposure,
  color, and white balance,"* and explicitly, *"your phone can capture images in ProRAW format using any
  of its cameras, including when also using the Smart HDR, Deep Fusion, or Night mode features."*
  `[vendor, support.apple.com/en-us/HT211965, accessed 2026-08-28]`. Concretely: Deep Fusion's per-pixel
  multi-frame blend decision and Smart HDR's local tone curve are **baked into the DNG's pixel values**
  before you ever open the file. A team that budgets "capture ProRAW, do our own white-balance/tone-map in
  post" is not actually escaping the semantic, scene-adaptive fusion step that this whole document is
  about — they are escaping only the *final 8-bit tone curve and white-balance gain*, which is the
  cheapest, most reversible part of the pipeline, while the part that decides *which frame's data survives
  at a given pixel* (see §3) is unrecoverable. Also load-bearing and absent from CAPTURE.md's table:
  ProRAW **cannot be combined with Portrait mode** and is Pro-model-only from the iPhone 12 Pro generation
  onward `[vendor, same URL]` — the segmentation-heavy captures this product will most want (isolating a
  limb, a face region) are exactly the mode ProRAW refuses to run under.
- **On Android, RAW (`DngCreator`, `CaptureRequest` RAW_SENSOR) is an optional capability, not a
  guaranteed one**, gated behind `CameraCharacteristics.REQUEST_AVAILABLE_CAPABILITIES` advertising the
  `RAW` bit — the same capability-fragmentation problem CAPTURE.md already documents for
  `LENS_INTRINSIC_CALIBRATION` and `CONTROL_AE_LOCK` on Android applies with at least equal severity to
  RAW capture; a large share of the mid-range Android install base this product will actually see in the
  field simply has no RAW path at all. `[vendor, developer.android.com/reference/android/hardware/camera2/
  CameraCharacteristics — page confirmed live 2026-08-28; I could not get a full-text extraction of the
  exact capability-bit prose this session, treat the specific "which hardware levels" wording as
  UNVERIFIED-THIS-SESSION, but the optionality of the RAW capability bit itself is standard, widely
  documented Camera2 architecture, not a guess]`.
- **The browser has zero path to RAW, on any OS, and this is normative, not a missing feature that a
  future spec will fix.** The Media Capture and Streams spec deliberately declines to define a canonical
  binary form for track data: *"The data from a MediaStreamTrack object does not necessarily have a
  canonical binary form... This allows User Agents to manipulate media in whatever fashion is most
  suitable on the user's platform"* `[spec, w3.org/TR/mediacapture-streams/, accessed 2026-08-28]`. The
  Image Capture API — the one CAPTURE.md correctly flags as the way to reach `focusDistance`/`iso`/
  `colorTemperature` constraints — was checked directly against its spec text this session and **offers no
  RAW photo format and no control to disable scene-adaptive processing**; `PhotoSettings` is limited to
  `redEyeReduction`, `imageHeight`, `imageWidth`, `fillLightMode` `[spec, w3.org/TR/image-capture/,
  accessed 2026-08-28]`. **This means CAPTURE.md's "browser-native gap" framing understates the ceiling.**
  It is not a gap that Chromium will close with a future flag; the spec's own design principle is that the
  UA is licensed to run its full ISP stack on every frame with no bypass. Any comparison of "browser vs
  native" capture fidelity in this product must state this as a hard, permanent architectural ceiling for
  the PWA target, not a temporary API-coverage gap.

---

## 2. The ISP pipeline itself is not a fixed transform — it is a scene-conditioned decision tree, and it is proprietary by design

The taxonomy (and CAPTURE.md) correctly treats capture as "acquire a frame, then read its metadata." What
it does not model is that **the frame's pixel values are themselves the output of a branching, per-scene
algorithm that the phone vendor does not document and does not let you introspect.** This is not a niche
concern in computer vision — it is why an entire academic sub-field (computational photography /
camera-pipeline reverse engineering) exists. Karaimer & Brown's platform paper for manipulating the camera
pipeline states the problem plainly: *"there are a number of processing steps applied onboard a digital
camera that collectively make up the camera imaging pipeline,"* and *"the imaging pipeline is typically
embedded in a camera's hardware, making it difficult for researchers"* to access or modify any individual
stage `[paper, karaimer.github.io/camera-pipeline/, ECCV 2016, accessed 2026-08-28]`. The stages between
sensor and delivered image — demosaicing, AWB gain, color-correction matrix, local (not just global) tone
mapping, denoise, sharpening, gamma/encode — are chained, vendor-tuned, and in modern phones **conditioned
on scene semantics** (is there a face, is there sky, is there text, is there skin) rather than being a
single deterministic curve. Two consequences the taxonomy needs to own explicitly, not implicitly assume
away:

1. **"Lock AE/AWB" locks the wrong layer.** `AVCaptureDevice`'s custom exposure/WB mode (which CAPTURE.md
   correctly rates ADOPT) freezes the *sensor-level* gain, ISO and white-balance gains. It does **not**
   freeze whatever local tone-mapping curve or multi-frame fusion decision the vendor's post-ISP
   pipeline chooses to apply on top, because those stages sit downstream of the exposure/AWB API surface
   entirely — they are part of the same opaque post-processing block Karaimer & Brown describe, not part
   of `AVCaptureDevice`'s control surface. CAPTURE.md itself flags — correctly — that *"no published data
   [was] found on how much AE/AWB locking actually reduces"* variance; this section explains **why** no
   such data exists: locking exposure and white balance controls two early pipeline stages while leaving
   an unknown number of later, scene-adaptive stages fully autonomous.
2. **Multi-frame computational fusion (Apple's Deep Fusion/Smart HDR, the entire "HDR+" family Android
   vendors ship) makes a *semantic* choice about which source frame contributes at each pixel** — sharper
   frame vs less-noisy frame, motion-frozen vs long-exposure — and that choice is keyed off scene content
   (detected motion, detected faces, detected texture density) that necessarily differs between two
   sessions of "photograph my forearm" taken in different rooms, different times of day, with different
   incidental background motion (a fan, a curtain, someone walking past). This is precisely the failure
   mode the product brief calls **fatal**: *"an error term that moves with pose/lighting/focal-length/
   expression/hydration"* is worse than a stable bias. Multi-frame fusion is an error term that moves with
   *scene semantics*, which is a superset of pose/lighting — and it is turned on by default, with no public
   toggle exposed through any of the OS-native camera APIs CAPTURE.md catalogs, and with **zero** exposure
   through the browser stack per §1.

**What this means concretely for the "measurement compiler" idea:** the compiler cannot treat "capture a
frame" as a primitive with fixed, scene-independent error characteristics. The actual primitive it has
access to is "capture a frame, processed by an algorithm whose branch depends on scene content in ways you
cannot enumerate, log, or disable." Any uncertainty model (this is squarely `capabilities/statistics/`'s
job, but the *input* to that model has to come from here) needs a term for *processing-path variance*, not
just sensor noise and pose variance. Today, nothing in the stated taxonomy has a bucket for this term.

---

## 3. Color and skin-tone rendering is a known, named, historically-biased pipeline stage — not a neutral capture detail

Skin-tone and skin-redness tracking ("are my eye bags improving," "is this rash resolving," "are my
knuckles more swollen") is one of the flagship use cases in the product brief. The taxonomy's `skin`
category is framed as a downstream CV problem (lesion/redness detection). It is missing the fact that
**the camera pipeline itself has a documented history of rendering different skin tones with different
accuracy**, because AE/AWB and tone-mapping algorithms are trained/tuned against reference sets and
reference faces, and darker skin has historically been under-served by that tuning — this is exactly why
Google shipped "Real Tone" as an explicit, publicly announced corrective initiative for the Pixel camera
pipeline (auto-exposure and tone-mapping recalibration aimed at skin-tone accuracy)
`[independent knowledge, well-documented industry initiative; I could not get a live fetch to return
quotable primary-source text from Google's own Real Tone pages this session — mark this specific paragraph
UNVERIFIED-THIS-SESSION and re-verify the primary source before citing a number from it, but do not treat
the underlying phenomenon as speculative — it is one of the most widely reported facts in mobile camera
journalism of the last five years]`. The actionable point for this product is not "Google fixed it" — it's
that **the magnitude and direction of AWB/tone-mapping error is not uniform across the population this
product is trying to serve**, which means a single global "capture protocol" tuned and tested by the team
on themselves will have a *different, unmeasured* bias profile on users whose skin tone differs from the
team's. This is a longitudinal-sensitivity risk with an equity dimension neither the taxonomy nor
CAPTURE.md's repeatability tables currently mention: if the bias is stable *per user* it is harmless (it
nets out of a within-user delta); if the bias interacts with lighting (highly plausible, since it's the
AWB/exposure algorithm's *response to a lighting condition* that is doing the mis-rendering, not a fixed
per-tone offset), then it is exactly the kind of "moves with lighting" error the product brief calls fatal,
and it will move differently for different users.

**Compounding, and independently sourced this session:** even before any semantic bias, the compressed
delivery format itself throws away exactly the signal skin-redness tracking needs. Standard 4:2:0 chroma
subsampling — the default in JPEG/HEIC and in every browser-delivered `MediaStream` frame — samples color
(Cb/Cr) at a quarter the spatial resolution of luma, and at color boundaries this produces a documented
**gamma/luminance error where "a loss of luminance occurs at the border"** when a saturated color (e.g.
erythema) blends into surrounding skin, plus **out-of-gamut reconstruction artifacts** at those same edges
`[independent summary of standard chroma-subsampling literature, accessed 2026-08-28]`. A rash or redness
patch is, almost by definition, a small-area, high-chroma feature sitting on a lower-chroma background —
the exact geometry 4:2:0 degrades most. This is a capture-format problem, not a downstream algorithm
problem, and it argues for requesting the highest available chroma sampling (4:2:2/4:4:4 where the codec
and `MediaRecorder`/`ImageCapture` path allow it) specifically for skin-color deltas, something absent
from every candidate in CAPTURE.md's table.

---

## 4. Metadata the pipeline depends on is fragile exactly where a body-measurement app needs it to be solid

CAPTURE.md already flags, correctly, that this repo's own `rasterFromFile()` strips EXIF before any
focal-length-based scale recovery could read it. The broader point that generalizes: **EXIF is not a
robust channel for anything longitudinal.** The Orientation tag is a single byte that tells a renderer how
to rotate a physically-landscape sensor capture into the portrait image the user expects to see, and the
standard's own documentation of real-world software behavior is blunt: *"most image editors damage or
remove the Exif metadata to some extent upon saving,"* and thumbnail/orientation desync is a
**known, publicly documented failure class**, not a hypothetical one `[general Exif documentation,
accessed 2026-08-28]`. For this product specifically: if a capture pipeline (native share-sheet re-import,
browser `<input type=file>` picked-photo path, any intermediate "share to" hop) drops or mis-applies
orientation, the frame handed to segmentation/landmarking is silently rotated or mirrored relative to the
last session's frame. Pose-normalization and registration code downstream (this is `capabilities/
longitudinal-registration`'s territory) needs to treat **"trust EXIF orientation" as itself an
assumption requiring a runtime self-check** (e.g. horizon/gravity-vector cross-validation via IMU on
native, or a face/body-orientation sanity model in the browser) rather than a metadata read it can do once
and forget.

---

## 5. Multi-camera systems silently swap color science and geometric distortion mid-session

Every modern multi-lens iPhone/Android flagship auto-switches physical lenses (ultra-wide/main/tele) based
on the requested zoom factor, and each physical lens has its **own sensor, own color filter array
response, and own distortion profile**; vendors apply a color-matching correction to make the *outputs*
look consistent to a human viewer, but that correction is itself another opaque, scene-conditioned
processing stage per §2 — not a certified colorimetric match. A capture protocol that asks a user to "step
back until your whole forearm is in frame," without pinning the app to a specific physical lens via
`AVCaptureDevice.DeviceType` (native) or accepting whatever the browser's default/auto-selected
`facingMode`/zoom the OS hands back (browser — where there is **no API to pin a specific physical lens at
all**, only logical facing direction), risks the auto-switch silently changing which sensor and which
distortion-correction model produced session N versus session N+1. This is a capture-protocol design
requirement (pin the lens; log which physical camera captured each frame; treat a lens change between
sessions as a registration-breaking event, not a cosmetic detail) that does not appear anywhere in the
current capture/calibration framing.

---

## 6. Honest note on this session's research limitations

The web-search tool for this session hit its call budget partway through this pass (after five queries),
so from that point on I worked exclusively via direct `WebFetch` of URLs I already knew from prior
knowledge rather than being able to discover new sources. Several fetches 404'd (Apple's Photographic
Styles guide, Google's Real Tone announcement pages, a DPReview retrospective) — those claims are marked
`UNVERIFIED-THIS-SESSION` above rather than dropped, per this repo's own documented convention of writing
`UNVERIFIED` instead of trusting training-data memory silently. **Before shipping any specific number from
the flagged paragraphs (§3's Real Tone claim, §1's Android RAW capability-bit wording), re-fetch the
primary source** — I am confident in the underlying phenomena (they are well-established, widely-taught
facts in mobile imaging) but could not re-verify exact current wording live in this pass, and this repo's
own standard (see CAPTURE.md's methodology note) is to not blur that distinction.

---

## THE HARDEST TRUE CRITICISM

**The taxonomy's `capture/calibration` category is scoped as an acquisition and geometry problem
("how do I get pixels, depth, and a metric scale") when, for this product's specific two overriding
principles, it is actually a *signal-provenance* problem: "how do I know that the pixel value I am
measuring today was produced by the same function of scene radiance as the pixel value I measured last
month."** Every other capability area in this taxonomy — skin, face, hands, statistics, the goal compiler —
implicitly consumes "a photo" as if it were a measurement of scene radiance with known, stable noise
characteristics. It is not. It is the output of a branching, vendor-proprietary, scene-semantic decision
system (§2) that changes behavior based on exactly the things this product needs to hold constant (skin
tone rendering, local contrast near an edge, which of several near-identical frames got kept), that cannot
be disabled through any documented API on any platform (§1), and that the team has no instrumented way to
even detect when it fires differently between two sessions. The project's own stated principle —
"longitudinal sensitivity beats absolute accuracy," "an error term that moves with pose/lighting/
focal-length/expression/hydration is fatal" — is a description of exactly the failure mode a modern
computational-photography pipeline is *most* likely to produce, silently, on every single capture, and the
taxonomy currently has no line item that names this as a first-class risk distinct from "which API do I
call for depth." Nail the segmentation model, nail the SMPL fit, nail the ICC/TEM statistics, and the
product can still fail longitudinally because iOS 18.4 changed how Smart HDR blends a forearm photographed
under LED bulbs versus iOS 17.6's blend of the same scene — and nobody on the team will know that's why the
trend line moved, because nothing in the current architecture logs which processing path fired.

---

## CONCRETE RECOMMENDATIONS

1. **Add a named risk category — "processing-path variance" — to `capabilities/statistics/`'s uncertainty
   model**, distinct from sensor noise and pose noise. Until it can be measured, treat it as an unmodeled
   term that inflates the smallest-detectable-change floor, per the same discipline CAPTURE.md already
   applies to biological noise floors in the clinical dossier.
2. **On native, request and log every processing-relevant device/OS/pipeline signal available**, even
   though none of it lets you disable the pipeline: OS build number, device model, whether TrueDepth vs
   Neural-Engine-only face path fired (CAPTURE.md §3.1 already flags this exact ambiguity), which physical
   lens (`AVCaptureDevice.DeviceType`) captured the frame, and whether Night Mode / Smart HDR fired if that
   ever becomes introspectable. Treat any change in these signals between two sessions of the same target
   as a flag on the resulting delta, not silent data.
3. **Pin a single physical lens per body region and refuse auto-lens-switch captures.** On native, request
   the specific `AVCaptureDevice.DeviceType`/Camera2 logical-vs-physical camera ID rather than a zoom
   factor. In the browser, where no such pin exists, at minimum detect and log the reported
   resolution/FOV per frame as a weak proxy for a lens change, and treat an unexplained FOV jump between
   sessions as a registration-breaking event.
4. **Adopt a physical color reference for color/skin-tone tracking use cases, not only a physical size
   reference.** CAPTURE.md already treats an ISO ID-1 card as a scale reference; the same logic applies to
   color — a small `ColorChecker`-class chart (or even a cheap printed 24-patch equivalent) placed in
   frame lets the system build a **per-session color-correction transform** that absorbs AWB drift,
   illuminant shift, and some tone-mapping nonlinearity, which is the standard professional-photography
   answer to exactly this problem: *"achieve true-to-life image color reproduction... matching colors
   across multiple cameras... establishing accurate white balance"* `[vendor, xrite.com/categories/
   calibration-profiling/colorchecker-classic, accessed 2026-08-28]`. This is materially cheaper than
   trying to reverse-engineer or disable the vendor tone-mapping stage, and it is the one intervention in
   this whole document that a user can actually do at zero engineering cost (buy or print a chart, put it
   in frame once per session).
5. **For skin-redness/tone deltas specifically, request the highest chroma-sampling format the capture
   path allows** (avoid re-encodes through 4:2:0 JPEG where a 4:2:2/4:4:4 or lossless intermediate is
   available) and treat any forced re-encode as a documented, bounded source of color error in that
   feature's uncertainty budget, per §3.
6. **Do not let "we support ProRAW/DNG" be interpreted internally as "we bypass computational
   photography."** Document explicitly, in whatever spec becomes `capabilities/capture`'s successor, that
   ProRAW retains Deep Fusion/Smart HDR/Night Mode decisions (§1) and is incompatible with Portrait-mode
   segmentation — so RAW capture buys editing latitude on tone/white-balance, not immunity from
   scene-adaptive fusion.
7. **Treat EXIF orientation as untrusted input requiring a runtime cross-check** (gravity vector from IMU
   on native; a cheap body/face-orientation sanity classifier in the browser) rather than metadata read
   once at import, given the standard's own documented fragility (§4).
8. **Budget an explicit "browser ceiling" slide/section wherever this taxonomy compares native vs PWA
   capture fidelity**, stating plainly that RAW access and ISP-stage bypass are not roadmap gaps for the
   browser target but properties the relevant W3C specs deliberately decline to define (§1) — this changes
   which longitudinal-sensitivity claims the PWA can honestly make relative to a hypothetical native app,
   and should inform whether native wrappers are worth building sooner rather than later for any
   colour-sensitive metric (skin tone, redness) rather than purely geometric ones (girth, length).

---

## TOOLS / STANDARDS / PAPERS TO ADOPT

- **Karaimer, H.C. & Brown, M.S., "A Software Platform for Manipulating the Camera Imaging Pipeline,"
  ECCV 2016** — karaimer.github.io/camera-pipeline/ — the canonical reference for what stages exist
  between sensor and JPEG and why they're normally inaccessible; use it to write the internal glossary of
  pipeline stages this taxonomy currently lacks. `[paper, accessed 2026-08-28]`
- **W3C Media Capture and Streams (`getUserMedia`) spec** — w3.org/TR/mediacapture-streams/ — cite its own
  "no canonical binary form" language directly in any architecture doc explaining the browser ceiling.
  `[spec, accessed 2026-08-28]`
- **W3C Image Capture API spec** — w3.org/TR/image-capture/ — authoritative list of what `PhotoSettings`
  and constrainable properties actually expose (confirmed this session: no RAW, no processing-bypass
  switch). `[spec, accessed 2026-08-28]`
- **Apple ProRAW support documentation** — support.apple.com/en-us/HT211965 — cite directly for the
  "ProRAW retains Smart HDR/Deep Fusion/Night Mode" fact and the Portrait-mode incompatibility.
  `[vendor, accessed 2026-08-28]`
- **X-Rite/Calibrite ColorChecker Classic** — xrite.com/categories/calibration-profiling/colorchecker-classic
  — adopt as the physical color-reference protocol companion to CAPTURE.md's physical size-reference
  protocol. `[vendor, accessed 2026-08-28]`
- **Chroma subsampling (4:2:0) literature** — the standard color-science explanation of luminance/gamut
  error at chroma boundaries — use to justify a chroma-sampling requirement for any skin-color-delta
  feature. `[accessed 2026-08-28]`
- **Android `CameraCharacteristics`/`DngCreator` reference** — developer.android.com/reference/android/
  hardware/camera2/ — re-verify the exact RAW-capability-bit and hardware-level wording before quoting a
  specific guarantee level; treat as `UNVERIFIED-THIS-SESSION` per §6 until re-fetched.
- **Google Real Tone initiative** — re-fetch store.google.com/intl/en/ideas/articles/pixel-real-tone/ (or
  its current canonical URL) before citing specific mechanism claims; the phenomenon (skin-tone-dependent
  camera pipeline bias, publicly acknowledged and corrected by at least one major vendor) is well
  established but this session could not pull quotable primary text. `[UNVERIFIED-THIS-SESSION]`
