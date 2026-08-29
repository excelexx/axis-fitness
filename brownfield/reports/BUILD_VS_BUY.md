# Build vs Buy

**Written:** 2026-08-28
**Status:** decision document. Every commercial dependency below carries price (if public),
privacy cost, lock-in, replaceability, and a **named trigger condition** for revisiting.
**Companion:** [`RECOMMENDED_STACK.md`](./RECOMMENDED_STACK.md) — what we select and what we
select it over.
**Siblings in this set:** [`BROWNFIELD_LEVERAGE_MAP.md`](./BROWNFIELD_LEVERAGE_MAP.md) ·
[`CAPABILITY_MATRIX.md`](./CAPABILITY_MATRIX.md) ·
[`LONGITUDINAL_MEASUREMENT.md`](./LONGITUDINAL_MEASUREMENT.md) ·
[`CAPTURE_FRICTION.md`](./CAPTURE_FRICTION.md) ·
[`LICENSE_AUDIT.md`](./LICENSE_AUDIT.md) ·
[`COMPETITOR_TECH_MAP.md`](./COMPETITOR_TECH_MAP.md) ·
[`BENCHMARKS.md`](./BENCHMARKS.md) ·
[`INTERFACE_SPEC.md`](./INTERFACE_SPEC.md)

> **The one-line answer.** Buy **documents and legal hours**, not software. Self-host **one
> thing** — a validation harness that never touches user data. Build **the schema, the
> measurement algebra, the registration architecture, the inference layer, and the refusal
> logic**, because those are the product. Adopt permissively-licensed models as *inputs* to
> that machinery, never as the machinery.

---

## 0. Why "buy" loses almost everywhere on this surface

Three structural facts, each independently sufficient, and all three hold.

**1. The monolithic option is foreclosed by licensing, not by technology.**
Every single-model "photo in, measurements out" system — Sapiens, the SMPL-derived HMR
family, DensePose — is non-commercial or SMPL-tainted
([`../licenses/LICENSE_AND_PATENT_AUDIT.md`](../licenses/LICENSE_AND_PATENT_AUDIT.md) §4). There is nothing to buy at that layer
at any price except a Meshcapade negotiation whose counterparty changed hands this year.

**2. The vendors with the best SDKs are the parties holding the patents.**
Bodygram, 3DLOOK, Styku and ZOZO are simultaneously the most integrable commercial options
and the assignees in [`../patents/FREEDOM_TO_OPERATE_SURVEY.md`](../patents/FREEDOM_TO_OPERATE_SURVEY.md). Licensing an SDK
buys patent peace and buys dependency on a direct competitor — and every one of them is a
cloud API, so it also spends the product's central architectural claim.

**3. Nobody sells what we actually need, because nobody measures it.**
The corpus's most saturated finding is an absence, converged from 8+ independent directions:
**no one publishes test-retest repeatability for any image-based body/face/depth method** —
not the CV literature, not the avatar literature, not NIST FRVT, and **not Canfield VISIA**,
the $100k clinical reference instrument
([`../expansion/MISSING_CATEGORIES_AND_SATURATION.md`](../expansion/MISSING_CATEGORIES_AND_SATURATION.md) §2.3). There is no number
to look up, at any friction level, at any price. The capability we would most like to buy
does not exist in the market to be bought.

---

## 1. The buy list, in full

Small, cheap, and disproportionately high-return. This is the entire list.

| # | What | Price | Why it wins on ROI | Trigger to skip |
|---|---|---|---|---|
| 1 | **ISO 20685-1:2018 and ISO 8559 / 8559-1** | A few hundred € each, ISO paywall | The exact tolerance table that defines our accuracy target is behind it. The corpus recovered only two indicative values through a third party (**≤4 mm** for body height, **≤9 mm** for head circumference) and flags the full table `UNVERIFIED`. iso.org, the ISO OBP, ANSI Webstore and iTeh all serve Cloudflare challenges to non-browser clients. | None. Buy them. |
| 2 | **ISO 7250-1:2017** | Few hundred € | The measurement-verb half of the UBERON-noun × ISO-verb bridge that *is* the measurand catalogue ([`../capabilities/compiler/MEASUREMENT_COMPILER.md`](../capabilities/compiler/MEASUREMENT_COMPILER.md) §7.2). | None. |
| 3 | **ISO 5725-2:2025 and BS ISO 21748** | Few hundred £ | The `r = 2.8·s_r` relation used throughout [`../capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md`](../capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md) is derived from the algebra, not read from the standard. If repeatability language ever appears in product copy or marketing, it must cite a standard rather than a blog post. | Skip only if we never use standards language publicly. |
| 4 | **A freedom-to-operate opinion** | Counsel hours (thousands, not tens of thousands) | Required before any funding round, any acquisition diligence, and any public accuracy claim. Top of the list, not close: full claim construction and continuation check on **Canfield US9996923B2** — specifically whether dense field-based registration that never enumerates a discrete feature avoids the predict-then-search limitation, literally and under the doctrine of equivalents. | None. This is not optional. |
| 5 | **EU MDR intended-purpose review by a regulatory consultant** | Consultant hours | The EU has **no equivalent of the FDA general-wellness safe harbour**. MDR Art. 2(1) covers "prediction and prognosis"; Rule 11 classifies software informing diagnostic or therapeutic decisions as Class IIa+, requiring a Notified Body. A feature set that is comfortably general wellness in the US can be Class IIa in the EU on identical functionality. **MDCG 2019-11 could not be fetched — the EC document server returned 403 to every route — so the corpus's analysis is explicitly `UNVERIFIED`.** Do not let an engineer decide this. | Skip only if we never launch in the EU. |
| 6 | **A BIPA/CUBI read by someone with a Westlaw seat** | Counsel hours | One question gates the entire "are my eye bags improving?" feature: **does a MediaPipe face-mesh landmark set constitute a "scan of face geometry" under BIPA?** Every primary statutory source returned 403/500/JS-gated to the research pass, so the corpus's analysis is flagged `[inference]` on statutory structure. | None if we ship any face feature. |
| 7 | **Physical reference cards** (ID-1 form factor, printed patch, optional two-marker curvature sheet) | Cents at volume | The single highest-leverage measurement fix in [`RECOMMENDED_STACK.md`](./RECOMMENDED_STACK.md) §6 and §8. It is COGS and shipping logistics, not software. | None. |
| 8 | **A small device fleet for the repeatability probe** | Low thousands | Everything downstream is an assertion until §5 runs, and the probe needs real phones across the Android capability distribution — which is itself unmeasured, since **no published statistic exists anywhere** for Camera2 `MANUAL_SENSOR`/`MANUAL_POST_PROCESSING`/RAW/hardware-level prevalence in the live population. | None. |
| 9 | **App-store policy review** (Apple App Review §1.4.1, Google Play negative-body-image and health policies) | Counsel or consultant hours | **Analysed nowhere in the corpus — a genuine hole.** These are contractual gates that bite *before* FDA does, and have rejected health-measurement apps for claims FDA would have tolerated. | None. |

**Total software purchased: zero.** That is the correct answer and it is arrived at by
evidence, not by ideology.

---

## 2. Wound photogrammetry — the decision the corpus flagged as blocking

The corpus flagged this as *"build-vs-buy/partner must be evaluated before writing new
lesion-segmentation CV"* (item #17 on the leverage map, §2.8, and
[`../expansion/ADJACENT_CLINICAL.md`](../expansion/ADJACENT_CLINICAL.md)). Resolving it.

### The five vendors, and what is actually available

| Vendor | Architecture | Published numbers | Regulatory reality | SDK / pricing |
|---|---|---|---|---|
| **eKare inSight** | **Cloud-only, confirmed by direct fetch of their own API page.** Integrations: Epic, Cerner, Medidata Rave | intra-rater ICC₁,₁ **0.997**, inter-rater ICC₂,₁ **0.998**, n=42 lesions `[paper]` PMID 36721378 | **Class I registration/listing only under FXN and FTY. Not 510(k)-cleared as a measurement device.** | None public. Sales-gated. |
| **Swift Skin & Wound** | iPhone + **HealX 1 cm in-frame reference marker** + FLIR One thermal. Cloud, architecturally near-certain | inter-rater ICC 0.98–1.00 (n=45); vs planimeter ICC 0.998 `[paper]` PLOS ONE 12(8):e0183139 | Sole 510(k) is **K251678 "Swift Ray 1" under QJF — autofluorescence, Class II. The measurement never needed clearance.** | None public. |
| **Tissue Analytics (Net Health)** | Phone, EHR-cloud | *"less than 5% error rate"* vs ruler `[vendor]`, no protocol, no n, no reference standard | Class I registration under FXN (2018-02-02); separately announced FDA Breakthrough Device Status | None public. |
| **ARANZ Silhouette** | **The one genuine partial counterexample.** SilhouetteMobile ships "offline imaging and charting"; SilhouetteConnect does assessment "while offline". Data still centralises on reconnect — offline-*capable*, not no-egress | Phantom study, 4 models × 3 raters × 5 repeats: Area bias **0.3%**, CV <1%; Perimeter bias **0.01%**, CV <1%; **Depth bias 4%, max error 12% (~1.7 mm)**; Volume bias −2.5%, CV 1.4% `[vendor study, directly fetched]`. Independently replicated in a 2024 DFU clinical study (<1% area/perimeter, <2% depth/volume) | **The only wound device with a real 510(k) as a wound measurement device: K070426 (2007).** Only four 510(k)s have *ever* been granted under FXN | None public. Sales-gated. |
| **imitoMeasure → WoundGenius** | **imitoMeasure is end-of-life, replaced by WoundGenius.** On-device vs cloud: **not determinable** for either | Legacy product only: ICC vs ImageJ 0.978 single / 0.989 averaged; ~5% error width/length, up to 10% surface area; CV <5% `[paper]` PMC8095078. Ruler comparator overestimates area **up to 40%** | Footer says "MDR & FDA Statement", no number, class or indication extractable — `UNVERIFIED`, not "CE marked" | None public. |

### Verdict: do not buy, do not partner, and do not write new lesion-segmentation CV either

**Do not buy.** Four independent reasons, each sufficient:

1. **There is nothing purchasable.** None of the five publishes an SDK price list; none
   disclosed a white-label programme on any page reachable without a sales contact. All five
   are enterprise/EHR sales-motion businesses, not developer-self-serve platforms. The
   realistic acquisition path is a partnership conversation, not an API key — a quarter of
   business-development time before a line of code.
2. **Four of five would break no-egress outright**, and ARANZ — the honourable exception —
   still centralises on reconnect, which is offline-capable, not no-egress. Do not flatten
   that distinction, but do not mistake it for a fit either.
3. **The patent cost is separate from and larger than the privacy cost.** ARANZ's
   **US10013527B2** and **US11923073B2** claim 1 both require transmission to a remote
   server, remote storage, and a web-based interface. Zero-egress puts us **categorically
   outside** two of five ARANZ claims read. Adopting a vendor architecture that centralises
   data moves us from categorically-outside to arguably-inside the entire server-limitation
   genus. Record this as a **second, independent** reason never to ship cloud sync.
4. **"FDA registered" is a two-vendor pattern of blurred language.** eKare and Swift both use
   registration language in marketing in a way a reader could take as clearance. **Read every
   "FDA registered" wound-tech claim as "listed", not "cleared", until a 510(k)/De Novo number
   is independently confirmed.** Do not cite either as evidence of clearance in our own
   materials.

**And do not write new lesion-segmentation CV.** The corpus's phrasing was
build-vs-buy; the honest third answer is *neither*. What is worth taking from this industry
is **protocol and statistical discipline**, which is free:

- Swift's **in-frame HealX marker at 20–30 cm, perpendicular** — the marker *is* the
  calibration. This is [`RECOMMENDED_STACK.md`](./RECOMMENDED_STACK.md) §6 arrived at independently by a shipped
  regulated product.
- Foltynski & Ladyzynski's **two-marker adaptive curvature calibration: 0.60% median relative
  error vs 2.65% for ARANZ SilhouetteMobile** on cylinders `[independent]` PMID 33000645.
  Two objects of known size beat a laser device on curved surfaces. Hold it in reserve; the
  second marker is real friction.
- **Depth/volume is the universal weak point** — ARANZ's own 4% bias / 12% max error on depth
  against <1% on area and perimeter, independently replicated. Confirmed twice, in the
  wound category specifically, reinforcing rather than merely repeating the corpus's broader
  finding that 2D and 2.5D metrics are more tractable than 3D. **Another reason the mesh
  stack loses.**
- **The eKare ICC lesson, which is the most transferable thing here.** Intra-rater ICC 0.997
  was computed over lesions spanning **0.2–23 cm²** — a 100× range of between-subject
  variance. ICC is a variance ratio; widening the cohort inflates it without changing the
  error. Inside that 0.998, the same paper detected a **significant device difference
  (p = 0.049)**. Never quote a borrowed ICC as evidence of longitudinal sensitivity, and
  never compute one as a headline.

**The unavoidable cost, stated honestly.** Every published repeatability number we would want
to borrow came from a cloud pipeline. **There is no published repeatability figure anywhere
for an on-device-only measurement pipeline.** No-egress therefore forfeits the entire
external evidence base, and we must generate our own numbers before making any claim. That is
a real, quantifiable cost of the architecture and it belongs in the architecture decision
record next to the benefits.

**Trigger conditions to revisit.** (a) We pursue a clinical or regulated wound/lesion
indication — then the 510(k) predicate matters and ARANZ's K070426 is the only real one in
the category. (b) We pursue a B2B/EHR channel, where Epic and Cerner integration is the
product and cloud is table stakes. (c) The Net Health medRxiv preprint (2026.01.22.26344407,
*"A Mobile AI-enhanced Platform for Standardized Wound Assessment"*) turns out to describe a
genuinely mobile-first, non-EHR-cloud-only platform — it was located but not read, and it
would be the first such thing found across two research passes.

---

## 3. Skin-analysis vendors — the conflict, adjudicated rather than fudged

The brief frames this as a direct conflict: mature proprietary capability versus our
no-egress commitment. **The conflict is less real than it looks, and it dissolves on the
evidence rather than on principle.**

### What the market actually sells

| Vendor | Claim | Architecture | Repeatability published? |
|---|---|---|---|
| Perfect Corp / YouCam | 15+ skin concerns from one selfie, MCP-native, 1,000 free credits (~$179 value); per-call tiers exist but were not extractable — **dollar figures UNVERIFIED**. Separately claims *"95% test-retest reliability"* with no disclosed protocol, interval, lighting control or device | Cloud | **No** (the 95% claim is unprotocolled and was not independently verifiable) |
| Haut.AI | 3M+ training images, *"98% accurate"*, 150 biomarkers, 94 algorithms. Ships a face-anonymising "Skin Atlas" preprocessing step | Cloud | **No.** *"98% accurate"* has no stated task, ground truth or CI — it is not a falsifiable number as written |
| Revieve | 200+ metrics, *"dermatologist-grade precision"*, 60M+ users | Cloud | **No** |
| Orbo AI | 200+ landmarks, 15–20 skin parameters | Cloud | **No** |

### The adjudication

**Not one of the four publishes a test-retest, ICC, or smallest-detectable-change number for
its own skin score — while all four explicitly sell "track your skin over time."** Four
independent vendors, same product category, same absence.

So the trade on offer is: **give up the one axis we can measurably win on, in exchange for
breadth of attributes that has never been shown to hold still.** That is not a hard call.
The proprietary capability is genuinely mature — at *breadth of attributes scored from a
single photo*, which is a **cross-sectional** property. It is not mature at longitudinal
repeatability, because none of them has shown it is. **The capability we would be buying is
not the capability we need.** The privacy conflict is real but it is the *second* reason,
not the first, and a product decision resting only on privacy would be weaker than the
evidence supports.

**Verdict: REJECT all four as components.** Perfect Corp remains the honest answer to
"BEST MONOLITHIC" for skin ([`../capabilities/skin/SKIN.md`](../capabilities/skin/SKIN.md) §4) — that slot names the best
*available* option, not a recommendation. Haut.AI's anonymisation step makes it the
least-bad fit if a business decision ever overrides this, and it would still ship face
imagery to a vendor cloud.

**The corollary is the strongest positioning statement in the corpus:** if we produce even a
modest, honestly-reported TEM/SDC for our on-device redness/texture pipeline, we are citing a
number **no incumbent in this sub-market publishes**.

**Trigger conditions to revisit.** (a) A vendor publishes a protocolled test-retest number
with a stated interval, lighting control and device — then the comparison becomes real and we
should benchmark against it. (b) We need cross-sectional attribute breadth for a
non-measurement feature (onboarding, education) where no trend is ever displayed — and even
then, prefer shipping less. (c) **SnapSleep's claim of entirely on-device, never-uploaded
processing is verified by an actual network audit** — it is currently sourced only from
marketing copy, and if true it is the only other consumer product claiming genuine on-device
longitudinal appearance analysis, which makes it the single most important product to verify
or refute.

### What we build instead, and it is small

The two additions the skin dossier identifies as genuinely necessary, both cheap:
an **ITA° calculation** (closed form, no new dependency, gives a skin-tone covariate to log
alongside redness so our own reliability claims can eventually be skin-tone-stratified), and
a **colour-calibration step** — the one piece the research shows is necessary and which is
**completely absent from the prototype today**. `src/analysis/face.ts` computes
`rednessIndex` with no calibration step at all, which means its bias **drifts** with ambient
light. That is the clearest Principle-1-fatal finding in the entire skin dossier, and it is
fixable with a protocol, not a vendor.

**A related build item worth naming:** never normalise a raw measurement into a percentile or
categorical score for display. Canfield's own reproducibility work found *"absolute scores
should be preferred over percentiles owing to their better precision"* — VISIA's
percentile-ranking output, which is how patients actually see it, is **less repeatable than
its raw underlying scores**. A display transformation can silently destroy the very
test-retest stability the raw number had.

---

## 4. Parametric body models — the licensing decision

### The received wisdom is stale

*"You need a Meshcapade commercial licence to ship any body model"* was true in 2024 and is
**false in 2026** ([`../capabilities/body/BODY.md`](../capabilities/body/BODY.md) §3.0.3). Three permissive parametric body
models now exist, each with a landmine.

| Model | Owner | Code | **Model/asset** | The landmine |
|---|---|---|---|---|
| **Anny** v0.6 (2026-08-06) | NAVER | Apache-2.0 | **CC0-1.0** (MakeHuman/MPFB2 assets) | The *optional* SMPL-X topology retarget is non-commercial. The README warns *"the free install may download non-commercial only assets when needed."* |
| **MHR** (pushed 2026-08-23) | Meta | Apache-2.0 | **Apache-2.0, no asset carve-out** | Trained on Meta's scan corpus, whose subject consents we cannot inspect |
| **SOMA / SOMA-X** (pushed 2026-08-27) | NVIDIA | Apache-2.0 | Apache-2.0 | Interop layer, NVIDIA Warp / server-GPU |

**Hard build rule if Anny is ever adopted:** pin `pip install anny` (minimal) or
`anny[examples]`, **never `anny[smpl]`**, and add a CI check that `noncommercial.zip` never
appears in the dependency tree.

### The decision: buy nothing, and adopt nothing in v1

**Do not license SMPL.** The prohibition is broader than most people realise: the model
licence prohibits *"the use of the Software to train methods/algorithms/neural networks/etc.
for commercial use of any kind"*, which contaminates essentially every HMR checkpoint
published before ~2025 regardless of an MIT badge at the repo root. There is a No
Distribution clause preventing vendoring into a repo, Docker image or app bundle. The licence
asserts **patent** rights as well as copyright, so "we reimplemented it from the paper" is
**not** a safe workaround. No price is published anywhere. And the counterparty risk is now
concrete rather than theoretical: **Meshcapade, the exclusive commercial sub-licensor, was
acquired by Epic Games in February 2026.** A licence negotiated with a 30-person Tübingen
startup is a different asset from one administered by Epic.

**Do not adopt Anny or MHR either — in v1.** Not on licensing, which is clean, but because
[`RECOMMENDED_STACK.md`](./RECOMMENDED_STACK.md) §0 deprioritises the mesh stack on the merits. Direct silhouette
regression beats mesh-then-measure by 2–5×; 87.2% of the question corpus is answerable in 2D
and only 1.7% needs true 3D; the graphics persona's geometry-validity criticism is
project-threatening and unowned, and the right response is to **not need it yet** rather than
to staff it. Adopting a permissive body model would import an unowned validity problem in
exchange for a capability the demand distribution says to deprioritise.

**Do not treat GHUM as a metric source at all.** It is the most convenient, most permissively
licensed 3D body prior available in the browser today, and **its own model card explicitly
lists "applications requiring metric accurate depth" as out of scope** `[vendor]`. The vendor
says do not trust its scale. We use it for addressing, registration and gating only. Also:
GHUM is not obtainable as a standalone asset in practice — the repo contains no download link
and no model LICENSE, access is by Google Form only, and a widely-repeated secondary claim
that it is Apache-2.0 almost certainly picked up the enclosing monorepo's licence rather than
the model's.

**If a body prior is ever needed, the order is settled.** **MHR first** — Apache-2.0 code
*and* model with no asset carve-out, a TorchScript deployment path needing neither the
codebase nor the full asset bundle, an anatomically decoupled skeleton (via ATLAS) that
separates bone geometry that does not change month to month from soft tissue that does, and
a commercially-licensed estimator that already speaks it (SAM 3D Body, SAM License, no
non-commercial restriction and no MAU threshold). **Anny second**, as the *interpretable
reporting layer* — its shape space is interpretable phenotype parameters rather than PCA
coefficients over a scan corpus, which is what a human can actually read, and it is
WHO-calibrated rather than inheriting a scan-corpus prior with a **172 cm** mean height
against a global 19-year-old estimate of 158.6 cm (F) / 170.8 cm (M). **SOMA-X converts
between them, so this is not a one-way door.**

**Standing rule for every model, forever:** record **code licence and weights licence as two
separate fields, and verify the weights licence at the download URL, not at the repo root.**
Two confirmed instances in one organisation: `naver/anny` is Apache-2.0 + CC0 while
`naver/anny-fit` is the NAVER Non-Commercial License covering *"models, model checkpoints,
and data"*. `NVlabs/GEM-X`'s README says "Apache 2.0 licensed — commercially usable" while
the Hugging Face **weights** are under the NVIDIA Open Model License Agreement — still
commercially usable, still a *different licence* that must be read before shipping.

**Trigger conditions to revisit.** (a) A repeatability number exists for our own pipeline
**and** it is worse than the 2D floor by enough to matter — then, and only then, evaluate MHR
+ SAM 3D Body as a **pose-and-coarse-shape initialiser, never as the measurement** (any waist
read straight off a 3DB mesh is shrunk toward the population mean by an unquantified amount).
(b) The 2.5D surface-normals workstream — display photometric stereo, near-field photometric
stereo, deflectometry, ISO 25178 areal texture parameters — proves out, which is the largest
*unclaimed* capability area in the corpus and needs surface normals, not a mesh. (c) SKEL's
biomechanically correct 46-DoF articulation becomes necessary, which is the one genuinely
painful thing on the kill list; then a single email to `ps-licensing@tue.mpg.de` establishes
the price of that option.

---

## 5. Self-host: exactly one thing

**The offline validation harness.** Python, on our machines, on consenting panel data, never
touching a user's device.

| Component | Licence | Job |
|---|---|---|
| `statsmodels`, `scipy`, `ruptures`, `MAPIE`, `pymannkendall` | BSD / MIT | Establish `s_w`; validate the in-repo TypeScript against a reference implementation as a **golden-file CI artefact**; produce the power curves |
| `py4dgeo` v1.2.0 (uploaded 2026-06-24) | MIT, no weights | Reference implementation of M3C2 / M3C2-EP / 4D-OBC / automatic stable-area registration. C++17 + Python ≥3.10, **no WASM build** |
| `trimesh`, `Open3D`, `libigl` (MPL-2.0 modules only) | MIT / MPL-2.0 | Semantics and validation oracles for the TS geometry primitives — never runtime dependencies |
| COLMAP + Open3D | BSD + MIT | Ground truth for benchmarking on-device candidates against something better than each other |
| `ANTsPy`, `elastix`/ITK | Apache-2.0 | Deformable registration reference; elastix additionally has a real WASM build (`@itk-wasm/elastix`) if it is ever wanted client-side |

**Explicitly not self-hosted:** any inference server touching user pixels. That would break
zero-egress just as thoroughly as a vendor cloud, and the "it's our server" distinction is
worth nothing under Washington MHMD, whose definition of *collect* includes "infer" and
"derive" and does not turn on topology at all.

**Killed from this list:** `pingouin` (GPL-3.0 — the only good Python ICC implementation and
unusable anywhere near shipped code; compute ICC from a `statsmodels` ANOVA instead) and
**Deformetrica** (`LICENSE.txt` is the INRIA Non-Commercial License, *"prohibits commercial
uses"*, **directly contradicting the MIT badge on its own GitLab page**; PyPI 4.3.0 last
uploaded 2020-08-25). CGAL is dual GPL-3.0/commercial with a Boost/GMP/Eigen dependency tree
nobody has WASM-ported, and is killed for the client on licence grounds regardless.

---

## 6. Build: the actual product

Ranked by leverage. None of this is purchasable.

| # | Build | Effort | Why nobody can sell it |
|---|---|---|---|
| 1 | **The schema** — `Target` UID, `Measurand` with datum/S-basis, `Scalar` as value+unit+uncertainty+provenance, UCUM units, `FREEZE`d `Protocol`, 5-valued `Verdict` | Days | Nothing in the prior art — VisProg, ViperGPT, CellProfiler-driven-by-an-LLM, any tool-calling API — has a concept of *the same physical target across time*. This is the longitudinal binding, and it is the missing primitive everywhere |
| 2 | **Capture-chain provenance and drift detection** | Days for the fields, weeks for the detection | The corpus's own proposed fix ("a step coinciding with a device change is a calibration event") is currently unimplementable because `Scan` records `confidence` and `lightDelta` and **no device, OS, app or weights identifier**. Add the fields *before there is history to migrate* |
| 3 | **The measurement algebra** — the 43-instruction ISA, especially `FIELD` (dense change map with a co-registered per-element uncertainty map) and `DETECTION_LIMIT` computable **before the second capture exists** | Months | Four unrelated fields (BSI/SIENA, M3C2/GCD, optimal image subtraction, DIC) independently concluded that segmenting twice and subtracting is the wrong operation. Nobody has assembled the result for consumer bodies |
| 4 | **The inference layer** (`src/domain/inference.ts`, ~400 lines) | Weeks | The JS ecosystem will not supply a single confidence interval, reliability index, trustworthy state-space filter, or installable changepoint detector. **There is no ICC implementation in JavaScript at all.** This is small, high-value, and exactly what a measurement product should own rather than rent |
| 5 | **The registration architecture** — per-user unbiased template, landmark-anchored patches, `LOCATE` split from `REACQUIRE` with a first-class `Lost` return | Weeks | Proven for rigid skulls in 1 mm isotropic MRI; **unproven for a deformable body observed by a free camera**, which is the core of the moat and therefore the first thing to prototype after the probe |
| 6 | **The repeatability probe** — ≥30 subjects × ≥5 within-session repeats × ≥2 same-day sessions with full repositioning | Weeks of calendar, days of code | No public dataset supports it (every one is single-session). The number that decides the product cannot be looked up, and **the clinical ceiling does not publish it either** — which converts our study from catching up into the first published number of its kind |
| 7 | **The refusal logic** and the compiler-level guardrails | Days, once §4 and §6 exist | *"A compiler that always emits a plan is a compiler that always produces a number, and a number always trends."* Refusal is the hardest thing to copy in a fortnight, because it requires having measured your own repeatability. `src/goals` and `src/screens` currently contain **zero** safety, screening or refusal logic |
| 8 | **The uncertainty-communication layer** | Days | An empirical question with published answers, not a taste question. `readout.ts:59-63` and `Readout.tsx:104` render a slope with no paired confidence qualifier, and `readout.ts:65-72` prints a point-estimate "reach target in ~N weeks" projection — **the exact pattern Kale/Kay/Hullman found biases users**. Adding means to uncertainty visualisations caused measurable biasing effects. Copy-level change, first |
| 9 | **The measurand catalogue** | Quarters | A few hundred rows mapping UBERON nouns to ISO measurement procedures. Genuinely the product's IP, and no amount of LLM cleverness substitutes for writing it carefully |

---

## 7. Absolutely do not build

| Never build | Why | Use instead |
|---|---|---|
| **A parametric body model** | Three permissive ones now exist (Anny CC0, MHR Apache-2.0, SOMA Apache-2.0) and we do not need one in v1 anyway | §4 |
| **A mesh-recovery network** | Mesh-then-measure is empirically **2–5× worse** than direct regression, and the shrinkage failure mode biases the *trend* toward zero rather than adding noise | Direct silhouette regression |
| **A segmentation foundation model** | SAM 2.1 is Apache-2.0 code **and** weights, 38.9 M params at tiny, point-promptable — which is literally the product's interaction | SAM 2.1-tiny + MediaPipe |
| **An inference runtime** | ONNX Runtime Web, MIT, healthiest release cadence in the sweep (1.29.0, 2026-08-24) | ORT Web, WASM-first |
| **Colour-science primitives** (ΔE00, gamut mapping, chromatic adaptation) | `colorjs.io` is built by the CSS Color 4 spec editors and is spec-grade, not a toy | `colorjs.io@0.7.1` |
| **Crypto primitives** | WebCrypto is in the platform. Thin wrappers are small enough to vendor and read fully, which for a no-egress product is the *correct* posture — smaller TCB, no transitive supply-chain surface | WebCrypto + a hand-written wrapper |
| **A BRISQUE/NIQE port** | The classical answer (Laplacian variance + exposure histogram + landmark-derived pose) is not merely adequate — shipping a second neural network to judge the first one's input is the wrong shape. Forty-year-old signal processing in microseconds | OpenCV.js primitives |
| **Face landmarking, hand landmarking, or pose estimation** | MediaPipe is Apache-2.0, first-party browser/iOS/Android, and the best-maintained thing in the sweep | MediaPipe Tasks |
| **A general CRDT sync layer** | The data model is append-only and single-writer. Reuse the encrypted export file as the sync payload, moved by AirDrop, cable, or the user's own cloud drive — no concurrent-edit merge semantics needed. And cloud sync carries the ARANZ patent cost (§2) | Encrypted export/import |
| **A monocular metric-depth model** | None was trained or evaluated on close-range human-body imagery; their metric estimate at arm's length is out-of-distribution extrapolation from scene-scale data, and **no depth model in the corpus publishes any repeatability number** | The in-frame card |
| **A dermatology training dataset** | And do not train on the public ones: HAM10000 CC-BY-NC-4.0; Fitzpatrick17k CC-BY-NC-**SA**-3.0 (ShareAlike on a dataset raises the unsettled question of whether weights are "adapted material" — **do not be the test case**); BodyM CC-BY-NC-4.0; AGORA/3DPW/SURREAL/AMASS explicitly prohibit training for commercial use; 3DBodyTex requires an institutional signature | ANSUR II (US Gov, public release) as a population prior; **SCIN** is the sole apparently-commercially-usable derm set found and its licence needs a full counsel read before any training run |
| **Our own vertex/crown hair-tracking feature as an MVP headline** | **No validated solo self-capture protocol for the vertex exists anywhere** in the clinical, commercial or academic literature — even the $10k+ clinical stereotactic rig pays a human to manually re-recreate hairstyle by eye. And the "40% of demand is hair" hypothesis does not survive: skin demand exceeds hair by 5–15× on market spend and ~8× on subreddit population | Ship the frontal-hairline / part-width metric first if hair ships at all; report relative/ordinal trend only, never absolute hairs/cm² or a Norwood stage |
| **A BDD/appearance-checking screener chosen by us** | The construct is not settled enough to guess a cutoff — population prevalence estimates diverge by an order of magnitude (1.7–3.2% classic surveys vs 17%, 95% CI 13–21%, in a 2024/25 meta-analysis) and the corpus deliberately preserves both | Defer to a clinician-reviewed follow-on task. Meanwhile apply the free mitigations: rate-limit to one capture per module per calendar day, no loss-framed streak counter, stricter defaults for self-reported younger users |

---

## 8. Every commercial dependency, scored

The complete list. It is short because the answer is "almost none".

| Dependency | Price | Privacy cost | Lock-in | Replaceability | Trigger to replace |
|---|---|---|---|---|---|
| **ISO / BSI standards** | Few hundred € each | None | None | n/a | Never |
| **Counsel (FTO, EU MDR, BIPA, app-store)** | Hours | None | None | Any firm | Never |
| **Reference cards (COGS)** | Cents | None | None | Any printer | Never |
| **Apache-2.0 / MIT models** (SAM 2.1, DINOv2, MediaPipe, Depth Anything V2 **Small only**) | Free | None — on-device | **None. Apache-2.0 and MIT are irrevocable by their own terms.** Once we ship under them, the grant cannot be withdrawn from the code we have | High — each is one component in a composed stack | Only on a measured win by a replacement on *our* task |
| **Chrome Prompt API** (Gemini Nano, `responseConstraint`) | Free, on-device | None | Chrome-only; a tier, never the load-bearing path | Falls back to WebLLM+XGrammar, then to `parser.ts` | Any observed non-determinism in plan output |
| ~~SMPL / Meshcapade~~ | Unpublished | n/a | Severe — model, training clause, patents, and a counterparty that changed hands in Feb 2026 | n/a | **Rejected.** Only SKEL's biomechanics would reopen it |
| ~~Cloud skin-analysis APIs~~ | Unpublished | **Total** — face imagery to a vendor cloud | Severe | n/a | **Rejected** on evidence first, privacy second (§3) |
| ~~Cloud body-scan SDKs~~ (Bodygram, 3DLOOK) | Unpublished | **Total** | Severe, plus a patent relationship with a competitor | n/a | **Rejected.** Neither publishes an accuracy figure at all |
| ~~Wound-photogrammetry SDKs~~ | **Not published by any of the five** | Total to near-total | Severe, plus the ARANZ server-limitation patent genus | n/a | **Rejected** (§2) |

### The licensing risk that is not about licence text

**The dominant risk is revocability and counterparty change.** `apple-amlr` (Apple Depth Pro)
is expressly **revocable**. The DINOv3 and SAM 3 licences carry termination-on-breach, and
SAM 3 adds termination if we ever file a patent claim against Meta — meaning **our own future
IP strategy could silently extinguish a licence we depend on**. Gated Hugging Face repos can
be un-gated, re-gated, or have terms revised between CI runs. And the industry trend over the
observable period is **away from permissive licensing**: DINOv2 moved *from* CC-BY-NC *to*
Apache-2.0, but DINOv3 and SAM 3 are both regressions from their predecessors' Apache-2.0.

**Standing practice:** pin versions, **vendor the licence text alongside the weights**, and
record the SHA and the licence accepted at the time. Our recommended composition is
longitudinally stable precisely because every component is irrevocably Apache-2.0 or MIT —
that is a deliberate architectural choice, and it is worth accepting some measurement-quality
cost to preserve it.

**One thing no licence gives us:** every licence on the ADOPT list disclaims warranties.
**There is no IP indemnity anywhere.** If a model's training data turns out to have been
unlawfully scraped, the liability is ours and Apache-2.0 gives us nothing. That is an
insurance question, not a licensing one, and nobody owns it.

---

## 9. The honest costs of these decisions

Written down so they are not rediscovered later as surprises.

1. **No-egress forfeits the entire external evidence base.** Every borrowable repeatability
   number came from a cloud pipeline. We generate our own or we claim nothing.
2. **No-egress means no population prior.** A hierarchical model would let a new user's `s_w`
   borrow strength from the population; there is no population. **Every Axis user pays a
   cold-start penalty of roughly one quarter of noisy captures that a cloud product would not
   pay.** The only mitigations are shipping literature-derived priors in the bundle and
   making the repeatability probe as frictionless as possible.
3. **Building the inference layer means owning its correctness.** Nobody has validated any JS
   statistics package against `statsmodels` to the decimal. The golden-file CI artefact in §5
   is not optional; a silent off-by-a-constant in variance estimation corrupts every
   uncertainty band the app ever shows.
4. **Declining the mesh stack means declining every 3D question.** 1.7% of the corpus needs
   true 3D and we will answer none of it. The 11% that is 2.5D — wrinkle depth, atrophic scar
   relief, plaque scaling, pore texture — needs surface normals and is the largest unclaimed
   area available; that is an opportunity, but it is not free.
5. **Holding single-modality RGB for patent distance costs us the clinical standard.**
   Cross-polarisation is what dermatology photography actually uses. We are trading a real
   image-quality gain for a patent position that **may already be gone in the US** via
   Canfield's US9996923B2. Make the trade explicitly, and get the opinion first.
6. **Buying nothing means shipping later.** Every rejected vendor was rejected for a
   defensible reason, and the aggregate effect is that the schedule is dominated by work only
   we can do. The mitigation is §6's ordering: the first four items are days, not quarters.
7. **Adherence is the binding constraint on all of it.** Under the honest reference class —
   unguided, no-clinician, no-compensation remote self-monitoring — **median retention is 5.5
   days across 8 studies and >100,000 participants** (Pratap et al. 2020). The D-study says a
   1 cm/month waist change needs n=39 over 38 days daily, or n=11 over 70 days weekly. **Most
   users will never reach the detection point.** The honest headline metric for the product
   is not accuracy; it is *how many usable captures a real user produces in 90 days* — a
   number we can measure ourselves in week one, and the only one on this page that no amount
   of buying can improve.
