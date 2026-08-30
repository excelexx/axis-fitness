# Axis for iOS — build plan

A native Swift/SwiftUI rebuild of Axis. Written to be executed by someone with this repo
checked out, and with no access to prior conversation.

**Read these three things before writing code, in this order:**

1. `README.md` — what the product is, and the measured failure that shaped it.
2. `brownfield/reports/CONSUMER_REFRAME.md` — the current normative prioritisation. It
   supersedes the ordering in the other reports.
3. `brownfield/STATE.md` — programme handoff, current next actions.

`brownfield/` is a ~40,000-line research corpus produced by a 55-agent discovery programme.
It is not application code and nothing in it ships, but it contains measured findings,
licence verifications and patent constraints that make several obvious design choices
wrong. **This plan defers to it.** Where this document and the corpus disagree, the corpus
wins and this document is the bug.

> **Revision note.** An earlier draft of this plan recommended Object Capture, treated
> `VNDetectHumanBodyPose3DRequest` as free metric scale, and made absolute centimetre
> accuracy the central goal. All three are wrong, and §11 records why, so the same
> mistakes are not re-derived.

> **Implementation update — 2026-08-30.** The entrance is now Apple/Google
> authentication through Firebase on web and iOS. The passphrase, lock, unlock,
> and relogin flows have been removed. Sessions restore before an account-scoped
> local store opens; sign-out retains that account's local data, while account
> deletion requires provider reauthentication and removes only that account's
> partition. Navigation is four equal tabs — Today, Body, Face, You — with new
> scans initiated inside Body or Face. The centre plus and first-scan coach are
> gone. The guided tutorial is explicitly deferred. Primary actions and the app
> frame are width-bounded for phone, landscape, and desktop layouts. Real
> provider credentials and production-domain/device sign-in remain release
> configuration and live-E2E work, not code gaps.

---

## 1. What Axis is

Name something you want to keep an eye on — "my acne", "under-eye puffiness", "left calf" —
capture it, and later captures tell you which way it is going. Axis **refuses to guess when
it cannot tell**, and that refusal is the product's main differentiator, not a caveat on it.

Two modules: **Body** (orange) and **Face** (blue).

### The ranking that decides every trade

```
low friction  >  directional correctness  >  believability
              >  breadth  >  shipping speed  >  exact accuracy
```

Exact accuracy is last. This is deliberate and it is the single most important thing to
internalise, because most of the engineering instinct in this domain points the other way.

---

## 2. Five findings that overturn the obvious design

Each is sourced to the corpus. Do not re-litigate them without reading the source.

### 2.1 Absolute scale serves 2.3% of demand

**97.7% of the question corpus is scale-free or self-normalisable. Only 4 questions out of
172 need true metric scale. 87.2% is answerable in 2D; 1.7% needs 3D.**
(`expansion/QUESTION_SPACE_STRESS_TEST.md` §4)

The hardest open problem in the whole corpus — absolute scale from a monocular photo — is
required by almost nobody. **Ship unitless outputs**: ratios, angles, colour statistics,
counts, fraction-of-ROI, and percentile-of-your-own-history. Centimetres become a late,
opt-in extra.

**48.8% of the corpus (84 questions) already passes the MVP filter** — detectable,
scale-free, 2D, capture friction ≤2, self-reachable. That is the product.

### 2.2 Lead with the contralateral pair

_"Is my left calf bigger than my right?"_ Every nuisance — lighting, distance, pose,
camera, ISP — cancels **inside a single frame**. No registration, no scale reference, no
template, no cross-session correspondence. 18% of the corpus is bilateral. It is
answerable today and visibly impressive.

This also fixes a real defect in the current code: `analyseBody` in `src/analysis/scan.ts`
assigns the _same_ number to `calfLeft` and `calfRight`. Two metrics, one measurement,
and asymmetry is exactly what the flagship question asks about.

### 2.3 Never use the baseline as the template

The current app compares every check-in against the first photograph. That architecture
manufactures change.

Reuter et al. 2012 (_NeuroImage_ 61(4):1402–1418) measured it: initialising timepoint 2
from timepoint 1 versus the reverse produces **systematically different** change,
significant at **p<0.001**. Removing interpolation asymmetries alone is explicitly not
enough. Building a per-subject **unbiased median template** instead — co-register all
timepoints to their own running median, then re-process each from the template — raised
test-retest ICC from **0.853 to 0.927** with no change to the scanner, subjects or
acquisition. Processing architecture alone.

Pairwise scan-to-previous has the same defect. Neither is acceptable.

### 2.4 A VLM alone gets the direction wrong

The tempting shortcut is to send the photo pair to a vision model and ask if it improved.
Measured:

- **DiffSpot** — the best VLM recovers **40.7%** of true visual changes; under 23% on the
  hard tier, across all 13 models tested.
- **PointBench** — best steerable pointing scores **39.0 against human 86.3**. VLMs cannot
  reliably point at a named body part.

A component that misses ~60% of real changes cannot answer "is it improving". The
deterministic geometry layer is not overhead; it is what makes the answer right often
enough to be worth opening. Keep the judge, but not as the only evidence.

### 2.5 Ordinal buckets beat continuous metrics

Dermatologist inter-rater agreement on the eczema IGA is **Kendall's W = 0.273**. A
self-consistent automated bucket grader is _longitudinally more useful than a
dermatologist_ while being "less accurate" in absolute terms.

This vindicates the existing `src/face/trend.ts` discipline — ordinal only, no decimals,
percentile-of-own-history. **Port it as is.** Output shape: direction + bucket + confidence
word. _"Trending better — clearer than 8 of your last 10 weeks."_

---

## 3. Target and stack

|             |                                                 |
| ----------- | ----------------------------------------------- |
| Language    | Swift 6, strict concurrency                     |
| UI          | SwiftUI                                         |
| Minimum OS  | iOS 18.0                                        |
| Persistence | SwiftData, `.completeFileProtection`            |
| Crypto      | CryptoKit + Keychain                            |
| Charts      | Swift Charts                                    |
| Vision      | Vision, AVFoundation, ARKit (LiDAR subset only) |
| ML          | Core ML                                         |

### What native genuinely buys, and what it does not

The corpus was written for a browser PWA and documents what the browser structurally
forbids: camera intrinsics, RAW, AE/AWB/AF lock, depth, frame-synchronised IMU. Native iOS
lifts all five. That is a real gain and it justifies the move.

It does **not** change §2. The demand analysis, nuisance cancellation, refusal list and
ordinal output are platform-independent and survive intact.

### iOS capture configuration — specifics that are easy to get wrong

From `brownfield/reports/RECOMMENDED_STACK.md` §12, Tier 2:

- Use a **single physical `AVCaptureDevice`**. Never `.builtInTripleCamera` — Apple
  documents that configuration locks break on camera hand-off.
- `lockForConfiguration`, `.custom` exposure, and critically
  **`photoQualityPrioritization = .speed`**, which Apple's own header says is _required_
  for ISO and `exposureDuration` to be honoured.
- **Constant Color** (iOS 18+, iPhone 14+) **or** Bayer RAW — mutually exclusive. Record
  which path produced each sample and **never mix paths in one trend line**.
- Record the achieved control tier in provenance and **segment the series at tier changes**.
- `VNGeneratePersonInstanceMaskRequest` for segmentation.

**Do not build an abstraction that hides platform differences from the uncertainty code.
That code needs to know.**

---

## 4. Design system

The visual design is finished. Reproduce it faithfully. Source of truth:
`src/styles/tokens.css` and `src/ui/components.module.css`.

### 4.1 Principles

- **No borders and no shadows anywhere.** Separation by fill colour only.
- Two module accents, never mixed in one screen: **Body orange, Face blue**. Screens
  outside a module inherit Body.
- Large tight display type for headings, humanist sans for body text.
- Generous radii and padding. 18pt screen gutters.

### 4.2 Colour

```
Surface        bg #FFFFFF   ink #1C1C1E   surface #F2F2F7   hairline #ECECF1
Text           muted #8E8E96   muted2 #6E6E76   faint #A6A6AE
               tabInactive #C4C4CC   onInk #E8E8EA
Body           body #FF5A3D   tint #FFE7E1   deep #C4402A
               light #FF8C74   track #FF5A3D @22%
Face           face #2D5BFF   tint #E4EAFF   mid #6B7CB8
               pale #C8D5FF   midBar #7E9BFF   track #2D5BFF @20%
Status         warn #FFD84C   cameraBg #1C1C1E
               cameraChip #2A2A2E   cameraStripe #313136
```

Model as an `AxisTheme` environment value carrying an accent set, so one component tree
serves both modules.

### 4.3 Type

Two families, self-hosted in `public/fonts/`, both SIL OFL. Bundle the same files.

- **Display** — Bricolage Grotesque, 200–800
- **Text** — Instrument Sans, 400–700

| Role                | Spec                                                      |
| ------------------- | --------------------------------------------------------- |
| Screen title        | Display 800, 30pt, tracking −0.02em                       |
| Primary button      | Display 800, 18pt                                         |
| Dark / quiet button | Display 800, 16pt                                         |
| Section label       | Text 700, 12pt, uppercase, tracking 0.06em, muted         |
| Overline            | Text 700, 11.5pt, uppercase, tracking 0.07em, 80% opacity |
| Paragraph           | Text 500, 14pt, line-height 1.55, muted2                  |
| Chip / segment      | Text 600–700, 12pt                                        |
| Text button         | Text 700, 13.5pt, muted                                   |

Support Dynamic Type by scaling this as a custom ramp.

### 4.4 Shape

```
hero 28   card 26   cardSm 22   tile 24   row 18   pill 99   thumb 8
```

Screen padding 18. Card padding 16×18.

### 4.5 Components

Port from `src/ui/components.tsx`, same names and behaviour:

`Card` (plain/accent/tint/ink) · `SectionLabel` · `Overline` · `ScreenTitle` · `Paragraph` ·
`Chip` · `ChipRow` · `PrimaryButton` · `DarkButton` · `QuietButton` · `TextButton` ·
`Segmented` · `ProgressBar` · `Bars` · `Axis` · `StatTile` · `MetricTile` · `StepRow` ·
`Stack` · `Grid2` · `Notice`

Icons in `src/ui/icons.tsx`: ArrowRight, Check, Play, Plus, ArrowUp, Trend, TabGlyph.

### 4.6 Navigation

```
Today  ·  Body  ·  Face  ·  You
```

There is no global action in the tab bar. Body and Face expose their own bounded
**New scan** actions, and capture/readout screens preserve the module that launched them.
Body and Face tabs land on their dashboard or empty state depending on whether that module
has started.

Eleven screens: `today`, `chat`, `bodyEmpty`, `capture`, `readout`, `bodyDash`, `timeline`,
`faceEmpty`, `faceDash`, `faceCheck`, `profile`. Each has a `.module.css` beside its `.tsx`.
Capture is dark; everything else light.

---

## 5. Body measurement

### 5.1 Scale — read this before touching `VNDetectHumanBodyPose3DRequest`

**The API returns a fixed 1.8 m reference height unless `heightEstimation == .measured`,
which requires a LiDAR-backed capture session.** On every non-Pro iPhone, and on every
photo-library input, the absolute metres are **fiction**.
(`brownfield/reports/RECOMMENDED_STACK.md` §12)

Consequences:

- Joint positions are usable for **addressing and pose normalisation** on all devices.
- They are usable as **metric** only on LiDAR devices with `.measured` height.
- Given §2.1, this matters far less than it appears. Ship unitless. Gate any centimetre
  claim on the LiDAR path, and label it.

MediaPipe's GHUM model card independently lists _"applications requiring metric accurate
depth"_ as out of scope. The pattern holds across vendors: **landmarks address, they do not
measure.**

### 5.2 Regress the measurement, not the geometry

On one test set, measuring a waist by reconstructing an SMPL mesh with a pose-trained HMR
network gives **77–108 mm MAE**. Regressing the measurement directly from silhouettes gives
**31.93 mm** single-view, **15.44 mm** with a second view plus height and weight.
(arXiv:2210.05667 Tables 2 & 7)

A 2–5× accuracy gap bought purely by choosing the output representation. The mechanism is
named in the independent critique of SAM 3D Body (arXiv:2601.06035v2): _"regression to the
mean"_ from the low-dimensional parametric representation. That is **signal-dependent
shrinkage that attenuates the trend toward zero as the user succeeds** — the worst possible
failure mode for this product.

**No mesh stack, no SMPL, in any version.** Dead on five independent grounds: this accuracy
result, the SMPL family's non-commercial licence (which propagates through downstream
checkpoints), unowned geometry-validity preconditions, 1.7% of demand, and distance from
Amazon's US11861860B2 claim 1 (which requires a CNN plus a personalised 3D body model plus
a refine-and-re-run loop).

### 5.3 LiDAR — adopt, with the real caveat

`ARDepthData` / `sceneDepth` is genuine time-of-flight metric depth with a per-pixel
`confidenceMap`. Independent surveying literature reports millimetre-level static accuracy
within 5 m, degrading to **≈10 mm in dynamic acquisition**.

That dynamic figure is the relevant one: **the dominant error term is subject motion —
breathing and sway — not sensor drift.** The sensor bias is fixed rather than drifting,
which is the benign case, _conditional on the capture protocol controlling for motion_.
Add a hold-still cue.

No body-measurement-specific test-retest data exists for LiDAR. Nobody has published it.

### 5.4 Do not use Object Capture for bodies or faces

It is on the corpus kill list. `PhotogrammetrySession` is an **object** pipeline sharing
COLMAP's rigid-scene assumption. Breathing and postural sway during a 20–200 shot sequence
violate that assumption directly, producing ghosting or outright failure rather than a
small stable bias. The dossier calls this "the FATAL case" and "the strongest single
argument against ever putting a classical multi-view photogrammetry loop in the critical
path of a daily human-measurement product."

Narrow exception: a near-motionless small patch resting on a table. Not whole-body, not face.

### 5.5 Anatomical bands, not height fractions

`DEFAULT_BANDS = { waist: [0.4, 0.5] }` couples the measurement plane to total pixel height.
**17.9 mm of diurnal stature loss migrates the waist band ~17 mm along the torso between
morning and evening, with no bodily change at all.** Add heel-pad compression (up to 8.9 mm)
and any camera-distance change, and band position becomes the dominant error term — larger
than the width measurement it feeds.

Anchor bands to joints. Also fixes arm contamination: the 0.4–0.5 band is exactly where
hands and forearms hang.

Site localisation dominates generally. Meißner 2023 measured the coupling: ±1 cm of
translational misalignment maps into circumference change with **R² = 0.90–0.97**, nearly
perfectly linear. Which of four standard waist sites you pick shifts apparent abdominal
obesity prevalence by **11–24 percentage points**. Record _which_ site was measured as a
first-class field.

### 5.6 Gryphon N=5 — the highest-leverage finding in the corpus

Take **five** consecutive captures, discard the two most extreme, average the rest.

This took a commercial 3D body scanner from meeting **1 of 121** ISO 20685 tolerances to
**118 of 121**. (Parker et al. 2022, _Ergonomics_ 65(1):39–59, PMID 34006206)

The arithmetic: TEM 0.50 cm → SDC₉₅ 1.39 cm, which cannot detect 1 cm. Five trimmed
captures → TEM 0.22 cm → **SDC₉₅ 0.62 cm**, which detects it comfortably.

Caveat the corpus states plainly: replicates share posture, hydration and breath, so real
√n scaling will be worse than ideal. **Measure it, do not assume it.**

### 5.7 Protocol

Waist circumference swings 2–4 cm within a day from food, hydration and breathing — larger
than a month of real change. Put the protocol in the capture screen:

> Morning, after using the bathroom, before eating. Fitted clothing or minimal. Same
> footwear. Normal exhale, don't hold it.

---

## 6. Face module

### 6.1 The failure that shaped the design

Read `src/face/comparability.ts` in full. Two photographs of the same unchanged skin
produced "improved, noticeable, confidence 0.85" one way and "worse, noticeable, 0.85" the
other. The model listed the difference in its own confounds both times. Hardening the prompt
changed nothing.

The discriminating variable was **framing, not brightness**:

|                               | brightness delta | skin-fraction ratio |
| ----------------------------- | ---------------- | ------------------- |
| true improvement, left cheek  | 5.91             | 1.02                |
| true improvement, right cheek | 14.19            | 1.12                |
| false verdict, same skin      | 14.79            | **5.06**            |

A brightness cutoff tight enough to reject the false pair also rejects a genuine clinical
improvement.

Native makes this largely **preventable** rather than detectable: enforce capture geometry
at the shutter. Keep the gate as a backstop and keep recording the metrics.

Related, and larger than the landmarker error: the "selfie effect" literature reports
**~30% apparent nasal-width increase at 12 inches versus essentially none at 5 feet**
(PMID 29494735). A user holding the phone 5 cm closer on a retake sees a geometry change
vastly larger than any plausible week-to-week biological one.

### 6.2 The judge

`src/judge/types.ts` defines a `VisualJudge` protocol — two photographs in, direction
(`improved`/`worse`/`unchanged`/`unclear`), magnitude, confidence, evidence, and
**confounds**. Preserve this seam exactly; it exists so the provider swaps in one file.

Prefer an on-device Core ML judge: no API key, no egress. But see §2.4 — a VLM alone
recovers only 40.7% of real changes, so the judge must sit alongside deterministic
measurement, never replace it.

### 6.3 Skin metrics

**Prefer continuous area and intensity measures over lesion counts.** Two independent
reasons: a lesion shrinking 30% does not change a count, so counts are longitudinally
insensitive; and US11244456B2 pins a count-based severity score to a specific classical
chain (hue normalisation → morphological open/close → iterative thresholding → averaged
composite). Keep a do-not-implement list seeded with that chain.

**Do not invent severity scales.** POSAS, PASI, Norwood and their kin are pre-validated,
carry published MCIDs, and inherit a defensible ceiling.

**Never use skin, an intra-face ratio, sclera, or teeth as a white reference.** Three
granted patents describe AWB doing exactly that, and Google states Pixel's _"Frequent
Faces"_ **learns auto-white-balance from the user's most-photographed faces** — a per-user,
time-varying transform that partially cancels the signal being measured.

Absolute skin colour is not a product. After a global in-frame CCM, expect residual ΔE00
~3.5–4.1 on faces against a clinical acceptability line of ΔE<2. Same-frame relative colour
only. Quote a change-detection floor; never claim absolute colorimetry.

### 6.4 No product recommender

Out of scope. Needs a maintained catalogue, and drifts from tracking into advice — which
also crosses the patent and FDA boundary in §9.

---

## 7. The refusal list

**15.1% of the question corpus is undetectable at the horizon users care about.** Answering
these produces confident noise that reads as progress. Refusal is cheap, ships day one, and
is the hardest thing here for a competitor to copy — copying it requires knowing which
questions are fake.

Measured examples:

- _"Do I look tired?"_ — one night of **total** sleep deprivation produced **no significant
  difference in objective facial measurements**. Only human raters could detect it.
  (PMID 31006920)
- _"Is my under-eye hollowness worsening?"_ — MRD1 declines ~0.2 mm per decade; best
  smartphone agreement limits are −0.51 to +0.43 mm. **The noise is 2.5 decades of signal.**
- _"Are my pores smaller?"_ — pore ostium size is essentially fixed; apparent change is
  sebum and specular highlight.
- Hydration, skin firmness, barrier recovery, diastasis, fat-vs-water — **not optical
  observables at all**. No camera resolves them, ever.

Phrase as redirect, not rejection: _"we can't see this one reliably — here's what we can
track instead"_, and offer the nearest answerable question. Never "below the detection
threshold".

---

## 8. Rules that must survive the rewrite

Sources: `src/face/trend.ts`, `cadence.ts`, `store.ts`.

- **One comparison is never a trend.** A lone verdict carries a caveat. A direction is named
  only once a run agrees.
- **Ordinal, not decimal.** No numbers reach the user for judged change. Vindicated by §2.5.
- **A direction must be earned.** Window of the last 5 judged check-ins; mean must exceed
  0.5 before it is `better` or `worse`. Fewer than 2 comparisons is always `flat`.
- **`unclear` is a real answer**, excluded from scoring rather than treated as zero.
- **Percentile needs ≥3 points.** Promote percentile-of-own-history to a _primary_ output
  type — no units, no calibration, immune to every absolute-accuracy objection.
- **Refusals are first class.**
- **Cadence is signal-to-noise.** Default 3 days. Not enforced; the readout stays honest
  instead of the shutter refusing.
- **Record capture provenance on every capture, always** — device, OS build, app version,
  physical camera, achieved control tier, locks **read back after capture rather than
  assumed**, exposure/ISO/WB gains, flash state. Do this **before there is history to
  migrate**. Without it, drift detection is unimplementable.
- **Order by sequence, not timestamp.** `FaceCheckIn.seq` exists because same-millisecond
  ties silently promote a later photo to baseline. A flaky test caught it.
- **Store the original capture**, so features can be recomputed when the model improves.
- **Record which model produced each result.** Embeddings from different versions are not
  comparable; mixing them fabricates a change at the upgrade boundary.
- **Version the algorithm, and on change, re-baseline and say so.** Apple Health and Cal AI
  both do this and nobody churns.

### Harvest repeatability from production

Do **not** gate the product on a lab study. Instead, occasionally ask for a second capture
immediately after the first. That yields same-session rescan noise **per user, per metric**
— the identical statistic — for free, from real users in real bathrooms, with better
external validity than a lab. It ships with v1 instead of before it.

Then show one number per metric per user: the spread of their own repeat captures, as a band
or a "too early to tell" state. Roughly 40 lines of code.

---

## 9. Patent and regulatory constraints

These are architecture constraints. `brownfield/patents/FREEDOM_TO_OPERATE_SURVEY.md` is a
map for an FTO opinion, explicitly not one — and note that documented knowledge of patents
is an element of willful infringement, so the file itself creates exposure. Commission a real
opinion before a funding event or paid launch, not as a pre-engineering gate.

- **Never ship cloud sync.** ARANZ US10013527B2 and US11923073B2 claim 1 both require
  transmission to a remote server. This is a second, independent cost alongside privacy.
- **Hold the line on single-modality RGB in ambient light.** Cross-polarised filters,
  flash/no-flash pairs, IR/UV channels, **TrueDepth-alongside-RGB**, or a lighting accessory
  each turn a dormant Canfield claim live (EP3286695B1 claim 1 requires images that _"differ
  in imaging modality"_). This trades against the clinical finding that cross-polarisation is
  standard — make the trade explicitly.
- **Do not display feature correspondence to the user.** US9996923B2 claim 1 requires
  _displaying an indication of the correspondence_. Report a scalar and its trend only. This
  is the one place the patent landscape argues for a worse UX.
- **No CNN + 3D-model + refine-and-re-run loop** (Amazon US11861860B2). Already excluded
  by §5.2.
- **Stay a measurement instrument. No meal plans, calorie limits, exercise prescriptions.**
  Amazon's claims concentrate in the coaching elements, and the same restraint independently
  keeps the app inside FDA's general-wellness policy. Two kinds of safety from one boundary.
- **Capture guidance = burst + retrospective best-frame selection + an un-retargeted overlay
  of the user's own prior contour.** Not retarget-and-auto-capture-on-alignment (Adobe
  US11509819B2).

---

## 10. Security and privacy

Keep the claim precise: Axis has an identity provider, but no scan-data backend or cloud
sync.

- **Apple and Google through Firebase Authentication** are the only entrance. Restore and
  validate the session before opening local data; never collect an Axis password or
  passphrase.
- **Partition local data by Firebase UID.** Sign-out closes but retains the partition.
  Account deletion requires fresh provider authentication, deletes the Firebase identity,
  and then erases only the matching local partition.
- **iOS Data Protection** `.completeFileProtection` protects account files while the device
  is locked. Body capture data is excluded from device backups.
- **Web IndexedDB is not application-encrypted.** State that limitation instead of implying
  that authentication encrypts local records. Device, OS, browser-profile, and origin
  protections are the relevant boundary.
- Strip EXIF and GPS by browser re-encoding (`src/media/image.ts`). Treat JSON backups as
  plaintext and neutralize formulas in CSV exports.
- Keep network access structurally narrow: Firebase Authentication origins for identity and
  Gemini only for an explicit configured Face comparison. Scan data never goes to Firebase.
- Assert account isolation, deletion ordering, egress, CSP, Trusted Types, and no bundled
  model key in automated tests.

### Two threats the current model omits

- **The coercive intimate partner with legitimate device access** — statistically the most
  relevant adversary for a body-imagery app.
- **Compelled-passcode doctrine.**

Biometric statutes (BIPA and successors, Washington My Health My Data, GDPR Art. 9) trigger
on _derived geometry_, not just raw identifiers, so on-device processing does not
automatically exempt the app. Also note: "on-device ML SDK" ≠ egress-free — model downloads
and telemetry sit below the application-level guard.

---

## 11. Corrections to the earlier draft of this plan

Recorded so they are not re-derived.

| Earlier claim                                                  | Why it was wrong                                                                                                                                                                                                                                       |
| -------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| "`VNDetectHumanBodyPose3DRequest` gives metric scale for free" | Fixed 1.8 m reference height unless `.measured`, which needs LiDAR. Fiction on non-Pro devices. §5.1                                                                                                                                                   |
| "Prototype Object Capture for whole-body"                      | On the kill list. Rigid-scene assumption, fatal under breathing and sway. §5.4                                                                                                                                                                         |
| "Absolute centimetre accuracy is the goal"                     | Serves 2.3% of demand. Ship unitless. §2.1                                                                                                                                                                                                             |
| "3DLOOK/Body Labs as accuracy exemplars"                       | 3DLOOK's widely-repeated "96–97% accuracy" **does not exist on their page** — fabricated upstream and laundered by repetition. Perfect Corp, Haut.AI, Revieve and Orbo publish no ICC, TEM or test-retest figure. Styku's ICC 0.997 is **within-day**. |
| "Phase 0 lab validation as a hard gate"                        | Superseded. Harvest repeatability from production instead. §8                                                                                                                                                                                          |
| Baseline-as-template comparison                                | Manufactures change at p<0.001. §2.3                                                                                                                                                                                                                   |

---

## 12. Phases

**Phase 1 — Design system.** Theme, type ramp, components (§4.5), tab shell, navigation.
SwiftUI previews, no data needed.

**Phase 2 — Durability, identity, and provenance.** Apple/Google session restoration,
account-scoped local stores, export/backup, account deletion, iOS file protection, and
provenance fields on every capture. **Before there is history to migrate.**

**Phase 3 — Quality gate.** Reject a bad capture _before_ it becomes a data point. Blur
(Laplacian variance), exposure histogram, landmark-derived pose deviation. Acceptance
criterion, which is the whole point: **quality must predict measurement repeatability, not
image prettiness.** Four unrelated fields converged on this primitive.

**Phase 4 — Contralateral pair, end to end.** The flagship. Left vs right in one frame, with
the Gryphon N=5 protocol, ordinal output, percentile-of-own-history. Zero nuisance,
answerable today.

**Phase 5 — Widen.** The 84 MVP-filter questions: scale-free ratios, colour indices,
fractions. Bucket + direction + percentile outputs.

**Phase 6 — Refusal list.** The ~15% undetectable set, phrased as redirect.

**Phase 7 — Face judge.** `VisualJudge` on-device where possible, alongside deterministic
measurement, never replacing it.

**Phase 8 — Per-user unbiased template** (§2.3). The one nuisance where existing technique
gives a complete answer for free, by architecture. Not fixing it is indefensible.

Deferred until data exists: absolute centimetres, LiDAR-gated metric claims, the
persist-vs-re-derive scale decision (see §13).

---

## 13. Open questions

- **`pixelsPerCm`: persist vs re-derive per session is UNRESOLVED**, and the corpus flags it
  as the most consequential unsettled decision. Persisting converts scale error to a stable
  bias; re-deriving injects fresh independent noise (~0.57–1.1 cm on a waist for 1–2 px of
  card-edge error, against a 1 cm/month design target). **Do not implement either until
  there is data.** A year of history cannot be migrated between them. Under §2.1 this is
  deferrable — ship unitless and the question waits.
- **Does the Body module need the ordinal discipline at all**, given its metrics are numeric?
  Decide deliberately rather than inheriting it.
- **On-device judge feasibility** is unproven.
- **LiDAR-only, or ship the fallback?** Restricting to Pro devices simplifies §5, but LiDAR
  exists only on iPhone 12 Pro and later Pro-tier models.
- **The corpus's own weaknesses**, which it states plainly: almost nothing is first-hand
  (one probe, 24 verified artefacts); agents self-reported saturation; demand estimates rest
  on a question corpus that is 164/172 invented rather than sampled from real users. Treat
  the demand fractions as directional, not precise. Re-run
  `brownfield/probes/verify-licenses.sh` before betting on any licence row.

---

## 14. Reference map

| Path                                                                  | Why                                                              |
| --------------------------------------------------------------------- | ---------------------------------------------------------------- |
| `brownfield/reports/CONSUMER_REFRAME.md`                              | **Current normative prioritisation.** Supersedes other orderings |
| `brownfield/STATE.md`                                                 | Programme handoff, next actions, known weaknesses                |
| `brownfield/reports/RECOMMENDED_STACK.md`                             | §0 and §12 especially — architecture calls, platform tiers       |
| `brownfield/reports/EXECUTIVE_SYNTHESIS.md`                           | Answers A–T, including what is marketing                         |
| `brownfield/capabilities/depth/DEPTH_AND_GEOMETRY.md`                 | LiDAR, Object Capture, kill list                                 |
| `brownfield/capabilities/body/BODY.md`                                | Anthropometry, site localisation                                 |
| `brownfield/capabilities/registration/LONGITUDINAL_CORRESPONDENCE.md` | Where the accuracy budget lives                                  |
| `brownfield/reports/LONGITUDINAL_MEASUREMENT.md`                      | Trend and change estimation                                      |
| `brownfield/licenses/VERIFIED_LICENSES.md`                            | First-hand licence verification                                  |
| `brownfield/patents/FREEDOM_TO_OPERATE_SURVEY.md`                     | Patent map — read §9 first                                       |
| `README.md`                                                           | Product framing and the honesty argument                         |
| `src/face/comparability.ts`                                           | The measured failure, in full                                    |
| `src/face/trend.ts`                                                   | Trend rules — port behaviourally                                 |
| `src/face/cadence.ts`                                                 | Why 3 days                                                       |
| `src/face/store.ts`                                                   | Data model, the `seq` bug                                        |
| `src/judge/types.ts`                                                  | The `VisualJudge` seam                                           |
| `src/styles/tokens.css`                                               | Authoritative design tokens                                      |
| `src/ui/components.module.css`                                        | Component specs                                                  |
| `src/ui/components.tsx`                                               | Component inventory                                              |
| `src/state/navigation.tsx`                                            | Screen and tab rules                                             |
| `src/screens/*.tsx` + `*.module.css`                                  | Per-screen layout                                                |
| `src/auth/AuthContext.tsx`                                            | Provider sign-in, session restoration, and account lifecycle     |
| `src/storage/accountStore.ts`                                         | Account-scoped local data boundary                               |
| `src/analysis/`                                                       | **Obsolete on iOS** — read for intent, do not port               |

The comments in the `src/` files and the provenance tags in `brownfield/` are load-bearing.
They record what was measured and what failed, not just what the code does.
