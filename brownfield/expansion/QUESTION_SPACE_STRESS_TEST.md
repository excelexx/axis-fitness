# Question-space stress test

**Axis:** `questions` — stress-test the product from the demand side, not the capability side.
**Written:** 2026-08-28. **Corpus size:** 172 classified questions across 20 domains.
**Status:** primary research pass. Numbers in the analysis sections are *computed* from the
corpus table below by `scratchpad/qcorpus.py`, not asserted.

---

## 0. What this document is, and what it is not

The parallel research wave decomposes the product into capabilities (capture, body mesh, face,
skin, hair, hands, feet, posture, segmentation, depth, registration, statistics, compiler,
vendors, licences, datasets). That decomposition answers *"what can we build?"*.

This document answers the prior question: **what is actually being asked, and of that, what is
worth building?** It is deliberately adversarial towards the product thesis. Three of its
conclusions contradict the brief.

It also carries the evidence base for the single number the product lives or dies on: for each
family of question, **how big is the real biological effect compared with the measurement noise
of a phone photo?** Where that number does not exist in the literature, this document says
`REPEATABILITY: no published data found` rather than substituting an accuracy figure.

### 0.1 Provenance and its limits — read this before trusting the phrasings

The brief asks for real phrasing mined from forums, subreddits, app reviews and health-app
question corpora. **Partial failure, disclosed:**

| Source | Outcome |
| --- | --- |
| `reddit.com`, `old.reddit.com` | Blocked at the tool layer. Not fetchable in this environment. |
| `api.pullpush.io` (Pushshift successor) | HTTP 429 on every attempt. |
| Redlib / Libreddit mirrors (`redlib.catsarch.com`) | HTTP 403. |
| `realself.com` (the single best public corpus of post-surgical and aesthetic questions) | HTTP 403. |
| DuckDuckGo HTML / Lite endpoints | CAPTCHA wall. |
| Mojeek | HTTP 403. |
| Bing via fetch | Returns results but silently discards `site:` and quoted-phrase operators — useless for phrase mining. |
| `WebSearch` tool | Session budget exhausted (200/200) by parallel waves before this axis started. |
| **Apple App Store search + review RSS (`itunes.apple.com`)** | **Worked.** Real user voice, real complaints. |
| **Europe PMC REST API (`ebi.ac.uk/europepmc/webservices/rest`)** | **Worked.** Became the primary engine for effect-size and repeatability evidence. |
| **arXiv API (`export.arxiv.org`)** | **Worked.** |

Consequence: question phrasings are tagged `prov` in the corpus table as
`brief` (from the mandate), `reddit-idiom` / `forum` (phrasing patterns I can attest to from
training exposure to these communities, **not** verbatim-fetched in this session — treat as
`[inference]`), or `idiom` (constructed to be representative, `[inference]`). **No phrasing in
this corpus should be cited as a verbatim quote from a named user.** What *is* verbatim and
fetched is in §12.2 (app-store reviews) and the evidence appendix.

This is a real weakness and the highest-value thing for the next pass to fix: get one working
route to Reddit/RealSelf and re-derive the phrasing distribution. But note what it does *not*
undermine — the classification axes, the noise-floor evidence, and the primitive clustering are
independent of exact wording.

---

## 1. Headline findings

1. **97.7% of the corpus is scale-free or self-normalisable. Only 2.3% genuinely needs metric
   scale.** Metric scale recovery — the hardest engineering problem in the whole system — is
   required by four questions out of 172. It should be a late, optional module, not a
   foundation. This is the single biggest finding on this axis.

2. **87.2% is answerable in 2D. 1.7% needs true 3D.** The 3D stack (mesh, SMPL-family and its
   research-only weights trap, multi-view capture) buys almost nothing on the question
   distribution. The residual is mostly volumetric oedema and filler settling.

3. **48.8% of the corpus clears an aggressive MVP filter** (effect detectable or marginal,
   scale-free/self-normalisable, 2D, capture friction ≤2, self- or mirror-reachable, a metric
   that exists or can be constructed, not a medical claim). **28.5% clears the strict version**
   (effect clearly detectable). *That 28.5% is the actual product.*

4. **15.1% of questions are undetectable and must be refused gracefully.** A further 7.0% have
   *no defensible metric from imaging at all* — the honest answer is "no technology can do this,
   and here is why". Knowing which ones these are is worth more than another model.

5. **Six primitives cover 84% of the corpus; nine cover 91%.** The taxonomy's surface-based
   decomposition (face / body / skin / hair / hands / feet) is the wrong factorisation. The
   right factorisation is by *measurement operation*, and it is much smaller.

6. **31.4% of questions cannot be compiled without a clarifying question.** The minimal
   clarification set is **five questions** (§8). A rule-based parser that guesses instead of
   asking will be wrong on roughly a third of inputs.

7. **Contemporaneous bilateral comparison covers 18% of the corpus and eliminates longitudinal
   registration entirely for those questions.** The contralateral limb / untreated eye / other
   cheek is a control measured in the *same frame under the same light*. This is the highest
   leverage composition in the document (§10.1).

8. **The dominant failure mode is not measurement error, it is regression to the mean.** Users
   begin tracking at a symptom peak. Acne vehicle (placebo) arms alone show up to **51.2%**
   inflammatory-lesion reduction [paper]. Any product that reports a trend from a baseline of
   one will tell almost every user they are improving, and will be right by accident.

---

## 2. Classification schema

Designed for this axis; the fields are the ones that actually discriminate.

| Field | Values | Why it discriminates |
| --- | --- | --- |
| `vis` | `Y` externally visible / `P` only via proxy / `N` not visible | Filters out questions where imaging is categorically the wrong instrument (TEWL, elasticity, inter-recti distance). |
| `stat` | **target stationarity**: `PER` persistent · `REC` recurrent-at-site · `MIG` migratory · `DIS` distributional · `GLB` global shape · `EPH` ephemeral | **New axis. Registration strategy is fully determined by this and nothing else.** A mole is re-findable; a hive is not; hair density has no individual identity. See §9.1. |
| `metric` | `E` validated metric exists · `O` only an ordinal photonumeric scale is defensible · `C` must be constructed · `X` none possible | Separates "pick a metric" from "invent a metric" from "refuse". |
| `scale` | `SF` scale-free · `SN` self-normalisable via an internal biological ruler · `MS` needs true metric scale | The MVP-defining axis. |
| `dim` | `2D` · `2.5D` (needs relief/shading, not a mesh) · `3D` | `2.5D` is a real and under-recognised middle tier — wrinkles, scar depth, pore relief, plaque scaling. |
| `cap` | 1 (one casual selfie) … 5 (studio / multi-view / hardware) | Capture friction as a first-class cost. |
| `reach` | `S` self · `M` mirror · `H` helper · `X` impossible | The **reachability atlas**: vertex of scalp, mid-back, posterior thigh, soles are not self-photographable. |
| `snr` | `D` detectable · `M` marginal · `U` undetectable, at the stated `hor` | The only field that determines whether the product should answer. |
| `reg` | 0 wellness · 1 boundary (phrasing decides) · 2 medical device territory | Regulatory tripwire. |
| `safe` | 0 · 1 appearance-anxiety exposure · 2 high risk (BDD / eating disorder / paediatric imaging) | **New axis, absent from every capability taxonomy.** See §9.9. |
| `clar` | 1 if the compiler must ask rather than guess | Drives the clarification set. |
| `prim` | P1…P14 | Primitive cluster membership. |

### 2.1 Primitive vocabulary

| id | primitive |
| --- | --- |
| P1 | ROI re-localisation — find the same physical patch again |
| P2 | Silhouette / contour extraction and shape descriptors |
| P3 | Landmark set → angles and ratios (scale-free morphometry) |
| P4 | Regional colour statistics under illumination normalisation |
| P5 | Blob / lesion detection and counting inside a registered ROI |
| P6 | Area planimetry inside a registered ROI |
| P7 | Texture / spatial-frequency statistics inside a registered ROI |
| P8 | Density per unit area (hair, follicles, pores) |
| P9 | Girth / circumference at a landmark-defined height |
| P10 | Volume or 3D surface differencing |
| P11 | Ordinal photonumeric grading onto a validated clinical scale |
| P12 | Contemporaneous bilateral / split-body comparison |
| P13 | Temporal change-detection statistic with a negative-control region |
| P14 | Non-imaging modality (audio F0, video ROM, rPPG, user-supplied counts) |

---

## 3. The corpus

172 questions. Sorted by domain. `prov` per §0.1.

| id | domain | question (as users phrase it) | prov | target | vis | stat | metric | scale | dim | cap | reach | SNR | horizon | reg | safe | clar | primitives | note |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| A01 | AES | are my eye bags improving or is it just the lighting | idiom | infraorbital hollow + lower lid contour | Y | GLB | O | SN | 2.5D | 2 | S | M | 8 wk | 0 | 1 | 1 | P4 P7 P11 P13 | Defensible metric is a 5-pt photonumeric scale (TIOHS/Merz IOH), not mm. |
| A02 | AES | does my jawline look sharper than 3 months ago or am I coping | idiom | mandibular contour in silhouette | Y | GLB | C | SN | 2D | 2 | S | M | 12 wk | 0 | 1 | 1 | P2 P3 P13 | Confounded by weight, posture, head pitch, focal length. |
| A03 | AES | has my nose actually gotten smaller since I stopped touching it | idiom | nasal width / projection | Y | PER | E | SN | 2D | 2 | S | U | any | 0 | 2 | 0 | P3 | No mechanism; user belief. Effect zero, noise nonzero. |
| A04 | AES | is my under-eye hollowness getting worse with age | idiom | infraorbital hollow | Y | GLB | O | SN | 2.5D | 2 | S | U | 1 yr | 0 | 1 | 0 | P4 P7 P11 | MRD1 ages ~0.2 mm/decade; photo LoA ~±0.5 mm. |
| A05 | AES | did the filler settle yet, one side looks bigger | idiom | unilateral soft-tissue volume | Y | GLB | C | SN | 3D | 3 | S | D | 2 wk | 1 | 1 | 1 | P10 P12 | Contralateral control is contemporaneous -> registration-free. |
| A06 | AES | am I getting more hooded eyes | idiom | upper lid crease / MRD1 | Y | GLB | E | SN | 2D | 2 | S | U | 1 yr | 0 | 1 | 0 | P3 P11 |  |
| A07 | AES | do my nasolabial folds look deeper than last year | idiom | nasolabial fold | Y | GLB | O | SF | 2.5D | 2 | S | M | 1 yr | 0 | 1 | 1 | P7 P11 | Expression-dependent; requires neutral-face gating. |
| A08 | AES | has my double chin reduced since I started mewing | idiom | submental contour | Y | GLB | C | SN | 2D | 2 | S | M | 6 mo | 0 | 1 | 1 | P2 P3 | Dominated by weight change, not tongue posture. |
| A09 | AES | is my canthal tilt positive or negative | forum | intercanthal axis angle | Y | PER | E | SF | 2D | 1 | S | D | cross-sectional | 0 | 2 | 0 | P3 | Answerable but perspective-sensitive; a folk-metrology term. |
| A10 | AES | has my midface gotten longer | forum | midface height ratio | Y | PER | E | SF | 2D | 2 | S | U | 1 yr | 0 | 2 | 0 | P3 | Adult midface height is static. |
| A11 | AES | am I more symmetrical after chewing on both sides | idiom | bilateral facial landmarks | Y | GLB | E | SF | 2D | 2 | S | U | 6 mo | 0 | 2 | 0 | P3 P12 | Perceptual threshold ~3.4 mm lay / 2.5 mm clinician. |
| A12 | AES | is my forehead less shiny than it used to be | idiom | specular reflectance of forehead | Y | EPH | C | SF | 2.5D | 3 | S | U | any | 0 | 0 | 1 | P4 P7 | Sebum has a strong diurnal cycle; single captures meaningless. |
| A13 | AES | did my lips get thinner | idiom | vermilion height | Y | GLB | E | SN | 2D | 2 | S | M | 2 yr | 0 | 1 | 0 | P3 P11 |  |
| A14 | AES | are my cheekbones more visible now that I lost weight | idiom | malar shading gradient | Y | GLB | C | SF | 2.5D | 2 | S | D | 12 wk | 0 | 1 | 0 | P7 P13 | Real but is a weight proxy, not a bone change. |
| A15 | AES | do I look better or worse than last year, honestly | idiom | global appearance | Y | GLB | X | SF | 2D | 1 | S | U | 1 yr | 0 | 2 | 1 | - | Ground truth is other people's perception. Refuse or reframe. |
| F01 | FIT | are my delts actually growing or is it just the pump | reddit-idiom | deltoid girth / silhouette width | Y | GLB | E | SN | 2D | 2 | M | M | 12 wk | 0 | 0 | 1 | P2 P9 P13 | Acute exercise raises muscle thickness ~10%: must gate on time-since-training. |
| F02 | FIT | is my shoulder-to-waist ratio improving | idiom | biacromial/waist widths | Y | GLB | E | SF | 2D | 1 | M | D | 12 wk | 0 | 0 | 0 | P2 P3 | Fully scale-free. MVP-grade. |
| F03 | FIT | my left arm looks smaller than my right, is that real | idiom | bilateral arm girth | Y | GLB | E | SF | 2D | 2 | M | D | single session | 0 | 0 | 0 | P2 P12 | Contemporaneous bilateral -> no longitudinal registration needed. |
| F04 | FIT | am I more vascular than last month | idiom | superficial vein visibility | Y | EPH | C | SF | 2D | 3 | M | U | 4 wk | 0 | 0 | 1 | P7 | Vasodilation state swamps adiposity change. |
| F05 | FIT | have my calves grown at all in a year | idiom | calf girth | Y | GLB | E | SN | 2D | 2 | H | M | 1 yr | 0 | 0 | 0 | P2 P9 |  |
| F06 | FIT | is my chest getting fuller or just puffier | idiom | chest contour | Y | GLB | C | SF | 2.5D | 2 | M | M | 6 mo | 1 | 1 | 1 | P2 P7 | Gynecomastia phrasing = medical boundary. |
| F07 | FIT | did I lose muscle during my cut | idiom | lean mass | P | GLB | C | SF | 2D | 2 | M | M | 8 wk | 0 | 1 | 1 | P2 P9 | DXA LSC for fat mass is ~2.3 kg; photos cannot beat that. |
| F08 | FIT | are my abs more visible or is the lighting just better | reddit-idiom | abdominal relief | Y | GLB | C | SF | 2.5D | 2 | M | M | 8 wk | 0 | 1 | 0 | P7 P13 | The question literally names the confound. Illumination normalisation is the product. |
| F09 | FIT | is my lat spread wider | idiom | torso width at lats | Y | GLB | E | SF | 2D | 2 | H | M | 12 wk | 0 | 0 | 1 | P2 | Pose-dependent; needs a repeatable pose contract. |
| F10 | FIT | I weigh the same but do I look leaner (recomp) | idiom | silhouette shape at constant weight | Y | GLB | C | SF | 2D | 2 | M | D | 16 wk | 0 | 1 | 0 | P2 P13 | Scale-free and high value: the scale can't answer it, so the product adds real information. |
| F11 | FIT | is my glute shelf improving | idiom | lateral gluteal contour | Y | GLB | C | SF | 2D | 2 | H | M | 16 wk | 0 | 1 | 1 | P2 | Lateral view + helper/mirror. |
| F12 | FIT | did my traps get bigger from shrugs | idiom | neck-shoulder slope angle | Y | GLB | C | SF | 2D | 2 | M | M | 12 wk | 0 | 0 | 0 | P2 P3 |  |
| F13 | FIT | is my forearm bigger after grip training | idiom | forearm girth | Y | GLB | E | SN | 2D | 2 | S | M | 12 wk | 0 | 0 | 0 | P2 P9 |  |
| F14 | FIT | am I actually progressing or has it been the same photo for 6 months | idiom | whole physique | Y | GLB | C | SF | 2D | 2 | M | D | 6 mo | 0 | 1 | 1 | P2 P13 | The archetypal question. Answerable as a composite change statistic. |
| W01 | WGT | am I actually losing fat or just water | idiom | fat vs fluid | P | GLB | X | SF | 2D | 2 | M | U | 1 wk | 1 | 1 | 1 | - | Imaging cannot separate these. Refuse; suggest a longer window. |
| W02 | WGT | the scale hasn't moved but do I look different | idiom | silhouette | Y | GLB | C | SF | 2D | 2 | M | D | 8 wk | 0 | 1 | 0 | P2 P13 |  |
| W03 | WGT | is my face slimmer | idiom | facial width ratio | Y | GLB | E | SF | 2D | 1 | S | D | 12 wk | 0 | 1 | 0 | P3 | Bizygomatic-to-bigonial ratio is scale-free and tracks weight well. |
| W04 | WGT | where am I losing it from first | idiom | regional adiposity | Y | GLB | C | SF | 2D | 2 | M | M | 16 wk | 0 | 1 | 1 | P2 P9 P13 |  |
| W05 | WGT | am I bloated or did I actually gain | idiom | abdominal profile | Y | EPH | C | SF | 2D | 2 | M | M | same day | 0 | 1 | 1 | P2 | Answerable only as a within-day comparison; needs a morning anchor capture. |
| W06 | WGT | does my stomach stick out more in the evening than the morning | idiom | abdominal sagittal profile | Y | EPH | C | SF | 2D | 2 | M | D | same day | 0 | 1 | 0 | P2 P12 | Same-day paired design defeats nearly all drift. Strong MVP case. |
| W07 | WGT | is my waist smaller in centimetres | idiom | waist circumference | Y | GLB | E | MS | 3D | 4 | H | M | 12 wk | 0 | 0 | 0 | P9 P10 | Manual tape LSC ~3.8 cm; a stable-bias photo estimate can beat tape longitudinally. |
| S01 | SKN | is my acne actually getting better or is this just a good week | idiom | inflammatory lesions on a face region | Y | REC | E | SF | 2D | 2 | S | M | 8 wk | 1 | 1 | 0 | P1 P5 P11 | Vehicle arms alone show up to 51.2% lesion reduction -> regression to the mean dominates. |
| S02 | SKN | are my dark spots fading from the tretinoin | idiom | PIH macules | Y | PER | C | SF | 2D | 2 | S | M | 12 wk | 0 | 0 | 0 | P1 P4 P6 |  |
| S03 | SKN | are my pores smaller | idiom | pore density/size | Y | DIS | C | SN | 2.5D | 3 | S | U | 12 wk | 0 | 1 | 1 | P7 P8 | Pore size is essentially fixed; apparent change is sebum + lighting. |
| S04 | SKN | is my redness worse after wine | idiom | erythema index | Y | EPH | E | SF | 2D | 2 | S | D | hours | 1 | 0 | 0 | P4 P12 | Acute, large effect: easily detectable. |
| S05 | SKN | did that mole change | idiom | single naevus | Y | PER | E | SN | 2D | 3 | S | M | 6 mo | 2 | 1 | 0 | P1 P6 P4 | Hard regulatory tripwire: melanoma triage is SaMD. Refuse or route out. |
| S06 | SKN | is my melasma coming back now that it's summer | idiom | melasma patch | Y | PER | E | SF | 2D | 2 | S | D | 8 wk | 1 | 0 | 0 | P1 P4 P6 | Seasonality demands a harmonic/seasonal baseline model, not a straight line. |
| S07 | SKN | is my skin barrier recovering | idiom | TEWL / barrier function | N | GLB | X | SF | 2D | 2 | S | U | any | 1 | 0 | 1 | - | TEWL is not an optical observable. Honest no. |
| S08 | SKN | am I purging or breaking out | idiom | lesion trajectory shape | Y | REC | C | SF | 2D | 2 | S | M | 6 wk | 1 | 1 | 1 | P5 P13 | Requires a rate/curvature judgement, not a level. Statistically brutal. |
| S09 | SKN | are my acne scars less deep | idiom | atrophic scar relief | Y | PER | C | SN | 2.5D | 3 | S | M | 6 mo | 0 | 1 | 0 | P1 P7 | Needs relief, so needs oblique light or screen-flash photometric stereo. |
| S10 | SKN | is my skin more even-toned | idiom | chromatic uniformity | Y | GLB | C | SF | 2D | 2 | S | M | 12 wk | 0 | 0 | 0 | P4 P7 |  |
| S11 | SKN | is my KP improving on the back of my arms | idiom | follicular papules | Y | DIS | C | SF | 2D | 2 | M | M | 12 wk | 0 | 0 | 0 | P1 P5 P8 |  |
| S12 | SKN | is my eczema patch on my elbow shrinking | idiom | eczema plaque | Y | PER | O | SF | 2D | 2 | M | D | 4 wk | 1 | 0 | 0 | P1 P6 P11 | EASI inter-rater ICC 0.77, IGA Kendall W 0.27: the human ceiling is low. |
| S13 | SKN | is my psoriasis plaque less scaly | idiom | plaque scaling | Y | PER | O | SF | 2.5D | 2 | M | M | 4 wk | 1 | 0 | 0 | P1 P7 P11 |  |
| S14 | SKN | did my sunscreen stop me getting more freckles | idiom | ephelis count | Y | DIS | C | SF | 2D | 2 | S | M | 1 yr | 0 | 0 | 0 | P1 P5 P8 | Strongly seasonal. |
| S15 | SKN | is my tattoo fading after 3 laser sessions | idiom | tattoo ink density | Y | PER | C | SF | 2D | 2 | S | D | 12 wk | 0 | 0 | 0 | P1 P4 P6 | Large effect, fixed target: easy win. |
| S16 | SKN | is my scar flattening | idiom | scar height/colour | Y | PER | O | SN | 2.5D | 3 | S | M | 6 mo | 1 | 0 | 0 | P1 P7 P11 | POSAS is partly palpation-based; only the optical subscale is reachable. |
| S17 | SKN | is my rosacea flushing less often | idiom | flush frequency | Y | EPH | C | SF | 2D | 2 | S | M | 8 wk | 1 | 0 | 1 | P4 | Question is about event RATE; needs many samples, not two. |
| S18 | SKN | are my stretch marks less red | idiom | striae erythema | Y | PER | C | SF | 2D | 2 | M | D | 6 mo | 0 | 1 | 0 | P1 P4 |  |
| H01 | HAIR | is my hairline receding or is it just how I comb it | reddit-idiom | frontal hairline contour | Y | PER | O | SN | 2D | 2 | S | M | 1 yr | 1 | 1 | 1 | P1 P2 P11 | Needs a hair-state contract (wet/combed back). |
| H02 | HAIR | is my crown thinning faster than last year | idiom | vertex density | Y | DIS | E | SN | 2D | 4 | H | M | 1 yr | 1 | 1 | 1 | P1 P8 | Vertex is not self-photographable. Helper or a mirror rig. |
| H03 | HAIR | is minoxidil working at month 4 or am I still shedding | idiom | terminal hair density | Y | DIS | E | SN | 2D | 4 | H | M | 4 mo | 1 | 1 | 1 | P1 P8 | Reported gains ~11-12 hairs/cm2 at wk 4-12; needs true areal scale or a scalp fiducial. |
| H04 | HAIR | is my part getting wider | idiom | part-line width | Y | PER | C | SN | 2D | 2 | M | D | 6 mo | 1 | 1 | 0 | P1 P2 | Classic Ludwig proxy; cheap and scale-free if normalised to head width. |
| H05 | HAIR | are my baby hairs regrowing at the temples | idiom | vellus/terminal at temple | Y | DIS | C | SN | 2D | 3 | S | M | 6 mo | 0 | 1 | 0 | P1 P8 |  |
| H06 | HAIR | is my beard filling in on the cheeks | idiom | beard density | Y | DIS | C | SN | 2D | 2 | S | M | 6 mo | 0 | 0 | 0 | P1 P8 | Shave-state contract required. |
| H07 | HAIR | am I going grey faster | idiom | grey hair fraction | Y | DIS | C | SF | 2D | 2 | S | M | 1 yr | 0 | 1 | 0 | P4 P8 | Fraction is scale-free. |
| H08 | HAIR | did my eyebrows grow back after I stopped plucking | idiom | brow density/outline | Y | DIS | C | SN | 2D | 1 | S | D | 6 mo | 0 | 0 | 0 | P1 P2 P8 |  |
| H09 | HAIR | are my lashes longer on the eye I treat | idiom | lash length | Y | DIS | E | SN | 2D | 2 | S | D | 8 wk | 1 | 0 | 0 | P12 P3 | Split-body design: untreated eye is a contemporaneous control. |
| H10 | HAIR | is my alopecia areata patch refilling | idiom | bald patch area | Y | PER | E | SF | 2D | 3 | H | D | 12 wk | 2 | 1 | 0 | P1 P6 P11 | SALT score; medical. |
| G01 | AGE | am I ageing faster than my friends | idiom | perceived age | Y | GLB | X | SF | 2D | 1 | S | U | any | 0 | 2 | 1 | - | No within-person referent; comparison target is other people. |
| G02 | AGE | are my crow's feet deeper | idiom | lateral canthal lines | Y | GLB | O | SF | 2.5D | 2 | S | M | 1 yr | 0 | 1 | 1 | P7 P11 | Must specify at-rest vs full smile; ICC 0.75-0.91 in mobile capture studies. |
| G03 | AGE | has my skin lost firmness | idiom | elasticity | N | GLB | X | SF | 2D | 2 | S | U | any | 1 | 1 | 1 | - | Cutometer-style elasticity is a mechanical test. Not optical. |
| G04 | AGE | am I more sun-damaged on my driving side | idiom | asymmetric photodamage | Y | GLB | O | SF | 2D | 2 | S | D | cross-sectional | 1 | 0 | 0 | P4 P7 P12 | Bilateral contemporaneous comparison; photonumeric photodamage scales reach kappa 0.77-0.83. |
| G05 | AGE | is my neck sagging | idiom | cervicomental angle | Y | GLB | E | SF | 2D | 2 | S | M | 2 yr | 0 | 1 | 1 | P2 P3 | Head pitch is the dominant confound. |
| Y01 | SYM | is my face asymmetric or is it just the camera | idiom | bilateral landmarks | Y | GLB | E | SF | 2D | 2 | S | D | single session | 0 | 2 | 0 | P3 P12 | Answerable; must be reported against the 2.5-3.4 mm perceptual threshold. |
| Y02 | SYM | is one shoulder higher than the other | idiom | acromion height difference | Y | GLB | E | SF | 2D | 2 | M | D | single session | 1 | 0 | 0 | P3 P12 |  |
| Y03 | SYM | is my rib flare improving | idiom | infrasternal angle / lower rib contour | Y | GLB | C | SF | 2D | 2 | M | M | 16 wk | 0 | 1 | 1 | P2 P3 | No standard metric; must be constructed. Breath phase is a huge confound. |
| Y04 | SYM | is one side of my jaw bigger from chewing on it | idiom | bigonial asymmetry | Y | GLB | E | SF | 2D | 2 | S | U | 1 yr | 0 | 2 | 0 | P3 P12 |  |
| Y05 | SYM | are my nostrils uneven | idiom | nostril area ratio | Y | PER | C | SF | 2D | 2 | S | D | single session | 0 | 2 | 0 | P6 P12 | Extremely sensitive to head pitch: needs strict pose gating. |
| Y06 | SYM | is one eye smaller than the other | idiom | palpebral fissure height ratio | Y | GLB | E | SF | 2D | 1 | S | D | single session | 1 | 2 | 0 | P3 P12 | Trips into ptosis assessment if phrased medically. |
| O01 | OED | are my ankles more swollen than yesterday | idiom | ankle girth | Y | EPH | E | SN | 2D | 2 | S | M | 1 day | 2 | 0 | 1 | P2 P9 | Time-of-day must be fixed; diurnal dependent oedema is the confound and the signal. |
| O02 | OED | is my lymphoedema arm getting bigger | idiom | limb volume | Y | GLB | E | MS | 3D | 3 | H | M | 4 wk | 2 | 0 | 0 | P9 P10 P12 | Clinical threshold is >=10% or >=200 mL; perometer SD 0.4-1.0%. Photo methods report 2.2-3.1% MAE. |
| O03 | OED | are my knuckles more swollen than last month | brief | MCP joint contour | Y | REC | O | SN | 2D | 2 | S | M | 4 wk | 2 | 0 | 1 | P1 P2 P12 | Contralateral and inter-digit comparison are the usable controls. |
| O04 | OED | is my face puffy from salt or am I gaining weight | idiom | facial width/eyelid fullness | Y | EPH | C | SF | 2D | 1 | S | M | 1 day | 1 | 1 | 1 | P3 P7 | Needs a fixed wake-time capture. |
| O05 | OED | my left calf is bigger than my right, should I worry | idiom | calf girth asymmetry | Y | GLB | E | SF | 2D | 2 | S | D | single session | 2 | 0 | 0 | P2 P12 | DVT phrasing: hard refuse-and-route. Measurement is easy, the claim is not. |
| O06 | OED | does my ring finger still fit / is it thinner | idiom | finger girth | Y | EPH | C | SN | 2D | 2 | S | M | 4 wk | 1 | 0 | 0 | P2 P9 |  |
| O07 | OED | is my post-flight leg swelling resolving | idiom | lower leg girth | Y | EPH | E | SN | 2D | 2 | S | D | 2 days | 1 | 0 | 0 | P2 P9 P12 | Large acute effect. |
| X01 | PSX | is my rhinoplasty swelling normal at 3 weeks | realself-idiom | nasal soft tissue | Y | GLB | C | SN | 2.5D | 2 | S | D | 3 wk | 1 | 1 | 1 | P3 P13 | Large effect early. Norm comparison is a medical claim; self-comparison is not. |
| X02 | PSX | is my tip still dropping | idiom | nasal tip rotation angle | Y | PER | E | SF | 2D | 2 | S | M | 6 mo | 1 | 1 | 0 | P3 | Angle is scale-free. |
| X03 | PSX | are my BBL results shrinking | idiom | gluteal projection | Y | GLB | C | SF | 2D | 2 | H | M | 6 mo | 1 | 1 | 1 | P2 |  |
| X04 | PSX | is my incision healing or is it opening | idiom | wound edge | Y | PER | E | SF | 2D | 2 | S | D | 1 wk | 2 | 0 | 0 | P1 P6 | Wound planimetry from phone: ICC 0.997-0.998 reported. Technically solved, medically gated. |
| X05 | PSX | are my implants dropping and fluffing evenly | idiom | breast contour symmetry | Y | GLB | C | SF | 2D | 2 | M | D | 12 wk | 1 | 2 | 1 | P2 P12 | Nudity handling; on-device only. |
| X06 | PSX | is my lipo swelling asymmetric | idiom | bilateral contour | Y | GLB | C | SF | 2D | 2 | M | D | 6 wk | 1 | 1 | 0 | P2 P12 |  |
| X07 | PSX | did my double eyelid crease settle evenly | idiom | crease height | Y | PER | E | SN | 2D | 2 | S | D | 12 wk | 1 | 1 | 0 | P3 P12 | MRD1 from iPhone: ICC 0.968, LoA +/-0.5 mm. |
| X08 | PSX | is my hair transplant density filling in | idiom | graft-zone density | Y | DIS | E | SN | 2D | 3 | H | D | 6 mo | 1 | 1 | 0 | P1 P8 | Large effect. |
| X09 | PSX | is my top surgery scar flattening | idiom | scar | Y | PER | O | SN | 2.5D | 2 | M | M | 6 mo | 1 | 1 | 0 | P1 P7 P11 |  |
| X10 | PSX | is my tummy tuck dog-ear going down | idiom | localised bulge | Y | PER | C | SN | 2.5D | 2 | M | M | 12 wk | 1 | 1 | 0 | P1 P7 |  |
| X11 | PSX | is my post-op bruising resolving on schedule | idiom | bruise area/colour | Y | MIG | C | SF | 2D | 2 | S | D | 1 wk | 1 | 0 | 0 | P4 P6 | Bruise migrates and changes hue: target is non-stationary, area+hue trajectory is the metric. |
| I01 | INJ | is my ankle swelling going down week to week | idiom | ankle girth | Y | GLB | E | SN | 2D | 2 | S | D | 1 wk | 1 | 0 | 0 | P2 P9 P12 | Figure-of-eight equivalent; contralateral control available. |
| I02 | INJ | has my quad atrophied on the injured side | idiom | thigh girth asymmetry | Y | GLB | E | SF | 2D | 2 | H | D | 6 wk | 1 | 0 | 0 | P2 P12 |  |
| I03 | INJ | can I lift my arm higher than last week | idiom | shoulder ROM angle | Y | EPH | E | SF | 2D | 2 | M | D | 1 wk | 1 | 0 | 0 | P3 | Video/pose ROM; effort-dependent so needs a standard cue. |
| I04 | INJ | is my knee still bigger than the other one | idiom | knee girth asymmetry | Y | GLB | E | SF | 2D | 2 | S | D | 2 wk | 1 | 0 | 0 | P2 P12 |  |
| I05 | INJ | is my finger still crooked after the fracture | idiom | digit axis angle | Y | PER | E | SF | 2D | 1 | S | D | 4 wk | 1 | 0 | 0 | P3 P12 |  |
| I06 | INJ | is my bruise resolving normally | idiom | ecchymosis | Y | MIG | C | SF | 2D | 2 | S | D | 1 wk | 1 | 0 | 0 | P4 P6 |  |
| I07 | INJ | is my Achilles thicker than the other side | idiom | tendon contour | Y | PER | C | SF | 2D | 2 | S | M | 8 wk | 2 | 0 | 0 | P2 P12 | Ultrasound is the real instrument. |
| P01 | POS | is my forward head posture improving | idiom | craniovertebral angle | Y | EPH | E | SF | 2D | 2 | H | M | 8 wk | 1 | 0 | 0 | P3 | MDC 2.56-2.84 deg; typical intervention effects 3-6 deg. Marginal but real. |
| P02 | POS | is my anterior pelvic tilt getting better | idiom | ASIS-PSIS angle | Y | EPH | E | SF | 2D | 3 | H | M | 12 wk | 1 | 0 | 1 | P3 | Landmarks are palpated, not visible: needs markers -> friction jumps. |
| P03 | POS | is my scoliosis curve getting worse | idiom | trunk asymmetry | Y | GLB | E | SF | 2D | 3 | H | M | 6 mo | 2 | 1 | 0 | P2 P3 P12 | Cobb angle needs radiography. Surface topography is a proxy only. |
| P04 | POS | are my shoulders less rounded after 8 weeks of rows | idiom | acromion-to-wall / shoulder protraction | Y | EPH | C | SF | 2D | 2 | H | M | 8 wk | 0 | 0 | 1 | P3 |  |
| P05 | POS | am I standing straighter | idiom | global sagittal alignment | Y | EPH | C | SF | 2D | 2 | H | M | 12 wk | 1 | 0 | 1 | P3 | Posture is a behaviour, not a structure. Day-to-day TEM ~1 deg. |
| P06 | POS | do my feet still overpronate | idiom | rearfoot angle | Y | EPH | E | SF | 2D | 2 | H | M | 12 wk | 1 | 0 | 0 | P3 |  |
| P07 | POS | is my gait even now | idiom | step symmetry | Y | EPH | E | SF | 2D | 3 | H | D | 8 wk | 1 | 0 | 1 | P3 P14 | Video, not photo: a different capture modality entirely. |
| C01 | CHR | are my RA joints more swollen this week | idiom | MCP/PIP contour | Y | REC | O | SN | 2D | 2 | S | M | 1 wk | 2 | 0 | 0 | P1 P2 P12 |  |
| C02 | CHR | is my Raynaud's attack lasting longer than it used to | idiom | digit colour phase duration | Y | EPH | C | SF | 2D | 2 | S | D | per event | 2 | 0 | 1 | P4 P14 | Event-triggered capture; duration, not level. Needs a different capture trigger model. |
| C03 | CHR | are my eyes bulging more from thyroid eye disease | idiom | proptosis | Y | GLB | E | SN | 2.5D | 3 | S | M | 3 mo | 2 | 1 | 0 | P3 P11 | Hertel exophthalmometry is the reference; lateral photo proxies exist but are pose-critical. |
| C04 | CHR | is my vitiligo spreading | idiom | depigmented patch area | Y | PER | E | SF | 2D | 2 | M | D | 3 mo | 2 | 1 | 0 | P1 P6 P11 | Digital F-VASI vs manual ICC 0.91. |
| C05 | CHR | is my scleroderma skin tightening | idiom | dermal thickness | N | GLB | X | SF | 2D | 2 | S | U | any | 2 | 0 | 0 | - | mRSS is a palpation score. No optical observable. Honest no. |
| C06 | CHR | is my HS flare bigger than the last one | idiom | inflammatory nodule | Y | REC | O | SN | 2D | 3 | M | M | per flare | 2 | 1 | 1 | P1 P6 P11 | Intertriginous sites: reachability and dignity problems. |
| C07 | CHR | is my leg ulcer healing | idiom | ulcer area | Y | PER | E | SF | 2D | 2 | H | D | 2 wk | 2 | 0 | 0 | P1 P6 | Best-evidenced primitive in the whole corpus (wound planimetry). |
| C08 | CHR | is my goitre visible now | idiom | anterior neck contour | Y | PER | C | SN | 2D | 2 | S | M | 6 mo | 2 | 0 | 0 | P2 |  |
| C09 | CHR | am I getting more jaundiced | idiom | scleral/skin yellowness | Y | GLB | C | SF | 2D | 2 | S | D | days | 2 | 0 | 0 | P4 | Smartphone bilirubin work exists; hard SaMD line. |
| C10 | CHR | do I look anaemic | idiom | conjunctival/nail-bed pallor | P | GLB | E | SF | 2D | 2 | S | M | weeks | 2 | 0 | 0 | P4 | AnemoCheck: sens 89 / spec 93 at 12.5 g/dL, MAE 1.36 -> 0.74 g/dL after per-user personalisation. |
| C11 | CHR | is my moon face from prednisone going down | idiom | facial width | Y | GLB | E | SF | 2D | 1 | S | D | 8 wk | 2 | 1 | 0 | P3 | Large effect. |
| C12 | CHR | is my psoriatic nail pitting worse | idiom | nail plate defects | Y | PER | C | SN | 2D | 3 | S | M | 3 mo | 2 | 0 | 0 | P1 P5 P7 | Macro capture needed. |
| T01 | GAC | is my breast growth progressing at 6 months on E | idiom | chest contour/Tanner | Y | GLB | O | SN | 2D | 2 | M | D | 3 mo | 1 | 2 | 1 | P2 P11 | Tanner staging from self-photo is an ethical and legal minefield if any user may be a minor. |
| T02 | GAC | is my face getting softer / less angular | idiom | facial shape ratios | Y | GLB | C | SF | 2D | 1 | S | D | 6 mo | 0 | 1 | 0 | P3 P13 | Real measurable soft-tissue redistribution; scale-free ratios suffice. |
| T03 | GAC | is my hairline lower after FFS | idiom | trichion position | Y | PER | E | SN | 2D | 2 | S | D | 3 mo | 1 | 1 | 0 | P3 | Large surgical effect. |
| T04 | GAC | is my beard coming in on T | idiom | terminal hair density | Y | DIS | C | SN | 2D | 2 | S | D | 6 mo | 0 | 1 | 0 | P1 P8 |  |
| T05 | GAC | is my voice dropping | idiom | speaking F0 | N | GLB | E | SF | audio | 1 | S | D | 3 mo | 0 | 1 | 0 | P14 | Non-visual. SF0 falls ~33 Hz by 3 months on T. Cheap, precise, and outside the imaging stack entirely. |
| T06 | GAC | are my hips getting wider relative to my waist | idiom | waist-hip ratio | Y | GLB | E | SF | 2D | 2 | M | D | 6 mo | 0 | 1 | 0 | P2 |  |
| T07 | GAC | is my jaw less square after FFS | idiom | gonial width | Y | PER | E | SN | 2D | 2 | S | D | 3 mo | 1 | 1 | 0 | P3 | Reported gonial width reduction 10.6 +/- 4.2 mm: far above noise. |
| R01 | PRG | is my bump measuring on track | idiom | abdominal profile | Y | GLB | C | SN | 2D | 2 | M | M | 4 wk | 2 | 1 | 1 | P2 | Fundal height is the clinical metric and is palpation-based. Photo proxy is not equivalent. |
| R02 | PRG | is my diastasis recti closing | idiom | inter-recti distance | N | PER | X | MS | 2D | 3 | S | U | 12 wk | 2 | 1 | 0 | - | Inter-recti distance requires palpation or ultrasound. Not an optical observable. |
| R03 | PRG | are my stretch marks fading | idiom | striae colour/width | Y | PER | C | SF | 2D | 2 | M | D | 6 mo | 0 | 1 | 0 | P1 P4 |  |
| R04 | PRG | is my linea nigra fading | idiom | midline pigment band | Y | PER | C | SF | 2D | 2 | S | D | 6 mo | 0 | 0 | 0 | P1 P4 |  |
| R05 | PRG | has my postpartum shedding stopped | idiom | shed count / density | Y | DIS | C | SN | 2D | 3 | H | M | 3 mo | 1 | 1 | 1 | P1 P8 | Users actually count hairs in the drain: a non-image sensor the product could ingest. |
| R06 | PRG | are my feet still swollen two weeks postpartum | idiom | foot girth | Y | EPH | E | SN | 2D | 2 | S | D | 2 wk | 1 | 0 | 0 | P2 P9 |  |
| R07 | PRG | did my ribcage stay wider after pregnancy | idiom | lower thoracic width | Y | GLB | C | SF | 2D | 2 | M | M | 1 yr | 0 | 1 | 0 | P2 |  |
| K01 | PED | is my kid growing normally | idiom | stature | Y | GLB | E | MS | 2D | 3 | H | U | 1 mo | 2 | 2 | 1 | P9 | Growth velocity needs >=6 months to exceed measurement error. Also: imaging a child. |
| K02 | PED | is my baby's head shape improving in the helmet | idiom | cranial asymmetry | Y | GLB | E | SF | 2.5D | 3 | H | D | 6 wk | 2 | 2 | 0 | P3 P12 | Cranial vault asymmetry index is a ratio: scale-free. Large effect. |
| K03 | PED | is my toddler's birthmark growing with him or faster | idiom | lesion area vs body scale | Y | PER | C | SN | 2D | 3 | H | M | 6 mo | 2 | 2 | 1 | P1 P6 | Requires normalising lesion size to a growing body: allometry, not raw area. |
| K04 | PED | is my child's scoliosis brace working | idiom | trunk asymmetry | Y | GLB | E | SF | 2D | 3 | H | M | 6 mo | 2 | 2 | 0 | P2 P12 |  |
| N01 | SLP | do I look tired today | idiom | fatigue facial cues | Y | EPH | O | SF | 2D | 1 | S | U | 1 day | 0 | 1 | 0 | P4 P7 P11 | One night of TOTAL sleep deprivation produced NO significant change in objective facial measures. |
| N02 | SLP | did those 8 hours actually change how I look | idiom | facial cues | Y | EPH | O | SF | 2D | 1 | S | U | 1 day | 0 | 1 | 0 | P4 P7 | Same evidence: below noise. |
| N03 | SLP | are my eyes less red than yesterday | idiom | scleral vessel redness | Y | EPH | C | SF | 2D | 2 | S | M | 1 day | 1 | 0 | 0 | P4 | Larger and more optical than the rest of the fatigue cluster. |
| N04 | SLP | are my dark circles worse this week | idiom | infraorbital darkness | Y | EPH | O | SF | 2D | 1 | S | M | 1 wk | 0 | 1 | 0 | P4 P11 | Objective colorimetry of dark circles: REPEATABILITY - no published data found. |
| D01 | HYD | does my skin look dehydrated | idiom | stratum corneum hydration | N | EPH | X | SF | 2D | 2 | S | U | any | 0 | 1 | 0 | - | Corneometry is capacitive. No optical equivalent. Honest no. |
| D02 | HYD | am I retaining water today | idiom | total body water | P | EPH | X | SF | 2D | 2 | M | U | 1 day | 1 | 1 | 0 | - | BIA is the instrument. Imaging cannot separate fluid from tissue. |
| D03 | HYD | are my lips more chapped than yesterday | idiom | vermilion scaling | Y | EPH | C | SF | 2D | 1 | S | M | 1 day | 0 | 0 | 0 | P7 |  |
| L01 | ALG | are my hives worse today than yesterday | idiom | wheals | Y | MIG | O | SF | 2D | 2 | M | M | 1 day | 2 | 0 | 0 | P5 P6 P11 | Wheals migrate within hours: no persistent target. Only distributional counts work. UAS7 is patient-reported. |
| L02 | ALG | are my allergic shiners worse in pollen season | idiom | infraorbital darkness | Y | EPH | O | SF | 2D | 1 | S | M | season | 1 | 0 | 0 | P4 P11 | Seasonal model required. |
| L03 | ALG | is my lip swelling going down | idiom | lip volume | Y | EPH | C | SN | 2D | 1 | S | D | hours | 2 | 0 | 0 | P3 P12 | Large acute effect. |
| L04 | ALG | did that patch test react | idiom | erythema at a marked site | Y | PER | E | SF | 2D | 2 | H | D | 48 h | 2 | 0 | 0 | P1 P4 P6 | Site is deliberately marked: a fiducial exists. |
| L05 | ALG | is my contact dermatitis from the new watch strap | idiom | localised erythema | Y | PER | C | SF | 2D | 1 | S | D | 1 wk | 1 | 0 | 1 | P1 P4 P12 | Causal question; the product can only prescribe a rechallenge experiment. |
| E01 | DEN | are my teeth whiter after two weeks of strips | idiom | tooth shade | Y | PER | E | SF | 2D | 2 | S | D | 2 wk | 0 | 0 | 0 | P1 P4 | Perceptibility threshold dE00 ~1.8; whitening effects exceed it. Needs a grey/white reference in frame. |
| E02 | DEN | are my teeth actually moving with the aligners | idiom | incisor position | Y | PER | E | SN | 2D | 2 | S | D | 4 wk | 1 | 0 | 0 | P1 P3 | Adjacent teeth are the fiducial frame. Effectively self-registering. |
| E03 | DEN | are my gums receding | idiom | gingival margin position | Y | PER | E | SN | 2D | 2 | S | M | 1 yr | 2 | 1 | 0 | P1 P3 | CEJ-to-margin; needs macro capture. |
| E04 | DEN | is my smile more symmetrical after the veneers | idiom | smile arc symmetry | Y | PER | E | SF | 2D | 1 | S | D | immediate | 0 | 1 | 0 | P3 P12 |  |
| E05 | DEN | is my midline off | idiom | dental midline vs facial midline | Y | PER | E | SF | 2D | 1 | S | D | cross-sectional | 0 | 1 | 0 | P3 |  |
| E06 | DEN | is my jaw more defined since I started wearing the retainer | idiom | gonial contour | Y | GLB | C | SF | 2D | 2 | S | U | 6 mo | 0 | 2 | 0 | P2 P3 |  |
| Z01 | ARB | track this exact patch of my left forearm | brief | user-designated ROI | Y | PER | C | SN | 2D | 2 | S | D | open | 0 | 0 | 1 | P1 P4 P6 P7 P13 | The general case. Needs re-localisation, then a metric chosen by what it looks like. |
| Z02 | ARB | watch this bump on my wrist | idiom | user-designated lump | Y | PER | C | SN | 2.5D | 2 | S | M | 3 mo | 2 | 0 | 1 | P1 P6 P7 |  |
| Z03 | ARB | is this weird patch on my back changing | idiom | dorsal ROI | Y | PER | C | SN | 2D | 4 | H | M | 3 mo | 2 | 0 | 1 | P1 P6 | Unreachable without a helper or mirror. |
| Z04 | ARB | keep an eye on this stretch mark | idiom | single stria | Y | PER | C | SN | 2D | 2 | M | M | 6 mo | 0 | 1 | 0 | P1 P4 P7 |  |
| Z05 | ARB | is this vein more visible than it was | idiom | superficial vein | Y | PER | C | SF | 2D | 2 | S | M | 3 mo | 1 | 0 | 1 | P1 P4 P7 | Vein prominence is posture/temperature/hydration dependent within minutes. |
| Z06 | ARB | is my belly button changing shape | idiom | umbilical contour | Y | PER | C | SF | 2D | 2 | S | M | 6 mo | 0 | 1 | 0 | P1 P2 |  |
| Z07 | ARB | just tell me if anything about me is changing | idiom | undirected | Y | GLB | X | SF | 2D | 2 | S | U | open | 1 | 2 | 1 | P13 | Unbounded multiple comparisons: guaranteed false positives. Must refuse or heavily constrain. |
| M01 | AES | is my forehead getting bigger | idiom | trichion-glabella ratio | Y | PER | E | SF | 2D | 1 | S | M | 2 yr | 1 | 2 | 0 | P3 | Usually a hairline question in disguise. Clarify. |
| M02 | SKN | is my sunburn peeling evenly | idiom | desquamation | Y | EPH | C | SF | 2D | 1 | S | D | 3 days | 0 | 0 | 0 | P7 P4 |  |
| M03 | FIT | is my posture worse on days I lift | idiom | CVA vs training log | Y | EPH | E | SF | 2D | 2 | H | M | 8 wk | 0 | 0 | 1 | P3 P13 | A correlational question over a series, not a two-point comparison. |
| M04 | WGT | is my progress slowing down | idiom | second derivative of any series | P | GLB | C | SF | 2D | 2 | M | U | 12 wk | 0 | 1 | 0 | P13 | Rate-of-change questions need roughly an order of magnitude more data than level questions. |
| M05 | SKN | did switching cleanser cause this | idiom | causal attribution | Y | REC | C | SF | 2D | 2 | S | M | 8 wk | 1 | 1 | 1 | P5 P13 | Only answerable by prescribing an n-of-1 or split-face design. |
| M06 | AES | which side is my good side | idiom | bilateral preference | Y | GLB | X | SF | 2D | 1 | S | U | n/a | 0 | 1 | 0 | - | Aesthetic preference, not measurement. |
| M07 | OED | is my swelling worse in hot weather | idiom | girth vs temperature | Y | EPH | E | SN | 2D | 2 | S | D | season | 1 | 0 | 0 | P2 P9 P13 | Covariate regression over a series. |
| M08 | HAIR | how many hairs did I lose in the shower today | idiom | shed hair count | Y | DIS | E | SF | 2D | 2 | S | D | 1 day | 1 | 1 | 0 | P5 | Counting hairs on a contrasting background is a genuinely easy CV task and a real user behaviour. |
| M09 | AGE | how old do I look | idiom | apparent age | Y | GLB | O | SF | 2D | 1 | S | M | 1 yr | 0 | 2 | 0 | P11 | Perceptual regression; high psychological risk, low measurement value. |
| M10 | FIT | am I bigger than the guy in this photo | idiom | cross-person comparison | Y | GLB | X | SF | 2D | 1 | S | U | n/a | 0 | 2 | 0 | - | Requires scale on a stranger's photo. Refuse. |

---

## 4. Analysis 1 — what fraction is answerable today, scale-free, from 1–2 photos?

Computed over the 172-question corpus.

| Filter | n | % |
| --- | --- | --- |
| Scale-free **or** self-normalisable (`SF`+`SN`) | 168 | **97.7%** |
| Purely scale-free (`SF`) — ratios, angles, colour, counts, fractions | 114 | 66.3% |
| Needs true metric scale (`MS`) | **4** | **2.3%** |
| Answerable in 2D | 150 | 87.2% |
| Needs 2.5D (relief / shading) | 19 | 11.0% |
| Needs full 3D | **3** | **1.7%** |
| Self-photographable (`reach=S`) | 107 | 62.2% |
| Needs a helper (`reach=H`) | 27 | 15.7% |
| **MVP filter** (snr ∈ {D,M} ∧ scale ∈ {SF,SN} ∧ 2D ∧ cap ≤2 ∧ reach ∈ {S,M} ∧ metric ≠ X ∧ reg < 2) | **84** | **48.8%** |
| **Strict MVP** (same, but snr = D only) | **49** | **28.5%** |

### 4.1 Reading of this

**The metric-scale problem is a distraction.** Four questions need centimetres: `W07` waist in
cm, `O02` lymphoedema limb volume, `K01` child stature, `R02` diastasis (which is not optically
answerable anyway). Everything else is a ratio, an angle, a colour statistic, a count, a
fraction-of-ROI area, or a same-target relative change. The brownfield's hardest open
engineering problem — recovering absolute scale from monocular capture without a reference
object — is required by **2.3%** of demand.

Two corollaries:

- The product should ship with **explicit unitless outputs** (index, ratio, percentile-of-your-own-history)
  and treat centimetres as a paid or late feature. Users asking "is it improving?" do not need
  units; users asking "what is my waist?" are asking a different, smaller question.
- The biological-ruler route (§9.4) is sufficient for the `SN` class without any scale
  estimation at all: horizontal visible corneal diameter has a pooled mean **11.84 mm, SD 0.79 mm**
  across n = 296,887 eyes [paper]. That SD is ~6.7%, which is a *fixed per-user* bias once you
  calibrate on the same person — exactly the bias the brief says is acceptable.

**3D buys almost nothing.** The SMPL-family licensing trap (permissive code, research-only
weights) is a problem the question distribution says you can simply decline to have. The three
3D-requiring questions are `A05` (filler symmetry — better solved bilaterally in 2D),
`O02` (lymphoedema volume — a medical claim anyway) and one other. Reported precision of
smartphone 3D facial scanning is **1.89–2.97 mm** [paper], which is larger than most of the
aesthetic effects being asked about.

**2.5D is the real middle tier and it has no taxonomy entry.** 11% of the corpus needs surface
*relief* — wrinkle depth, atrophic scar depth, plaque scaling, pore texture, KP papules — but
not a mesh. The right primitive is single-image shape-from-shading with a controlled light
source, and the phone already has two: the torch and **the screen itself**. See §9.5.

---

## 5. Analysis 2 — the undetectable set

**26 questions (15.1%) are undetectable at the horizon the user cares about.** A further
**12 (7.0%)** have no defensible imaging metric at all. These overlap.

### 5.1 The refusal list, with the evidence that justifies refusal

| id | question | why it is undetectable | evidence |
| --- | --- | --- | --- |
| `N01` `N02` | "do I look tired today" / "did those 8 hours change how I look" | **One night of total sleep deprivation produced no significant difference in objective facial measurements** (skin colour, eye openness, mouth curvature). Only *human raters* could pick it up, and then only through composite cues. | Holding, Sundelin, Cairns, Perrett, Axelsson, *J Sleep Res* 2019, PMID 31006920 [paper] |
| `A04` `A06` | "is my under-eye hollowness getting worse" / "am I getting more hooded eyes" | MRD1 declines ≈ **0.2 mm per decade** (n = 11,932 measurements). Best reported smartphone MRD1 agreement is ICC 0.968 with **limits of agreement −0.51 to +0.43 mm**. Noise ≈ 2.5 decades of signal. | PMID 42262631; PMID 42175441 [paper] |
| `A11` `Y04` | facial symmetry change from chewing habits | Lay observers detect lower-facial deviation only at **≈3.4 mm**; orthodontists at **≈2.5 mm**. Habitual chewing produces nothing of that order in a year. | PMID 41748853 [paper] |
| `A03` `A10` | "has my nose gotten smaller" / "has my midface gotten longer" | Adult craniofacial hard-tissue dimensions are static; effect is zero. Perspective distortion alone moves apparent nasal measures more than any real change: forensic superimposition tolerates only **≤1% perspective difference in facial height**. | PMID 37702755 [paper] |
| `S03` | "are my pores smaller" | Pore *ostium* size is essentially fixed; apparent change is sebum fill and specular highlight. No repeatability data exists for pore-size change from consumer photos. `REPEATABILITY: no published data found.` |  |
| `A12` | "is my forehead less shiny" | Sebum output has a strong diurnal cycle; two captures at different times of day are not comparable. | [inference] from cosmetic-science convention; no single-source citation found in this pass |
| `F04` | "am I more vascular" | Vein prominence is set by vasodilation, ambient temperature, hydration and posture on a minutes timescale. Adiposity change over 4 weeks is far smaller. | [inference] |
| `W01` `D02` | "fat or water?" / "am I retaining water" | Imaging cannot separate fluid compartments. Bioimpedance is the instrument. Even DXA — the reference — has precision error **CV 1.17% for body-fat %** and a least significant change of **≈2.29 kg fat mass**. | PMID 41662990; PMID 41796965 [paper] |
| `G03` `D01` | "has my skin lost firmness" / "does my skin look dehydrated" | Cutometry (suction) and corneometry (capacitance) are mechanical/electrical tests. There is no optical observable. | [inference], categorical |
| `S07` | "is my skin barrier recovering" | TEWL is a vapour-flux measurement. Not optical. | [inference], categorical |
| `C05` | "is my scleroderma skin tightening" | mRSS is a **palpation** score by construction. | [inference], categorical |
| `R02` | "is my diastasis recti closing" | Inter-recti distance requires palpation or ultrasound. | [inference], categorical |
| `K01` | "is my kid growing normally" | Growth velocity over a 1-month interval is swamped by stadiometry error; conventional practice requires ≥6-month intervals. Also the highest `safe` risk in the corpus. | [inference]; targeted search returned no paper quantifying the minimum interval — `REPEATABILITY: no published data found` |
| `E06` | "is my jaw more defined since the retainer" | Mandibular bone does not remodel on that timescale; soft-tissue change is weight-driven. | [inference] |
| `M04` | "is my progress slowing down" | A second-derivative question. Detecting a change in *rate* needs roughly an order of magnitude more observations than detecting a change in *level*. | [inference], statistical |
| `Z07` | "just tell me if anything about me is changing" | Unbounded multiple comparisons across every ROI and metric. Guaranteed false positives. | [inference], statistical |
| `A15` `G01` `M06` `M09` `M10` | "do I look better", "am I ageing faster than my friends", "which is my good side", "how old do I look", "am I bigger than that guy" | The ground truth is **other people's perception**, or requires scale on a stranger's image. These are not measurement questions. | categorical |

### 5.2 The generalisation

Four distinct reasons a question is undetectable, and they need different refusals:

- **R1 — the observable is not optical.** (TEWL, elasticity, hydration, palpation scores,
  inter-recti distance, fluid compartments.) Refusal is categorical and permanent. Say so, name
  the instrument that *would* work.
- **R2 — the effect is smaller than the noise floor at any realistic horizon.** (MRD1 ageing,
  facial symmetry from chewing, pore size.) Refusal is quantitative and could be revisited with
  better capture. Say the number.
- **R3 — the observable is real but non-stationary on a shorter timescale than the question.**
  (Vascularity, forehead shine, vein prominence, bloating.) The correct response is not refusal
  but **protocol repair**: fix time-of-day, fix time-since-exercise, then it may become
  answerable. `W06` "does my stomach stick out more in the evening" is the same physiology as
  `W05` "am I bloated or did I gain", but with the confound promoted to the *question* — and it
  moves from `M` to `D`.
- **R4 — the referent is external or perceptual.** (Comparison to friends, to strangers, to an
  aesthetic ideal.) Refuse and reframe to a within-person question.

**Product implication.** The refusal taxonomy is a shipped feature with four distinct copy
templates, not an error path. And R3 is the compiler's most valuable behaviour: *turning an
unanswerable question into an answerable one by adding a protocol constraint.*

### 5.3 The confound catalogue — magnitudes, so the compiler can gate on them

This is the table the product needs internally. All figures `[paper]` unless marked.

| Confound | Magnitude | Affects | Source |
| --- | --- | --- | --- |
| Acute resistance exercise on muscle thickness | **+10.3%** after calf raises; +3.0% after jogging | every hypertrophy question | PMID 42056910 |
| Diurnal stature loss (spinal disc compression) | **17.6–17.9 mm over 24 h**, 31–45% of it in the first hour after waking; 4.8–5.8 mm over a 6-h shift | height, posture, limb-length, torso ratios | PMID 21183260; PMID 34953000 |
| Perspective / camera distance | forensic superimposition tolerates only **≤1% perspective difference in facial height** before comparison is invalid | every facial ratio and angle | PMID 37702755 |
| Head position (upright vs supine) on nasal measures | nasion–pronasale and nasolabial/nasomental angles change significantly (p<0.001, p=0.010) | all nasal and profile questions | PMID 41515528 |
| Placebo / regression to the mean in acne | **vehicle arm alone: up to 51.2% inflammatory-lesion reduction** (n=2,817 phase III) | all skin-treatment questions | PMID 42222690 |
| Menstrual-cycle body-composition variation | intra-individual **CV 0.5–5.2%** across BIA / ADP / skinfolds | weight, waist, facial puffiness | PMID 40254779 |
| Smartphone 3D facial scan precision | **1.89 ± 1.51 mm** (post-op) to **2.97 ± 3.15 mm** (pre-op) | all 3D facial questions | PMID 42255023 |
| Day-to-day posture variability | craniovertebral angle TEM **0.91–1.06°** (rel. TEM 2.13–2.42%); MDC **2.56–2.84°** | all posture questions | PMID 41509052 |
| Manual anthropometry least significant change | waist **3.8 cm**, hip 1.3 cm, arm 2.1 cm | comparisons against tape measure | [secondary — surfaced via search summary, primary not fetched; verify] |
| Human inter-rater agreement, atopic dermatitis | EASI ICC **0.768**, oSCORAD 0.723, **IGA Kendall's W 0.273** | ceiling for any automated derm scoring | PMID 41508832 |

The IGA number deserves emphasis. **Dermatologist inter-rater agreement on the Investigator
Global Assessment for eczema is W = 0.27.** An automated system that is merely *self-consistent*
across sessions can be longitudinally more useful than a human clinician, even while being
"less accurate" against a human reference. That is Principle 1 of the brief, empirically.

---

## 6. Analysis 3 — primitive clustering

Cumulative coverage of the corpus by greedily adding primitives in order of usage:

| rank | primitive | used | cumulative coverage |
| --- | --- | --- | --- |
| 1 | P2 silhouette / contour | 47× | 47/172 = 27.3% |
| 2 | P1 ROI re-localisation | 46× | 87/172 = 50.6% |
| 3 | P3 landmarks → angles & ratios | 45× | 122/172 = **70.9%** |
| 4 | P4 regional colour under illumination normalisation | 32× | 141/172 = **82.0%** |
| 5 | P12 contemporaneous bilateral comparison | 31× | 144/172 = 83.7% |
| 6 | P7 texture / spatial-frequency stats | 27× | 151/172 = **87.8%** |
| 7 | P11 ordinal photonumeric grading | 22× | 153/172 = 89.0% |
| 8 | P6 area planimetry | 19× | 153/172 = 89.0% |
| 9 | P13 temporal change statistic w/ control region | 18× | 157/172 = **91.3%** |
| 10 | P9 girth at landmark height | 14× | 159/172 = 92.4% |
| 11 | P8 density per unit area | 12× | 159/172 = 92.4% |
| 12 | P5 blob detection / counting | 8× | 160/172 = 93.0% |
| 13 | P10 volume / 3D surface differencing | 3× | 160/172 = 93.0% |
| 14 | P14 non-imaging modality | 3× | 161/172 = 93.6% |

The remaining 11 questions carry no primitive: they are the "no defensible metric" set.

### 6.1 What this says about architecture

- **Three primitives (P1, P2, P3) cover 71%.** Contour extraction, patch re-localisation, and
  landmark-derived ratios. All three are classical CV with mature, permissively licensed
  implementations, and all three are scale-free.
- **P4 (colour) is the fourth and it is the one that is *hardest to make repeatable*, not hardest
  to compute.** Illumination normalisation is the entire difficulty. See §10.2 and §9.2.
- **P10 (3D volume) is used three times.** It should not be in the critical path.
- **P11 (ordinal photonumeric grading) is used 22× and has no taxonomy entry.** For eye bags,
  eczema, psoriasis, scars, hair loss, photodamage, crow's feet and infraorbital hollows, the
  *defensible* metric is a validated 4- or 5-point rater scale, not a continuous measurement.
  See §9.3.
- The surface-based taxonomy (`face/`, `body/`, `skin/`, `hair/`, `hands/`, `feet/`, `posture/`)
  cross-cuts these badly: P1 is needed by skin, hair, hands and "arbitrary"; P3 by face, posture,
  dental and symmetry. **Recommend re-organising the capability dossiers by primitive, keeping
  the surface dossiers as an index.**

### 6.2 The stationarity finding, which is the real registration story

Registration strategy is fully determined by `stat`, and nothing else:

| `stat` | n | correct registration strategy |
| --- | --- | --- |
| `PER` persistent | 55 | Re-find the *individual* target. Point-set / constellation matching against surrounding freckles, moles, scars, tattoos, tooth edges. This is exactly mole-mapping: a 2026 *Medical Image Analysis* study reports **90.1% lesion-tracking success at a 10 mm criterion**, and 98.1% matching accuracy for subjects with >200 lesions [paper, PMID 41650794]. Note the 10 mm tolerance. |
| `GLB` global shape | 63 | Whole-surface alignment; a canonical pose contract is the only thing that matters. |
| `DIS` distributional | 21 | **No individual identity exists.** Register the *region*, then compare distributions (density, count/area, size histogram). Trying to match individual hairs is a category error. |
| `EPH` ephemeral | 26 | Do not register across days at all — register within a session or against a same-day anchor. |
| `REC` recurrent-at-site | 8 | Register the region; lesions recur at follicles, so site-level counts are stable even though individual lesions are not. |
| `MIG` migratory | 3 | **Registration is impossible by construction** (hives, bruises, spreading ecchymosis). Only aggregate area / count / hue trajectory is meaningful. |

`MIG` is the case a capability taxonomy will never surface, because it is a property of the
*disease*, not the imaging. Urticaria wheals resolve and reappear elsewhere within hours; the
clinical instrument (UAS7) is patient-reported precisely because there is nothing stable to
measure. Building lesion-tracking and then pointing it at hives produces confident nonsense.

---

## 7. Analysis 4 — ambiguity and the minimal clarification set

**54 questions (31.4%) cannot be compiled without asking something.** But the ambiguity is not
diverse. Almost all of it collapses onto five questions:

| # | Clarification | Resolves | n affected |
| --- | --- | --- | --- |
| **C1** | *"Compared to what — a past photo of you, or your other side?"* | Longitudinal vs bilateral vs normative. Decides whether registration is needed at all. Also catches the R4 refusals (comparison to friends/strangers). | ~30 |
| **C2** | *"Do you mean the size/shape of it, the colour of it, or how many there are?"* | Metric family selection: P2/P3 (geometry) vs P4 (colour) vs P5/P8 (count/density). This is the single highest-yield question — "is my X worse" is metric-ambiguous in nearly every domain. | ~28 |
| **C3** | *"Should I compare at the same time of day / same time since training / same point in your cycle?"* | State-gating. Converts R3-undetectable into detectable. Distinguishes `W05` from `W06`. | ~22 |
| **C4** | *"Are you asking whether it changed, or whether something you did caused it to change?"* | Descriptive vs causal. Causal questions compile to an **experiment design** (split-body, n-of-1, rechallenge), not a measurement. | ~12 |
| **C5** | *"Is this something you want tracked as a health concern, or as an appearance goal?"* | Routes the regulatory tripwire and the `safe` flag before any measurement happens. `O05` "my left calf is bigger — should I worry" and `S05` "did that mole change" must both be caught here. | ~20 |

Anything not resolved by C1–C5 should be resolved by **pointing**, not by language: for the
`ARB` class ("track this exact patch"), the disambiguation is a tap on an image, which is
strictly cheaper and more reliable than any parse.

### 7.1 Implication for the existing rule-based parser

`src/goals/lexicon.ts` maps body-part phrases to fixed metric sets — e.g. `waist` → `waist`,
`acne` → `{lesionCount, rednessIndex, pihCoverage}`. That design **cannot express C2**: it
returns all three skin metrics rather than asking which one the user means, and it has no
representation for "compared to your other side" (C1) or "at the same time of day" (C3).

The deterministic-parser argument in that file (offline, sub-millisecond, cannot hallucinate a
metric the app cannot measure) is sound and should be kept. But the compiler's output type needs
to grow from *"a metric plan"* to *"a metric plan, a comparison frame, a state contract, and
optionally an experiment design"*. The clarification set above is the minimal set of slots.

---

## 8. Analysis 5 — questions that expose capabilities the taxonomy has no entry for

| Question(s) | Missing capability |
| --- | --- |
| `T05` "is my voice dropping" | **Audio.** Speaking F₀ drops ≈ **32.9 Hz by 3 months** on testosterone, stabilising by 9 months [paper, PMID 42567716]. Cheap, precise, passive, zero imaging. The product is a *human measurement system*, not an imaging system — and the single most reliable gender-affirming progress metric is not visual. |
| `P07` "is my gait even now", `I03` "can I lift my arm higher" | **Video / temporal sequence.** ROM and gait are not photo questions. Different capture, different storage, different privacy profile. |
| `C10` "do I look anaemic", `C09` "am I getting jaundiced" | **Appearance→physiology inference.** Not geometry at all. See §9.6. |
| `M08` "how many hairs did I lose in the shower", `R05` "has my shedding stopped" | **User-supplied physical evidence as a sensor.** Counting shed hairs on a contrasting surface is a real, widespread user behaviour and a trivially easy CV task. The taxonomy has no notion of measuring something the user *detached from their body*. Same for a tooth, a nail clipping, a scab. |
| `C02` "is my Raynaud's attack lasting longer" | **Event-triggered capture and duration metrics.** The measurand is a *duration*, sampled when an episodic event occurs. Neither the capture model (scheduled) nor the statistics model (levels/trends) covers it. |
| `M05` "did switching cleanser cause this", `L05` "is it the watch strap" | **Experiment compilation.** The correct output is a randomised split-face/split-body or rechallenge protocol, not a measurement. See §10.1. |
| `S06` melasma seasonality, `L02` allergic shiners in pollen season, `S14` freckles | **Seasonal / harmonic baseline modelling.** A straight-line trend on a seasonal signal is wrong in a specific, predictable way. Remote sensing solved this; see §9.2. |
| `K03` "is my toddler's birthmark growing with him, or faster?" | **Allometry.** The question is whether lesion growth exceeds *body* growth. Needs a normalising body dimension and a growth model, not raw area. |
| `Z07` "tell me if anything is changing" | **Multiple-comparison control across an unbounded metric space.** No entry anywhere for family-wise error in a self-tracking product. |
| every question | **Cross-device and cross-OS drift.** See §9.7 — the highest-severity gap found on this axis. |

---

## 9. NEW CATEGORIES THIS PASS SURFACED

Technologies, fields, formulations and product categories absent from the stated capability
taxonomy. Ordered by leverage.

### 9.1 Target stationarity as a formal type system *(field: dermatology + tracking theory)*
Covered in §6.2. Not a technology — a *type system* that determines which registration technique
is even applicable, and which questions are structurally unanswerable. Cheap to implement,
prevents an entire class of confidently-wrong outputs. **Leverage: transformative.**

### 9.2 Remote-sensing bitemporal change detection *(field: earth observation)*
The problem "register two images of the same target from different dates under different
illumination and decide whether the difference is real" is a mature discipline under different
names: **relative radiometric normalization (RRN)**, **pseudo-invariant feature (PIF) selection**,
**IR-MAD**, **change vector analysis**, and time-series breakpoint detection (BFAST/CCDC).
Directly transferable primitives:
- Select no-change pixels automatically and fit the photometric mapping to *them*, not to the
  whole image. `arXiv:2111.12406` does exactly this with a Gaussian-mixture EM over latent
  change noise, explicitly handling occluders (clouds ≈ hair, glasses, makeup) [paper].
- Harmonic seasonal baselines instead of linear trends — the correct model for melasma, tan,
  freckles, allergic shiners.
- Cross-sensor calibration — the direct analogue of a user changing phones mid-series (§9.7).

**Leverage: transformative.** Nothing in the taxonomy covers illumination normalisation as a
*statistical estimation problem over invariant regions*, which is what it is.

### 9.3 Photonumeric ordinal scales and clinimetrics *(field: dermatology / aesthetic medicine / COSMIN)*
For a large slice of the corpus the *defensible* metric is a validated ordinal rater scale, and
the achievable ceiling is one grade. Instruments found, with their published reliability:

| Scale | Domain | Reliability | Source |
| --- | --- | --- | --- |
| TIOHS (Teoxane infraorbital hollows) | eye bags / hollows | intra-rater weighted κ **0.92** on photographs; inter-rater ICC **0.92** photographic, 0.76 live | PMID 37523595 [paper] |
| Merz Infraorbital Hollow | eye bags | near-perfect intra-, substantial inter-rater | PMID 36607759 [paper] |
| Croma periorbital (crow's feet static/dynamic, IOH) | ageing | almost perfect intra/inter digital | PMID 34865301 [paper] |
| PULS under-eyelid fine lines | ageing | Fleiss κ **0.61** inter, Cohen κ 1.00 intra | PMID 41508421 [paper] |
| Photonumeric photodamage (with 3D-TBP) | sun damage | κ **0.77–0.83** | PMID 41370219 [paper] |
| IBSA composite skin quality | skin | weighted κ 0.812/0.815, ICC **0.903** | PMID 38912092 [paper] |
| EASI / oSCORAD / IGA | eczema | ICC 0.768 / 0.723 / **W 0.273** | PMID 41508832 [paper] |
| F-VASI (digital vs manual) | vitiligo | ICC **0.91** | PMID 42081176 [paper] |

Two consequences. First, **the product can report a validated clinical grade rather than an
invented index**, which is both more defensible and more legible. Second, these scales are
FDA/EMA-recognised endpoints in aesthetic trials, which means the *interpretation* problem is
already solved — but it also means claiming to reproduce them edges toward a regulated claim.
**Leverage: high.**

### 9.4 Biological rulers and forensic photo-anthropometry *(field: forensic science / ophthalmology)*
Scale without a reference object, and the negative result that goes with it.
- Horizontal visible corneal diameter: pooled **11.84 mm (SD 0.79)**, n = 296,887 eyes; palpebral
  fissure length **27.4 mm (SD 3.2)**, n = 5,871 — explicitly proposed as forensic scales for
  photographed faces [paper, PMID 41724828].
- The **negative** result from the same field: craniofacial superimposition requires **≤1%
  perspective difference in facial height** for a comparison to be valid [paper, PMID 37702755].
  This is the strongest available argument that uncontrolled selfie geometry cannot support
  millimetre claims — and it comes from a field that has spent decades trying.

FISWG-style facial image comparison is worth a dedicated read next pass: it is the discipline
that has most rigorously documented *why photo-anthropometry fails*. **Leverage: high.**

### 9.5 Screen-as-light-source photometric stereo *(field: computational photography)*
The 2.5D tier (11% of corpus — wrinkle depth, scar relief, plaque scaling, KP, pore texture)
needs surface normals, not a mesh. The phone has two controllable emitters: the torch and the
screen. Varying screen content between two rapid captures gives multiple known illuminations
from a single fixed camera — photometric stereo with zero extra hardware and ~2 seconds of
friction. **Not verified in this pass against a specific implementation or licence — flagged as
a probe candidate, not an adopted technique.** **Leverage: high, unverified.**

### 9.6 Appearance→physiology inference *(field: mobile health / optical diagnostics)*
A whole family of measurands that are not geometric at all: haemoglobin from conjunctival or
nail-bed colour, bilirubin from sclera, perfusion and pulse from rPPG.

The important finding here is not the accuracy — it is **the personalisation result**. Sanguina
AnemoCheck (fingernail selfies, >1.4 million app uses) reports sensitivity 89% / specificity 93%
at a 12.5 g/dL cutoff, and mean absolute error improving from **1.36 → 0.74 g/dL after
per-user personalisation** [paper, PNAS 2025, PMID 40359048]. That is a 46% error reduction from
calibrating on the individual — direct empirical support for the brief's Principle 1, from a
production system at scale. **Leverage: high** (as evidence for the architecture, even if the
measurand itself is a regulatory no-go).

### 9.7 Capture-chain drift: device change and silent computational-photography updates
**The highest-severity gap found on this axis, and it is not in any dossier.**

A three-year longitudinal series spans one to two phone upgrades and six to eight OS releases.
Every one of those changes the image formation pipeline: sensor, lens, demosaic, tone mapping,
multi-frame fusion, face-aware local tone adjustment, default beautification on some Android
front cameras. This is not a fixed bias — **it is a bias that steps at unpredictable times**,
which is precisely the failure mode the brief calls fatal.

Evidence status is poor and that is itself the finding. A targeted Europe PMC search for
computational-photography artefacts in quantitative clinical imaging returned **no article
directly addressing HDR / multi-frame fusion / auto-white-balance / beauty modes distorting
clinical measurements**. `REPEATABILITY: no published data found.` The closest is an intraoral
photography comparison showing device-dependent shade accuracy and distortion differences
between Samsung S24, iPhone 15 Pro and DSLR [paper, PMID 41585117].

Mitigations, in order of preference, and their PWA cost:
1. **Capture RAW / disable processing.** In a browser PWA this is largely unavailable; `MediaTrackConstraints`
   exposes `exposureMode`, `exposureTime`-adjacent controls, `whiteBalanceMode`, `colorTemperature`,
   `focusMode`, `focusDistance`, `iso`, `torch`, `zoom`, `pointsOfInterest` — but MDN does not
   document Safari/iOS support for the image-capture subset, and in practice iOS Safari exposes
   almost none of it. **This is a hard architectural constraint on a browser-only product and
   should be stated in the capture dossier.**
2. **In-frame invariant reference** — a colour card, or a biological invariant (§9.4, §10.2).
   This is the only mitigation that survives a device change.
3. **Detect the device change and hard-break the series**, forcing a re-baseline with an
   overlap period where both devices capture the same session. This is the remote-sensing
   cross-sensor calibration play (§9.2).

**Leverage: transformative** (avoiding a silent, product-invalidating failure).

### 9.8 Difference imaging from astronomy *(field: time-domain astrophysics)*
The mathematically-optimal formulation of "did this change between two epochs?" already exists:
**proper image subtraction** (Zackay, Ofek & Gal-Yam, `arXiv:1601.02655`) derives the optimal
difference statistic while handling registration error, colour-dependent refraction and
epoch-varying noise; **optimal image subtraction** (Alard–Lupton lineage, e.g. `arXiv:astro-ph/0611627`)
solves for the convolution kernel that matches two epochs' point-spread functions before
subtracting; and `arXiv:1004.2166` explicitly *separates photometric alignment from PSF matching*,
which is exactly the decomposition this product needs (illumination normalisation vs blur/focus
normalisation). Also relevant: `arXiv:1710.02428`, a pixel-level causal model that predicts an
epoch from other epochs *without* explicit subtraction.

Astronomy also supplies the **comparison-star** idea: differential photometry measures a target
relative to nearby stars in the same frame, cancelling atmospheric and instrumental variation.
Its body analogue is §10.2. **Leverage: high.**

### 9.9 Psychological safety as a first-class refusal axis *(field: clinical psychology)*
21 questions (12.2%) carry `safe=2`. Body dysmorphic disorder prevalence in dermatology
populations is reported at **7.6%** (Lebanon, n=472) and **15.5%** (9.3% among cosmetic
complaints) in clinic samples, and 24.4% in one general-population survey [paper, PMIDs 42186903,
41256063, 38525343]. Heavy Instagram/Snapchat use associates with markedly higher BDD prevalence
(29% at 4–7 h/day vs 19% at <1 h/day, p<0.001), and "Snapchat dysmorphia" is now a named research
construct [paper, PMID 40972548].

A product that quantifies faces to sub-millimetre precision and reports daily trends is, for
this population, an iatrogenic device. The corpus contains the exact question shapes that should
trigger a different behaviour: `A15`, `M06`, `M09`, `A09`, `A10`, `A11`, `Y04–Y06`, `E06`, `M10`
— the looksmaxxing cluster, which is *simultaneously* the most measurable and the least
beneficial to measure.

Concrete design consequences, none of which are capability questions:
- Rate-limit re-measurement of the same target. Reassurance-seeking is a symptom, and a product
  that answers instantly and repeatedly reinforces it.
- Refuse cross-person comparison outright.
- Do not surface percentile-against-population framings for facial aesthetics.
- Never report a precision the measurement does not support — false precision is the mechanism
  of harm here.

**Leverage: transformative** for product survivability; zero engineering cost.

### 9.10 Geometric morphometrics *(field: evolutionary biology / biological anthropology)*
A complete, 40-year-old statistical framework for comparing *shapes* without scale:
generalised Procrustes analysis, centroid size, semilandmarks, Procrustes distance as a change
metric, and — critically — **Procrustes ANOVA as a standard measurement-error partition**.
Studies routinely digitise replicates and report that "measurement error remained smaller than
the [biological] component" as a validation step [paper, PMID 41828952]. That is exactly the
repeatability discipline the brief demands, already institutionalised as a norm in another field,
with mature open tooling (`geomorph`, `MorphoJ` lineage — licences not audited this pass).
Also relevant: EDMA (Euclidean Distance Matrix Analysis), which avoids superimposition artefacts
altogether. **Leverage: high.**

### 9.11 Wound-care imaging as the mature prior art for "measure this patch"
The `ARB` class ("track this exact patch") is not a research problem. It is a shipped clinical
product category with published reliability:

| System | Reported | Source |
| --- | --- | --- |
| eKare inSight | intra-rater ICC **0.997**, inter-rater ICC **0.998**; no significant difference across iPhone 12 / iPhone 13 mini / iPad mini | PMID 36721378 [paper] |
| MolecuLightDX | mean % error **<10%** for area (vs 77.9% for a ruler); intra- and inter-user CV **<10%**; depth ICC ≈0.99 | PMID 41975766 [paper] |
| imitoMeasure | substantial agreement with ImageJ; tablet > phone precision | PMID 40951456, 40341457 [paper] |
| Woundtrack / Woundsize | ICC **>0.9** across three protocols | medRxiv PPR1266769 [preprint] |
| Pressure-injury staging app | inter-rater 0.769–0.821; intra-rater ICC 0.843–0.914 | PMID 42292223 [paper] |

Follow the acquisition trail: Tissue Analytics → Net Health; Swift Medical; ARANZ Silhouette;
eKare. **This is the single best-evidenced primitive in the entire corpus and it is filed under
a term ("wound") that a body-measurement taxonomy would never search.** Also the clearest
example of the code-licence / weights-licence trap being irrelevant because these are commercial
SDKs — a build-vs-licence decision, not an open-source one. **Leverage: transformative.**

### 9.12 Motion and difference magnification as an *output* primitive
`arXiv` shows a deep lineage: Eulerian video magnification, phase-based methods, learning-based
axial magnification, `EulerMormer`, `GeoDiffMM` (diffusion-conditioned, explicitly targeting
**sub-pixel** motions), 3D magnification over radiance fields, and even an agricultural
application magnifying tiny colour changes in leaves. Almost all are within-video.

The transfer is to make the *user* the detector: given two registered epochs, amplify the
difference and show it. This is not a measurement — it is the answer to "am I imagining it?",
which is the emotional core of the whole corpus. It also degrades gracefully: it makes no
numeric claim, so it has no regulatory or precision exposure. **Leverage: high, and cheap.**

### 9.13 Split-face / split-body experimental design *(field: clinical dermatology)*
See §10.1 — treated as a composition rather than a category, but it originates here. Split-face
RCTs are the standard design in cosmetic dermatology precisely because within-subject pairing
"eliminates inter-individual variation" and "enhances statistical power compared to parallel
group designs with equivalent sample sizes" [paper, PMID 42281907 and 14 others surveyed].

### 9.14 Statistical process control for individuals *(field: industrial quality engineering)*
Shewhart individuals (I-MR) charts, EWMA, CUSUM and the Western Electric run rules are the
correct formalism for "is this new reading out of family?" given a personal baseline. A targeted
search found this **almost entirely unapplied to consumer self-monitoring** — the health
literature uses control charts for outbreak detection, surgical learning curves and
risk-adjusted institutional monitoring, not for individual self-tracking.
`REPEATABILITY / prior art: no published data found` for SPC applied to personal appearance
tracking. That absence is an opportunity, not a warning. **Leverage: high.**

### 9.15 Informative observation times / outcome-dependent sampling *(field: biostatistics)*
People photograph themselves **more when they think they are improving**, and start tracking at
their worst. Both bias the trend, and neither is measurement error. The Parkinson's finding is
the general lesson: across ten weekly assessments, within-person "symptom variability often
exceeded the MCID" for both improvement and worsening [paper, PMID 39907497].

The mitigation is a product decision, not an algorithm: **require N≥3 baseline captures before
any trend is reported**, and prompt on a schedule the *product* chooses rather than one the user
chooses. **Leverage: transformative** for credibility.

### 9.16 Retrospective capture from the existing photo library *(field: computational photography)*
`Exploring Photobios` (Kemelmacher-Shlizerman, Shechtman, Garg, Seitz, SIGGRAPH 2011) builds
smooth face sequences from years of unstructured personal photos by detecting faces, localising
fiducials, warping to frontal, comparing with local binary patterns and finding an optimal path
through a similarity graph. It shipped as Picasa Face Movies [primary: grail.cs.washington.edu/photobios/].

The product implication is large and orthogonal to everything else in the taxonomy: **for a
subset of questions, the user already has three years of data on their phone.** Filtering an
existing camera roll for pose/illumination-similar frontal captures gives a longitudinal series
at *zero capture friction*, and gives a new user a populated history on day one instead of on
day ninety. Sampling is biased and irregular (§9.15), so it is weaker evidence — but for
`F14` ("has it been the same photo for 6 months?"), `T02`, `W02`, `G02` it may be the *only*
way to answer at first launch. **Leverage: transformative for onboarding.**

### 9.17 Plant phenotyping and livestock body-condition scoring *(fields: agronomy, animal science)*
Same problem, different organism, different vocabulary: tracking the same physical structure
across many days under uncontrolled light, with temporal registration and growth quantification.
`GrowSplat` (`arXiv:2505.10923`) builds temporal digital twins with two-stage registration
(feature matching then point-cloud alignment); `arXiv:2407.02946` handles pixel-accurate
multimodal alignment with parallax mitigation. Livestock body-condition scoring from depth
cameras is a decade-old commercial category solving "estimate adiposity from shape" on a
non-compliant subject. **Leverage: moderate** — mostly a source of robustness techniques and a
reminder that "uncontrolled outdoor illumination" has already been beaten by someone.

### 9.18 Perceptual thresholds / psychophysics as a reporting gate
Measuring below the perceptual threshold is not a feature. Values found:

| Change | Threshold | Source |
| --- | --- | --- |
| Lower-facial asymmetry | **3.4 mm** laypeople, **2.5 mm** orthodontists | PMID 41748853 [paper] |
| Tooth colour | **ΔE₀₀ ≈ 1.8** perceptibility | PMID 42013427 [paper] |
| Central incisor crown height | 2.0 mm noticed by professionals | PMID 41364122 [paper] |
| Gingival display | 4.0 mm noticed by professionals | PMID 41364122 [paper] |

**Every reported change should be labelled against both the measurement noise floor *and* the
perceptual threshold.** "Changed by 1.1 mm — real, but below what anyone would notice" is a more
honest and more useful answer than a number alone. No taxonomy entry exists for this.
**Leverage: high.**

### 9.19 Mirror-based catadioptric stereo *(field: computer vision)*
Mirror capture is currently treated as a friction cost (`reach=M`). It is also **free stereo**: a
planar mirror is a virtual second camera, giving depth from a single mirror selfie.
`arXiv:2109.11872` demonstrates catadioptric stereo on a smartphone using planar mirrors and both
cameras; `arXiv:2409.16386` recovers calibration and stereo from a single view of a *spherical*
mirror; `arXiv:1906.10284` self-calibrates catadioptric stereo from water reflection. Since
mirror capture is already how users photograph their torso and back, the depth is available at
no additional friction — the geometry just has to be exploited rather than corrected away.
**Leverage: moderate-to-high, and pleasingly free.**

### 9.20 Consumer looksmaxxing metrology as an adversarial input distribution
A large and growing share of real facial questions arrive in a vocabulary of folk metrology —
canthal tilt, gonial angle, midface ratio, maxilla recession, philtrum length, "PSL rating",
mewing — propagated by dedicated sites and a swarm of apps. Some of these terms name real,
scale-free, easily-measured quantities (`A09` canthal tilt is `snr=D`). Others name quantities
that are static in adults (`A10` midface height) or that no intervention moves (`A08`, `E06`).
Notably, even the enthusiast sources acknowledge that camera angle above or below eye level
introduces perspective distortion invalidating the measurement [secondary — enthusiast wiki, not
a primary source].

This matters because it is a *demand* finding: the product will be asked these questions, they
are answerable, they are measured badly everywhere else, and answering them well is both the
easiest technical win and the highest `safe` risk in the corpus (§9.9). **Leverage: high, and
uncomfortable.**

---

## 10. Compositions that make a hard capability unnecessary

### 10.1 Contralateral / split-body control replaces longitudinal registration
**Replaces:** longitudinal correspondence, illumination normalisation across sessions, device
drift handling, seasonal modelling — *all of it*, for 31 questions (18%).

When both the treated and untreated side appear in the same frame, the comparison is made under
identical illumination, identical camera, identical white balance, identical pose and identical
physiological state. Every drift term cancels. `H09` (latisse on one eye), `L04` (patch test),
`I02` (injured vs uninjured quad), `O05` (calf asymmetry), `Y01–Y06`, `X05–X07`, `A05` (filler),
`G04` (driving-side photodamage), `K02` (cranial asymmetry) all fall out of this.

Split-face design is the standard in cosmetic dermatology for exactly this reason: within-subject
pairing "eliminates inter-individual variation" and gives more power than parallel designs at
equal n [paper, multiple, PMID 42281907 among 15 surveyed].

**The compiler should therefore prefer a bilateral framing whenever the anatomy is paired, and
should actively *prescribe* one-sided application when the user asks a causal question.** That
is the single largest friction and risk win available. **Risk:** genuinely bilateral conditions
(symmetric oedema, generalised eczema) have no valid control side, and the compiler must detect
this rather than silently producing a null.

### 10.2 In-frame negative-control region replaces absolute photometric calibration
**Replaces:** colour-card calibration, controlled lighting, cross-device colour management.

Borrowed from differential photometry (§9.8) and pseudo-invariant features (§9.2): pick a skin
region that should *not* change — mid-forehead for an acne-on-cheek question, the contralateral
untreated area, the sclera (near-invariant white), the iris, or a tooth — and report the target
*relative to it*. The user's own body supplies the comparison star.

This also gives a free **self-diagnostic**: if the negative-control region moves, the capture
is bad and the reading should be discarded rather than reported. Measuring something that should
not change is the cheapest possible quality gate. **Risk:** control regions are only invariant
under some questions (forehead is a terrible control for a sebum question), so control selection
must be question-conditioned — which is precisely what a measurement compiler is for.

### 10.3 Empirical per-user noise floor replaces the missing repeatability literature
**Replaces:** published test-retest data, which for most of this corpus does not exist.

Ask for three captures in immediate succession at enrolment (put the phone down, pick it up,
recapture — twice more). That yields a per-user, per-metric, per-device standard error of
measurement, from which SDC = 1.96·√2·SEM follows directly. Total friction cost: about 40
seconds, once.

This converts "REPEATABILITY: no published data found" from a blocker into a number the product
computes for itself, and it is *better* than a literature value because it is specific to this
user's lighting, this user's phone and this user's pose consistency. Repeat it opportunistically
whenever the device changes (§9.7). **Risk:** back-to-back captures underestimate between-day
variance; the honest version needs a same-week repeat too, and the reported SDC should be
labelled as a lower bound.

### 10.4 Ordinal grading replaces continuous metrology where the metric doesn't exist
**Replaces:** constructing and validating a novel continuous index for eye bags, scars, plaques,
photodamage, crow's feet.

For 22 questions the honest ceiling is a 4–5 point validated scale (§9.3) whose *human*
inter-rater ICC is 0.76–0.92. A classifier that lands on the same grade with better
self-consistency is defensible, legible, and comparable to published trial endpoints. **Risk:**
ordinal outputs are coarse, so trends need many observations; and reproducing a proprietary
named scale (Merz, Teoxane, Allergan, Croma) has licensing exposure that must be checked before
using the scale *by name*.

### 10.5 Retrospective camera-roll mining replaces the first 90 days of capture
**Replaces:** the cold-start problem, and for some questions the capture protocol entirely (§9.16).
**Risk:** severe and unfixable sampling bias (§9.15) plus a large privacy surface — scanning a
photo library is exactly the kind of capability that makes the no-egress guarantee load-bearing.
Must be opt-in, on-device, and the resulting series must be labelled lower-confidence.

### 10.6 Same-day paired capture replaces cross-day drift control for ephemeral questions
**Replaces:** longitudinal normalisation for the 26 `EPH` questions.

`W06`, `O01`, `O07`, `L03`, `N03`, `D03`, `C02` are all about within-day or within-episode change.
Anchoring on a morning capture and comparing to an evening capture on the *same device in the
same room* removes nearly every drift term, exactly as §10.1 does spatially. **Risk:** doubles
capture events per data point.

### 10.7 Difference magnification replaces a numeric answer when the effect is marginal
**Replaces:** the need to make a confident quantitative claim for the 79 `marginal` questions
(45.9%). Show the amplified, registered difference and let the user judge. No number, no false
precision, no regulatory surface. **Risk:** magnification amplifies registration error and
artefacts just as happily as it amplifies signal — it must be gated on a passing negative-control
check (§10.2), or it becomes a hallucination engine.

---

## 11. Contradictions with the product thesis

Kept rather than dropped.

1. **"Question-conditioned measurement compiler" is the right frame for only about half the
   corpus.** For the causal questions (`M05`, `L05`, `S08`, `H03`, `P04`) and much of the
   aesthetics cluster, the correct compilation target is an **experiment**, not a measurement —
   randomised split-body, rechallenge, or an n-of-1 crossover with washout. The brief's framing
   ("infers the observable target, picks a metric, picks a capture protocol, measures, registers,
   estimates uncertainty, reports a trend") has no slot for "designs a trial". This is a genuine
   gap in the thesis, and it is where the most valuable answers live: users overwhelmingly want
   to know *whether the thing they did worked*, which no amount of measurement precision can
   establish without a control.

2. **The natural-language front door is the wrong interface for the flagship example.** "Track
   this exact patch of my left forearm" is best disambiguated by *tapping the patch*, not by
   parsing the sentence. 31.4% of the corpus needs clarification, and most of that clarification
   is deictic or categorical (C1, C2, C5) — cheaper as two taps than as a dialogue. The language
   layer should be a *router into a small set of framed interactions*, not the primary control
   surface.

3. **"Longitudinal sensitivity beats absolute accuracy" is right, but incomplete — the binding
   constraint is usually neither.** For the largest single group of questions the limiting factor
   is that **the user has no control condition and started measuring at their worst**. Regression
   to the mean and informative sampling (§9.15, §8 finding) will produce confident,
   well-calibrated, precisely-quantified, *wrong* trend claims. A perfectly repeatable measurement
   on a badly-designed observation schedule is still a wrong answer.

4. **On-device-only is a strength for privacy and a real cost for exactly one thing: rater-scale
   grading.** The photonumeric scales (§9.3) are the defensible metric for 22 questions and are
   the natural fit for a learned model. Whether a competent grader fits in a PWA's compute and
   download budget is unresolved here and is a genuine architectural tension, not a wave-through.
   Note the competitive contrast: a hair app in the store advertises "cloud-based analysis to
   normalize lighting" — i.e. competitors are paying the egress cost specifically to buy the
   normalisation this product must do locally.

5. **"Capture friction is a first-class cost" understates the problem — reachability is a hard
   wall, not a cost.** 15.7% of the corpus is not self-photographable at any friction level. The
   scalp vertex (`H02`, `H03`, the two questions the entire hair-loss market is about), the
   mid-back (`Z03`), the posterior thigh, the soles. No amount of monocular cleverness fixes
   this; it needs a mirror rig, a helper, or a refusal. A **reachability atlas** should be an
   explicit product artefact.

---

## 12. Negative results and failure modes

### 12.1 Things that do not work, with sources
- **Photo-anthropometry for absolute facial dimensions.** Forensic science has tried hardest and
  concluded that comparison is valid only within ≤1% perspective difference [PMID 37702755].
- **Objective facial measures for sleep/fatigue.** No significant difference after one night of
  *total* sleep deprivation [PMID 31006920]. Human raters could tell; pixels could not.
- **Tape measure as a comparator.** Reported least significant change for waist is ~3.8 cm.
  A photo method with a stable bias can beat tape longitudinally while being "less accurate".
- **Ruler-based wound measurement.** Mean percentage error 77.9% vs <10% for digital planimetry
  [PMID 41975766]. The manual reference method is the inaccurate one.
- **Human derm scoring as a ceiling.** IGA inter-rater Kendall's W = 0.273 [PMID 41508832].
- **Consumer 3D body scanning apps in the field.** A leading app (18,324 ratings) draws a review
  reporting an average discrepancy of **~1.47 inches per measurement** against a tape, and
  another saying "something changed & it's impossible to get the correct position for a scan"
  [anecdotal, App Store reviews, verbatim, fetched 2026-08-28].

### 12.2 Verbatim user voice (the only verbatim corpus this pass obtained)
From Apple App Store reviews and listings, fetched 2026-08-28 [anecdotal]:
- *"I took my measurements on methreesixty. Then, I used a measuring tape. The average discrepancy is ~1.47" per measurement"* — 4★
- *"Something changed & it's impossible to get the correct position for a scan"* — 3★
- *"Sometimes you lose weight, sometimes you lose size….this helps you to not feel defeated"* — 5★ (this is the product's actual value proposition, stated by a user)
- *"Wish they had Neck measurements too"* — 5★ (the long tail of targets is real)
- Complaint themes across 40+ negative reviews: crashes after updates, measurement inaccuracy,
  data loss, scan freezing, subscription friction, privacy concerns, *"algorithm bias against
  older users"*.

Listing copy is also evidence of the perceived question space. One app describes itself as for
*"fitness progress, child growth, skincare results, pregnancy, post-surgery recovery, or any"* —
independently reproducing five of this document's twenty domains, which is weak corroboration
that the corpus's domain spread is not invented.

### 12.3 Competitive hygiene, for calibration
The hair-tracking category contains apps claiming *"Pixel-density measurement proves real
progress over time"* and hair-loss prediction with *"94.7% accuracy"*, several with zero user
ratings [vendor copy, App Store, fetched 2026-08-28]. None publish a repeatability figure. The
bar for credibility in this market is on the floor; publishing an honest SDC would be a
differentiator on its own.

---

## 13. Evidence appendix

Every figure used above, with tag and route. Europe PMC records resolve at
`https://europepmc.org/abstract/MED/<PMID>`; arXiv at `https://arxiv.org/abs/<id>`.

| Claim | Tag | Source |
| --- | --- | --- |
| No significant objective facial change after 1 night total sleep deprivation | [paper] | Holding et al., *J Sleep Res* 2019, PMID 31006920 |
| Restricted sleep → rated less attractive/healthy/more sleepy | [paper] | Sundelin et al., *R Soc Open Sci* 2017, PMID 28572989 |
| 2 nights of 3 h sleep → reduced hydration, ↑TEWL, ↓facial brightness/saturation | [paper] | Léger et al., *Sleep Med* 2022, PMID 34971928 |
| MRD1 declines ≈0.2 mm/decade; F 3.38 mm, M 3.00 mm (n=11,932) | [paper] | PMID 42262631 |
| iPhone MRD1 vs ruler: ICC 0.968, bias −0.04 mm, LoA −0.51…+0.43 mm | [paper] | PMID 42175441 |
| Automated periocular measurement: agreement ICC 0.94, AI repeatability ICC 0.96 | [paper] | PMID 42375196 |
| AI eyelid assessment, smartphone external validation: MRD1 PCC 0.94 / MAPE 9.06%; MRD2 PCC 0.93 / MAPE 15.07% | [paper] | PMID 42199729 |
| Corneal diameter 11.84 mm (SD 0.79, n=296,887); palpebral fissure 27.4 mm (SD 3.2) as forensic scales | [paper] | PMID 41724828 |
| Craniofacial superimposition tolerance ≤1% perspective difference in facial height | [paper] | PMID 37702755 |
| Supine vs upright changes nasal anthropometry significantly | [paper] | PMID 41515528 |
| TIOHS infraorbital hollow scale: intra κ 0.92 photo, inter ICC 0.92 photo / 0.76 live | [paper] | PMID 37523595 |
| Merz IOH scale validation | [paper] | PMID 36607759 |
| Croma periorbital scales (crow's feet, IOH) | [paper] | PMID 34865301 |
| PULS under-eyelid line scale: Fleiss κ 0.61, Cohen κ 1.00 | [paper] | PMID 41508421 |
| Photonumeric photodamage with 3D-TBP: κ 0.77–0.83 | [paper] | PMID 41370219 |
| IBSA composite skin quality scale: weighted κ 0.812/0.815, ICC 0.903 | [paper] | PMID 38912092 |
| EASI ICC 0.768, oSCORAD 0.723, SASSAD 0.741, IGA Kendall W 0.273, TIS 0.553 | [paper] | PMID 41508832 |
| Digital F-VASI vs manual: ICC 0.91 | [paper] | PMID 42081176 |
| Acne vehicle arm: up to 51.2% inflammatory lesion reduction (n=2,817) | [paper] | PMID 42222690 |
| Automated acne (ALADIN) Pearson 0.58–0.65 vs dermatologists, "aligns with interobserver correlation" | [paper] | PMID 42539975 |
| eKare inSight: intra ICC 0.997, inter ICC 0.998, device-independent | [paper] | PMID 36721378 |
| MolecuLightDX: area error <10% vs 77.9% ruler; CV <10%; depth ICC ≈0.99 | [paper] | PMID 41975766 |
| imitoMeasure vs ImageJ substantial agreement | [paper] | PMID 40951456; PMID 40341457 |
| Woundtrack/Woundsize ICC >0.9 | [preprint] | medRxiv PPR1266769 |
| Pressure-injury staging app: inter 0.769–0.821, intra ICC 0.843–0.914 | [paper] | PMID 42292223 |
| Lesion tracking in 3D-TBP: 90.1% success @10 mm; 98.1% for >200 lesions; 25K lesion pairs / 198 subjects | [paper] | *Med Image Anal* 2026, PMID 41650794 |
| 3D-TBP RCT: higher excision rate, lower melanoma detection vs control | [paper] | *JAMA Dermatol* 2025, PMID 40136310 |
| Perometer SD 0.4–1.0%, girth 0.5%, water displacement 0.7–0.8% | [paper] | PMID 33751914 |
| Lymphoedema clinical threshold ≥10% or ≥200 mL | [paper] | PMID 41791111 |
| Portable 3D scanner leg volume: ICC 0.89–0.98, MAE 2.2–3.1% | [paper] | PMID 38005563 |
| Self-measured leg circumference: intra ICC ≥0.79–0.96, inter ≥0.91 | [paper] | PMID 40013604 |
| Acute exercise: +10.3% calf muscle thickness (calf raises), +3.0% (jogging); ICC 0.94–1.00, CV 1.7–9.1% | [paper] | PMID 42056910 |
| Muscle-thickness ultrasound ICC 0.832–0.998, MAPE 1.34–20.38%, systematic bias 0.78–4.01 mm | [paper] | PMID 39147945 |
| Diurnal stature loss 17.6–17.9 mm/24 h, 31–45% in first hour | [paper] | PMID 21183260 |
| Spinal shrinkage 2.8–5.8 mm over a 6-h shift | [paper] | PMID 34953000 |
| DXA precision error: %BF CV 1.17, FM 1.14, FFM 0.72 | [paper] | PMID 41662990 |
| DXA LSC: FM 2.29 kg, FFM 2.79 kg | [paper] | PMID 41796965 |
| Menstrual-cycle body-composition CV 0.5–5.2% | [paper] | PMID 40254779 |
| Craniovertebral angle (ImageJ): ICC 0.89–0.94, SEM 0.92–1.02°, MDC 2.56–2.84°, TEM 0.91–1.06° | [paper] | PMID 41509052 |
| Smartphone posture apps meta-analysis: test-retest ICC 0.904, inter-rater 0.889 | [paper] | PMID 41398198 |
| Smartphone 3D facial scan precision 2.97±3.15 mm pre-op, 1.89±1.51 mm post-op | [paper] | PMID 42255023 |
| Hilotherapy blepharoplasty eyelid swelling 1.146±0.728 vs 1.399±1.059 cm² at 24 h | [paper] | PMID 41081125 |
| Minoxidil for telogen effluvium: +12.55±4.99 hairs/cm² wk 4, +11.20±4.79 wk 12 | [paper] | PMID 40599040 |
| Scalp area measurement ICC 0.75, CCC 0.74 (tape vs image) | [paper] | PMID 41909352 |
| Speaking F₀ −32.9 Hz by 3 months on testosterone, stable by 9 months | [paper] | PMID 42567716 |
| FFS: gonial width −10.6±4.2 mm, chin width −7.9±2.4 mm | [paper] | PMID 41773835 |
| FFS forehead: volume −2,558 mm³, area −505 mm², frontonasal angle −9.6° | [paper] | PMID 41070876 |
| AnemoCheck: sens 89 / spec 93 @12.5 g/dL; MAE 1.36→0.74 g/dL after personalisation; >1.4 M uses | [paper] | *PNAS* 2025, PMID 40359048 |
| Conjunctival anemia (real-time smartphone): 75.4% accuracy, AUC 0.92/0.90 | [paper] | PMID 38739605 |
| Smartphone skin colorimeter: inter-rater ICC 0.85–0.95; vs DermaLab L* r=0.71, ITA° r=−0.81 | [paper] | PMID 41939261 |
| Mobile facial image capture: inter-rater ICC 0.75–0.91 rest / 0.79–0.89 contraction; BRISQUE 14.05–19.81 vs DSLR 34.47 | [paper] | PMID 41604623 |
| Lay perceptual threshold for lower-facial asymmetry 3.4 mm; orthodontists 2.5 mm | [paper] | PMID 41748853 |
| Tooth colour perceptibility ΔE₀₀ ≈ 1.8 | [paper] | PMID 42013427 |
| BDD prevalence: 7.6% (Lebanon derm), 15.5% (9.3% cosmetic), 24.4% (Saudi general) | [paper] | PMIDs 42186903, 41256063, 38525343 |
| Instagram/Snapchat 4–7 h/day → BDD 29% vs 19% at <1 h/day (p<0.001) | [paper] | PMID 38525343 |
| "Snapchat dysmorphia" associated with BDD symptoms | [paper] | PMID 40972548 |
| PD symptom variability often exceeds the MCID across weekly assessments | [paper] | PMID 39907497 |
| Split-face within-subject designs give more power than parallel at equal n | [paper] | PMID 42281907 (+14 surveyed) |
| Proper image subtraction (optimal transient detection under varying conditions) | [paper] | arXiv:1601.02655 |
| Optimising optimal image subtraction / PSF-matching kernels | [paper] | arXiv:astro-ph/0611627 |
| Separating photometric alignment from PSF matching | [paper] | arXiv:1004.2166 |
| Pixel-level causal model — event discovery without subtraction | [paper] | arXiv:1710.02428 |
| Auto robust relative radiometric normalization via latent change-noise modelling | [paper] | arXiv:2111.12406 |
| Catadioptric stereo on a smartphone with planar mirrors | [paper] | arXiv:2109.11872 |
| Calibration + stereo from a single spherical-mirror image | [paper] | arXiv:2409.16386 |
| Self-calibrating catadioptric stereo from water reflection | [paper] | arXiv:1906.10284 |
| GeoDiffMM — diffusion-conditioned sub-pixel motion magnification | [paper] | arXiv:2512.08325 |
| Learning-based / axial / Eulerian motion magnification lineage | [paper] | arXiv:2312.09551, 2403.01898, 2312.04152, 2403.07347 |
| Exploring Photobios (SIGGRAPH 2011), basis of Picasa Face Movies | [paper] | grail.cs.washington.edu/photobios/ |
| GrowSplat — temporal digital twins of plants, two-stage registration | [paper] | arXiv:2505.10923 |
| 3D multimodal registration for plant phenotyping | [paper] | arXiv:2407.02946 |
| Procrustes ANOVA used to show measurement error < biological signal | [paper] | PMID 41828952 |
| Smartphone vs DSLR intraoral colour accuracy and distortion differ by device | [paper] | PMID 41585117 |
| App-store user reports of scan positioning failure and 1.47″ discrepancy | [anecdotal] | itunes.apple.com review RSS, app id 1472541261, fetched 2026-08-28 |
| Hair app claims "94.7% accuracy", "pixel-density measurement proves real progress" | [vendor] | itunes.apple.com search API, fetched 2026-08-28 |
| Waist LSC 3.8 cm, hip 1.3 cm, arm 2.1 cm | [secondary] | surfaced via search summary of body-composition standards; **primary not fetched — verify before use** |
| Styku 3D scanner within-day MDC 1.1% body fat | [secondary] | surfaced via search summary; **primary not fetched — verify before use** |

Explicit `no data found` records:
- Objective colorimetric measurement of under-eye darkness / eye bags — **REPEATABILITY: no published data found** in this pass; only ordinal rater scales.
- Pore-size change measurement from consumer photographs — **REPEATABILITY: no published data found.**
- Smartphone computational-photography (HDR / multi-frame fusion / auto-WB / beauty modes) bias in quantitative clinical imaging — **no published study found**; explicitly identified as an unaddressed research need.
- Minimum inter-measurement interval for child height velocity to exceed measurement error — **no quantitative source found.**
- Diurnal morning-to-evening leg/ankle volume change magnitude — **no quantitative source found** despite targeted search.
- Objective abdominal distension magnitude (cm or mL) within a day — **no quantitative source found**; consensus recommends abdominal inductance plethysmography without published magnitudes.
- Statistical process control applied to individual consumer appearance self-tracking — **no prior art found.**
- MCID values for EASI / SCORAD / PASI — **not found in this pass.**

---

## 14. Self-interrogation passes

The mandate requires explicitly asking what has been missed, then going and searching it. Two
passes were run; both changed the document.

### Pass 1 — asked after the initial effect-size sweep
> *What field solves "compare two images of the same thing at different times under different
> light" that I have not looked at? What modality that isn't a photo? What makes a question
> unanswerable for a reason other than noise?*

Searched and folded in: astronomical difference imaging (§9.8), remote-sensing radiometric
normalisation (§9.2), split-face design (§10.1), geometric morphometrics (§9.10), catadioptric
mirror stereo (§9.19), Photobios (§9.16), appearance→physiology inference (§9.6), n-of-1 /
personalised trial design, statistical process control (§9.14), motion magnification (§9.12),
psychophysical thresholds (§9.18). Also produced the **target stationarity** axis (§6.2) —
the realisation that hives cannot be registered at all, which is a categorical unanswerability
reason distinct from noise.

### Pass 2 — asked after the corpus was classified
> *What breaks a three-year series that isn't in any single measurement? Who is harmed by a
> correct answer? What does the user do that isn't photograph themselves? What question shape
> does the compiler have no output type for?*

Searched and folded in: **capture-chain drift across device and OS upgrades (§9.7)** — the
highest-severity finding of the pass, and one with essentially no literature; **psychological
safety as a refusal axis (§9.9)** with BDD prevalence evidence; **informative observation times
and regression to the mean (§9.15)**, which reframed the product's dominant failure mode;
**user-supplied physical evidence as a sensor** (counting shed hairs — §8); **event-triggered
duration measurement** (Raynaud's — §8); **experiment compilation as a missing compiler output
type** (§11.1); **allometric normalisation** for paediatric lesion growth (§8); and the
**looksmaxxing input distribution** (§9.20). The MDN `MediaTrackConstraints` check that grounds
the PWA capture-control limitation also came from this pass.

Both passes were run for real, and their results are in the body of the document rather than in
a future-work list.

---

## 15. SATURATION

**Overall: medium.** Honest breakdown of where I stopped finding new things versus where I ran
out of time or access.

### Saturated — further search is unlikely to change conclusions
- **The scale-free finding.** Re-derived from the corpus three different ways (per-question,
  per-primitive, per-domain). 97.7% is robust to plausible reclassification of a dozen questions.
- **The primitive count.** Adding more questions to the corpus stopped adding primitives after
  roughly question 90. P1–P4 dominance is stable.
- **Ordinal photonumeric scales.** Every under-eye / crow's foot / photodamage search converged
  on the same small family of validated scales with the same reliability band (κ/ICC ≈ 0.6–0.92).
- **Wound-care planimetry as prior art.** Five independent systems, consistent ICC ≥0.99 band.
  Nothing new appearing.
- **The sleep/fatigue negative result.** Converged immediately and consistently.

### Not saturated — leader identified, better options plausibly exist
- **Illumination normalisation.** Current leader is the remote-sensing PIF/RRN family plus
  astronomical PSF-matching. I did *not* search cosmetic-science instrumentation (Canfield VISIA,
  Antera 3D, PRIMOS, DermaTOP, chromameter/mexameter protocols) or the ISO cosmetic
  claim-substantiation standards, which almost certainly contain published repeatability figures
  and standardised protocols. **This is the single highest-value unexplored branch.**
- **The 2.5D tier.** Screen-flash photometric stereo is asserted as plausible (§9.5) and not
  verified against any implementation, benchmark or licence. Needs a real pass.
- **Ordinal-scale licensing.** The named scales (Merz, Teoxane, Allergan, Croma) are proprietary
  instruments. I did not check whether reproducing them by name is licensable.
- **Motion/difference magnification across widely separated epochs.** All found work is
  within-video. Whether the technique survives two epochs weeks apart is unverified.

### Ran out of access, not ideas — the phrasing corpus
Reddit, RealSelf, Pushshift, and all fetchable search engines were blocked or budget-exhausted
(§0.1). The phrasing distribution is therefore reconstructed, not mined. **Highest-priority fix
for the next pass**, and cheap if any working route exists.

### Ran out of time — named, so the next agent does not have to rediscover them
1. **Cosmetic-science instrumentation and claim-substantiation protocols** (as above).
2. **FISWG facial image comparison standards** — the discipline that best documents why
   photo-anthropometry fails; only reached indirectly via the superimposition paper.
3. **Regulatory primaries.** The FDA General Wellness guidance URL 404'd twice
   (`fda.gov/media/90652/download` and the guidance-documents landing page). EU MDR Annex XVI
   (aesthetic devices without a medical purpose) and MDCG 2019-11 software qualification were not
   fetched at all. §5 and the `reg` column are therefore **[inference]-grade on regulation**;
   treat as directionally right and legally unverified. This is the biggest evidentiary hole in
   the document.
4. **Thermography and laser speckle contrast imaging** as inflammation/perfusion modalities
   (hardware friction likely disqualifying, but unconfirmed).
5. **Digital image correlation on natural skin texture** for strain/laxity — flagged in pass 1,
   never searched.
6. **Nailfold capillaroscopy with a phone macro lens** — a plausible high-value chronic-illness
   measurand, entirely unexplored.
7. **Consumer health question corpora** (HealthSearchQA, MedQuAD, symptom-checker query logs) as
   a *quantitative* prior over question frequency. This document establishes the *space*; it does
   not establish the *distribution*, and the MVP fraction would shift if, say, 40% of real demand
   turned out to be the hair-loss cluster (which is the least reachable and among the hardest).
8. **Paediatric-imaging law and CSAM-adjacent risk** for `K01–K04` and `T01`. Flagged at
   `safe=2`; no legal research done. Must be resolved before any capture path touches a minor.
