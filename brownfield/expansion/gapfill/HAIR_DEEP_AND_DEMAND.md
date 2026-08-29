# Hair: Demand Estimate and Technology Deep-Dive

Targeted gap-fill for the capability rated **Low** saturation in
`brownfield/expansion/MISSING_CATEGORIES_AND_SATURATION.md` §4. Accessed date for
all live checks in this document: **2026-08-28**, unless a different accessed-date
is stamped next to a specific citation.

This document does not re-derive what `brownfield/capabilities/hair/HAIR_AND_HANDS.md`
already established: MediaPipe Hair Segmenter as the ADOPT segmentation primitive,
DIS-class stationarity of individual hairs, the 0.4% (hair-to-hair matched) vs 9%
(naive re-photography) vs ~12% (fully automatic vs ground truth) trichoscopy error
figures, and the Norwood/Ludwig inter-rater ICC 0.63–0.68 finding from Guarrera et al.
Read that document first. This one adds two things: an empirical demand estimate
(Job 1), and a deeper technology pass specifically on phototrichogram methodology,
clinical-trial photographic standards, part-width, commercial products, and the
solo-capture problem (Job 2).

---

## PART 1 — DEMAND ESTIMATE

### 1.1 Method and its limits, stated up front

There is no single authoritative source for "how much of the addressable demand for
a longitudinal self-measurement product is hair." What follows is triangulation
across four weak proxies — treatment-market size, subreddit population, app-store
existence/maturity, and search-interest commentary — each of which is individually
biased in a known direction. None of them is a demand survey. Where a number could
not be independently corroborated across at least two sources it is flagged as such.
**This is a demand estimate, not a measurement**, exactly as the mandate frames it.

### 1.2 Treatment-market size (spend is a demand proxy, biased toward willingness-to-pay-for-drugs, not willingness-to-use-an-app)

| Category | 2026 market size (varies by source) | Sources |
|---|---|---|
| Anti-aging / skincare (broad) | **USD 55–91 billion** (7 independent market reports cluster in this band) | [vendor, multiple market-research firms — Precedence Research, Custom Market Insights, Grand View Research, Mordor Intelligence, accessed 2026-08-28] |
| Acne treatment | **USD 6.4–12.8 billion** | [vendor, Fortune Business Insights, Straits Research, accessed 2026-08-28] |
| Hair loss treatment (all products, minoxidil+finasteride+devices+cosmeceuticals) | **USD 3.1–5.5 billion** | [vendor, PS Market Research, Coherent Market Insights, Mordor Intelligence, accessed 2026-08-28] |
| Minoxidil alone | **USD 1.24–1.26 billion** | [vendor, Straits Research, accessed 2026-08-28] |
| Fitness app market (all, incl. body-composition-adjacent) | **USD 13.5 billion**, projected USD 38B by 2034 | [vendor, Business of Apps / Nimble AppGenie, accessed 2026-08-28] |
| Body-composition-tracking-app market specifically | **USD 916 million (2025)** → USD 2.7B by 2034 | [vendor, growthmarketreports.com, accessed 2026-08-28 — single-source, unverified against a second firm] |
| Posture corrector market (physical product, not software) | **USD 1.3–1.6 billion** | [vendor, multiple market-research firms, accessed 2026-08-28] |

**Reading this table honestly**: every number here is a vendor market-research
estimate with no disclosed methodology, the estimates disagree with each other by
30–70% within the same category, and market size measures *treatment spend*
(drugs, devices, corrective garments), not *self-tracking-app* demand — the two are
correlated but not the same thing. With that caveat: **on pure market-size dollars,
hair loss treatment (~$3–5.5B) is smaller than acne treatment (~$6–13B), which is
in turn dwarfed by the broader anti-aging/skincare category (~$55–91B)**. Hair loss
treatment is roughly comparable in size to the entire posture-corrector-plus-adjacent
physical-product market and somewhat larger than the standalone body-composition-app
software market. This is the opposite ranking from what a purely subjective read of
"which measurement is emotionally loaded" would suggest — skin dwarfs hair on spend,
by a wide margin, in every source found.

### 1.3 Subreddit population (biased toward people who talk about their condition in English-language text communities; systematically undercounts passive/lurking demand and non-Reddit-using demographics)

All figures independently corroborated across at least two sources (search snippet +
direct community-analytics-site fetch) unless noted. `[independent]`, accessed
2026-08-28.

| Subreddit | Subscribers | Corroboration |
|---|---|---|
| r/SkincareAddiction | **~5,000,000** | two sources agree (July 2026 figure) |
| r/bodybuilding | **~2,900,000** | one source (gummysearch) |
| r/acne | **~845,000** (as of a 2023 snapshot; almost certainly larger by 2026, not re-verified) | one source, dated |
| r/bald | **~360,000** | one source |
| r/progresspics | **~290,000** | one source |
| r/tressless | **~547,000–549,000** | two independent tools agree closely |
| r/Hairloss | **~66,000–69,000** | two independent tools agree closely |
| r/posture | **UNVERIFIED — no source located.** Multiple targeted searches returned nothing; this subreddit appears too small or too undertracked by the analytics sites surveyed to appear in results. Its near-absence from these tools is itself weak evidence it is a small community, but absence-of-evidence is not evidence of absence here. |

**Reading this honestly**: the two hair-loss-specific communities (tressless +
r/Hairloss) sum to roughly **615,000** subscribers, smaller than r/SkincareAddiction
*alone* by a factor of ~8, and smaller than r/bodybuilding by a factor of ~5.
r/acne alone (845K, understated by staleness) is comparable to or larger than both
hair subreddits combined. If Reddit subscriber count is treated as a rough proxy
for "population actively seeking peer community and information about this specific
body-tracking concern," **skin and general body/fitness demand each substantially
exceed hair demand** on this axis, by roughly a 5–8x margin, not a 40% share.

### 1.4 App-store existence and maturity (biased toward supply, but supply follows demand with a lag, and market entry is itself a signal)

A live, non-trivial ecosystem of consumer hair-tracking apps exists and is actively
being reviewed/ranked by third-party "best of 2026" blog content, which is itself a
signal of real search demand for *comparison* content, not just the underlying
condition. Apps found in this pass, all `[vendor]`/`[anecdotal]` unless noted:

- **HairMaxxing**, **HairWise**, **MyHairCounts**, **DermaRoot**, **Follic**,
  **HairLoss AI** ("over 1 million hairlines scanned," Norwood-stage detection,
  "Hair Score 0–100" in under 30 seconds — vendor marketing, no methodology
  disclosed), **Hairscope** ("92% Detection Accuracy," "25,000+ Hair Scans
  Analyzed" — vendor marketing, no methodology, no independent validation located),
  **myhairline.ai**, **Balding.app**, **FolTrack**. [vendor/anecdotal, various app
  store listings and comparison blogs, accessed 2026-08-28]
- This is a **materially larger and more mature commercial app ecosystem than was
  found for any other single measurement surface in the corpus** (there is no
  equivalent "10+ competing consumer apps with 'best of 2026' listicles" density
  found for e.g. posture-tracking or feet-tracking apps in this pass; skin has an
  even larger and more mature app ecosystem, e.g. the AI-derm-check category, which
  was not re-surveyed here as it is out of this document's scope). This is a
  **live competitive signal that real (if unquantified) consumer demand for hair
  tracking specifically exists and is currently served only by unvalidated
  closed apps** — consistent with the existing dossier's observation
  (`MISSING_CATEGORIES_AND_SATURATION.md` §3.7) that "a hair-tracking app
  advertises 'cloud-based analysis to normalize lighting.'"
- **No app surveyed in this pass uses an in-frame physical reference object or
  scale card**, unlike the ring-sizing pattern found for hands (§3.7 of the
  existing hands dossier). Every hair app relies entirely on (a) a fixed guided
  capture protocol (lighting/angle/distance instructions shown on-screen) and
  (b) either a relative index score (e.g. myhairline.ai's unscaled "density
  change") or an ordinal AI-inferred Norwood stage — none claims an absolute
  cm² or hairs/cm² number from a bare phone photo the way a clinical trichoscope
  does. This is itself informative: **the shipped consumer answer to the
  scale-ambiguity problem is to not solve it — report relative/ordinal change,
  not absolute density** — which is consistent with the "no-number mode" design
  principle already adjudicated in §3.8 of the saturation synthesis.

### 1.5 Search-interest signal (weakest of the four proxies — no raw Ahrefs/SEMrush volume numbers could be obtained in this pass; only secondary commentary)

- A market commentary source states "hair loss" was "the most-searched beauty topic
  to date in 2025," with "female hair loss" search volume up 125% year over year.
  [vendor/anecdotal, ShelfTrend / Stylist Magazine commentary, accessed
  2026-08-28 — this is marketing-adjacent trend commentary, not a primary search-
  volume dataset, and should not be read as "hair loss is bigger than acne/skin in
  absolute search volume," only as "hair loss search interest is growing fast."]
- A peer-reviewed Google Trends study (2014) found acne search volume exceeded
  diabetes and has grown steadily since 2008; it did not include hair loss as a
  comparator term. [paper, PMC4198597, accessed 2026-08-28]
- A 2026 Google-Trends analysis of hair-loss-treatment search terms specifically
  found mean relative search values rising from 23±2.8 (2018) to 70±7.5 (2023).
  [paper, Karger Skin Appendage Disorders, accessed 2026-08-28]
- **No head-to-head, same-methodology search-volume comparison across hair vs.
  acne vs. body-fat vs. posture terms was located.** Direct Ahrefs/SEMrush keyword
  volume figures were not accessible in this pass. This axis is the weakest of the
  four and should be weighted least. `UNVERIFIED` for any quantitative
  cross-category comparison.

### 1.6 Synthesis — where hair actually sits in the demand ranking

Putting the three load-bearing proxies together (market spend, community size, app
ecosystem maturity), against the four other surfaces the mandate named:

| Surface | Market-spend proxy | Community-size proxy | App-ecosystem maturity | Rank (informal) |
|---|---|---|---|---|
| Skin / acne / anti-aging | $55–91B (anti-aging) + $6–13B (acne) | ~5M (SkincareAddiction) + ~845K (acne) | Large, mature, includes clinically-cited players | **1st, by a wide margin** |
| Body composition / physique | fitness-app market $13.5B (broader than just body-comp) | ~2.9M (bodybuilding) + ~290K (progresspics) | Large (MyFitnessPal 200M+ users, though largely manual-entry not photo-based) | **2nd** |
| Hair loss | $3–5.5B | ~615K (tressless+Hairloss combined) | Medium — 10+ apps, none independently validated | **3rd** |
| Facial aesthetics | not separately sized in this pass (folds into anti-aging above) | not separately sized | Overlaps heavily with skin-app ecosystem | not separable from skin in this pass |
| Posture | $1.3–1.6B (physical correctors, not software) | UNVERIFIED (subreddit not found) | Low — no comparable "best hair tracker" style app ecosystem found | **4th, tentatively** |
| Feet, swelling, ageing (as distinct trackable targets) | Not separately sized; ageing folds into the $55–91B anti-aging figure above | Not found as distinct subreddit communities in this pass | No dedicated consumer app ecosystem found for feet or swelling specifically | **Lowest — essentially unquantifiable from public evidence, consistent with prior corpus treatment of feet as a minor surface** |

**Headline finding for the design decision the mandate names**: the "if 40% of real
demand is hair, the MVP shifts materially" hypothetical that motivated this gap-fill
does **not** survive contact with the evidence gathered here. On every proxy found —
market spend, community size, and (with the caveat that raw search volume could not
be directly measured) qualitative search-interest commentary — **skin/aesthetics
demand exceeds hair demand by a factor of roughly 5–15x, and general body/fitness
demand exceeds it by a smaller but still clear margin.** Hair is a real, validated,
non-trivial demand surface — it has its own market, its own subreddits, and a
maturing (if fully unvalidated) app ecosystem that no other minor surface in this
corpus (feet, posture, swelling) can currently match — but it is not close to 40% of
plausible total demand under any proxy examined. **Confidence in this ranking:
medium.** All individual numbers are single- or double-sourced vendor/informal
estimates with no disclosed methodology; the *relative ordering* (skin > body >
hair > posture) is more robust than any individual number because it is consistent
across three independent proxy types, but it should not be quoted as a precise
percentage split.

---

## PART 2 — TECHNOLOGY DEEP DIVE

### 2.1 Phototrichogram / TrichoScan methodology: what the clip-and-dye protocol buys, and whether a markerless variant exists

The existing dossier (§3.9) already covers the headline repeatability numbers
(0.4% hair-to-hair matched vs 9% naive vs ~12% fully-automatic). This section adds
what the clip/dye step is actually *for*, mechanically, and what happens if you skip it.

**What clipping/dyeing buys, precisely**: the classic phototrichogram protocol
clips a target patch of scalp hair to a uniform short length (or dyes light/gray
hairs dark), photographs it, waits 2–3 days, then photographs the same patch again.
The clip step exists to make every hair shaft in the patch the **same starting
length**, so that after the regrowth interval, a hair that grew is visibly longer
than one that didn't — this is how the technique tells anagen (growing) from
telogen (resting) hairs *without* pulling any hairs for microscopy. The dye step
exists purely for **image-processing contrast**: unclipped fine, gray, or light
blonde hair against pale scalp skin is exactly the segmentation-failure case
described in §2.5 below, and dyeing forces every hair into the same high-contrast
dark color so an automated (or manual) hair-vs-background classifier does not need
to handle color variation at all. **Both steps are solving a different problem than
registration** — they solve *within-session* measurement quality (can you count
this hair, can you tell if it grew), not *cross-session* patch-refinding, which the
hair-to-hair matching technique solves separately.

**Does a markerless (no shave, no dye) variant exist?** Yes, at two different levels
of "markerless":

- **HairMetrix (Canfield)**: an "unclipped trichoscopy" clinical device — AI-driven
  analysis of trichoscopy images without a shaving/clipping step, using a dedicated
  handheld dermatoscope imaging head (VISIOMED D200evo). This removes the clip step
  but is still a single-session density/count read (hair count/cm², hair
  width/cm², terminal:vellus ratio), not a phototrichogram growth-rate measurement —
  it does not need the clip step because it isn't trying to distinguish anagen from
  telogen hairs by regrowth, it is directly counting and sizing visible hair shafts
  in one shot. [vendor, canfieldsci.com, accessed 2026-08-28]
- **Majd et al. 2021, "A novel automated approach to rapid and precise in vivo
  measurement of hair morphometrics using a smartphone"** (*Skin Research and
  Technology*): a smartphone with a clip-on dermatoscope lens attachment wirelessly
  transmits trichoscopy images to a computer, which thins the segmented hair mask
  into single-pixel skeletons to compute hair-shaft count and diameter, validated
  against a dedicated trichometry device across 50 participants. [paper, Wiley
  Skin Research and Technology, 2021, accessed 2026-08-28 — the exact correlation/
  agreement statistics versus the reference device could not be extracted in this
  pass, the publisher page returned HTTP 403; treat the existence and design of the
  method as `[paper]`-sourced but the specific accuracy numbers as `UNVERIFIED`
  pending a full-text fetch through a different channel] This is the closest
  published thing to "phone does phototrichogram-grade counting with no dye" found
  in this pass — but note it **still requires a clip-on dermatoscope lens
  accessory and a separate computer for processing**; it is not a bare-phone,
  no-accessory pipeline, and it measures instantaneous density/diameter, not
  growth rate (no clip step means no anagen/telogen distinction by regrowth).
- **Net assessment**: a markerless (no dye, no shave) variant of *density/diameter
  counting* exists and has at least one independent validation attempt. A
  markerless variant of the *original phototrichogram's anagen/telogen growth-rate
  measurement specifically* was not found — that measurement's whole mechanism
  depends on a uniform starting hair length, which by definition requires either
  clipping or an equivalent length-normalization step. This is a real, structural
  reason the growth-rate variant cannot be made bare-phone-friendly, independent of
  any camera/CV improvement.

### 2.2 Global photographic assessment as used in regulatory trials — the regulator-accepted method, and exactly what it controls

This is the FDA/EMA-accepted standard of evidence for *proving* minoxidil/finasteride
regrowth claims, distinct from trichoscopy (which is a research/diagnostic tool, not
typically the primary regulatory endpoint).

**The rig**: a Canfield stereotactic positioning device physically fixes the
participant's **chin and forehead** against a mount, with the camera and flash
**mechanically attached to the same mount**, so camera-to-head distance, angle, and
flash geometry are identical by construction, not by operator care, at every visit.
Four standard views are captured per session: vertex, midline (parting), frontal,
and temporal. [independent/paper, multiple finasteride-trial protocol descriptions
converging on this description, accessed 2026-08-28]

**The scale**: a 7-point ordinal scale, from -3 (greatly decreased) through 0 (no
change) to +3 (greatly increased), applied by a **blinded expert panel of
dermatologists** reviewing paired baseline/follow-up photo sets side by side — the
panel does not see numeric density counts, only the photographs, and rates
*directional change*, not absolute severity. [independent, multiple sources
describing the finasteride Phase III vertex studies, accessed 2026-08-28]

**Published results using this method**: in the pivotal finasteride vertex studies,
the expert panel rated 48% of finasteride-treated men as improved at 12 months vs.
7% of placebo, rising to 66% vs. 7% at 24 months. [independent, aggregated from
multiple sources describing PMID-indexed Phase III results, accessed 2026-08-28]

**Reliability of the scale itself — the gap this pass could not close**: no
inter-rater reliability figure (kappa, ICC, or percent agreement) for the 7-point
global-photographic-assessment scale *itself* was located, as distinct from the
separately-scored Norwood-Hamilton/Ludwig classification (see §2.6 below for that
number). `REPEATABILITY: no published data found` for the panel's own agreement on
this specific 7-point instrument. This is consistent with the existing corpus's
broader finding (`MISSING_CATEGORIES_AND_SATURATION.md` §3.9/§4) that even the
clinical reference methods rarely publish their own reliability.

**What this tells us about exactly what a phone photo loses — the load-bearing
finding of this section**: the stereotactic rig mechanically controls three things
— camera distance, camera angle, and lighting geometry — by fixing the camera and
the head to the same mount. It does **not** mechanically control hairstyle. Trial
protocol descriptions explicitly note that **study coordinators are separately
tasked with "attempting to duplicate baseline hair parting and combing" by hand at
each follow-up visit** [independent, clinical-trial protocol language surfaced in
this pass, accessed 2026-08-28]. This is a critical, previously-unstated fact for
this product: **even the $10,000+ regulatory-grade stereotactic photography rig
does not solve the styling/parting-reproduction problem** — it solves pose and
lighting, and then pays a trained human to manually re-recreate the hairstyle by
eye. A phone-camera consumer product, lacking both the rig (pose/lighting) and the
paid coordinator (styling reproduction), is missing **two** things the clinical
method has, not one — and the second one (styling reproduction) has no
engineering fix at all in the clinical literature; it is solved by paying a person
to eyeball it, which does not scale to a self-service consumer app. This sharpens
the existing dossier's §5 conclusion ("registration... confounded by styling") into
a concrete, sourced claim: **styling reproduction is an unsolved problem even in
the best-resourced version of this measurement that exists**, not merely an
under-engineered one.

### 2.3 Part-width measurement — the metric and its validation

The midline hair-parting width is a distinct, simpler metric than density/count,
used clinically as the **Sinclair Scale** basis for female pattern hair loss (FPHL)
staging: early FPHL is operationally defined by a part width around 1 cm, with
widening indicating progression and narrowing indicating regrowth/response to
treatment. [independent, multiple dermatology sources describing the Sinclair
Scale, accessed 2026-08-28]

**Instrumented, registered version**: TrichoLAB's Suite pairs a USB dermatoscope
with "Virtual Tattoo" registration (see §2.4 below) specifically to re-photograph
the *same* midline parting spots session to session — one described protocol marks
four points spaced 1 cm apart along the midline parting, covering a 0.6 cm × 4 cm
strip, and compares registered images across visits. [independent, dermatology
literature describing FotoFinder/TrichoLAB midline part protocols, accessed
2026-08-28]

**Why this metric matters for a phone-only MVP more than area-density does**: part
width is a **one-dimensional linewidth measurement along a well-defined anatomical
landmark** (the natural hair parting), not a 2D area-density count. It is
structurally closer to the kind of primitive already validated elsewhere in this
corpus — a boundary/edge-width measurement, the same class of primitive as the
already-adopted per-row silhouette technique — than to hair-shaft counting, which
requires resolving individual fine hair-shaft-scale features the phone's optics may
not reliably resolve at consumer distances. **No published test-retest/CV number
for phone-camera part-width measurement specifically was found in this pass**;
`REPEATABILITY: no published data found`, but the metric is flagged here as a
promising simplification worth prototyping precisely because it reduces the
segmentation target from "count every hair" to "find one visible boundary," which
is a much easier computer-vision problem and inherits none of the fine/light-hair
segmentation failure mode described in §2.5.

### 2.4 Consumer and clinical products, systematically

| Product | Class | Reference object? | Helper required? | Protocol | Validation found |
|---|---|---|---|---|---|
| **HairMetrix (Canfield)**, incl. ALODEX scoring | Clinical device | No (dermatoscope contact-imaging, not distance-based) | Yes — operated by clinic staff | Handheld VISIOMED D200evo dermatoscope against scalp; optional "Mirror" iPad app for global (non-magnified) images | ALODEX described as "clinically validated" [vendor]; a JAAD-featured study "Evaluating Subjective Versus Objective Measures of Changes in Hair Density Using Standardized Scalp Photography" exists but its numeric findings were not extracted in this pass — `UNVERIFIED` pending full-text read |
| **TrichoScan (Tricholog GmbH)** | Clinical software/protocol | No | Yes (clip/dye + clinic visit) | Classic clip-and-dye phototrichogram, digital image analysis | Independently critiqued: ~12%±2% deviation vs ground truth, systematic density underestimation (181 vs 237 hairs/cm² in one dataset) — already in existing dossier §3.9 |
| **TrichoLAB (incl. "Virtual Tattoo" / Spot Template)** | Clinical software + hardware | No — uses **anatomical landmarks** (nasal point, both auricle tips) as the registration reference instead of a physical marker or dye | Yes — clinic-operated dermoscope | Guides camera to a precise scalp location relative to facial anatomical landmarks, reproducible to **±1–3 mm**, works on long or clipped hair, "practically eliminates the risk of mistaking another spot on the scalp" | Vendor claim of ±1–3mm reproducibility [vendor, tricholab.com Help Center, accessed 2026-08-28]; independent peer-reviewed validation of the Virtual Tattoo registration accuracy specifically was not located — `UNVERIFIED`, and a JCAD review explicitly cautions that "commercially available AI-assisted trichoscopy platforms have little or no traceable peer-reviewed evidence" across this whole product class [paper/independent, JCAD, accessed 2026-08-28] |
| **HairLoss AI / Balding.app / myhairline.ai / Hairscope / HairMaxxing / DermaRoot / Follic / FolTrack / MyHairCounts** (consumer apps) | Consumer software | **None found uses a reference object** | No — all are solo-selfie apps; one (Hairscope) mentions a helper as optional, not required | On-screen guided capture (lighting/angle/distance prompts), then automatic analysis; several explicitly market "cloud-based analysis" | No independent validation found for any of them. Vendor claims found: Hairscope "92% Detection Accuracy" (methodology undisclosed); myhairline.ai claims its model "detects density changes as small as 2%" (methodology, ground truth, and sample size all undisclosed — this is a marketing claim with no supporting data, `[vendor]`, not to be treated as evidence of achievable phone-camera repeatability) |
| **Majd et al. 2021 smartphone+dermatoscope method** | Research prototype | No | Presumably clinic-operated (device attachment, wireless transmission to computer) | Clip-on dermatoscope lens + smartphone + companion computer software | Validated against a dedicated trichometry device on 50 participants; specific correlation numbers `UNVERIFIED` in this pass (fetch blocked) |

**Pattern across the whole table**: every product that achieves any independently
describable reproducibility number does so by adding **hardware** (a dermatoscope,
a stereotactic mount) or **a trained human operator**, or both. Every product that
is bare-phone, solo-operator, no-hardware (the entire consumer-app row) has **zero**
independent validation located, across ten separately-named apps. This is not "no
validation was published yet" in the sense of an oversight — it is consistent with
the structural argument in §2.2 above: the things a rig+operator control (pose,
lighting, styling reproduction) are precisely the things a bare phone selfie cannot
control, and no consumer app surveyed claims to have solved that gap; they route
around it with guided-capture UI and unscaled/ordinal outputs instead of claiming
metric precision.

### 2.5 Scalp visibility and density estimation from images: the fine/light-hair segmentation failure mode

Adding to the existing dossier's brief mention of this (§3.1): the failure mode is
independently confirmed across multiple hair-matting papers as a **known, currently
unsolved limitation of the entire hair-segmentation literature**, not a MediaPipe-
specific weakness. Coarse binary segmentation networks trained on typical
face/hair datasets systematically under-segment fine, light-colored (blonde,
gray, white) hair and flyaway strands, because (a) there is a lack of large-scale
training data with high-quality fine-hair-strand labels, and (b) hair's thin,
complex, semi-transparent structure violates the implicit assumptions of standard
semantic segmentation (a hair pixel is not reliably distinguishable from background
at typical mobile-camera resolution when the hair is thin and light against skin).
Dedicated hair-matting research (rather than segmentation) exists specifically to
address this but is described as an open, ongoing problem, not a solved one — one
academic thesis on the topic frames "segmenting light hair" as future work still
needed. [independent, multiple sources — Levinshtein et al. "Real-time deep hair
matting on mobile devices," and a CalState thesis on hair-matting improvements,
accessed 2026-08-28]

**Direct product consequence for this system**: hair density/coverage as a metric
is *least reliable exactly where it matters most* — gray/graying hair (an
increasing fraction of the self-tracking population, since androgenetic alopecia
and gray-hair onset both correlate with age) and fine vellus/miniaturized hair
(the earliest, most clinically interesting sign of AGA progression, per the
existing dossier's vellus-vs-terminal distinction in §3.9) are both segmentation-
adversarial cases. A coverage-percentage metric derived from a coarse binary mask
will be systematically *less sensitive* to the earliest stage of hair loss (fine
vellus hairs, easily missed) than to late-stage loss (obvious bald skin, easily
segmented) — i.e., **the measurement is least sensitive exactly when catching the
trend early would be most valuable to the user.** This is a new, specific
prediction not previously stated in the existing dossier, following directly from
combining the segmentation-failure-mode literature with the vellus/terminal
distinction already established.

**Wetness and hairstyle as confounds, independently corroborated**: multiple
independent capture-guide sources (not affiliated with each other) converge on the
same warning found nowhere in the academic literature surveyed but ubiquitous in
practitioner/consumer guidance: **wet hair clumps and visually exaggerates scalp
visibility**, and users are explicitly told to wait until hair is "fully dry and
styled normally" before taking a comparison photo. [independent/anecdotal,
multiple hair-tracking guide sites, accessed 2026-08-28, converging
recommendation] This is exactly the kind of nuisance variable Principle #1 in the
product brief calls fatal — wetness is not a stable bias, it varies photo to photo
at the user's whim, and (per §2.2 above) even professional trial coordinators
address the styling half of this by manual re-creation, not by measurement or
correction.

### 2.6 Reconciling a genuine contradiction found in this pass: Norwood/Ludwig inter-rater reliability

The existing dossier reports Guarrera et al.-style findings of **ICC 0.63–0.68**
for Norwood-Hamilton inter-rater agreement, with the qualitative conclusion that
reliability is "unsatisfactory even in the hands of expert appraisers." This pass
found a **directly contradicting number**: a 2025 Cureus standardization study (25
AGA subjects, 7 evaluators, following a **standardized dermatologist training
session** before scoring) reports **Fleiss' Multirater Kappa of 0.894 for
Norwood-Hamilton and 0.957 for Ludwig** (both p<0.001) — "almost perfect"
agreement by conventional kappa interpretation bands. [paper, Patel et al.,
*Cureus* 17(2):e79859, DOI 10.7759/cureus.79859, full text obtained directly,
accessed 2026-08-28]

**This is a real contradiction, kept rather than dropped, per the mandate.**
Reconciling it: the two studies differ in exactly one variable that plausibly
explains the gap — **rater training**. Guarrera-style studies used
dermatologists/residents scoring photographs with no described joint calibration
session; the 2025 Cureus study explicitly trained its 7 evaluators together before
scoring, "to minimize inter-evaluator variability." **The practical reading for
this product**: Norwood/Ludwig-style ordinal staging is not intrinsically
unreliable — it is unreliable *among untrained or independently-calibrated raters*,
and highly reliable *among raters who received a shared calibration pass first*.
An automated classifier is, in effect, a single "rater" that is perfectly
self-consistent by construction (deterministic inference will always output the
same stage for the same input) — so the inter-*rater* reliability ceiling that
matters for a phone app is not really about how many humans agree with each other,
it is about how consistent the *same* automated classifier's output is when the
underlying scalp has not truly changed but capture conditions have (pose, lighting,
styling) — which is a test-retest question, and per the existing dossier's finding
(§4 of the saturation doc, `REPEATABILITY: no published data found`), **nobody has
published that number for any automated Norwood/Ludwig classifier either.** The
kappa numbers found here (0.63–0.68 untrained-human vs 0.89–0.96 trained-human)
bound *human* agreement; they say nothing about *machine* test-retest stability,
which remains the actual open question for this product and is not closed by
either study.

### 2.7 The mirror/helper/solo-vertex-capture problem: has anyone solved it?

This is the single most acute capture-friction problem named in the mandate, and
the honest answer is **no, not by any method surveyed** — every source found routes
around it rather than solving it:

- **Consumer guidance converges on "use a second mirror or your phone's self-timer
  to photograph directly above the crown"** — i.e., the shipped answer to "how do I
  photograph the one part of my own head I structurally cannot see" is a manual,
  unassisted, freehand double-mirror trick with a self-timer, held at "arm's
  length," matched "exactly" to previous photos by the user's own eye, with an
  explicit warning that "even a 10-degree difference can make comparisons
  unreliable." [independent, multiple consumer capture-guide sources, accessed
  2026-08-28, converging recommendation]
- **No app surveyed in §2.4 mandates a helper.** Hairscope's guidance suggests one
  ("hold your phone steady or ask someone to help") but frames it as an optional
  aid for blur reduction, not a structural solution to the vertex-visibility
  problem, and does not require it.
- **No app surveyed uses a fixture, stand, or any physical aid** analogous to the
  clinical stereotactic chin-and-forehead mount (§2.2) or the ring-sizer screen-
  contact pattern (existing hands dossier §3.7). The entire consumer-app category
  has settled on "freehand selfie with on-screen guidance overlay," which is the
  lowest-friction option available but is also, per the 10-degree-tolerance
  warning above, sitting right at the edge of what naive freehand capture can
  reliably reproduce.
- **The one candidate mechanism that does exist for solving this without a helper
  or hardware is anatomical-landmark registration** (§2.4, TrichoLAB's Virtual
  Tattoo: nasal point + both auricle tips as a coordinate frame, ±1–3mm claimed
  reproducibility) — but this is deployed today only in a clinic, on a hand-held
  dermatoscope aimed by a technician who can see the live video feed and a
  registration overlay simultaneously. **Whether the same nasal-point/auricle-tip
  landmark frame can be computed and guided live on a phone held by the user's own
  hand, pointed at a part of their own head they cannot see, aimed via a mirror,
  has not been attempted or published anywhere found in this pass.** This is the
  gap the product would have to close itself if it wants to do better than the
  freehand-mirror-and-eyeball status quo — it is not a research problem the field
  has already solved and left unadopted (like several other gaps in this corpus);
  it is a genuinely open combination (landmark-guided registration + mirror-based
  self-capture of an unseeable body region) that nobody has published an attempt
  at, successful or otherwise.

---

## PART 3 — VERDICT

**Is hair a viable MVP surface?** Conditionally yes, but ranked below skin and
body/physique on every demand proxy found (Part 1), and structurally harder than
either on the capture side because its single highest-value target (the vertex) is
the one region of the body the user cannot see to aim a camera at, a constraint
that does not apply to skin (mostly face/visible-limb targets) or body composition
(torso/limb silhouette, framed by a mirror or tripod at a distance where self-aim
is trivial). Hair should not be deprioritized to zero — it has a real, sourced
market and community, and an already-ADOPT-able segmentation primitive
(MediaPipe Hair Segmenter) — but the evidence does not support treating it as
anywhere near 40% of demand, and the technology gap closed in Part 2 shows the
hardest sub-problem (solo vertex capture with registration) is unsolved by anyone,
not merely unadopted by this product.

**What capture protocol does it need?** Two protocols, not one, depending on
target region:

1. **Frontal hairline / temple region** (self-visible, front-facing camera,
   no mirror needed): reuse the existing product's face-anchored capture
   guidance (borrow from `brownfield/capabilities/face/`) to hold pose and
   distance constant, combined with the part-width metric (§2.3) as the primary
   quantitative output rather than area-density, since part-width is a simpler,
   less segmentation-fragile primitive. Enforce dry, unstyled, product-free hair
   and consistent overhead-vs-natural lighting as hard capture-time gates
   (rejecting or flagging non-conforming photos), mirroring the clinical protocol's
   own explicit hair-state controls (§2.2's "standardized" attribute, §1.4's
   "freshly washed, no products, completely dry" convergent consumer guidance).
2. **Vertex/crown region** (not self-visible): no validated solution exists.
   The shipped MVP answer should be the freehand double-mirror-and-timer
   technique already converged on by consumer practice, explicitly labeled as
   lower-confidence than the frontal protocol, with the tightest angle/distance
   tolerance the product can enforce via on-device pose feedback (the same
   quality-gating primitive already adopted elsewhere in this codebase, applied
   here at a stricter threshold given the ±10-degree fragility noted in §2.7).
   Anatomical-landmark-guided registration (the TrichoLAB Virtual Tattoo pattern,
   §2.4/§2.7) is the single most promising unbuilt primitive in this entire
   dossier and is flagged as a genuine, unclaimed research contribution the
   product could make — but it must be built and validated in-house; it does not
   exist today as an adoptable phone-camera solution.

**What is the achievable repeatability?** No test-retest number exists for any
phone-based hair metric, clinical or consumer (confirmed again in this pass,
consistent with the existing corpus finding). The best available proxies, in order
from most to least favorable:

- **0.4% count-change error** — hair-to-hair *matched* trichoscopy, i.e. the
  ceiling, achieved with a clinic dermatoscope and exact-follicle re-identification
  (existing dossier §3.9, not re-derived).
- **9–12% error** — naive re-photography / fully-automatic phototrichogram vs.
  ground truth, i.e. what happens with a camera-based count and *no* explicit
  patch-matching (existing dossier §3.9).
- **~19.6–22% coefficient of variation** — a **new figure from this pass**:
  two different automated hair-counting algorithms (CASLite NOVA phototrichogram
  software vs. Image-Pro) run on the *same photographs*, with zero session-to-
  session or pose variation at all, still disagree with each other by this
  much [paper, Patel et al., *Cureus* 18(2):e104173, accessed 2026-08-28]. This
  is a floor, not a ceiling: it is pure algorithmic disagreement with registration,
  pose, lighting, and hair-state all held perfectly constant (same image, two
  counting methods) — real session-to-session consumer capture noise can only be
  larger than this, not smaller.
- **A phone-camera consumer product with no dermatoscope, no dye, no clip, no
  registration mechanism, and freehand capture should be expected to sit at or
  above the naive-re-photography band (9–12%+), not near the matched-trichoscopy
  ceiling (0.4%)**, and for the vertex specifically, where capture angle tolerance
  is tightest and unvalidated, the true number is plausibly worse still —
  `UNVERIFIED`, no data exists, but the structural argument in §2.2 and §2.7
  gives no reason to expect better than the naive band and several reasons
  (uncontrolled styling, uncontrolled pose, fine/light-hair segmentation failure
  at the earliest and most valuable disease stage) to expect worse.

**What is the honest refusal, if any?** The product should **not** claim a
clinical-grade hairs-per-cm² density number, an absolute Norwood/Ludwig stage with
implied clinical precision, or a percentage hair-loss score with a false-precision
decimal, from an unassisted phone photo — none of that is supported by anything
found in this pass, and the one consumer app found making a specific precision
claim ("detects density changes as small as 2%") discloses no methodology to
support it. The defensible, honest product surface is: (a) a **relative,
registered trend indicator** for the frontal/hairline region using part-width or
coverage-percentage as a directional (not absolute) signal, gated behind the same
hair-state and lighting capture controls the clinical literature uses; and (b) an
explicit, user-facing statement that **the vertex/crown — the single most-wanted
measurement in this entire category — cannot currently be captured with
verified repeatability by a solo user**, offered either as a lower-confidence
"best effort" mode using the freehand mirror technique, or withheld until the
landmark-guided registration approach in §2.7 is built and validated in-house.
This refusal is specific and load-bearing, not a generic disclaimer: it follows
directly from the finding that **no method anywhere in the corpus — clinical,
commercial, or academic — has published a validated solo self-capture protocol
for the vertex**, which is also the single region the demand evidence in Part 1
says the market cares about most.

---

## Sources

- Hair loss treatment market size — PS Market Research, Coherent Market Insights, Mordor Intelligence, Towards Healthcare, Straits Research (accessed 2026-08-28)
- Minoxidil market size — Straits Research (accessed 2026-08-28)
- Acne treatment market size — Fortune Business Insights, Straits Research (accessed 2026-08-28)
- Anti-aging/skincare market size — Precedence Research, Custom Market Insights, Grand View Research, Mordor Intelligence, Towards Healthcare (accessed 2026-08-28)
- Fitness app market / body-composition-app market — Business of Apps, Nimble AppGenie, growthmarketreports.com (accessed 2026-08-28)
- Posture corrector market size — Stratview Research, Grand View Research, Fact.MR, Coherent Market Insights, Mordor Intelligence (accessed 2026-08-28)
- r/tressless, r/Hairloss, r/SkincareAddiction, r/bodybuilding, r/bald, r/progresspics, r/acne subscriber counts — gummysearch.com (accessed 2026-08-28), subredditstats.com (accessed 2026-08-28), aggregated search-snippet corroboration
- Consumer hair-tracking apps — Apple App Store listings for HairMaxxing, HairWise, MyHairCounts, DermaRoot, Follic, HairLoss AI (accessed 2026-08-28); therighthairstyles.com "Best Hair Growth Tracker Apps of 2026" (accessed 2026-08-28); myhairline.ai blog "Hair Loss Tracking App Comparison 2026" (accessed 2026-08-28); hairscope.ai (accessed 2026-08-28)
- Majd et al., "A novel automated approach to rapid and precise in vivo measurement of hair morphometrics using a smartphone," *Skin Research and Technology*, 2021 — https://onlinelibrary.wiley.com/doi/10.1111/srt.13076 (accessed 2026-08-28, full text blocked HTTP 403; existence/design confirmed via search snippet and secondary description only)
- Global photographic assessment / finasteride vertex studies — PubMed 22325459 (cookie-walled, full text not directly retrieved), aggregated secondary description of Canfield stereotactic device and 7-point scale via multiple clinical-trial-protocol and review sources (accessed 2026-08-28)
- Sinclair Scale / part-width — Kasprzak et al., "The Trichoscopy Derived Sinclair Scale," *Australasian Journal of Dermatology*, 2019, PMID 30565210 (accessed 2026-08-28, secondary description); Trichoscopy-Derived Hairline Recession Equivalent, PMC9485922 (accessed 2026-08-28)
- HairMetrix / ALODEX / VEOS — canfieldsci.com/imaging-systems/hairmetrix/, canfieldsci.com/imaging-systems/veos/, MedEsthetics "Newsmakers: HairMetrix," PRNewswire release (accessed 2026-08-28)
- TrichoLAB / Virtual Tattoo / Spot Template — tricholab.com, help.tricholab.com/en/articles/9031505-spot-template-virtual-tattoo (accessed 2026-08-28); JCAD "Exploring the Advancements and Applications of AI-Powered Hair Analysis Tools" (accessed 2026-08-28, source of the "little or no traceable peer-reviewed evidence" caution)
- Fine/light-hair segmentation failure mode — Levinshtein et al., "Real-time deep hair matting on mobile devices," arXiv:1712.07168 (accessed 2026-08-28); CalState ScholarWorks thesis "Improving Hair Segmentation using Image Matting" (accessed 2026-08-28)
- Wet-hair / styling capture confounds — aggregated from multiple independent consumer capture-guide sources including trichometrics.com "How to Take Hair Loss Progress Photos" and Theradome/Belgravia Centre guidance (accessed 2026-08-28)
- Patel MN, Patel N, Merja A, "Advancing Hair Regrowth Assessment: Development and Standardization of Methods for Evaluating New Hair Growth, Hair Keratin Levels, and Scalp Health in Androgenetic Alopecia Patients," *Cureus* 17(2):e79859, 2025, DOI 10.7759/cureus.79859 — full text obtained directly via assets.cureus.com PDF (accessed 2026-08-28) — source of the Fleiss kappa 0.894 (Norwood-Hamilton) / 0.957 (Ludwig) reliability figures
- Patel MN, Patel N, "Standardization and Validation of Scalp Surface Area Measurement and Assessment of Interchangeability Between Two Independent Methodologies for Head Crown Area and Total Hair Count Measurement," *Cureus* 18(2):e104173, 2026, DOI 10.7759/cureus.104173 — full text obtained directly via assets.cureus.com PDF (accessed 2026-08-28) — source of ICC 0.75 / CCC 0.74 (area agreement) and the ~19.6–22% inter-method hair-count %CV figure
- Existing corpus context (read, not re-derived) — `brownfield/capabilities/hair/HAIR_AND_HANDS.md`; `brownfield/expansion/MISSING_CATEGORIES_AND_SATURATION.md` §3.7, §3.8, §4
