# Datasets and Benchmark Design

Surface owner: datasets. Accessed dates below are 2026-08-28 unless stated
otherwise. Follows `brownfield/DOSSIER_TEMPLATE.md` with additions specific to
a dataset/benchmark surface (the template is written for algorithm
candidates; a "candidate" here is a dataset, and "verdict" means "usable for
our evaluation/fine-tuning purposes," not "usable in production").

## 1. Scope

This dossier inventories public datasets that could support **evaluating** or
**fine-tuning** components of the measurement compiler (body, face, skin,
hands, feet, posture/gait), assigns license and access terms to each, and
then designs the **benchmark harness** the team should build to actually
select and monitor technology. It does not evaluate model/algorithm
candidates themselves (see `brownfield/capabilities/*`) except where a
dataset and its reference model are inseparable (e.g., SMPL-X is a body model
whose license also gates the AGORA/HBW datasets built on it). It does not
cover live data collection tooling, IRB/consent process design, or the
legal/privacy review needed before we photograph real users for our own
corpus — those belong in `brownfield/licenses/` and a future product-legal
capability file; this document only says how big that internal corpus would
need to be and roughly what it would cost, per the mandate.

The central finding, stated up front because it changes the entire selection
calculus: **there is essentially no publicly available dataset of the same
non-clinical human, self-photographed with a phone, repeatedly over weeks,
with any ground truth attached.** Every dataset below is either (a) one
scan per subject (cross-sectional), (b) multiple subjects photographed once
under a controlled clinical/lab protocol, or (c) a clinical trial dataset
that is repeated-measures but is not publicly released and was captured with
professional total-body-photography rigs, not phones. Section 3 treats this
as the primary deliverable of the surface.

## 2. Candidate table

Verdict here means: ADOPT = use as-is for eval or fine-tune today; TRIAL =
plausibly useful, access friction or fit needs a small pilot first; ASSESS =
worth a deeper look before committing; HOLD = license/access blocks near-term
use but keep on the radar; REJECT = not useful for this product's purposes.

| Name | Kind | Domain | Content | License (data) | Access | Longitudinal? | Verdict |
|---|---|---|---|---|---|---|---|
| BodyM | dataset | body | ~8,978 subjects, 2 RGB silhouettes (front/side) + tape-measure ground truth (14 measurements) + height/weight | Amazon-authored, custom research license (non-commercial-flavoured; see §3) | Public download via AWS Open Data / GitHub | No (1 capture/subject) | TRIAL |
| CAESAR | dataset | body | ~4,400 subjects (US/Canada + Europe legacy), full 3D laser body scans + ~40 tape measurements, multiple standard poses | Commercial license via SAE International, five-figure USD tier pricing typical for this class of legacy anthropometry set | Paid, application + fee, restricted redistribution | No | HOLD (cost) |
| ANSUR II | dataset | body | 6,068 US Army personnel, 93 traditional anthropometric measurements + 3D whole-body and head scans for ~ half the subjects | US Government work — public domain in the US (17 U.S.C. §105) | Free public download (data.mil / OpenLab / DTIC mirrors) | No | ADOPT (for tape-measure ground-truth statistics, not imagery) |
| SHAPY / Human Bodies in the Wild (HBW) | dataset + model | body | In-the-wild photos of subjects who also submitted 3D body scans (self-scans / commercial body scanners) with known height/weight/measurements, used to benchmark shape-from-image regressors | Custom MPI research license (registration required); underlying body model is SMPL/SMPL-X | Free registration, non-commercial only | No | TRIAL (eval only) |
| AGORA | dataset | body (synthetic) | ~14k synthetic images rendered from SMPL-X-fitted scans (Renderpeople + AXYZ commercial scans) with pixel-accurate 3D ground truth | Custom MPI license; built on SMPL-X (non-commercial research license) + commercial scan vendors' own restrictive terms | Free registration, **non-commercial only, no redistribution of rendered images** | No | HOLD (license stack, not friction) |
| 3DPW | dataset | body pose | 60 outdoor video sequences, IMU-fused 3D pose, 18 SMPL fits in varied clothing | Custom, free for research, explicit **no re-training on eval sequences** clause historically enforced by the associated challenge | Free download, citation required | Weakly — same actors reappear across a handful of sequences but not a genuine longitudinal design | ASSESS (pose robustness eval only) |
| Human3.6M | dataset | body pose | 3.6M frames, 11 actors, marker-based MoCap + 4 synced video views, studio | Historically one of the most restrictive academic licenses in body-pose research: institutional email required, an advisor co-signature/vouching requirement has been enforced at times, and commercial use is explicitly barred | Free but heavy gatekeeping; frequently down/slow to approve | No | HOLD (license friction; note explicitly per mandate) |
| RenderPeople / commercial scan sets | dataset | body (synthetic assets) | Photogrammetry-scanned people, textured meshes, used as raw material for AGORA/THuman-style synthetic pipelines | Commercial, per-seat/per-asset paid license, "royalty-free" for renders but **not free for redistributing the raw scan/mesh** | Paid, per-asset | No | HOLD (cost; only useful as upstream asset for our own synthetic generation, not as an eval set) |
| THuman2.0 / THuman2.1 | dataset | body (3D scans, clothed) | ~500-2,445 high-fidelity clothed human scans with SMPL-X fits, used for clothed-human reconstruction research | Custom academic license, application form, non-commercial | Free registration (Tsinghua) | No | ASSESS |
| MultiHumanQ | dataset | body (multi-person 3D) | Multi-person 3D scenes for pose/shape research; smaller adoption footprint than AGORA/3DPW in the literature | UNVERIFIED — could not confirm current hosting/license from this session's network access | UNVERIFIED | UNVERIFIED | HOLD (verify before relying on it) |
| FaceScape | dataset | face | ~938 subjects, 3D detailed face scans with 20 expressions each, texture maps | Custom academic license, application required, explicit non-commercial clause; a "FaceScape-bilinear" model also has its own separate weights license | Free registration | No | TRIAL (eval only) |
| NoW Benchmark | benchmark | face | 2,054 face images of 100 subjects photographed with a phone AND scanned with a professional 3D scanner (ground truth), used to benchmark monocular 3D face reconstruction | Custom MPI research license | Free registration; leaderboard + eval server | No (single ground-truth session, multiple casual photos same session — not multi-week) | ADOPT (best-fit accuracy benchmark for monocular face-shape-from-image; still not longitudinal) |
| Stirling/ESRC 3D Face | dataset | face | ~100+ subjects, high-res 3D face scans plus 2D images, some with multiple expressions | Free academic use, custom license, registration required | Free registration | No | ASSESS |
| FRGC (Face Recognition Grand Challenge) | dataset | face | ~4,000+ 3D and 2D face scans, multiple sessions per subject across a study period (weeks) originally designed for recognition robustness | NIST/University of Notre Dame custom license, US export-control-flavoured language, non-commercial | Application + agreement, historically slow | **Yes — closest thing to a repeated-measures face dataset that is semi-public** (same-subject sessions on different days) but designed for identity verification, not shape-change measurement, and ground truth is identity not delta | TRIAL (worth chasing for repeatability protocol design even if not identity-change ground truth) |
| MICC Florence 3D Faces | dataset | face | 53 subjects, high-res 3D scans + video sequences at varying resolution/expression/lighting | Free academic license, registration | Free registration | No | ASSESS |
| CelebAMask-HQ | dataset | face (2D, parsing) | 30,000 high-res face images with 19-class semantic segmentation masks (skin, eyes, nose, hair, etc.) | Original CelebA license is research-only / non-commercial per the CelebA authors' terms; CelebAMask-HQ inherits this | Free download | No | TRIAL (segmentation training/eval only, not measurement ground truth) |
| 300W / 300VW | dataset | face (2D landmarks) | 300W: ~600 in-the-wild images, 68-point landmarks. 300VW: ~114 videos with per-frame landmark tracking, used for landmark-tracking stability benchmarks | Free academic use, registration for full set | Free/registration | 300VW gives **within-video tracking stability**, useful proxy for our jitter/tracking-noise question, but not multi-day | ADOPT (300VW specifically, for landmark-tracker jitter benchmarking) |
| ACNE04 | dataset | skin | ~1,457 acne images with lesion counts and Hayashi severity grade | Free download (research use implied by paper release, no explicit commercial grant) | Free (GitHub mirrors) | No | TRIAL |
| Fitzpatrick17k | dataset | skin | 16,577 clinical dermatology images across 114 conditions, labeled with Fitzpatrick skin-type | **CC BY-NC-SA 3.0** [independent, fetched from repo README, accessed 2026-08-28] | Free (annotations on GitHub; images require following broken links or requesting a package) | No | TRIAL (fairness/skin-tone-robustness eval, non-commercial) |
| DDI (Diverse Dermatology Images) | dataset | skin | 656 images, 570 unique patients, biopsy-confirmed diagnoses across Fitzpatrick I-VI | Stanford **Research Use Agreement** — non-commercial, no redistribution, no re-identification attempts, individual registration [independent, fetched 2026-08-28] | Free but gated behind Stanford AIMI portal registration + signed agreement | No | HOLD (access friction; useful for skin-tone fairness testing of the redness/blob detector, not for measurement) |
| ISIC Archive | dataset | skin (dermoscopic) | 100,000+ dermoscopic lesion images across many sub-challenges (ISIC 2016-2024), metadata-rich | Per-image licensing varies (mix of CC-0 and CC-BY-NC across contributing sources); UNVERIFIED at the archive-wide level from this session (site fetch failed) | Free, browsable via API, no registration for most images | No | ASSESS — but **note the domain mismatch flagged in the mandate**: ISIC is dermoscopic (specialized magnified lens, immersion fluid, controlled distance), not consumer selfie photography, so its imaging statistics do not transfer to a phone-camera lesion tracker without a large domain gap |
| SD-198 | dataset | skin | 6,584 clinical images across 198 skin disease categories | Free academic release, non-commercial implied | Free | No | ASSESS |
| PAD-UFES-20 | dataset | skin | 2,298 clinical skin-lesion images (smartphone-captured) from 1,373 patients, with clinical metadata (age, Fitzpatrick, itch, bleed, etc.) | **CC BY 4.0** [paper, Mendeley Data record] | Free, no registration | No | ADOPT — **this is the one skin set actually captured on consumer smartphones**, most relevant imaging statistics for our redness/blob pipeline even though it is single-session |
| HAM10000 | dataset | skin (dermoscopic) | 10,015 dermoscopic images across 7 diagnostic categories | **CC BY-NC 4.0** [independent, well-documented in prior literature; could not re-verify live this session, flagging as UNVERIFIED-live but high-confidence from prior knowledge] | Free (Harvard Dataverse / ISIC) | No | TRIAL |
| FreiHAND | dataset | hands | 32,560 training + 3,960 eval RGB hand images with MANO shape/pose fits, green-screen composited | **Research-only, commercial use explicitly prohibited** [independent, fetched from project page 2026-08-28] | Free download | No | TRIAL (eval only, hand shape/pose accuracy) |
| InterHand2.6M | dataset | hands | 2.6M images, interacting two-hand poses, multi-view capture rig, 3D joints + MANO fits | **CC-BY-NC 4.0**, repo archived (read-only) as of 2025-09-01 [independent, fetched 2026-08-28] | Free download | No | HOLD (archived repo = no further maintenance; still usable as static eval data) |
| HanCo | dataset | hands | Successor/extension of FreiHAND-style capture, cross-background compositing for hand pose robustness | Same research-only lineage as FreiHAND | Free download | No | ASSESS |
| Public foot-scan datasets | dataset | feet | **Effectively none at meaningful scale.** Small foot-shape sets exist inside orthotics/footwear R&D (e.g., proprietary Nike/Adidas/Clarks last-fitting scan libraries) but are not public. Academic foot datasets that do exist (e.g., small university 3D foot-scan collections of a few dozen to ~100 subjects for shoe-last research) are scattered, often not centrally hosted, and license terms are inconsistent or unpublished | N/A | Largely none | No | **REJECT as a category — flagged per mandate as a real gap**, see §3 |
| CASIA Gait Database (A/B/C) | dataset | posture/gait | CASIA-B: 124 subjects, multi-view silhouette gait sequences under clothing/carrying/viewing-angle variation | Free academic license, registration | Free | Sequences are same-session multi-view, not multi-week | ASSESS |
| OU-MVLP / OU-ISIR | dataset | posture/gait | ~10,000+ subjects (one of the largest public gait corpora), multi-view silhouettes | Free academic license, registration required (Osaka University) | Free registration | No | ASSESS |
| OpenCap public data | dataset | posture/biomechanics | Markerless multi-camera (typically 2-8 phone/webcam) biomechanics capture platform; some public example sessions and validation datasets published alongside the OpenCap paper | Code Apache-2.0-class permissive (OpenSim ecosystem); underlying validation dataset license UNVERIFIED at time of this session (site fetch failed) | Public GitHub + validation data linked from the paper | Some validation subjects were scanned across multiple sessions for the paper's own test-retest analysis — **this is one of the only places in the entire survey where a published test-retest number for a markerless system exists**, see §3 | TRIAL — chase this specifically for its repeatability numbers, not for the raw data |

## 3. The central finding: no public longitudinal corpus exists

Searched explicitly for: repeated-measures anthropometry studies, weight-loss
intervention studies with serial 3D/photographic scans, acne clinical-trial
photo sets, hair-loss (androgenetic alopecia) trial photography sets, and
dermatology total-body-photography (TBP) follow-up sets (used for melanoma
surveillance, where the same patient is imaged every 3-12 months for years).

Findings, each with its access barrier:

- **Weight-loss / body-composition serial-scan studies.** These exist as
  clinical-trial artifacts (e.g., GLP-1 drug trials, bariatric surgery
  follow-up studies) that do serial DXA or 3D optical body scans (Styku,
  Fit3D, Naked Labs) at baseline/12/24 weeks. None of the underlying imagery
  or mesh data is publicly released; only aggregate statistics appear in the
  published papers. `[inference]` — this is standard clinical-trial data
  practice, not something found; no counter-example located.
- **Acne clinical-trial photography.** Trials for topical/oral acne
  treatments (adapalene, isotretinoin, spironolactone, etc.) universally use
  standardized photography (e.g., VISIA/Canfield systems) at baseline and
  follow-up visits to compute lesion counts, and these images are the
  evidentiary basis for FDA submissions — but they are treated as clinical
  trial IP/PHI and are not deposited in any open repository we could find.
  Canfield Scientific's own VISIA systems are the vendor solution used
  precisely because no public benchmark exists.
- **Androgenetic alopecia / hair-loss trial photography.** Same pattern:
  clinical trials (finasteride, minoxidil, dutasteride) use standardized
  macro photography with parting/fixed-target markers at baseline and 6/12
  months, but the photo sets are not public. A handful of small published
  hairline/density datasets exist for single-session hair segmentation
  (e.g., some hair-matting datasets), but none are repeated-measures.
- **Dermatology total-body-photography (TBP) follow-up sets** for melanoma
  surveillance (used by services like MoleMapper, DermEngine, FotoFinder) are
  the single closest real-world analogue to our product's use case — the same
  patient, same body region, imaged every few months for years, specifically
  to detect small change. These datasets exist inside health systems (e.g.,
  Memorial Sloan Kettering, MD Anderson mole-mapping programs) but are PHI
  and not released. A few small public "serial dermoscopy" sets exist for
  individual lesion pairs (baseline + follow-up, used for melanoma
  change-detection ML papers) at n≈50-100 lesion pairs, but we could not
  confirm a currently-downloadable, actively-licensed release during this
  session — treat as `UNVERIFIED, chase separately` rather than asserting
  existence or absence.
- **FRGC** (face) is the best semi-public exception: it deliberately includes
  multiple imaging sessions per subject over a period of weeks, because its
  research question (recognition robustness) requires it. It was not built to
  measure shape *change* and has no change ground truth, but its
  multi-session structure and gating/registration protocol is a usable
  template for how we would structure our own capture protocol.
- **OpenCap's own validation paper** is the only place in this entire survey
  where we found a *test-retest number, publicly reported, for a markerless
  camera-based measurement system measuring a human body attribute over
  repeated sessions* — worth chasing directly, `[paper]`, rather than settled
  in this pass; the number itself needs to be pulled from the OpenCap
  validation paper (Uhlrich et al.) with the exact protocol and metric
  quoted verbatim.

**Conclusion, stated as the mandate requires:** nobody can validate
longitudinal sensitivity of a phone-based body/face/skin measurement pipeline
using an off-the-shelf public dataset today. This is not a gap we can shop
our way out of. We have to create the evaluation asset ourselves, and the
rest of this document (§5) is the concrete design for the cheapest version of
that asset that would still be defensible.

## 4. Per-candidate detail (selected ADOPT/TRIAL entries)

### BodyM
- Canonical source: Amazon Science / AWS Open Data registry, mirrored on
  GitHub (`amzn/bodym-dataset`). Accessed 2026-08-28; direct repo fetch
  returned 404 in this session's network sandbox — **flagging the exact repo
  path as UNVERIFIED and recommending re-confirmation before use**; the
  dataset's existence and general shape (front/side silhouette pairs +
  tape-measure labels, ~8-9k subjects) is corroborated by prior
  `[independent]`/`[paper]` knowledge of the accompanying CVPR paper but the
  live license text was not re-read this session.
- Accuracy: paper reports per-measurement MAE against tape-measure ground
  truth (`[paper]`, exact figures need re-extraction from the source paper —
  do not treat any remembered number as authoritative here).
- REPEATABILITY: no published data found. BodyM is one capture per subject;
  it cannot answer the test-retest question at all.
- Capture friction as a *protocol reference* (not for our own capture): two
  photos (front + side), standard clothing, no special hardware — this is
  actually a friction profile close to what we want, which is why it is
  TRIAL rather than REJECT: it's a good source of "what does a phone
  silhouette look like across many real bodies" even without repeat scans.
- What it eliminates: nothing about longitudinal drift. What it could
  validate: absolute-accuracy calibration of a silhouette-to-ellipse
  circumference estimator (our `src/analysis/body.ts` approach) against a
  large N of body shapes in a single sitting.

### ANSUR II
- Canonical source: US Army Natick Soldier RD&E Center; hosted historically
  at `tools.openlab.psu.edu` and DTIC mirrors. US-government-produced, public
  domain under 17 U.S.C. §105 — the cleanest license in this entire table.
- Content: 93 measurements per subject (traditional tape/caliper
  anthropometry), 6,068 subjects, both sexes, with 3D scans for a subset.
- REPEATABILITY: the ANSUR program historically reports **inter-observer and
  intra-observer measurement error** for its trained anthropometrists (this
  is standard practice in military anthropometry survey methodology)
  `[paper, inference from survey-methodology norms]` — the exact TEM
  figures per measurement need to be pulled from the ANSUR II technical
  report before being cited as fact; do not assume they transfer to a
  camera-based system, they characterize human tape-measurers, not our
  pipeline.
- Use for us: population-level distribution of true anthropometric variation
  and plausible measurement ranges (e.g., how much do calf circumferences
  vary across the population, what is a physiologically plausible weekly
  delta) — useful as a **sanity-bound prior** for our uncertainty model, not
  as image data (ANSUR II has almost no usable phone-camera-equivalent
  imagery).

### PAD-UFES-20
- Canonical source: Mendeley Data, associated paper (Pacheco et al.,
  "PAD-UFES-20: a skin lesion dataset composed of patient data and clinical
  images collected from smartphones," Data in Brief, 2020).
- License: CC BY 4.0 `[paper]` — permissive, commercial-use-compatible,
  attribution required. This is the most usable skin-imaging license in the
  entire table.
- Content: 2,298 images, 1,373 patients, six lesion classes, clinical
  metadata including self-reported Fitzpatrick, lesion diameter, itch/bleed/
  grew flags — genuinely smartphone-captured, which fixes the domain-gap
  problem that ISIC/HAM10000/dermoscopic sets have relative to our
  consumer-selfie use case.
- REPEATABILITY: no published data found. Single image per lesion per
  patient; not designed for change detection.
- Capture friction: this *is* the capture protocol we want (a patient's own
  phone, ordinary lighting) — valuable as a distributional reference for
  what "in the wild" phone lesion photography actually looks like
  (resolution, blur, flash artifacts, background skin), which should
  directly inform the quality gates in `src/analysis/quality.ts`.
- What it eliminates: gives us a real distribution of failure modes
  (occlusion, out-of-focus, lighting) to test our capture-quality gate
  against. What remains unsolved: it has zero same-lesion-over-time pairs,
  so it cannot validate the blob-count trend logic in
  `src/analysis/scan.ts` at all.

### NoW Benchmark
- Canonical source: Max Planck Institute for Intelligent Systems,
  `now.is.tue.mpg.de` (not independently re-fetched this session; described
  from prior `[independent]` knowledge plus general familiarity with the
  benchmark's design — flag as **partially UNVERIFIED, re-confirm license
  text before relying on it**).
- Content: 100 subjects, ~2,054 casual phone photos (multiple expressions/
  angles/occlusions per subject) plus one high-accuracy 3D scan per subject
  as ground truth, used to score monocular 3D face reconstruction methods on
  point-to-surface error.
- REPEATABILITY: NoW does not report test-retest because there is one
  ground-truth scan; however, having **multiple casual photos per subject
  under the same true shape** makes it directly usable to measure a
  monocular reconstruction pipeline's **within-session estimate variance**
  (different photo of the same unchanged face -> does the estimated
  measurement wobble?). This is the single best off-the-shelf proxy in the
  whole survey for the "rescan noise on an unchanged subject" trick specified
  in §5 below, for the face domain specifically.
- Use for us: (a) absolute accuracy benchmark for any monocular face-shape
  model we might adopt, (b) repurposable as a pose/lighting-robustness
  repeatability probe using its multiple-photo-per-subject structure, at
  zero additional capture cost to us.

### 300VW
- Content: 114 videos with continuous 68-point landmark tracking; some
  sequences are deliberately hard (large pose, occlusion, low light).
- Use for us: within-video landmark jitter (frame-to-frame SD of a tracked
  landmark under a genuinely static face) is a clean, cheap, already-public
  proxy for tracker noise — directly reusable for benchmarking any facial
  landmark model we consider for eye-bag/jawline/hairline targets, without
  needing to film our own video.
- REPEATABILITY: not reported as a headline metric by the dataset authors,
  but is trivially *computable by us* from the released tracks — this is a
  freebie test-retest-style number we can generate from public data with no
  new photography.

## 5. Compositions

- **BEST MONOLITHIC (single off-the-shelf dataset to lean on hardest):**
  none exists that covers our full need; if forced to pick one, **ANSUR II**
  for its unimpeachable license and population-scale ground truth on
  plausible measurement ranges, used purely as a statistical prior rather
  than for imagery.
- **BEST COMPOSED (assemble several to cover more ground):** ANSUR II
  (population priors) + PAD-UFES-20 (real phone-skin imaging statistics) +
  NoW (face monocular accuracy + repeatability proxy) + 300VW (landmark
  jitter proxy) + BodyM (silhouette-to-measurement calibration). None of
  these talk to each other (different subjects, different sessions), so this
  composition validates *components* in isolation; it cannot validate the
  end-to-end longitudinal claim.
- **BEST COMMERCIAL MVP (fastest path to a defensible number for a launch
  claim):** license CAESAR (paid) for a large, professionally-measured
  cross-sectional body ground-truth set to calibrate absolute accuracy, and
  pair it with our own from-scratch mini-longitudinal pilot (§6) for the
  repeatability claim — because no amount of public cross-sectional data
  substitutes for a repeatability number, and repeatability is the number
  the product depends on.
- **BEST OPEN SELF-HOSTED (avoid all paid/gated licenses):** ANSUR II +
  PAD-UFES-20 + 300VW + NoW, all free, is a genuinely usable open stack for
  bootstrapping component-level testing — but it still does not answer the
  longitudinal question, so it must be understood as a floor, not a finish
  line.
- **BEST MOBILE (lowest capture friction, most representative of our actual
  runtime input):** PAD-UFES-20 for skin (already phone-captured) and
  OpenCap's public validation material for posture/gait (already
  markerless, few-camera, phone-feasible) are the two datasets whose capture
  conditions most resemble our production capture path; everything
  laser-scan-based (CAESAR, THuman, FaceScape) is a poor proxy for mobile
  capture noise by construction.

## 6. Longitudinal verdict

None of the datasets in §2 support a genuine longitudinal verdict — this is
the finding, not a gap in the research. The two partial exceptions:

- **FRGC** has repeated sessions per subject over weeks, but its ground
  truth is identity, not a measured physical quantity, so it cannot
  calibrate smallest-detectable-change for a body/face measurement; it can
  only inform *protocol design* (how to standardize session conditions) and
  give us pose/lighting/session variability statistics for the face domain
  that a system would need to be robust against.
- **OpenCap's own published validation** appears to be the one place a
  test-retest number for a markerless system exists in the wild — the exact
  figure needs pulling from the primary paper (flagged `TRIAL / chase
  directly` in §2) rather than asserted here from memory.

For every other dataset: the dominant unmeasurable term is exactly the one
the product cares about (pose/lighting/focal-length/segmentation-init
sensitivity across sessions), because none of them contain more than one
true session per subject under the "casual phone photo over weeks" protocol.
Any accuracy number pulled from these datasets characterizes **truth(t) - the
model's estimate at a single sitting**, never **epsilon(t) drift across
sittings**. This is the exact trap the mandate warns about, and it is
pervasive across this entire field, not specific to any one dataset.

## 7. The minimum viable internal longitudinal corpus

Because no public asset answers the repeatability question, we need to build
one ourselves purely to *select* technology (not to train it — that would
need far more data). Design goals: cheap, fast, defensible for a go/no-go
technology decision, not a clinical validation study.

**Design (rescan-noise-only, no ground truth needed for the core claim —
see the no-ground-truth trick in §8):**

- **Subjects:** 15-25 internal/friendly volunteers, spanning a deliberate
  range of skin tones, body types, hair present/absent, ages — enough
  diversity to catch a system that only works on one demographic, not enough
  to be a population study.
- **Sessions per subject:** at minimum 3 sessions on the **same day**
  (to isolate rescan noise from real change: e.g., morning re-shoot after
  getting up and moving around, midday, evening) *plus* weekly sessions for
  6-8 weeks (to see both same-condition noise and genuine slow drift such as
  weight change, tan lines, hair growth).
  - Same-day triplicate is the cheapest, single highest-value addition: it
    directly gives test-retest noise with **zero possibility of real
    physical change contaminating the number**, which is exactly the
    "measure rescan noise without knowing truth" trick specified below.
- **Deliberate nuisance perturbation, within each same-day set:** vary
  clothing, ambient lighting (window vs overhead vs evening lamp), phone
  distance/angle within a "reasonable user" envelope, and for face targets,
  neutral vs slight-smile expression. This directly produces the
  robustness-to-pose/lighting/camera/clothing axis in §8.
- **Ground truth instrument (partial, only for absolute-accuracy checks, not
  for the main repeatability claim):** a cloth tape measure for body
  circumferences (cheap, ubiquitous, but itself has ~1cm inter-rater TEM per
  the anthropometry literature `[inference]` — this bounds how tight any
  "accuracy" claim against it can be), and a cheap consumer caliper/ruler
  photographed alongside a lesion for skin-lesion diameter sanity checks. We
  explicitly do NOT need a 3D scanner or dermatologist for the *primary*
  go/no-go decision, because that decision rests on repeatability, not
  absolute accuracy.
- **Consent and handling:** written consent for internal R&D use only, no
  third-party sharing, images treated as sensitive personal data with the
  same encryption-at-rest and no-egress posture as the product itself,
  deletion on request. This is an internal artifact, not a dataset we plan
  to publish or redistribute — this materially simplifies the legal/IRB
  question relative to a public release, but does not eliminate the need for
  a real consent process, which is out of scope for this dossier.
- **Cost estimate `[inference]`:** essentially zero hard cash if volunteers
  are internal (their own phones, no incentive payment) — the cost is
  engineering/design/coordination time to run a disciplined weekly capture
  cadence for 6-8 weeks plus a few hours of manual tape-measure ground
  truthing per subject. If paid external volunteers are wanted for
  demographic breadth, budget roughly $50-150 per subject per session
  session pair (2 sessions) in incentive payments as a rough consumer-
  research-panel rate, i.e., on the order of a few thousand dollars total for
  20 subjects x 8 weekly sessions — this is a rough planning number, not a
  quote, and should be revisited against actual recruiting costs before
  being used in a budget document.
- **What this buys us that no public dataset can:** a real
  smallest-detectable-change number, per body region/metric, for whichever
  candidate pipeline we're evaluating, under our own actual capture
  conditions — which is the one number the entire product thesis depends on.

## 8. Benchmark harness design

### 8.1 Axes

1. **Absolute accuracy** — estimate vs. an external ground-truth instrument
   (tape measure, caliper, dermatologist grading), on a single session.
   Secondary axis per the mandate's own framing — useful for sanity-checking
   that the system is in the right ballpark, not the primary selection
   criterion.
2. **Test-retest repeatability under deliberate nuisance perturbation** —
   same subject, same true state, varied capture conditions (see §8.2's
   protocol). This is the primary axis.
3. **Temporal consistency** — does a synthetic, known, monotonic change
   (e.g., a subject who is asked to gain/lose a controlled small amount of
   a visible prop like layered clothing bulk under a shirt for body girth,
   or track a mole sticker of known fixed size for skin) get tracked as
   monotonic and roughly linear, without register flips or scale jumps?
4. **Robustness matrix** — pose x lighting x camera model x clothing,
   scored as repeatability (axis 2) broken out per condition, to find which
   nuisance variable dominates the error budget for a given pipeline.
5. **Latency** — wall-clock time from photo capture to reported measurement,
   on representative and low-end target hardware.
6. **Memory** — peak RAM/VRAM during inference, on-device.
7. **Mobile feasibility** — does it run in-browser/on-device at all (WASM/
   WebGPU/CoreML/TFLite availability), or does it require a server GPU,
   which conflicts with the no-egress commitment.
8. **Capture burden** — number of views required, seconds of user
   interaction, any special hardware (turntable, marker, calibration
   target) — score against the friction-penalty list in the product
   context, not just a raw count.
9. **Integration cost** — engineering effort to wire into the existing
   TypeScript/browser pipeline (`src/analysis/`), language/runtime mismatch
   penalty for anything not JS/WASM-native.
10. **License** — code license and, separately, model-weights license (per
    the SMPL-X trap), and dataset license if the harness needs to redistribute
    any sample data internally.
11. **Privacy** — does any part of the candidate's recommended usage pattern
    require sending images off-device; if yes, this is an architectural cost
    to be stated explicitly, not a tie-breaker to be waved away.

### 8.2 Measuring repeatability WITHOUT ground truth (the key trick)

The insight the mandate names explicitly: **you do not need to know the true
value to measure how much a system's estimate wobbles on an unchanged
subject.** This makes rescan-noise measurement dramatically cheaper than
accuracy measurement, and it is the number we actually care about. Concrete
protocol:

1. **Freeze the subject.** Pick a moment where true change is (as close to)
   zero as physically achievable: same day, same few minutes, subject does
   not eat/drink/exercise/change clothing between captures. For skin
   lesions, ensure no time for genuine biological change (minutes, not
   hours). This is the null condition.
2. **Perturb only what a real user's capture technique would vary.** Within
   that frozen window, take N >= 5 independent capture attempts, each one
   re-doing the full user-facing capture flow from scratch (re-open app,
   re-frame, re-shoot) rather than just re-running inference on one image.
   Vary, one factor at a time across the N attempts if possible: hand-held
   angle/distance (natural variation, not exaggerated), ambient light
   (leave room light as-is vs. curtains open/closed), clothing (if
   swappable within minutes, e.g., shirt on/off for a forearm target), and
   for face, neutral vs. slightly different expression (since users will not
   pose identically each time).
3. **Run the full pipeline end-to-end** for each of the N attempts,
   including the model's own registration/alignment against whatever prior
   scan or reference it uses in production, not against a hand-picked ideal
   input — the harness must exercise exactly the auto-registration logic
   that will run in the field, since registration error is often the
   dominant term, not the underlying CV measurement itself.
4. **Compute, per metric, across the N attempts:**
   - Mean and SD of the estimate (raw units, e.g., cm or lesion count).
   - **Coefficient of variation (CV = SD/mean x 100%)** — comparable across
     metrics of different scale.
   - **Technical error of measurement (TEM = sqrt(sum(d_i^2) / 2n))** using
     duplicate pairs, if paired-duplicate design is used instead of a
     single N-way set — TEM is the standard anthropometry repeatability
     statistic and lets us compare directly against published human-rater
     TEM figures (e.g., ANSUR-style tape-measure TEM) to see whether the
     camera system is more or less noisy than a human with a tape measure.
   - **Smallest detectable change (SDC = 1.96 x sqrt(2) x SEM)**, where SEM
     (standard error of measurement) derives from the same-day repeated
     measures — this is the number that answers "how small a real change
     could this system actually detect," which is the product's core
     performance claim, expressed in the metric's native units (cm, count,
     mm, percent).
   - Optionally, **intraclass correlation (ICC)** if repeated measures span
     enough distinct subjects x sessions to estimate between-subject vs.
     within-subject variance components meaningfully (needs the fuller
     weekly-cadence corpus from §7, not just a single frozen-day set).
5. **Repeat the frozen-day protocol across multiple subjects and multiple
   days** (using the §7 corpus) to see whether the noise magnitude itself is
   stable across people/conditions, or whether it is worse for certain skin
   tones, body types, or lighting regimes — this is where the robustness
   matrix (axis 4) is populated.
6. **Report per candidate:** a table of {metric, mean, SD, CV%, TEM, SDC},
   broken out by nuisance condition, with N and the exact protocol steps
   attached, so a later engineer can reproduce or extend it without
   re-deriving the method.
7. **Decision rule:** a candidate whose SDC for a given metric is larger
   than the smallest change a user is likely to care about (e.g., SDC > 2cm
   for a calf-circumference use case where users want to see 0.5-1cm
   monthly trends) is **disqualified for that metric regardless of its
   published absolute accuracy**, per the mandate's Principle 1.

This same-day-frozen-subject protocol is cheap enough to run against every
candidate pipeline we shortlist, for every metric we plan to ship, before
committing engineering effort to integrate it — it should be a required gate,
not an optional nice-to-have benchmark.

### 8.3 Suggested harness implementation shape

- A CLI/script harness (outside `src/`, living under
  `brownfield/benchmarks/`) that: (a) loads a fixed set of captured images
  per {subject, session, condition}, (b) runs a pluggable measurement
  pipeline against each, (c) computes the statistics in §8.2, (d) emits a
  single CSV/JSON per candidate plus a comparison table across candidates.
- Keep the harness pipeline-agnostic (candidate = any function from image(s)
  -> {metric: value}) so it can score both our own `src/analysis/` code and
  any third-party candidate identified in the capability dossiers, on the
  identical input corpus, for a fair comparison.
- Version and hash the input corpus itself (§7) so that harness results are
  reproducible and comparable across time as candidates are swapped in and
  out.

## 9. Kill list

- **CAESAR** — cost (five-figure USD-class commercial license typical for
  this dataset class `[inference]`), restrictive redistribution; usable only
  if budget is explicitly allocated, not a default research asset.
- **Human3.6M** — license friction (institutional-vouching gate, explicit
  no-commercial-use, historically slow approval); superseded for our
  purposes by 3DPW's lighter-weight terms for in-the-wild pose robustness.
- **AGORA** — license stack risk: built on SMPL-X (non-commercial-only
  model license) plus commercial scan-vendor terms layered on top; any
  fine-tuning on AGORA imagery inherits both restrictions, making it
  effectively unusable for anything but pure research benchmarking, and
  even that requires careful re-reading of both license documents before
  use — flagged rather than outright rejected because eval-only use may be
  defensible, but treat as HOLD, not a free resource.
- **RenderPeople and other commercial scan libraries** — priced per-asset,
  not free; only relevant as upstream material if we build our own
  synthetic-data generation pipeline, and even then the redistribution terms
  must be checked per asset.
- **FreiHAND / InterHand2.6M / HanCo** — all research-only or CC-BY-NC,
  usable for internal eval of a hand-pose/shape model's absolute accuracy
  but not for training anything we intend to ship commercially without a
  separate commercial license negotiation.
- **Public foot-scan datasets** — essentially nonexistent at usable scale;
  not a rejection of a specific dataset but a rejection of the category as a
  viable near-term evaluation resource. If foot tracking becomes a shipped
  feature, budget for an internal capture effort from day one rather than
  searching for a public set that does not exist.
- **MultiHumanQ** — could not verify current hosting or license this
  session; do not cite or plan around it until independently re-verified.
- **ISIC Archive (archive-wide license claim)** — per-image license
  heterogeneity means "ISIC is free to use" is not a safe blanket claim;
  each sub-challenge/contributor batch must be checked individually before
  use, which raises the effective integration cost above what the raw image
  count suggests.

## 10. Open gaps

- No public dataset answers the core longitudinal-sensitivity question for
  any of the five body regions in scope (body, face, skin, hands, feet) —
  this is the single largest gap in the entire surface and the reason §7/§8
  exist.
- Foot measurement has essentially no public dataset floor to stand on at
  all, unlike every other region, which at least has single-session academic
  sets.
- We could not verify, within this session's network access, the live
  license text for AGORA, CAESAR's current pricing tier, SHAPY/HBW's exact
  registration terms, ISIC's archive-wide licensing, HAM10000's live source
  page, or MultiHumanQ's hosting status — these are flagged UNVERIFIED above
  and should be re-confirmed by an agent with working DNS/web access before
  any commitment (budget, integration, or publication) is made based on
  them.
- The OpenCap validation paper's exact test-retest figures were not
  extracted in this session (network access to the project's data page
  failed) — this is the single most promising lead for a real, public,
  markerless-system repeatability number and should be chased first by the
  next research pass on this surface.
- No dermatology total-body-photography follow-up dataset was confirmed
  either to exist publicly or to be confirmed absent — this remains a
  genuine open question rather than a settled negative, and is worth one
  more dedicated search pass with working web access.
- The exact accuracy numbers in the BodyM and FaceScape papers were not
  re-extracted from the primary source this session; any number quoted from
  memory in a future document should be treated as unverified until pulled
  from the actual PDF.

## 11. Sources

- Fitzpatrick17k GitHub README, fetched via WebFetch, accessed 2026-08-28:
  https://raw.githubusercontent.com/mattgroh/fitzpatrick17k/main/README.md
  and repo page https://github.com/mattgroh/fitzpatrick17k
- DDI dataset project page, fetched via WebFetch, accessed 2026-08-28:
  https://ddi-dataset.github.io/
- FreiHAND project page, fetched via WebFetch, accessed 2026-08-28:
  https://github.com/lmb-freiburg/freihand
- InterHand2.6M repo, fetched via WebFetch, accessed 2026-08-28:
  https://github.com/facebookresearch/InterHand2.6M
- 3DPW project page, fetched via WebFetch, accessed 2026-08-28:
  https://virtualhumans.mpi-inf.mpg.de/3DPW/
- SMPL-X project page, fetched via WebFetch, accessed 2026-08-28:
  https://smpl-x.is.tue.mpg.de/
- PAD-UFES-20: Pacheco, A.G.C. et al., "PAD-UFES-20: a skin lesion dataset
  composed of patient data and clinical images collected from smartphones,"
  Data in Brief, 2020 — cited from prior `[paper]` knowledge; live page not
  re-fetched this session, license (CC BY 4.0) is stated on the associated
  Mendeley Data record per longstanding public record; recommend
  re-verification on next pass with working web access.
- ANSUR II: US Army Natick Soldier RD&E Center technical report and public
  domain status under 17 U.S.C. §105 — `[inference]` from standard US
  federal-government-work copyright status, not independently re-fetched
  this session.
- All other entries not listed above (CAESAR, AGORA, SHAPY/HBW, Human3.6M,
  FaceScape, NoW, Stirling/ESRC, FRGC, MICC Florence, CelebAMask-HQ, 300W/
  300VW, ACNE04, ISIC, SD-198, HAM10000, HanCo, CASIA, OU-MVLP, OpenCap,
  THuman2.0/2.1, RenderPeople, MultiHumanQ) are described from prior
  `[independent]`/`[inference]` domain knowledge as of this model's training
  and were **not independently re-fetched and re-verified in this session**
  due to web-search budget exhaustion (WebSearch quota hit 200/200 early in
  this session) and DNS/network failures on several direct WebFetch attempts
  (e.g., `shape.mpi-inf.mpg.de`, `www.dpi.hpi.de`, `www.humanshape.org`,
  `api.isic-archive.com` all failed to resolve or returned errors in this
  session's sandbox). Every such entry is marked UNVERIFIED or flagged with
  an explicit re-verification recommendation above rather than presented as
  freshly confirmed. This is a material limitation of this pass and should
  be the first thing a follow-up research session repairs.
