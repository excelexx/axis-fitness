# FREEDOM-TO-OPERATE SURVEY — PATENT LANDSCAPE MAP

**Dossier path:** `brownfield/patents/FREEDOM_TO_OPERATE_SURVEY.md`
**Date of research:** 2026-08-28. All URLs accessed 2026-08-28 unless stated.
**Supersedes nothing. Extends:** `brownfield/licenses/LICENSE_AND_PATENT_AUDIT.md §3B`, which
established the baseline map (Amazon, Bodygram, 3DLOOK, Styku, ZOZO, Canfield EP-side). This
dossier closes the gaps that §3B named as unread and adds seven technology areas §3B never touched.

---

## 0. THIS IS NOT AN FTO OPINION. READ THIS SECTION BEFORE ANY OTHER.

I will say this repeatedly and I mean it literally every time.

**What this document is:** a map. A reading list with claim-1 text attached, so that when you
retain patent counsel you hand them a starting position instead of a blank page, and so that
engineering can avoid the two or three design moves that are *obviously* expensive before anyone
writes the code.

**What this document is not, and cannot be:**

- It is **not a freedom-to-operate opinion**. An FTO opinion is a written legal work product from a
  qualified patent attorney, based on a professional search, covering claim construction, the
  doctrine of equivalents, file-history estoppel, and the validity of each blocking claim. Nothing
  below is any of those things.
- It **does not create an opinion-of-counsel defence** to willfulness. In fact the opposite risk
  applies: a document like this is *evidence that you knew about the patents*. In US practice,
  knowledge of a patent is an element of induced and willful infringement. **This file should be
  treated as privileged-track material and routed to counsel; do not circulate it to customers,
  investors, or a public repository, and do not paste its conclusions into a pitch deck.** Ask
  counsel whether they want it re-created under privilege before it goes any further.
- I read **claim 1 only**, in almost every case. Dependent claims can matter (they inform
  construction); other independent claims can be broader than claim 1; and in several patents below
  there are independent apparatus and CRM claims I never retrieved.
- I did **no** claim construction. I read claim language the way an engineer reads a spec. Courts do
  not do that. Terms like "skin feature", "modality", "controlled illumination" and "reference body
  frame" all mean whatever a *Markman* order says they mean, and my whole analysis of several
  patents turns on exactly such a term.
- I assessed **literal infringement only**. I am not competent to assess the **doctrine of
  equivalents**, which is the mechanism by which "we do the same thing a slightly different way"
  becomes infringement anyway. Several of my escape hatches below are precisely the kind of thing
  DoE exists to defeat.
- I did **no validity analysis**, no prior-art search, no invalidity contentions. A patent that
  reads on us but is invalid is a different problem (an expensive one) from a patent that does not
  read on us.
- I did **no** search of **pending applications** except incidentally. Continuations are the real
  danger with Amazon and Dental Monitoring, both of which file long chains, because a pending
  continuation can be drafted *at* a competitor's shipped product.
- **Term and expiry dates below are Google Patents' "anticipated expiration" field, not verified
  against USPTO Patent Center.** They do not reliably reflect patent term adjustment, terminal
  disclaimers, or unpaid maintenance fees. §7 contains a worked example where two patents in the
  same family show expiry dates four years apart and I cannot tell you which is right. **Never
  rely on an expiry date in this file to justify shipping something.**
- Jurisdiction: I looked at **US and EP** almost exclusively. **CN, JP, KR, IN and BR are
  unexamined here.** ZOZO, Samsung and Shiseido in particular will have home-jurisdiction families
  I have not seen.

**Confidence in this document overall: LOW-to-MEDIUM, and deliberately so.** Its value is that it
narrows where a professional should look, and it flags two design decisions that are cheap to make
now and expensive to unwind later (§6.1, §6.2).

---

## 1. METHOD, AND WHAT I ACTUALLY COVERED

**Method.** Keyword and assignee searches against Google Patents (including the public
`patents.google.com/xhr/query` endpoint), Google web search, the USPTO full-text image server, and
two vendor-published patent lists (ARANZ, DentalMonitoring). For every patent I considered
significant, I fetched the patent page and read **claim 1 verbatim**. Where the claim text came back
visibly truncated I say so inline. Abstracts were used only to triage; abstracts systematically
overstate scope and I did not rely on any.

**Technology areas swept this pass** (the brief's list, with honest coverage grades):

| Area | Coverage | Note |
|---|---|---|
| Wound measurement from images (ARANZ et al.) | **Good** | ARANZ full published list obtained; 5 claim-1s read |
| Lesion tracking / correspondence across visits | **Good** | The single most important finding is here (§3.1) |
| Longitudinal / re-photography capture guidance | **Medium** | Adobe + ARANZ claims read; area is larger than I sampled |
| Skin severity scoring from photographs | **Medium** | One highly relevant claim read; L'Oréal WO family only from secondary source |
| DIC for skin strain (the named US 10,555,697) | **Good** | Claim read; also corrects a misidentification (§4) |
| Reference-object scale recovery / calibration card | **Medium** | One expired claim read in full; family is wide and shallowly sampled |
| Body measurement from photographs | **Baseline only** | Already covered by `LICENSE_AND_PATENT_AUDIT §3B`; I added ZOZO (§3.7) |
| Hair density / hair loss from images | **Thin** | Triage only, no claim-1 reads. See §9 gaps |
| Foot scanning / shoe sizing from photographs | **Thin** | Triage only, no claim-1 reads. See §9 gaps |
| Face measurement / facial asymmetry | **Thin, and probably genuinely sparse** | See §8.3 |
| Acne lesion counting | **Thin** | L'Oréal WO2022/069754 known only via a trade-press summary — `UNVERIFIED` |

**Assignees checked at least once:** Amazon, ZOZO, Bodygram, 3DLOOK, Canfield Scientific, ARANZ
Healthcare, Dental Monitoring, Adobe, L'Oréal, Perfect Corp, Styku, Size Stream, MIT, Sandia, Ohio
State Innovation Foundation, Melanoscan.
**Assignees named in the brief that I did NOT reach:** Nike, Under Armour, Unspun, Volumental,
Neatsy, Aetrex, Shiseido, Samsung, Apple, Google, Philips, Johnson & Johnson. Treat every one of
those as `UNVERIFIED — NOT SEARCHED`. Apple and Google matter disproportionately because they are
platform owners; Philips and J&J matter because they file defensively and broadly in skin imaging.

---

## 2. HEADLINE FINDINGS

**F1 — The escape hatch the prior audit relied on does not exist in the United States.**
`LICENSE_AND_PATENT_AUDIT §3B` read Canfield **EP3286695B1** and found claim 1 limited to two images
that *"differ in imaging modality"*, concluding that two ordinary RGB phone photos fall outside. The
US family member — **US9996923B2** — has the same title, same priority date, same assignee, and a
claim 1 whose corresponding limitation reads *"wherein the first and second images differ in at
least one of a time, a device, a field of view, a scale, an illumination and a modality of
capture"*. **"A time" is in the list, and the list is disjunctive.** Two photos taken weeks apart
differ in time. The limitation is satisfied by the definition of longitudinal photography. **The US
claim is materially broader than the EP claim and the audit's escape hatch is EP-only.** This is the
single highest-value correction in this dossier and it inverts the risk ranking for the skin branch
of the product. Details and remaining (weaker) escapes in §3.1.

**F2 — Zero-egress is a patent-avoidance architecture, not only a privacy architecture.**
Three separate ARANZ claims (**US10013527B2**, **US11923073B2**) and much of the wound-imaging art
recite, as express claim limitations, *transmitting to a remote server computer*, *storing at a
non-volatile storage device remote from the capture device*, and *displaying on a web-based
interface*. A product that never transmits cannot literally infringe a claim that requires
transmission. Our hard no-egress guard therefore designs us out of an entire genus of claims at zero
marginal engineering cost. This is a real, defensible, second independent justification for the
architecture — and it should make us reluctant to ever add an optional cloud-sync feature, because
that single feature would move us *into* claims we are currently categorically outside. §3.3, §6.3.

**F3 — Our classical, un-fashionable pipeline is a moat against the CNN claims and simultaneously
an exposure to the classical-operator claims.** §3B established the first half (Amazon
US11861860B2 needs a CNN and a 3D model; we have neither). This pass establishes the second half:
**US11244456B2** (Ohio State) claims lesion counting over a time series where segmentation is
*specifically* colour-space normalisation to hue → morphological opening and closing → iterative
thresholding → composite by pixel-intensity averaging. That is a description of a perfectly ordinary
classical CV pipeline, and it is exactly the sort of thing our team would write. **"Classical
therefore safe" is false.** Modern deep-learning claims tend to be broad-but-abstract and
§101-vulnerable; classical claims tend to be narrow-but-concrete and §101-durable. We are exposed to
the second kind. §3.4, §6.4.

**F4 — A Federal Circuit decision seven weeks ago substantially devalues the deep-learning half of
this thicket, but it is nonprecedential and must not be over-read.** In *Dental Monitoring SAS v.
Align Technology*, No. 24-2270 (Fed. Cir. **July 7, 2026**, **NONPRECEDENTIAL**), the court affirmed
summary judgment that claims of US 11,049,248 and US 10,755,409 are patent-ineligible under §101.
The claims recited acquiring images of a dental arch and analysing them with a "deep learning
device". The court treated this as applying generic machine learning to a new data environment, and
held that training on a domain-specific corpus did not make the device non-generic. That reasoning,
if a future panel adopts it, reaches a very large fraction of the "photograph a body part → run a
trained network → output a score" patents held by Bodygram, Perfect Corp, L'Oréal and others.
**Caveats that matter:** nonprecedential opinions do not bind future panels; §101 is notoriously
unstable; this is a defence you raise *after* you have been sued, at very large cost; and it does
nothing against the classical-operator claims of F3 or the hardware claims of ARANZ. §5.

**F5 — The named-and-unread list contained a false positive, and the other named item is harmless.**
**US 12,014,484** is not a body-measurement or skin patent at all: it is *Thermographic Phosphor
Digital Image Correlation*, assigned to **Sandia** (National Technology and Engineering Solutions of
Sandia LLC), and claim 1 is a method of measuring the **temperature** of a specimen coated in
thermographic phosphor using a two-camera stereo rig and an intensity-ratio calibration curve. It
has nothing to do with us. **US 10,555,697** (MIT — Newman/Obropta, the BioSuit lineage) is real and
on-topic but narrow: claim 1 requires the surface to bear *"a unique surface pattern"* (an applied
speckle pattern), **three-dimensional** image correlation, stitching of multiple image sets, and
computation of **lines of non-extension**. We paint nothing on the user, use one camera, and compute
no LoNEs. §3.5.

**F6 — ZOZO's flagship EP grant is a wearable sensor patent, not an imaging patent.**
**EP3590373B1** ("Size measurement device and size measurement system", granted 2024-04-10) claims
an apparatus *worn on a body part* using extensible capacitive stretch sensors. The 106-hit ZOZO
family that alarmed §3B is, at least in significant part, hardware for the ZOZOSUIT, not computer
vision. This is a genuine de-escalation — though the family is large and I sampled one member. §3.7.

**F7 — There is free technology in here, and one item becomes free in about six weeks.**
The patent literature is a technology source as well as a risk. §7 lists what has already lapsed
(including a fully-worked homography-from-a-thick-reference-object method whose maintenance fees
went unpaid in 2017 — directly applicable to our in-frame reference approach) and what is imminently
expiring. **Caveat in the same breath:** expiry frees the *claims*, not the *copyright in the text*
and not any trade-secret know-how, and my expiry dates are unverified (§7.1).

---

## 3. RISK-RANKED TABLE

Risk is my engineering judgement of (breadth of claim 1) × (closeness to our likely architecture) ×
(assignee's demonstrated willingness to enforce). **It is not a legal risk rating.**

| # | Patent | Assignee | Priority | Grant | Anticipated expiry (UNVERIFIED) | Juris. | Claim 1 in plain language | Do we read on it? | Risk |
|---|---|---|---|---|---|---|---|---|---|
| 1 | **US9996923B2** | Canfield Scientific | 2015-04-24 | 2018-06-12 | 2036-08-03 | US | Take two skin photos differing in *time* (or device/FOV/scale/illumination/modality); find a skin feature in the first; **predict** where it is in the second; **search** there; establish the correspondence; **display** it | **Plausibly YES** for any mole/patch/lesion tracking feature that shows the user where the tracked thing is | **HIGH** |
| 2 | **EP3286695B1** | Canfield Scientific | 2015-04-24 | 2026-03-11 | ~2036 | EP (AT,BE,CH,DE,DK,ES,FI,FR,GB,GR,IE,IT,NL,NO,PL,PT,SE,TR+) | Same, but the two images **must differ in imaging modality** | **Probably NO** while we are single-modality RGB (per §3B) | **MEDIUM** (HIGH if we add a second modality) |
| 3 | **US11244456B2** | Ohio State Innovation Foundation | 2017-10-03 | 2022-02-08 | 2038-11-15 | US | Series of images over time → detect+segment lesions → classify → **global score from counts** → analyse scores over time → assessment; **segmentation specifically** = hue normalisation + morphological open/close + iterative threshold + averaged composite | **Only if we implement that operator chain.** The outer method is generic; the segmentation limitation is the whole ballgame | **MEDIUM-HIGH** (self-inflicted risk — easy to avoid, easy to blunder into) |
| 4 | **US11509819B2** | Adobe | 2021-01-19 | 2022-11-22 | 2041-01-19 | US | Build a body frame for the subject in the viewfinder; **retarget** a reference body frame from a **sample pose image**; overlay it anchored to the subject; iteratively check alignment; change its display appearance to show alignment; **auto-capture when aligned** | **Plausibly YES** if we build the obvious "ghost overlay of your last photo, snaps automatically when you match" flow | **MEDIUM-HIGH** |
| 5 | **US11861860B2** | Amazon | 2021-09-29 | 2024-01-02 | ~2041 | US | 2D image → silhouette → **CNN** → dimensions → **3D body model** → compare → refine silhouette → re-run CNN | **NO today** (no CNN, no 3D model, no refine loop). **YES on the obvious roadmap.** Established in §3B; repeated because it is the most consequential roadmap constraint | **MEDIUM now / HIGH if we adopt model-fitting** |
| 6 | **US8218862B2** | Canfield Scientific | 2008-02-01 | 2012-07-10 | 2031-05-13 | US | Auto-generate a skin ROI mask from an image **captured under controlled illumination**, via skin/non-skin segmentation → reference points → contour-guiding potential field → **active contour** optimisation | **Probably NO** — consumer phone photos are not "controlled illumination", and we would not use active contours. Becomes live if we ship a lighting accessory | **MEDIUM** |
| 7 | **US12004871B1 / US12141924B1** | Amazon | 2020/2022 | 2024 | ~2040+ | US | "Body change journey" from **multi-view, defined-pose** images, plus calorie/meal/exercise prescription and periodic check-ins | **NO** provided we stay monocular-ish and stay out of prescriptive coaching. Established in §3B | **MEDIUM (conditional)** |
| 8 | **US11923073B2** | ARANZ Healthcare | 2016-05-02 | 2024-03-05 | 2036-05-02 | US | Capture video of a surface feature → **transmit to a remote server** → show live on a **web-based interface** → measure → **store remotely** → display on the web interface | **NO — categorically.** Every server limitation fails against a zero-egress product | **LOW** |
| 9 | **US10013527B2** | ARANZ Healthcare | 2016-05-02 | 2018-07-03 | 2036-11-13 | US | Raw data from a **remote** capture device → area **and** volume → **store remotely** → display on a **web-based interface** | **NO — categorically** (same reason; also we compute no volume) | **LOW** |
| 10 | **US11850025B2** | ARANZ Healthcare | 2011-11-28 | 2023-12-26 | 2034-02-10 | US | Camera + **projection arrangement**; project visible light onto skin; form **one shape when out of range and a different shape when in range** so the user can position by the projected pattern; capture | **NO** — we have no light projector; our distance guidance is on-screen | **LOW** |
| 11 | **US11164670B2** | Canfield Scientific | 2015-03-18 | 2021-11-02 | 2038-02-12 | US | Compute an attribute per skin feature → **crop each into a tile image** → **arrange the tiles by that attribute** → display the arranged tiles | **NO** unless we build a sorted lesion-thumbnail gallery. Pure UI claim | **LOW (avoidable by UI choice)** |
| 12 | **US8755053B2** | ARANZ Healthcare | 2005-10-14 | 2014-06-17 | 2030-11-10 (**suspect — see §7.1**) | US | Project **crossing fan-beam structured light** stripes on skin → capture → 3D coordinates of stripes → **unwrap** to a planar form | **NO** — no structured light | **LOW** |
| 13 | **US9955910B2** | ARANZ Healthcare | 2005-10-14 | 2018-05-01 | **2026-10-13** | US | On a handheld (PDA/tablet/phone): show image → **user traces** the outline on a touchscreen → user manually adjusts it → compute area | **NO** (we do not use manual tracing) **and it expires in ~6 weeks anyway** | **NEGLIGIBLE → FREE** |
| 14 | **EP3590373B1** | ZOZO | 2017-02-28 | 2024-04-10 | 2037-12-13 | EP | A size-measurement **apparatus worn on the body** using extensible capacitive stretch sensors | **NO** — not an imaging claim | **NEGLIGIBLE** |
| 15 | **US10555697B2** | MIT | 2011-10-17 | 2020-02-11 | 2032-12-17 | US (+WO) | DIC on a surface bearing an **applied unique speckle pattern**, **3D** correlation, stitch multiple sets, compute **lines of non-extension**, visualise | **NO** — we apply no pattern, use one camera, compute no LoNEs | **NEGLIGIBLE** |
| 16 | **US8428392B1** | Individual inventor | 2010-09-08 | 2013-04-23 | 2031-06-14 | US | Homography from a reference object **whose thickness cannot be ignored**, via 4 point-pairs across two parallel surface planes | **N/A — EXPIRED**, fee-related lapse 2017-04-23. **Free technology** | **NONE — ASSET** |
| 17 | **US12014484B2** | Sandia | 2022-06-13 | 2024-06-18 | 2042-06-13 | US | Measure **temperature** of a phosphor-coated specimen from two-camera spectral intensity ratios | **NO — wrong field entirely.** Misidentified in the audit's follow-up list | **NONE** |

Baseline entries from `LICENSE_AND_PATENT_AUDIT §3B` not repeated here (Bodygram synthetic-data
cluster, 3DLOOK US10706262B2, Styku, Size Stream, Canfield skin-reflectance/pigmentation) remain
live and are **not** superseded by this document.

---

## 4. THE CLAIMS THAT MOST CONSTRAIN DESIGN

### 3.1 — US9996923B2 (Canfield) — the one that actually matters

Claim 1, verbatim, from `patents.google.com/patent/US9996923B2/en` (accessed 2026-08-28):

> "A method performed by a skin imaging apparatus comprising: receiving first and second images
> including an area of skin, wherein the first and second images differ in at least one of a time, a
> device, a field of view, a scale, an illumination and a modality of capture; determining a first
> appearance of a skin feature in the first image; searching for a second appearance of the same, or
> a related, skin feature in the second image; determining for the skin feature a correspondence
> relationship between the first and second images based on the first appearance and the search for
> the second appearance including predicting a location of the skin feature in the second image and
> using the predicted location to determine the correspondence relationship; and controlling a
> display device to display at least one of the first and second images so as to indicate the
> correspondence relationship."

Read the limitations as an engineer would:

1. **Two images of skin differing in at least one of {time, device, FOV, scale, illumination,
   modality}.** Longitudinal photography satisfies this by construction. The EP sibling's narrowing
   to modality alone is absent. **The audit's escape hatch is gone in the US.**
2. **Determine a first appearance of a skin feature in image 1.** Requires the notion of a discrete
   "skin feature". `UNVERIFIED` how broadly a court would construe "skin feature" — a mole clearly
   qualifies; a texture patch, a pore field, or an arbitrary tracked ROI is genuinely unclear.
3. **Search for the same or a *related* feature in image 2.** "or a related" is unusually broad
   drafting and defeats the obvious "but it's a different feature" argument.
4. **Determine a correspondence relationship, *including predicting a location and using the
   predicted location*.** This is the narrowest limitation in the claim, and therefore the most
   promising place to design around. It requires a **predict-then-search** structure.
5. **Control a display to indicate the correspondence relationship.** Requires *showing* the
   correspondence to the user.

**Where the remaining escapes are, ranked by how much I believe them:**

- **(strongest) Limitation 5 — do not display the correspondence.** If the product registers
  internally and surfaces only a *scalar and its trend* ("this patch is 8% darker than in March,
  ±3%"), never drawing a marker/overlay/side-by-side that indicates *which feature corresponds to
  which*, limitation 5 is arguably unmet. This is cheap now and expensive later, because
  "show me where you're looking" is the first thing users ask for. **Decide deliberately, not by
  default.**
- **(medium) Limitation 4 — do not predict-then-search per feature.** Our established corpus
  finding is to **measure the change directly** (M3C2 / optimal image subtraction / boundary-shift
  integral) and to **cancel the nuisance against an in-frame reference**, rather than to localise
  features independently in each frame and difference them. A dense, whole-field registration that
  never enumerates a discrete feature and never predicts an individual feature's location is a
  different computational structure from what claim 1 recites. **I like this argument on the
  merits and distrust it legally**: dense registration involves per-patch predicted positions and
  local search at the algorithmic level, and a court construing "predicting a location of the skin
  feature" functionally could sweep it in. This is *exactly* a doctrine-of-equivalents question and
  I am not competent to answer it.
- **(weakest) Limitation 2 — argue our target is not a "skin feature".** For the body-measurement
  branch (waist, limb girth) this is obviously right: a circumference is not a skin feature and this
  patent is irrelevant. For the skin branch it is wishful.

**Scope note that limits the damage:** this patent constrains the **skin/lesion/patch-tracking**
branch of the product only. The body-dimension branch is untouched by it.

`UNVERIFIED`: continuations of US9996923B2; whether maintenance fees are current; whether the other
independent claims (apparatus, CRM) are broader; and the actual claim construction of "skin feature".
A search of the Canfield US portfolio via the Google Patents query endpoint returned only four
members for this concept cluster (US9996923B2, US11164670B2, US8218862B2, US10130260B2), which is
**not** a substitute for a proper family/continuation check in Patent Center.

### 3.2 — US11509819B2 (Adobe) — the capture-guidance claim

Claim 1, verbatim (freepatentsonline mirror of US11509819, accessed 2026-08-28):

> "A computer-implemented method comprising: generating a subject body frame associated with a
> subject depicted in a camera viewfinder stream of a client computing device; retargeting, based on
> the subject body frame, a reference body frame extracted from a sample pose image; overlaying the
> retargeted reference body frame on the camera viewfinder stream by anchoring the retargeted
> reference body frame to the subject; iteratively determining an alignment between portions the
> retargeted reference body frame and portions of the subject depicted in the camera viewfinder
> stream; for each determined alignment, modifying a display characteristic of the retargeted
> reference body frame to indicate the alignment; and in response to determining that the portions
> of the retargeted reference body frame and portions of the subject are aligned, automatically
> capturing a digital image from the camera viewfinder stream."

This is a near-exact description of the re-photography guidance flow any competent team would build
for our product, which is why it matters despite Adobe being an unlikely plaintiff against a small
health app. Three separable limitations, and **two of them we should drop for independent
engineering reasons anyway**:

- **"retargeting … a reference body frame extracted from a sample pose image".** Retargeting adapts
  an exemplar pose to *this* subject's proportions. Our reference is **the user's own previous
  capture** — same person, same proportions — so retargeting is unnecessary work. **Overlay the
  prior session's contour un-retargeted.** Cheap, and arguably outside the limitation.
- **"automatically capturing … in response to determining that … aligned".** Drop auto-capture.
  **Burst-capture continuously and select the frame closest to the reference pose post hoc.** This
  is not merely a workaround: it is *better* under PRINCIPLE 1 (you get the best-aligned frame that
  actually occurred, rather than the first frame that crossed a threshold) and *better* under
  PRINCIPLE 2 (the user never has to hold a pose waiting for a beep). **When the legal move and the
  engineering move agree this strongly, take it.**
- **"modifying a display characteristic … to indicate the alignment".** Harder to avoid without
  hurting the user; a static overlay with a separate numeric alignment readout is a partial
  distinction and a weak one.

`UNVERIFIED`: Adobe's other independent claims; whether "sample pose image" is construed to include
the user's own earlier photo (I would expect yes).

### 3.3 — The ARANZ server limitations — a genus we are outside by construction

US11923073B2 claim 1 requires *"transmitting the captured video data from the capture device to a
remote server computer"*, *"displaying on a web-based interface"*, and *"storing, at a non-volatile
storage device remote from the capture device"*. US10013527B2 claim 1 requires *"raw data … received
from a remote image capture device"*, *"a processor of a remote server computer"*, *"storing, at the
non-volatile storage device remote from the image capture device"* and *"displaying … on a web-based
interface"*.

These are structural limitations about *where the computation and storage physically are*. A product
that performs all computation on-device and stores encrypted data locally, with a hard egress guard,
does not perform these steps at all. This is the cleanest non-infringement position in the entire
dossier — it does not depend on claim construction of a fuzzy term, it depends on a fact about our
network behaviour that we already enforce in code and already test in CI.

**Corollary, and it is a product-strategy point, not a legal one: an optional cloud backup or
"share with your doctor" feature would move us from categorically-outside to arguably-inside on
this whole genus of wound- and skin-imaging patents.** That cost should be on the table whenever
someone proposes sync. It is separate from, and additive to, the privacy cost.

### 3.4 — US11244456B2 (Ohio State) — the classical-operator trap

The outer method (images over time → segment lesions → classify → count-based global score → analyse
scores over time → assessment) is close to a generic description of longitudinal severity scoring and
would likely be §101-vulnerable on its own. What saves it — and what endangers us — is the closing
`wherein` clause, which pins segmentation to a specific operator chain: **colour-space normalisation
to obtain hue components → morphological opening *and* closing on the hue components → iterative
thresholding on each of the opened and closed images → composite image by averaging corresponding
pixel intensities of the opened and closed images.**

Every one of those is a stock OpenCV call and a plausible thing for our team to write on a Tuesday.
**Action: this exact chain goes on an engineering do-not-implement list, with a comment pointing at
this dossier.** Any of several substitutions (work in CIELAB L*/b* rather than hue; use a
scale-space or ridge/blob detector rather than morphological open/close; use a single adaptive or
Otsu threshold rather than iterative thresholding on two images; combine by max/min or by a learned
weighting rather than by averaging) breaks the chain. Note also that the claim requires a **global
score based on a count** — a continuous area/darkness measure rather than a lesion count is a
further distinction, and is independently more sensitive longitudinally.

### 3.5 — The named-and-unread DIC patents

**US10555697B2** (MIT; Obropta & Newman; priority 2011-10-17; granted 2020-02-11; anticipated expiry
2032-12-17; active; 3 independent claims). Claim 1 requires *"the surface having a unique surface
pattern to facilitate image acquisition"*, grouping images into sets, **three dimensional** image
correlation, **stitching** the strain data from multiple sets, and determining principal strains and
**lines of non-extension (LoNEs)** with streamline visualisation. The applied-speckle-pattern
limitation alone puts us outside — we do not mark the user — and the LoNEs limitation is specific to
the BioSuit spacesuit-design lineage this patent comes from. `brownfield/expansion/MATHEMATICAL_FORMULATIONS.md`
flagged this patent as requiring an FTO read before shipping DIC-on-skin; on my reading of claim 1
alone, **ordinary 2D DIC on unmarked skin using natural texture as the speckle field is not covered
by claim 1**. That is a claim-1-only reading, the other two independent claims are unread, and it is
not an opinion.

**US12014484B2** is Sandia's *Thermographic Phosphor Digital Image Correlation* — temperature
measurement of a phosphor-coated specimen from spectral intensity ratios across a stereo pair. It is
in the DIC classification neighbourhood and nothing more. **Remove it from the risk list.** I record
this because the useful lesson is general: items enter a follow-up list by number, and numbers get
transcribed wrong or matched on a classification rather than a subject. **Every number on a
watch-list should be confirmed by reading its title and claim 1 at least once**, which is now done
for both of the ones this corpus was carrying.

### 3.6 — Dental Monitoring: a large portfolio, an adjacent target, and a cautionary tale

DentalMonitoring states on its own patents page that it has *"filed over 470+ patents"*
(dentalmonitoring.com/patents, accessed 2026-08-28); the page links a PDF list I did not retrieve, so
the portfolio itself is `UNVERIFIED` at claim level. Their claims are directed to **dental arches**,
a different anatomical target from ours, so direct read-on is unlikely. Two things make them worth
tracking anyway: (a) they sued Align in November 2022 and litigated to the Federal Circuit, so they
are demonstrably willing to enforce; and (b) their published work on **guided consumer re-photography
of a small anatomical target with a phone** is the closest prior work to our capture problem in any
industry, and their patents are therefore worth reading as *technique disclosure* (§7.2). Their
outcome — §101 invalidation, §5 — is also the single best available evidence on what happens to a
"phone photo + neural network + clinical score" claim when it meets a court.

### 3.7 — ZOZO: partial de-escalation

**EP3590373B1** (granted 2024-04-10, priority 2017-02-28, anticipated expiry 2037-12-13) claims *"a
size measurement apparatus that a user wears on a body part"* operating via extensible capacitive
stretch sensors. Google Patents did not surface the full verbatim claim text for this EP-B1 document
in the fetch, so treat the wording as **paraphrase, `UNVERIFIED` verbatim** — but the subject matter
(worn sensor hardware) is unambiguous. The 106-hit ZOZO family flagged in §3B evidently contains
substantial hardware content that cannot read on a camera-only product. **This does not clear ZOZO.**
They also have marker-suit and image-based filings, one member is not a family, and I did not touch
their JP-national family, which is where a Japanese company's real coverage lives.

---

## 5. §101 AS A DEFENSIVE ASSET — AND ITS LIMITS

*Dental Monitoring SAS v. Align Technology, Inc.*, No. 24-2270 (Fed. Cir. July 7, 2026),
**NONPRECEDENTIAL**. Confirmed as nonprecedential by two independent secondary sources (Morgan Lewis
and PatentNext, both accessed 2026-08-28); I attempted to read the slip opinion directly from
cafc.uscourts.gov but the PDF would not render in this environment, so **the holding details below
are from secondary sources and are `UNVERIFIED` against the opinion text.**

Posture: the district court granted summary judgment of ineligibility under 35 U.S.C. §101 on claims
of **US 11,049,248** and **US 10,755,409**; the Federal Circuit **affirmed**.

- *Alice* step one: the claims were characterised as directed to collecting and analysing image
  information using a "deep learning device" — generic machine learning applied to a new data
  environment (dental-arch images).
- *Alice* step two: no inventive concept, because the specification described the network as
  selectable from known, commercially available neural networks. Per Morgan Lewis's summary, *"the
  device's use of specific training images did not make the 'deep learning device' itself
  non-generic."* Training on a domain-specific corpus was treated as inherent to machine learning.

**Why this is an asset.** A large share of the patents that would otherwise worry us — the Bodygram
weight-and-composition-from-photos cluster, Perfect Corp and L'Oréal skin-scoring claims, the broad
Amazon body-composition claims — are drafted in exactly the invalidated shape. If we are ever
asserted against on such a claim, §101 is a real defence, and it is one that can be raised early
(on the pleadings or at summary judgment) rather than after full discovery.

**Why you must not lean on it.**

1. **Nonprecedential.** It does not bind a future panel. It is persuasive, no more.
2. **§101 doctrine is unstable**, and there is standing legislative pressure to narrow it. A defence
   that depends on the current state of *Alice* is a depreciating asset.
3. **It is a litigation defence, not freedom to operate.** Winning on §101 still costs six or seven
   figures and years. "Their patent is probably invalid" is not a shipping decision.
4. **It does nothing** against the claims that most constrain us. Canfield US9996923B2 recites a
   concrete predict-then-search registration mechanism, not a generic network. Ohio State
   US11244456B2 recites a specific operator chain. ARANZ recites hardware and system architecture.
   **The patents this decision devalues are not the patents on our critical path** — which is a
   slightly uncomfortable observation, because it means the §101 wind is at our back precisely where
   we needed it least.

---

## 6. DESIGN CHOICES THAT ENGINEER AROUND, CHEAPEST FIRST

Ordered by (risk removed) ÷ (engineering cost). All of these are *engineering* recommendations
grounded in claim text; none is legal advice, and none removes the need for §9.

**6.1 — Hold the line on single-modality RGB capture. [cost: zero; buys: EP3286695B1, US8218862B2]**
Two limitations in the Canfield portfolio turn on capture conditions: EP3286695B1 needs images
*differing in imaging modality*, and US8218862B2 needs *controlled illumination*. Both fail against
"ordinary phone photo, ambient light, same modality every time". **The moment someone proposes
flash/no-flash pairs, a cross-polarising filter clip, an IR or UV channel, TrueDepth alongside RGB,
or a lighting accessory — for any reason, including good ones like specular suppression or scale —
that proposal must be routed to counsel before it is built.** It is not that these are bad ideas;
it is that they are the two specific ideas that turn dormant claims live. Note the tension with
`brownfield/expansion/SENSOR_SPACE_AND_NON_VISION.md`, which correctly identifies cross-polarised
imaging as the standard clinical technique for revealing subsurface structure. **That is a real
trade-off between measurement quality and patent exposure and it should be made explicitly, not
discovered.**

**6.2 — Burst-capture and retrospective frame selection, instead of auto-capture-on-alignment.
[cost: low; buys: US11509819B2 limitation 6; improves the product]**
See §3.2. The legally safer design is also the lower-friction and higher-quality design. Pair it
with an **un-retargeted overlay of the user's own previous contour** (§3.2, limitation 2), which is
both simpler code and a second point of distinction.

**6.3 — Never ship cloud sync. [cost: zero today; buys: the entire ARANZ server-limitation genus]**
See §3.3. Already our position for privacy reasons; this dossier supplies a second, independent
reason. Write it into the architecture decision record so that the next person to propose sync sees
both costs at once.

**6.4 — Maintain a do-not-implement list of patented classical operator chains.
[cost: low; buys: US11244456B2 and its unfound siblings]**
Seed it with the Ohio State chain from §3.4. This is the countermeasure to F3: our classical
approach protects us from the CNN claims but exposes us to concrete-algorithm claims, and concrete
claims are the ones that survive §101. The list belongs next to the code, not in a legal folder.

**6.5 — Report scalars and trends; be deliberate before displaying correspondence.
[cost: medium — it is a real UX concession; buys: the strongest escape from US9996923B2]**
See §3.1. The claim requires *displaying* an indication of the feature correspondence. A product
whose output is "waist −18 mm since March, ±6 mm" or "this patch's pigmentation index is down 8%,
±3%" does not obviously perform that step. A product that draws the tracked mole with a circle and
an arrow to its previous position does. **This is the one place where the patent landscape argues
for a genuinely worse user experience, so it deserves a real decision rather than a quiet default.**
Get counsel's read before building lesion-overlay UI.

**6.6 — Stay a measurement instrument; no prescriptive coaching.
[cost: zero; buys: Amazon US12004871B1/US12141924B1 *and* FDA general-wellness status]**
Restated from §3B because it survives this pass unchanged and because two independent regimes
pointing at the same product boundary is strong evidence the boundary is right.

**6.7 — Prefer continuous measures over counts where the science allows.
[cost: low; buys: partial distance from count-based scoring claims; improves sensitivity]**
US11244456B2's global score is *"based on a count"*. Count-based scoring is also, independently,
less longitudinally sensitive than a continuous area or intensity integral — a lesion that shrinks
30% does not change the count at all. PRINCIPLE 1 and the claim language point the same way.

**6.8 — Keep the classical pipeline; do not adopt parametric-model fitting without a written
opinion. [cost: high if the roadmap wants it; buys: Amazon US11861860B2 and a Max Planck licence]**
Restated from §3B. The corpus's own finding that direct silhouette regression beats mesh-then-measure
(31.9 mm vs 53–108 mm waist MAE on BodyM) means the technically-superior choice is also the
patent-safer choice and the licence-safer choice. Three independent reasons for one decision.

---

## 7. EXPIRED AND EXPIRING PATENTS AS FREE TECHNOLOGY

An expired patent is a fully-enabling technical disclosure that anyone may practise. Treating the
patent literature only as risk wastes the half of it that is an asset.

| Patent | Status | What it teaches, and why we care |
|---|---|---|
| **US8428392B1** — *Systems and methods for measuring geometry parameters with a reference object whose thickness cannot be ignored in images* | **EXPIRED** — fee-related lapse recorded 2013-04-23 grant / lapse **2017-04-23** | A worked method for recovering a homography from a reference object with **non-negligible thickness**, using four point-pairs across two parallel surface planes, when only six of the eight points are machine-visible. **Directly applicable**: a credit card, a coin, or a printed target is not a plane — it has thickness, and the thickness introduces a systematic, *pose-dependent* scale error. Under PRINCIPLE 1 a pose-dependent error term is exactly the fatal kind. This is free, detailed, on-point prior art for our in-frame reference approach. |
| **US9955910B2** (ARANZ) | Active, **anticipated expiry 2026-10-13 — about six weeks from today** | Handheld touchscreen trace-and-adjust area measurement. We do not want the manual-tracing interaction, but the surrounding disclosure on handheld area measurement becomes free imminently. More importantly it means the **2005-priority ARANZ family is at or past term**, so the oldest and most foundational ARANZ wound-measurement disclosures are becoming public domain now. |
| **US5331472A** — *Method and apparatus for measuring hair density* (1994) | **Long expired** | Skin preparation and defined-area hair counting methodology. Free. Relevant given the corpus finding that registered hair-to-hair counting achieves 0.4% error vs 9% naive re-photography — the registration is ours to build, but the counting-area protocol is free to copy. |
| **SIFT** (already established in `PACKAGE_ECOSYSTEM_SWEEP.md`) | Expired March 2020 | Recorded here only so the "expired patents are assets" list is complete in one place. |

### 7.1 — A worked warning about expiry dates

`US8755053B2` and `US9955910B2` are both ARANZ, both claim priority to **2005-10-14**, and Google
Patents gives their anticipated expiry as **2030-11-10** and **2026-10-13** respectively — **more
than four years apart within one family.** The likeliest explanation is a large patent term
adjustment on the earlier-filed, slower-granting member, but it could equally be a data error, and
terminal disclaimers can cut the other way. **I cannot resolve this from public search UI, and
neither should you.** Every expiry date in this dossier is `UNVERIFIED` and must be confirmed
against USPTO Patent Center (term, PTA/PTE, terminal disclaimers, maintenance-fee status) before
anyone relies on it. **Do not ship a feature on the strength of an expiry date in this file.**

### 7.2 — Patents worth reading as technique, regardless of infringement risk

- **Dental Monitoring's portfolio** — consumer-grade guided re-photography of a small anatomical
  target with a phone, at scale, with real compliance data behind it. Closest existing solution to
  our capture-friction problem in any industry.
- **ARANZ US11850025B2** — projected-light range-finding where the *shape* of the projected pattern
  changes at the correct working distance. We will not project light, but the underlying idea (make
  the correct capture distance perceptually *categorical* rather than a continuous readout the user
  has to interpret) transfers directly to an on-screen indicator, and is a better interaction design
  than a distance number.
- **Canfield US8218862B2** — the masking-guidelines and reference-point logic for delineating a
  consistent skin ROI. The *method* is claimed under controlled illumination; the *thinking* about
  ROI reproducibility across sessions is free to learn from and is central to our registration
  problem.
- **US10555697B2 (MIT)** — the LoNEs formulation. Not something we will claim, but the treatment of
  skin as a strain field with directions of non-extension is the right mental model for why
  skin-surface landmarks move non-rigidly between sessions.

---

## 8. AREAS WHERE I FOUND LITTLE — AND WHY THAT IS NOT REASSURANCE

### 8.1 Hair density from images
Triage only; **no claim-1 reads**. Surfaced: US5331472A (expired), US8115807B2 (*Apparatus and
method for mapping hair metric*, status unchecked), US20200383631A1 (application, hair analysis
with follicle detection and density measurement), RE41046 (hair cross-sectional area). **Coverage:
thin. `UNVERIFIED`.** The reissue patent (RE41046) is a signal that someone thought this area worth
the expense of reissue.

### 8.2 Foot scanning and shoe sizing
Triage only; **no claim-1 reads**. Neatsy is reported in trade press to hold a US patent on
smartphone 3D foot scanning `[vendor/press, TechCrunch and startupsavant, accessed 2026-08-28 —
number not identified]`. US10492712 (*System and method for identifying physical properties of
feet*) surfaced but was not read. Volumental, Aetrex and Under Armour were not searched at all.
**Coverage: thin. `UNVERIFIED`.**

### 8.3 Face measurement and facial asymmetry
Searched; the returns were dominated by **orthognathic surgical planning** from CT/3D scans
(US7936911, EP1952783B1) and by aesthetic-grading proposals, not by phone-photo longitudinal facial
measurement. My tentative read is that **this area is genuinely sparser than the skin and body
areas**, plausibly because facial-measurement-from-photos overlaps heavily with face recognition,
where the patent activity is enormous but aimed at identity rather than metrology. **I am not
confident in that read and it rests on one search.** `UNVERIFIED`.

### 8.4 Acne lesion counting
L'Oréal is reported to hold **WO2022/069754** covering a CNN that locates and classifies acne
instances by type (retentional / inflammatory / pigmentary) and produces an overall score for
product recommendation, filed 2021-10-01, published 2022-04-07 `[press, cosmeticsdesign-europe.com,
accessed 2026-08-28 — I did not read the claims, and I did not establish whether any national-phase
member has granted]`. **`UNVERIFIED`.** Note it is drafted in exactly the shape §5 devalues.

**The general point:** in patent searching, absence of evidence is weak evidence of absence.
Classification-code searching (which I did not do — CPC A61B 5/107, A61B 5/441, G06T 7/0012, G16H
30/40 and A45D 44/005 are the obvious starting classes) routinely surfaces patents that no keyword
search finds, because patent attorneys are paid to avoid the words engineers would use.

---

## 9. WHAT A REAL FTO OPINION MUST COVER

Hand this list to counsel with the dossier. It is written as a scope of work.

**Must-do, blocking a funding round, an acquisition diligence, or any public accuracy claim:**

1. **The Canfield US9996923B2 family, in full.** Claim construction of *"skin feature"*,
   *"predicting a location"*, and *"indicate the correspondence relationship"*; all independent
   claims (method, apparatus, CRM), not just claim 1; the complete continuation chain and any
   pending applications; prosecution history for estoppel; maintenance-fee status; and an explicit
   read on whether dense field-based registration that never enumerates a discrete feature avoids
   the predict-then-search limitation **literally and under the doctrine of equivalents**. *This is
   the top of the list and it is not close.*
2. **The same for EP3286695B1** in each EP state where we would actually sell, plus whether the
   EP/US claim-scope divergence identified in F1 gives us a genuinely different risk posture per
   market.
3. **Amazon's full body-measurement continuation chain**, including unpublished/pending
   applications, with a specific question: what would a continuation drafted today, at a competitor
   shipping monocular silhouette measurement, be able to claim?
4. **Classification-code searching** (not keyword) across at minimum CPC A61B 5/107, A61B 5/441,
   A61B 5/0059, G06T 7/0012, G06T 7/33 (registration), G16H 30/40, and A45D 44/005 — the registration
   class G06T 7/33 especially, because that is where our core technique sits and where I did no
   searching at all.
5. **Validity screen on the two or three claims that survive step 1** — because "we don't infringe"
   and "the claim is invalid" are two independent defences and you want to know if you have both.
6. **Adobe US11509819B2** and the wider capture-guidance art, with a specific read on whether the
   user's own prior photo is a *"sample pose image"* and whether burst-plus-retrospective-selection
   avoids *"automatically capturing … in response to determining … aligned"*.

**Should-do before shipping the relevant feature:**

7. **Hair, feet, and face** — the three areas graded thin in §8. Do not ship those measurement
   targets on the strength of this document.
8. **Non-US/EP jurisdictions**: JP (ZOZO, Shiseido), KR (Samsung, hair/scalp), CN (huge and
   unexamined here), and any market in the go-to-market plan.
9. **Assignees never searched**: Apple, Google, Samsung, Philips, Johnson & Johnson, Nike, Under
   Armour, Volumental, Neatsy, Aetrex, Unspun, Shiseido. **Apple and Google first** — they are
   platform owners whose patents could touch the capture layer itself.
10. **Design patents and trade dress.** ARANZ holds at least two US design patents (D662,122 and
    D740,945). I did no design-patent analysis anywhere in this dossier and design patents are
    cheap to infringe accidentally through UI.
11. **The L'Oréal WO2022/069754 national-phase status**, if we ever score acne severity.
12. **A written view on the value of the *Dental Monitoring v. Align* §101 reasoning** as a defence
    to the specific claims that concern us — including whether relying on it is prudent given it is
    nonprecedential.

**Process, not search:**

13. **Confirm every expiry date** in §3 and §7 against USPTO Patent Center (term, PTA/PTE, terminal
    disclaimers, maintenance fees). §7.1 documents a four-year discrepancy inside one family that I
    could not resolve.
14. **Advise on the willfulness exposure created by this document** and whether it should be
    re-created under privilege. See §0.
15. **Establish a watch**: continuation monitoring on Canfield and Amazon, and a re-run of the
    landscape before any funding event.

---

## 10. SOURCES

All accessed **2026-08-28**.

**Patent documents (claim 1 read directly unless noted):**
- https://patents.google.com/patent/US9996923B2/en — Canfield, dermatological feature tracking (US sibling of EP3286695B1)
- https://patents.google.com/patent/US11164670B2/en — Canfield, identifying skin features of interest
- https://patents.google.com/patent/US8218862B2/en — Canfield, mask design and registration *(claim text flagged as possibly truncated by the retrieval tool — re-read before relying on it)*
- https://patents.google.com/patent/US11244456B2/en — Ohio State Innovation Foundation, clinical trial scoring in skin disease
- https://patents.google.com/patent/US11509819B2/en and https://www.freepatentsonline.com/11509819.html — Adobe, contextual AR photo pose guidance (claim 1 from the FPO mirror; Google Patents fetch did not include claims)
- https://patents.google.com/patent/US9955910B2/en — ARANZ, monitoring a surface feature
- https://patents.google.com/patent/US10013527B2/en — ARANZ, automatically assessing an anatomical surface feature
- https://patents.google.com/patent/US11923073B2/en — ARANZ, same family, 2024 grant
- https://patents.google.com/patent/US11850025B2/en — ARANZ, handheld skin measuring device
- https://patents.google.com/patent/US8755053B2/en — ARANZ, structured-light unwrapping
- https://patents.google.com/patent/US10555697B2/en — MIT, DIC for skin strain
- https://patents.google.com/patent/US12014484B2/en — Sandia, thermographic phosphor DIC
- https://patents.google.com/patent/US8428392B1/en — expired reference-object homography
- https://patents.google.com/patent/EP3590373B1/en — ZOZO, size measurement device *(claim 1 verbatim not retrieved — subject matter only)*
- Google Patents query endpoint, Canfield skin-feature-correspondence cluster: `patents.google.com/xhr/query`

**Vendor patent lists:**
- https://www.aranzmedical.com/patents/ — 16 US patents + 2 design patents + CN ZL200680037626, numbers only, no titles
- https://dentalmonitoring.com/patents/ — claims "470+ patents filed"; linked PDF list not retrieved

**Litigation and legal commentary:**
- https://www.cafc.uscourts.gov/opinions-orders/24-2270.OPINION.7-7-2026_2719362.pdf — slip opinion; **PDF would not render in this environment, holding taken from secondary sources**
- https://www.morganlewis.com/pubs/2026/07/all-bark-no-bite-federal-circuit-rejects-dental-related-machine-learning-claims-as-too-generic
- https://www.patentnext.com/2026/08/federal-circuit-finds-ai-based-dental-monitoring-patent-claims-abstract-under-section-101/
- https://law.justia.com/cases/federal/appellate-courts/cafc/19-1927/19-1927-2021-02-18.html — *Canfield Scientific v. Melanoscan* (Fed. Cir. 2021), noted only as evidence Canfield litigates in this space

**Secondary / press (explicitly not primary, flagged `[press]` in text):**
- https://www.cosmeticsdesign-europe.com/Article/2022/04/12/l-oreal-patent-on-acne-facial-imaging-technology-for-product-recommendations/
- https://techcrunch.com/2020/11/20/neatsy-wants-to-reduce-sneaker-returns-with-3d-foot-scans/

---

## 11. REPEATABILITY

**REPEATABILITY: not applicable — this dossier contains no measurement claims.** No accuracy figure
in this document is mine; the two quoted (31.9 mm vs 53–108 mm waist MAE on BodyM; 0.4% vs 9%
trichoscopy counting error) are `[paper]`-tagged findings carried over from the existing corpus and
are cited here only to show that a patent-driven design choice coincides with an
already-established technical one.

**And once more, because it is the only thing in this file that could hurt you if forgotten: this
is a map, not a freedom-to-operate opinion. It has no legal weight, it was produced by reading
claim 1 of 17 patents on a single day, and it must not be used to justify shipping anything.**
