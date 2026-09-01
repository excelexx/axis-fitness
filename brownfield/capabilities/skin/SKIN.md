# Skin and surface appearance — capability dossier


> **Added 2026-08-31, and not folded into the text below.** **17 repositories** and **42 papers** were catalogued against this capability and are *not* discussed anywhere in this dossier. They are in [`../../reports/SOURCE_CATALOG.json`](../../reports/SOURCE_CATALOG.json) (filter on `capability`), tabulated in `reports/CAPABILITY_MATRIX.md` §19, and synthesised in [`../../reports/BROWNFIELD_EXPANSION_2026-08-31.md`](../../reports/BROWNFIELD_EXPANSION_2026-08-31.md).
>
> Every one carries `NOT MEASURED` for repeatability, and the paper rows record that the full text was not read. Treat them as a verified reading list, not as evidence.
>
> Worth looking at first: `mahmoudnafifi/WB_sRGB`, `mahmoudnafifi/CIE_XYZ_NET`, `mahmoudnafifi/WB_color_augmenter`, `AIM-Harvard/pyradiomics`.

Accessed dates below are 2026-08-28 unless a specific fetch is timestamped
otherwise. Author: brownfielding subagent, skin surface. Scope handed down
from the compiler mandate: acne, erythema, pigmentation, pores, wrinkles,
texture, dark circles, scars, swelling — for a question-conditioned,
on-device, privacy-first longitudinal measurement system.

---

## 1. Scope

This dossier covers **2D appearance measurement of skin and facial/body
surface** driven by natural-language goals such as "are my eye bags
improving", "is my acne clearing up", "is this patch of redness fading",
"are my pores shrinking", "is my hairline scar flattening". It covers:
commercial SDKs/APIs that already solve some slice of this (Perfect Corp,
Haut.AI, Revieve, Orbo.ai, ModiFace, Skinive, SkinVision, Miiskin, TroveSkin,
Meitu/MTLab), the clinical-grade imaging systems that are the accuracy
ceiling and price floor for this whole space (Canfield VISIA/VISIA-CR,
Antera 3D), the open research literature on lesion counting/grading,
erythema/pigmentation indices, wrinkle and pore scoring, dark-circle
quantification, and scar scales, and — because it is the single fact that
decides whether any of this is real — the smartphone colorimetry /
color-constancy literature that governs whether a redness or pigmentation
number taken today is comparable to one taken next month.

**Explicitly out of scope** (owned by neighbouring capability dossiers):
face landmarking / 3D face geometry / face shape change (`capabilities/face`),
hair density and hairline position (`capabilities/hair`), body silhouette and
circumference (`capabilities/body`), depth/3D reconstruction techniques in
general (`capabilities/depth`), segmentation models used generically across
surfaces (`capabilities/segmentation`), and the capture-protocol /
pose-guidance layer itself (`capabilities/capture`). Skin cancer
**diagnosis** (as opposed to longitudinal appearance tracking of a benign
lesion) is mentioned only insofar as it explains why the medical-grade
comparators (SkinVision, Skinive) carry regulatory and liability baggage we
do not want; we are not building a diagnostic device.

The repo already has a working, deterministic, on-device prototype for this
exact surface: `src/goals/lexicon.ts` maps phrases like "acne", "redness",
"dark circles", "texture", "pores" to metrics (`lesionCount`,
`rednessIndex`, `pihCoverage`), and `src/analysis/face.ts` computes all of
them from a single frame with a YCbCr skin gate, a high-passed redness
channel for lesion blobs, and high-passed luma for texture roughness — no
model, no network call. Every candidate below is judged against that
baseline: does it beat "free, on-device, already shipped, admits it's an
index not a clinical score" by enough to justify the cost (egress,
licensing, latency, or maintenance) of adopting it.

---

## 2. Candidate table

| Name | Kind | Input | Output | Platform | License (code / weights) | Maintained | Verdict |
|---|---|---|---|---|---|---|---|
| Perfect Corp YouCam / Skin Analysis API | commercial-api | 1 selfie (HD/SD mode) | 15+ scored concerns (spots, wrinkles, texture, dark circles, redness, pores, acne, oiliness, hydration, firmness, eye bags, radiance, tear trough), 0–100 each | cloud (server + web/mobile SDK wrapper) | proprietary, closed weights | active (CES 2026 launch) | ASSESS |
| Haut.AI Skin Analysis | commercial-api | 1 selfie | 150+ biomarkers via 94 algorithms, incl. Fitzpatrick class | cloud, with face-anonymizing pre-step ("Skin Atlas") | proprietary | active | ASSESS |
| Revieve AI Skin Diagnostics | commercial-sdk | 1 selfie | skin scores + product matching | cloud only, no on-device mode | proprietary | active | HOLD |
| Orbo.ai Smart Skin Analysis | commercial-sdk | 1 selfie, 209 facial points | 16+ parameters (wrinkles, pores, dark spots, acne, texture) | claims "works with limited connectivity"; core compute still vendor cloud/edge SDK | proprietary | active | ASSESS |
| ModiFace / L'Oréal SkinConsultAI | commercial-api | 1 selfie | 7 aging signs (wrinkles, firmness, radiance, dark spots, pores, under-eye) | cloud (Vichy/L'Oréal integration) | proprietary, not independently licensable outside L'Oréal ecosystem | active (L'Oréal owned) | HOLD (not independently purchasable) |
| Skinive.Cloud | commercial-api | 1+ photos | 50+ skin condition classes; CE-marked medical software | cloud | proprietary | active | HOLD (medical positioning, diagnostic not longitudinal-tracking framing, €400+/mo floor) |
| SkinVision | commercial-api / medical | 1 photo per mole | melanoma risk score (CE-marked Class IIa) | cloud | proprietary | active | REJECT for our use (independent studies show poor accuracy; wrong problem — diagnosis not tracking) |
| Miiskin | commercial-app | photos + coin-for-scale | mole size over time, side-by-side comparison | on-device capture, cloud storage/compare (freemium; PRO tier) | proprietary | active | ASSESS (closest existing product to our "track this exact patch" goal) |
| TroveSkin | commercial-app | multi-angle selfies | acne trigger correlation, photo diary | cloud (consumer app, no public SDK) | proprietary, no B2B API found | active | HOLD (no integrable SDK) |
| Meitu / MTLab skin SDK | commercial-sdk | 1 selfie | wrinkles, pores, pigmentation, texture, moisture | cloud/edge SDK, China-centric distribution (WeChat/Taobao) | proprietary | active | HOLD (distribution/compliance mismatch for a Western privacy-first product) |
| Canfield VISIA / VISIA-CR | commercial-hardware | studio photobooth, 7 lighting modes incl. UV & cross-polarized | RBX red/brown decomposition, wrinkle/spot/pore/UV-spot counts, normative percentile database | clinic-only hardware | proprietary | active (clinical gold standard) | REJECT for product use (hardware, price, friction) / ADOPT as accuracy-and-protocol reference |
| Antera 3D (Miravex) | commercial-hardware | tripod-mounted multi-LED capture, seconds | 3D topography (wrinkle depth, roughness Ra/Rt), melanin/hemoglobin maps | clinic/lab hardware | proprietary | active | REJECT for product use / reference only |
| ACNE04 dataset + published grading models (AcneGrader, KIEGLFN, DED) | dataset / paper-only | single half-face photo | lesion boxes + 4-class Hayashi severity | n/a (paper code releases are scattered, unmaintained) | dataset license: research use per original authors (Wu et al. 2019); code repos found are unlicensed, low-star, largely unmaintained | mixed — dataset stable, code stale | ASSESS (dataset), REJECT individual code repos found |
| face-parsing.PyTorch (BiSeNet, CelebAMask-HQ) | oss-model | 1 face photo | 19-class face/skin region segmentation | browser (via ONNX export)/server-gpu/server-cpu | code: MIT; weights: MIT (per repo, no separate weights license stated) — verify before shipping | stale (2.6k★, 41 open issues, last substantive commit era ~2021; exact date UNVERIFIED, GitHub API rate-limited during this pass) | TRIAL (as a skin-region ROI mask, not as the redness/lesion measurement itself) |
| Wound-measurement smartphone apps (imito, eKare inSight) as methodology precedent | commercial-app / paper | 1 photo, sometimes + reference sticker | area, ICC 0.86–0.998 across studies | mobile | proprietary apps; methodology published | active | ASSESS (methodology transplant for lesion/patch area tracking, not adoptable as a dependency) |

Kind/Platform/Verdict vocab per template. Several "commercial" rows have no
TRIAL/ADOPT verdict because the architectural cost (mandatory cloud egress
of face imagery) is disqualifying for this product's stated privacy
commitment, not because the technology is bad — that distinction is kept
explicit throughout §3.

---

## 3. Per-candidate detail

### 3.1 Perfect Corp Skin Analysis API (YouCam / AgileHand lineage)

- Canonical URL: https://yce.perfectcorp.com/ai-api/products/skin-analysis-api
  (product page), https://www.perfectcorp.com/business/blog/ai-skincare/skin-analysis-api
  (explainer). Accessed 2026-08-28.
- Version/SDK: no public version string on the product page; company
  announced "next-generation AI Beauty Agent and Developer-First APIs" at
  CES 2026 [vendor, businesswire.com/news/home/20251219606970, 2026-08-28] —
  treat the specific attribute list as a moving target, re-verify before
  integration.
- What it measures: 15+ scored concerns — spots, wrinkles, texture, dark
  circles, redness, pores, acne, oiliness, hydration, firmness, droopy
  upper/lower eyelid, eye bags, radiance, tear trough — each 0–100
  [vendor, yce.perfectcorp.com/ai-api/products/skin-analysis-api, 2026-08-28].
- Input: single selfie, HD or SD mode (server decides which); "photo upload
  or real-time camera capture" per the page's marketing copy — no stated
  requirement for multiple angles.
- **Accuracy/repeatability claim**: vendor states "95% test-retest
  reliability rate," trained/validated against "over 70,000 medical-grade
  images" and "a medical study" [vendor, same URL, 2026-08-28]. This is the
  single most relevant number in the entire commercial landscape for our
  purposes — it is explicitly a *test-retest* claim, not just an accuracy
  claim — but it is vendor-reported with no linked methodology, no
  published protocol (how much time between test/retest? same lighting?
  same device?), and no independent replication found. Treat as
  `[vendor]` only. REPEATABILITY: vendor claims 95% test-retest reliability,
  protocol undisclosed, not independently verified.
- Egress: cloud. Perfect Corp explicitly markets this as a "secure,
  cloud-based platform"; there is no on-device SDK variant documented for
  the skin-analysis attribute set (contrast with their separate, older
  on-device AR try-on SDKs, which are a different product line and do not
  do dermatological scoring).
- Pricing: consumption-based, "as low as a few dollars per month" at entry
  tier, 40 free units to start, 1,000 free units ($179 value) via a 2026
  hackathon promo [vendor/press, businesswire.com, 2026-08-28]. No public
  price list; likely negotiated per volume for real integration.
- Capture friction: excellent — one selfie, seconds, no special hardware.
  This is the best-in-class friction profile of any commercial candidate.
- Known failure modes: none independently documented (no third-party
  validation found); generic risks for any single-frame cloud selfie
  pipeline apply (lighting/white-balance drift between sessions — see §
  "critical problem" discussion in §5 and §7).
- What it eliminates: the entire acne/redness/pore/wrinkle/dark-circle
  detection and scoring stack, in one call, for concerns our prototype
  does not yet cover (pores, wrinkles, oiliness, hydration, firmness,
  eyelid droop, tear trough).
- What remains unsolved: (a) all user imagery must leave the device — a
  hard conflict with the stated no-egress architecture; (b) the 95%
  test-retest number's protocol is opaque, so we cannot certify it detects
  *small* within-person change rather than just being stable near floor/
  ceiling; (c) no stated same-physical-target registration (it re-detects a
  face each call, it does not track "this exact patch").

### 3.2 Haut.AI

- Canonical URL: https://haut.ai/product/ai-skin-analysis. Accessed
  2026-08-28.
- Measures: "150+ multidimensional facial biomarkers" via "94 specialized
  algorithms," including skin type, hydration, pores, fine lines, wrinkles,
  pigmentation, dark spots, texture, redness, Fitzpatrick classification,
  dark circles, oiliness, brightness, tone evenness [vendor, same URL].
  Also referenced elsewhere as trained on "3 million images"
  [vendor, capterra/g2 aggregator pages, secondary].
- Egress: cloud, explicitly. Mitigation: a pre-processing step ("Skin
  Atlas™") strips identifying features (eyes, hair, eyebrows) before the
  skin-parameter image is sent onward, and the vendor states photos are
  "not stored as identifiable images," claiming GDPR Art. 9 biometric-data
  handling without per-analysis consent [vendor, same URL]. This is a
  meaningfully better privacy posture than most competitors but is still
  categorically cloud-egress, and the anonymization claim is vendor-stated
  and not independently audited here.
- **Accuracy claim**: "98% clinical-grade diagnostic accuracy — validated
  against expert-labeled datasets across diverse skin tones and
  conditions" [vendor, same URL]. No repeatability/TEM/ICC number found
  anywhere in vendor material. REPEATABILITY: no published data found.
- Pricing: usage-based, two tiers (no-code SaaS widget vs. enterprise
  custom), no public numbers; "Request Pricing" gate.
- Capture friction: one selfie, seconds.
- What remains unsolved: same core problem as Perfect Corp — cloud egress,
  vendor-only accuracy claim, and (critically) an "accuracy" claim that
  conflates diagnostic classification correctness with the longitudinal
  sensitivity we actually need; a system can be 98% "accurate" at labeling
  a static image and still be worthless at detecting week-over-week change
  if its output drifts with lighting.

### 3.3 Revieve AI Skin Diagnostics

- Canonical URL: https://www.revieve.com/platform/skincare/ai-skin-diagnostics,
  https://ar-sdk.revieve.com/. Accessed 2026-08-28.
- Egress: cloud-only by the vendor's own admission — "compute and
  experience components run in Revieve's cloud... teams that need an
  on-device engine, native SDK control should skip Revieve"
  [vendor-adjacent comparison source, banuba.com/blog, secondary,
  2026-08-28]. This is a comparison-site characterization, not Revieve's
  own copy, so treat the on-device-incapability claim as `[independent]`-
  adjacent but unconfirmed against Revieve's own docs directly.
- Scale claim: "60 million-plus users," validated by "PhD-level AI and
  dermatology experts" [vendor]. Added "LiveAR" real-time visualization
  Feb 2026 [vendor/press].
- Privacy: states biometric identifiers are not stored, analysis in
  "secure environments" with consent [vendor].
- Verdict HOLD: no on-device path at all, no independent accuracy or
  repeatability data found, and functionally overlapping with Perfect
  Corp/Haut.AI without a distinguishing capability for our use case.

### 3.4 Orbo.ai Smart Skin Analysis

- Canonical URL: https://www.orbo.ai/smart-skinanalysis/. Accessed
  2026-08-28.
- Measures: 209 facial landmark points, 16+ skin parameters (wrinkles,
  pores, dark spots, acne, texture) [vendor].
- Egress/architecture: marketing claims it "can operate even when network
  connectivity is limited" and integrates via "a single line of code"
  [vendor, blog.orbo.ai/skincare-api] — this reads as an edge-cached or
  degraded-mode cloud SDK, not a proof of true on-device inference; no
  model file, no size, no explicit "runs fully offline" statement found.
  UNVERIFIED whether any part of the pipeline can run with zero network
  access.
- Accuracy/repeatability: no numeric claims found in the material
  retrieved. REPEATABILITY: no published data found.
- Verdict ASSESS: worth a direct technical inquiry (would need their SDK
  docs, not just marketing pages) if "limited connectivity" turns out to
  mean genuine on-device inference, but as researched here there is not
  enough public evidence to promote past ASSESS.

### 3.5 ModiFace / L'Oréal SkinConsultAI

- Canonical URL: https://www.loreal.com/en/news/research-innovation/loreal-and-modiface-an-artificial-intelligencepowered-skin-diagnostic/.
  Accessed 2026-08-28.
- Training data: algorithm trained on 6,000 clinical images from L'Oréal's
  R&I "Skin Aging Atlases," refined on 4,500+ smartphone selfies across
  three ethnic groups (Asian, Caucasian, Afro-American) in four lighting
  conditions [vendor, loreal.com, 2026-08-28]. This is one of the few
  vendor statements in this whole survey that explicitly names a
  multi-ethnic, multi-lighting training protocol — worth noting as a
  positive signal even though it's still vendor-self-reported.
  Detects 7 aging signs: under-eye wrinkles, lack of firmness, fine lines,
  lack of radiance, dark spots, deep wrinkles, pores.
  First shipped as Vichy SkinConsultAI (Canada, Jan 2019; global rollout
  same year).
- ModiFace/L'Oréal does not sell this as a standalone third-party
  developer API in the way Perfect Corp/Haut.AI do — it is deployed inside
  L'Oréal-family brand experiences. Verdict HOLD: not independently
  licensable for our product, interesting only as a training-protocol
  reference.

### 3.6 Skinive.Cloud

- Canonical URL: https://skinive.com/for-developers/, https://skinive.com/ai-dermatology/.
  Accessed 2026-08-28.
- CE-Marked medical software, ISO-13485 compliant [vendor]. Detects 50+
  skin condition classes from "3+ million dermatologist/oncologist-
  verified images" [vendor]. "6M+ screenings done."
- Pricing: starts at €400/month [vendor, skinive.com]. That price floor
  alone rules it out for a consumer longitudinal-tracking product; it is
  priced and positioned for clinics/telehealth triage, not daily self-scan.
- Egress: cloud (Skinive.Cloud), no on-device mode advertised.
- No independent sensitivity/specificity number was found specifically
  attributed to Skinive in this pass (search budget was exhausted before
  a targeted Skinive-validation search could be run — flagged as an open
  gap, §7).
- Verdict HOLD — wrong shape (medical diagnostic triage, not benign
  longitudinal appearance tracking), wrong price, cloud-only.

### 3.7 SkinVision — the cautionary tale on vendor accuracy claims

- Canonical URL: general product; independent literature accessed via PMC/
  Wiley, 2026-08-28.
- This is CE-marked (Class IIa) melanoma-risk software, not an appearance-
  tracking tool, but it is the single best-documented case in this dossier
  of **vendor accuracy claims diverging from independent replication**,
  which is exactly the pattern our hard rules require us to watch for
  everywhere else in this table where independent data is absent.
- `[independent]` A systematic review across 3 studies (n=267, 66
  malignant/premalignant lesions) found sensitivity 80% (95% CI 63–92%),
  specificity 78% (95% CI 67–87%)
  [Freeman et al., PMC7190019, ncbi.nlm.nih.gov, accessed 2026-08-28].
- `[independent]` A larger prospective study of 1,204 pigmented lesions
  found sensitivity dropping to 41.3–83.3% and specificity 60.0–82.9%,
  "below advertised rates," with the app over-classifying lesions as
  high-risk relative to dermatologists — a pattern the authors say "would
  have led to a clinically harmful number of unnecessary excisions"
  [PMC9367531, ncbi.nlm.nih.gov, accessed 2026-08-28].
- `[independent]` A formal critique states "sensitivity and specificity of
  SkinVision are likely to have been overestimated" and that "the current
  regulatory process for awarding the CE marking... does not provide
  adequate protection to the public" [Deeks 2020, JEADV, Wiley, DOI
  10.1111/jdv.16382, accessed 2026-08-28].
- Verdict REJECT for our product (wrong problem — binary melanoma risk,
  not longitudinal tracking — and its CE mark did not protect it from
  material real-world underperformance). Retained in this dossier as the
  canonical example that **a CE mark or "clinically validated" vendor
  claim is not itself evidence of accuracy**, informing how skeptically
  every other vendor number in this table must be read.

### 3.8 Miiskin

- Canonical URL: https://miiskin.com/, https://miiskin.com/pro/advanced-imaging/.
  Accessed 2026-08-28.
- Product shape: photograph a mole/patch, optionally with a coin next to
  it for scale, and the app tracks size/appearance across sessions with
  side-by-side comparison [vendor, cancercaremap.org (secondary,
  independent listing), miiskin.com]. 500,000+ downloads.
- This is architecturally the **closest existing commercial product to our
  literal "track this exact patch of skin over time" goal** — it is a
  same-physical-target registration tool, not a general dermatological
  scorer. Worth studying its UX (guided re-photography, coin-for-scale)
  even though its own CV pipeline is closed and not independently
  benchmarked here.
- REPEATABILITY: no published data found for Miiskin specifically. The
  app's core promise (repeat photography protocol) is the right shape for
  the reliability problem, but no third party has quantified how well its
  registration/comparison actually holds size or color constant across
  sessions.
- Verdict ASSESS: not a component we would license (closed, consumer-app
  only, no API found), but a strong UX/protocol precedent to imitate —
  "photograph next to a coin" is a zero-hardware, near-zero-friction scale
  reference exactly in the spirit of the mandate's friction-minimization
  principle.

### 3.9 Canfield VISIA / VISIA-CR — the clinical accuracy ceiling

- Canonical URL: https://www.canfieldsci.com/imaging-systems/visia-cr/,
  https://www.canfieldsci.com/imaging-systems/visia-complexion-analysis/.
  Accessed 2026-08-28.
- Modalities: VISIA-CR automatically captures 7 lighting modes — Standard,
  Raked, Cross-Polarized, Parallel-Polarized, Narrow Band Blue Absorption,
  Narrow Band Blue Fluorescence (porphyrins/sebum), UVA Absorption
  [vendor, canfieldsci.com]. RBX® technology decomposes the image into
  separate red (hemoglobin/vascular) and brown (melanin) channels for
  erythema and pigmentation visualization independent of each other
  [vendor]. This RBX decomposition is directly the mathematical idea
  behind melanin/erythema index formulas in the open literature (§3.11) —
  VISIA is the commercialized, hardware-controlled version of the same
  physics.
- Pricing: lease/finance from **$103.34/month** for VISIA-CR
  [kwipped.com rental listing, secondary/marketplace source, accessed
  2026-08-28]; purchase price not published, industry knowledge places
  full systems in the tens of thousands of USD (`[inference]`, not sourced
  here — flag for direct-quote verification if this number matters to a
  decision).
- Capture friction: **studio hardware, fixed chin-rest positioning,
  controlled multi-flash lighting sequence, clinic visit required.** This
  is the maximum-friction end of the spectrum the mandate explicitly
  penalizes — it is unusable for daily or even monthly self-tracking, and
  that is precisely why, despite being the accuracy/precision gold
  standard, it cannot be the product's engine. It can only be a reference
  for what "true" values would look like if we ever needed ground truth
  to validate our own pipeline (e.g., recruiting a small panel and
  comparing our phone-based redness index against VISIA RBX red channel
  scores under both conditions on the same day).
- Verdict: REJECT as a product component; ADOPT conceptually as the
  reference method/RBX-channel math to emulate cheaply, and as the
  benchmark instrument if we ever fund a validation study.

### 3.10 Antera 3D (Miravex)

- Canonical URL: https://miravex.com/ (brochure PDF referenced),
  https://pubmed.ncbi.nlm.nih.gov/29368349/ (Antera 3D wrinkle/roughness
  validation paper). Accessed 2026-08-28.
- Measures skin topography (wrinkle depth, roughness Ra/Rt via 3D
  reconstruction from multi-angle LED photometric stereo) plus a
  multispectral melanin/hemoglobin decomposition for pigmentation and
  vascular lesions [vendor, miravex.com].
- `[vendor]` Instrumental error <2% on artificial skin standards under
  controlled conditions; little inter-operator difference reported
  [vendor brochure, miravex.com, 2026-08-28]. `[paper]` The peer-reviewed
  validation (Bino Fernandez et al./PubMed 29368349) reports repeatability
  as "comparable among different filters for analysis, with the exception
  of wrinkle max depth and roughness Rt" — i.e., most Antera 3D parameters
  reproduce well session-to-session, but two specific wrinkle metrics are
  called out as less repeatable even on this lab-grade instrument. This is
  a useful caution: even purpose-built clinical 3D topography hardware has
  metric-specific repeatability limits, so we should expect our much
  cruder monocular approach to inherit or worsen this for depth-sensitive
  metrics specifically.
- Capture friction: tripod-mounted, multi-flash, seconds per capture but
  requires the dedicated camera head — not a phone, not consumer hardware.
- Verdict: REJECT as a product component (dedicated hardware); reference
  only, same role as VISIA.

### 3.11 Erythema/melanin index literature (open, no code artifact)

- `[paper]` Dawson relative erythema index and the classical
  Diffey/Feather two-wavelength ratio method (green 565 nm / red 635 nm)
  are the foundational formulas; Diffey's original index does not correct
  for melanin, which the later melanin-index literature (Takiwaki
  formulation) addresses separately
  [secondary synthesis of primary literature via ScienceDirect abstract
  pages retrieved 2026-08-28 — the primary Dawson/Diffey papers themselves
  were not directly fetched in this pass; treat formula details as
  `[paper]`-sourced-via-review, not primary-verified].
- `[paper]` Dawson's relative erythema index reported ~97.1% correlation
  with clinical visual assessment scores in the original validation
  [as cited in review material retrieved 2026-08-28] — this is a strong
  *concurrent-validity* number but says nothing about test-retest
  stability of the same site over weeks, which is the number we actually
  need and which this literature does not appear to report.
- Melanin Index formula (CIELAB adaptation of Takiwaki):
  `MI = 100 × log10(100 / L*)`. Erythema-related redness commonly proxied
  directly by CIELAB `a*` [multiple secondary sources, ScienceDirect
  review abstracts, 2026-08-28].
- **The critical caveat, found via a bioRxiv preprint title and abstract
  only** (full text returned HTTP 429 on every fetch attempt in this pass —
  flagged `UNVERIFIED` for quantitative detail): "Optical Limits in Skin
  Reflectance Measurement: Quantifying Melanin-Dependent Constraints on
  Erythema Detection" [bioRxiv, 10.64898/2025.12.22.696093, title/abstract
  only, accessed 2026-08-28, full text NOT independently confirmed by this
  agent]. The title alone states the thesis this dossier would expect on
  first principles: as baseline melanin absorption rises, the same
  physical erythema (added hemoglobin reflectance change) produces a
  smaller and noisier change in any single-channel or CIELAB-a* signal,
  because the melanin channel increasingly dominates and swamps the
  hemoglobin signal. This is directly germane to our redness-index metric
  (`src/analysis/face.ts: rednessIndex`) and to any competitor's redness
  score: **redness sensitivity is not skin-tone-neutral**, and nobody in
  the commercial landscape surveyed here (§3.1–3.6) publishes a
  skin-tone-stratified repeatability number for their redness metric.
  REPEATABILITY: no skin-tone-stratified test-retest data found anywhere
  in this survey for any redness/erythema metric, commercial or open.
- `[paper]` Separately and independently, a broader systematic review of
  deep-learning skin-disease image analysis found that only 19% of studies
  reported participant ethnicity/skin type, and only 37.5% evaluated their
  algorithm on an independent dataset or in a real clinical setting, with
  92% of studies rated high risk-of-bias overall
  [PMC10533565, ncbi.nlm.nih.gov, snippet-verified 2026-08-28; full-text
  fetch blocked by PMC cookie wall in this pass, numbers taken from search
  index snippet — re-verify against full text before citing in a decision
  memo]. This independently corroborates the "we don't know how these
  perform across skin tones" gap for the whole category, not just
  erythema.

### 3.12 Individual Typology Angle (ITA) for skin tone

- `[paper]` Formula: `ITA = arctan((L* − 50) / b*) × 180/π` in CIELAB
  space, giving six conventional bands from Very Light (>55°) to Dark
  (<−30°) [emergentmind.com topic synthesis of primary ITA literature,
  arxiv.org/pdf/2603.29694, accessed 2026-08-28].
- `[independent]` Triplicate colorimeter ITA measurement on non-lesional
  skin sites achieves ICC 0.98 — i.e., **the colorimeter itself is
  extremely repeatable**; the open question the literature flags is device
  and lighting transfer, not the underlying colorimeter physics
  [cited via nature.com/npj-digital-medicine skin-tone-scale comparative
  study, accessed 2026-08-28].
- Known limitation: ITA collapses skin color to one angle derived from L*
  and b* only, discarding hue/a* information — meaning it is not by
  itself sufficient to also carry a redness signal; a full pipeline needs
  both ITA (tone, for stratifying/normalizing other metrics) and a*/
  erythema index (redness) as separate numbers, which is consistent with
  how Antera 3D and VISIA RBX keep melanin and hemoglobin channels
  separate rather than collapsing to one score.
- What this contributes to our product: ITA is a well-validated, cheap,
  closed-form calculation directly computable from any CIELAB-converted
  frame — a good candidate to *add* to our on-device pipeline (as a
  skin-tone covariate to log alongside redness/PIH scores) even without
  adopting any external SDK, since it requires no model, just a color
  space conversion already implicit in `src/analysis/pixels.ts`'s color
  handling. REPEATABILITY: colorimeter-based ICC 0.98 for the device
  itself; **no equivalent number found for phone-camera-derived ITA
  specifically**, which is the actual deployment context — treat the 0.98
  figure as an upper bound, not our expected number.

### 3.13 Smartphone colorimetry / color-constancy literature — the load-bearing section

This is the single most important research thread for the whole skin
surface, because it is the fact that decides whether "is my redness
improving" is measurable at all from an uncalibrated phone.

- `[paper]` **Region-Specific Calibration Achieves Excellent Inter-Device
  Reliability for Smartphone Dermatology: A Multi-Device Benchmark on
  Korean Facial Skin** [arXiv 2512.21988, accessed 2026-08-28]. This is
  the most directly relevant paper found: it benchmarks multiple
  smartphone models against each other on Korean facial skin and reports
  that a **region-specific color-correction matrix (regional CCM)**,
  applied per facial region rather than one global correction, achieves
  markedly better inter-device agreement than a single global ColorChecker
  correction. **Caveat: the PDF could not be fully parsed for exact
  Delta-E numbers in this pass** (binary/compressed content defeated the
  text-extraction fetch twice); the qualitative finding ("region-specific
  calibration beats uniform calibration, and achieves 'excellent'
  inter-device reliability") is `[paper]`-sourced but the precise
  Delta-E/ICC values are `UNVERIFIED` — a future pass should download the
  PDF directly and read the results table.
- `[paper]` **Accurate device-independent colorimetric measurements using
  smartphones** [Igoe et al., PLOS ONE, DOI 10.1371/journal.pone.0230561,
  accessed 2026-08-28]. Method: flash/no-flash image differencing to
  cancel ambient light, plus a one-time per-device calibration against a
  Macbeth ColorChecker Classic (24-patch) to build a linear RGB→XYZ
  mapping, then compare in device-independent xy chromaticity space
  rather than raw RGB. Reports **90% classification accuracy requires xy
  separation under 0.05** with their calibrated method vs. **over 0.12**
  using only image-metadata-based (dcraw) correction — roughly a 2.4×
  improvement in discriminable color resolution from calibration. Does
  **not** report a Delta-E number directly (uses xy chromaticity distance
  instead) and does **not** report a formal longitudinal test-retest
  coefficient across sessions/days — it validates same-session,
  same-lighting repeatability via a noise floor (SSNR threshold of 3.4),
  not week-over-week drift. REPEATABILITY: no cross-session/day
  test-retest coefficient reported; only same-session noise floor.
- `[independent-synthesized-in-search]` General smartphone-colorimetry
  benchmarks against a physical ColorChecker report **CIELAB Delta-E of
  1.8–6.6 (CIE76) / 1.1–4.5 (CIE94)** in lab testing, and **intra-device
  variability of 0.1 vs inter-device variability of 2.0–3.9** depending on
  color range [aggregated from search-indexed secondary sources during
  this pass, primary papers not individually fetched — treat as
  `[independent]` but **directionally indicative, not a single citable
  number**; a future pass should pin this to one specific paper rather
  than a search-engine synthesis].
- `[independent-synthesized-in-search]` A separate finding on lighting/
  angle sensitivity: **Delta-E vs. reference can increase by up to 64% at
  oblique viewing angles**, even though raw sensor repeatability itself is
  high (**ΔE < 0.5** for the same device/angle/lighting repeated) — the
  dominant error term is geometry and lighting, not sensor noise
  [aggregated secondary source, same caveat as above].
- `[independent-synthesized-in-search]` **Matrix-based color correction
  using a reference chart in frame reduces inter-device and
  lighting-dependent variation by 65–70%** relative to no correction
  [aggregated secondary source, same caveat].
- **Bottom line for the mandate's explicit question ("achievable Delta-E
  under realistic uncontrolled conditions vs. with a reference card in
  frame")**: the most defensible synthesis of the numbers actually found
  in this pass is: *with* a physical color-reference card in frame and a
  one-time per-device calibration, Delta-E in the low single digits (≈2–5)
  against a physical standard is achievable, and cross-device/lighting
  variance can be cut by roughly two-thirds; *without* any reference card,
  under ambient lighting that varies day to day (different room, different
  time of day, phone auto-white-balance uncontrolled), no paper found in
  this survey reports a Delta-E number at all — the literature converges
  on flash/no-flash differencing and/or a reference chart as necessary,
  not on "just take a selfie and trust the camera's white balance."
  **This means: a redness or pigmentation index computed from an
  uncalibrated selfie, with no reference card and no locked white balance,
  should be assumed to carry lighting-driven noise on the order of several
  Delta-E units session-to-session — large enough to plausibly swamp a
  genuinely small week-over-week improvement in mild erythema.** This is
  the single most important finding in this dossier and it is a gap, not
  a solved problem, in the current prototype (`src/analysis/face.ts`
  performs no color calibration step at all before computing
  `rednessIndex`).
- Cross-polarization: `[vendor/product]` consumer clip-on attachments exist
  (Lumeria Lumoscope: visible + UV + polarized light, clip-on; MoleScope:
  cross-polarized dermatoscope attachment) that could bring some of
  VISIA's separation-of-glare-and-subsurface-signal benefit to a phone at
  low friction (a clip-on, not a rig) [vendor pages, trendhunter.com
  (secondary) and molescope.com, accessed 2026-08-28]. No independent
  Delta-E or repeatability numbers found for either device's color output
  specifically — both are marketed on qualitative image clarity, not
  quantified colorimetric stability. These represent the friction/accuracy
  middle ground between "bare phone" and "VISIA": a purchasable accessory,
  not a studio visit, but still a piece of hardware the user must own,
  attach, and remember to bring — a real friction cost the mandate says to
  weigh honestly.
- What remains unsolved: nobody in this survey — commercial or academic —
  has published a same-lighting, real-world (not lab-simulated),
  multi-week re-photography protocol with a reported longitudinal Delta-E
  or ICC specifically for facial redness/pigmentation tracked over time on
  a bare phone. This is the single largest open gap for the "is my acne/
  redness improving" goal-class specifically (§7).

### 3.14 Acne lesion counting/grading — ACNE04 and inter-rater ceiling

- `[paper]` ACNE04: 1,457 (original) / 1,204 (v2, ICCV 2019 "AcneAI")
  half-face images, bounding boxes + Hayashi 4-class severity, annotated
  by expert dermatologists [Wu et al. 2019, dataset pages via
  researchgate.net and GitHub mirrors, accessed 2026-08-28].
  `[inference]` The dataset's own scale (thousands of images from a
  narrow set of dermatologists) means models trained on it inherit
  whatever those specific graders' consistency was — which is exactly why
  the inter-rater numbers below matter more than any model's reported
  accuracy against ACNE04's labels.
- `[paper]` **Inter-rater reliability, the ceiling that matters**: IGA
  Cohen's kappa reported at 0.870 (95% CI 0.745–0.996) — "almost perfect"
  by conventional kappa bands; GAGS (with high-frequency ultrasound
  augmentation) reported ICC 0.960 (95% CI 0.946–0.974)
  [Yu et al. 2022, J Cosmetic Dermatology, DOI 10.1111/jocd.15178, and
  companion ultrasound-GAGS study, e-ultrasonography.org, both accessed
  2026-08-28]. **This is a genuinely good ceiling** — better than this
  dossier's author expected going in, and worth flagging as a surprise
  (§ surprises in the structured output): the commonly-repeated folk
  claim that "dermatologists only agree kappa~0.6 on acne grade" is
  **not** what the specific IGA/GAGS studies found here report; those
  report kappa/ICC in the 0.87–0.96 range. This does not mean all acne
  grading agreement is this high in all settings — the Chinese/US/EU
  four-grading-system comparison paper (Yu 2022) exists specifically
  because *cross-system* agreement (grading the same face on GAGS vs. IGA
  vs. other scales) is a separate, harder question than *within-system*
  inter-rater agreement, and that paper's own headline finding is about
  consistency *across* the four systems, which the search snippet did not
  give a single pooled number for — flagged `UNVERIFIED` for the
  cross-system figure specifically, only the within-system numbers above
  are directly sourced.
- REPEATABILITY interpretation for our purposes: an 0.87–0.96 inter-rater
  ceiling on categorical severity grading is a *generous* ceiling for a
  model or algorithm to aim at, but our own goal (`lesionCount` as a
  continuous count, not a 4-class severity label) is not directly
  comparable — nobody in this literature reports test-retest reliability
  of raw lesion *counts* from repeat photography of the same face days
  apart, only inter-rater agreement on a single photo's severity class.
  That is a distinct, unaddressed gap (§7).
- Code landscape: `[independent, verified by this agent via GitHub API]`
  every ACNE04-related code repository found (acne04v2, ACNE04-Model,
  acne04-dataset, DINO-Acne-Detection, ACNE04) has 0–16 stars and **no
  license file** in any case checked. This is a paper-only research area
  in practice — there is no maintained, licensed, production-ready acne
  detection library to adopt. Verdict on all such repos: REJECT
  (unlicensed + unmaintained + low-adoption), consistent with the
  template's kill-list taxonomy entry "worse than OS primitive" — our own
  `src/analysis/face.ts` blob-counting approach, while cruder, is at least
  license-clean, understood, and already shipped.

### 3.15 Wrinkle and pore detection — open literature

- `[paper]` A 2026 wrinkle-evaluation-system validation study reports ICC
  >0.900 for key facial areas across 35 Chinese women, with overall
  inter-rater reliability ICC >0.70 [Liu et al., Int J Cosmetic Science,
  DOI 10.1111/ics.70077, accessed 2026-08-28] — a genuinely strong
  repeatability number, but for a **dedicated imaging-system** ("all-in-
  one dynamic wrinkle evaluation system"), not a bare phone; the device
  class is UNVERIFIED from the snippet (likely a clinical/cosmetic-
  industry instrument, not a consumer phone app).
  REPEATABILITY: ICC >0.90 for a dedicated wrinkle-imaging instrument;
  no equivalent number found for phone-only wrinkle detection.
- `[paper]` Pore detection: one skin-analysis app on iPad Pro claims
  validation against a physician assessment and "a gold-standard skin
  analysis device" across Fitzpatrick phototypes, trained on 70,000 faces
  [secondary-summarized in search, primary source not independently
  fetched — likely referring to a Perfect Corp or similar vendor study;
  flagged `UNVERIFIED` for exact attribution]. A separate independent
  peer-reviewed comparative study (Gantz et al. 2024, J Cosmetic
  Dermatology, DOI 10.1111/jocd.16412, "Validity of facial skin analysis
  pore detection: A comparative analysis") exists and is directly on
  point but its findings were not extracted in this pass beyond the
  title — **flagged as a priority follow-up fetch**, since a title
  containing "comparative analysis" of pore-detection validity is exactly
  the kind of independent check this dossier needs and was not able to
  read before the search/fetch budget ran out.
- Code: PS-Net (facial pore segmentation, "no human annotation," Springer
  Visual Intelligence 2025) was identified by title only; its GitHub
  repository, license, and weights availability were **not verified** in
  this pass (search budget exhausted before a targeted fetch could be
  made) — flagged `UNVERIFIED`, follow-up needed.
- What this tells us: wrinkle/pore measurement repeatability numbers that
  exist in the literature are almost universally measured on dedicated
  clinical/cosmetic-industry hardware (Antera 3D, purpose-built imaging
  rigs), not on bare phones — the entire "does a phone-only wrinkle or
  pore score hold still over weeks" question is, as far as this survey
  found, **empirically unaddressed** in the public literature. Open gap.

### 3.16 Dark circles / periorbital pigmentation

- `[paper]` A validated photonumeric scale exists for infraorbital dark
  circles (used in a split-face randomized cosmetic trial)
  [PMC7898348, ncbi.nlm.nih.gov, accessed 2026-08-28] — this is a visual
  grading scale (clinician-scored against reference photos), not an
  automated image-analysis pipeline.
- `[vendor]` The Aram Huvis instrumental scoring system measures melanin
  concentration from darkness + width of the infraorbital pigmented band
  [cited via secondary source, PMC search snippet, accessed 2026-08-28] —
  a proprietary instrument, not independently benchmarked here.
- No smartphone-specific dark-circle quantification algorithm with
  published repeatability was found in this pass. REPEATABILITY: no
  published data found for phone-based periorbital dark-circle
  quantification specifically.
- Relevance to product: dark circles are explicitly named in the
  mandate's example question ("are my eye bags improving?") and are
  already in our lexicon indirectly via the general "skin" mapping, but
  our current `face.ts` has no dedicated dark-circle metric (PIH coverage
  is whole-face, not periorbital-specific) — this is a concrete,
  scoped feature gap, not just a research gap.

### 3.17 Scar scales (POSAS, Vancouver) and automated scoring

- `[paper]` POSAS (Patient and Observer Scar Assessment Scale) is
  considered the most robust scar-assessment instrument because it
  incorporates patient-reported outcome alongside observer scoring
  [Draaijers et al., cited via PMC7949325 Portuguese-validation paper,
  accessed 2026-08-28].
- `[paper]` An automated Vancouver Scar Scale (VSS) image-analysis system
  using combined texture and color features achieved **85% exact-match
  accuracy, 92% within one VSS point, 98% within two VSS points**
  [Nature Scientific Reports 2017, DOI 10.1038/s41598-017-16914-0,
  accessed 2026-08-28]. This is a genuinely strong, independently
  published result for automated scar grading from images, and it is one
  of the few artifacts in this whole survey with a hard, checkable
  accuracy-vs-tolerance table rather than a vague vendor percentage.
  REPEATABILITY: not separately reported (the 85/92/98% figures are
  accuracy-vs-clinician-label, not test-retest); no code/model release
  found associated with this 2017 paper — treat as methodology reference
  only, not an adoptable artifact.
- No smartphone-app implementation of automated POSAS/VSS scoring with
  published field validation was found in this pass.

---

## 4. Compositions

- **BEST MONOLITHIC**: Perfect Corp Skin Analysis API. Broadest attribute
  coverage (15+ concerns) from one selfie, lowest integration effort,
  active/current (CES 2026). Disqualifying cost stated plainly: 100% cloud
  egress of face imagery, which directly contradicts the product's no-egress
  commitment — this slot exists to name the best *available* monolithic
  answer, not to recommend adopting it as-is.
- **BEST COMPOSED**: our own on-device pipeline (`src/analysis/face.ts`
  YCbCr skin gate + high-pass redness/luma) **plus** two additions
  motivated directly by this research: (1) an ITA calculation (§3.12,
  closed-form, no new dependency, gives a skin-tone covariate to log
  alongside redness so we can eventually skin-tone-stratify our own
  reliability claims) and (2) a lightweight in-app color-calibration step
  modeled on the Igoe et al. flash/no-flash-differencing or a printed
  reference-card protocol (§3.13), because that is the one piece this
  research shows is genuinely necessary and is currently completely
  absent from our prototype.
- **BEST COMMERCIAL MVP**: Haut.AI, specifically because of its
  face-anonymizing "Skin Atlas" pre-processing step (§3.2) — of the
  cloud vendors surveyed, it is the only one that makes a concrete,
  named architectural claim about not shipping identifiable imagery
  onward, which is the least-bad fit against our privacy posture if a
  business decision is made to buy rather than build for pore/wrinkle/
  hydration attributes we do not yet compute ourselves.
- **BEST OPEN SELF-HOSTED**: none found at ADOPT quality. face-parsing.PyTorch
  (§ candidate table) is TRIAL-worthy purely as a face/skin ROI mask
  generator (skin vs. hair/eyes/lips regions) to feed into our own
  redness/lesion math, not as a replacement for any of our scoring logic.
  Everything else in the acne/wrinkle/pore open-source code landscape
  found in this pass is unlicensed, low-star, and effectively abandoned
  research code (§3.14, §3.15) — genuinely worse than what we have
  shipped.
- **BEST MOBILE**: our own prototype, unchanged in verdict — it is already
  mobile-first (browser/on-device), already shipped, and the friction
  profile (one frame, no hardware, no cloud round-trip) beats every
  commercial competitor surveyed except in raw attribute count.

---

## 5. Longitudinal verdict

**Would any of this detect a small within-person change over weeks?**
Split by mechanism:

- **Lesion count / acne severity**: plausibly yes, for *large* changes
  (clearing from severe to mild) — the ACNE04-adjacent literature's
  inter-rater ceiling (kappa 0.87, ICC 0.96, §3.14) shows dermatologists
  themselves agree well on categorical severity from a single photo, which
  bounds how good any automated classifier could be *and* implies
  categorical severity is a genuinely stable target. But for *small*
  week-over-week changes in raw lesion count (our own metric), no source
  found in this survey — commercial or academic — publishes a test-retest
  number for lesion *counting* specifically (as opposed to categorical
  grading). This is unaddressed everywhere, not just in our prototype.
- **Redness/erythema index**: the dominant error term is unambiguously
  **lighting and color calibration**, not pose or segmentation (§3.13).
  Every relevant paper found either requires a physical reference card/
  flash-differencing protocol to get to low-single-digit Delta-E, or
  reports no number at all for the uncalibrated case. Our own
  `rednessIndex` (mean redness-channel value over the skin mask, no
  calibration step) should be assumed to have **drifting, not stable**,
  bias across sessions taken under different ambient light — this is the
  single clearest FATAL-pattern (per the mandate's principle 1) finding in
  this entire dossier. It is fixable (calibration protocol), but it is not
  fixed today.
- **Pigmentation / PIH / ITA**: colorimeter-based ITA is extremely stable
  (ICC 0.98, §3.12) — but that number is for a dedicated colorimeter
  device pressed against skin, not a phone camera photographing a face at
  a distance under ambient light. No phone-camera-specific ITA or PIH
  test-retest number was found. Best-guess `[inference]`: PIH/ITA
  computed from phone imagery will inherit the same lighting-driven
  instability documented for redness in §3.13, likely somewhat less
  severely because L*/b*-based tone is a lower-frequency, larger-area
  signal than localized erythema, but this is genuinely a guess, not a
  sourced number.
- **Wrinkles/pores/texture**: dedicated clinical/cosmetic hardware (Antera
  3D, dedicated wrinkle-imaging systems) achieves ICC >0.90 (§3.10, §3.15)
  under controlled multi-LED photometric-stereo capture — a fundamentally
  different friction/accuracy trade than a single phone frame. The
  dominant error term for a phone-only equivalent would almost certainly
  be **focal distance and angle-dependent shading**, not lighting color
  per se, since wrinkle/pore visibility is a function of raking light and
  micro-shadow, which a front-facing selfie flash does not reproduce
  consistently. Unaddressed in the literature for phones specifically.
- **Dark circles / scars**: essentially unaddressed for phone-based
  longitudinal tracking in the literature surveyed (§3.16, §3.17);
  existing validated instruments are photonumeric visual scales scored by
  a human, not an algorithm, or dedicated-instrument automation, not
  phone apps.

**Bias stability verdict, one line per mechanism**: lesion counting —
likely stable enough for large changes, unproven for small ones; redness —
**drifting** with lighting unless calibrated (fatal as currently
implemented, fixable with a reference-card or flash-differencing
protocol); pigmentation/ITA — probably drifting but less studied; wrinkles/
pores/texture — friction-dependent, essentially unstudied on phones;
scars/dark circles — unstudied on phones. **The single highest-leverage
engineering fix identified by this entire research pass is adding some
form of color calibration (reference card, locked white-balance protocol,
or flash/no-flash differencing) before computing any redness or
pigmentation number.**

---

## 6. Kill list

- Revieve — REJECTed as a licensable component: cloud-only by its own
  characterization, no on-device path, no independent accuracy data found,
  no capability advantage over Perfect Corp/Haut.AI for our use case.
- ModiFace/L'Oréal SkinConsultAI — not independently licensable outside
  the L'Oréal brand ecosystem; reference-only value.
- SkinVision — wrong problem (binary melanoma diagnosis vs. longitudinal
  tracking) and independently shown to underperform its own advertised
  rates (§3.7); CE marking does not substitute for independent validation.
- Skinive.Cloud — medical-diagnostic positioning and pricing (€400+/mo
  floor) mismatched to a consumer longitudinal-tracking product; cloud-
  only.
- Meitu/MTLab — distribution and compliance profile (WeChat/Taobao/China-
  centric) mismatched to a Western privacy-first product; no independent
  accuracy data found.
- TroveSkin — consumer app only, no public developer API found to
  integrate against.
- Canfield VISIA/VISIA-CR, Antera 3D — studio hardware, clinic-only,
  maximum friction; explicitly the class of thing the mandate says to
  penalize. Kept as reference/ground-truth instruments only.
- All individually-checked ACNE04-derived GitHub repos (acne04v2,
  ACNE04-Model, acne04-dataset, DINO-Acne-Detection-on-ACNE04, ACNE04,
  detection_of_facial_acne, Acne-Detection-CNN, CoreML-Acne-Detection-Model,
  SkinZen, spotSpot) — REJECT, unlicensed and/or ≤16 stars and/or no
  evidence of production use; worse than our own shipped on-device
  primitive per the template's kill-list taxonomy ("worse than OS
  primitive").
- Automated Vancouver Scar Scale system (Scientific Reports 2017) — no
  code/model release found; methodology-only, not adoptable as an
  artifact (kill reason: unreproducible — no released implementation).

---

## 7. Open gaps

1. **No source anywhere quantifies phone-camera redness/erythema Delta-E
   or ICC under real-world, uncalibrated, day-to-day lighting variation.**
   Every relevant paper either uses a lab setup, a reference card, or
   flash/no-flash differencing. This is the single most important
   unanswered question for the "is my acne/redness improving" goal-class,
   and it sits squarely inside our own product's core promise.
2. **No skin-tone-stratified repeatability data exists for any redness/
   erythema metric found in this survey**, commercial or academic — the
   melanin-dependent-constraint paper (§3.13) states the mechanism but its
   quantitative detail could not be extracted in this pass (429 errors);
   re-fetch it directly as a priority follow-up.
3. **No published test-retest number for raw lesion *counting*** (as
   opposed to categorical severity grading) from repeat photography of the
   same face — our own `lesionCount` metric's stability is, as far as this
   survey found, simply unstudied in the literature, not merely unstudied
   by us.
4. **No phone-based wrinkle, pore, dark-circle, or scar tracking study with
   a published longitudinal repeatability number exists** in the material
   surveyed — every repeatability number found for these mechanisms comes
   from dedicated clinical/cosmetic hardware (Antera 3D, purpose-built
   wrinkle-imaging systems), which is a different friction/accuracy regime
   entirely from a phone.
5. Perfect Corp's headline "95% test-retest reliability" claim (§3.1) is
   the most directly relevant number in the entire commercial landscape to
   our stated principle 1, and it was not independently verifiable in this
   pass — its protocol (interval, lighting control, device) is undisclosed.
   Worth a direct follow-up inquiry to Perfect Corp or a hands-on trial
   if a licensing decision is ever seriously considered.
6. Gantz et al. 2024 ("Validity of facial skin analysis pore detection: A
   comparative analysis," DOI 10.1111/jocd.16412) and the PS-Net pore-
   segmentation paper/repo were identified but not read past their titles
   before the fetch/search budget for this pass ran out — both are
   priority re-fetches for a follow-up pass.
7. The region-specific-calibration arXiv paper (2512.21988, §3.13) is
   almost certainly the single most relevant piece of literature found in
   this entire survey and its PDF could not be parsed for exact numbers in
   this pass — re-fetch and read the results table directly before making
   any calibration-protocol design decision.
8. Exact last-commit date for face-parsing.PyTorch could not be confirmed
   (GitHub API rate-limited mid-pass); confirm before any TRIAL work
   begins, since the repo is widely known in the field to be largely
   inactive since roughly 2021 and community forks/re-exports may be a
   better base than the original.

---

## 8. Sources

All accessed 2026-08-28 unless noted. `[vendor]` marketing/product pages
are marked; peer-reviewed or preprint items marked `[paper]`; independent
measurement/critique marked `[independent]`.

- Perfect Corp Skin Analysis API — https://yce.perfectcorp.com/ai-api/products/skin-analysis-api [vendor]
- Perfect Corp explainer — https://www.perfectcorp.com/business/blog/ai-skincare/skin-analysis-api [vendor]
- Perfect Corp CES 2026 press release — https://www.businesswire.com/news/home/20251219606970/en [vendor/press]
- Haut.AI product page — https://haut.ai/product/ai-skin-analysis [vendor]
- Revieve platform page — https://www.revieve.com/platform/skincare/ai-skin-diagnostics [vendor]
- Revieve AR SDK — https://ar-sdk.revieve.com/ [vendor]
- Banuba vs Revieve comparison (on-device capability characterization) — https://www.banuba.com/blog/banuba-vs-revieve-makeup-api-compared-for-developers-tested [independent/competitor-comparison, secondary]
- Orbo.ai Smart Skin Analysis — https://www.orbo.ai/smart-skinanalysis/ ; https://blog.orbo.ai/skincare-api/ [vendor]
- L'Oréal + ModiFace announcement — https://www.loreal.com/en/news/research-innovation/loreal-and-modiface-an-artificial-intelligencepowered-skin-diagnostic/ [vendor]
- Skinive for developers — https://skinive.com/for-developers/ ; https://skinive.com/ai-dermatology/ [vendor]
- SkinVision independent review (systematic review of diagnostic accuracy) — https://www.ncbi.nlm.nih.gov/pmc/articles/PMC7190019/ [independent, paper]
- SkinVision over-detection prospective study (1204 lesions) — https://www.ncbi.nlm.nih.gov/pmc/articles/PMC9367531/ [independent, paper]
- SkinVision critique (Deeks 2020, JEADV) — https://onlinelibrary.wiley.com/doi/full/10.1111/jdv.16382 [independent, paper]
- Miiskin — https://miiskin.com/ ; https://miiskin.com/pro/advanced-imaging/ ; https://www.cancercaremap.org/miiskin-app/ [vendor / independent listing]
- TroveSkin — https://www.troveskin.com/ [vendor]
- Meitu MTLab — https://mtlab.meitu.com/en/apply ; https://www.meitu.com/en/media/272 [vendor]
- Canfield VISIA-CR — https://www.canfieldsci.com/imaging-systems/visia-cr/ [vendor]
- Canfield VISIA complexion analysis — https://www.canfieldsci.com/imaging-systems/visia-complexion-analysis/ [vendor]
- VISIA-CR rental pricing — https://www.kwipped.com/rentals/product/canfield-scientific-visiacr/16219 [marketplace, secondary]
- Antera 3D brochure — https://miravex.com/wp-content/uploads/2015/04/CS_Brochure.pdf [vendor]
- Antera 3D wrinkle/roughness validation — https://pubmed.ncbi.nlm.nih.gov/29368349/ [paper]
- ACNE04 dataset distribution — https://www.researchgate.net/figure/Data-distribution-in-the-ACNE04-dataset-There-are-1457-images-in-total-and-the-acne_fig2_363508933 [paper-derived secondary]
- AcneGrader — https://onlinelibrary.wiley.com/doi/10.1111/srt.13166 [paper]
- KIEGLFN acne grading — https://www.sciencedirect.com/science/article/abs/pii/S0169260722002930 [paper]
- IGA/GAGS reliability (dermatologyadvisor summary) — https://www.dermatologyadvisor.com/news/acne-scoring-tools-are-in-agreement/ [secondary, summarizing paper]
- GAGS-HFUS ICC study — https://www.e-ultrasonography.org/journal/view.php?viewtype=pubreader&number=1777 [paper]
- Inter-rater variability across 4 acne grading systems — https://onlinelibrary.wiley.com/doi/10.1111/jocd.15178 [paper]
- Skin erythema assessment techniques review — https://www.researchgate.net/publication/327681456_SKIN_ERYTHEMA_ASSESSMENT_TECHNIQUES_REVIEW_ARTICLE [paper, secondary access]
- Optical limits in skin reflectance measurement (melanin/erythema) — https://www.biorxiv.org/content/10.64898/2025.12.22.696093v1.full [paper, title/abstract only — full text blocked by 429 in this pass]
- Skin erythema and pigmentation optical review — https://www.sciencedirect.com/science/article/abs/pii/S1572100020304816 [paper, abstract-level access only, 403 on full fetch]
- Region-specific calibration smartphone dermatology — https://arxiv.org/pdf/2512.21988 [paper, PDF parse incomplete]
- ITA overview — https://www.emergentmind.com/topics/individual-typology-angle-ita [secondary synthesis]
- Skin tone scale comparative study (ITA ICC 0.98) — https://www.nature.com/articles/s41746-025-02245-2 [paper]
- Periorbital dark circle photonumeric scale — https://www.ncbi.nlm.nih.gov/pmc/articles/PMC7898348/ [paper]
- Dark circle aetiology instrumental assessment — https://www.researchgate.net/publication/338000100 [paper]
- POSAS Portuguese validation (background on POSAS/VSS) — https://pmc.ncbi.nlm.nih.gov/articles/PMC7949325/ [paper]
- Automated Vancouver Scar Scale image analysis — https://www.nature.com/articles/s41598-017-16914-0 [paper]
- Wrinkle evaluation system validation (ICC >0.9) — https://onlinelibrary.wiley.com/doi/10.1111/ics.70077 [paper]
- Pore detection comparative validity — https://doi.org/10.1111/jocd.16412 [paper, title-level only in this pass]
- PS-Net pore segmentation — https://link.springer.com/article/10.1007/s44267-025-00088-9 [paper, title-level only]
- Systematic review of DL image analyses for skin disease (bias/reporting gaps) — https://www.ncbi.nlm.nih.gov/pmc/articles/PMC10533565/ [paper, snippet-level access, full text blocked by cookie wall]
- Device-independent smartphone colorimetry (Igoe et al.) — https://journals.plos.org/plosone/article?id=10.1371%2Fjournal.pone.0230561 [paper]
- Wound area measurement smartphone app validation — https://www.ncbi.nlm.nih.gov/pmc/articles/PMC8095078/ ; https://onlinelibrary.wiley.com/doi/full/10.1111/iwj.13918 ; https://pmc.ncbi.nlm.nih.gov/articles/PMC11071090/ [paper]
- face-parsing.PyTorch — https://github.com/zllrunning/face-parsing.PyTorch [oss repo, MIT license confirmed via raw LICENSE fetch]
- GitHub code-landscape search (acne, wrinkle, pore, redness repos — stars/license/pushed dates) — https://api.github.com/search/repositories (multiple queries, this agent, 2026-08-28)
- Repo source, this repository — `src/analysis/face.ts`, `src/goals/lexicon.ts` (read directly, 2026-08-28)
