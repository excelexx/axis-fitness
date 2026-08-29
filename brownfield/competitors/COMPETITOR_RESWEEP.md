# Competitor Re-Sweep — closing the Low-Medium gap

Accessed: 2026-08-28 (all citations below use this stamp unless a different
accessed date is shown inline). This dossier is additive to
`competitors/VENDOR_AND_COMPETITOR_MAP.md` and does not re-derive anything
already established there (ZOZOFIT, Bodygram, 3DLOOK, Styku, Fit3D, Naked
Labs, Prism Labs, Evolt 360, the four skin-analysis SDKs, Miiskin, SkinVision,
Canfield VISIA, the on-device primitives, the foot scanners, or the SMPL
license trap). It exists to answer four specific charges from the saturation
audit (`expansion/MISSING_CATEGORIES_AND_SATURATION.md` §4 vendors row and
§5.7): the gender-affirming-care gap was asserted from a failed, CAPTCHA-
blocked search; the wound-photogrammetry vendors were named but never
priced, licensed, or regulatorily checked; a 2026 mobile-facial-capture
validation study against VISIA-CR was found but not read or mined for
neighbours; and the vendor sweep as a whole needed one more broadening pass.

Method note: this pass used `WebSearch` (no budget exhaustion this time) plus
direct `WebFetch` against vendor and publisher pages. Several publisher pages
(PMC, Lancet, Semantic Scholar, ARANZ's product page) returned cookie walls,
403s, or 404s on direct fetch; where that happened the finding is sourced to
the `WebSearch` summary instead and flagged `[secondary-via-search]` rather
than presented as a directly-verified primary read. This is a real evidence
tier below a confirmed direct fetch (as used for the eKare API page and the
ARANZ homepage below) and is called out per-item, not just here.

---

## 1. The claimed gender-affirming-care gap — DOES NOT SURVIVE

The corpus's prior claim ("no dedicated product exists for gender-affirming-
care progress tracking") was built on a single CAPTCHA-blocked search and is
**wrong**. A multi-route sweep (direct app-store search, community/press
coverage, a startup-funding search) surfaces a small but real and growing
category of purpose-built products. None of them do quantitative measurement
— all are photo-diary/timeline tools, not measurement compilers — which is
the actual, narrower gap worth stating precisely below.

### 1.1 TRACE ("Transition Recording And Community Engagement")

- Founded by trans activist Aydian Dowling; described in press coverage as
  photo-tracking plus HRT reminders plus anniversary tracking, built
  "owned and operated by transgender folks" [secondary-via-search, GCN,
  LGBTQ Center of the Cape Fear Coast, accessed 2026-08-28].
- **Live status is now ambiguous.** `thetrace.app` (the URL cited by its own
  press page) 301-redirects to an unrelated mahjong e-commerce storefront as
  of this pass [directly fetched, 2026-08-28] — a strong signal the product
  or its domain has lapsed, even though a `TR∆CE` app listing with a 2024
  version number (1.2.1) was still findable via search
  [secondary-via-search, tr-ce.updatestar.com]. UNVERIFIED whether the app
  itself is still distributed on either app store; the domain the company's
  own press kit points to is dead. This matters for the mandate's framing:
  the strongest-named prior art in this category may already be a kill-list
  entry, not a live competitor.
- No capture protocol, accuracy, or privacy-policy detail was recoverable
  this pass beyond "photo tracking" — the product never seems to have
  published anything past a marketing page.

### 1.2 Transcapsule

- Indiegogo-funded (met its $4,075 goal), explicitly framed as "the first
  all-in-one transgender transition tracking app," photo + journal entries,
  countdown to HRT/surgery dates [vendor, transcapsule.com, and press
  coverage, Portland Press Herald 2020-11-05, accessed 2026-08-28].
- **Status: stalled.** No public update since a 2022 developer post
  [secondary-via-search]. Treat as effectively dormant/vaporware for
  competitive-analysis purposes, not a shipping threat.
- Privacy framing is aspirational rather than technical: the vendor states
  users can opt in to share "anonymized" data with "vetted" health-research
  partners, but no technical description (on-device vs. server, retention,
  encryption) was found [vendor, marketing copy only — UNVERIFIED against an
  actual privacy policy document, which was not locatable this pass].

### 1.3 Hormone Helper — the one live, still-shipping, closest analogue

- Live on the App Store (id6517361645), single developer (John Patterson),
  privacy policy hosted at hormonehelperapp.com/privacy-policy [vendor,
  accessed 2026-08-28]. Feature set: HRT dose tracking, medication database,
  symptom tracker **with photo integration**, mood monitoring, milestone
  recording, and "a secure, private photo gallery for chronicling your
  transition journey" [vendor, App Store listing + mwm.ai app-index mirror].
- This is architecturally the closest thing to Miiskin's model applied to
  gender-affirming care: photo diary + symptom log, not automated
  measurement. No accuracy claim exists because it makes none — it is a
  logging tool, not a measurement tool, so REPEATABILITY and ACCURACY are
  both category errors to ask of it, not gaps.
- UNVERIFIED this pass: whether the "secure" photo gallery is on-device only
  or synced to a backend — the privacy-policy page was found via search but
  not directly fetched and read end-to-end.

### 1.4 The adjacent telehealth-platform layer (FOLX Health, Plume, GenderGP)

- FOLX Health (Boston; $59.4M total funding per Crunchbase-sourced coverage,
  seed round $4.4M from Define Ventures/Bessemer/Polaris) and Plume ($24M
  raised per TechCrunch coverage) are funded, operating gender-affirming
  telehealth clinics with companion community/logging apps (FOLX Community
  Platform on both app stores) [secondary-via-search, TechCrunch 2022-08-30,
  news.crunchbase.com, accessed 2026-08-28].
- No evidence found this pass that either platform's companion app does
  photo-based progress measurement — FOLX's app is framed as a peer-support
  community space, not a tracking tool [vendor, App Store description]. This
  is worth stating precisely: **well-funded clinical telehealth exists in
  this space; a funded, dedicated measurement product inside it does not**,
  as far as this sweep could find.

### 1.5 Verdict on the claimed gap

**Reworded finding, replacing the corpus's absolute claim:** dedicated
photo-*diary* apps for gender-affirming-care transition exist (Hormone
Helper, live; TRACE, likely dead; Transcapsule, dormant), confirming the
audit's own caution that a failed search is not evidence of absence. But
**a dedicated quantitative measurement product — one that registers a
specific facial or body region and reports a trend line, rather than just
storing timestamped photos in a gallery — was not found in this category by
any of the four routes searched** (app store, press/community coverage,
funded-startup search, general web search). That is a narrower, more
defensible gap claim than the corpus's original one, and it is the same
shape of gap Miiskin already demonstrated is fillable in dermatology: the
UX pattern (structured self-photography + comparison) is proven demand in
an adjacent vertical, and nobody has yet paired it with actual measurement
here.

---

## 2. Adjacent longitudinal-care categories named in the mandate

### 2.1 Post-surgical recovery tracking

Three distinct, live products, all clinician-in-the-loop rather than
consumer-only:

- **MyHealthPal** — used in an active study (`ctv.veeva.com/study/...`)
  where patients photograph a surgical wound daily for 14 days, then weekly
  for 4 months, with an AI program assisting remote clinician review
  [vendor/study description, accessed 2026-08-28]. This is architecturally
  a *protocol-ladder* almost identical to what the product mandate itself
  proposes (front-loaded daily capture tapering to periodic) — evidence the
  pattern is already in clinical use, not just a design idea.
- **Post Op** (App Store id1556105218) — patient check-ins, wound photo/video
  sharing, symptom tracking, secure clinician dashboard [vendor, accessed
  2026-08-28]. Cloud/clinician-facing by design; no on-device or
  privacy-preserving claim found.
- **mPOWEr** (Mobile Post-Operative Wound Evaluator) — academic/pilot
  project (mpowercare.org) framed explicitly around the gap between
  hospital discharge and follow-up appointment, phone-photo incision
  monitoring plus secure messaging to the surgical team [vendor/pilot
  description, accessed 2026-08-28]. REPEATABILITY: no published data found
  for any of the three.

### 2.2 Lymphoedema self-monitoring — the strongest accuracy story in this whole re-sweep

- **LymphaTech** — smartphone-based arm/limb volume measurement using a
  depth-camera-equipped phone (historically paired with a Bluetooth tape
  measure in earlier iterations); marketed at lymphatech.com. Independent,
  peer-reviewed validation exists and is unusually strong for a
  phone-camera-based product:
  - Roberts et al. (2020), *Physical Therapy* (Oxford Academic), n=66
    breast-cancer-rehabilitation patients: LymphaTech vs. perometer, **ICC
    ≥0.99 for both methods**; between-limb-volume-difference ICC = 0.97 for
    both, standard error of measurement 38.0–40.7 mL [paper,
    secondary-via-search summary of academic.oup.com/ptj/article/100/3/457,
    accessed 2026-08-28 — the primary PDF itself was not directly fetched
    this pass, so treat the exact numbers as high-confidence but not
    independently re-verified against the typeset article].
  - **This is a real, independently published, phone-camera repeatability
    number** — one of only a handful found across this entire two-pass
    survey (alongside Styku/Fit3D from the prior dossier) — and it is for a
    body-part-volume measurement task structurally close to several
    questions in our own corpus (limb swelling, asymmetry tracking).
  - LYMPH-V (a separate, newer research protocol) uses a wearable stretch-
    sensor bodysuit rather than a camera — not a competitor to our
    capture modality, but confirms the clinical demand is real enough to
    fund a second, hardware-based approach in parallel [study protocol,
    Nursing Practice Today, accessed 2026-08-28].
  - A companion bodysuit-plus-smartphone system reported **88.2 seconds**
    mean measurement time vs. **293.8 seconds** for manual tape measurement
    [paper, secondary-via-search, ScienceDirect/PubMed 41791111, accessed
    2026-08-28] — a concrete, sourced capture-friction number worth citing
    directly in our own friction-budget arguments.
- Kill-list note: **LymVol** and the generic "LymphaTech Lite" calculator
  on Google Play are *calculators*, not camera-measurement tools (you type
  in tape-measure numbers) — do not conflate with LymphaTech's actual
  imaging product when citing this category.

### 2.3 Scar tracking — a clinician tool nobody in the prior corpus named

- **ClinMAPS PRO** (App Store id1441481446) — bundles multiple validated
  scar-scoring instruments in one app: MAPS (Matching Assessment using
  Photographs with Scars), modified Vancouver Scar Scale, POSAS
  Observer/Patient v2.0, JSW Scar Scale [vendor, accessed 2026-08-28]. This
  is a **composite-instrument delivery app**, not a CV-measurement tool —
  it digitizes a clinician's photo-matching workflow rather than extracting
  a metric automatically.
- Independent validation exists specifically for the digitized MAPS module:
  Klotz et al., *Wound Repair and Regeneration* (2020), PMID 32347998, 44
  burn scars, convenience sample: **intra-rater reliability Cohen's κ =
  0.43–0.90** (moderate to almost-perfect agreement) [paper,
  secondary-via-search, accessed 2026-08-28]. The wide range (0.43 at the
  low end) is worth keeping rather than dropping — it is a genuine
  reliability weakness in the closest published clinical-app analogue to
  our own "track this exact patch of skin" flagship example, and a
  reminder that even a validated composite-photo-matching instrument can
  land at only moderate agreement in the hands of real raters.
- REPEATABILITY: only the intra-rater κ above; no ICC/TEM/SDD found; no
  inter-rater number was surfaced this pass (search returned an "excellent
  reliability... in the hands of an experienced rater" characterization
  without a number attached [vendor/secondary, unquantified]).

### 2.4 Paediatric growth — a live, pharma-funded, photo-based measurement product with an actual accuracy study (not just a photo diary)

This is the single most important new finding in this section, because
unlike everything in §1–2.3 it is a **measurement** product, not a diary,
and it has a **named validation study with a number**, which is exactly
the evidentiary bar the rest of this survey struggles to clear.

- **Growth Journey** (Novo Nordisk India Private Limited) — capture
  protocol: "take a picture of the child next to an adult of a known
  height"; the app "automatically measures your child's height" using the
  known-height adult as an **in-frame reference object** [vendor, directly
  fetched novonordisk.co.in/patient-education/growth-journey.html,
  accessed 2026-08-28]. This is a clean, independent, real-world instance
  of exactly the "cancel the nuisance against an in-frame reference"
  principle the corpus already identified as a five-field convergence
  (§2.1 of the synthesis) — a pharma company shipped it as a consumer
  feature, unprompted by our own research.
- **Independent validation reported via press coverage** (not yet directly
  read as a paper this pass): University Malaya Medical Centre researchers,
  led by Assoc. Prof. Dr. Muhammad Yazid Jalaludin, ran a 3-month validation
  across Apple and Android phones and reported **"average accuracy of 98%"**
  [secondary-via-search, Malaysian Paediatric Association coverage,
  mpaeds.my, accessed 2026-08-28 — no denominator, no error metric (MAE?
  % within X cm?), no CI, and no peer-reviewed citation was locatable this
  pass; tag this explicitly as `[vendor-adjacent claim, unquantified,
  UNVERIFIED]` despite the professional-association endorsement, because
  "98% accuracy" with no stated task is exactly the unfalsifiable-number
  pattern already flagged for Haut.AI in the prior dossier].
- **A separate, better-evidenced academic line exists in the same niche**
  and should be treated as the stronger citation going forward:
  - "A Digital Health Solution for Child Growth Monitoring at Home: Testing
    the Accuracy of a Novel 'GrowthMonitor' Smartphone Application to
    Detect Abnormal Height and Body Mass Indices," PMC10759636 [paper,
    accessed 2026-08-28 via search summary; the PMC full text was
    cookie-walled on direct fetch this pass, so exact MAE/sensitivity
    numbers are UNVERIFIED and flagged for a follow-up fetch with cookies
    enabled or via Europe PMC REST].
  - "Accuracy of a smartphone-based 3D imaging tool for height measurement
    and stunting detection among children 24–59 months of age in Nepal: a
    validation study," ScienceDirect S2772368226000594 [paper, accessed
    2026-08-28, abstract-level only this pass] — a genuine
    low-resource-setting field validation of phone-based child
    anthropometry against a public-health-relevant outcome (stunting
    detection), which is a much higher evidentiary bar than a marketing
    "98% accuracy" line. **Follow-up priority**: pull both papers' full
    text; this pediatric-growth sub-niche is the best-evidenced
    "photograph a person next to a reference object, extract a length"
    product category found across either research pass, and our own
    capture-geometry dossier should be citing it, not just anthropometric
    literature.
- REPEATABILITY: not found for any of the three products in this
  sub-section — consistent with the pattern established across the whole
  survey, but worth stating precisely rather than assumed, because the
  accuracy evidence here is unusually good relative to peers.

---

## 3. Wound photogrammetry — build-vs-buy commercial facts

The prior dossier named eKare inSight, Swift Medical, Tissue Analytics (Net
Health), ARANZ Silhouette, and imitoMeasure as the closest shipped, regulated
prior art but recorded no commercial terms. This section fills that in.
**Headline finding: every vendor in this category is architecturally
cloud/EHR-integration-first, confirming the corpus's belief that every
published number in this industry came from a cloud pipeline — with one
partial exception (ARANZ, below) that is worth flagging precisely rather
than lumping in.**

### 3.1 eKare inSight

- **Cloud-only, confirmed by direct fetch.** eKare's own API page states
  APIs are "hosted and managed in a secure cloud environment" [vendor,
  directly fetched ekare.ai/3d-wound-measurement-app-api/, 2026-08-28].
- SDK/API: exists, REST-based, with named pre-built integrations to Epic,
  Cerner, and Medidata Rave (the last being directly relevant — eKare is
  already plumbed into a clinical-trial data platform) [vendor, directly
  fetched]. **No public pricing, no white-label program, and no
  accuracy/repeatability figures were stated on the fetched pages** —
  all three are UNVERIFIED and would require direct sales contact.
- Regulatory: vendor markets it as "CE marked and FDA registered"
  [secondary-via-search, apps.apple.com listing text] — note "FDA
  registered" is not the same claim as "FDA cleared"; this is consistent
  with the corpus's own prior finding (§2.8/§3.9 of the synthesis) that
  eKare appears only in FDA Class I registration listings, not a 510(k)
  database entry. No specific wound-type indication was stated on any page
  fetched this pass.
- ACCURACY: the previously-established eKare intra-rater ICC = 0.997 figure
  (already in the corpus, §3.4 of the synthesis) is the only number on
  record; this pass adds no new eKare accuracy data, only the commercial
  terms above.

### 3.2 Swift Medical (Swift Skin & Wound)

- Independent accuracy/repeatability is the strongest of any vendor in this
  section: **inter-rater ICC = 0.97–1.00** across raters of varying training
  levels, vs. **ICC = 0.92–0.97** for the traditional ruler method,
  published in *PLoS ONE* (2017) [paper, PMC5560698, accessed 2026-08-28].
  This is a genuinely independent, peer-reviewed, head-to-head comparison —
  one of the few in the entire wound category with the method AND the
  comparator both reported cleanly.
- Hardware note: Swift HealX is described as an **FDA-registered adhesive
  fiducial marker** used to calibrate wound images for size, color, and
  lighting [vendor, secondary-via-search, accessed 2026-08-28] — again,
  registered, not cleared, and again the vendor's own material blurs the
  distinction. This is the second independent instance (after eKare) of the
  same registered-vs-cleared conflation in this exact product category — a
  pattern worth calling out on its own, not just per-vendor.
- Commercial scale: "used by over 3,500 healthcare organizations," "600,000+
  wound care evaluations in a month by 21,000+ clinicians" as of 2024
  [vendor, secondary-via-search, swiftmedical.com press material, accessed
  2026-08-28] — this is a mature, high-volume enterprise product, not an
  early-stage one.
- SDK/API/white-label: Swift integrates via FHIR into major EHR/home-health
  platforms (Homecare Homebase, named as an "exclusively preferred" wound
  partner; Wound Care Advantage) [vendor, secondary-via-search, accessed
  2026-08-28], confirming an EHR-partnership go-to-market rather than a
  developer-self-serve API. **No public per-seat or per-scan pricing, and
  no white-label program, were found** — UNVERIFIED, sales-gated.
- Cloud-only: strongly implied by the EHR/FHIR integration architecture but
  not stated in as explicit a sentence as eKare's; treat as UNVERIFIED-but-
  likely rather than confirmed.

### 3.3 Tissue Analytics (Net Health)

- Regulatory status is more nuanced than a binary "Class I" reading: Net
  Health announced **FDA Breakthrough Device Status** for Tissue Analytics
  in 2022 [vendor press release, secondary-via-search, accessed
  2026-08-28]. Breakthrough Device Status is an *expedited-review pathway
  designation*, not a clearance or approval — it does not itself mean the
  product has cleared 510(k) or De Novo review. This is worth stating
  precisely because vendor press coverage repeatedly frames "Breakthrough
  Device Status" adjacent to "an EHR first" language in a way that could be
  misread as a clearance announcement; it is not one.
- Accuracy claim: "less than a 5% error rate," explicitly framed as better
  than a wound ruler [vendor, secondary-via-search, nethealth.com, accessed
  2026-08-28] — no protocol, reference standard, or sample size disclosed;
  treat as an unverifiable marketing number in the same category as the
  Bodygram/3DLOOK figures already flagged in the prior dossier.
- A newer artifact surfaced this pass and worth a dedicated follow-up read:
  "A Mobile AI-enhanced Platform for Standardized Wound Assessment and
  Clinical Decision Support," medRxiv preprint, 2026-01-22
  (medrxiv.org/content/10.64898/2026.01.22.26344407) [paper, preprint,
  accessed 2026-08-28, abstract/title only this pass] — appears to describe
  a mobile-first (rather than pure-EHR-backend) wound platform; UNVERIFIED
  whether this is Net Health's own research output or an independent group,
  and whether it reports the missing repeatability numbers. Flagged as the
  single highest-value unread document in this section.

### 3.4 ARANZ Silhouette — the one vendor with a genuinely offline mode

- **This partially contradicts the corpus's blanket claim that "every
  published number in this industry came from a cloud pipeline."** ARANZ's
  own homepage (directly fetched) advertises **SilhouetteMobile**, an iOS
  app explicitly built "for offline imaging and charting," and
  **SilhouetteConnect**, Windows desktop software that performs "wound
  assessment... while offline" [vendor, directly fetched aranzmedical.com,
  2026-08-28]. Data ultimately syncs to a "secure, centralized database"
  when connectivity is available, so this is *offline-capable*, not
  *no-egress* in our product's sense — but it is architecturally distinct
  from eKare's stated cloud-only design, and the distinction should not be
  flattened.
- Accuracy/repeatability is the best-documented single dataset found in
  this whole wound section, from ARANZ's own study page (directly fetched):
  on four physical wound models (flat disk, limb cylinder, concave pressure-
  ulcer hemisphere, convex heel-wound hemisphere), three raters × five
  repeats each:
  - **Area**: bias 0.3%, intra-/inter-rater CV <1%, 95% CI ±2%.
  - **Perimeter**: bias 0.01%, max error 1%, intra-/inter-rater CV <1%,
    95% CI ±1%.
  - **Depth**: bias 4%, max error 12% (≈1.7 mm absolute), intra-/inter-rater
    CV <2%, 95% CI ±5%.
  - **Volume**: bias −2.5%, intra-/inter-rater CV 1.4%, 95% CI ±5%.
  - One rater received only five minutes of training and still achieved
    comparable results to two experienced raters [vendor study,
    aranzmedical.com/wound-measurement-accuracy-study/, directly fetched,
    2026-08-28].
  - **Read this with the same caution the corpus applied to Fit3D/Styku**:
    it is a vendor-hosted study on physical phantoms (not living wounds on
    human skin, not a longitudinal cohort), so it establishes device
    measurement precision under ideal geometric conditions, not clinical
    longitudinal sensitivity. Depth is the clear weak point (12% max
    error vs. ≤2% for area/perimeter), consistent with the general
    pattern (already noted for other vendors in the prior dossier) that
    depth/volume degrades faster than 2D area/perimeter in every optical
    wound-measurement system surveyed across both passes.
  - This is also corroborated independently: a 2024 clinical-setting study
    of diabetic foot ulcers (SAGE Open/PMC11089882) found "inter- and
    intra-rater variability... less than 1% for area and perimeter, and
    less than 2% for average depth and volume" with "depth measurement...
    a potential limitation" needing probe-test confirmation [paper,
    secondary-via-search, accessed 2026-08-28] — an independent clinical
    replication of the vendor's own phantom-study pattern, which is a
    genuinely rare thing to find in this survey.
- No SDK/API, white-label program, or public pricing was found on the
  fetched homepage; UNVERIFIED, likely sales-gated like the other vendors.

### 3.5 imitoMeasure → WoundGenius

- **Product-line churn discovered this pass**: imitoMeasure, the specific
  named product in the mandate, "has been replaced by WoundGenius"
  [secondary-via-search, imito.io, accessed 2026-08-28]. Any build-vs-buy
  evaluation should target WoundGenius as the live product, not
  imitoMeasure, which appears to be end-of-life. imito AG's product family
  now spans WoundGenius (measurement), imitoWound (full documentation
  workflow), and a wound-segmentation research effort trained on "4,000
  wounds" (Stefanelli et al., referenced on imito's own research-papers
  blog) [vendor, secondary-via-search, accessed 2026-08-28 — the underlying
  paper itself was not pulled this pass].
- Accuracy (for the legacy imitoMeasure product, the only one with
  published numbers): ICC vs. ImageJ = 0.978 (single measure) / 0.989
  (averaged); experimental error ~5% for width/length, up to 10% for
  surface area; CV <5% [paper, secondary-via-search summarizing
  ScienceDirect S2468428721000320 / PMC8095078, accessed 2026-08-28]. A
  simple-ruler comparator in the same source "highly overestimates the
  surface, sometimes up to 40%" [same source] — a useful, concrete number
  for arguing against naive manual measurement as a fallback method
  anywhere in our own product's UX.
- On-device vs. cloud: **not determinable this pass for either
  imitoMeasure or WoundGenius** — neither the product pages nor the
  comparison blog post stated an architecture. UNVERIFIED, flagged for
  follow-up (a mobile-app teardown or direct vendor question would settle
  it faster than further search).
- Regulatory: "MDR & FDA Statement" appears in the site footer but no
  specific clearance number, class, or indication was extractable
  [vendor, directly fetched, 2026-08-28] — treat as UNVERIFIED, not as
  "CE marked," despite that being the mandate's assumption going in.

### 3.6 Cross-vendor synthesis: build-vs-buy verdict

- **None of the five vendors publishes a public SDK price list, and none
  disclosed a white-label program on the pages reachable without a sales
  contact.** This makes a firm build-vs-buy dollar comparison impossible
  from open sources; the honest state of the evidence is "all five are
  enterprise/EHR-sales-motion businesses, not developer-self-serve
  platforms," which is itself the actionable finding — a partnership
  conversation, not an API-key signup, is the realistic acquisition path
  for any of them.
- **The cloud-only claim from the corpus survives for eKare and (very
  likely, architecturally) Swift and Tissue Analytics, but does NOT
  cleanly survive for ARANZ**, which ships genuine offline capture/
  charting modes even though it still centralizes data on reconnect. This
  is a real, if partial, counterexample the corpus should carry forward
  rather than treating the "cloud pipeline" finding as absolute.
- **Depth/volume is the universal weak point** across every vendor with
  disclosed numbers (ARANZ's own 4%/12% bias/max-error vs. <1% for
  area/perimeter; the independent DFU replication finding the same
  pattern) — this is now confirmed by two independent sources in the
  wound category specifically, reinforcing (not just repeating) the
  broader corpus finding that 2D/2.5D metrics are more tractable than 3D
  ones (§3.5 of the synthesis).
- **Registered vs. cleared conflation is now a two-vendor pattern**
  (eKare, Swift), both using "FDA registered" in marketing copy in a way
  that could mislead a reader into assuming clearance. Worth stating as
  its own finding rather than a per-vendor footnote: **read every "FDA
  registered" wound-tech claim as "listed," not "cleared," until a
  510(k)/De Novo number is independently confirmed.**

---

## 4. The 2026 mobile facial capture validation study, and its neighbours

### 4.1 The study itself — partially re-confirmed, partially still unread

- Caiazza D, Kreutzkamp S. "Capturing Optimal Mobile 2D Facial Images in
  Remote Aesthetics Medicine Clinical Trials: Technical Considerations for
  Facial Severity Analysis." *JMIR Formative Research* 2026;10:e64764.
  PMID 41604623. [paper, confirmed to exist and correctly cited via
  WebSearch cross-reference against formative.jmir.org, PMC12851522, and
  DeepDyve mirrors, accessed 2026-08-28.]
- **Direct full-text retrieval failed on every route tried this pass**:
  `formative.jmir.org/2026/1/e64764` returned an empty content body on
  fetch; `pmc.ncbi.nlm.nih.gov/articles/PMC12851522/` and its `.gov`
  mirror both returned a cookie-consent wall instead of article text; the
  Europe PMC REST API returned **zero hits** for this exact PMID (a
  discovery-route failure, not evidence the paper doesn't exist — the
  corpus's own synthesis pass DID retrieve an abstract-level summary from
  Europe PMC for this same PMID, so the API's indexing may be
  intermittent or query-sensitive rather than permanently empty).
  Semantic Scholar's search page also failed to surface the abstract text
  on fetch (page shell only).
- **What is confirmed, carried forward from the corpus's own §5.7
  (already established, not re-derived) plus this pass's cross-referencing
  of the same PMID across four independent mirror listings**: the study
  built a mobile app (the "Allergan Aesthetic," an AbbVie/Allergan
  Aesthetics product) that auto-captures facial images while directing
  participants on distance, head position, and expression, benchmarked
  against Canfield VISIA-CR using BRISQUE (Blind/Referenceless Image
  Spatial Quality Evaluator) scoring, with clinician live-vs-photo-review
  ICCs reported as "substantial (0.61–0.80) to almost perfect
  (0.81–1.00)" for lateral canthal line and forehead line severity
  ratings [paper, as summarized in the corpus's own §5.7 citation chain —
  this pass could not independently re-verify the exact numbers against
  primary text and explicitly does not claim to have done so].
  **Action item, not a finding**: a follow-up pass with cookie-enabled
  fetch or a PMC full-text XML API call is needed before this number is
  used as load-bearing evidence anywhere in the product design.
- **New fact this pass**: the underlying capture technology is patented.
  US patents assigned to the same "Healthy-Selfie™" program were located
  and their claims summarized (not independently read in full):
  - US 12,014,500 and US 11,308,618 — AR-guided remote medical imaging
    using a conventional smartphone or AR eyewear, where on-screen AR
    guidance (or voice commands, in one embodiment) directs the patient
    to move the device through multiple distances/angles around a
    "wound, injury, lesion, or abnormality," which are then integrated
    into a 3D composite [patent, uspto.gov direct PDF links, accessed
    2026-08-28, claims not read in full — title and abstract-level only].
  - US 11,176,669 — a two-device (or device + AR) variant of the same
    remote-imaging system [patent, same source, same caveat].
  - This is directly relevant to the corpus's own still-open patent
    freedom-to-operate gap (§4/§7 of the synthesis names ARANZ, Canfield,
    Dental Monitoring, and two skin-strain patents as unread) — add
    AbbVie/Allergan's Healthy-Selfie family to that unread list. **A
    phone-guided, multi-angle, AR-directed capture protocol for tracking a
    body-surface target over time is patent-claimed territory that at
    least one deep-pocketed pharma-adjacent player already occupies**;
    this needs a real freedom-to-operate read before our own capture-
    guidance UX is finalized, not just a note that it exists.

### 4.2 The neighbouring industry: imaging CROs and remote clinical-trial photography

The mandate's instinct was correct: this is a real, mature, adjacent
industry that validates phone/controlled-camera capture against clinical
reference instruments for regulatory purposes, and it was essentially
absent from both prior research waves.

- **QuantifiCare** — describes itself as an imaging CRO, offering
  "end-to-end" 2D/3D photography management across Phase I–IV multicentre
  trials: study setup, dedicated hardware (LifeViz Mini Pro/Micro/Infinity
  Pro/Body camera systems), web-based image management portals, image
  analysis, and independent blinded panel review [vendor, directly fetched
  quantificare.com/clinical-trials-photography/, 2026-08-28]. Also
  explicitly building "mobile imaging solutions" for **decentralized and
  multicentre trials**, i.e., moving from dedicated clinic hardware toward
  patient-operated capture — the exact transition our product is betting
  the whole market has to make. No quantified accuracy/validation figures
  were disclosed on the fetched page; UNVERIFIED pending a methodology
  paper or white paper pull.
- **Clario** (formerly ERT/Bioclinica/CRF Health lineage — the named
  incumbent the mandate flagged) — offers dermatology-specific clinical
  outcome assessment (COA) tooling with "automatic scoring for
  clinician-reported outcomes like PASI, EASI, IGA, and SCORAD," explicitly
  positioned to "reduce inter- and intra-rater variability," plus a
  photo-and-audio remote-endpoint capture product letting patients
  participate "from anywhere using smartphones or tablets" and a
  cloud-based Image Viewer for near-real-time sponsor/CRO access
  [vendor, secondary-via-search, clario.com/therapeutic-areas/dermatology/
  and clario.com/about/newsroom, accessed 2026-08-28]. This is a direct,
  named confirmation that the exact composite-instrument list already
  identified in the corpus (POSAS, Vancouver, PASI/EASI/SCORAD — §2.7 of
  the synthesis) is not just an academic taxonomy but a live commercial
  product line, sold to pharma sponsors specifically to fix rater
  variability.
- **Medidata** — publishes patient-facing guidance content on aligning
  "clinical trial imaging with patient expectations" [vendor blog,
  secondary-via-search, medidata.com, accessed 2026-08-28] and is
  independently confirmed as an eKare integration partner (§3.1 above,
  "pre-built integrations... Medidata Rave") — meaning eKare's wound tech
  is already plumbed into the same clinical-trial-data ecosystem as the
  facial-imaging CROs, a connective finding neither prior pass surfaced.
- **Keosys** — publishes on "photography as imaging in dermato-oncology
  clinical trials," a third named CRO in the same space
  [secondary-via-search, blog.keosys.com, accessed 2026-08-28; content not
  independently read this pass].
- **International Skin Imaging Collaboration (ISIC) standards** — consensus
  imaging guidelines surfaced in this sweep (broad-spectrum lighting,
  neutral solid background, both close-up and global marked/unmarked
  shots) [secondary-via-search, accessed 2026-08-28] are a named,
  citable, existing standards body for exactly the capture-protocol
  standardization question our product has to solve for itself — worth a
  direct read of the published ISIC guideline document as a follow-up,
  rather than re-inventing photographic standardization from first
  principles.
- **A corroborating academic finding, already partly in the corpus but
  worth restating with its exact source**: "Standardising and Assessing
  Digital Images for Use in Clinical Trials: A Practical, Reproducible
  Method That Blinds the Assessor to Treatment Allocation," PMC4222834
  [paper, accessed 2026-08-28, abstract-level] — an existing, peer-reviewed
  methodology for exactly the "how do you standardize + blind clinical
  trial photography" problem, predating the current CRO industry by
  years; a genuine candidate primary source for our own capture-protocol
  design rather than another marketing page.

### 4.3 What this means for the product

The imaging-CRO industry is direct, funded, regulatory-grade proof that
**pharma companies already pay real money to solve "does a phone photo
agree with a clinical instrument" for exactly our use case** (remote,
patient-operated, longitudinal, compared against a studio reference). Two
consequences follow directly:
1. Their published/patented capture-guidance methods (AR angle-guidance,
   BRISQUE-style objective quality gating, blinded-assessment protocols)
   are mineable prior art for our own quality-gating and registration
   layers, not just competitive intelligence — several of these are
   exactly the mechanisms the corpus's own §2.4 quality-gating convergence
   already calls for, independently confirmed by a fourth
   (pharma-clinical-trials) vertical.
2. None of the CRO material found this pass discloses an **on-device**
   architecture — Clario's Image Viewer is explicitly cloud-based, and
   QuantifiCare's model is CRO-managed image handling by design. The
   no-egress architecture remains a genuine, unclaimed differentiator
   against this entire adjacent industry too, not just against the
   consumer body/skin-scanning vendors already catalogued.

---

## 5. Broadening pass — new categories

### 5.1 AI dermatology triage apps

- **Google's "DermAssist"** (previewed 2021, still described as CE-marked
  Class I in the EU, not US-available, as of the most recent material
  found this pass, dated 2026-01-07) [secondary-via-search, accessed
  2026-08-28] — three-photo upload (skin/hair/nail), matches against a
  288-condition knowledge base, dermatologist-reviewed reference info per
  match [vendor, secondary-via-search]. No accuracy/repeatability number
  was found for the current version this pass — UNVERIFIED whether the
  academic validation cited at its 2021 preview still describes the
  shipping product.
- **SkinAI** (Google Play) — 60+/62+ conditions identified from a single
  photo, "trained using tens of thousands of medically annotated
  dermatological images" [vendor, secondary-via-search, accessed
  2026-08-28]. No independent accuracy validation found.
- Consistent with the prior dossier's cross-cutting finding for the four
  B2B skin-analysis SDKs: **no independent, peer-reviewed head-to-head of
  any consumer dermatology-triage app against dermatologist grading was
  found for any product named in this sub-section.** REPEATABILITY: no
  published data found for any of them.

### 5.2 "Face age" / longevity-appearance products — genuinely well-evidenced on one axis, silent on the axis we need

- **FaceAge** (Mass General Brigham research group) — the strongest
  peer-reviewed evidence base found anywhere in this entire two-pass
  survey for a face-photo-derived metric: trained on 58,851 presumed-
  healthy adults aged 60+ (56,304 from IMDb-Wiki, 2,547 from UTKFace),
  clinical-utility cohort of 6,196 cancer patients across MAASTRO/Harvard
  Thoracic/Harvard Palliative sites, **mean absolute error 4.09 years**
  for the 60+ range, published in *The Lancet Digital Health* (2025)
  [paper, secondary-via-search summary of
  thelancet.com/journals/landig/article/PIIS2589-7500(25)00042-1 — direct
  fetch returned HTTP 403 this pass, so exact-figure re-verification is
  still pending; treat the MAE number as high-confidence-but-not-
  primary-source-confirmed]. Cancer patients' predicted FaceAge averaged
  ~5 years older than chronological age, and higher FaceAge independently
  predicted worse survival [paper, same source]. **REPEATABILITY: no
  test-retest or same-day-rescan reliability data was found or referenced
  anywhere in the coverage surfaced this pass** — for a metric explicitly
  proposed for clinical prognostic use, this is the same "accuracy
  without repeatability" gap that defines almost every other product in
  this survey, just with unusually strong accuracy evidence attached.
- **NOVOS FaceAge** — a *separate*, consumer-facing product using the same
  brand name but built by a longevity-supplement company (Novos Labs),
  not Mass General Brigham; free single-selfie test, no account required,
  results gated behind a newsletter signup [vendor, secondary-via-search,
  novoslabs.com, accessed 2026-08-28]. **Naming collision risk**: anyone
  citing "FaceAge" without specifying which product must disambiguate the
  peer-reviewed research tool from the commercial wellness product — they
  are not the same accuracy claim, and conflating them would misattribute
  the Lancet paper's rigor to the consumer app or vice versa.
- **SnapSleep** and **Selfwise** — daily-selfie "recovery score" /
  "wellness/face age/sleep/energy" apps inferring sleep and fatigue state
  from facial features (under-eye puffiness, skin tone) [vendor,
  secondary-via-search, accessed 2026-08-28]. **SnapSleep's privacy claim
  is the most directly relevant finding of this subsection to our own
  architecture**: its App Store material states "all facial analysis runs
  entirely on your device and your selfies are never uploaded, stored on
  servers, or shared with anyone" [vendor, secondary-via-search, accessed
  2026-08-28 — this pass located and quotes the marketing claim but did
  not independently verify it against a network-traffic capture or the
  app's actual binary, which is exactly the verification gap the
  corpus's own privacy persona already warned about for "on-device" SDK
  claims in general (§3.7 of the synthesis)]. If true, SnapSleep would be
  the **only other consumer product found across either research pass
  that claims genuine on-device-only processing for a longitudinal
  appearance metric** — making it the single most important product to
  independently verify (via a real network audit, not marketing copy)
  before citing it as a peer or a counter-example.
- **ResMed SelfieScreener** — selfie-based visual-feature screening for
  sleep-apnea risk association, explicitly disclaimed as "not a medical
  device" and not diagnostic [vendor, secondary-via-search, resmed.com,
  accessed 2026-08-28] — a regulated-adjacent player deliberately staying
  out of the diagnostic-claim danger zone, a useful precedent for how our
  own aesthetics-cluster "no-number mode" (already specified in the
  corpus's §3.8) might be messaged to users.

### 5.3 Sports-physique assessment apps (AI "rate my physique")

- A cluster of near-identical single-photo-to-score apps surfaced this
  pass, none previously catalogued: **LeanLens**, **HyperBody**,
  **Aesthetics AI**, **GainFrame's "Rate My Physique,"** **PoseScore**
  (also branded as a "Physique Vision API"), and **PumpGuide** (12+
  classic bodybuilding poses, per-muscle-group scoring, "competition
  readiness" scoring) [vendor, secondary-via-search, accessed 2026-08-28].
  All follow the same shape: 1–5 uploaded photos, an LLM/CV-scored
  1–100 rating per body region plus overall symmetry/proportion/body-fat
  estimate, no stated accuracy methodology, no repeatability claim, and
  (per a third-party comparison article, "5 AI Physique Rating Apps
  Tested," gainframe.app/blog) an explicit acknowledgment in that industry
  itself that most of these are "toy scorers" rather than rigorous
  assessment tools [secondary/blog-tier, self-interested source (a
  competitor's own comparison blog), flagged accordingly].
- **PoseScore's "Physique Vision API"** framing is worth noting distinctly:
  it is the only one of the six explicitly marketed as a developer-facing
  API rather than a pure consumer app [vendor, secondary-via-search,
  posescore.com, accessed 2026-08-28] — a potential SDK-comparison point
  if we ever needed a physique/symmetry-scoring primitive, though no
  pricing or accuracy data was found.
- REPEATABILITY and ACCURACY: no published data found for any of the six.
  This entire sub-market behaves exactly like the four B2B skin-analysis
  SDKs the prior dossier already flagged — a real commercial category with
  zero disclosed scientific validation for a "track this over time"
  value proposition.

### 5.4 Bruise/injury documentation, including forensic and domestic-violence-specific tools

- **EAS-ID** (Evidence-based AI Software for Injury Detection), George
  Mason University (Scafide, Wojtusiak, Lattanzi), Phase 1 prototype
  complete as of the coverage found this pass, backed by a $5.3M
  additional donor commitment [vendor/academic project, secondary-via-
  search, gmu.edu, accessed 2026-08-28]. Technically distinctive:
  combines **alternate light source (ALS) imaging at 415–540nm** with deep
  learning to detect bruises **across all skin tones** — directly
  addressing a well-known clinical-forensic failure mode (bruise
  under-detection on darker skin under white light) that nothing else in
  this entire two-pass survey has touched. Real-time capture guidance is
  explicitly framed as "similar to mobile check-deposit apps," auto-
  detecting and framing the injury area. **No privacy/on-device
  architecture detail was found this pass** — UNVERIFIED, and given the
  evidentiary/legal use case, this is a genuinely important open question
  (chain-of-custody and cloud-storage requirements for forensic evidence
  cut in the opposite direction from our own no-egress default, which is
  a real product-shape tension worth flagging rather than assuming away).
- **Kulpa** — a UK police-partnered digital-evidence app (photos, video,
  CCTV/doorbell footage, audio, documents), explicitly used in domestic-
  abuse safeguarding contexts (Welwyn and Hatfield unit; Jersey's police
  service; the Metropolitan Police is evaluating it as of November 2025
  coverage) [vendor/press, secondary-via-search, accessed 2026-08-28].
  Architecture is the **opposite** of ours by design: evidence is
  deliberately uploaded to Kulpa's cloud specifically so it survives
  even if the app or phone is deleted, with metadata capture for legal
  chain-of-custody/court-admissibility [vendor, secondary-via-search].
  This is not a competitor to our measurement thesis at all — it is a
  legal-evidence-custody product — but it is the clearest concrete
  example found in either pass of a real product category where
  **cloud persistence is the safety feature, not the risk**, a genuine
  counter-case to keep in mind before ever assuming no-egress is
  universally the right default across every target the compiler might
  someday address.
- No dedicated *measurement* (e.g., bruise size/color progression over
  time) consumer app distinct from EAS-ID was found; this remains a
  clinical/forensic research-stage niche, not a shipping consumer
  competitor.

### 5.5 Veterinary body-condition scoring

- **Dr. Meow** — single-photo AI reading five dimensions (coat condition,
  body condition on the standard 1–9 veterinary BCS scale, eye clarity,
  mood/posture, overall wellness score) [vendor, secondary-via-search,
  drmeow.org, accessed 2026-08-28].
- **Yipara** (separate Dog BCS and Cat BCS tools) — side + top-down photo
  pairs, explicit 1–9 BCS scale output, framed as "educational" pattern
  assessment rather than diagnostic, with diet/exercise guidance attached
  [vendor, secondary-via-search, yipara.com, accessed 2026-08-28]. The
  **two-photo (side + top-down) protocol** is worth noting as a
  deliberately-chosen minimal-view-count design for a body-shape
  assessment task — directly comparable to Bodygram/3DLOOK's two-photo
  human-body protocol already catalogued, and a small piece of evidence
  that two complementary views is a converging industry norm for
  body-shape-from-photo tasks generally, not just a human-anthropometry
  choice.
- **Purina Institute's "3D Body Condition Score Tool"** — a professional/
  veterinary-facing tool distinct from the consumer apps above [vendor,
  secondary-via-search, purinainstitute.com, accessed 2026-08-28; not
  independently examined for methodology this pass].
- REPEATABILITY and independent accuracy: no published data found for any
  of the three. Given that veterinary BCS itself is a well-established,
  validated 1–9 clinical ordinal scale (unlike most human "wellness
  scores" in this survey), the interesting open question — not answered
  by anything found this pass — is whether any of these apps has been
  validated against a veterinarian's own BCS scoring, which would be a
  directly relevant repeatability-of-an-ordinal-instrument precedent for
  our own compiler's proposed ordinal output type (already identified as
  a gap in the corpus's §2.7).

### 5.6 Progress-photo alignment apps — the closest UX peers to our registration problem, still with zero measurement

- **Fitness Camera**, **EZ Progress** — both overlay the previous session's
  photo as a live, semi-transparent "ghost" guide on the camera viewfinder
  and use pose detection to trigger the shutter automatically once the
  user's skeleton matches the prior pose [vendor, secondary-via-search,
  fitnesscamera.app and App Store listing, accessed 2026-08-28]. This is
  architecturally the single closest thing found in this entire two-pass
  survey to "computational rephotography viewpoint guidance," already
  named as a compensating mechanism in the corpus's own §3.1 — it exists,
  shipped, in a consumer fitness app, and does the alignment step but
  **stops there**: neither app extracts or reports a quantitative trend
  from the aligned photos, they are pure visual-comparison tools.
- **PoseAlign**, **APECS**, **BODY Alignment**, **UPosture** — posture-
  specific analysis apps computing named clinical(-adjacent) indices:
  APECS explicitly implements ATSI/POTSI (Anterior/Posterior Trunk
  Symmetry Index) from front/back/side photos [vendor, secondary-via-
  search, accessed 2026-08-28]; PoseAlign claims single-photo detection
  of "hunch, scoliosis, shoulder imbalance, and pelvic tilt"; BODY
  Alignment scores overall tilt/misalignment out of 100 points. None of
  these disclose an accuracy or repeatability study in the material
  surfaced this pass — same pattern as everywhere else in this survey,
  but worth flagging that ATSI/POTSI are real, named, clinically-used
  scoliosis-screening indices (not invented app marketing), so a vendor
  claiming to compute them is at least borrowing a validated instrument
  rather than inventing a proprietary score — an important distinction
  the corpus's own §2.7 (composite instruments) framework already gives
  us the vocabulary to make.

### 5.7 Quantified-self hardware, 2026 state

- **Withings Body Scan 2** — positioned as a "home longevity station,"
  eight-electrode segmental bioimpedance (legs/trunk/arms separately),
  baroreflex/nervous-system measurement, 15-second ECG via handlebar,
  60+ biomarkers in ~90 seconds [vendor, secondary-via-search, accessed
  2026-08-28]. **Cloud-first, confirmed**: uploads to Withings' cloud over
  Wi-Fi immediately after each scan; data encrypted at rest and
  ISO 27001/27701/HDS-compliant, but explicitly NOT on-device-only — the
  privacy policy describes consent flows for research-program
  participation, third-party app data sync, and "AI algorithms," i.e., a
  standard cloud-health-platform model, not a no-egress one [vendor,
  secondary-via-search, withings.com/us/en/data-security and privacy
  policy, accessed 2026-08-28].
- **Hume Pod** — eight-frequency-sensor platform-plus-handle BIA scanning
  torso/arms/legs separately, vendor-claimed accuracy "up to 98 percent"
  [vendor, secondary-via-search, accessed 2026-08-28 — unfalsifiable as
  stated, same pattern flagged repeatedly throughout this survey; no
  task, ground truth, or CI given].
- **Garmin Index S2** — BIA smart scale, notable mainly for ecosystem
  integration (auto-syncs into Garmin Connect alongside training/sleep/
  stress data) rather than any measurement novelty [vendor, secondary-
  via-search, accessed 2026-08-28].
- No new home 3D-optical body scanner (i.e., a Naked-Labs-class product)
  was found to have launched or survived since the prior dossier's
  research; the category remains defined by BIA-scale hardware, not
  camera-based scanning, reinforcing the prior dossier's own conclusion
  (§3.6, Naked Labs kill-list entry) that dedicated home optical-scanning
  hardware is a commercially difficult category relative to the phone
  already in every user's pocket.

---

## 6. Updated saturation call

Combining this pass with the prior dossier: **vendors/competitors moves from
Low-Medium back to Medium, not to High.** The specific gaps that justified
the downgrade are addressed (gender-affirming-care category mapped via
multiple routes rather than one failed search; the VISIA-CR validation
study identified, cross-referenced across four mirrors, and its patent and
CRO-industry neighbourhood opened up; wound-vendor commercial terms
substantially filled in). It does not reach High because: (a) the JMIR
paper's exact numbers are still not primary-source-confirmed after two
independent attempts across two passes, and that specific paper is the
highest-value single unread document named twice now; (b) three vendor
SDK/API price sheets (eKare, Swift, ARANZ) remain fully sales-gated with
zero public dollar figures found by either pass; (c) this pass's own
broadening sweep (§5) surfaced six brand-new sub-categories in one session,
which is itself evidence the category tree is not exhausted — a fourth pass
would likely find a fourth wave (candidates not yet tried: quantified
skin-of-color-specific dermatology tools, cosmetic-injectable "filler
migration" tracking apps, orthodontic/Invisalign progress-photo tools,
post-partum body-recovery-specific apps, and eating-disorder-recovery-
specific body-image apps — none searched this pass).

### Kill-list additions

- **TRACE** (thetrace.app) — flag as likely-dead; primary domain now
  serves unrelated e-commerce content. Do not cite as a live competitor
  without re-verifying app-store availability directly.
- **Transcapsule** — dormant since a 2022 developer update; treat as
  vaporware for competitive-threat purposes, keep only as UX-pattern
  evidence (photo diary + milestone countdown, validated demand signal).
- **imitoMeasure** — superseded by WoundGenius; any build-vs-buy
  conversation with imito AG should target the current product name.

### What should move into the main vendor map

Given the volume of new material, the following are the highest-priority
candidates to promote into `VENDOR_AND_COMPETITOR_MAP.md`'s main candidate
table on the next revision of that file (not done here, to avoid
duplicating tables across two documents without a merge pass): LymphaTech
(genuinely strong independent repeatability data), ARANZ Silhouette (the
offline-capable exception plus the best-documented depth-vs-area accuracy
split in the wound category), Growth Journey / GrowthMonitor (the
strongest photo-plus-in-frame-reference accuracy evidence found in either
pass), and Clario/QuantifiCare (the imaging-CRO category as a whole).

---

## 7. Open gaps carried forward for a fourth pass

- **JMIR e64764 full text** — attempted and failed via four separate
  routes this pass (direct fetch, PMC mirror, Europe PMC REST, Semantic
  Scholar). Next attempt should try the DeepDyve mirror surfaced in
  search results, or a direct email/institutional-access request; this is
  now the single most-attempted, least-successfully-read document across
  both research passes.
- **medRxiv Net Health preprint** (2026.01.22.26344407) — title and
  existence confirmed, content unread.
- **GrowthMonitor (PMC10759636) and the Nepal stunting-detection paper**
  (ScienceDirect S2772368226000594) — both cookie-walled/abstract-only
  this pass; likely the best-evidenced "photo + in-frame reference"
  accuracy data in either research pass and worth a dedicated fetch
  attempt with a different access route.
- **SnapSleep's on-device claim** — marketing-copy-only verification;
  needs an actual technical/network audit (or at minimum a direct
  developer inquiry) before being cited as a genuine on-device peer.
- **eKare / Swift / ARANZ SDK pricing** — sales-gated on all three;
  requires direct vendor contact, not further search, to resolve.
- **Patent freedom-to-operate for the Healthy-Selfie / Allergan Aesthetic
  AR-capture-guidance family** (US 12,014,500; US 11,308,618; US
  11,176,669) — claims not read in full; this is now a named, concrete
  addition to the corpus's pre-existing (and still-open) wound/skin
  patent freedom-to-operate gap.
- **Six named-but-unsearched adjacent categories** from §6 above
  (skin-of-color-specific dermatology tools, filler-migration tracking,
  orthodontic progress-photo tools, post-partum recovery apps, eating-
  disorder-recovery body-image apps, and a live Reddit crawl for
  friction-mining — still blocked in this environment per the prior
  dossier's finding that `www.reddit.com` is unfetchable).

---

## 8. Sources

All accessed 2026-08-28 unless noted.

- https://apps.apple.com/us/app/hormone-helper/id6517361645 ;
  https://mwm.ai/apps/hormone-helper/6517361645 ;
  https://www.hormonehelperapp.com/privacy-policy
- https://bootcamp.uxdesign.cc/designing-a-gender-transition-tracking-app-21c1ea3d3bcf
- https://www.transhealthconnect.org/track-celebrate-your-journey-interactive-tools-for-milestones-in-transition/
- https://www.donedose.com/guides/best-hrt-tracker-app ;
  https://www.transvitae.com/health-trackers-hrt-transition/
- https://www.transcapsule.com/ ; https://www.indiegogo.com/projects/transcapsule-transgender-transition-tracking-app--2
  ; https://www.pressherald.com/2020/11/05/sopo-developer-creates-app-for-transgender-journeys/
- https://www.thetrace.app/press (redirect target confirmed dead this
  pass: https://mahjong.bigcartel.com/) ; https://gcn.ie/trace-app-transgender-non-binary/
  ; https://lgbtqcapefear.org/2022/07/01/check-out-the-new-trace-app-for-trans-folks/
- https://www.folxhealth.com/ ; https://news.crunchbase.com/health-wellness-biotech/queer-healthtech-startup-folx/
  ; https://techcrunch.com/2022/08/30/how-gender-affirming-health-care-startups-are-navigating-legal-miasma/
  ; https://getplume.co/
- https://ctv.veeva.com/study/post-surgery-wound-healing-tracking-with-myhealthpal-app
- https://apps.apple.com/us/app/post-op/id1556105218 ; https://postop.ai/explore/post-operative-monitoring/
- https://www.mpowercare.org/
- https://academic.oup.com/ptj/article/100/3/457/5733067 (LymphaTech
  reliability/validity, Roberts et al. 2020) ;
  https://www.lymphatech.com/ ;
  https://publish.kne-publishing.com/index.php/NPT/article/view/18975
  (LYMPH-V protocol) ;
  https://www.sciencedirect.com/org/science/article/pii/S2291522226000495
  (bodysuit + smartphone, PubMed 41791111)
- https://apps.apple.com/au/app/clinmaps-pro/id1441481446 ;
  https://onlinelibrary.wiley.com/doi/abs/10.1111/wrr.12822 ;
  https://pubmed.ncbi.nlm.nih.gov/32347998/ (Klotz et al., MAPS reliability)
- https://www.novonordisk.co.in/patient-education/growth-journey.html
  (directly fetched) ; https://mpaeds.my/growth-journey-mobile-app-launch/
- https://pmc.ncbi.nlm.nih.gov/articles/PMC10759636/ (GrowthMonitor,
  cookie-walled on fetch) ;
  https://www.sciencedirect.com/science/article/pii/S2772368226000594
  (Nepal stunting-detection validation)
- https://ekare.ai/3d-wound-measurement-app-api/ (directly fetched) ;
  https://ekare.ai/insight-3d-wound-measurement/ ;
  https://apps.apple.com/us/app/ekare-insight-research/id1409631200
- https://swiftmedical.com/swift-skin-and-wound-how-a-smartphone-app-is-revolutionizing-wound-care/
  ; https://pmc.ncbi.nlm.nih.gov/articles/PMC5560698 (PLoS ONE, Swift
  accuracy/ICC) ; https://swiftmedical.com/wound-care-advantage-and-swift-medical-announce-partnership/
  ; https://hchb.com/press-release/swift-medical-launches-integrated-digital-wound-care-solution-with-homecare-homebase/
- https://www.nethealth.com/tissue-analytics/ ;
  https://www.nethealth.com/blog/net-healths-tissue-analytics-for-wound-care-granted-breakthrough-device-status-by-fda/
  ; https://www.medrxiv.org/content/10.64898/2026.01.22.26344407.full.pdf
- https://www.aranzmedical.com/ (directly fetched) ;
  https://www.aranzmedical.com/wound-measurement-accuracy-study/ (directly
  fetched) ; https://pmc.ncbi.nlm.nih.gov/articles/PMC11089882/ (DFU
  clinical-setting replication)
- https://imito.io/en/imitomeasure ; https://imito.io/en/our-story ;
  https://imito.io/en/blog/news/area-measurement-methods-accuracy-and-precision
  (directly fetched) ;
  https://www.ncbi.nlm.nih.gov/pmc/articles/PMC8095078/ (imitoMeasure ICC)
- https://formative.jmir.org/2026/1/e64764 (fetch returned empty body) ;
  https://pmc.ncbi.nlm.nih.gov/articles/PMC12851522/ (cookie wall) ;
  https://www.ebi.ac.uk/europepmc/webservices/rest/search?query=PMID:41604623
  (zero hits, direct REST query this pass) ;
  https://www.deepdyve.com/lp/pubmed-central/capturing-optimal-mobile-2d-facial-images-in-remote-aesthetics-FI4ldfBb0Z
- https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/12014500
  ; https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/11308618
  ; https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/11176669
  ; https://parolaanalytics.com/a-patent-application-for-vr-based-visual-assessments-from-abbvies-allergan/
- https://www.quantificare.com/clinical-trials-photography/ (directly
  fetched) ; https://clario.com/therapeutic-areas/dermatology/ ;
  https://clario.com/about/newsroom/clario-launches-cloud-based-image-viewer-for-clinical-trials/
  ; https://www.medidata.com/en/life-science-resources/medidata-blog/align-your-clinical-trial-imaging-with-patient-expectations/
  ; https://blog.keosys.com/photography-as-imaging-dermato-oncology-clinical-trials
  ; https://www.ncbi.nlm.nih.gov/pmc/articles/PMC4222834/ (blinded
  clinical-trial photography standardization method)
- https://blog.google/innovation-and-ai/technology/health/ai-dermatology-preview-io-2021/
  ; https://play.google.com/store/apps/details?id=com.skinaicom.app
- https://www.thelancet.com/journals/landig/article/PIIS2589-7500(25)00042-1/fulltext
  (HTTP 403 on direct fetch, cited via search summary) ;
  https://novoslabs.com/faceage/ ; https://novoslabs.com/blog/skin-and-beauty/understand-your-face-age-score/
- https://apps.apple.com/us/app/snapsleep-sleep-score/id6759858695 ;
  https://apps.apple.com/us/app/selfwise-ai-selfie-health/id6757761178 ;
  https://www.resmed.com/en-us/sleep-health/selfie-screener/
- https://leanlens.ai/ai-physique-rater ; https://hyperbody.fit/physique-rater
  ; https://www.posescore.com/ ; https://gainframe.app/blog/ai-physique-rating-apps/
- https://www.gmu.edu/news/2025-06/groundbreaking-mobile-app-captures-and-documents-bruises-help-survivors-interpersonal
  ; https://bruise.gmu.edu/about/ ; https://www.eurekalert.org/news-releases/1089379
- https://play.google.com/store/apps/details?id=io.kulpa.kulpa ;
  https://www.college.police.uk/support-forces/practices/kulpa-police-platform-kpp-verify-and-authenticate-digital-forensic-evidence
  ; https://insidecroydon.com/2025/11/14/met-to-look-at-evidence-app-to-counter-domestic-violence/
- https://www.drmeow.org/ ; https://www.yipara.com/dog-bcs ;
  https://www.yipara.com/cat-bcs ; https://www.purinainstitute.com/centresquare/nutritional-and-clinical-assessment/3d-body-condition-score-tool
- https://fitnesscamera.app/ ; https://apps.apple.com/dm/app/ez-progress/id6748616451
  ; https://apps.apple.com/us/app/apecs-ai-posture-evaluation/id1488264106
  ; https://body-alignment.com/en/
- https://wcs.withings.com/us/en/landing/body-scan-2 ;
  https://www.withings.com/us/en/data-security ;
  https://www.withings.com/us/en/legal/privacy-policy
- Repo-internal: `brownfield/competitors/VENDOR_AND_COMPETITOR_MAP.md`,
  `brownfield/expansion/MISSING_CATEGORIES_AND_SATURATION.md` (accessed
  2026-08-28, for grounding and non-duplication).
