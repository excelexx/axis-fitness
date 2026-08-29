# Adjacent Industry Technology Mine — Research Axis: INDUSTRY

Accessed: 2026-08-28. Search tooling: web search (exhausted mid-session, ~24 queries
run) + direct WebFetch on primary sources. Where a claim could not be re-verified
live this session it is marked `UNVERIFIED (training-knowledge)` in addition to
its evidence tag — treat those as leads to re-check, not settled facts.

Scope: this file covers non-clinical industries that have already solved pieces
of "measure a human body repeatably over time, cheaply, without a lab," under a
different name. It does NOT re-litigate the core CV/ML capability taxonomy
(body mesh fitting, skin analysis models, segmentation networks, the goal
compiler) — that is the parallel wave's job. Where an industry's tech is a
direct rebrand of something that wave will already find (e.g. SMPL body
models), I note the connection but do not re-review it here.

---

## 1. APPAREL: sizing engines, virtual try-on, MTM digitization

### 1.1 Size-recommendation engines — the field's dirty secret

**Finding, and it's a CONTRADICTION worth stating up front:** the two largest
commercial "body sizing" engines in apparel, **True Fit** and **Fit Analytics**
(acquired by Snap in 2021), are **not primarily computer-vision companies**.
Fit Analytics/Snap serves "18,000+ brands" and "1 billion recommendations
annually" [vendor-adjacent, via cbinsights/comparison pages, 2026-08-28,
UNVERIFIED primary], built mostly on **cross-brand fit/size mapping from
purchase, return, and self-reported-measurement data**, not on imaging.
True Fit claims "30% reduction in size-related returns, 15-20% conversion lift"
[vendor, cbinsights aggregation, 2026-08-28]. Neither company's public
materials foreground a body-scanning pipeline as the primary data source.

**Implication for us:** the industry most associated in the public mind with
"AI body measurement" actually made most of its money on a *non-visual*
data-fusion problem (garment-to-garment fit transfer, return-loop learning).
That is a genuinely different problem from ours (single-body longitudinal
imaging) and should not be over-weighted as a comparable. It is, however, a
strong argument for a **compositional** approach: pair sparse visual capture
with self-report + fit-outcome feedback loops rather than trying to solve
everything from pixels.

**Bold Metrics**, by contrast, is CV/imaging-native: "digital twin technology,"
predicts "50+ individual body measurements from minimal inputs" via an API
returning size recommendation + confidence score + fit notes [vendor,
boldmetrics.com/resources, fetched 2026-08-28]. No accuracy percentage or
validation methodology is published on the public resources page (checked
directly — the page is outcome-marketing only: "Canada Goose +16% conversion").
**REPEATABILITY: no published data found.** License/API terms are not public;
would require direct vendor engagement to see accuracy protocol.

**3DLOOK / Mobile Tailor** is the most transparent of the bunch. Vendor claims
"~96-97% accuracy vs. manual measurement" and "95%+ repeatability," "3.5%
average weight-prediction error" [vendor, 3dlook.ai, 2026-08-28]. Crucially,
there IS an independent academic comparison: a peer-reviewed study of
**3D Look vs. MeThreeSixty** mobile body-scanning apps used the **ISO 20685
validity algorithm** and checked results against **ANSUR (US Army
Anthropometric Survey) allowable-error bounds**, finding shoulder width, bust,
and waist circumference differences within ANSUR tolerance [paper,
ResearchGate DOI via search, 2026-08-28]. This is a rare case in the whole
apparel-sizing space of a vendor claim being checked against an independent,
named error budget rather than against the vendor's own back-test — **this
ANSUR-allowable-error framework is directly reusable as an acceptance
threshold for our own single-photo measurement modules**, and ISO 20685's
"validity algorithm" is a ready-made protocol for validating any new
single/sparse-view measurement pipeline against a scanned ground truth.

### 1.2 Standards worth pulling the full text of

- **ISO 8559** (parts 1/2): body measurement *procedures* for apparel — where
  exactly to put the tape, in what order, for which garment-relevant landmark.
  This is effectively a lightweight, apparel-flavored cousin of ISAK (below)
  and is a good source of landmark-definition language for any goal that maps
  to a garment measurement ("track my waist," "is my rib cage flaring").
- **ISO 20685-1:2018**: "3-D scanning methodologies for internationally
  compatible anthropometric databases — Evaluation protocol for body
  dimensions extracted from 3-D body scans." Specifies **accuracy requirements
  for 1D scan-derived dimensions** and a validity/repeatability evaluation
  protocol independent of any specific scanner [ISO standard page summary via
  GlobalSpec/BSI mirrors, 2026-08-28 — full text is paywalled, ISO.org access
  itself returned 403 to automated fetch]. This is the standard the 3DLOOK/
  MeThreeSixty comparison paper actually used — i.e., it is already a going
  concern as an independent CV-app validation protocol, not just a paper
  standard.
- **ASTM D8007**: apparel-industry standard terminology/practice for body
  measurement for sizing systems — could not fetch full scope text (ASTM.org
  blocked automated fetch, 403). Flagging existence only; **UNVERIFIED scope**,
  worth a manual pull.
- **CAESAR** (Civilian American and European Surface Anthropometry Resource):
  ~4,000-subject 3D whole-body scan survey (US/Netherlands/Italy), the
  granddaddy anthropometric database, administered/licensed via SAE
  International [multiple secondary sources, 2026-08-28]. Sibling national
  surveys exist and are separately licensed: SizeUK, SizeUSA, SizeGermany,
  SizeKorea, SizeChina (Hong Kong PolyU, head/face only), SizeIndia, SizeBR,
  etc. **License trap to flag explicitly**: CAESAR-derived data underlies
  parametric body-shape models used across the whole field (this is where the
  cross-wave overlap with SMPL/SMPL-X lives) — commercial use of anything
  trained on CAESAR-derived shapes may inherit CAESAR's own commercial
  licensing terms, which are not free. This is a second, upstream instance of
  the "permissive code, restricted underlying data/weights" trap the brief
  warns about for SMPL, one layer further back in the supply chain than most
  audits look.

### 1.3 Virtual try-on (VTO) supply chain

VTO's own literature describes the pipeline as: 3D body/garment reconstruction
(point cloud / voxel / mesh / RGB-D capture) → digital human avatar
(increasingly via **implicit-function human reconstruction, NeRF, or 3D
Gaussian Splatting** rather than classical mesh fitting) → garment draping →
render [paper survey, Springer MTAP review, 2026-08-28]. Named commercial
capture hardware in this chain: **Size Stream** (multi-camera booth scanner).
**Sustainability/economics framing** that funded all of it: vendor/industry
claims of 65% sample reduction, 20-40% return reduction from VTO adoption
[vendor-adjacent aggregation, 2026-08-28, UNVERIFIED independent]. The
"$45B/year, 52% of apparel returns caused by sizing" statistic recurs across
nearly every industry source as an unattributed aggregate — treat as
[inference/widely-repeated-but-unsourced], not fact.

**Transfer to us:** the shift from explicit mesh-fitting to **Gaussian
Splatting / NeRF-based implicit human reconstruction** in the 2024-2026 VTO
literature is a genuinely new technical direction relative to a
classical-CV-first prototype — worth flagging to the geometry/body-mesh
research thread even though it's outside this axis's primary job, because VTO
is where that technique is being battle-tested against real consumer photos
(uncontrolled lighting/pose) at commercial scale, which is closer to our
capture conditions than most academic 3D human benchmarks.

### 1.4 Bespoke/MTM tailoring apps (direct competitors we should watch, not build)

Multiple direct competitors already do "photo → body measurements → garment":
**3DLOOK Mobile Tailor** ("60 seconds, 85+ measurements" [vendor]), **Sizer**
(Aristocracy London), **Mirrorsize** ("patented AI," no independent validation
found), **Tailor Body Measurements by DM** (40+ measurements, single photo).
None of these publish test-retest/TEM numbers publicly — **REPEATABILITY: no
published data found** for any of them except the 3DLOOK/MeThreeSixty academic
comparison above. This category is high commercial density but low
methodological transparency — good competitive-landscape material, weak
technical-transfer material beyond the ISO 20685 validation methodology
already extracted.

### 1.5 Grading/pattern CAD (mature, boring, transferable idea not tech)

**Optitex, Gerber AccuMark, Lectra Modaris**: decades-old 2D/3D pattern
grading software. Nothing here is a CV technique we'd adopt, but the *grading
rule* concept — a documented, standardized delta-per-size-increment applied to
a base pattern — is a useful metaphor for **within-person longitudinal
scaling**: instead of grading across a *population* size range, our system
could maintain a personalized "grading rule" (a per-landmark sensitivity
vector) that tells it how a change in one measurement propagates to
correlated ones, which could regularize noisy single-photo estimates using the
person's own history rather than a population prior alone.

---

## 2. FOOTWEAR / ORTHOTICS / PROSTHETICS

### 2.1 Foot scanning — mature, commoditized, phone-and-depth-sensor already

**Aetrex Albert 2 Pro**: uses **Intel RealSense** depth hardware, 360°
capture in "20 seconds or less" [vendor, realsenseai.com case study,
2026-08-28]. **Volumental** offers both fixed retail scanners and a **mobile
phone-based** scanning product ("Volumental Mobile Scanning") [vendor,
volumental.com, 2026-08-28] — i.e., the foot-scanning industry has already
made the fixed-hardware→phone-camera transition our product needs to make for
the whole body, and it's shipped at retail scale (shoe stores). Worth pulling
Volumental's mobile-scanning technical writeup specifically for **what
capture protocol (number of angles, guided motion, use of a reference object)
it settled on**, since foot shape-from-phone is a solved sub-problem directly
adjacent to ours in scale and rigidity.

Could not locate Vorum's current SDK/licensing terms via available search
budget — **UNVERIFIED**, flagged for follow-up rather than dropped.

### 2.2 Residual-limb volume tracking — the single best repeatability
literature match found on this entire axis

This is exactly the brief's problem shape ("track swelling/muscle volume
change over time on a non-rigid body part") solved by a real clinical-adjacent
industry, with unusually rigorous, published repeatability data:

- **Repeatability coefficients across three commercial scanners** [paper,
  clinical usability/reliability/repeatability study, PubMed 34932511 /
  ResearchGate, 2026-08-28]:
  - Omega Scanner 3D: **16.5 cc**
  - Rodin4D: **26.4 cc**
  - BioSculptor: **32.8 cc**
  (Lower is better — i.e. these are the smallest reliably-detectable volume
  changes for each device, not accuracy-vs-truth numbers. Usability scores
  favored Omega (123.4) and Rodin4D (121.3) over BioSculptor (117.8) on the
  same paper.)
- **A high-precision laser scanning system**: **TEM = 5.76 mL**, reliability
  coefficient 15.96 mL for one measurement phase [paper, ResearchGate,
  2026-08-28] — an order of magnitude tighter than the commercial scanners
  above, presumably at a large hardware-cost/friction premium (custom rig, not
  handheld).
- **Artec Eva (handheld structured-light scanner) validated against a Romer
  arm** (criterion accuracy ~0.04 mm) [PLOS ONE, journals.plos.org/
  plosone/article?id=10.1371/journal.pone.0184498, fetched directly
  2026-08-28]:
  - Validity: mean % error 1.4% of criterion volume; ~30 mL systematic
    overestimation bias (STABLE bias — exactly the kind the brief says is
    fine); RMSE 0.23–0.65 mm; up to 2% cross-sectional-area bias at the
    residual limb's distal end.
  - **Intra-rater reliability: repeatability coefficient 13.9 mL (0.5% of
    mean volume), ICC > 0.90.**
  - **Inter-rater reliability (reproducibility): 18.6 mL (0.7% of mean
    volume)**, cross-sectional perimeter/area error <1% for most of the limb
    length.
  - Study design: 10 physical limb models (5 transtibial, 5 transfemoral),
    **180 total scans across 3 observers × 3 repetitions** — this
    observer×repetition×model factorial design is itself a reusable
    validation-study template for anything we publish about our own
    system's repeatability.

**Direct transfer:** this literature gives us (a) a proven **Bland-Altman
"repeatability coefficient in physical units"** reporting convention that is
more actionable for a consumer product than a bare ICC, (b) evidence that a
**handheld consumer-grade structured-light scanner** (Artec Eva; same
class of sensor as an iPhone Pro's LiDAR, though not identical hardware) can
hit sub-1%-of-volume reproducibility on a non-rigid, irregularly shaped body
part with a defined scanning protocol, and (c) a stable-bias/tight-repeatability
pattern that is exactly what Principle #1 in the brief asks for — the
prosthetics field independently arrived at "bias is fine, don't chase absolute
truth" by necessity, since residual limbs never have a ground-truth volume
worth chasing either.

### 2.3 Orthotic CAD

Formlabs and RealSense both publish integration case studies for **scan →
orthotic CAD → 3D print** pipelines [vendor case studies, 2026-08-28]. No new
CV technique here beyond what's already covered by foot-scanning (2.1); the
transferable idea is the **manufacturing-grade acceptance criterion**: orthotic
CAD houses have hard tolerance thresholds (a misfit outside a few mm causes a
returned/rejected orthotic) that function as an industry-standard "smallest
clinically meaningful change" — a useful anchor number to benchmark our own
SDC claims against for foot/ankle-adjacent goals.

---

## 3. ANIMATION / VFX / GAMES / AVATARS

### 3.1 Selfie-to-avatar pipelines — a live cautionary tale on business risk

**Ready Player Me / Wolf3D**: the flagship "avatar from one selfie" product,
built on an ML model trained on "20,000 high-resolution facial scans" [vendor
claim via secondary reporting, 2026-08-28], with a free SDK for Unity/Unreal/
web/mobile — **and it is being discontinued, services going away
2026-01-31** [multiple sources dated 2026, e.g. avatarsdk.com's own
"Ready Player Me Discontinued" migration post, 2026-08-28]. This is a live,
dated data point that a well-funded, widely-integrated (VRChat, "seven years"
of selfie-avatar development) consumer body/face-capture SDK company can
still fail commercially — worth stating plainly as a caution against assuming
any current vendor SDK in this space is a safe long-term dependency. Direct
automated fetch of readyplayer.me's own developer page failed (DNS-level
`ENOTFOUND` from the fetch tool, consistent with the service already being in
shutdown) — **could not independently confirm current SDK terms; treat prior
"free SDK" claims as historical, not current.**

**Avatar SDK** (the same company now positioning itself as the RPM-refugee
migration target) [avatarsdk.com, fetched directly 2026-08-28]: browser-based
"MetaPerson Creator," Unity/Unreal via "Avatar SDK Leap," exports GLB/glTF/FBX,
Mixamo-compatible rigging, "first avatar free, then in-app credits, no
subscription." No accuracy claims beyond "recognizable as a photo" — this is
a likeness-plausibility bar, not a metrology bar, and should not be mistaken
for one.

**MetaHuman (Epic)**: film-grade quality but explicitly **no public API to
generate avatars from a scan/photo at end-user scale**, and rigs are "heavy
for mobile/web" [secondary source citing Epic's own positioning, 2026-08-28].
Mesh-to-MetaHuman exists for scan-based creation but is a content-pipeline
tool, not an end-user runtime capability — **not viable for our on-device,
per-user, repeated-capture use case**, noted so nobody re-investigates it
expecting otherwise.

**Meta Codec Avatars**: research-only as of check date, now on generation
"3.0" using **3D Gaussian Splatting**, "created from a smartphone face scan,"
photorealistic including individual-hair rendering [secondary reporting,
uploadvr.com, 2026-08-28]. No shipped product, no license terms to evaluate —
**paper/research-only, not adoptable**, but the *phone-scan capture protocol*
Meta uses for their research pipeline is worth chasing in the papers
themselves (Fast Registration of Photorealistic Avatars for VR Facial
Animation, arXiv 2401.11002, turned up in search) since it's specifically
about *registering a new lightweight capture against a previously-built
detailed model* — structurally identical to our "match today's phone photo
against your personal baseline" problem, just for animation-fidelity instead
of measurement-fidelity purposes.

**Apple Vision Pro Personas**: ships in a real product (visionOS 26), uses
**Gaussian Splatting**, generated from Vision Pro's own sensor array (not a
phone camera) [secondary reporting, roadtovr/uploadvr, 2026-08-28]. Locked to
the scanned individual (anti-spoofing by construction) — a relevant precedent
for our own "personal baseline" concept: Apple already ships consumer
identity-locked personal 3D captures at scale, so the UX pattern ("your device
holds a private 3D model of only you") is proven acceptable to a mass market,
which is a point in favor of the existing on-device/no-egress architecture
rather than a competing consideration.

### 3.2 Consumer-scale precedent for "good enough" phone face capture

Not in the original seed list: **EA Sports GameFace / NBA 2K MyPlayer / Xbox
Kinect Avatars / Nintendo Mii** — mainstream console games have shipped
phone-camera or depth-camera face-scan-to-avatar features to tens of millions
of users for over a decade. This is `UNVERIFIED (training-knowledge)` in
detail (not re-confirmed via live search this pass, search budget was
exhausted before this query could be run), but is included because it is a
**scale existence proof**: hundreds of millions of non-expert users have
already performed "hold your phone up to your face and slowly turn" capture
motions successfully enough to produce a recognizable avatar. This
de-risks the *capture UX* question (can ordinary users execute a guided
multi-angle face capture unsupervised?) even though it says nothing about
measurement-grade repeatability, which those products never needed.

---

## 4. ERGONOMICS AND HUMAN FACTORS

### 4.1 Digital human modeling — mature, licensed, not directly reusable

**Jack** (Siemens PLM, originated early 1990s) and **RAMSIS** (Humanetics
Digital Europe, formerly Human Solutions; "world's largest anthropometric
database," integrates with CATIA, dominant in German automotive) [multiple
sources, sciencedirect/researchgate/humaneticsgroup.com, 2026-08-28] are
population-scale, license-gated engineering tools for designing *products*
around a distribution of bodies, not for measuring one specific body over
time. Same for **SAMMIE, DELMIA, Santos**. The transferable asset is not code
but the **underlying anthropometric databases and scaling functions** these
tools embed — RAMSIS's is CAESAR/national-survey-adjacent — which is the same
licensing-provenance chain flagged in §1.2.

### 4.2 Automated RULA/REBA from video — a solved, shipped, single-camera
posture-measurement product category

This is a strong, currently under-weighted find: **multiple commercial
products already do single-camera, phone-video, markerless posture-risk
scoring** and are trusted for real occupational-safety decisions:

- **Human Focus AI Ergonomics Video Analyser**: REBA (whole body), RULA
  (upper limb), and NIOSH (lifting) scoring from a short mobile-phone video,
  "no special equipment, no specialist on-site" [vendor, humanfocus.co.uk,
  2026-08-28].
- **ERGONIZA**: posture capture from a single photo or video [vendor,
  ergoniza.upv.es, 2026-08-28].
- **TuMeke**: video-based REBA/RULA risk platform [vendor, 2026-08-28].
- **Ergovision (Visionify)**: "2-minute video," instant scoring [vendor,
  visionify.ai, 2026-08-28].
- Vendor-claimed performance envelope across this category: "**~75% reduction
  in assessment time, ~95% accuracy vs. expert assessment**" [vendor
  aggregate, extensionjournal.com PDF + vendor pages, 2026-08-28] — tag as
  vendor/self-reported; no independent replication found this pass.

**Why this matters beyond "yet another pose-estimation app":** this category
is direct existence-proof that a **single monocular phone camera**, with no
markers and no calibration rig, is already accepted in a regulated,
liability-sensitive domain (workplace injury risk) as "good enough" for a
*joint-angle-derived* score, which is structurally the same kind of inference
our system needs for goals like posture, rib flare, or joint swelling framed
as an angle/shape change. It is a strong argument that our
"friction-first, monocular, no special hardware" principle is not aspirational
— it is already load-bearing in an adjacent, regulator-adjacent field.

---

## 5. INDUSTRIAL METROLOGY AND PHOTOGRAMMETRY

### 5.1 What the metrology world knows that CV routinely ignores

- **Coded targets + scale bars**: close-range photogrammetry (Creaform,
  GOM/ZEISS) uses machine-readable **coded targets** (≥4 must appear per
  photo) to solve camera pose and a certified **scale bar** to fix absolute
  scale, decoupling "where is the camera" from "how big is the object" —
  exactly the two failure modes (pose ambiguity, scale drift) most likely to
  masquerade as longitudinal body change in an uncalibrated monocular system
  [multiple sources, ResearchGate/arXiv 1601.00396, 2026-08-28]. **Direct,
  cheap transfer**: a single printed fiducial marker (even a credit card or a
  known-size sticker) used consistently at every capture session is a
  metrology-grade scale bar substitute, and is far cheaper friction than any
  CV-only self-calibration.
- **GD&T (Geometric Dimensioning & Tolerancing)** and formal **uncertainty
  budgets** per the **ISO GUM (Guide to the Expression of Uncertainty in
  Measurement)**: industrial metrology never reports a single accuracy
  number without decomposing error sources and combining them (typically in
  quadrature). This is a ready-made formal framework — more rigorous than ad
  hoc "our MAE is X" reporting — for exactly the uncertainty-budget work the
  brief's Principle #1 demands, and it predates and generalizes ICC/TEM/CV
  statistics.
- **Accuracy ceiling for reference**: GOM ATOS structured-light systems
  achieve **single-digit-to-15-20 micron accuracy on controlled volumes**
  [vendor spec pages, aniwaa.com review, 2026-08-28] — this is the "what is
  even physically achievable with dedicated hardware" ceiling against which
  any phone-based claim should be sanity-checked; it is roughly 100-1000×
  tighter than anything achievable handheld/uncalibrated, which bounds how
  aggressive our sub-millimeter claims can honestly be.

### 5.2 Measurement System Analysis / Gauge R&R — the missing statistical
framework (new category, not in the seed list)

`UNVERIFIED (training-knowledge; not re-confirmed via live search this pass
due to exhausted search budget — high confidence from general quality-
engineering knowledge, flagged for a follow-up fetch of the AIAG MSA manual
or ISO 5725)`. **Gauge Repeatability & Reproducibility (Gauge R&R)**, from
Six Sigma / automotive quality engineering (AIAG Measurement Systems Analysis
manual; formalized in ISO 5725), is a decades-old ANOVA-based method for
decomposing total measurement variance into **equipment variation
(repeatability)**, **appraiser/operator variation (reproducibility)**, and
**true part-to-part variation**, with industry-standard acceptance bands
(%GRR < 10% = acceptable, 10-30% = marginal, > 30% = unacceptable measurement
system). This is directly the statistical question the brief cares about
("is the wobble in my measurement noise or signal?") but comes with a
mature, standardized decision threshold that ICC/TEM/CV alone don't provide
out of the box, and it explicitly separates "device noise" from "session/
protocol noise" from "true change" in three orthogonal terms — a cleaner
decomposition for our purposes than treating "test-retest error" as one
undifferentiated bucket. **Recommend**: pull the actual AIAG MSA manual or a
peer-reviewed ISO 5725 summary before adopting the %GRR thresholds verbatim;
this section is a strong lead, not yet a verified citation.

---

## 6. ROBOTICS AND AUTONOMOUS DRIVING PERCEPTION

Not deeply mined this pass beyond what the seed list implies — time/search
budget was prioritized toward remote sensing and prosthetics, which returned
much higher-density findings. What is worth flagging without a full writeup:
**online extrinsic self-calibration** (a robot/AV continuously re-estimating
camera-to-camera and camera-to-IMU geometry during normal operation, rather
than requiring a calibration-rig session) is conceptually the robotics-world
version of "calibrate passively from ordinary phone use," which is exactly
the brief's "personalised priors, passive calibration" ask. **This deserves a
dedicated follow-up search pass** (Kalibr, and newer online/self-supervised
extrinsic calibration papers) that this session did not get to before running
out of search calls — logged honestly in Saturation/Still Unexplored below
rather than papered over with a thin paragraph.

---

## 7. REMOTE SENSING / EARTH OBSERVATION — the strongest cross-field
transfer candidate found on this axis, as the brief predicted

This lived up to its billing as "investigate properly, not as a footnote."

### 7.1 Radiometric normalization / Pseudo-Invariant Features (PIFs)

**Relative Radiometric Normalization (RRN)** is the standard preprocessing
step before any unsupervised bitemporal change detection in remote sensing,
because raw pixel differences between two images of the same scene are
dominated by sun angle, atmosphere, and sensor differences — not real change
[multiple papers, PMC11014200 (LIRRN), Tandfonline 2021.1934912, 2026-08-28].
**Pseudo-Invariant Features (PIFs)** are regions/objects assumed *not* to have
changed, whose pixel statistics are used to solve for a normalization
transform that is then applied to the whole image before differencing — i.e.,
**find the parts of the scene you're confident are stable, and use them to
correct for everything else that changed about the capture conditions.**

**Direct, load-bearing transfer to us:** a face or body has exactly this
structure — some regions (bone-anchored landmarks, a tattoo, a mole, a scar,
teeth) are near-certain **pseudo-invariant features** over the timescale we
care about, while the target region (eye bags, rib flare, knuckle swelling)
is the thing that might actually change. A PIF-style pipeline would (1)
identify per-user stable anchor regions during onboarding, (2) at each capture
session, solve for a photometric/geometric normalization transform using
*only* those anchors, matching illumination/white-balance/pose to the
baseline session, (3) apply that transform before measuring the target
region. This reframes "illumination-invariant measurement" — one of the
brief's two named killer error terms — as a **solved subroutine from a
mature, unrelated field**, rather than something to invent from scratch. Newer
neural variants (**RS-NormGAN**, a "pseudo-invariant-feature-inspired weakly
supervised GAN for radiometric normalization" [paper, ScienceDirect
S0924271625000541, 2026-08-28]) show the classical PIF idea is actively being
hybridized with learned normalization, i.e. there is a live research frontier
here to draw on rather than a dead technique.

Newer work explicitly targets the failure mode PIF assumes away:
**LIRRN (Location-Independent RRN)** handles the case where the "stable"
regions in the two images are **not spatially aligned** (e.g. land use changed
in one place but not another) by identifying PIFs by brightness
characteristics rather than fixed location [PMC11014200, 2026-08-28] — a
closer analogy to our case than classic PIF, since a face/body is never
perfectly re-posed between sessions and "the same pixel location" is not a
safe assumption; PIF-by-property (this looks like enamel/bone/ink, regardless
of where it landed in the frame) is the right generalization to adopt.

### 7.2 Harmonization across sensors (HLS: Harmonized Landsat/Sentinel-2)

NASA/USGS's HLS product harmonizes two physically different satellite sensors
(Landsat-8 OLI, Sentinel-2 MSI) into one comparable surface-reflectance time
series via: atmospheric correction, **BRDF (bidirectional reflectance
distribution function) normalization using the c-factor technique** to a
common nadir-view geometry, and spectral bandpass adjustment — reducing
cross-sensor reflectance differences to about **4%**, and reducing the
coefficient of variation of a reflectance time series to **3-4%** in forest/
desert test scenes [NASA HLS algorithm docs, ScienceDirect S0034425725001270,
2026-08-28]. **Transfer:** this is the playbook for "the phone changed" —
new iPhone, new focal length, new sensor generation between two of the user's
sessions years apart. A BRDF-style view-angle correction (skin/surface
reflectance also has real BRDF behavior — it isn't Lambertian) applied to
normalize apparent brightness/color to a canonical viewing geometry before
comparison is a more principled fix than naive white-balance matching, and
the **c-factor technique specifically** is worth reading in the primary NASA
algorithm document (hls.gsfc.nasa.gov/algorithms/brdf-adjustment) as a
concrete, already-validated method rather than a from-scratch derivation.

### 7.3 What this axis did NOT find time to chase: InSAR and point-cloud
change detection

Two leads surfaced but the search budget ran out before they could be
properly mined — recorded honestly rather than papered over:

- **InSAR (Interferometric SAR)**: millimeter-scale deformation monitoring
  via radar phase coherence between repeat satellite passes [general
  confirmation only, PMC11645070/arXiv 2511.12051, 2026-08-28]. Almost
  certainly **not physically transferable** (wrong wavelength regime, wrong
  target scale, needs coherent radar not a camera) but the **persistent
  scatterer vs. distributed scatterer** framework — i.e., explicitly
  classifying which points in a scene are trustworthy enough to track
  individually vs. only trustworthy in aggregate — is a reusable *conceptual*
  pattern for per-landmark confidence weighting in a body-tracking pipeline.
  This is a soft, analogical transfer, not a technique to implement.
- **M3C2 (multiscale model-to-model cloud comparison)**: a specific,
  widely-cited geomorphology algorithm (Lague, Brodu & Leroux 2013) for
  computing surface-normal-oriented distances between two point clouds of the
  same terrain at different times, with a **local-roughness-derived per-point
  uncertainty estimate**, implemented open-source in **CloudCompare** (GPL).
  `UNVERIFIED (training-knowledge, not re-confirmed live this pass — search
  budget exhausted before this query could run)`. This is exactly a
  "detect real change between two 3D captures of the same surface with
  honest per-point uncertainty" algorithm, i.e., closer to our literal problem
  statement than almost anything else on this axis. **This is the single
  highest-priority follow-up item this report identifies** — someone with
  search budget remaining should verify M3C2's current CloudCompare
  implementation, license, and published uncertainty-propagation formula
  before the next research pass, because if it holds up it may be directly
  reusable for skin-patch or limb-surface change detection once a per-session
  3D reconstruction exists.

---

## 8. SPORTS SCIENCE / BIOMECHANICS

### 8.1 ISAK — the field's whole reason for existing is what we need

**ISAK (International Society for the Advancement of Kinanthropometry)**
skinfold/girth protocol: standard target is **inter-tester TEM ≤ 7.5%,
intra-tester TEM ≤ 5%** for skinfold measurements [paper/protocol summary,
2026-08-28]. A recent paper directly measuring this found **expert TEM below
5% across all sites**, but **novices exceeded the 7.5% inter-rater limit
specifically at the iliac crest and abdominal sites**, with **site-dependent
reliability** (good for triceps/subscapular/calf, moderate for iliac
crest/abdominal/thigh, **poor for biceps**) [paper, Sport Sciences for
Health/Springer, link.springer.com/article/10.1007/s11332-025-01389-8,
2026-08-28].

**This is a genuinely important, specific, and under-obvious finding**: even
with a formal international accreditation scheme built for forty years
specifically to make human circumference/fold measurement repeatable between
observers, **some anatomical sites are inherently hard to measure
consistently even by trained humans with calipers touching the skin** (biceps
skinfold: "poor" reliability). This is strong prior evidence that certain
target regions in our own product ("track this exact patch of my forearm,"
knuckle swelling, similar loose/mobile soft-tissue sites) may have an
irreducible measurement noise floor that no amount of better computer vision
will fix, because **the ground-truth protocol itself doesn't converge between
expert humans**. This should directly inform which goals the system is honest
about being able to track precisely vs. which it should flag as inherently
noisy — the ISAK site-by-site reliability table is a ready-made prior for a
per-goal confidence calibration, and it's calibrated against expert-human
performance with hands directly on skin, i.e. a much easier condition than
ours.

### 8.2 Markerless mocap validation

**Theia3D**: multi-camera (calibrated rig, not monocular), deep-learning
markerless pose estimation, validated against marker-based (Vicon/CAST) gait
analysis. Reported: **ICC > 0.9** and **inter-session SEM ≤ 0.07 m/s (gait
speed)**, **≤ 0.06 m (step/stride length)** for most spatiotemporal
parameters, though **pelvic tilt specifically is called out as unreliable**
even though sagittal hip/knee/ankle kinematics are not [multiple papers,
ScienceDirect S0933365725002672, Nature s41598-024-80499-8, 2026-08-28].
**Caveat that matters for us**: this validation is for a **calibrated
multi-camera volume**, not a single handheld phone — it is evidence that
markerless CV *can* reach clinical-grade repeatability, not evidence that a
monocular phone capture can. Useful as an upper-bound reference, and as a
second example (after ISAK) of **parameter-specific reliability** (great for
gait speed/stride length, bad for pelvic tilt) — reinforcing that "repeatable
overall" claims should always be decomposed per measured quantity, never
reported as one number for a whole body-region.

### 8.3 Cycling and physique-adjacent equipment fitting

**Retül** bike fit: infrared marker-based mocap, 8 anatomical LED markers,
full body-position capture every **34 ms** (29 sets/second) [vendor,
retul.com, 2026-08-28]. High friction (markers + dedicated infrared cameras +
a professional fitter placing markers on palpated landmarks) — not directly
adoptable, but the **landmark-palpation protocol knowledge** (where exactly
on a moving human body a marker should sit to represent a joint center
consistently between sessions/fitters) is a decades-refined body of practical
knowledge that overlaps with the same landmark-identification problem ISAK
and anthropometry both wrestle with, from yet another independent
professional tradition arriving at similar answers.

---

## 9. SECURITY / BIOMETRICS

- **ICAO 9303 / ISO/IEC face-image standard**: extremely detailed, already-
  standardized specification for **pose (±5° in all axes from frontal),
  neutral expression, even shadowless lighting, sRGB color space, minimum
  resolution/sharpness, and lossy-compression limits** for a face image to be
  biometrically usable [ICAO 9303 summaries, photogov.net/biopassid.com,
  2026-08-28]. This is a fully specified, globally deployed **capture
  protocol for exactly the pose/lighting confounds Principle #1 names as
  fatal** — reusable almost verbatim as a guided-capture checklist/UI
  constraint for any face-based goal (eye bags, facial swelling, skin), and
  it is *the* existing global standard for "how do you make two face photos,
  taken years apart by different cameras, comparable," which is precisely our
  problem for facial goals.
- **NIST FRVT (Face Recognition Vendor Test)**: the standard independent
  benchmark for face-matching algorithms, includes explicit **demographic-
  effects** and **aging** evaluation tracks (NISTIR 8280, 8381) and a
  separate **Presentation Attack Detection (PAD)** evaluation track for
  liveness/spoof detection [NIST reports, nvlpubs.nist.gov, pages.nist.gov/
  frvt, 2026-08-28]. Two transferable pieces: (1) NIST's PAD methodology and
  API spec (pages.nist.gov/frvt/api/FRVT_pad_api_v1.1.pdf) is a ready-made
  evaluation protocol if the product ever needs "prove this is a live capture
  of the enrolled user, not a photo of a photo" (relevant for a "same
  physical target over time" registration guarantee); (2) **template aging**
  — the documented, quantified degradation of face-match accuracy as the true
  time gap between two captures grows — is a *known, named, measured*
  phenomenon in an adjacent field that our system will also face for any
  long-horizon facial tracking goal, and is worth budgeting for explicitly
  rather than discovering empirically.
- **Face morphing / morph-attack detection** literature (arXiv 2604.17321,
  2401.11598, 2001.01202) turned up heavily in this search and is largely
  **not relevant** to us (it's about detecting two identities blended into
  one photo for document fraud) — flagged as a negative result so nobody else
  spends a search pass rediscovering that it's a dead end for this product.

---

## 10. AGRICULTURE / LIVESTOCK

Cattle body-condition scoring (BCS) from images is a real, commercially
deployed field solving almost exactly our problem (repeated visual assessment
of a soft-tissue/fat condition on a non-cooperative, non-rigid subject that
cannot be posed or instructed):

- **Commercial (DeLaval)**: vendor claims **74% within ±0.25 BCS points, 91%
  within ±0.5, 100% within ±1.0** of reference score [vendor claim via
  academic secondary summary, journalofdairyscience.org, 2026-08-28].
- **3D-camera regression model**: **MAPE 3.9%, MAE 0.13 BCS points** [paper,
  PMC7374283, 2026-08-28].
- **ML/3D-image approach**: **90% overall accuracy, 88% precision, 90%
  sensitivity** for BCS classification [paper, ScienceDirect
  S1871141321004248, 2026-08-28] — note this paper's title explicitly frames
  itself as ML-on-3D-data **vs. a simple heart-girth-measurement approach**,
  i.e. the livestock field is already internally debating "rich 3D capture"
  vs. "one cheap circumference measurement" as competing strategies for the
  same target condition — a direct analog to our own build-vs-buy-sensor-
  fidelity tradeoff.
- **YOLO-based deep learning classifier**: average accuracy 0.81, AUC-PR 0.87
  across Holstein/Simmental breeds [paper, PMC11435893, 2026-08-28].
- **Named failure mode, stated plainly in the literature**: "non-contact
  automatic calculation of beef cattle body sizes via point cloud data
  exhibits... inaccurate positioning of measurement points and **sensitivity
  to postures**, which heavily restrict commercial applications" [paper,
  arXiv 2601.17791, 2026-08-28]. This is the livestock field independently
  re-discovering the brief's exact warning that pose-dependent error is
  fatal — worth citing directly when justifying pose-normalization investment
  to stakeholders who might otherwise see it as gold-plating.

**Transfer:** cattle can't be instructed to hold a pose, so this field has
had to solve "get a usable measurement from an uncooperative subject in an
uncontrolled barn" for longer and more commercially than almost any human-
subject field. The standard mitigation in this literature is **multi-frame
temporal aggregation** — take many opportunistic frames as the animal walks
through a chute/robot-milking gate and statistically fuse them — rather than
demanding one perfect shot. This is directly portable as an alternative
capture paradigm: instead of one careful guided phone capture, allow/
encourage several quick opportunistic captures per session and fuse them,
trading a bit of per-capture friction reduction for the temporal-aggregation
robustness this field relies on.

---

## NEW CATEGORIES THIS PASS SURFACED (absent from the seed taxonomy)

1. **Insurance/actuarial photo-based risk scoring** (e.g. Lapetus Solutions
   "Chronos," estimating biological/perceived age and mortality risk from a
   single selfie for life-insurance underwriting). `UNVERIFIED
   (training-knowledge only, not re-confirmed live — search budget exhausted
   before this could be run)`. Relevant as a non-clinical commercial precedent
   for "extract a health-adjacent signal from one ordinary selfie," including
   whatever regulatory/ethical scrutiny that industry has already absorbed
   that we should learn from rather than repeat.
2. **Computational photography relighting / intrinsic-image decomposition**
   (Google's single-image portrait relighting research, "Total Relighting";
   Apple's on-device Portrait Lighting since iPhone X). `UNVERIFIED
   (training-knowledge, not re-confirmed live this pass)`. This is a
   *neural* complement to the classical remote-sensing PIF approach in §7.1 —
   instead of finding stable anchor pixels, these methods try to separate
   albedo (true stable surface color/shape) from shading (illumination,
   which should be normalized away) directly. Worth a dedicated search pass:
   if a robust, small, on-device intrinsic-decomposition model exists with a
   usable license, it directly attacks the "lighting moves the error term"
   problem from a different angle than PIF-style anchor-based correction.
3. **Consumer color-calibration targets** (X-Rite/Calibrite ColorChecker
   Passport and similar) as a physical, cheap, carry-in-your-wallet reference
   object for repeatable color measurement across sessions/devices —
   analogous to the metrology "scale bar" concept in §5.1 but for color/
   photometric calibration instead of geometric scale. `UNVERIFIED
   (training-knowledge, not re-confirmed live this pass)` — a real product
   category (~$50-100 retail) that a user could be asked to optionally use
   once per session for any skin-tone/erythema/color-adjacent goal, trading a
   small amount of friction for a large reduction in the "different phone,
   different lighting" error term.
4. **Geodesy / structural health monitoring** (repeat-survey monitoring of
   bridges, dams, and monuments using terrestrial laser scanning or
   photogrammetry over years, explicitly to distinguish real structural
   change from survey noise) as the *civil-engineering* sibling of the
   remote-sensing change-detection literature in §7 — same problem shape
   (detect real change between two 3D/2D captures of a mostly-static object,
   taken under different conditions, years apart), different field, and the
   source field for the M3C2 algorithm flagged in §7.3. Heritage-science
   "condition monitoring" of sculptures/monuments for erosion is the closest
   sibling still, since like a human body the target is irregular, organic-
   shaped, and cannot be replaced with a calibration artifact.
5. **Quality engineering / Measurement Systems Analysis (Gauge R&R, ISO
   5725)** — see §5.2. A whole applied-statistics discipline for exactly
   "is this wobble noise or signal," absent from the brief's stats-axis seed
   list (which named ICC/TEM/CV/SEM/LOA, all clinical-epidemiology-flavored)
   in favor of a manufacturing-flavored sibling with different, and possibly
   more actionable, acceptance thresholds.
6. **Custom hearing-device/earbud ear scanning** (Otoscan, SnugFit EarCam,
   Auzen) — small-structure, sub-millimeter-class phone-based 3D capture
   already shipping using stock iPhone TrueDepth/FaceID structured-light
   hardware, no external sensor. `SnugFit specifically claims
   "sub-millimeter accuracy... no external structured light sensor
   required—just an iPhone or iPad"` [vendor, snugfitsolutions.com,
   2026-08-28] — **REPEATABILITY: no independent published data found** for
   any of these three products; treat the sub-mm claim as vendor-only. Still
   useful as an existence proof that **stock phone depth hardware, at close
   range, on a small rigid-ish structure, is being sold today as adequate for
   a physically-fitted medical accessory** — a relevant capability ceiling
   for any of our goals involving small, relatively rigid structures (e.g.
   knuckles) at close range.
7. **Custom protective-equipment fitting** (Riddell Precision-Fit NFL
   helmets): 3D head scan, and notably **the subject wears a tight neoprene
   hood during the scan specifically to remove hair as a shape variable**
   [vendor/press, slashgear.com/cnbc.com, 2026-08-28]. This specific trick —
   eliminate a known high-variance nuisance surface (hair) with a cheap
   physical prop rather than trying to model or segment it away
   computationally — is a directly reusable, low-tech mitigation for any
   head/skull/face-adjacent circumference or shape goal.
8. **Dentistry/orthodontics intraoral scanning** (iTero and competitors) as a
   longitudinal small-scale change-tracking industry: clinically-acceptable
   scanner error is **~50 μm**, but per-stage aligner tooth movements can be
   as small as **~250 μm**, meaning scanner noise can be **~20% of the true
   signal** even in a fully clinical, fixture-stabilized, expert-operated
   capture [paper-derived reasoning from MDPI 2306-5354/13/6/709 and related
   sources, 2026-08-28]. This is a sobering, directly-quantified example of
   how close "signal" and "noise" can sit even in the best-controlled
   longitudinal capture environment available anywhere in this survey — a
   useful calibration for how skeptical to be about detecting comparably
   small changes (a few percent) from an uncontrolled monocular phone photo.
9. **Wildlife photo-ID / re-identification and drone photogrammetry**:
   individual-animal tracking over time from natural markings (species-
   agnostic deep local feature aggregation, e.g. WildlifeReID-10k benchmark,
   10k individuals [paper, arXiv 2406.09211, 2026-08-28]) is structurally the
   same "re-identify and re-register the same individual, without markers,
   over a long time baseline" problem as our longitudinal-registration need,
   just for a non-human, non-cooperative subject with no ability to follow
   capture instructions at all. Drone-based photogrammetric measurement of
   wild animals is explicitly limited by **camera tilt and altitude
   uncertainty**, mitigated with a known-length reference object in-frame or
   a co-mounted LiDAR for range [paper, arXiv 2604.24718 and related,
   2026-08-28] — the same scale-bar-substitute idea as §5.1, arrived at
   independently for a completely different reason (you can't put a scale bar
   on a wild seal).
10. **Aquaculture stereo-vision biomass/length estimation** (commercial
    systems for non-cooperative, moving, underwater fish). `UNVERIFIED
    (training-knowledge only — the query to confirm current vendors/numbers
    ran out of search budget before executing)`. Logged because it is
    conceptually a "measure a non-posable, non-rigid, moving subject with
    multiple opportunistic camera views and statistically fuse" industry, a
    sibling to §10 cattle BCS and a second, independent confirmation of the
    "many cheap opportunistic views beat one careful view" strategy for
    non-cooperative subjects.
11. **Plant phenotyping platforms** (LemnaTec-style controlled-chamber
    multi-modal imaging for longitudinal growth tracking). `UNVERIFIED
    (training-knowledge only, not re-confirmed live this pass)`. Included as
    a **negative/cautionary** data point: this field also needed to detect
    small change over time on a living, non-rigid, irregularly-shaped
    subject, and its answer was to build **heavily controlled turntable +
    fixed-lighting imaging chambers** — i.e., the field that is *most*
    analogous to ours in problem shape chose the *opposite* of our
    friction-first constraint, presumably because ambient-condition noise
    genuinely swamped their signal at greenhouse scale. Worth taking
    seriously as evidence of how hard the illumination/pose-invariance
    problem really is, not dismissing just because turntables are explicitly
    against our own product principles.
12. **Consumer bioimpedance body-composition scales** (smart scales with
    published test-retest/CV literature) as an *alternative sensing
    modality* rather than a vision technique — noted only as a boundary
    marker: this is closer to the parallel statistics/skin tracks' territory
    and is flagged here mainly so it isn't silently duplicated by two waves
    of research; not developed further on this axis.

---

## COMPOSITIONS (things that make a hard capability unnecessary)

1. **PIF-anchor photometric normalization replaces learned illumination-
   invariant embeddings.** Instead of training/fine-tuning a neural network
   to be illumination-invariant end-to-end (expensive, data-hungry, and per
   the brief's own Principle #1, exactly the kind of learned-and-therefore-
   possibly-drifting error term to distrust), identify 2-4 per-user
   pseudo-invariant anchors (teeth, a mole, a fixed jewelry item, a printed
   fiducial) at onboarding and solve a closed-form photometric/geometric
   transform against them each session (§7.1, remote sensing). **Replaces**:
   a learned relighting/normalization network. **Friction win**: zero extra
   capture steps if the anchors are already in-frame; a few seconds if a
   physical fiducial is added. **Risk**: anchors themselves can change
   (teeth whiten, jewelry lost, mole excised) — needs anchor-health
   monitoring, not a one-time setup.
2. **A physical scale-bar/fiducial (credit card, printed marker, or the ICAO-
   style neoprene-cap trick for hair) replaces monocular self-calibration for
   absolute scale.** **Replaces**: metric depth estimation or focal-length
   self-calibration purely from image content. **Friction win**: near-zero —
   the user already owns a credit card; the friction is "hold it next to the
   target for one frame," not a new device. **Risk**: user compliance decays
   over time (people forget/skip it), so the system needs graceful
   degradation when the fiducial is absent, not a hard requirement.
3. **Opportunistic multi-frame temporal fusion (agriculture/aquaculture
   pattern, §10) replaces one carefully-posed "gold" capture per session.**
   **Replaces**: heavy guided-capture UX that demands a single perfect shot.
   **Friction win**: lower per-capture cognitive load (a burst or short video
   instead of a posed photo), at the cost of needing a fusion/outlier-
   rejection step. **Risk**: if the dominant error source is systematic
   (e.g. consistently bad lighting all week) rather than random, averaging
   multiple frames does not help and may create false confidence.
4. **ISAK's own site-by-site reliability table (§8.1) replaces a from-scratch
   per-goal confidence model for circumference/fold-adjacent targets.**
   Instead of learning per-goal noise floors empirically from our own limited
   longitudinal data, seed the confidence model's priors with ISAK's
   published site reliabilities (good: triceps/calf; poor: biceps) —
   **replaces** an early-stage need for large amounts of our own test-retest
   data on those exact sites. **Risk**: ISAK's numbers are for expert
   human caliper measurement, not photo-based CV, so they should seed priors,
   not be treated as our own achievable numbers.

---

## CONTRADICTIONS

- The apparel industry's two dominant commercial sizing engines (True Fit,
  Fit Analytics/Snap) are **not** primarily body-imaging companies, despite
  being the most commonly cited "AI body measurement" precedent in casual
  conversation about this space — the real imaging-native competitor
  (Bold Metrics) is smaller and its accuracy claims are unverifiable from
  public sources. Don't let the size of True Fit/Fit Analytics's user base
  imply their *imaging* technology is similarly mature — it may barely exist.
- Vendor "sub-millimeter" and "96-97% accuracy" claims recur constantly
  across this whole axis (Otoscan, 3DLOOK, Mirrorsize) with **no independent
  published validation** in the great majority of cases — the residual-limb
  prosthetics literature (§2.2) is the outlier in actually publishing
  rigorous, independent, multi-observer repeatability studies. This asymmetry
  itself is worth noting: **clinically-adjacent-but-not-clinical fields
  (prosthetics, ISAK sport science) publish real repeatability data;
  purely-commercial consumer fields (apparel sizing, hearing-aid apps)
  essentially never do.** Weight vendor claims from the latter category
  accordingly.
- The plant-phenotyping field (new category #11) chose maximal capture
  control (turntables, fixed lighting chambers) despite facing a genuinely
  similar problem shape to ours (small change on a living, non-rigid,
  irregular subject) — this is *evidence against* an assumption that
  friction-free capture is always achievable once you throw enough modeling
  at the problem; sometimes the mature answer in an adjacent field is "no,
  you actually need the controlled rig." Doesn't mean we should build a
  turntable, but it is a legitimate data point on the other side of the
  friction-vs-fidelity tradeoff that shouldn't be dismissed just because it's
  inconvenient for the product thesis.

---

## SATURATION

**High-saturation areas** (multiple independent sources converged, further
searching within this session was yielding diminishing returns): apparel
sizing engines and standards (§1), residual-limb volume tracking (§2.2),
automated RULA/REBA (§4.2), ISAK anthropometry reliability (§8.1), cattle BCS
(§10), remote-sensing radiometric normalization (§7.1-7.2). These are
well-documented enough in public literature that another research pass on
exactly these sub-topics would likely re-find the same core sources rather
than new ones — safe to treat as reasonably mapped for now.

**Low-saturation / cut short by budget, not by exhaustion of the topic**:
this session's web-search allowance was exhausted (200/200 calls) partway
through the self-interrogation pass, **before** several planned queries could
run: M3C2/point-cloud change detection primary sources, Gauge R&R/AIAG MSA
manual primary source, portrait-relighting papers, Lapetus/insurance
photo-scoring current status, aquaculture stereo-vision vendor numbers, and
ColorChecker-for-skin-tone literature. These are flagged `UNVERIFIED
(training-knowledge)` above rather than dropped, but **they are genuinely
unverified this session and should be the first queries run in the next
research pass on this axis**, not treated as settled. This is an honest
budget-limited gap, not a claim that these topics are unproductive — if
anything §7.3's M3C2 lead looks like one of the highest-value single items in
this entire report and was the one most starved of remaining search budget.

**Areas seeded in the brief but only lightly touched**: robotics/AD
calibration toolchains (§6) — acknowledged but not developed, a clear next
step. Footwear/orthotic CAD vendor licensing (Vorum specifically) —
unresolved, needs a direct vendor-site fetch rather than search.

---

## STILL UNEXPLORED

1. M3C2 / CloudCompare current license, maintenance status, and the exact
   uncertainty-propagation formula (Lague et al. 2013) — top priority.
2. AIAG Measurement Systems Analysis manual (or ISO 5725 parts) primary text,
   to confirm the %GRR acceptance thresholds cited in §5.2 verbatim rather
   than from training-knowledge recall.
3. Robotics/AV online self-calibration literature (Kalibr and successors) —
   the seed-list item this pass covered thinnest relative to its stated
   importance.
4. Direct vendor confirmation of Vorum's current SDK/licensing status for
   orthotic CAD (search and fetch both failed/were not attempted for this
   specific vendor).
5. Primary-source confirmation of ASTM D8007's exact scope text (site
   returned 403 to automated fetch; needs manual retrieval).
6. Portrait-relighting / intrinsic-image-decomposition papers and any
   on-device-sized, permissively-licensed implementation — high potential
   value per §7.1/"New categories" item 2, not yet verified live.
7. Current status and any published validation of Lapetus Solutions'
   selfie-based actuarial age-estimation product — flagged as
   training-knowledge only, could be defunct or could have moved on
   considerably since training data cutoff.
8. Aquaculture stereo-vision commercial vendors (e.g. the ones behind
   published fish-length-from-stereo-camera work) and their published
   accuracy/repeatability — parallel confirmation of the temporal-fusion
   composition strategy in §10/Compositions item 3.
9. A second self-interrogation pass proper (the brief asks for at least two)
   was only partially completed before the search budget ran out — the "new
   categories" list above IS the output of one such pass, but a second,
   fully budgeted pass specifically hunting for what's still missing (e.g.:
   textile/PPE sizing standards for military and firefighting; museum/
   heritage-science condition-monitoring literature specifically, beyond the
   general geodesy pointer in new-category #4; eyewear virtual try-on and
   phone-camera pupillary-distance measurement, which recurred in search
   snippets but was never directly pursued) should be run once search budget
   resets.
