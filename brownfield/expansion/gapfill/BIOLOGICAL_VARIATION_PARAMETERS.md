# Biological variation parameters for externally observable human measures

Capability area: `statistics` (gap-fill pass)
Author: brownfield gap-fill pass, targeted at the LOW-rated "biovar" risk named in
`expansion/MISSING_CATEGORIES_AND_SATURATION.md` §4 and §5.10 items 1–2.
Accessed / verified: **2026-08-28**, web search + fetch (not a browser session — see §0).

**Do not re-read this as a repeat of `capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md`
§3.1–3.4.** That dossier owns the *formula sheet* (TEM/CV/ICC/SEM/MDC/RC, RCV algebra) and
already has four biology numbers (circadian stature 19.3 mm, day-to-day body mass 0.53%/day,
menstrual weight +0.450 kg, abdominal girth from posture 32 mm). This dossier owns the
*parameters* — it does not re-derive the formulas, it feeds them. Every number below is
new versus the existing corpus unless explicitly marked "already established."

---

## 0. Access verification: does a biological-variation number exist to look up?

**No, for anthropometry — confirmed again, by a different route, this pass.**

- `biologicalvariation.eu` (the EFLM Biological Variation Database) fetched via WebFetch:
  the page loads a heading only, no browsable table content is retrievable without a real
  browser session (JS-rendered app). This is consistent with — not a resolution of — the
  prior two axes' HTTP 403. `UNVERIFIED`: nobody has gotten past the app shell yet. A next
  pass should try Playwright/a real browser tab, not WebFetch.
- Both the EFLM database and its predecessor, the **Westgard/Ricos Biological Variation
  Database** (357 analytes as of the 8th edition, compiled by Ricos et al., handed to EFLM
  in 2019) [vendor page, westgard.com, accessed 2026-08-28], are **clinical-chemistry
  databases of blood/urine analytes** — cholesterol, AST, creatinine, hormones. Targeted
  searches for `"body mass index"`, `"waist"`, `"body weight"` restricted to
  `site:eflm.eu` / `site:westgard.com` returned zero analyte-level hits. **This is a
  confirmed negative result, not an access failure**: the database's own reference list and
  update-essay pages describe its scope as laboratory measurands, and anthropometric
  measures are not indexed there under any name searched (also tried "diurnal variation",
  "day-to-day variability", "hydration effects on circumference" — same null result).
  [independent, triangulated across westgard.com essay pages and eflm.eu-restricted search,
  2026-08-28]
- **Conclusion, stated flatly:** there is no CV_I/CV_A pair for any anthropometric measure
  in the instrument built for exactly that purpose, because that instrument was never built
  for anthropometry. The numbers below come from a different literature — kinanthropometry
  (TEM), rehabilitation/volumetry (leg volume CV), dermatology (colorimeter ICC), and
  physiology (diurnal/cyclical case-series) — each of which reports *some* piece of the
  CV_I/CV_A/diurnal/cyclical puzzle for its own measure, but none of which reports the full
  EFLM-style quintuple (CV_I, CV_A, CV_G, RCV, index of individuality) for anything Axis
  measures. **The synthesis below is Axis's own construction from heterogeneous sources,
  not a lookup.** Treat every "derived RCV" cell as `[inference]`.

---

## 1. ANTHROPOMETRY

### 1.1 TEM, intra- and inter-observer, by site

**Direct numeric range located** (search-engine synthesis of a study using six trained
interviewers, ISAK-based protocol, 12 anthropometric indicators including mid-arm, waist,
and calf circumferences, n=8 volunteers): [paper, abstract/summary-level — the primary
source, *Int J Obes* 2011 (PMID 21483422 / DOI in `nature.com/articles/ijo201134`), could
not be fetched past its login gate this pass; numbers below are from a search-engine
synthesis of that paper and are flagged accordingly]

| | Skinfolds | Circumferences (neck, arm, waist, hip, calf) |
|---|---|---|
| **Intra-observer TEM** | 0.12–0.47 mm | **0.09–1.24 cm** |
| **Inter-observer TEM** | 0.13–0.97 mm | **0.18–1.01 cm** |
| **Intra-observer reliability** | 97.7% | 94.7% |

`UNVERIFIED` at the per-site level: the search summary gives a pooled range across all
circumference sites, not a waist-specific vs. calf-specific breakdown. The range itself
(0.09–1.24 cm intra-observer) is wide enough to be the finding: **skilled-measurer TEM for
a single circumference site can be over 13× larger than for another**, and Axis has no way
to know from this source alone which end of the range applies to waist versus calf.

**Corroborating point value, already in the corpus's own formula-sheet dossier**
(`capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md` §3.1.4): published 3D-scanner
duplicate-waist agreement of **0.7 ± 0.7 cm** — inside the 0.09–1.24 cm human-tester TEM
range, i.e. a phone-based scanner sits in the same error class as a trained human with a
tape, not below it. This is the correct way to read that dossier's number against this
one; neither supersedes the other.

### 1.2 ISAK's own acceptable-error targets — conflicting, and the conflict is unresolved

Two disjoint numbers recur across secondary sources, and neither is verified against the
ISAK manual itself (nobody on this project owns a copy):

- **≤5% intra-tester / ≤7.5% inter-tester %TEM** — repeatedly attributed to skinfolds
  specifically (Norton, Olds, Olive & Craig 2000, cited via multiple secondary summaries).
  [anecdotal, search-result summary, `UNVERIFIED` against primary text]
- **0.1 kg, 3 cm, 2 cm** for weight/stature/circumferences respectively — already flagged
  in the statistics dossier as suspiciously loose and **not to be used as a target**.

**This pass adds no resolution, only a third data point that makes the picture worse, not
better**: the 5%/7.5% figures, if applied to a ~85 cm waist, would license 4.25 cm
intra-tester and 6.4 cm inter-tester error — an order of magnitude looser than the 0.09–
1.24 cm TEM actually measured in §1.1. **The published "acceptable" bar and the published
"achieved" performance are not the same number by 3–10×, across two independent searches
now.** The honest reading: ISAK's acceptable-error criterion is a floor for admitting a
measurer to practice, not a ceiling on how well anthropometry can be done, and Axis should
anchor to §1.1's achieved TEM, never to the %TEM admission criterion.

### 1.3 New nuisance signals not in the existing biology table

**Eccentric-exercise-induced limb swelling — a confound the existing dossier does not
cover, and it matters directly for any hypertrophy-tracking goal:**

- Elbow-flexor **muscle volume** increased to **26.1 ± 4.3%** above baseline by day 4 after
  24 maximal eccentric contractions, returning to baseline by day 7–11. [paper,
  search-summary of an exercise-physiology inflammation study, n reported in source as a
  small resistance-untrained cohort] `[paper, abstract-level]`
- Upper-arm **circumference** increase of **>20 mm** at 4–5 days post-eccentric-exercise is
  independently reported by a second study using the same measurement (circumference, not
  volume). [paper, search-summary] A third comparison reports eccentric training producing
  **+5% circumference** versus other training types. [paper, search-summary]
- **Product consequence, stated bluntly:** a user doing a new resistance-training block will
  see their tracked arm/thigh circumference rise by 5–20+ mm over the first week from
  **inflammatory swelling, not muscle growth**, then partially recede — a transient bump of
  the same sign and 4–20× the magnitude of the monthly hypertrophy signal the product is
  trying to detect (§3.2 of the statistics dossier uses 0.25–0.5 cm/month for calf
  hypertrophy). Any trend line that does not know "did the user start a new training block
  this week" will read a false positive exactly when a real user is most likely to be
  paying attention and most likely to misinterpret the readout. This is a **named new
  confound for the compiler**, not present anywhere in the corpus's existing confound list
  (breath phase, posture, meal timing, menstrual cycle, scale drift).

**Postprandial waist increase — still unquantified.** The statistics dossier already found
"significantly increased" 30 min post-meal with no magnitude in the abstract, tagged
`UNVERIFIED`. This pass did not find a magnitude either, from a different search angle. This
gap survives two independent search attempts now — **treat "meal timing" as a known-real,
still-unquantified nuisance**, not a speculative one: something to bound experimentally in
Axis's own repeatability probe (§3.1.6 of the statistics dossier) rather than by literature
lookup, because the literature does not have the number.

---

## 2. DIURNAL

### 2.1 Stature and spinal disc height — verify and extend

Already established: **19.3 mm** circadian stature loss (Spine 1985 / Chronobiol Int 1984,
replicated, both n=8). This pass adds the **mechanism's own magnitude**:

- Cumulative **lumbar disc height loss**: **7.70–8.09 mm erect**, **7.29–7.52 mm supine**,
  summed across five lumbar discs, from a diurnal-MRI study. [paper, search-summary]. A
  second study reports disc-height loss of **−9.9% (anterior), −8.3% (middle), −10.4%
  (posterior)** relative to disc height, and a broader claim that **"diurnal changes may
  decrease spinal height up to almost 2 cm (~1% of total body height)"** — bracketing the
  established 19.3 mm figure from the mechanism side. [paper, search-summary] Consistent
  with, not contradicting, the existing corpus number: the disc-height loss alone (~7.7–
  8.1 mm) accounts for roughly 40% of the total observed 19.3 mm stature loss, with the
  remainder attributed elsewhere in the literature to sub-disc-level spinal creep, not
  separately re-derived here.
- **Product read:** this is a *mechanism* confirmation, not a new number to ship — it does
  not change the 19.3 mm figure the statistics dossier already treats as the stature floor.

### 2.2 Foot and lower-leg volume/circumference

| signal | magnitude | source |
|---|---|---|
| Lower-leg volume, standing profession, over a work day | **+1.8% (left) / +1.6% (right)**; mean +141 volume units, >50 VU increase in 46% of legs | Krijnen et al. 1998, *Skin Res Technol* [paper, search-summary] |
| Foot/ankle volume, 30 min motionless standing | **+51 ± 32 mL** post- vs pre-standing | paper, search-summary |
| Leg volume, prolonged sitting (2 h) | circumference increase significant, **greater in women than men**, magnitude not given in the summary | paper, search-summary, `UNVERIFIED` magnitude |
| Lower-leg circumference, 30 min standing + stretching | **5.6 mm reduction** from stretching (implies a comparable or larger standing-induced increase, not separately isolated) | paper, search-summary |
| **Ankle circumference, 3 h flight** | **+5 mm** (median) | paper, search-summary |
| **Calf circumference, 3 h flight** | **+5 mm (0.5 cm)** | paper, search-summary — note this duplicates the ankle figure numerically; `UNVERIFIED` whether these are the same or independently measured sites |
| Ankle circumference, long-haul flight, control (no compression) group | **+11%** | paper, search-summary |
| Leg volume, long-haul flight, non-graduated-sock group, 4 h | **+117.3 ± 25.8 mL (+5.2 ± 1.1%)** | paper, search-summary |

**Same-day device precision, independently useful as a CV_A anchor.** Optoelectronic leg
volumetry (perometer-class device), n=63, duplicate measurement within one minute:
**CV = 0.5% (leg), 0.7% (whole limb)** — this is the closest thing to a clean **analytical
CV** found anywhere in this pass for a circumference/volume-adjacent measure. Over a 3-week
retest interval the **within-individual CV rose to 1.3%** (ICC 0.99 both), and the excess
over the same-day figure (1.3% vs 0.5–0.7%) is attributable to day-time-of-measurement
variation — the same study derived a linear day-time correction term for exactly this
reason. [paper, *BMC Med Res Methodol* 2011, DOI 10.1186/1471-2288-11-138, PMC3198754,
n=63 hairdressers, search-summary + partial fetch] `[inference]`: treating the two CVs as
independent variance components, the **biological (diurnal + true within-subject) CV_I ≈
√(1.3² − 0.6²) ≈ 1.15%**, versus **CV_A ≈ 0.5–0.7%** for the device itself. This is the
single cleanest CV_I/CV_A decomposition this entire pass produced for any measure adjacent
to Axis's target list — but it is for **leg volume by optoelectronic scanner**, not for
tape/photo circumference, and should be treated as an upper bound on achievable precision,
not a value to plug in directly for Axis's own circumference pipeline.

**Foot length/volume "over the day and after load" as specifically asked for:** searches
returned volume magnitudes (above) but **no length-specific diurnal figure** distinct from
volume. `REPEATABILITY: no published data found` for diurnal *foot length* specifically
(as opposed to foot *volume*, which is covered above).

### 2.3 Periorbital puffiness — negative finding

Every source returned is qualitative ("puffiness is more pronounced in the morning," "may
improve as the day progresses," clinical-trial protocols scoring puffiness by expert visual
grading of before/after photos). **No study was found that reports a quantitative diurnal
magnitude (mm, volume, or a validated instrument's index) for periorbital puffiness.**
`REPEATABILITY: no published data found`. `MAGNITUDE: no published data found`. This is one
of the cleaner "true gaps" the brief asked to surface: a face-relevant, camera-visible,
subjectively obvious diurnal signal with **zero located quantitative literature**, in
contrast to hand/finger swelling and neck circumference, which do have numbers (below). If
Axis ever ships an under-eye metric, its diurnal noise floor will have to be measured
in-house; the literature will not supply it.

### 2.4 Hand and finger circumference/volume

- **Nocturnal hand swelling, healthy volunteers, prospective study:** mean hand volume
  **decreased 2.7% morning→afternoon**, **decreased a further 1.6% afternoon→evening**, then
  **increased 4.3% overnight** (evening→next morning). Net effect: hand volume is smallest
  in the evening and largest first thing in the morning, the **opposite phase** from the
  popular "fingers are biggest in the evening" framing that several consumer sources
  repeated in this pass's search results. [paper, *J Hand Surg* 2019, PMID 30853063,
  search-summary; primary fetch blocked by a cookie wall both via PubMed and Europe PMC,
  `UNVERIFIED` at the full-text level, but the 2.7% / 1.6% / 4.3% figures are specific
  enough, and internally consistent (2.7+1.6 ≈ 4.3), to trust as `[paper, high-confidence
  summary]`.]
- **Consumer/jewelry-industry sources** (not peer-reviewed, included because they are the
  only source offering a linear-dimension figure rather than a volume figure) converge on
  **~1–3 mm of finger diameter swing** between daily minimum and maximum, roughly half a US
  ring size. `[anecdotal]` — do not treat as a citable magnitude, but it is directionally
  consistent with the 4.3% volume figure once converted (a 4.3% volume change on a
  cylindrical finger implies ≈1.4% diameter change, i.e. ~0.2–0.3 mm on a 17 mm finger,
  smaller than the anecdotal 1–3 mm — **the two sources disagree by roughly 5–10×**, and
  this discrepancy is preserved here rather than resolved).

---

## 3. FLUID

### 3.1 Menstrual cycle water retention — extends the existing corpus figure

Already established (statistics dossier, from Kanellakis 2023): **+0.450 kg** body weight
during menses vs. first week; ECW −0.474 kg, TBW −0.585 L, FFM −0.802 kg across the first
quarter; **mid-upper-arm circumference −0.25 cm**. This pass adds:

- **Popular-science / clinical-summary range**: "most women retain **0.5–2 kg** of fluid in
  the late luteal phase," resolving within 1–2 days of period onset. `[anecdotal]` — wider
  than, and not sourced with the same rigor as, the Kanellakis 0.450 kg figure. Preserved
  as contradicting evidence per the brief's instruction, not adjudicated: the 0.450 kg
  BIA-measured figure should be treated as the trustworthy one, and the "0.5–2 kg" range as
  an upper bound on subjective/anecdotal reporting, not a measured quantity.
- **A controlled BIA study reports luteal-phase ECW of 14.1 ± 1.5 kg** against a TBW of
  30.8 ± 2.3 kg, **with no significant difference from other cycle phases** in that
  particular dataset. [paper, search-summary] This directly **contradicts** the Kanellakis
  finding of a significant ECW *decrease* in the first quarter — two BIA studies, opposite
  directions, neither retracted here per the brief's "keep contradicting evidence" rule.
  **Read together: the menstrual-cycle fluid effect on body water is real in aggregate
  literature but its sign and magnitude are not settled between studies**, which is itself
  the finding — Axis should treat cycle-phase as a covariate to *regress out empirically
  per-user* (as the statistics dossier already recommends) rather than one to correct with
  a fixed population offset, because the population-level offset is contested.

### 3.2 Sodium and carbohydrate loading — new to the corpus

- **Glycogen-bound water:** each gram of glycogen binds **3.21 ± 0.57 g of water**
  [paper, cited via search-summary from a nutritional-rehabilitation study], consistent
  with a commonly cited **3–4 g water/g glycogen** range from broader nutrition-science
  summaries `[anecdotal-adjacent, but converging with the paper figure]`.
- **Practical magnitude:** a trained athlete carrying 300–800 g of muscle glycogen carries
  **up to ~2.4 kg of associated water**; a 500 g carbohydrate load can move scale weight by
  roughly **4–6 lb (1.8–2.7 kg)** over 24–72 h. `[anecdotal/inference, converted from the
  glycogen-water ratio, not independently measured as a whole-body weight delta in the
  sources found]`
- **72-hour carbohydrate loading, BIS-measured:** **intracellular water increased**,
  **extracellular water did not change significantly** [paper, *J Appl Physiol* 2016,
  search-summary]. This is a useful qualifier: the glycogen-water effect is an
  intracellular, not extracellular, phenomenon, which matters if Axis ever tries to
  attribute a circumference change to "water" via any compartment-specific method (BIA-
  adjacent sensors are out of scope for Axis's camera-only product, but the distinction
  matters for interpreting published nuisance numbers correctly).
- **Sodium loading:** raises extracellular fluid via osmotic retention; **no magnitude in
  kg/L/cm was located this pass** beyond the qualitative mechanism and one unrelated study
  on glycosaminoglycan-structure patients. `MAGNITUDE: no published data found` for healthy-
  population sodium-loading fluid retention specifically (as opposed to the well-known
  clinical-edema literature in renal/cardiac patients, which is a different population and
  was not searched here as out of scope).

### 3.3 Overnight rostral fluid shift — extends the existing 41.7→42.3 cm figure with a population spread that matters more than the mean

The existing corpus has one CHF figure (41.7 ± 3.2 → 42.3 ± 3.1 cm, p=0.03, **≈0.6 cm**).
This pass adds three more populations from the same literature, and they **do not agree**:

| population | neck circumference, evening → morning | Δ |
|---|---|---|
| OSA patients | 41.5 ± 0.8 → 42.6 ± 0.7 cm | **+1.1 cm** |
| Non-OSA controls | 38.6 ± 0.6 → 40.2 ± 0.6 cm | **+1.6 cm** |
| CHF patients (already established) | 41.7 ± 3.2 → 42.3 ± 3.1 cm | +0.6 cm |
| Stroke patients | — | **+0.20 cm, SD 1.71 cm**, p=0.07 (not significant) |

**The stroke row is the important one, not the OSA row.** A mean shift of 0.20 cm against a
between-subject SD of 1.71 cm means the *population spread in fluid-shift magnitude* is
**8.5× the population mean** — for this population, "overnight rostral fluid shift" is not
a reliable per-person signal at all, even though it is a real and repeatedly documented
group-level phenomenon in OSA and CHF cohorts. **This is a direct illustration of exactly
the ICC-inflation trap the statistics dossier warns about in §3.1.2**: a real, mechanistically
well-understood physiological effect can still be statistically undetectable in a given
individual if between-subject variance in the *effect itself* swamps the mean. Axis should
not assume "the literature found X cm on average" transfers to "your neck will move X cm
tonight" — the stroke data show it might not move measurably at all, or might move several
times the population mean, for a given person.

### 3.4 Post-exercise and post-flight oedema — see §1.3 and §2.2

Covered above under anthropometry (exercise) and diurnal (flight). Not re-listed here to
avoid double-counting; cross-reference only.

---

## 4. SKIN

### 4.1 Erythema and melanin index — the clinical noise floor is largely undocumented as a number, which is itself the finding

This is the most disappointing search of the whole pass, stated plainly: **despite Mexameter,
DermaSpectrometer, and Chromameter being 20–30-year-old, extremely widely used clinical
instruments, no search this pass surfaced a published day-to-day (as opposed to same-visit
duplicate, or instrument-vs-instrument) coefficient of variation for erythema index or
melanin index on a fixed skin site over multiple days.** What was found instead:

- **Chromameter CR-300, same-session and 1-week test–retest**, n=30, healthy skin:
  **ICC(L*) = 0.999, ICC(a*) = 0.973, ICC(b*) = 0.892** at a 1-week interval. [paper,
  search-summary] Per the statistics dossier's own §3.1.2 warning, **these ICCs cannot be
  converted into a %CV or an s_w without the between-subject SD**, which was not reported
  in the summary retrieved. `UNVERIFIED` for the underlying CV.
- **Bruise-colour tristimulus reliability**: median overall colour difference between two
  Chromameter readings, **ΔE_ab = 0.34 (range 0.01–1.28)**, no significant paired
  difference. [paper, search-summary] This is a same-session duplicate, not a day-to-day
  figure, and ΔE is a different unit than erythema/melanin index, but it is the single most
  concrete *number* (as opposed to correlation coefficient) located for any tristimulus skin
  instrument this pass.
- **Antera 3D vs. Mexameter MX-18 vs. Colorimeter CL-400**, n=30, UVB-erythema model:
  "repeatability of Mexameter and Colorimeter values were **lower** than Antera 3D for all
  parameters" — a **relative ranking, with no absolute repeatability figure for any of the
  three** located in the retrieved summary. [paper, search-summary]
- **Dermacatch vs. Mexameter**, >18,000 measurements: "Dermacatch showed **significantly
  higher reproducibility** than Mexameter" for erythema — again a ranking, not a number.
  [paper, search-summary]

**Verdict, stated the way the brief demands:** `REPEATABILITY: no published day-to-day CV
found for Mexameter, DermaSpectrometer, or Chromameter erythema/melanin index`, across five
independent search angles in this pass. The clinical instruments that VISIA is meant to be
compared against — the ones one level closer to ground truth than VISIA itself — have the
**same undocumented-repeatability problem** the corpus's original saturation audit found for
VISIA. This is not a gap specific to consumer/camera-based redness metrics; **it appears to
be a gap in the entire dermatological colorimetry field**, one level deeper than the corpus
previously established. That is a stronger and more surprising finding than "VISIA doesn't
publish repeatability" alone, and it should be read as corroborating rather than
superseding that earlier finding.

### 4.2 Acne lesion count — day-to-day variability, and the vehicle-response distribution

- **Same-rater test–retest reliability of total lesion counts: 0.81–0.97** (correlation/
  reliability estimates, exact statistic type not specified in the summary). [paper, PMID
  8859284, search-summary]
- **Inter-rater reliability**: total inflammatory lesion count r = 0.871; **Leeds technique
  kappa = 0.381**; **global assessment kappa = 0.312**; overall cross-rater reliability
  ≈0.61. [paper, same source] **The counting method matters enormously more than the
  measurement**: a simple total count is far more reproducible across observers than a
  qualitative grading scale, which is a direct argument for Axis preferring "count" over
  "grade" wherever the compiler has the choice — this generalizes the corpus's existing
  "measurement algebra generalises, segmentation doesn't" finding to the *counting-vs-
  grading* axis specifically.
- **Vehicle/placebo-arm response, extending the corpus's existing "up to 51.2%" headline
  with the fuller distribution:**

  | trial / review | vehicle-arm inflammatory-lesion reduction |
  |---|---|
  | Two phase III RCTs, n=2,817 (already established) | up to **51.2%** |
  | Benzoyl-peroxide systematic review, average across trials | **27.8%** |
  | Separate contribution analysis | vehicle **23 ± 5.0%**, drug **42 ± 7.1%**; vehicle is **55 ± 15% of drug effect** (range 35–82%) |

  **Read together, not just at the headline maximum:** vehicle response is not a single
  number, it is a distribution centred somewhere in the 20–30% range with a documented tail
  above 50%. **For a product that wants to tell a user "your acne treatment is working,"
  this is the single most important number in this entire report**: an untreated (vehicle-
  equivalent) trajectory can plausibly show a 25–50% lesion-count drop on its own, which
  must be netted out — via either an untreated comparison period or a much larger
  minimum-detectable-effect threshold — before Axis attributes improvement to an
  intervention. This is a direct, quantified instance of the corpus's "regression to the
  mean" caution (§5.4-adjacent material in the saturation audit), now with real numbers
  attached.

---

## 5. HAIR

### 5.1 Daily shedding — order-of-magnitude only

- **Normal daily shedding: 50–100 hairs/day**, corresponding to **10–15% of scalp hair**
  being in telogen at any time (a second source gives 5–10% telogen fraction — internally
  the two "normal telogen fraction" figures already disagree by a factor of ~2, preserved
  per the brief's rule). [anecdotal/clinical-summary, not a peer-reviewed reproducibility
  study] `REPEATABILITY: no published day-to-day CV found for hair-shed count` — every
  source found states a range for the *normal population mean*, not the *within-subject
  day-to-day variability* the brief specifically asked for. This is a clean instance of a
  measure with an established central tendency and **no located variance estimate at all.**
- **Telogen effluvium, for calibration of what "abnormal" looks like:** up to **70% of
  anagen hairs** can be shifted into telogen after a triggering stressor, versus the normal
  ~15% telogen fraction — a ~4–5× multiplier, which at least bounds the abnormal end even
  though the normal-range day-to-day SD is unknown.

### 5.2 Seasonal (telogen) shedding

**Qualitative only.** Multiple dermatology-adjacent sources agree shedding is **elevated in
autumn, to a lesser extent in spring**, attributed to photoperiod-linked hormonal change.
**No study located this pass quantifies the seasonal amplitude** (e.g., "+X% telogen hairs
in October vs. April"). `MAGNITUDE: no published data found`. This is a second clean
"named-but-unquantified" finding alongside periorbital puffiness (§2.3).

### 5.3 Phototrichogram reproducibility

- **Automatic (image-analysis) hair-count deviation from ground truth: 12 ± 2%**; manual
  correction of the automatic count improves this to **7 ± 1%** deviation from truth.
  [paper, search-summary — note this is an **accuracy** figure (vs. ground truth), not a
  **repeatability** figure (same site, two sessions); the brief's rule to keep these
  distinct is directly relevant here and is being honored: do not read 7–12% as a
  test-retest CV.]
- **Inter-operator reliability: kappa = 0.746** ("substantial agreement"), for whatever
  categorical judgment that study's kappa was computed over (not specified in the summary
  as count-level agreement). [paper, search-summary]
- **Total hair density comparison**: phototrichogram significantly **underestimates** total
  density relative to a reference method (181 vs. 237 hairs/cm², a **−24% bias**), with
  **no significant difference specifically for non-vellus hair density** between methods.
  [paper, search-summary] This is a **stable bias** in Axis's own Principle 1 sense — large
  in magnitude (24%) but, if truly stable across time for a fixed method and site, survivable
  for longitudinal tracking. Whether it is in fact stable (vs. varying with hair length,
  lighting, or shave-recency) was not established by any source in this pass.
- `REPEATABILITY: no published test-retest CV found` for phototrichogram hair count on a
  fixed, marked scalp site over repeated days — the literature answers "how accurate is a
  single reading" and "how much do two operators agree," not "how much does the same site
  vary session to session," which is the number the brief actually asked for and the number
  Axis actually needs.

---

## 6. The master table

Format: measure | CV_I (biological) | CV_A (analytical/device) | diurnal amplitude | cycle
amplitude | source | derived RCV. **`—` means no number located; `mixed` means contradicting
sources are preserved above and no single number should be trusted.** Derived RCV uses the
corpus's own formula, `RCV₉₅ = 2.77 × √(CV_I² + CV_A²)` expressed as a % or absolute unit
matching the row (from `capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md` §3.1.3,
re-used here, not re-derived).

| Measure | CV_I | CV_A | Diurnal amplitude | Cycle/other amplitude | Source | Derived RCV₉₅ |
|---|---|---|---|---|---|---|
| Waist circumference (posture) | — | — | up to **32 mm** from diaphragm contraction alone (established) | — | Nutrients 2021, PMC7922384 | n/a — this is a controllable nuisance, not a stochastic CV; RCV formula does not apply |
| Waist/general circumference, skilled human tester | **0.09–1.24 cm TEM** (site-pooled, intra) | 0.18–1.01 cm TEM (inter, ≈ CV_A proxy if a second tester stands in for a device) | — | — | search-summary of Int J Obes 2011 study, §1.1 | **RCV₉₅ ≈ 2.77 × √(1.24² + 1.01²) ≈ 4.4 cm** at the *worst* end of the range; **≈2.77 × √(0.09² + 0.18²) ≈ 0.56 cm** at the *best* end — an 8× spread depending which site/tester pair you land on `[inference]` |
| Leg volume, optoelectronic scanner | **≈1.15%** (derived, §2.2) | **0.5–0.7%** | contributes to the CV_I above (day-time term) | — | BMC Med Res Methodol 2011, PMC3198754 | **RCV₉₅ ≈ 2.77 × √(1.15² + 0.6²) ≈ 3.6%** of leg volume |
| Ankle circumference, flight-induced | — | — | **+5 mm / 3 h; +11% long-haul** (population mean, not a stochastic CV) | — | search-summary, §2.2 | n/a — situational nuisance, not background noise |
| Neck circumference, overnight rostral shift | between-subject SD **1.71 cm** vs. mean shift **0.20 cm** (stroke cohort) | — | **0.2–1.6 cm** depending on population (§3.3) | — | multiple OSA/CHF/stroke studies | population-dependent; **not usable as a single RCV** — see §3.3 discussion |
| Hand volume | — | — | **4.3% overnight rebound; −2.7%/−1.6% through the day** | — | PMID 30853063 | **RCV₉₅ ≈ 2.77 × 4.3% ≈ 11.9%** if the diurnal swing is (wrongly) treated as the only variance source — an upper bound, not a true RCV, because CV_A is unknown |
| Mid-upper-arm circumference, menstrual cycle | — | — | — | **−0.25 cm** across cycle Q1 (established) | Kanellakis 2023 | n/a — deterministic-ish covariate per corpus recommendation, not treated as noise |
| Arm circumference, post-eccentric-exercise | — | — | — | **+5% to >20 mm at day 4–5** (situational, not cyclical) | search-summary, §1.3 | n/a — confound to detect and gate, not to average into a noise budget |
| Body weight, menstrual cycle | — | — | — | **+0.450 kg** (established); contradicted by a second study finding **no significant ECW change** (§3.1) | mixed — Kanellakis 2023 vs. second BIA study | mixed, no single RCV defensible |
| Body weight, day-to-day (established) | **0.53%/day** | — | — | — | *Renal Failure* 2023, PMC10653631 | RCV₉₅ (already computable from the existing dossier) ≈ 2.77 × 0.53% × √2 ≈ 2.1% ≈ 1.6 kg on 75 kg |
| Waist, postprandial | — | — | "significant," magnitude unpublished | — | *Eur Spine J* 2011 (established, `UNVERIFIED`) | cannot compute — magnitude missing |
| Erythema/melanin index (Mexameter/DermaSpectrometer/Chromameter) | **no published day-to-day CV found** | **no published day-to-day CV found** | — | — | §4.1, five null search angles | **cannot compute — this is the headline negative finding of §4** |
| Acne inflammatory lesion count, same rater | reliability 0.81–0.97 (not a CV) | — | — | vehicle-arm response **23–51%** | PMID 8859284; multiple RCTs | RCV not meaningfully computable from a reliability coefficient alone without the underlying count SD; **the vehicle-response range functions as Axis's real MCID floor** — see §4.2 |
| Scalp hair shed count, daily | **no published day-to-day CV found** | — | seasonal: qualitatively elevated in autumn, **no magnitude published** | — | §5.1–5.2 | cannot compute |
| Phototrichogram hair count | **no published test-retest CV found** | accuracy vs. truth: 7–12% (not a CV) | — | — | §5.3 | cannot compute |
| Stature (established, extended) | s_w = **0.19–0.23 cm/day residual** (established) | — | **19.3 mm** trough-to-peak (established); mechanistically **7.7–8.1 mm** is disc height (new, §2.1) | — | multiple, established + this pass | already computable in the statistics dossier |

**Reading the table as a whole:** of the 15 rows, **4 have a usable CV_I/CV_A pair or a
directly derivable RCV** (leg volume, TEM-based circumference at either end of its range,
day-to-day body weight, and stature — three of those four were already substantially in the
corpus). **6 rows are genuine `no published data found`** (erythema/melanin index CV, acne
lesion count day-to-day CV independent of rater reliability, hair shedding day-to-day CV,
seasonal shedding magnitude, phototrichogram test-retest CV, postprandial waist magnitude).
**5 rows are situational/deterministic nuisances** (flight-induced ankle swelling,
exercise-induced arm swelling, menstrual arm/weight covariates, diaphragm posture, rostral
neck shift) that the product should model as *known events with population-level or
per-user-calibrated offsets*, not as background stochastic noise to fold into an RCV.

---

## 7. The punchline the product needs

**Smallest change believable from a single pair of observations, and observations needed
to beat biology — per measure, using the numbers actually found in this pass:**

| Measure | Single-pair MDC₉₅ / RCV₉₅ | Observations to average, to halve it | Observations to beat the *diurnal* signal specifically |
|---|---|---|---|
| Waist circumference (best-case TEM) | **0.56 cm** | 4 (§3.1.3 of stats dossier: `s_w/√k`) | n/a — diurnal waist magnitude for meal/posture is a *protocol* fix (breath-hold, time pin), not an averaging problem; §1.3's 32 mm posture confound is 57× the best-case MDC and cannot be averaged away, only controlled |
| Waist circumference (worst-case TEM) | **4.4 cm** | 4 gets you to 2.2 cm — still 4× the best-case single-shot number | same caveat |
| Leg/limb volume | **3.6%** (derived) | 4 gets you to 1.8% | the diurnal day-time term is a **known linear function of clock time** per the source study — a **time-of-day correction, not more captures**, is the correct fix, and it is cheaper than averaging |
| Neck circumference (rostral shift, non-stroke populations) | 0.6–1.6 cm population mean, but **SD comparable to or exceeding the mean in at least one population (stroke, SD 1.71 cm vs mean 0.20 cm)** | **cannot be resolved by repeat sampling of one person if their true individual effect is near zero** — this is a case where "beat biology" may be structurally impossible for a sub-population, not just expensive | n/a |
| Body weight | **≈1.6 kg** (2-obs RCV) | 4 gets you to 0.8 kg | the 0.53%/day figure is already a *pooled* day-to-day figure inclusive of diurnal — no separate diurnal-only correction is available from this source |
| Erythema/melanin index | **cannot state a number** — the entire calculation is blocked at CV_I/CV_A | n/a | n/a — **Axis would have to run its own repeatability probe (already planned, §3.1.6 of stats dossier) before it could ever claim a skin-redness trend is real; the clinical literature will not hand this number over** |
| Acne lesion count | **no MDC computable; use the vehicle-response range (23–51%) as the de facto floor** — any observed reduction below ~25% is statistically indistinguishable from a documented no-treatment trajectory | n/a — this is not an averaging problem, it is a **study-design problem**: Axis needs a within-user untreated baseline period, not more captures of the same regimen | n/a |
| Hair shed count | **cannot state a number** | n/a | n/a — same structural gap as erythema index |

**Stated as bluntly as the brief asks for:**

1. **For the two measures the product most wants to nail — skin redness and acne — there is
   no biological-variation number anywhere in the published literature, clinical-instrument
   included.** Axis's planned in-house repeatability probe (statistics dossier §3.1.6) is
   not an optional refinement for these two measures; it is the *only* source of a CV_I that
   will ever exist for them. This is a stronger claim than "nobody publishes it for VISIA" —
   it now reads as "nobody publishes it for any clinical instrument in this class," which
   changes the framing from "we can't match VISIA's undisclosed number" to "no product in
   this space, consumer or clinical, has ever shipped a validated repeatability figure for
   this signal."
2. **For acne specifically, the correct product mechanism is not a tighter measurement, it
   is a study design.** A 23–51% lesion-count drop is expected from *no intervention at
   all*. No amount of averaging repeat photographs fixes this — the fix is a within-user
   controlled comparison (an untreated period, or a randomized-per-region design), which is
   a UX/protocol decision, not a CV problem, and it generalizes the corpus's existing
   "measure the change directly, don't difference two measurements" convergence finding into
   a concrete, numeric acne-specific instance.
3. **For the fluid/diurnal measures where a number does exist (leg volume, neck
   circumference), the fix is a time-of-day correction, not more samples** — exactly the
   product-level conclusion the statistics dossier already reached for stature and waist
   from different evidence, now independently corroborated from a third and fourth measure.
4. **The neck-circumference stroke data is a caution against overgeneralizing any of these
   numbers naively**: a well-documented, mechanistically real, group-significant effect
   (rostral fluid shift) can still be a coin flip at the individual level if between-subject
   variance in the effect's *magnitude* is large relative to its mean. Every "diurnal
   amplitude" figure in this report is a population mean; Axis should treat all of them as
   priors to be updated per-user from the repeatability probe, never as constants to
   subtract.

---

## 8. What remains unknown — the honest list, per the brief's instruction

- Postprandial waist-circumference magnitude (mechanism confirmed real, size unpublished —
  two independent searches, two passes of this programme).
- Sodium-loading fluid-retention magnitude in a healthy (non-renal, non-cardiac) population.
- Diurnal *foot length* specifically, as distinct from foot *volume* (volume is covered;
  length is not).
- Any quantitative periorbital-puffiness diurnal amplitude, by any instrument.
- Any day-to-day CV (as opposed to accuracy-vs.-truth or inter-operator kappa) for
  phototrichogram hair counts on a fixed site.
- Any day-to-day CV for scalp hair-shed count, and any quantitative (not just directional)
  seasonal telogen-shedding amplitude.
- Any day-to-day CV for Mexameter, DermaSpectrometer, or Chromameter erythema or melanin
  index — the single most consequential gap in this report, given the product's skin
  ambitions.
- Whether the menstrual-cycle extracellular-water effect is a real population-level
  decrease (Kanellakis 2023) or non-significant (the second BIA study found here) —
  contradictory as of this pass, unresolved.
- Per-site (as opposed to pooled-range) TEM for waist specifically vs. calf specifically vs.
  neck specifically, from a primary source rather than a search-engine summary of one.
- Whether `biologicalvariation.eu` contains anything usable once actually reached with a
  real browser session — still unconfirmed after three access attempts across two passes
  of this programme (this pass's WebFetch attempt loaded only a heading). **This specific
  next action — a real browser session against that URL — remains the single highest-value
  unexecuted step in the whole statistics/biovar surface**, exactly as the prior audit
  flagged it, and this pass did not close it.
