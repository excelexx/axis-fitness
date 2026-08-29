# Competitor Technology Map — vendor → feature → technology → lesson

**Written:** 2026-08-28
**Synthesises:** `competitors/VENDOR_AND_COMPETITOR_MAP.md`, `competitors/COMPETITOR_RESWEEP.md`,
`expansion/INTEGRATED_SYSTEMS_AND_SUPPLY_CHAIN.md`, cross-referenced against
`licenses/LICENSE_AND_PATENT_AUDIT.md` §3B (patents read as technical disclosure) and
`expansion/gapfill/*` where a gap-fill pass corrected or sharpened a prior finding (marked inline).

**House-style note applied throughout:** absolute accuracy and longitudinal repeatability are never
conflated below — most vendors publish one and not the other, and the gap between the two is the
finding, not a footnote. Vendor claims are tagged `[vendor]`; independent replications `[independent]`
or `[paper]`; anecdotal review-mined evidence `[anecdotal]`.

---

## 1. The map: competitor → feature → likely/documented technology → lesson

### 1.1 Phone-only body scanning (the direct friction competitors)

| Competitor | Feature | Technology (documented or inferred) | Lesson for Axis |
|---|---|---|---|
| **ZOZOFIT / ZOZOSUIT** | ~15–20 circumferences/lengths, body fat %, from a $200+ fiducial-marker suit (~20,000 6 mm dots, current gen) photographed across angles | Marker-suit photogrammetry — fiducial correspondence is trivial once every dot is a known pattern; the suit *is* the calibration object | Fiducial marker suits genuinely reach sub-cm accuracy against a laser scanner (vendor claims 3.7 mm mean error, unreplicated) — but the per-user-size hardware purchase and field detection failures ("Not detected" at the recommended 6-ft distance) are exactly the friction costs Axis must not reintroduce. **Kill-list**: hardware dependency plus user-reported 2-inch week-to-week swings `[anecdotal, App Store reviews]` — an unstable, drifting error, the fatal class under Principle 1, not merely an imprecise one. |
| **Bodygram** | Full circumference/length set + composition from **exactly 2 photos**, front + side, claiming ISO 8559 conformance | Cloud API; markets itself explicitly as "the only body scanning technology accessible as a fully self-service API toolkit" — a genuine Human-API-style company `[vendor, developers.bodygram.com]` | Best-in-survey capture friction for body (2 photos, no clothing/hardware requirement stated beyond category norm). **REPEATABILITY: no published data found** despite Bodygram explicitly selling a "Wellness | track your customers' wellbeing over time" product line — a vendor selling longitudinal tracking with zero disclosed test-retest number, the pattern that recurs across almost every phone-based vendor in this survey. |
| **3DLOOK Mobile Tailor** | 2 photos, real-time guided capture, ~96–97% claimed accuracy, "95%+ repeatability" | Landmark heatmaps → abstract 3D body model → **body slices** (each an anthropometric measurement) → cross-section curve → surface (per US10706262B2 claim 1, read directly) | The only vendor in either sweep to state a headline "repeatability" number at all — but as a bare percentage, no ICC/CV/TEM, no protocol, no sample size: right vocabulary, unfalsifiable claim. The patent's "body slices, each representing an anthropometric measurement" language is uncomfortably close to Axis's own per-row silhouette integration; flagged for counsel, not asserted as infringement (`licenses/LICENSE_AND_PATENT_AUDIT.md` §3B). |
| **Prism Labs ("Naked Lens" SDK)** | Single ~10 s phone video, no suit, no kiosk — the best capture-friction story of any body vendor surveyed | Monocular video → cloud reconstruction; "independently validated by Texas Tech University," papers not independently located | **The single most important finding in the vendor survey.** Despite "privacy-first" marketing, Prism's own privacy policy states images/video are sent to Prism and "may share the scans and other data with affiliates," retained up to 3 years. Best-in-class friction, architecturally the opposite of no-egress — this is the friction bar to match, but matching it on-device (not cloud) is the entire differentiation. |
| **Fit3D SNAP** | Vendor calls it "the world's only **software-only** 3D body composition platform" — runs on an Android phone, no hardware | Almost certainly monocular photogrammetry/silhouette (unconfirmed); Fit3D's hardware-kiosk sibling has real peer-reviewed ICC ≈ 0.99, SNAP has **none published** | Direct evidence the industry is *already* making the kiosk-to-phone transition Axis is betting on — but the accuracy claim ("<0.4% error") is vendor-only, and the marketing emphasises "$80,000 in new member signups," not measurement quality, because the buyer is a gym, not the measured person. **Contradiction worth stating plainly:** the higher-friction hardware competitor (Styku, Fit3D kiosk) has the *better*-documented reliability; going phone-only does not yet come with evidence it preserves reliability, in this vendor's own published record. |
| **Naked Labs** | Home mirror + turntable + 3 IR depth sensors, ~15 mm claimed accuracy | Dedicated depth-sensing hardware, $1,400-class | **Defunct** (discontinued 2023-10-31, $14M Series A). Direct evidence that "install a scanner in your home" fails commercially even when it removes studio-visit friction — likely BOM cost competing against the phone already in every pocket. A strong argument *for* the phone-only thesis, independent of measurement science. |

### 1.2 Studio/kiosk body scanning (the accuracy-but-not-friction competitors)

| Competitor | Feature | Technology | Lesson |
|---|---|---|---|
| **Styku** | In-booth structured-light/IR turntable scan | Proprietary optical scanner + cloud analytics | **The best-documented repeatability record in the entire two-pass survey**: within-day ICC = 0.997, MDC90 = 1.1% for body fat%; between-day ICC = 0.989, MDC90 = 2%; 20 of 21 circumference-site MDC90 values <2 cm `[paper, via search summary]`. Caveat that matters: the same literature found segment lengths, body fat, and bone measures were "NOT valid" even though circumferences and lean mass were — accuracy is metric-specific, never a blanket "device X is accurate" claim. This is the number Axis's own repeatability probe should be designed to approach, not the friction protocol that produced it. |
| **Fit3D ProScanner** (kiosk) | Rotating-platform scan, ~40 s | Structured light/photogrammetry kiosk | ICC 0.971–0.997, %CV 2.5–4.3% (fat mass) same-day — but longitudinal correlation with DXA in an intervention study drops to r = 0.75–0.86. **The general pattern to internalise**: same-day precision is always much better than longitudinal agreement with an independent reference, even for the best-in-class studio system. Owning Fit3D's hardware would not "solve" longitudinal tracking; it would still only be moderately correlated with truth over a realistic tracking horizon. |
| **Visbody / Size Stream / Evolt 360** | Booth scan ± BIA handles | Depth-sensor kiosk / bioimpedance | Evolt's own knowledge base **admits**, unprompted: "a 4–11 lb total body water swing will move skeletal muscle, fat mass, and body fat % even when the client did not gain fat or lose muscle" `[vendor admission]` — a vendor voluntarily documenting the exact "epsilon(t) moves with hydration" failure Principle 1 calls fatal. Paired with a recurring 1-star review theme of scans that never sync `[anecdotal]` — a second, independent failure mode (pipeline reliability) layered on top of the measurement-science one. |

### 1.3 Skin analysis SDKs and the white-label engine layer

| Competitor | Feature | Technology / supply chain | Lesson |
|---|---|---|---|
| **Perfect Corp (YouCam)** | 8+ skin conditions from a single selfie, "AgileFace®," white-label to B2C brands | Public company (NYSE: PERF, spun out of CyberLink, 2015); licensed to Estée Lauder ("iMatch Virtual Shade Expert") | The dominant independent white-label engine. **No test-retest, ICC, or SDC number published for its own skin score** — despite selling "track your skin over time" as the value proposition. |
| **ModiFace** | 7 aging-sign detection (wrinkles, firmness, radiance, dark spots, pores) | **Acquired by L'Oréal, March 2018** (L'Oréal's first tech acquisition); rebuilt in-house with L'Oréal R&D + dermatologists, 10,000+ validated images | Textbook instance of the acquisition pattern in §2: an independently-licensable engine became internal-only the moment a platform bought it. Any brand that is not L'Oréal can no longer buy ModiFace directly — it pushed the remaining market toward Perfect Corp, Revieve, Haut.AI by default. |
| **Revieve / Haut.AI / Orbo AI** | 150–200+ facial biomarkers, single selfie | Server-side SaaS, modular SDK | Cross-cutting finding, independently confirmed across all four skin-SDK vendors: **not one publishes a test-retest, ICC, or smallest-detectable-change number**, despite all four explicitly selling repeat-visit skincare personalisation. This is the same absence pattern that defines almost every vendor in this survey, just concentrated in one sub-market. |
| **On-device primitives (Google ML Kit, Apple Vision, MediaPipe)** | Face/pose landmarking, fully on-device | Apache-2.0 (MediaPipe code — **weight licence unstated**, flagged unresolved in both the vendor map and the license audit); Apple/Google proprietary but zero-egress by construction | Not competitors — the substrate any of the above (or Axis) would build on. This is the one genuinely licence-clean, architecture-compatible layer in the entire skin/face competitive landscape; everything built *on top* of it by a commercial vendor reverts to cloud SaaS. |

### 1.4 Wound/lesion photogrammetry — the closest shipped, regulated prior art

| Competitor | Feature | Technology | Lesson |
|---|---|---|---|
| **eKare inSight** | 3D wound measurement, "CE marked and FDA registered" | Cloud-only, confirmed by direct fetch: APIs "hosted and managed in a secure cloud environment"; pre-built Epic/Cerner/**Medidata Rave** integrations | "FDA registered" ≠ "FDA cleared" — eKare appears only in Class I registration listings, never a 510(k) database entry. Previously-established intra-rater ICC = 0.997, but computed over lesions spanning a 100× size range — inflated by cohort variance, not evidence of longitudinal sensitivity (the exact ICC trap `STATISTICS_AND_UNCERTAINTY.md` §3.1.2 names). |
| **Swift Medical (Skin & Wound)** | Photo + FDA-registered adhesive fiducial marker for size/colour/lighting calibration | Cloud/FHIR-integrated, EHR-partnership go-to-market | The strongest independent head-to-head in the wound category: inter-rater ICC 0.97–1.00 vs. ICC 0.92–0.97 for a ruler `[paper, PMC5560698]`. Second instance of the registered-vs-cleared conflation. The adhesive-fiducial approach is directly transferable technique for Axis's "measure this exact patch of skin" targets, independent of ever integrating with Swift. |
| **ARANZ Silhouette** | Wound area/perimeter/depth/volume, laser-assisted or camera | **The one vendor with a genuinely offline capture/charting mode** (SilhouetteMobile, SilhouetteConnect) — data still centralises on reconnect, so offline-capable, not no-egress in Axis's sense | Best-documented single accuracy dataset in the wound category: area bias 0.3%/CV<1%, perimeter bias 0.01%/CV<1%, **depth bias 4%/max error 12%** (~1.7 mm), volume bias −2.5%/CV 1.4%, on physical phantoms, replicated independently in a clinical DFU study. **Depth/volume is the universal weak point** across every vendor with disclosed numbers — 2D/2.5D metrics are structurally more tractable than 3D ones, confirming the corpus's own §3.5 prioritisation call. |
| **Tissue Analytics (Net Health)** | "<5% error rate" vs. a wound ruler | FDA Breakthrough Device Status (2022) — an expedited-*review-pathway* designation, not a clearance | A third instance of vendor language blurring regulatory status; treat every "Breakthrough Device Status" or "FDA registered" claim in this category as "listed for expedited review" or "listed," never "cleared," until a 510(k)/De Novo number is independently confirmed. |
| **imitoMeasure → WoundGenius** | ICC vs. ImageJ 0.978 single / 0.989 averaged; simple-ruler comparator overestimates area up to 40% | Product line churn: imitoMeasure superseded by WoundGenius; architecture (on-device vs. cloud) undeterminable for either from public material | Confirms, independently, that naive manual/ruler measurement is a bad fallback baseline (up to 40% overestimate) — useful ammunition for Axis's own UX copy arguing against manual entry as an equivalent alternative. |

### 1.5 Clinical imaging CROs — the funded, regulatory-grade adjacent industry

| Competitor | Feature | Technology | Lesson |
|---|---|---|---|
| **Canfield VISIA / VISIA-CR** | Studio multispectral/UV/cross-polarised facial imaging, the implicit accuracy ceiling the whole product category is benchmarked against | Dedicated hardware + software, clinic-only | **VISIA does not publish its own test-retest reliability** — confirmed by a targeted Europe PMC sweep across five 2026 papers that use VISIA as a comparator and none report VISIA's own reliability. The high-friction clinical ceiling is *uncharacterised*, not merely unbeaten. Separately: VISIA's own reproducibility literature found its **percentile-ranking display is less repeatable than its raw underlying score** — a directly transferable lesson that a display-layer transformation (raw → percentile → category) can silently destroy test-retest stability the raw number had. |
| **Caiazza & Kreutzkamp / "Healthy-Selfie" (AbbVie/Allergan Aesthetics)** | AR-guided remote mobile facial capture, benchmarked against VISIA-CR via BRISQUE scoring; clinician live-vs-photo ICCs reported "substantial to almost perfect" | Patented AR capture-guidance family: **US 12,014,500, US 11,308,618, US 11,176,669** — AR/voice-guided multi-distance/angle capture integrated into a 3D composite, for tracking "a wound, injury, lesion, or abnormality" over time | The closest thing found in either research pass to a direct competitor's *published capture methodology* for exactly Axis's use case — remote, patient-operated, longitudinal, benchmarked against a clinical instrument. **The exact figures remain unconfirmed against primary text after two independent passes and five access routes** — do not treat the ICC numbers as load-bearing until a primary read succeeds. The patent family is a live, unread freedom-to-operate exposure for any AR-guided capture UX Axis builds. |
| **QuantifiCare / Clario / Medidata / Keosys** | End-to-end 2D/3D clinical-trial photography management, automatic COA scoring (PASI/EASI/IGA/SCORAD), moving toward "mobile imaging for decentralized trials" | Dedicated hardware (LifeViz) + cloud image-management portals | Direct, funded proof that pharma companies already pay real money to solve "does a phone photo agree with a clinical instrument" for Axis's exact use case. None of this material discloses an on-device architecture — the no-egress commitment remains a genuine, unclaimed differentiator against this *entire adjacent industry*, not just the consumer scanning vendors. |

### 1.6 Progress-photo, posture, and physique peers — closest UX shape, weakest measurement rigor

| Competitor | Feature | Technology | Lesson |
|---|---|---|---|
| **Miiskin** | Mole/skin change tracking via photo alignment + side-by-side comparison, not a scored AI diagnosis | Guided full-body + close-up capture; **"a blurred image is detected 40% of the time, and 95% of these were retaken"** `[vendor]` — a concrete, if vendor-sourced, quality-gate statistic | The single closest philosophical peer to Axis's registration thesis, applied to skin/moles only. Deliberately sidesteps the repeatability question by staying qualitative — proves demand for structured repeat self-photography over months, but does **not** turn comparison into a quantified trend, which is exactly the gap Axis's compiler is built to fill. A 2026 re-fetch found Miiskin's own site now emphasises a **paid teledermatology consult** ($59, 24–48 h dermatologist review) more than the tracking tool — weak evidence that pure longitudinal-photo-tracking did not sustain a standalone business without a services layer bolted on. |
| **Fitness Camera / EZ Progress** | Live ghost-overlay of the prior session's photo, pose-detection auto-trigger on match | Consumer pose-detection + overlay compositing | Architecturally the closest shipped thing to "computational rephotography viewpoint guidance" (see `CAPTURE_FRICTION.md` §4) — it exists, shipped, in a free consumer app. It does the alignment step and **stops there**: no quantitative trend is extracted. Validates the UX pattern is buildable and tolerated; validates nothing about measurement. |
| **PoseAlign / APECS / BODY Alignment / UPosture** | Posture scoring (hunch, scoliosis risk, shoulder imbalance, ATSI/POTSI trunk-symmetry indices) from front/back/side photos | Single-photo CV, proprietary scoring | APECS's use of **ATSI/POTSI** is worth noting distinctly: these are real, clinically-used scoliosis-screening indices, not invented app marketing — a vendor borrowing a validated instrument rather than inventing a proprietary score. None discloses an accuracy or repeatability study. |
| **LeanLens / HyperBody / PoseScore / PumpGuide (physique-rating cluster)** | 1–5 photos → LLM/CV score, 1–100 per body region, "competition readiness" | Undisclosed, likely VLM-scored | A third-party comparison article in the same industry itself calls most of these "toy scorers." **No published accuracy or repeatability data for any of the six surveyed.** Same absence pattern as the skin-SDK cluster, now a fourth independent sub-market exhibiting it. |
| **Growth Journey (Novo Nordisk)** | Child height from a photo next to an adult of known height | **In-frame reference object** — a pharma company independently shipped exactly the "cancel the nuisance against an in-frame reference" convergence the corpus identified across five unrelated fields, unprompted by Axis's own research | The strongest photo-plus-in-frame-reference accuracy evidence found in either competitive pass (a claimed but unquantified "98% accuracy" from a university validation study, full text unread). Worth citing over generic anthropometric literature when justifying Axis's own scale-recovery design. |

### 1.7 Adjacent-vertical diaries — a narrower gap than first claimed

The corpus's original claim that no gender-affirming-care progress product exists **does not survive**
(`COMPETITOR_RESWEEP.md` §1). **Hormone Helper** is live (App Store id6517361645) and pairs a photo gallery
with symptom/dose tracking; **TRACE** is very likely dead (its own press-page domain now redirects to an
unrelated mahjong storefront); **Transcapsule** is dormant since 2022. The corrected, narrower, and more
defensible finding: **dedicated photo-diary apps exist in this vertical; a dedicated quantitative
measurement product does not.** This is the same shape of gap Miiskin already proved fillable in
dermatology — a proven adjacent demand signal for structured self-photography, with nobody yet pairing it
to actual measurement, here specifically.

### 1.8 Quantified-self hardware — the non-vision fusion opportunity, not a competitor

**Withings Body Scan 2** and **Hume Pod** (segmental BIA, ECG, 60+ biomarkers) are cloud-first by design
(Withings: "uploads to Withings' cloud over Wi-Fi immediately after each scan") and use an entirely
different sensing modality. They are not a body-scanning competitor to Axis; they are a candidate
**complementary signal** — an orthogonal, differently-biased longitudinal measurement of the same
underlying quantity (segmental fat/muscle mass), which is exactly the kind of second measurement Principle
1's "a stable bias is fine" framing wants for cross-validation, without Axis ever needing to match BIA/DEXA
accuracy with vision alone — the exact bet Amazon Halo Body made and lost (§3).

---

## 2. Supply-chain reverse engineering — who actually licenses whose engine

### 2.1 The avatar / body-mesh supply chain (the deepest trail found)

```
Max Planck Institute (Michael Black et al.) — SMPL research model, trained on thousands of body scans
        │
        ├─→ Body Labs (NYC, 2013) — first commercial product ("SOMA")
        │        │
        │        └─→ ACQUIRED by Amazon, Oct 2017, $50–70M
        │                 │
        │                 └─→ Amazon Halo Body (camera-based body-fat feature, ~2020)
        │                          │
        │                          └─→ DISCONTINUED with the entire Halo line, 2023
        │
        └─→ Meshcapade (Tübingen, MPI-IS spinout, 2018) — sole commercial licensing gate
                 for SMPL / SMPL+H / SMPL-X / STAR
                 │
                 └─→ ACQUIRED by Epic Games, announced Feb 2026
                          (bringing "AI-powered 3D video-rendering tech" into Fortnite/Unreal)
```

**Why this matters more than any single accuracy number in this document.** SMPL's licence text, fetched
directly, prohibits "any use for commercial purposes… incorporation in a commercial product… or production
of other artefacts for commercial purposes," and separately forbids using SMPL to **train other commercial
models**. Meshcapade was the sole commercial sublicensor; it is now owned by Epic Games, a company whose
own MetaHuman digital-human roadmap (built from 3Lateral + Cubic Motion, acquired 2019/2020) is a plausible
future competitor or gatekeeper in exactly this space. **The nine-year loop — academic model →
commercialisation → Amazon acquisition → shipped consumer product → discontinuation — is the single most
complete cautionary case study available for camera-based consumer body composition**, and it closed with
no public root-cause analysis attributing the shutdown to measurement accuracy (absence of a stated failure
is not evidence of success; both readings stay live).

**The decisive consequence for Axis, cross-referenced against the patent read below:** Axis's existing
per-row silhouette → Ramanujan ellipse approach is *not on the SMPL-mesh path at all*. That is
simultaneously a licensing win (no Meshcapade/Epic dependency, no exposure to a licence text that forbids
training derivative commercial models on the weights) and — read against §3 below — a **patent-avoidance
win**, because the obvious "improve accuracy by fitting a parametric body model and iterating" roadmap move
walks directly into Amazon's claim 1. The classical pipeline being unfashionable is the reason it is also
clear ground.

### 2.2 The skin-analysis engine supply chain

```
Perfect Corp (Taiwan, spun out of CyberLink, NYSE: PERF, 2015) ──┐
                                                                    ├─→ dozens of retailer-branded
ModiFace (Toronto) ── ACQUIRED by L'Oréal, Mar 2018 ──────────────┤   "skin score" widgets, all
        (L'Oréal's first tech acquisition; now internal-only)     │   cloud SaaS by default
                                                                    │
Revieve (Finland) / Haut.AI (Estonia) / Orbo AI ──────────────────┘
   (independent tier — the market L'Oréal's acquisition pushed
    non-L'Oréal brands toward by default)
```

**Make-or-buy read:** a real, mature, licensable supply chain exists (Perfect Corp and Revieve both sell
white-label API access explicitly), but every vendor's business model is "brand embeds our hosted
widget/SDK" — architecturally incompatible with Axis's no-egress constraint unless a specific SDK's data
flow is confirmed on-device, which no vendor's public material states for any of the four surveyed. Do not
assume "Native App SDK" language means on-device inference; assume cloud call until proven otherwise.

### 2.3 The size-recommendation / virtual-try-on supply chain

The most consolidated of the traced chains, and the cleanest instance of the acquisition pattern:

| Vendor | Outcome |
|---|---|
| Fit Analytics (Berlin) | Acquired by Snap, Mar 2021 → **divested back to independent operation, 2026-06-02 press release** |
| Zeekit (Israel) | Acquired by Walmart, May 2021 — folded into Walmart.com's "Choose My Model," **not available to license by anyone else** |
| Presize.ai (Austria/Germany) | Acquired by Meta, Apr 2022 — now captive, plausible internal-only AR/VR or Instagram-shopping use |
| 3DLOOK | Still independent, self-serve, published pricing from $99/mo — a legitimate near-term evaluation option if a cloud dependency is ever acceptable for a non-core feature |
| Bodygram | Still independent, the clearest "Human API"-style self-serve body-measurement company found in either pass |

**The structural lesson, not just a list:** every capable independent vendor in this cluster either gets
acquired and pulled off the open market, or survives as a subscription API. None of the survivors are
on-device, and **none do longitudinal same-person tracking** — the entire industry optimises single-session
"what size do I buy," a fundamentally different R&D investment than Axis's core problem (stability of the
delta between two sessions months apart, not accuracy of one photo-to-measurement inference). Buying any of
these APIs would import a size-estimation capability without importing the longitudinal-registration
capability that is actually Axis's hard problem.

### 2.4 The market-structure pattern across all four chains

Sony/Hawk-Eye acquired Kinatrax (baseball/basketball markerless biomechanics); Epic acquired Meshcapade;
Amazon acquired Body Labs; Meta acquired Presize; Snap acquired then divested Fit Analytics; Walmart
acquired Zeekit. **This is not a technology finding, it is a strategic-planning one**: well-capitalised
platforms keep buying and closing off independent human-measurement-from-video companies. Any future
licensing conversation should assume the counterparty is an acquisition target, and any terms signed today
may be renegotiated or revoked after a change of control — which is arguably already in motion with
Meshcapade/Epic as of this writing.

### 2.5 Patents read as technical disclosure (not just competitive intelligence)

Reading claim 1 verbatim (not the marketing-adjacent abstract) turns three patents into a design
specification for what to avoid — and, in one case, confirms Axis's current architecture is accidentally
already outside the strongest claim in the thicket:

| Patent | Assignee | What claim 1 actually requires | What it means for Axis |
|---|---|---|---|
| **US11861860B2** | Amazon | 2D image → segment → silhouette → **CNN** → body dimensions → **3D body model** → compare model to image → **refine silhouette** → **re-run CNN** | Axis's per-row silhouette → ellipse pipeline has no CNN, no 3D model, no refine-and-re-run loop — outside claim 1 today. The natural-seeming roadmap move ("fit a parametric model and iterate") walks directly into it. The classical pipeline is a patent moat as well as a licence-clean one; the same move undoes both protections simultaneously. |
| **US12004871B1 / US12141924B1** | Amazon | Multi-view, **defined-pose**, multi-direction capture, bundled with meal plans / calorie limits / exercise prescriptions ("body change journey") | Axis's monocular, fewer-views, no-prescriptive-coaching product boundary is not just a UX choice — it is a legal boundary against this claim family, and independently keeps Axis inside the FDA's general-wellness policy. Staying a measurement instrument, not a coach, buys two different kinds of safety with one decision. |
| **EP3286695B1 (Canfield)** | Canfield | Two images **differing in imaging modality** → predict feature location via global/intermediate/local motion estimation → search → display correspondence | Granted 2026-03-11, and the closest claim in the whole landscape to "track this exact patch of skin over time." The escape hatch is real but narrow: Axis captures the same RGB modality every session, so "differ in imaging modality" is not literally satisfied — **but the corresponding US sibling, US9996923B2, replaces that limitation with a disjunctive list including "a time"**, which two RGB photos weeks apart satisfy by definition (per the patents gap-fill pass). **The EP escape hatch does not travel to the US market.** Any plan to add a second modality for registration (flash/no-flash, cross-polarised, IR, TrueDepth-alongside-RGB) closes the EP hatch too and should get a real freedom-to-operate opinion first — this trades directly against the sensor-space finding that cross-polarisation is the clinical gold standard; the trade should be made explicitly, not by default. |
| **US10706262B2 (3DLOOK)** | 3DLOOK | Landmark heatmaps → abstract 3D body model → **body slices**, each an anthropometric measurement → cross-section curve → surface | Highly specific; Axis generates no heatmaps and no abstract 3D model, reading outside it — but the "body slices, each representing an anthropometric measurement" concept sits close enough to Axis's own per-row silhouette integration that doctrine-of-equivalents exposure cannot be ruled out without counsel. |
| **US11509819B2 (Adobe)** | Adobe | Retarget a reference body frame from a sample pose image, overlay anchored, iteratively check alignment, **auto-capture when aligned** | The obvious rephotography-guidance implementation. Axis's recommended design (burst-capture + retrospective best-frame selection against an un-retargeted overlay, per `CAPTURE_FRICTION.md` §4) is independently better UX *and* avoids this claim's specific auto-capture-on-alignment mechanism. |
| **Healthy-Selfie / Allergan Aesthetic family (US 12,014,500; 11,308,618; 11,176,669)** | AbbVie/Allergan | AR/voice-guided multi-distance/angle capture, integrated into a 3D composite, for tracking a wound/injury/lesion/abnormality over time | Claims not yet read in full by any pass — the newest, least-triaged entry in the freedom-to-operate gap. A deep-pocketed pharma-adjacent player already occupies "phone-guided, multi-angle, AR-directed capture protocol for tracking a body-surface target over time." Needs a real FTO read before Axis's own capture-guidance UX is finalised. |

**Two corrections this pass made to the corpus's own prior patent list**, kept here because a watch-list
item that turns out to be wrong-field is worse than no watch-list at all: **US 12,014,484** is Sandia
thermographic-phosphor temperature-measurement DIC, an unrelated field, and should be struck; **US
10,555,697** (MIT, DIC for skin strain) requires an applied surface speckle pattern Axis would never use,
and should be downgraded from a live threat to a non-issue conditional on staying markerless.

**What this section does not do:** it does not substitute for counsel. Continuations, maintenance-fee
status, non-US jurisdictions (a Japanese company's real coverage lives in its JP family; ZOZO alone returned
106 hits from one naive query and is entirely unmapped here), and CPC-classification-code searching (G06T
7/33 image registration — where Axis's core technique actually sits — was never searched) are all open. Per
the patents gap-fill pass's own procedural finding: **documented knowledge of a patent is an element of
willful infringement**, so this section should route to counsel on a privileged track rather than circulate
further, and the underlying dossier should not be recreated outside that track.

---

## 3. The friction-and-failure mine — what user reviews are the only public evidence of

The mandate is explicit that this deserves weight: users reporting that measurements differ between scans
is the only public evidence about longitudinal repeatability that exists for the phone-based competitors,
because none of them publish a real number. Collected here, not scattered:

| Vendor | Review-mined or vendor-admitted failure | What it proves |
|---|---|---|
| **ZOZOFIT** | "measurements might vary up or down 2 inches from week to week" `[anecdotal]`; a user who lost 42 lb over 3 months saw "very little change in the inches lost" `[anecdotal]`; scanner reading 31% body fat vs. a smart scale's 41% `[anecdotal]` | An **unstable, drifting** error term in a $200+ hardware product marketed on precision — the fatal class under Principle 1, not the merely-imprecise one, if representative. |
| **ZOZOFIT** | App failing to detect the marker suit at the recommended 6-ft distance after ~40 minutes of repositioning `[anecdotal]` | A capture-protocol failure (detection/UX), not a measurement-algorithm failure — worth distinguishing carefully in Axis's own quality-gate telemetry so the two failure classes are never conflated in a bug report. |
| **Evolt 360** | Vendor's own knowledge base: a 4–11 lb total-body-water swing moves skeletal muscle/fat mass/body fat% readings "even when the client did not gain fat or lose muscle" `[vendor admission]` | A vendor voluntarily documenting hydration, not composition change, as the dominant driver of scan-to-scan movement — textbook confirmation of the "epsilon(t) moves with hydration" failure mode, from the vendor's own mouth. |
| **Evolt 360** | Recurring 1-star review theme: "scans that never sync" `[anecdotal]` | A second, independent failure axis (pipeline reliability) layered on top of the measurement-science one — Axis's own architecture must budget for both separately. |
| **Canfield VISIA** | Peer-reviewed reproducibility study: percentile-ranking output is *less* repeatable than the raw underlying score `[paper]` | A display-layer transformation can silently destroy test-retest stability the raw number had — directly transferable to any compiler-level normalisation (percentile, category, "score out of 100") Axis's own readout might apply. |
| **Miiskin** | Vendor-stated quality gate: blur detected in 40% of captures, 95% retaken `[vendor]` | Confirms a large fraction of real-world unguided self-capture is bad enough to need a retry gate — direct, if vendor-sourced, quantitative support for `CAPTURE_FRICTION.md` §3's quality-gating requirement. |
| **Fit3D (kiosk vs. SNAP)** | Kiosk has peer-reviewed ICC ≈ 0.99; phone-only SNAP has zero published reliability data | The clearest single data point that "going phone-only" and "staying reliable" are not proven to co-occur anywhere in the market yet — Axis cannot assume its own phone-only approach inherits kiosk-grade reliability by analogy. |

**The pattern, stated once, plainly:** across every vendor surveyed with both a friction profile and a
disclosed accuracy/reliability record, **the vendors with the best capture friction have the worst
disclosed repeatability evidence, and the vendors with real repeatability evidence achieved it by adding
back the friction (fixed kiosk, standardised lighting, tight clothing, turntable) that a daily-use consumer
product cannot tolerate.** This is not a hypothesis Axis is testing against the market — it is the market's
own, independently confirmed, structural fact.

---

## 4. What nobody solves — precisely stated

This is where the product lives, stated as specifically as the evidence allows rather than as a generic
"there's a gap":

1. **Nobody publishes real test-retest repeatability for a phone-based, low-friction, longitudinal
   human-measurement product — including the clinical reference instrument (VISIA) that the entire
   category is implicitly benchmarked against.** The two vendors with genuine peer-reviewed reliability
   data (Styku, Fit3D kiosk) achieved it by *removing* the phone-only friction the market is converging
   toward; LymphaTech's excellent ICC ≥ 0.99 (Roberts et al. 2020) is the one credible counter-example, and
   it is for limb volume from a depth-camera-equipped phone in a clinical rehabilitation setting, not a
   general-purpose unguided daily-capture product. There is no number to license, buy, or copy at any
   price point in this market today.
2. **On-device processing and repeatable low-friction capture have never been shown together, by anyone,
   for a general human-measurement target.** Prism Labs has the best capture friction in the body-scanning
   category and is architecturally cloud-first, contradicting its own "privacy-first" marketing. SnapSleep
   is the only other product in either sweep claiming genuine on-device-only processing for a longitudinal
   appearance metric, and that claim is sourced to marketing copy only, never independently verified
   against a network audit. **No vendor has published, or plausibly achieved, the specific triple Axis is
   attempting: on-device, repeatable, low-friction.**
3. **Nobody registers against the same specific physical target across sessions and reports the result as
   a quantified trend, at consumer-app friction.** Miiskin (skin/moles) and Fitness Camera/EZ Progress
   (body) both solve *alignment* — a ghost overlay, a comparison view — and both stop before extracting a
   number. The wound-imaging vendors (ARANZ, Swift, eKare) solve registration-plus-measurement but only for
   a clinician-operated, single-anatomical-category, often cloud-only product. The specific compound
   capability — user-operated, general-purpose, registered, quantified, on-device — has no shipped
   precedent anywhere in either research pass.
4. **Nobody separates the display transformation from the underlying measurement's repeatability, and it
   costs them.** VISIA's own literature shows the percentile display is less repeatable than the raw score
   it is computed from. Every "98% accuracy" or "dermatologist-grade precision" marketing claim surveyed
   (Haut.AI, Revieve, Bodygram, ZOZOFIT, Hume Pod) is a single unfalsifiable percentage with no stated task,
   ground truth, ICC, or CI — the entire commercial category has not been made to show its longitudinal
   homework, on either the measurement or the display layer.
5. **Nobody has solved capture-instrument continuity across a device change.** No vendor surveyed in either
   pass — cloud or on-device, consumer or clinical — discloses any mechanism for what happens to a user's
   history when they upgrade phones. Chemometrics solved the structurally identical problem (instrument
   standardisation via a small dual-instrument transfer sample) decades ago; it has no analogue anywhere in
   this competitive landscape. This is a genuinely open, buildable, differentiated capability, not merely
   an unaddressed one.
6. **Nobody in the wound/lesion category, the closest regulated prior art, has cracked 3D depth/volume to
   the precision they achieve on 2D area/perimeter** — ARANZ's own phantom study (4% bias / 12% max error
   on depth vs. <1% on area/perimeter) is independently replicated in a clinical DFU study. This is not an
   Axis-specific gap; it is evidence, from the most mature adjacent regulated industry that exists, that the
   corpus's own decision to deprioritise the 3D mesh stack in favour of 2D/2.5D measurement
   (`MISSING_CATEGORIES_AND_SATURATION.md` §3.5) is the industry-validated choice, not a compromise.

---

## 5. Decisive recommendation

**Build, do not buy, the core measurement pipeline.** No integrated platform surveyed across either
research wave matches Axis's target architecture (on-device, monocular/sparse-view,
question-conditioned, cross-domain, longitudinal). Every capable candidate is disqualified on one of two
axes: hardware/friction (Styku, Fit3D kiosk, Naked Labs, Evolt, Visbody) or cloud egress (Bodygram,
3DLOOK, Prism Labs, all four skin-analysis SDKs, all wound vendors except ARANZ's partial exception, all
imaging CROs). Adopt the free, licence-clean, on-device primitive layer (MediaPipe landmarks — pending the
still-unresolved weight-licence question — Apple Vision, Google ML Kit) as scaffolding only; build the
metrology, registration, and uncertainty layers in-house, because that is precisely the layer no
competitor has shown working at consumer friction.

**Stay off the SMPL/SMPL-X mesh path deliberately, not by default.** This single decision simultaneously
avoids the Meshcapade/Epic licensing chokepoint (§2.1), avoids the strongest patent in the landscape
(Amazon US11861860B2's CNN-refine-loop claim, §2.5), and matches the corpus's own independent
prioritisation call to deprioritise 3D mesh recovery in favour of 2D/2.5D measurement. Three independent
justifications converging on the same architectural choice is as strong a signal as this survey produces
anywhere.

**Position the product explicitly against the market's one proven structural fact**: the friction/
repeatability inverse correlation (§3). The credible claim is not "we are more accurate than ZOZOFIT" or
"we are lower-friction than Styku" — it is "we are the first to report a real repeatability number *at*
consumer friction, on-device," because nobody currently occupies that combination, and the evidence
strongly suggests the market has been treating it as a trade-off rather than a jointly-solvable problem.

**Treat the device-change transfer mechanism (§4.5) and the check-standard/drift-detection primitive
(`CAPTURE_FRICTION.md` §8) as the two cheapest, most defensible, currently-unclaimed features in the
entire competitive landscape** — neither requires new CV capability, neither has any prior art found in
either research pass, and both directly address the specific failure mode (silent instrument drift
misread as body change) that the market's own review-mined evidence (§3) shows is already happening to
users of the phone-based competitors.

**Route the patent findings in §2.5 to counsel on a privileged track before any further circulation**, per
the corpus's own procedural finding that documented patent knowledge is itself a legal exposure — this
report states what claim 1 requires and why Axis's current architecture appears to sit outside it, but
that reading is not a substitute for a real freedom-to-operate opinion, and none exists yet for any patent
named above.

---

## 6. Cross-references

- Capture-protocol design that this competitive landscape is benchmarked against: `CAPTURE_FRICTION.md`.
- Full patent claim-1 reads and the procedural handling instruction: `../licenses/LICENSE_AND_PATENT_AUDIT.md`
  §3B; the dedicated patents gap-fill pass (Canfield US/EP divergence, ARANZ/Adobe/Ohio State claim reads,
  the corrected Sandia/MIT strike-list) referenced inline above.
- Full vendor-by-vendor detail and sourcing: `../competitors/VENDOR_AND_COMPETITOR_MAP.md`,
  `../competitors/COMPETITOR_RESWEEP.md`.
- Supply-chain acquisition trails and the make-or-buy table: `../expansion/INTEGRATED_SYSTEMS_AND_SUPPLY_CHAIN.md`.
- The adjudicating synthesis this document's positioning claim is built on: `../expansion/MISSING_CATEGORIES_AND_SATURATION.md`
  §2.3 (nobody publishes test-retest, including the reference instrument), §3.5 (deprioritise 3D mesh), §3.7
  (on-device is not free — it forfeits the external evidence base this document surveys), §6 (differentiator #2,
  "bounded target set with honest refusal" beats false universality).

---

## 7. Where the corpus is thin or contradictory on this surface

- **PMID 41604623 (the JMIR mobile-facial-capture-vs-VISIA-CR study) remains unconfirmed against primary
  text after two independent research passes and five access routes** (direct fetch, PMC, Europe PMC REST,
  Semantic Scholar, DeepDyve). Its ICC figures are cited above only as reported by the corpus's own
  secondary-source chain and should not be treated as independently verified.
- **SnapSleep's on-device-only claim is marketing copy, not a verified architecture** — it would be the
  single most important consumer counter-example in this document if true, and nobody has run a network
  audit to confirm it.
- **No SDK/API pricing exists for eKare, Swift Medical, or ARANZ** — all three are fully sales-gated, making
  a firm build-vs-buy dollar comparison for the wound-imaging category impossible from open sources.
- **Whether any specific vendor's body-mesh pipeline actually runs on SMPL/SMPL-X internally is unconfirmed
  for every vendor named in this document** — the corpus flags this as a real possibility (3DLOOK, Bodygram,
  the broader "fit tech" industry) but no vendor discloses its underlying model, so the Meshcapade/Epic
  licensing risk in §2.1 is a risk to the *category*, not a confirmed exposure for any named competitor.
- **The gender-affirming-care and physique-rating categories were reached in only one broadening pass each**
  (`COMPETITOR_RESWEEP.md` §1, §5.3) — both are explicitly flagged as needing a further sweep, and six
  named-but-unsearched adjacent categories (skin-of-color-specific dermatology tools, filler-migration
  tracking, orthodontic progress-photo tools, post-partum recovery apps, eating-disorder-recovery body-image
  apps, and a still-blocked live Reddit crawl for friction-mining) remain untouched by either pass.
- **Every acquisition-trail date and price figure in §2 is sourced via `WebSearch` summaries of press
  coverage (TechCrunch, mediapost.com, 80.lv, gamesmarket.global), not primary company filings**, except
  where a primary licence page or GitHub API call is explicitly noted. Treat the qualitative pattern (large
  platforms acquiring and closing off independent human-measurement CV companies) as well-evidenced; treat
  individual dollar figures as approximate.
