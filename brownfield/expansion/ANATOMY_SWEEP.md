# Anatomy Sweep — Region-by-Region Decomposition

Research axis: **anatomy**, not capability. Companion to the capability-taxonomy
dossiers under `capabilities/` (body, capture, compiler, depth, face, feet, hair,
hands, posture, registration, segmentation, skin, statistics). This document
walks the body region by region, asks what a real person plausibly wants tracked
there, checks whether phone-based technology already measures it, and files the
holes as roadmap.

**Method note on sourcing.** This pass ran web research interactively. Partway
through, the session's `WebSearch` quota was exhausted (shared across the whole
parallel research wave hitting the same budget) and general search engines
(Google/Bing/DuckDuckGo) returned CAPTCHA/JS-shell pages when fetched directly —
only direct vendor/Wikipedia/company URLs were fetchable. Where a claim is
backed by a page fetched live today, it is tagged `[vendor, url, 2026-08-28]` or
`[wiki, url, 2026-08-28]`. Where I could not re-verify a claim live and am
relying on pre-cutoff training knowledge, it is explicitly tagged `[inference,
unverified this session]` — treat those as leads for the next research pass to
confirm, not as confirmed facts. This is a stricter standard than blending them,
per the project's provenance rule.

---

## 1. Coverage matrix

Legend: **Y** = phone-deployable technology exists and is shipping; **P** =
partial (exists but needs special hardware, clinic setting, or only solves part
of the property); **N** = nothing found that measures this from a phone.
"Reachability" flags whether a person can capture the region unassisted with a
handheld phone (mirror or no mirror) — this is a first-class friction dimension
the base capability taxonomy (organized by capture/CV method) does not surface.

| Region | Property wanted | Tech status | Reachability | Key difficulty |
|---|---|---|---|---|
| Scalp (crown/vertex) | hair density, bald patch | P | **Needs mirror+2 mirrors or helper** | crown is the single least self-photographable spot on the body; hair occlusion |
| Hairline/temples | recession stage (Norwood/Ludwig) | Y (2D) | Self OK, front only | lighting-dependent hair/scalp contrast, styling variance |
| Forehead | wrinkle depth/count | P | Self OK | expression state must be standardized (relaxed vs. raised brow) |
| Brow position/ptosis | position pre/post neuromodulator | P | Self OK | symmetry baseline needed, expression confound |
| Eyelids (ptosis, dermatochalasis) | skin excess, lid margin position | P | Self OK, awkward angle | fine mm-scale change, blink/eyelid dynamic |
| Periorbital / tear trough / under-eye bags | volume, discoloration | P | Self OK | shadow from lighting angle dominates the signal — worse confound than in almost any other region |
| Sclera (jaundice, redness) | color/hue shift | P — research stage | Self OK | white balance and camera color science must be defeated; **BiliCam/Picterus lineage below** |
| Nose (post-rhinoplasty, symmetry) | shape/volume change | P (clinical only) | Self OK | fine structural change, needs multi-angle |
| Ears (otoplasty, cauliflower ear, infant molding) | shape, swelling, protrusion angle | N (self) / P (clinical) | **Cannot self-photograph own ear well** — needs mirror/helper | small, occluded by hair, needs a third angle |
| Cheeks / malar fat pad / buccal fat | volume/descent | N | Self OK | subtle, deformable, lighting-dependent |
| Nasolabial folds, marionette lines | depth/length | P | Self OK | shadow confound as above |
| Lips (filler, symmetry, cold sore recurrence) | volume/shape/lesion presence | P | Self OK | lip is highly deformable and expression-sensitive |
| Jawline / jowls / submental fat (double chin) | contour angle, fat volume | P | Self OK, awkward angle | head-tilt sensitivity swamps real change |
| Neck (circumference, platysmal bands, Adam's apple) | girth, skin laxity, cartilage prominence | P | Self OK | swallow/neck-extension state must be fixed |
| Thyroid region / goiter | swelling | N | Self OK w/ mirror + swallow | classic self-exam is swallow-test-in-mirror; no CV product found |
| Clavicles | prominence (weight change proxy) | N | Self OK | thin, low-contrast landmark, clothing occlusion |
| Trapezius / shoulders / deltoid | hypertrophy, frozen-shoulder ROM | P (ROM via goniometer apps) | Self OK for shape, **hard for ROM self-capture** (need someone else to see full abduction) | muscle vs. subcutaneous fat confound |
| Chest / pecs / gynecomastia / breast | size, symmetry, ptosis grade, implant profile | P (clinical: VECTRA) | Self OK, but **posture & bra/support state must be fixed** | huge deformability (posture, breathing, support garment) |
| Breast — feminizing HRT development | Tanner-stage-like progression | N (dedicated tool) | Self OK | community already does this manually — see §4 |
| Sternum (pectus excavatum/carinatum) | depth/protrusion of defect | N (self) / P (clinical laser scan) | Self OK, awkward angle | needs depth, not just 2D photo |
| Ribs / rib flare | flare angle, symmetry | N | Self OK (side-on, arms up) | breath-state and arm-position confound dominate |
| Scapulae (winging) | protrusion, symmetry | N | **Cannot self-view own back** | must be assessed dynamically (push against wall) — needs helper or timer+mirror |
| Spine (scoliosis, posture) | Cobb-angle proxy, curvature | P (accelerometer scoliometer apps; photo-posture apps) | **Cannot self-photograph own back straight-on** | true Cobb angle needs X-ray; photo/inclinometer only proxies trunk rotation |
| Lumbar / lordosis | curve angle | P (posture apps) | Needs mirror/helper (side view of own back) | clothing occlusion, curve is subtle in 2D silhouette |
| Abdomen — six-pack/definition | muscle visibility | Y (subjective visual) | Self OK | lighting/pump/hydration state dominates over real fat-loss signal — classic bodybuilding forum complaint |
| Abdomen — diastasis recti | inter-rectus gap width | P — **manual finger-width test is the actual clinical protocol** [wiki, en.wikipedia.org/wiki/Diastasis_recti, 2026-08-28]; ultrasound is the objective standard | Self OK (lying down) | gap is *sub-surface*, camera sees skin not muscle edge — genuinely hard for pure CV, good composition candidate (see §5) |
| Abdomen — bloating/distension | girth change over hours | N (dedicated) | Self OK | classic IBS/SIBO community protocol: photograph belly profile at fixed times of day against a fixed background |
| Navel/umbilicus | umbilical hernia bulge | N | Self OK | small, low-contrast, valsalva-state dependent |
| Waist / flanks / love handles | circumference | Y (AR tape-measure apps) | Self OK | posture and breath-hold state confound |
| Hips / pelvis | circumference, tilt/obliquity, HRT-driven widening | P (posture apps for tilt) | Self OK, side/back views awkward | clothing occlusion |
| Glutes | hypertrophy, symmetry | N (dedicated) | **Cannot self-photograph own glutes without mirror+timer** | huge existing manual community protocol (see §4) with zero CV tooling |
| Groin / genitals (hernia, varicocele, testicular self-exam, Peyronie's curvature, labia) | lump presence, curvature angle, size | N | Self OK but **extreme sensitivity** | Peyronie's clinics literally hand patients a printed protractor grid to photograph against at home [inference, unverified this session] — a real precedent for a cheap paper fiducial, but no digital product found; on-device-only requirement is even more non-negotiable here than elsewhere |
| Upper arm (bicep/tricep) | circumference, muscle vs. fat | Y (tape); N (CV) | Self OK one side, awkward flexed-arm selfie for the other | flex-state (relaxed vs. flexed) must be fixed; classic bodybuilding tape-measure protocol, well precedented |
| Injection sites (upper arm, abdomen, thigh) — lipohypertrophy in insulin users | lump/thickening at rotation sites | N | Self OK | real clinical need (diabetes education literally teaches site-rotation diagrams), no consumer CV tool found |
| Elbow | swelling (bursitis), tennis-elbow | N | Self OK | round low-texture surface, hard to register |
| Forearm | (named in brief) skin patch tracking, vein prominence | P (skin capability covers texture) | Self OK | tattoo/mole/freckle natural landmarks are actually a *gift* here — see §5 |
| Wrist | swelling, ganglion cyst | N | Self OK | small, low landmark density |
| Hand — knuckles (named in brief) | joint swelling (RA) | N (dedicated) | Self OK | clinical gold standard is palpation (DAS28), not photo — real ceiling on what vision alone can do |
| Fingers — Heberden's/Bouchard's nodes | nodule size/progression (osteoarthritis) | N | Self OK | small, slow-changing, needs macro-quality capture |
| Nails (fingers & toes) | clubbing angle, psoriatic pitting, fungal area%, melanonychia streak width | P (clubbing-angle apps exist in research) | Self OK for fingers, **toes need reach/flexibility** | melanonychia streak-width-over-time is literally the clinical protocol for subungual melanoma risk — a strong, underused motivating use case |
| Palm | Dupuytren's cord, calluses | N | Self OK | skin crease clutter defeats generic segmentation |
| Veins (varicose, spider) | mapping, before/after sclerotherapy | P (CEAP clinical photos) | Self OK on legs, awkward on backs of legs/thighs | vein visibility is lighting/pressure/temperature dependent (worse than almost any other longitudinal confound) |
| Thighs | circumference, cellulite grade, chafing | Y (tape); P (cellulite grading scales exist, photo-based) | Self OK front, **awkward for inner/back thigh** | cellulite grading (Nürnberger–Müller) is inherently a texture-under-oblique-light task — lighting angle changes the score more than real change does |
| Knees / patella | effusion (swelling), ACL-recovery circumference | P — **figure-8 tape method is the real PT protocol** [inference, unverified this session] | Self OK | joint is high-curvature, low-texture, hard to register frame to frame |
| Calves | circumference, asymmetry, varicose veins | Y (tape) | Self OK, awkward angle | — |
| Achilles | tendon thickness (tendinopathy) | N (phone); P (clinical ultrasound) | **Cannot self-view own posterior heel well** | needs mirror or helper; ultrasound owns this space clinically |
| Shins | shin splints, **pretibial pitting edema** | N (visual) | Self OK | clinical grading (1+–4+) is a *tactile* test (press and time rebound) — vision alone cannot replicate the pressure input; depth+timing camera rig is a real research opportunity, not a product today |
| Ankles | swelling (lymphedema, venous, sprain) | P (circumference tape is standard) | Self OK, awkward | swelling is diffuse, poor edge signal for CV |
| Feet — arch/pronation | arch height, pes planus | P — **wet-footprint test is a 100-year-old low-tech protocol** already camera-digitizable | **Cannot see the sole of your own foot without a mirror or holding the phone underneath** | classic reachability failure the taxonomy would miss |
| Feet — sole/heel | diabetic foot ulcer risk, plantar callus, cracked heel | P (Podimetrics is non-visual — see §3) | Same as above | this is a *huge* funded clinical category (diabetic foot) solved almost entirely by non-camera sensing |
| Toes | bunion angle (hallux valgus), hammertoe | P (published photo-based angle techniques exist) | Same reach problem | — |
| Skin over any region | rash/hives spreading | P — **pen-outline-and-photograph is the literal patient instruction for cellulitis and allergic reaction monitoring** used by clinicians (could not re-verify wording on Wikipedia today; this is standard patient education material, [inference, unverified this session]) | region-dependent | this is a *free, already-invented, zero-tech* protocol the product should digitize (photograph the pen line, track spread) rather than trying to segment erythema by color alone |
| Skin — bruises | color-based healing/age estimate | P (forensic pathology research field — see §3) | region-dependent | color evolution (red→purple→green→yellow) is a real, if noisy, dating signal in forensic literature |
| Skin — burns | total body surface area (TBSA) affected | P (clinical: Lund-Browder chart, rule-of-nines; digital planimetry apps in burn units) | region-dependent | requires whole-body compositing, high stakes if wrong |
| Skin — pressure ulcers/bedsores | stage, area, depth, tissue type | Y (clinical) — **whole dedicated industry**, see §3 | often on sacrum/heel — **frequently not self-photographable at all** (patient often bedbound/immobile) — caregiver-operated by design | this sub-industry (Swift Medical, Tissue Analytics/Net Health, Aranz Silhouette) has already solved the CV problem to FDA-cleared standard; licensing/acquiring vs. rebuilding is a real build-vs-buy question |
| Skin — psoriasis/eczema/atopic dermatitis | body-surface-area %, PASI/EASI/SCORAD proxy | P (photo tracking apps exist; "rule of hand" ≈1% BSA heuristic used clinically) | region-dependent | full-body BSA-percent requires either a body mesh (expensive) or the rule-of-hand heuristic (cheap, coarse) |
| Skin — vitiligo | repigmentation area (VASI) | P (academic tools; e.g., VASI-scoring image analysis in dermatology literature) | region-dependent | high color-constancy demands, since the whole signal *is* color |
| Skin — melasma/hyperpigmentation | area/intensity (MASI) | P | face-dominant, self OK | white-balance-critical |
| Skin — acne | lesion count/area | Y (multiple consumer apps) | face self OK | this is comparatively well-served already |
| Skin — stretch marks (striae) | length/color/count | N (dedicated) | region-dependent | overlaps pregnancy and rapid-growth use cases |
| Skin — scars (surgical, keloid) | width/height/redness (POSAS/Vancouver scale) | P (clinical scales exist as photo-scorable instruments) | region-dependent | scar scales are a great "borrow the metric, don't invent one" case — see §5 |
| Lymph node regions (neck, axilla, groin) | swelling presence/size | N | axilla/groin **cannot self-view well** | self-exam is palpation, not vision — hard ceiling |
| Posture / inter-region relations | shoulder height, pelvic obliquity, forward-head angle, leg-length discrepancy, Q-angle, genu valgum/varum, rearfoot angle | P (posture-analysis apps, e.g., posture-screen-style tools, already surfaced by posture capability) | needs a helper or tripod+timer for full-body views | this is inherently a *relational*, not single-region, class — see §6 |
| Infant — fontanelle | closure timing | N (visual) | caregiver-photographed | slow, binary-ish signal |
| Infant — plagiocephaly (flat head) | cranial index/asymmetry | P — **clinical laser-scan helmets exist (STARscanner-type devices)** [inference, unverified this session] | caregiver-photographed | soft, growing, hair-thin skull — precedent for structured-light on deformable growing anatomy |
| Pregnancy — belly/fundal height | circumference, fundal height (cm ≈ gestational week) | P — **tape-measure fundal height is the literal clinical protocol** | self OK late pregnancy, awkward | large, fast, hormonally-driven deformation — a stress-test case for any registration algorithm |
| Pregnancy — postpartum belly, C-section scar | shrinkage, scar healing | N (dedicated) | self OK | — |
| Gender-affirming care — face (FFS milestones), breast (Tanner-stage-like), fat redistribution, body/facial hair reduction, chest binding irritation, top-surgery scar | multi-region composite trajectory | N (dedicated tool); **huge existing manual community practice** (see §4) | mixed | probably the single most underserved, most-already-practiced-by-hand use case in the whole sweep |

---

## 2. Reachability as a first-class constraint (cross-cutting finding)

The capability-oriented decomposition of this project (capture, depth,
registration, etc.) implicitly assumes the user can point a phone at the target.
Walking the anatomy exposes an entire class of regions where that assumption is
false:

- **Cannot see at all without a mirror or helper:** scalp crown, upper back,
  scapulae, posterior ears, back of neck, glutes, posterior thighs, soles of
  feet, sacrum (pressure ulcer site), lumbar spine from the side.
- **Mirror-assisted introduces its own error source:** a phone photographing
  its own reflection doubles focal-length/distortion error, can flip
  left-right (a real, embarrassing bug class if the app assumes un-mirrored
  input for symmetry scoring), and the mirror plane is rarely perpendicular to
  the true photography axis — a new geometric confound the capture-protocol
  design has to explicitly correct for or the reported "trend" is really
  tracking mirror-angle drift.
- **Caregiver/helper-operated by necessity:** infants, immobile/bedbound
  patients (pressure ulcers), some post-surgical patients. The American
  Academy of Dermatology's own skin-self-exam guidance recommends a partner
  photograph the back and scalp — i.e., official clinical guidance already
  assumes two-person capture for these regions [inference, unverified this
  session, but well-established dermatology patient education content].
- **Genitals and perianal region:** technically self-photographable but carry
  the highest sensitivity in the whole taxonomy (Peyronie's curvature,
  testicular self-exam, labia, perianal skin tags/hemorrhoids, STI lesions).
  On-device-only and zero-telemetry are not just nice-to-have here — they are
  the entire reason a user would trust the tool over "just take a photo on
  your regular camera roll," because camera-roll photos of these regions carry
  outsized personal risk if a phone is ever lost, backed up to a cloud photo
  library by default OS behavior, or searched.

**Product implication:** the capture protocol compiler needs a first-class
"reachability class" per target (unassisted / mirror-assisted / helper-required
/ caregiver-only) that changes the UI flow (e.g., voice-guided hands-free
capture for glutes/back, a mirror-flip-correction step, an explicit "hand the
phone to someone" mode with a printed/on-screen alignment overlay for the
helper to match).

---

## 3. Existing adjacent industries the capability taxonomy would miss

These are real, often FDA-cleared or CE-marked, product categories solving a
narrow anatomical slice of this problem outside the "AI selfie app" frame the
main taxonomy search is likely to converge on.

### 3.1 Digital wound imaging / 3D wound measurement (pressure ulcers, diabetic ulcers, surgical wounds)
A genuinely mature, regulated industry:
- **eKare inSight** — "a CE-marked, FDA-registered wound measurement device...
  uses computer vision technology to obtain wound dimensions without the need
  for a reference marker" [vendor, ekare.ai, 2026-08-28]. This is close in
  spirit to the whole product's thesis (markerless, camera-based, longitudinal)
  but scoped to one lesion type.
- **Swift Medical (Wound)**, **Tissue Analytics** (acquired by Net Health),
  **Aranz Medical Silhouette** — same category, different vendors; not
  independently re-verified live this session due to search-budget exhaustion
  — flagged for follow-up fetch of their own sites/510(k) listings.
- Clinical staging instruments this whole category outputs against: **NPUAP/
  EPUAP pressure injury stages**, **PUSH tool**, **Bates-Jensen Wound
  Assessment Tool** — validated clinical scales the product's compiler could
  target directly instead of inventing a wound-severity metric from scratch.
- REPEATABILITY: no published inter-device or test-retest numbers were
  independently verified this session; vendor sites state regulatory status
  but not quantitative precision on the pages fetched. Flag for follow-up.
- **Why this matters for the product**: wound care is the one anatomical
  category where "measure a soft-tissue lesion from a phone, track it over
  time, output a clinically meaningful trend" has already been built, cleared,
  and sold at scale. Build-vs-buy/license/partner should be evaluated before
  writing new wound-segmentation CV from scratch.

### 3.2 Optoelectronic limb volumetry (lymphedema)
- **Perometer** (Pero-System, Germany) — an infrared/optical scanning frame
  the limb is inserted into; produces "true-to-scale pictures," used for
  "long-time observation" of limb volume and "fitting of compression
  stockings" [vendor, pero-system.de, 2026-08-28]. No quantitative accuracy
  figure was present on the fetched page — flagged as a gap, not filled by
  inference.
- Clinical alternative in the same space: **bioimpedance spectroscopy** (e.g.
  SOZO device) is reported to have "greater sensitivity" than circumference
  taping for early lymphedema detection [wiki, en.wikipedia.org/wiki/
  Lymphedema, 2026-08-28], and **tissue dielectric constant (TDC)** meters
  (Delfin MoistureMeterD/LymphScanner) use microwave reflectance, not optics
  at all — a completely different sensing family (dielectric spectroscopy)
  worth naming as a non-camera composition candidate for local tissue-fluid
  changes that no amount of surface CV can see (subcutaneous fluid, not shape).
- REPEATABILITY: the clinical diagnostic convention cited is a "4 cm
  circumference difference between limbs, or a 200 mL volume difference" as a
  threshold [wiki, same article] — that is itself evidence of a rough,
  clinically-accepted smallest-detectable-change bar the product's own
  uncertainty reporting for limb-swelling questions could be benchmarked
  against.

### 3.3 Thermal/dielectric sensing composed in place of hard visual segmentation
- **Podimetrics SmartMat** — the patient "steps on the SmartMat for only 20
  seconds daily" and it looks for "signs of inflammation before complications
  arise" via plantar temperature [vendor, podimetrics.com, 2026-08-28]. This
  is the strongest "composition" example the whole sweep produced: instead of
  trying to detect a pre-ulcerative diabetic foot lesion from an RGB photo of
  the sole (very hard: early signs are subsurface, low-contrast, and the sole
  is nearly unphotographable by the patient anyway — see §1 reachability row),
  the industry solved it with a $100–200 non-visual thermistor mat used
  passively. **This directly undercuts a naive "just build better
  foot-photo CV" roadmap item** — the composition (swap camera for a cheap
  contact sensor) removes the capability requirement entirely for this one
  high-value case. It also demonstrates a broader pattern worth generalizing:
  for any region that (a) cannot be well self-photographed and (b) the
  target signal is thermal/subsurface rather than shape/color, prefer a cheap
  purpose-built peripheral over stretching the camera pipeline.
- Same logic family: skinfold calipers (Bluetooth-enabled ones exist) for body
  fat percentage vs. building a monocular body-fat CV estimator; Bluetooth
  smart tape measures for circumference vs. AR-ruler CV.

### 3.4 Stereophotogrammetry booths (clinic-grade precedent, high friction)
- **Canfield Scientific VECTRA** 3D imaging systems — stereophotogrammetry
  booths used in plastic surgery for pre/post-op face, breast, and body
  comparison. Could not re-fetch the vendor page live this session (404 on
  the URL guessed); this entry is carried from training knowledge
  [inference, unverified this session] and should be re-confirmed. If
  accurate, it represents the clinic-grade ceiling this product is
  implicitly being benchmarked against for facial/breast symmetry work, at a
  friction level (fixed multi-camera booth, professional setting) the
  product's whole thesis explicitly rejects — worth keeping as the "best
  possible, worst friction" reference point in any accuracy-vs-friction plot.
- **QuantifiCare LifeViz / Q-Scan** — handheld, cross-polarized, dual-flash
  clinical camera for standardized dermatology/aesthetic photography — a
  useful *mid*-friction reference point (a $2–5k accessory, not a booth, not
  a bare phone) [inference, unverified this session — re-confirm before
  citing as fact].

### 3.5 Consumer home 3D body scanners — a real, and recently failed, precedent
- **Naked Labs** — "The World's First Home Body Scanner" — confirmed via
  their own site that "as of October 31, 2023, Naked Labs' services are no
  longer available" [vendor, nakedlabs.com, 2026-08-28]. This is a directly
  relevant negative result: a turntable+mirror+depth-camera home appliance
  reached market and then shut down. It's exactly the high-friction,
  special-hardware approach the product's founding principles reject, and its
  failure is circumstantial supporting evidence (not proof — many things kill
  a hardware startup besides product-market fit) for prioritizing
  bare-phone, seconds-not-minutes capture over dedicated scanning hardware.
- **Styku**, **Fit3D**, **Shapescale** — gym/retail-grade turntable or
  handheld body scanners, still apparently operating as of training-data
  cutoff but not re-verified live this session [inference, unverified this
  session]. Worth a follow-up fetch pass specifically on their published (if
  any) test-retest circumference data, since gyms using them at fixed
  intervals are effectively running an uncontrolled longitudinal repeatability
  experiment on thousands of members already.

### 3.6 Color-calibrated single-biomarker phone imaging (a template worth copying)
- **BiliCam / BiliCam-lineage work (University of Washington) and the
  commercial descendant Picterus** — smartphone photo of a newborn plus a
  printed color-calibration card next to the skin, regressed to a bilirubin
  estimate for jaundice screening. I could not re-fetch primary sources this
  session (PMC/PubMed search pages returned cookie-wall or empty shells, and
  the general WebSearch budget was exhausted before I reached this query) —
  this whole entry is **[inference, unverified this session]** and must be
  re-confirmed against the actual papers/Picterus regulatory filings before
  any number from it is used in a design doc.
- The *pattern*, independent of whether my specific memory of the numbers is
  right, is real and valuable: **a physical color-reference card in-frame is
  a cheap, high-value hardware composition** for any query that reduces to
  "did the color of this specific spot change" — sclera icterus, erythema
  intensity in psoriasis/eczema, bruise-color-stage, pallor/anemia signal from
  conjunctiva or nail bed. It defeats the auto-white-balance confound that is
  otherwise one of the worst enemies of longitudinal color measurement on
  phone cameras (matches the project's own stated principle: an error that
  moves with capture conditions is fatal, and AWB is exactly such an error
  source). A physical reference card is a one-time $1 printed insert, not a
  hard-capability build.

### 3.7 Remote photoplethysmography (rPPG) — a signal family, not a region
- Camera-based extraction of pulse/perfusion signal from skin color
  micro-variation over video, "not detectable to the human eye" [wiki,
  en.wikipedia.org/wiki/Photoplethysmogram, 2026-08-28]. Wikipedia's own PPG
  article flags that "motion artifacts are often a limiting factor," which
  generalizes to rPPG. This is a distinct sensing modality from everything
  else in this sweep (temporal color signal vs. static shape/texture), and
  it's the mechanism behind surgical-flap-viability monitoring (checking a
  reconstructive flap's perfusion by watching color/capillary refill over
  time) and behind consumer vital-sign camera apps (Binah.ai, Google Fit's
  camera heart-rate feature). **Relevant to this product only tangentially**
  (it measures physiology, not morphology) but worth flagging because a
  "is my wound/flap/graft healing" query is technically a longitudinal
  perfusion-trend question, not a shape question, and the compiler should be
  able to recognize when a user's real question is answered better by a
  short rPPG clip than by a caliper-style measurement.

---

## 4. What communities already do by hand (free product design + free evidence)

The brief specifically asks to mine forum/community hand-protocols. Key
findings, all **[anecdotal]** (community practice, not clinical literature)
unless otherwise tagged:

- **Bodybuilding contest-prep progress photos**: a near-universal 4–8 pose
  protocol (front relaxed, front double-bicep, side chest, back double-bicep,
  side/rear views) shot at a fixed time of day (typically fasted, post-
  bathroom, same lighting, same background, same distance/lens) weekly.
  This is a *fully crowd-designed capture protocol* solving pose and lighting
  standardization by brute-force convention rather than software — strong
  free evidence for what a minimum-friction protocol spec should look like
  per region, and a ready-made evaluation dataset genre (millions of paired
  before/after photos already exist on forums/Instagram, though scraping them
  raises consent and copyright issues the product should not touch).
- **Skinfold calipers (Jackson-Pollock 3/7-site)**: a decades-old, cheap
  ($10-30), non-camera composition for body-fat-percent tracking with
  published test-retest literature (not independently re-verified this
  session) — a serious alternative to building monocular body-fat CV, at far
  lower engineering cost, if the product is willing to ask the user to touch
  their own skin with a $15 tool instead of just a camera. Violates "zero
  special hardware" only mildly (a caliper is cheaper and more pocketable
  than almost any camera accessory already accepted elsewhere in this
  research programme, e.g. dermatoscope clip-ons).
- **Gender-affirming HRT progress photos** (transfeminine and transmasculine
  communities): extremely common practice of monthly "N months on HRT" face
  and body photos, usually same framing/lighting by convention, tracking
  facial fat redistribution, breast development, body hair changes, skin
  texture. This is arguably the **single largest existing population already
  doing manual longitudinal self-photography with real motivation and real
  month-over-month stakes**, and it is explicitly named in the brief as
  underserved — confirmed by the complete absence of any dedicated "HRT
  progress tracking" product surfaced in this session (a genuine gap, not
  just an unverified claim — I could not find one in training knowledge
  either, and the general-search route to confirm/deny further was cut off by
  the exhausted budget). This is a strong product opportunity: multi-region
  composite trajectory (face fat distribution + breast Tanner-like stage +
  hip/waist ratio + body hair density) tracked against a single timeline
  anchored to "months on hormone."
- **Diastasis recti self-check (postpartum communities)**: the two/three-
  finger-width test lying on the back, confirmed as the standard clinical
  self-assessment threshold (~2.7 cm) [wiki, en.wikipedia.org/wiki/
  Diastasis_recti, 2026-08-28]. This is a *sub-surface muscle-gap* measurement
  masquerading as a skin-surface problem — camera alone sees a bulge, not the
  gap, so any CV approach here is inherently indirect (proxy via bulge
  height/contour under valsalva, not the gap itself) — a genuine hard
  residual, not just an engineering gap.
- **"Sharpie test" for spreading skin infection/rash**: patients are commonly
  told to trace the border of redness with a pen and re-check whether redness
  extends past the line — I could not re-confirm the exact wording on a live
  source this session (Wikipedia's cellulitis article does not mention it,
  and general search was unavailable) so this stays **[anecdotal, unverified
  this session]**, but it is widely repeated patient-education advice. If
  real, it is a zero-tech precedent the product should digitize directly:
  photograph the pen line, let the app estimate area inside vs. outside it
  over successive days, rather than trying to color-segment erythema from
  scratch (erythema segmentation on varied skin tones under uncontrolled
  lighting is a known-hard, bias-prone CV problem).
- **Electrology/laser hair removal dot-grid tracking**: professional
  electrologists and some laser clinics use a transparent grid overlay to
  count/track follicles treated in a fixed area — a physical, cheap fiducial
  precedent (like the color-calibration card in §3.6) for extremely
  high-precision small-area repeat photography, applicable to the product's
  own "track this exact patch of skin" use case named in the brief. Not
  independently re-verified live this session — **[inference, unverified]**.

---

## 5. Compositions that remove a hard capability (anatomy-specific)

Beyond §3.3's thermal-mat example, anatomy-specific compositions surfaced:

1. **Natural landmarks (moles/freckles/scars) as free fiducials for skin-patch
   registration**, instead of requiring a printed sticker or projected
   pattern. The brief's own example query — "track this exact patch of my
   left forearm" — has a nearly free solution if the forearm happens to carry
   1-2 stable moles or an old scar nearby: use them as SIFT/ORB-style
   keypoints for affine re-registration across sessions, falling back to a
   printed dot sticker only when no natural landmark is present. Risk: moles
   themselves can change (that's a separate thing the user might be tracking)
   or fade/tan-mask seasonally, so a natural-landmark tracker needs its own
   confidence/drift check rather than blind trust. This composition replaces
   what would otherwise require sub-millimeter markerless non-rigid
   registration on largely textureless skin.

2. **Printed reference card in-frame** (§3.6) removes the need for camera
   color-calibration modeling (device-specific ISP color science, AWB
   compensation) for any color-sensitive query (sclera, erythema, bruise,
   pallor). Composition risk: user compliance (will they actually keep a
   physical card and bring it to every capture?) and card degradation
   (fading, creasing) over the months/years the product is meant to operate
   across.

3. **Rule-of-hand / rule-of-nines body-surface-area heuristics** (burn
   medicine) as a cheap proxy for "what fraction of my skin is affected"
   (psoriasis/eczema/vitiligo BSA queries), removing the need for a full 3D
   body mesh just to answer a coarse area-fraction question. Composition
   risk: coarse-grained, poor for small or scattered lesions, and inherently
   biased by which regions are visible/clothed at capture time.

4. **Borrow the clinical rating instrument instead of inventing a CV metric**:
   POSAS/Vancouver Scar Scale, PASI/EASI/SCORAD, VASI, NPUAP wound stages are
   all validated multi-item scales built from things a photograph *can*
   estimate (redness, area, raised-ness, scaling) plus one or two things it
   can't (pliability/itch, which are patient-reported). Composing "CV-derived
   sub-scores + a 2-question patient-reported supplement" to reconstruct a
   validated composite score is lower-risk than inventing a new severity
   metric with no clinical literature behind it, and it gives the product an
   existing MCID (minimal clinically important difference) literature to
   benchmark its own smallest-detectable-change claims against.

5. **Accelerometer/gyroscope goniometry composed with camera framing**: for
   joint-angle and posture questions (frozen shoulder ROM, knee flexion,
   forward-head posture), phone-inertial-sensor-based goniometer apps already
   exist and are validated against physical goniometers in PT literature
   [inference, unverified this session — re-confirm]. Composing "camera for
   target/pose identification and framing consistency" + "IMU for the actual
   angle number" removes a hard monocular 3D joint-angle-estimation problem
   for the subset of queries where the phone itself can be strapped or held
   against the limb.

6. **Wet-footprint / ink-footprint digitization** for arch height/pronation:
   the 100-year-old low-tech podiatry test (step on a wet mat or inked paper,
   photograph the print) sidesteps the "can't see the sole of your own foot"
   reachability problem entirely — the *print* is photographed on a flat
   surface the user can easily reach, not the foot itself.

---

## 6. Relational (between-region) properties — a distinct anatomical class

The brief names this ("posture/alignment relations BETWEEN them") and it
deserves being called out as structurally different from single-region
tracking: shoulder-height asymmetry, pelvic obliquity, spinal curvature,
leg-length discrepancy, Q-angle, genu valgum/varum, forward-head/craniovertebral
angle, facial symmetry (used in orthognathic surgical planning), breast
symmetry, rearfoot/forefoot alignment. These all require:
- A **full-body or multi-landmark frame**, not a close-up — different capture
  protocol (further back, more background control, full-length mirror or
  helper) than every skin/lesion/circumference use case above.
- **Two or more anatomical landmarks in simultaneous, mutually consistent
  view** — registration error compounds because the "measurement" is a
  relationship between two independently-noisy landmark estimates, not one.
  If each landmark has, say, a few-mm localization SD, the derived angle's
  noise can be larger than the true month-over-month change for a slow
  condition like mild scoliosis progression — a real statistical hazard for
  overclaiming a "trend" that is actually landmark noise. This argues for
  the product being conservative/explicit about detectable-change floors on
  any relational metric specifically, separate from its single-point metrics.

---

## 7. NEW CATEGORIES THIS PASS SURFACED

Fields/technologies/product categories that a capability-first decomposition
(capture, mesh, face, skin, hair, hands, feet, posture, segmentation,
registration, statistics, compiler) would plausibly never surface, because they
belong to different disciplines or industries entirely:

1. **Digital wound care / wound photogrammetry industry** (eKare, Swift
   Medical, Tissue Analytics, Aranz Silhouette) — regulated, FDA/CE, already
   solved for one lesion type. Field: wound care medtech.
2. **Optoelectronic/dielectric limb volumetry** (Perometer; bioimpedance
   spectroscopy devices like SOZO; tissue dielectric constant meters like
   Delfin) — Field: lymphology / biomedical instrumentation. Non-camera
   sensing entirely.
3. **Passive thermal/contact sensing as a camera-avoidance strategy**
   (Podimetrics SmartMat) — Field: diabetic foot care / preventive medtech.
4. **Clinic-grade stereophotogrammetry booths** (Canfield VECTRA-class
   systems) — Field: aesthetic/plastic surgery imaging. High-friction
   ceiling reference point.
5. **Color-calibrated single-biomarker phone imaging** (BiliCam/Picterus
   lineage for bilirubin; general pattern for pallor/anemia via conjunctiva
   or nail-bed color) — Field: mobile health / biomedical optics.
6. **Remote photoplethysmography (rPPG)** — Field: biomedical signal
   processing / camera-based vital signs. A temporal-color-signal modality,
   orthogonal to all the shape/texture modalities in the base taxonomy.
7. **Forensic bruise-age colorimetry** — Field: forensic pathology / legal
   medicine. A body of research on estimating contusion age from color
   evolution, directly relevant to any bruise-healing tracking query and
   to injury-documentation use cases (including domestic-violence
   documentation, an extremely sensitive but real longitudinal-photography
   need with its own forensic-photography standards).
8. **Validated clinical rating-scale instruments as compiler targets**
   (POSAS, Vancouver Scar Scale, NPUAP stages, PASI/EASI/SCORAD, VASI,
   Lund-Browder/rule-of-nines, DAS28 joint counts) — Field: clinical
   dermatology/rheumatology/burn-medicine metrology. Not a sensing
   technology, but a *metric ontology* the goal-compiler should map onto
   rather than reinvent, wherever it's asking a photographable sub-question
   of an established score.
9. **Skinfold/circumference tape anthropometry with published ICC/TEM
   literature** (Jackson-Pollock protocols, ISAK anthropometry standards) —
   Field: exercise science / kinanthropometry. A mature non-camera
   discipline with decades of test-retest data the product's own
   uncertainty-reporting principles should be benchmarked against, and a
   real device-composition alternative to CV body-fat estimation.
10. **Cephalometric/craniofacial surface-scanning for infant plagiocephaly**
    (laser-scan cranial-orthotic helmets) — Field: pediatric
    orthotics/prosthetics. Precedent for structured-light scanning of soft,
    fast-growing, hair-covered anatomy — a deformability/growth-rate regime
    none of the adult body-mesh literature has to deal with.
11. **Gender-affirming care progress tracking as an unserved product
    category** — not a technology per se, but a *user population* with an
    already-established manual longitudinal-photography practice and no
    dedicated tool, named explicitly in the brief and confirmed (by absence)
    in this session's research as a real gap.
12. **Consumer home 3D body scanner appliances and their commercial fate**
    (Naked Labs — confirmed shut down; Styku/Fit3D/Shapescale as still-active
    but unverified-this-session comparables) — Field: consumer hardware /
    retail fitness tech. Relevant as a negative business-model result, not
    just a technology.
13. **Reachability/capture-assistance as a design dimension** — not a
    technology, but a cross-cutting product-design axis (unassisted /
    mirror-assisted / helper-required / caregiver-only) that the
    capability-first taxonomy has no natural home for, because it is a
    property of the *body region relative to the user's own arms*, not of
    any sensing method.
14. **Injection-site rotation tracking for chronic self-injectors** (insulin
    lipohypertrophy) — Field: diabetes education / nursing. A real,
    currently paper-diagram-based clinical practice with no CV tooling found.

---

## 8. CONTRADICTIONS / friction with the stated product thesis

- The two clinically best-established measurement methods for two of the
  brief's own example queries are **not camera-based at all**: diastasis
  recti (finger-width palpation / ultrasound) and pretibial edema (press-and-
  time pitting test). A pure-CV product will always be an indirect proxy for
  these, and should say so in its uncertainty reporting rather than imply
  parity with the clinical gold standard.
- The single clearest commercial precedent for "let's just build good enough
  hardware to get a great body scan" (Naked Labs) **failed and shut down**,
  which is circumstantial evidence for the product's own low-friction/no-
  special-hardware thesis, but is not proof — the cause could equally be
  business execution, price point, or market timing rather than a
  friction/accuracy tradeoff finding. Do not overclaim this data point.
- Some of the most emotionally significant tracking use cases (gender-
  affirming care milestones, Peyronie's curvature, genital self-exam,
  domestic-violence injury documentation) sit exactly on the regions with the
  **worst combination of high sensitivity and poor reachability** — this is a
  real tension for a "universal" measurement compiler: the highest-value,
  most underserved use cases are also the ones where getting capture UX,
  consent, and on-device privacy wrong is most damaging.

---

## 9. SATURATION

- **High confidence / likely saturated for this pass**: the coarse anatomical
  region list itself (head/neck, torso, limbs, hands/feet, skin-over-anything,
  posture-relational, pediatric, pregnancy, gender-affirming, chronic-illness
  self-tracking axes) — successive searches within these stopped turning up
  genuinely new *regions*, only new *properties* within regions already
  listed. I would not expect a third pass over the same seed list to find
  major new anatomical regions.
- **Low confidence / likely NOT saturated**: quantitative repeatability data
  (ICC/TEM/CV/SEM/limits-of-agreement) for almost every device and app named
  in this report. The `WebSearch` budget was exhausted partway through the
  session (shared across the parallel research wave) and general search
  engines returned CAPTCHA/JS shells to direct `WebFetch` calls, which meant
  I could fetch only pages whose exact URL I could guess (vendor homepages,
  Wikipedia articles) rather than run discovery queries. Several entries in
  this report are explicitly flagged `[inference, unverified this session]`
  and represent real leads, not confirmed facts — they need a fresh pass with
  search budget available, specifically to (a) pull actual PubMed/PMC
  abstracts for BiliCam/Picterus, VASI automation tools, goniometer-app
  validation studies, and forensic bruise-colorimetry papers; (b) confirm
  current operating status, pricing, and any published accuracy numbers for
  Styku/Fit3D/Shapescale, Canfield VECTRA, and QuantifiCare LifeViz; (c) check
  FDA 510(k) database entries directly for eKare, Swift Medical, Tissue
  Analytics/Net Health, and Aranz Silhouette rather than relying on vendor
  marketing pages; (d) verify whether any dedicated gender-affirming-care
  progress-tracking app exists that this session's constrained search method
  simply failed to surface (a true negative result here is a strong product
  signal, but I only have a *weak* negative result — absence of evidence
  under a degraded search method, not evidence of absence).
- **Self-interrogation pass performed**: asked twice "what have I still not
  considered" — first pass surfaced the reachability dimension (§2) and the
  clinical-rating-instrument composition (§5.4), which were then folded back
  into the region-by-region matrix and the compositions section rather than
  left as a to-do. Second pass surfaced rPPG/flap-viability monitoring and
  the injection-site-rotation use case, both folded into §3.7 and §7. A third
  round would likely focus on: audiology-adjacent visual signs (external ear
  canal exostoses in swimmers — "surfer's ear"), dental/orthodontic visual
  progress (Invisalign-style clear-aligner progress photography, which is
  already a real deployed practice in orthodontic apps and was not chased
  down this session), and veterinary/comparative-anatomy longitudinal
  photography practices (show animal conditioning, equine lameness photo
  tracking) as a source of transferable protocol design — flagged here as
  genuinely unexplored rather than quietly dropped.

---

## 10. STILL UNEXPLORED (explicit, for the next pass)

- Orthodontic clear-aligner progress photography (a mature consumer practice,
  likely has a dedicated app ecosystem worth checking for protocol ideas).
- Ear canal / hearing-adjacent visual signs (surfer's ear, otoscope-attachment
  ecosystem beyond what was named).
- Veterinary and equine longitudinal-photography protocols as a transferable-
  practice source.
- Direct FDA 510(k) database confirmation for every device named in §3.
- Live re-verification of every `[inference, unverified this session]` tag
  in this document — there are approximately fifteen of them, listed inline.
- Whether any dedicated gender-affirming-care progress-tracking product truly
  does not exist, or whether this session's search-engine access failure
  simply prevented finding it.
