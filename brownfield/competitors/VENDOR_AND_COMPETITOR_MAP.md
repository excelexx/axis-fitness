# Vendor & Competitor Map — Universal Longitudinal Human Measurement

Surface owner: vendors (SDK/API vendors + consumer competitor products).
Accessed: 2026-08-28 (all dated citations below use this stamp unless a
different access date is shown inline).

Research method note: this pass combined live web search (~24 queries across
body scanning, skin, face SDKs, foot scanning, and friction-mining) with direct
fetches of primary sources (privacy policies, license files, vendor research
pages). The session's web-search budget was exhausted partway through
(200/200), so several planned queries — dedicated progress-photo apps
(Progression, Strongr Fastr), hair-loss tracking apps, posture-app deep dives,
and a live Reddit crawl — could not be run this pass. Those gaps are flagged
explicitly in §7 rather than filled from model memory dressed up as research.
Reddit itself is not fetchable via WebFetch in this environment (confirmed:
`www.reddit.com` fetch is blocked), so all "friction mine" evidence below comes
from App Store/Play Store review text, vendor knowledge-base admissions, and
peer-reviewed studies' discussion sections — not raw Reddit threads. Where a
finding is anecdotal-but-sourced it is tagged `[anecdotal]`.

---

## 1. Scope

This dossier maps the commercial and consumer-product landscape adjacent to a
question-conditioned, on-device, longitudinal human-measurement system: 3D/2D
body scanners and body-measurement apps, photo-based body-composition
estimators, progress-photo trackers, skin-analysis SDKs and apps, face-analysis
SDKs, foot scanners, and (thinly, given the search-budget cutoff) posture and
hair-tracking tools. For each meaningful product it records what is measured,
the capture protocol, claimed vs. independent accuracy, repeatability evidence
(the metric this whole program cares about), licensing exposure of any
underlying open model (SMPL/SMPL-X-class traps), whether imagery leaves the
device, and real-user friction pulled from store reviews and vendor admissions.

Boundary: this file does NOT re-derive the open-source CV primitives
(MediaPipe, OpenPose, segmentation models) in depth — that belongs to the
`capabilities/*` dossiers (body, face, segmentation, geometry). Here they
appear only as comparison points against commercial vendors, and only far
enough to flag license traps a commercial competitor might be quietly resting
on. Nor does it re-litigate our own prototype's classical-CV approach
(`src/analysis/`, `src/goals/`) beyond using it as the yardstick for "what
remains unsolved after this vendor."

---

## 2. Candidate table

Kind legend: `commercial-sdk`, `commercial-api`, `commercial-hw` (proprietary
hardware + software bundle), `consumer-app`, `oss-model` (referenced for
license-trap comparison only).

| Name | Kind | Category | Capture protocol (claimed) | Platform | Privacy model | Verdict |
|---|---|---|---|---|---|---|
| ZOZOFIT / ZOZOSUIT | consumer-app + commercial-hw | body measurement | Marker suit ($200+), phone camera, multi-angle capture, ~seconds | iOS/Android + proprietary suit | Imagery + body data leave device, sent to ZOZO servers, cross-border transfer (Japan/US/NZ/Vietnam) [vendor, privacy policy] | HOLD |
| Bodygram | commercial-api | body measurement | 2 photos (front + side), tight clothing implied | Server API, iOS/Android SDK | Server-side processing (photos posted to Bodygram API) | ASSESS |
| 3DLOOK Mobile Tailor | commercial-api | body measurement | 2 photos, guided real-time capture | Server API + mobile SDK | Server-side (uploads for processing) | ASSESS |
| Styku S100 / Styku app | commercial-hw + consumer-app | body scan + composition | In-booth 360° turntable scan (hardware) OR phone app scan; tens of seconds | iOS app + dedicated kiosk hardware | Kiosk: local capture, processed via Styku cloud | HOLD (kiosk) / ASSESS (app) |
| Fit3D ProScanner | commercial-hw | body scan + composition | In-booth rotating platform scan, ~40s, tight clothing | Dedicated kiosk hardware | Cloud-processed, gym-operated device | HOLD (friction: studio hardware) |
| Naked Labs (Naked / Naked 3D Fitness Tracker) | commercial-hw | body scan + composition | Home mirror + scale, 3 IR depth sensors, rotate in place | Dedicated proprietary hardware | Service discontinued 2023-10-31 | REJECT (defunct) |
| Visbody (S30/M30) | commercial-hw | body scan + BIA composition | Booth scan + BIA handles, ~32s | Dedicated kiosk hardware | Vendor-operated, gym context | HOLD (studio hardware) |
| Size Stream SS20 | commercial-hw | body scan | Booth scan, ~8s capture / ~90s total, non-contact depth sensors | Dedicated kiosk hardware | Vendor/clinic-operated | HOLD (studio hardware) |
| Evolt 360 | commercial-hw | BIA body composition | Handheld electrodes + standing plates, ~50s, requires bare feet/hands, fasted-state recommended | Dedicated kiosk hardware | Local device + cloud sync to app (sync failures reported) | HOLD (hardware + protocol strictness) |
| Prism Labs (Prism app / Naked Lens SDK) | commercial-api + consumer-app | monocular body scan + composition | Short video, single phone, "10 seconds" claimed | iOS/Android/Web SDK, consumer app | Imagery/video explicitly leaves device to Prism cloud for processing per privacy policy — contradicts "privacy-first" marketing | ASSESS (best-in-class capture friction, but NOT privacy-preserving) |
| Amazon Body Labs / Made-to-Measure | commercial-api (defunct as consumer product) | body measurement | N/A (acquired 2017, folded into Amazon internal tooling) | N/A | N/A | REJECT (dead end, tech absorbed not licensed) |
| Perfect Corp (YouCam) Skin Analysis API | commercial-api | face skin analysis | Single selfie | REST API, MCP support, web/mobile SDKs | Server-side (photo uploaded to API) | ASSESS |
| Haut.AI | commercial-api | face skin analysis | Single selfie | Server-to-server API | Server-side | ASSESS |
| Revieve | commercial-api | face skin analysis + VTO | Single selfie | Modular SDK, cloud backend | Server-side (SaaS) | ASSESS |
| Orbo AI | commercial-api | face skin analysis + VTO | Single selfie, real-time | SDK across web/mobile/kiosk/mirror | Server-side implied | ASSESS |
| Miiskin | consumer-app | mole/skin tracking | Guided full-body + close-up photos, manual capture | iOS/Android | App-local photo library + optional teledermatology upload | TRIAL (best-in-class alignment/comparison UX for our longitudinal use case) |
| SkinVision | consumer-app | skin cancer risk screening | Single lesion photo + ruler/coin for scale | iOS/Android | Server-side AI + teledermatology review | HOLD (diagnostic, not measurement; regulatory-class product) |
| Canfield VISIA (Complexion Analysis) | commercial-hw | clinical skin imaging | Standardized studio camera system, controlled lighting/multispectral, in-clinic | Dedicated hardware+software system | On-premises clinical system | HOLD (studio hardware, not consumer) |
| TroveSkin | consumer-app | acne/skin tracking + routine log | Selfie capture, "better quality pictures" guided | iOS/Android | App + AI backend (unclear on-device vs cloud) | ASSESS |
| Banuba Face AR SDK | commercial-sdk | face tracking/landmarks | Real-time video, 68 pts, on-device | iOS/Android/Web/Unity/RN/Flutter | On-device (real-time engine runs locally per vendor) | TRIAL (as a face-tracking primitive, not a measurement system) |
| DeepAR SDK | commercial-sdk | face/body AR tracking | Real-time video, on-device | iOS/Android/Web/Unity | On-device rendering; MAU-metered licensing, not imagery upload | TRIAL (primitive only) |
| Google ML Kit Face Detection/Mesh | commercial-sdk (free) | face detection/mesh | Real-time, on-device | Android/iOS | Fully on-device, no image leaves device [vendor] | ADOPT-adjacent (primitive, see capabilities/face) |
| Apple Vision framework (face landmarks, body pose) | os-api | face/body landmarks | Still image or live camera, on-device | iOS/macOS only | Fully on-device (OS framework) | ADOPT-adjacent (primitive, iOS-only) |
| MediaPipe Pose/Face Landmarker | oss-model | pose/face landmarks | Real-time, on-device | Cross-platform (Android/iOS/Web/desktop) | On-device; Apache-2.0 code, model-weight license not explicit on docs page (see §6 trap note) | ADOPT-adjacent (primitive, cross-platform) |
| Face++ (Megvii) | commercial-api | face recognition/attributes | Single photo, server API | REST API | Server-side, China-based vendor (data-residency concern) | HOLD (geopolitical/privacy exposure) |
| Aetrex Albert / Albert 2 Pro | commercial-hw | foot 3D scan | In-store kiosk, Intel RealSense depth camera, ~10s per foot | Dedicated retail kiosk hardware | Retail-operated, cloud-synced to Aetrex/FitAI | HOLD (studio hardware, retail-only) |
| Volumental | commercial-hw | foot 3D scan | In-store kiosk scan | Dedicated retail kiosk hardware | Retail-operated | HOLD (studio hardware; accuracy specs UNVERIFIED this pass) |
| Nike Fit | commercial-api (retail feature) | foot sizing via AR | Phone camera, AR overlay, ~13 data points, no dedicated hardware | iOS/Android (in Nike/SNKRS app) | Server-side (AI model improves from aggregate scans) [vendor] | ASSESS (best-in-class: monocular phone-only, no kiosk) |
| SMPL / SMPL-X (Meshcapade / MPI) | oss-model | parametric body/face mesh (underlying tech many vendors may use) | N/A — a model, not a capture app | Research code, cross-platform | N/A | REJECT for our direct use (non-commercial weights) — but flagged as the license trap other vendors may be quietly resting on |

Categories not usefully populated this pass due to search-budget exhaustion:
Progression app, Strongr Fastr, dedicated hair-loss/hairline tracking apps,
dedicated posture-only apps (PostureScreen etc.), Luxand FaceSDK, VisageSDK,
Neurotechnology, Snap Camera Kit, LEOMO, Arbrea Labs. See §7 for what to run
next.

---

## 3. Per-candidate detail

### 3.1 ZOZOFIT / ZOZOSUIT

- URL: https://zozofit.com/, https://corp.zozo.com/en/measurement-technology/,
  privacy policy https://zozofit.com/pages/privacy-policy — accessed
  2026-08-28.
- What it measures: ~15-20 body circumferences/lengths, body fat %, BMI,
  weight-trend overlay, from a marker-dot suit ("ZOZOSUIT") photographed by
  the phone's own camera app across several angles.
- Capture protocol: buy a $200+ single-use-size marker suit, put it on,
  capture from the app (rotate through several angles). ZOZO states ~20,000
  fiducial markers per average-size suit in the current-generation suit
  (6mm dots) vs. ~2mm dots / far fewer markers in the original 2017-era
  ZOZOSUIT that flopped commercially [vendor,
  https://help.zozofit.com/hc/en-us/articles/23193044161811, accessed
  2026-08-28].
- Accuracy claims: "average error of 3.7mm compared to a 3D laser scanner"
  and "margin of error of 0.4cm depending on location" [vendor,
  https://help.zozofit.com/hc/en-us/articles/23193044161811]. No independent
  replication of these two numbers was found this pass.
- REPEATABILITY: no published TEM/ICC/CV data found from ZOZO. What exists
  instead is user-reported scan-rescan drift: one App Store reviewer reports
  "measurements might vary up or down 2 inches from week to week"
  [anecdotal, App Store review via justuseapp.com mirror, accessed
  2026-08-28], and another lost 42 lb over three months while the app showed
  "very little change in the inches lost" [anecdotal, same source]. A third
  reviewer reports the scanner reading 31% body fat against a separate smart
  scale's 41% [anecdotal]. These are two different failure modes bundled
  together (day-to-day noise, and disagreement with an unrelated
  BIA device) — neither is a controlled repeatability study, but the
  magnitude (2 inches on a circumference, in a $200+ hardware product
  marketed on precision) is a serious longitudinal-sensitivity red flag if
  representative.
- Known failure modes (from reviews): the app frequently fails to detect the
  suit at the recommended 6-foot distance ("Not detected... Not detected"
  after ~40 minutes of repositioning) [anecdotal]; ongoing subscription
  required on top of hardware purchase (~$100/yr) [anecdotal,
  reviewer "MinnaB"].
- Privacy: body-scan images and derived measurements are sent off-device to
  ZOZO and may be transferred to Japan, the US, New Zealand, and Vietnam
  [vendor, privacy policy, quoted verbatim above]. No retention period is
  specified.
- Capture friction: requires purchasing single-size disposable hardware,
  putting on a full-body marker suit, standing still while photographed from
  multiple angles at a specified distance — high friction relative to our
  target of "photograph a body part in seconds with no special gear."
- What it eliminates / what remains: proves fiducial-marker suits CAN reach
  sub-cm circumference accuracy against a laser-scanner reference — but the
  suit-purchase-per-user-size friction and real-world detection failures are
  exactly the two costs our product must avoid. Nothing here helps with
  markerless, garment-free, single-camera capture.

### 3.2 Bodygram

- URL: https://www.bodygram.com/en/platform,
  https://developers.bodygram.com/estimations/ (marked deprecated on
  fetch, redirects conceptually to docs.bodygram.com) — accessed 2026-08-28.
- What it measures: full body circumference/length set plus body composition,
  "Body2Fit" sizing recommendations, standardized to ISO 8559 [vendor].
- Capture protocol: exactly 2 photos, front + side view, of the user
  [vendor, developers.bodygram.com]. This is a genuinely low-friction
  protocol — one of the best in the survey on the friction axis.
  UNVERIFIED: clothing requirement (tight clothing is implied by the
  category norm, but not confirmed on the fetched page); whether processing
  is on-device or server-side (page did not state this, and the API-based
  architecture strongly implies server-side upload of both photos).
- Accuracy claims: "99% accuracy compared to professional human tailors"
  [vendor, marketing copy found via search, exact source page not
  independently re-verified this pass — treat as a vendor number without a
  disclosed protocol]. No sample size, no reference standard, no CI given
  in any material this pass surfaced.
- REPEATABILITY: no published data found. This is a meaningful gap for a
  vendor explicitly selling "Wellness | Track your customers' wellbeing over
  time" as a product line — a longitudinal use case with no disclosed
  test-retest number.
- Privacy: photos are uploaded to the Bodygram Estimation API (server-side);
  this is a two-photo cloud upload, i.e., imagery leaves the device.
- Capture friction: excellent (2 photos, no special hardware) — this is the
  friction profile our product should be benchmarked against for body
  metrics, even though the backend is cloud not on-device.

### 3.3 3DLOOK Mobile Tailor

- URL: https://3dlook.ai/mobile-tailor/, https://3dlook.ai/pricing/ —
  accessed 2026-08-28.
- Capture protocol: 2 photos with real-time pose/quality guidance
  (guided capture, live feedback on framing/clothing/environment) [vendor].
- Accuracy claims: "~96-97% accuracy vs. manual measurements," "95%+
  repeatability," "3.5% average weight-prediction error" [vendor — exact
  protocol behind these numbers not disclosed on the pages fetched this
  pass; no independent replication found].
- REPEATABILITY: the "95%+ repeatability" figure is the only vendor in this
  survey that states a headline repeatability number at all, but it is
  presented as a bare percentage with no ICC/CV/TEM/units, no sample size,
  and no protocol description — treat as an unverifiable marketing claim,
  not a scientific repeatability metric, despite using the right vocabulary.
- Privacy: 2-photo upload to 3DLOOK's cloud pipeline (this is explicitly an
  API/SDK product for partner integration, not an on-device library).
- Capture friction: excellent (2 photos, guided, tight clothing required per
  category norm) — same tier as Bodygram.
- What it eliminates / remains: both Bodygram and 3DLOOK prove that
  2-photo, front+side, guided capture is commercially viable for
  circumference-level accuracy at scale (they both cite hundreds of
  retail/apparel customers). Neither publishes real repeatability data, and
  neither runs on-device — this is the gap our on-device pipeline is built
  to fill, IF our repeatability is actually validated (currently it is not,
  per the capabilities/body dossier).

### 3.4 Styku (S100 kiosk + phone app)

- URL: https://www.styku.com/, pilot validation PDF referenced at
  styku.com/hubfs/Styku%20Phoenix%20-%20Pilot%20Validation%20Study-1.pdf —
  accessed 2026-08-28 (PDF not independently re-fetched this pass, cited via
  search summary; treat title/existence as vendor-published `[vendor]`
  pending direct read).
- Independent validation (this one is the crown jewel of the whole
  category): "Reliability and Minimal Detectable Change of the Styku 3D
  Body Scanner" [paper, ResearchGate/PubMed indexed] reports, from search
  summary: within-day ICC = 0.997 and MDC90 = 1.1% for body fat %;
  between-day (single scan) ICC = 0.989, MDC90 = 2%. For 21 circumference
  sites, 10 of the within-day ICCs were ≥0.99 and 20 of the 21 MDC90 values
  were <2cm [paper, exact citation not fully resolved to a DOI this pass —
  flagged for follow-up]. A separate paper, "Reliability of the Styku 3D
  Whole-Body Scanner for the Assessment of Body Size in Athletes"
  [paper, ResearchGate], and a DXA-comparison paper report fat-free mass and
  fat mass differences of 1.2±3.4 kg and 1.3±3.4 kg vs. DXA with CCC=0.97
  [paper]. Important caveat surfaced in the same literature: "segment
  lengths, body fat, and bone measures were NOT valid" even though
  circumferences and lean mass WERE — so accuracy is metric-specific, not a
  blanket "Styku is accurate" claim [paper].
- REPEATABILITY: this is the single best-documented repeatability record in
  the entire survey — MDC90 (smallest detectable change at 90% confidence)
  numbers by name, which is exactly the statistic our product needs and
  currently lacks for its own pipeline. Worth acquiring the full PDFs for
  the capabilities/body and capabilities/statistics dossiers.
- Capture friction: kiosk hardware, ~turntable-style scan, tens of seconds,
  requires visiting a gym/clinic with the unit installed — high friction,
  disqualifying for a daily/weekly self-serve product, but the existence of
  a companion "Styku – Your Fitness in 3D" iOS app (id1626065310) suggests a
  phone-only capture mode also exists; protocol for that mode is UNVERIFIED
  this pass.
- Privacy: kiosk-operated, presumably cloud-processed and stored per-gym;
  no consumer-facing privacy policy for the phone app was fetched this pass.

### 3.5 Fit3D ProScanner

- URL: https://www.fit3d.com/accuracy-research/ (multiple sub-pages) —
  accessed 2026-08-28.
- Accuracy/repeatability: vendor research page claims ICC 0.971–0.997 across
  systems, %CV 2.5–4.3% for total fat mass and 0.7–1.4% for total fat-free
  mass [vendor, but citing what appears to be a peer-reviewed methodology —
  the underlying %CV precision numbers look like genuine repeatability
  statistics, not marketing prose; still tagged `[vendor]` because it is
  hosted and selected by Fit3D itself, pending a direct non-Fit3D-hosted
  read of the source paper]. A ScienceDirect paper independently indexed
  (S000291652366054X) covers "Accuracy and Precision of 3-dimensional
  Optical Imaging for Body Composition by Age, BMI, and Ethnicity" — the
  correlation with DXA over time in an intervention-study context was 0.86
  (fat mass) and 0.75 (fat-free mass) [paper] — notably weaker than the
  same-day repeatability numbers, which is the expected and important
  pattern: same-day precision is much better than longitudinal agreement
  with a different gold-standard instrument, and 0.75-0.86 correlation for
  tracking real body-composition CHANGE over weeks-to-months is only
  moderate.
- Capture friction: dedicated in-gym rotating-platform kiosk, ~40 seconds,
  tight clothing — same high-friction, hardware-locked category as Styku.
- What it eliminates / remains: this is the strongest existing evidence that
  optical body scanning CAN track composition change over an intervention
  timeline with moderate-to-good correlation to DXA — useful as an existence
  proof, worthless as a friction template (studio hardware is exactly what
  we must not require).

### 3.6 Naked Labs — REJECT, but instructive

- The most direct home-hardware analog to "measure yourself at home
  regularly" (rotating mirror + scale, 3 IR depth sensors, claimed accuracy
  "within 15mm" per aggregator summary [aggregator/secondary source, not a
  vendor page — treat as unverified pending a primary citation]).
  Discontinued permanently 2023-10-31 [secondary source aggregation of the
  shutdown; primary Naked Labs shutdown notice not independently fetched
  this pass]. Kill reason: business failure of a hardware-dependent, in-home
  scanning device even with $14M Series A funding — direct evidence that
  the "install a scanner in your home" business model is hard to sustain
  even when it removes the studio-visit friction, likely because of BOM cost
  + a single-purpose device competing against the phone already in every
  pocket. This is a strong argument FOR the phone-only thesis.

### 3.7 Prism Labs (Prism / "Naked Lens" SDK)

- URL: https://www.prismlabs.tech/, developers page, privacy policy —
  accessed 2026-08-28.
- Capture protocol: vendor claims a single short video captured on a phone,
  ~10 seconds, no special hardware, no marker suit [vendor]. This is the
  best capture-friction story of any body-scanning vendor surveyed —
  monocular, single video clip, seconds not minutes.
- Accuracy claims: "independently validated by Texas Tech University for
  laboratory-grade accuracy" and "7 publications in peer-reviewed journals"
  [vendor claim of independent validation — the underlying papers were not
  independently located and read this pass; treat the EXISTENCE of academic
  validation as plausible given Prism's public research partnerships, but
  the specific numbers are UNVERIFIED until the papers are pulled].
- **Privacy — this is the single most important finding in this vendor
  survey for our product thesis.** Despite marketing language ("Why Prism"
  page emphasizes privacy), the actual privacy policy states in plain
  language: "the Customer sends Prism images or videos of you and related
  data" and that Prism "may share the scans and other data with affiliates
  and other service providers... such as providers of data storage" [vendor,
  privacy policy, fetched verbatim 2026-08-28]. Facial-geometry scans are
  retained for up to 3 years after last use, or until the collection
  purpose is satisfied — whichever is EARLIER, meaning 3 years is a ceiling,
  not a guarantee of prompt deletion [vendor, privacy policy]. In short:
  Prism Labs is architecturally a cloud-processing vendor with excellent
  capture friction and an explicit body/face-imagery upload pipeline — the
  opposite of our no-egress commitment, wrapped in language ("privacy-first")
  that would mislead a user who did not read the policy. This is exactly
  the "large architectural cost" the mandate asked us to call out.
- SDK/pricing: iOS/Android/Web SDKs, billed per active user/month
  (unique user IDs with ≥1 scan that month), unlimited scans per user
  included, 90-day sandbox for evaluation [vendor, developers page]. Exact
  dollar pricing not published; UNVERIFIED without a sales contact.
- What it eliminates / remains: proves single-video, no-hardware, ~10-second
  capture is commercially achievable for full-body composition — this is
  the friction bar our own capture protocol should be measured against.
  What remains completely unaddressed by Prism: on-device processing. If we
  can match anywhere close to Prism's capture friction while keeping
  everything local, that is a genuine, defensible differentiation, not just
  a privacy nice-to-have.

### 3.8 Evolt 360 (BIA body composition kiosk)

- URL: https://knowledge.evolt360.com/knowledge/evolt-360-technology-accuracy-scanning-conditions
  — accessed 2026-08-28.
- Accuracy/repeatability: vendor claims 98-99% repeatability "consistent
  with validated peer-reviewed BIA research" [vendor] but an independent
  synthesis found no peer-reviewed Evolt-360-specific DXA comparison paper
  with a named n / MAE [independent, business.shapescale.com review article
  — itself a competitor's content-marketing page, so treat with caution,
  but the absence claim ("no peer-reviewed Evolt 360 vs DXA paper with a
  named n/MAE") is a checkable negative and is plausible given how BIA
  device validation typically works: manufacturers validate the
  impedance-to-composition algorithm class, not each specific consumer
  product SKU].
- **Friction/failure mine (direct hit):** Evolt's own knowledge base admits
  that "a 4-11 lb (2-5 kg) total body water swing will move skeletal
  muscle, fat mass, and body fat % even when the client did not gain fat or
  lose muscle" [vendor admission, quoted verbatim] — this is a vendor
  voluntarily documenting that hydration state, not true body-composition
  change, is often the dominant source of scan-to-scan movement. That is
  precisely the "epsilon(t) moves with hydration" failure mode our mandate
  calls FATAL for longitudinal tracking, admitted by the vendor itself.
  Additional review-mined complaint: "the recurring 1-star theme is scans
  that never sync" — app/cloud-sync reliability problems separate from the
  measurement science [anecdotal, aggregated from Trustpilot-style review
  mining via business.shapescale.com].
- Capture friction: requires bare feet + hands on electrode plates/handles,
  standardized pre-scan conditions (fasted, hydrated consistently, same time
  of day) — BIA is protocol-sensitive in a way that is a genuine friction
  and repeatability cost, distinct from a camera-only method.

### 3.9 Skin analysis SDKs (Perfect Corp / Haut.AI / Revieve / Orbo)

All four vendors follow the same shape: single-selfie capture, server-side
processing, 15-200+ "facial biomarkers"/"skin concerns" scored per photo,
enterprise B2B pricing not published publicly, and B2C framing ("dermatologist
grade," "matches clinician grading") that is **entirely vendor-asserted** in
every source surfaced this pass — no independent, peer-reviewed head-to-head
of these four consumer-facing skin-analysis APIs against dermatologist grading
or against each other was found.

- Perfect Corp YouCam Skin Analysis API — https://yce.perfectcorp.com/ai-api,
  https://docs.perfectcorp.com/develop/introduction, accessed 2026-08-28.
  Claims: single selfie, 15+ skin concerns scored in seconds, MCP-native
  integration, 1,000 free API credits (~$179 value) [vendor]. Exact per-call
  pricing tiers exist at /ai-api/api-pricing but were not extractable from
  the fetched page content this pass — UNVERIFIED dollar figures.
  REPEATABILITY: no published data found.
- Haut.AI — https://haut.ai/product/ai-skin-analysis, accessed 2026-08-28.
  Claims: trained on 3M+ images, "98% accurate," 150 facial biomarkers, 94
  algorithms, validated by dermatologists to be "comparable to trained
  clinician grading" [vendor — "98% accurate" has no stated task, ground
  truth, or CI, i.e. it is not a falsifiable number as written].
  REPEATABILITY: no published data found.
- Revieve — https://www.revieve.com/platform/skincare/ai-skin-diagnostics,
  accessed 2026-08-28. Claims: 200+ metrics, "dermatologist-grade precision"
  [vendor, unfalsifiable as stated], 60M+ users (scale claim, not accuracy
  claim). REPEATABILITY: no published data found.
- Orbo AI — https://blog.orbo.ai/skincare-api/, accessed 2026-08-28. Claims:
  200+ facial landmarks, 15-20 skin parameters, trained/tested "across
  varied skin tones" [vendor]. REPEATABILITY: no published data found.

Cross-cutting finding: **not one of the four major consumer/B2B skin-analysis
API vendors publishes a test-retest, ICC, or smallest-detectable-change number
for its own skin score**, despite all four explicitly selling "track your skin
over time" as a value proposition (Revieve: "Skin Transformation Experience";
Haut.AI: repeat-customer skincare personalization). This absence, repeated
across four independent vendors in the same product category, is itself one
of the most important findings of this whole survey: the entire commercial
skin-analysis-API market has not been made to show its longitudinal-repeatability
homework, which is exactly the axis our product claims to compete on. If we can
produce even a modest, honestly-reported TEM/ICC for our on-device redness/
texture pipeline, we would be citing a number that no incumbent in this
sub-market currently publishes.

### 3.10 Miiskin (mole/skin change tracking — closest philosophical peer)

- URL: https://miiskin.com/, App Store id1214795331, accessed 2026-08-28.
- What it does differently from the "AI score" vendors above: Miiskin's
  core mechanic is deliberately NOT a single-shot AI diagnosis — it is
  photo alignment/registration and side-by-side visual comparison over
  time, explicitly built for "your dermatologist told you to monitor a
  specific mole over months" [independent review commentary,
  leafsnap.com, treat as secondary/blog-tier per contract]. This is
  architecturally the closest existing consumer product to our product
  thesis (register the SAME physical target across sessions and let the
  human/AI compare), just scoped to skin/moles rather than universal body
  measurement.
- Accuracy/validation: "first AI-based app dermatologically accredited by
  the Skin Health Alliance" [vendor], recommended in 130+ clinics [vendor].
  A quality-control datum worth keeping: "a blurred image is detected 40%
  of the time, and 95% of these were retaken by the patient" [vendor] — a
  concrete, if vendor-sourced, capture-quality-gate statistic.
  Independent commentary is blunt about ceiling: "no consumer mole-check
  app currently matches the diagnostic accuracy of an experienced
  dermatologist using a dermoscope" [independent/secondary,
  leafsnap.com].
- REPEATABILITY: no formal ICC/TEM published; the product's entire value
  proposition is registration + human visual comparison rather than a
  scored metric, which sidesteps rather than answers the repeatability
  question.
- Capture friction: manual photography, full-body mapping mode plus
  close-ups, no special hardware — low friction, but NOT automated
  registration-and-metric extraction, which is the gap our compiler fills.
- What it eliminates / remains: proves users will do repeat structured
  self-photography for a specific worry-spot over months if the UI reduces
  friction (alignment guides, side-by-side diffing) — validates our core
  UX pattern for "track this exact patch of skin" queries. What Miiskin
  does NOT do: turn the comparison into a quantified trend line (blob
  count, redness index, area) — it stays qualitative/visual, which is
  where our `src/analysis/` lesion-blob-count pipeline is a genuine step
  beyond the market leader in this exact niche.

### 3.11 SkinVision (regulated skin-cancer screening — adjacent, not a direct competitor)

- Independent validation is unusually rich for this category because it is
  a regulated medical device in some markets: a 2020 systematic review
  found sensitivity 80% (95% CI 63-92%) / specificity 78% (67-87%) across 3
  studies (n=267, 66 malignant/premalignant lesions) [paper, PMC7190019]; a
  2022 prospective multicenter study found sensitivity 86.9% / specificity
  70.4% [paper, PubMed 35124665]; a newer (2026-indexed) prospective
  British Journal of Dermatology study (n=1,458, enrolled 2021-2023)
  evaluated the CNN-plus-teledermatology pipeline against final clinical/
  histopathological diagnosis [paper, PubMed 41701029]. This is the deepest
  independent-validation trail of ANY product in this entire survey —
  because skin-cancer screening is a regulated-outcome claim, not a
  wellness metric, so it attracts real clinical trials.
- Relevance to us: SkinVision measures malignancy RISK, not a
  longitudinal size/color trend per se, so it is not a direct competitor
  to a "has this mole changed" measurement compiler — but its multi-cohort
  validation trail is the standard of evidence our own lesion-tracking
  claims should be measured against, and the standard we are nowhere near
  meeting today.

### 3.12 Canfield VISIA (clinical skin-imaging system)

- Two peer-reviewed reproducibility papers were found this pass (PMC9762175,
  and the wrinkle/skin-age reproducibility study cross-indexed via
  Publisso/ResearchGate). Protocol: standardized studio camera, threefold
  repeated front captures in session 1, recapture at 4 weeks [paper].
  Finding: "satisfactory precision" for repeated captures of facial
  wrinkles, but "absolute scores should be preferred over percentiles owing
  to their better precision" [paper] — i.e., VISIA's own percentile-ranking
  output (how it's usually shown to patients) is LESS repeatable than its
  raw underlying scores. This is a directly transferable lesson: if our
  compiler ever normalizes a raw measurement into a percentile or
  categorical "score" for user-facing display, that transformation can
  silently destroy the very test-retest stability the raw number had.
- Capture friction: studio hardware, standardized multispectral/UV/
  cross-polarized lighting, clinic-only — disqualifying for our product,
  useful only as an accuracy/repeatability reference ceiling.

### 3.13 Face/body on-device primitives (Google ML Kit, Apple Vision, MediaPipe)

These three are not "competitors" in the product sense — they are the
substrate a competitor (or us) would build on. Included here because the
mandate explicitly named them and because their licensing/privacy posture is
directly relevant to a build-vs-buy decision for the face/body capabilities.

- Google ML Kit Face Detection/Mesh: fully on-device, real-time, FAST/
  ACCURATE mode toggle, minimum face size 100x100px (200x200px for contour
  detection) [vendor docs, developers.google.com]. No accuracy/repeatability
  numbers published by Google in the docs surfaced. Free, no MAU pricing —
  a genuine zero-cost, zero-egress primitive for face detection/landmarking,
  though it is a detector/mesh, not a measurement system.
- Apple Vision framework: on-device, 76-point face landmark constellation
  in the latest OS revision, up to 19-point body pose, per-point confidence
  scores (an advantage over ARKit's live-only body pose, which has no
  confidence values) [vendor docs, developer.apple.com]. iOS/macOS-only —
  a hard platform constraint if the product needs to run on Android/web too.
  Documented failure modes acknowledged by Apple itself: degraded
  performance when the subject is bent over, occluded by flowing clothing,
  partially occluded by another person, or near frame edges [vendor docs] —
  directly relevant list of failure modes to test against in our own body
  pipeline.
- MediaPipe Pose/Face Landmarker: Apache-2.0 code (confirmed by direct fetch
  of the LICENSE file), cross-platform (Android/iOS/Web/desktop), 33 body
  landmarks, three model-size variants (lite/full/heavy) at 224x224 or
  256x256 input resolution, float16 [vendor docs]. **Model-weight license
  is NOT explicitly stated on the docs page or in the top-level LICENSE
  file** — this is exactly the class of gap the mandate warned about (code
  license ≠ weight license) and it needs a follow-up probe (check the model
  card / model zip's bundled license, not just the repo root) before ADOPT.
  Flagging as UNVERIFIED rather than assuming Apache-2.0 covers the weights.

### 3.14 Foot scanners (Aetrex Albert, Nike Fit)

- Aetrex Albert / Albert 2 Pro: Intel RealSense depth camera, 360° scan in
  ~10 seconds, claimed accuracy "to a millimeter" / "1/10 mm" depending on
  source [vendor, multiple pages, numbers are inconsistent between Aetrex's
  own pages — 1mm vs 0.1mm is a 10x discrepancy worth flagging rather than
  averaging]. Retail-kiosk-only hardware; no consumer take-home option.
  REPEATABILITY: no published data found.
- Nike Fit: phone-camera AR scan, no dedicated hardware, ~13 data points
  per foot, claimed accuracy "close to 2mm" [vendor, Forbes/Gear Patrol
  coverage of the 2019 launch — treat as secondary press coverage of a
  vendor claim, not a vendor primary source directly fetched this pass].
  This is the best capture-friction story in the foot-scanning category:
  phone-only, seconds, no hardware — structurally identical to what our
  product needs for foot-adjacent queries, and evidence that a major brand
  judged phone-only monocular capture "good enough" to ship broadly.
  REPEATABILITY: no published data found; "the more people use it, the
  more accurate it becomes" [vendor] is a claim about a population-level
  ML model improving, not about any individual user's scan being
  repeatable over time — a distinction Nike's own marketing blurs and we
  should not.

### 3.15 License-trap check: SMPL / SMPL-X

- Directly fetched and confirmed via the MPI license page and the smplx
  GitHub LICENSE file (both 2026-08-28):
  - SMPL: commercial use, including "incorporation in a commercial product"
    or "use in a commercial service," is explicitly prohibited under the
    default license; commercial licensing is brokered separately through
    Meshcapade.
  - SMPL-X: same non-commercial-research-only structure, additionally
    prohibiting commercial, pornographic, military, or surveillance use,
    and prohibiting training any algorithm for commercial exploitation
    using the SMPL-X data/software. Copyright sits with the Max-Planck-
    Gesellschaft; redistribution requires written permission.
- Why this matters for a vendor-map dossier and not just a capability
  dossir: several body-scanning vendors in this survey (3DLOOK, Bodygram,
  and the broader "fit tech" industry) are known in the wider literature to
  build on SMPL-family body models for their internal 3D reconstruction
  pipelines. NONE of the vendor pages fetched this pass disclosed their
  underlying body-model technology or its license, which is itself the
  point: a vendor's accuracy claims may rest on a model whose commercial
  license they had to separately negotiate (and which we would ALSO have
  to separately negotiate if we ever adopted a SMPL-family mesh instead of
  our own silhouette-width approach). This is UNVERIFIED as to which
  specific vendors use SMPL — flagged as an open question for the body
  capability dossier, not asserted as fact here.

---

## 4. Compositions

- **BEST MONOLITHIC (buy one vendor, ship fastest)**: none of the surveyed
  vendors is monolithic across body+skin+face+foot in a way that matches our
  scope; the closest single-vendor spread is Perfect Corp (skin analysis +
  virtual try-on + generative beauty in one API family), but it has zero body
  or foot coverage and is entirely cloud-processed — disqualifying under our
  no-egress commitment if adopted as-is.
- **BEST COMPOSED (assemble primitives ourselves)**: Apple Vision (iOS) +
  MediaPipe (cross-platform fallback) for face/body landmarks, layered under
  our existing classical-CV silhouette/YCbCr pipeline — this is close to what
  the repo already does, and this survey found nothing that beats "on-device
  landmarking primitive + our own metric layer" once egress is a hard
  constraint.
- **BEST COMMERCIAL MVP (fastest path to a cloud-backed demo, egress
  permitting)**: Bodygram or 3DLOOK for body (2-photo protocol, real
  retail-scale deployment, lowest capture friction of any body vendor
  surveyed) + Perfect Corp or Haut.AI for skin — but this entire path
  requires abandoning the no-egress architecture, so it is a reference point
  for "what the friction-optimal cloud competitor looks like," not a real
  option for us.
- **BEST OPEN SELF-HOSTED**: MediaPipe Pose/Face Landmarker for the landmark
  layer (Apache-2.0 code, cross-platform, on-device) — PENDING confirmation
  of the model-weight license (see §3.13); if the weights turn out to be
  similarly permissive this is close to a clean ADOPT for the geometry
  substrate, still requiring our own metric/registration layer on top.
- **BEST MOBILE (single-view, seconds, no hardware)**: Prism Labs' capture
  protocol (single ~10-second phone video, no suit, no kiosk) is the
  friction benchmark to beat; Nike Fit is the second-best friction story
  (phone-only AR foot scan, no dedicated hardware). Both are cloud-backed,
  so "best mobile" here describes the UX target, not an adoptable backend.

---

## 5. Longitudinal verdict (aggregated across this surface)

The single clearest cross-vendor pattern: **precision/repeatability and
absolute accuracy are being reported inconsistently, and almost never both,
by the same vendor for the same product.** Styku and Fit3D (both
studio-hardware, both DXA-adjacent, both academically studied because they
sell into research/clinical channels) are the only vendors in this entire
survey with real ICC/MDC90/%CV numbers in the peer-reviewed literature. Every
phone-camera-based, low-friction, high-growth-potential vendor (ZOZOFIT,
Bodygram, 3DLOOK, Prism Labs) reports ZERO independently-verifiable
repeatability statistics, despite friction-optimized capture being exactly
the profile most vulnerable to pose/lighting/distance-to-camera noise between
sessions. This is the mandate's core hypothesis, independently confirmed by
the market: **the vendors with the best capture friction have the worst
disclosed repeatability evidence**, and the vendors with real repeatability
evidence (Styku, Fit3D) achieve it precisely by adding back the friction
(fixed-position kiosk, standardized lighting, tight clothing, turntable) that
a daily-use consumer product cannot tolerate.

Dominant error terms observed or vendor-admitted across the surface, by
category:
- Body (phone-based): pose variance, distance-to-camera, clothing
  compliance (ZOZOFIT detection failures at the "stand 6 feet away"
  instruction are a capture-protocol failure, not a measurement-algorithm
  failure — worth distinguishing in our own UX).
- Body composition (BIA, Evolt 360): hydration state, vendor-admitted as
  the dominant driver of scan-to-scan movement independent of true
  composition change — a textbook example of "epsilon(t) moves with
  hydration," explicitly flagged FATAL by our own mandate.
- Skin (VISIA): the display transformation itself (percentile vs. raw
  score) can degrade repeatability — a lesson for our own UI layer, not
  just the underlying CV.
- Body composition over longer (weeks-months) windows even for
  gold-standard-adjacent optical systems (Fit3D vs. DXA in intervention
  studies): correlation drops from same-day ICC ~0.99 to longitudinal
  r=0.75-0.86 — meaning even the best-in-class studio system loses fidelity
  once real time (and real physiological change, and real re-positioning)
  enters the picture. This tempers any assumption that "if we just had
  Fit3D's hardware, longitudinal tracking would be solved" — it would
  still only be moderately correlated with a true reference standard over
  a realistic tracking horizon.

Is bias stable or drifting, per vendor, where evidence exists: Styku/Fit3D
same-day bias appears stable (very high within-day ICC); their bias becomes
less stable across days/weeks (MDC90 essentially quantifies exactly how much
drift to expect, which is the right way to report this — a model for us to
copy). ZOZOFIT's user-reported 2-inch week-to-week swings, if representative,
describe an UNSTABLE (drifting) error term, which per the mandate's own
framing is the fatal failure mode, not the merely-imprecise one.

---

## 6. Kill list

- Naked Labs — abandoned (business shut down 2023-10-31); home-hardware
  model failed even with $14M funding.
- Amazon Body Labs / Made-to-Measure — abandoned as a consumer product
  (acquired 2017, tech absorbed internally, no longer a licensable vendor).
- SMPL / SMPL-X — research-only weights; commercial use requires a separate
  paid license through Meshcapade; canonical trap, not usable as-is.
- Styku S100 / Fit3D ProScanner / Visbody / Size Stream / Canfield VISIA —
  studio hardware, all disqualified on capture-friction grounds for a
  daily/weekly self-serve product, despite (for Styku/Fit3D) being the best
  validated products in the survey.
- Evolt 360 — hardware + strict pre-scan protocol (fasted, bare skin
  contact, consistent hydration) required for its own claimed repeatability;
  vendor-admitted hydration sensitivity undermines the "just scan more
  often" use case central to our product.
- Face++ (Megvii) — server-side-only API from a China-based vendor; data-
  residency/geopolitical exposure on top of the general cloud-egress
  disqualifier.
- ZOZOFIT / ZOZOSUIT — hardware dependency (proprietary marker suit,
  single-size purchase, ~$200 + ongoing subscription) plus user-reported
  detection failures and week-to-week measurement swings large enough to
  call the longitudinal signal into question; worse-than-open-primitive
  once camera-only pose estimation (MediaPipe/Vision) is available for free.
- Aetrex Albert / Volumental — retail-kiosk-only hardware, no consumer
  take-home path, no independent repeatability data found.
- SkinVision — out of scope as a direct competitor (regulated diagnostic
  classification, not a general measurement compiler), kept in the dossier
  only as an evidentiary standard, not a candidate to adopt or clone.

---

## 7. Open gaps

- **Search-budget cutoff**: dedicated progress-photo apps (Progression,
  Strongr Fastr), hair-loss/hairline-tracking apps, and posture-specific
  apps (e.g., PostureScreen Mobile) were named in the mandate but not
  reached before the session's web-search quota (200 calls) was exhausted.
  These should be the first follow-up pass — they are directly on-thesis
  (photo-registration + trend, exactly our product shape) and were the
  categories most likely to surface close philosophical peers to Miiskin.
- **Reddit is unfetchable** in this environment (`www.reddit.com` blocked
  by WebFetch). All "friction mine" evidence here comes from App
  Store/Play Store review mirrors and vendor knowledge-base admissions.
  A follow-up pass should use a tool/session with Reddit access, or pull
  review text via an App Store/Play Store scraping-compliant method, to
  fill in the category the mandate calls "the most valuable output" of this
  surface.
- **Bodygram/3DLOOK exact accuracy protocols**: both vendors cite
  percentage-accuracy numbers without disclosing sample size, reference
  standard, or measurement conditions on the pages fetched this pass; the
  underlying methodology pages (often gated behind a sales contact) were
  not reached.
- **Perfect Corp / Haut.AI / Revieve / Orbo exact API pricing**: none of the
  four skin-analysis vendors' pricing pages yielded extractable dollar
  figures this pass (either JS-rendered content not captured by WebFetch,
  or genuinely sales-gated). Needs a follow-up with either a rendered-browser
  fetch or direct vendor contact.
- **Which vendors build on SMPL/SMPL-X internally**: flagged as a real
  possibility (§3.15) but not confirmed for any specific vendor in this
  survey. Worth a targeted follow-up (patent filings, engineering blog
  posts, conference talks) before assuming any vendor's tech stack.
- **MediaPipe model-weight license**: Apache-2.0 confirmed for the code;
  the weight license was not stated on the docs page fetched. Needs a
  direct read of the model card / model zip metadata.
- **Nike Fit's current status**: confirmed NOT to be discontinued (unlike
  the unrelated Nike Adapt app, which was shut down in 2024 and was
  initially confused with Nike Fit during research) — but whether Nike Fit
  is still actively offered as of August 2026 was not freshly confirmed
  against a live Nike.com/app listing this pass.
- **Volumental accuracy specs**: category-relevant foot scanner named in
  the mandate; no accuracy or repeatability data surfaced this pass beyond
  its existence as an in-store kiosk competitor to Aetrex.
- **Patents**: the mandate asked for patent mining per vendor; only two
  patent documents surfaced incidentally (both assigned to Apple/related to
  "contextual augmented reality photo pose guidance," found while searching
  ARKit/Vision — US 11,509,819 and US 12,184,967) and were not read in
  depth or connected to a specific product claim. A dedicated patent-search
  pass (USPTO/Google Patents, vendor name + "body scan" or "skin analysis")
  is still needed for ZOZO, 3DLOOK, Bodygram, Styku, Fit3D, and Prism Labs
  specifically.

---

## 8. Sources

All accessed 2026-08-28 unless noted.

- https://help.zozofit.com/hc/en-us/articles/23193044161811-How-accurate-are-the-ZOZOFIT-measurements
- https://zozofit.com/ , https://zozofit.com/pages/privacy-policy
- https://corp.zozo.com/en/measurement-technology/
- https://apps.apple.com/us/app/zozofit-3d-body-scanner/id1636398776?see-all=reviews (via fetch, review text)
- https://www.bodygram.com/en/platform , https://developers.bodygram.com/estimations/
- https://developers.bodygram.com/measurements/definitions/
- https://3dlook.ai/mobile-tailor/ , https://3dlook.ai/pricing/ , https://3dlook.ai/about-us/
- https://commons.und.edu/cgi/viewcontent.cgi?article=1060&context=ehb-fac (Styku reliability, athletes)
- https://www.researchgate.net/publication/342900708 (Styku reliability, athletes)
- https://www.researchgate.net/publication/340632902 (Styku reliability + MDC)
- https://www.researchgate.net/figure/Test-retest-precision-of-3DO-and-DXA-measures (3DO vs DXA test-retest)
- https://www.styku.com/hubfs/Styku%20Phoenix%20-%20Pilot%20Validation%20Study-1.pdf (title only, not opened)
- https://business.shapescale.com/content/posts/styku-body-scanner-accuracy (secondary/competitor content, labelled)
- https://www.fit3d.com/accuracy-research/fit3d-dxa-comparison-research
- https://www.fit3d.com/accuracy-research/body-composition-analysis-teens
- https://www.fit3d.com/accuracy-research/balance-of-precision-and-accuracy
- https://www.fit3d.com/accuracy-research/fit3d-vs-dxa-body-composition
- https://www.sciencedirect.com/science/article/pii/S000291652366054X
- https://pmc.ncbi.nlm.nih.gov/articles/PMC11196706/
- https://www.dezeen.com/2018/09/12/naked-labs-3d-body-scanner-technology-design/amp/
- https://www.biospace.com/naked-labs-launches-world-s-first-3d-body-scanner-for-consumers-and-announces-14m-series-a-led-by-founders-fund
- https://nakedlabs.com/ , https://nakedlabs.com/shop/naked
- https://visbody.com/3d-body-scanner-in-fitness-sports/ , https://visbody.com/visbody-s30/ , https://visbody.com/visbody-m30/
- https://www.sizestream.com/ss20 , https://www.sizestream.com/faqs/
- https://www.manualslib.com/manual/2851526/Size-Stream-Ss20.html
- https://pmc.ncbi.nlm.nih.gov/articles/PMC8617044/ (child anthropometry, Size Stream comparison)
- https://yce.perfectcorp.com/ai-api , https://yce.perfectcorp.com/ai-api/api-pricing , https://docs.perfectcorp.com/develop/introduction
- https://haut.ai/product/ai-skin-analysis
- https://www.revieve.com/platform/skincare/ai-skin-diagnostics
- https://blog.orbo.ai/skincare-api/
- https://play.google.com/store/apps/details?id=com.miiskin.android , https://miiskin.com/pro/advanced-imaging/
- https://leafsnap.com/miiskin-use-cases-boundaries-and-care-model-assessment/ (secondary/blog, labelled)
- https://academic.oup.com/bjd/article-abstract/194/6/1077/8488698 ; https://pubmed.ncbi.nlm.nih.gov/41701029/
- https://pubmed.ncbi.nlm.nih.gov/32041693/ ; https://www.ncbi.nlm.nih.gov/pmc/articles/PMC7190019/
- https://karger.com/drm/article/238/4/649/828305/ ; https://pubmed.ncbi.nlm.nih.gov/35124665/
- https://www.skinvision.com/scientific-evidence
- https://www.canfieldsci.com/research/stories/assessment-of-the-reproducibility-and-accuracy-of-the-visia-complexion-analysis-camera-system-for-objective-skin-analysis-of-facial-wrinkles-and-skin-age-featured-in-gms-interdisciplinary-plastic-and-reconstructive-surgery-dgpw/
- https://www.ncbi.nlm.nih.gov/pmc/articles/PMC9762175/ ; https://www.ncbi.nlm.nih.gov/pmc/articles/PMC9762177/
- https://www.troveskin.com/
- https://www.banuba.com/banuba-pricing-face-ar-sdk , https://www.banuba.com/face-recognition-sdk
- https://docs.deepar.ai/deepar-sdk/pricing/
- https://developers.google.com/ml-kit/vision/face-detection , https://developers.google.com/ml-kit/vision/face-mesh-detection
- https://developer.apple.com/videos/play/wwdc2020/10653/ ; https://developer.apple.com/videos/play/wwdc2021/10040/
- https://medium.com/@kamil.tustanowski/detecting-body-pose-using-vision-framework-caba5435796a (secondary/blog, labelled)
- https://developers.google.com/edge/mediapipe/solutions/vision/pose_landmarker
- https://github.com/google-ai-edge/mediapipe/blob/master/LICENSE (fetched directly)
- https://www.aetrex.com/pages/tech-albert-2-pro-scanner , https://www.aetrex.com/pages/tech-albert-3dfit
- https://www.aniwaa.com/product/3d-scanners/aetrex-worldwide-albert-3dfit/
- https://www.gearpatrol.com/outdoors/a581156/nike-fit-app-launch/ ; https://www.forbes.com/sites/simonogus/2019/05/28/nike-looks-to-use-technology-to-help-prevent-ill-fitting-shoes-with-nike-fit-app/
- https://www.prismlabs.tech/ , https://www.prismlabs.tech/why-prism , https://www.prismlabs.tech/developers , https://www.prismlabs.tech/privacy-policy (fetched directly)
- https://knowledge.evolt360.com/knowledge/evolt-360-technology-accuracy-scanning-conditions
- https://business.shapescale.com/content/posts/evolt-scanner-review (secondary/competitor content, labelled)
- https://smpl.is.tue.mpg.de/modellicense.html (fetched directly)
- https://github.com/vchoutas/smplx/blob/main/LICENSE (fetched directly)
- Repo-internal: /Users/fireheartjerry/Code/axis-fitness/README.md, src/goals/, src/analysis/ (accessed 2026-08-28, for grounding "what remains unsolved").

