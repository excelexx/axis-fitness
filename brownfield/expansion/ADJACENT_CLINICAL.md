# ADJACENT CLINICAL AND MEDICAL FIELDS AS A TECHNOLOGY MINE

**Axis:** `clinical` — expansion wave, brownfield research.
**Date of research:** 2026-08-28. All version/licence/regulatory facts re-verified on the live web during this pass unless explicitly flagged otherwise.
**Scope:** what adjacent clinical fields have already solved about *repeatedly measuring the same physical target on the same human body over weeks-to-months*, what error they actually achieve, what they consider the smallest believable change, and what transfers to an uncalibrated consumer phone with no egress.

---

## 0. HOW TO READ THIS DOCUMENT

Every quantitative claim carries a provenance tag. **Do not strip these tags when quoting downstream.**

| Tag | Meaning |
|---|---|
| `[paper]` | Number read out of the primary peer-reviewed source (abstract or full text) during this pass. |
| `[paper-2nd]` | Number reported in a secondary summary of a primary source; primary not opened. Treat as a lead, not a fact. |
| `[vendor]` | Manufacturer's own claim, under the manufacturer's own protocol. |
| `[independent]` | Third party with no commercial stake tested a named commercial product. |
| `[regulatory]` | Read from FDA/openFDA/official registry data. |
| `[repo]` | Read from the repository/API on the date above. |
| `[inference]` | My reasoning, not anyone's published result. |
| `[anecdotal]` | Practitioner/blog assertion. |

**Two separate licence fields are tracked throughout: CODE licence and MODEL-WEIGHTS licence.** They are different fields and are the most common trap in this domain.

Where a field has published accuracy but no repeatability, this document says **"REPEATABILITY: no published data found"**. It never substitutes accuracy for repeatability.

---

## 1. THE HEADLINE OUTPUT: BIOLOGICAL AND MEASUREMENT NOISE FLOORS

This is the table that determines what the product can honestly claim. **No amount of better computer vision beats the biological rows.**

### 1.1 Biological noise floor (what the body does to itself between captures)

| Body region / property | Biological fluctuation | Driver | Source |
|---|---|---|---|
| **Stature / spine length** | up to **~17 mm over 24 h** in adults | Intervertebral disc fluid loss under gravity | `[paper]` cited within Meijer et al. 2024, *Radiat Oncol* 19:452, PMC11580553 |
| **Spine length, paediatric** | median **~1 mm** morning→afternoon on CBCT, p<0.001, "substantial variation between patients" | Same | `[paper]` Meijer 2024, PMC11580553 |
| **Stature, acute exercise** | **4.59 ± 1.48 mm** loss after 30 min treadmill run; 5.51 mm shallow-water; 2.92 mm deep-water | Axial loading | `[paper]` Dowzer, Reilly & Cable 1998, *Br J Sports Med*, PMC1756062 |
| **Residual limb volume (amputee)** | **up to ±11 % diurnal**, once the limb has stabilised | Fluid transfer | `[paper]` Walters et al. 2024, *PLOS ONE* 19(12):e0313542, PMC11611122 (citing ref 3) |
| **Arm volume (lymphoedematous limb)** | median **+3.0 % intraday** (06:00–09:00 vs 14:00–18:00) | Dependent oedema | `[paper]` filarial lymphoedema cohort, PMC6795459 |
| **Neck circumference, overnight** | **41.7 ± 3.2 cm evening → 42.3 ± 3.1 cm morning** (+0.6 cm, p = 0.03), 15/23 patients increased | Rostral fluid shift on lying supine | `[paper]` Carlisle et al. 2017, PMC5256151 |
| **Periorbital / eyelid soft tissue** | **no published diurnal repeatability data found** — but rostral fluid shift is the same mechanism as the neck row above, and eyelid skin is the thinnest on the body | — | `[inference]` |
| **Residual limb, post-amputation trajectory** | **17–35 % volume loss** over the stabilisation period | Atrophy + resolution of surgical oedema | `[paper]` Walters 2024, PMC11611122 (citing ref 5) |

**Implication for the compiler.** For limb girth/volume and for anything periorbital, *time of day is a larger effect than any plausible algorithmic improvement*. The capture protocol must either (a) pin time-of-day, or (b) model it, or (c) refuse to answer. Lymphoedema clinics chose (a) — the standard instruction is "always measure in the morning" `[paper-2nd]`.

### 1.2 Measurement noise floor by method (what the best instruments achieve)

| Method / region | Repeatability statistic | Source & tag |
|---|---|---|
| **Perometry (optoelectronic limb volumetry)** — the lymphoedema gold standard | CV **0.4 %** in controlled tests, **0.6 %** on live subjects; SD 0.4–1.0 %; ICC 0.99; **SEM% 1.1–1.7 %**, **SRD% (smallest real difference) 3.1–4.6 %** | `[paper-2nd]` from perometry protocol/reliability literature (PMC4695859 and the Perometer validation lineage). **This is the key number: the gold standard cannot see a 3 % change.** |
| Perometry vs water displacement | r = 0.97, **±7 % limits of agreement**; absolute differences 6.1 % (normal arms) to 6.8 % (lymphoedematous arms) | `[paper-2nd]` Perometer validation (PMID 9215977 lineage) |
| Perometry protocol sensitivity | a **30° limb misalignment → +2.6 %** calculated volume | `[paper-2nd]` |
| **Circumference/truncated-cone arm volume, intra-rater** | **MDC 3.37–7.57 % segmental (2.7–14.6 mL); 2.39 % (42.9 mL) whole arm**. 25 women, 11 perimeters at 4 cm intervals from distal wrist crease, two measurements 15 min apart | `[paper]` Tánori-Tapia et al. 2020, *Healthcare* 8(3):285, PMC7551255 |
| **Circumference methods vs water displacement (validity)** | fixed-height and segmental centimetric methods and a 3D body-scanner avatar (IGOODI) all **< 2 % error**; IGOODI **< 1 %**; optoelectronic plethysmography **−16 %** (failed) | `[paper]` Farina et al. 2024, *Bioengineering* 11:382, PMC11048605 |
| **Portable 3D scanner, leg volume, test–retest** | bias **±1 %**, limits of agreement **3–5 %**; better than water displacement on both | `[paper]` Ashby et al. 2023, PMC10674972 |
| **Smartphone photogrammetry (Polycam, Luma), residual limb volume** | ICC and Pearson ≥ 0.9; **repeatability coefficient 58.0 mL (Polycam)**; **Meshroom failed (RC 790 mL)** vs Artec EVA structured-light reference | `[independent]` Walters et al. 2024, *PLOS ONE* 19(12):e0313542, PMC11611122 |
| **Water submersion (limb)** | margin of error **~2.7 %+** | `[paper]` cited in Walters 2024 (ref 8) |
| **Wound area, phone app with fiducial marker (Swift)** | inter-rater ICC **0.98 / 0.97 / 1.00** (length/width/area), 45 patient wounds; ICC **0.998 [0.996–0.999]** vs digital planimeter on 15 phantoms | `[paper]` Wang et al. 2017, *PLOS ONE* 12(8):e0183139 |
| **Wound area, phone app with depth (eKare inSight)** | intra-rater **ICC₁,₁ = 0.997**; inter-rater iPhone 13 mini **ICC₂,₁ = 0.998**; 42 lesions, 0.2–23 cm² (mean 4.33 ± 5.44 cm²) | `[paper]` Swerdlow, Lo & Armstrong 2024, *Adv Wound Care*, PMID 36721378 |
| **Wound area on a CURVED surface — commercial laser device** | **SilhouetteMobile (ARANZ): median relative error 2.65 %, SD of relative differences 6.45 %** on 9.4 cm and 6.2 cm cylinders | `[independent]` Foltynski & Ladyzynski 2022, PMID 33000645 |
| Same test, plain digital planimetry | median RE 2.23 %, SD 2.51 % | `[independent]` same |
| Same test, **two-marker adaptive calibration** | median RE **0.60 %**, SD **0.87 %**, mean RD 0.082 % (no systematic error) | `[independent]` same |
| **Wound morphology, stereophotogrammetry + SOM refinement** | accuracy 2 %, precision 1.2 % (linear); 1.7 % / 1.3 % (area & volume) | `[paper]` Mamone et al. 2020, PMC7198047 |
| **Digital planimetry on templates (AutoCAD)** | mean relative error **0.30 ± 0.31 %** (range 0.004–1.25 %) | `[paper]` Dolibog et al. 2023, PMC10485759 |
| **3D stereophotogrammetry, periocular landmarks (VECTRA M3, the studio gold standard)** | intra-device MAD ≈ 0.1 unit, REM ≈ 0.68 %, **TEM ≈ 1.43 %**; **worst variables are palpebral-fissure ones (~4–6 %)** | `[paper]` Fan et al. 2022, *Front Med*, PMC8962622. Exact per-variable table values should be re-read before quotation — the extraction was partially garbled. |
| **VECTRA H1 (handheld) vs M3 (static)** | error within and between systems **≤ 2 mm**; inter-rater MAE < 0.39 mm; ICCs > 0.900 | `[paper-2nd]` Vectra validation review, PMC9318949 |
| **Cephalometric landmark identification** | horizontal/vertical error **0.18–1.67 mm**; automated 3D MRE **1.03 ± 1.29 mm**; ICC > 0.9 for 86 % of intra-observer assessments | `[paper-2nd]` PMC7828192, PMC3476034 lineage |
| **Intraoral-scan superimposition on palatal rugae vs CBCT voxel registration** | mean 2D mismatch **0.02–0.13 mm** on incisors and cuspids after 4 months of tooth movement | `[paper]` Mordente et al. 2026, PMC12972235 |
| **Dental Monitoring (phone photos) vs iTero intraoral scanner, in-vivo, ~18 months** | marginal mean difference **−0.031 to +0.011 mm**, SD 0.026–0.087 mm, average range −0.29 to +0.27 mm across T2–T10; all inside the ABO ±0.5 mm band | `[vendor-hosted]` Homsi et al., UIC thesis white paper hosted by Dental Monitoring SAS, acknowledging DM funding support. **Caveat below (§7.2).** |
| **MRD1 (upper-lid margin-reflex distance)** | repeatability ICC: autorefractometer image **0.960**, manual ruler **0.903**, digital photography **0.843**. Automated-vs-manual ICC 0.934–0.971, bias **0.09–0.15 mm** | `[paper-2nd]` PMID 34738206; JMIR mHealth 2021 e32444 |
| **Smartphone ruler-tool blepharoptosis measurement** | no significant difference vs traditional ruler, ICC > 0.95 | `[paper-2nd]` |
| **Smartphone goniometry (PhysioMaster), shoulder** | intra-rater ICC ≥ 0.944, inter-rater ICC ≥ 0.742, criterion validity ICC ≥ 0.944 except abduction/ER | `[paper]` PMC13006017 |
| **Same app, hip/knee/ankle** | **poor criterion validity vs goniometer for hip and knee**, but moderate–good inter-method reliability | `[paper]` PMC12987158 — the classic "reliable but not valid" split |
| **Markerless pose estimation, hip/knee ROM** | ICC 0.74–0.93, r 0.85–0.99 | `[paper]` PMC11783685 |
| **Anthropometry, ISAK-accredited human** | Level 1: **7.5 % TEM skinfolds, 1.5 % all other measures**; Level 2/3: **5.0 % / 1.0 %**. Reported practice: intra-evaluator 1.15 %, inter-evaluator 2.34 % on skinfolds | `[paper-2nd]` ISAK standards; PMC/scielo TEM literature |
| **DXA (densitometry), any site** | Facility must compute **its own** RMS-SD from 30 patients × 2 scans (or 15 × 3); **LSC = 2.77 × RMS-SD** at 95 % confidence | `[paper]` ISCD position + EJNMMI DXA practice guideline 2024, PMC11732917 |
| **FDG-PET SUVmax (as an example QIBA claim)** | within-subject CV **10–12 %**; **a measured increase of ≥ 39 % indicates true change at 95 % confidence** | `[paper-2nd]` QIBA FDG-PET/CT Profile, PMID 31909700 |
| **RECIST 1.1 (oncology response)** | thresholds are **−30 % for partial response, +20 % for progression**, chosen to sit outside measurement variability; inter-observer variability remains a live concern with no standardised way to quantify it | `[paper]` Smesseim et al. 2026, *Insights Imaging* 17:504161, PMC13319625 |
| **PASI (psoriasis severity), image-based** | intra-rater ICC **0.877**, MAD **2.2 points**; inter-rater **CV 36.9** (PGA 29.3); **inexperienced raters ICC 0.04** | `[paper-2nd]` Fink et al. 2018 *JEADV*; Advances in Clin Exp Med 2017 |
| **Skin colour** | colorimetry is highly precise in person; **Monk Skin Tone scale repeatable in person but photography-based assessment varied by lighting**; dermoscopic image-extracted colour correlated **poorly** with colorimeter | `[paper]` Weir et al. 2025, PMC12749783 |
| **Perceptual colour thresholds (dentistry, CIEDE2000)** | 50:50 % perceptibility **ΔE₀₀ ≈ 1.2 / 0.7 / 0.6** and acceptability **≈ 2.2 / 1.6 / 1.4** for light / medium / dark specimens | `[paper]` Ismail, Ghinea, Herrera, Tashkandi & Paravina 2023, PMID 37076298 |
| **Corneal diameter (white-to-white) as an intrinsic scale** | pooled mean **11.84 mm, SD 0.79 mm, n = 296,887 eyes / 218,344 individuals**; instrument-to-instrument spread up to **1.45 mm** (Catalys SD-OCT 11.40 vs Revo 80 12.85; Pentacam lowest at 11.61) | `[paper]` Healy & Stephan 2026, *Int J Legal Med* 140(3):1529–1546, PMC13161299, CC BY |
| **Horizontal palpebral fissure as an intrinsic scale** | pooled mean **27.4 mm, SD 3.2 mm, n = 5,871 eyes** — four different definitions in use | same |
| **Perspective mismatch tolerance for face superimposition** | **≤ 1 % difference in facial height** (tr′–m′, mean 179 mm) is the accepted tolerance; halved to **±0.5 % per region** when registered at mid-face; ≈ **0.9 mm max misalignment** | `[paper]` Healy & Stephan 2023, *Int J Legal Med* 137(6):1767–1776, PMC10567890 |
| **"Selfie effect"** | photo at 12 in vs 5 ft, bizygomatic width held constant: **nasal base +30 % (M) / +29 % (F); nasal tip +7 %** | `[paper]` Ward, Ward, Fried & Paskhover 2018, *JAMA Facial Plast Surg*, PMID 29494735 |
| **Surface-guided radiotherapy (AlignRT/IDENTIFY)** | "sub-millimetre and sub-degree"; clinical setup endpoints **1 mm translation / 1° rotation** | `[vendor]` visionrt.com + `[paper]` PMC10604452, PMC11005961 |

### 1.3 Reading of the table

1. **The best instrument in the world for limb volume cannot see a 3 % change** (perometry SRD 3.1–4.6 %), and the limb itself moves ±11 % over a day. Anyone promising "is my swelling down?" on a phone must state a threshold above ~5 % or be lying `[inference]`.
2. **Wound area from a phone with a fiducial marker is a solved problem on flat wounds** (ICC 0.997–0.998) and **an unsolved problem on curved ones** (2.65 % median error, 6.45 % SD for the market-leading laser device). Curvature, not the camera, is the error source `[independent]`.
3. **Periorbital is the worst region even for a $50k studio system.** VECTRA M3's largest measurement errors are on palpebral-fissure variables (~4–6 %). "Are my eye bags improving?" is the single hardest of the product's four example questions, not the easiest `[paper]`.
4. **ICC is nearly worthless for us.** eKare's ICC 0.997 was measured on wounds spanning 0.2–23 cm² — a 100× range of between-subject variance. ICC = between-subject variance / (between + error). Widen the cohort and ICC rises without the error changing. **The transferable statistics are SEM, SDD/MDC, repeatability coefficient, TEM and LSC — never ICC alone** `[inference, grounded in COSMIN/GRRAS practice]`.

---

## 2. FIELD-BY-FIELD DOSSIERS

### 2.1 WOUND AND BURN CARE — the closest existing analogue to the whole product

This field does exactly our problem: measure an arbitrary region on a body, repeatedly, over weeks, from a phone. It is also where the **regulatory** surprise lives (§5).

**Products and their evidence:**

| Product | Vendor | Capture | Published repeatability | Notes |
|---|---|---|---|---|
| **eKare inSight** | eKare Inc. | iPhone/iPad, originally with Structure Sensor depth; now bare iPhone 12/13 | intra ICC₁,₁ 0.997, inter ICC₂,₁ 0.998, n=42 lesions `[paper]` PMID 36721378 | Cross-device equivalence tested (iPhone 12 vs 13 mini vs iPad+Structure). No sig. difference iPhone 12 vs iPad (p=0.78); **marginal difference iPhone 13 mini vs iPad (p=0.049)** — i.e. even they see a device effect. |
| **Swift Skin and Wound** | Swift Medical | iPhone + **HealX 1 cm reference marker in frame** + FLIR One thermal | inter-rater ICC 0.98–1.00 (n=45 wounds); vs planimeter ICC 0.998 `[paper]` PLOS ONE 12(8):e0183139 | Protocol: **20–30 cm, perpendicular**. The marker is the calibration. |
| **Silhouette / SilhouetteStar** | ARANZ Medical | Structured laser + camera | Vendor: superior to acetate tracing `[vendor]`. **Independent: median RE 2.65 %, SD 6.45 % on curved surfaces** `[independent]` PMID 33000645 | The only wound device with a real 510(k) as a wound measurement device (K070426). |
| **Tissue Analytics** | Net Health | Phone | **REPEATABILITY: no published independent data found this pass** | Listed to FDA under Class I product code FXN `[regulatory]`. |
| **imitoMeasure** | imito AG | Phone | ICC agreement with ImageJ "substantial", exceptionally high for small wounds; better than manual tracing on Bland–Altman across all sizes `[paper]` Sharun et al. 2025, PMC12425540 (rabbit model, 291 wounds) | Exact ICC values not extracted; re-read before quoting. |
| **WoundVision** | WoundVision LLC | Long-wave IR + visible | 510(k) K131596 `[regulatory]`. **REPEATABILITY: no published data found.** | |
| **PictZar** | Advanced Planimetric Services | Software only | 510(k) K130165 `[regulatory]` | Software-only clearance exists as a precedent. |

**The transferable techniques:**

- **Fiducial-in-frame calibration.** Swift's HealX marker and Foltynski's two 1-D markers are the same idea. The two-marker variant is the important one: markers placed *above and below* the ROI let you solve for local surface curvature and recover **0.60 % error where a commercial laser device gives 2.65 %** `[independent]`. **This beats depth hardware with a printed sticker.**
- **Size-normalised healing rate.** "Rate of wound margin advance" and "percentage area reduction over 4 weeks" are used as endpoints precisely because absolute area change is confounded by initial size `[paper]` Bull et al. 2023, PMC10333027. **Directly transferable: report perimeter-normalised rate, not raw delta.**
- **Within-patient controlled trial design.** Bull et al. use the patient as their own control to escape cohort heterogeneity `[paper]`. This is exactly the longitudinal-self-reference structure our product already has.
- **3D Slicer as the free processing spine.** See §4.

**Field's own noise floor:** the wound literature does not publish an SDD for area. It publishes ICC. That is a gap in *their* work, not evidence of precision `[inference]`.

---

### 2.2 LYMPHOEDEMA / OEDEMA VOLUMETRY — the field that owns "has the swelling gone down"

This is the richest source of *effect sizes that matter*, and the field is unusually honest about its own limits.

- **Diagnostic bands:** mild 5–20 % inter-limb volume difference, moderate 20–40 %, severe > 40 % `[paper]` Farina 2024, PMC11048605. **These are the clinically-defined step sizes.** A consumer app claiming to resolve 2 % is claiming an order of magnitude below the clinical category width.
- **Truncated-cone circumference method** (circumferences at fixed intervals, volume of stacked frusta) achieves **< 2 % error vs water displacement** and has an **intra-rater MDC of 2.39 % whole-arm / 3.37–7.57 % segmental** `[paper]` PMC11048605, PMC7551255. **A 1-D measurement chain beats 3-D reconstruction here**, and the arithmetic is trivial — a strong argument against reaching for a mesh.
- **Bioimpedance spectroscopy (L-Dex, ImpediMed SOZO)** is an entirely non-imaging modality for the same question. It has an extensive FDA clearance history (K080825 L-Dex U400 2008 → K172122/K180126/K190529 SOZO → K253224 MySOZO 6.0.1.2, Jan 2026) `[regulatory]`. Normative-range choice materially changes classification `[paper]` Ward et al. 2024, PMC11589188. **Not implementable on a phone — record as the modality we structurally cannot match, and therefore as the thing we must not claim to replace.**
- **Contralateral limb as internal control** is the field's foundational trick: report *inter-limb difference*, not absolute volume. This cancels systemic hydration, scale error, and operator drift in one step `[paper]` throughout the lymphoedema literature. **Highest-value single import in this document (see §6, Composition C2).**

---

### 2.3 DERMATOLOGY FOLLOW-UP

- **3D total body photography (VECTRA WB360, Canfield)** is the current apex: whole-body mesh + automated lesion detection + attached dermatoscope, enabling per-lesion comparison across visits `[paper]` scoping review, PMC12710984 (2025). **REPEATABILITY of lesion-level measurements: no pooled published figure found this pass** — the review reports clinical utility, not measurement error.
- **Lesion matching across visits is an explicitly unsolved research problem**, not a solved product feature. The 2026 state of the art paper opens by listing "low accuracy for finding correct lesion pairs across scans, sensitivity to noisy lesion detection, and lack of large-scale datasets with annotated lesion pairs" as open challenges `[paper]` Huang et al. 2026, PMID 41650794. Their method: map both textured meshes to a **template mesh**, define signals on the template domain, and solve a flow field — i.e. **template-mediated correspondence, exactly the FreeSurfer/computational-anatomy pattern (§2.7)**.
- **Earlier TBP matching (Korotkov et al. 2019, PMID 30004894)** used successive rigid transforms on 3D point clouds plus non-rigid coordinate-plane deformations in ROIs, with progressive graph-based outlier rejection. Classical, no learning, and the outlier rejection is the load-bearing part `[paper]`.
- **Skin tone / colour:** dermoscopic image-extracted colour values correlate **poorly** with colorimeter ground truth; Monk Skin Tone assessment from photographs varies with lighting `[paper]` Weir 2025, PMC12749783. **Do not derive a colour metric from an uncalibrated phone image without an in-frame colour reference.**
- **Erythema index / melanin index / Individual Typology Angle (ITA°)** are the standard objective quantities (Delfin SkinColorCatch, Mexameter, tristimulus colorimeters) `[paper]` PMC13180473. ITA° is also the standard covariate in the pulse-oximetry bias literature `[paper]` PMC13002348 — meaning **there is now a large, well-instrumented, non-dermatology literature on measuring skin tone reproducibly**, which is a source we would otherwise miss.
- **PASI, the field's flagship longitudinal score, has an inter-rater CV of ~37 %** and collapses entirely with untrained raters (ICC 0.04) `[paper-2nd]`. This is both a warning (published clinical comparators are weak) and an opportunity (an automated metric with SDD < 2 PASI points would beat human dermatologists).

---

### 2.4 PLASTIC / COSMETIC SURGERY AND CRANIOFACIAL

- **VECTRA family (Canfield):** M3 static (gold standard), H1/H2 handheld. H1-vs-M3 error ≤ 2 mm; inter-rater MAE < 0.39 mm; ICCs > 0.900 `[paper-2nd]` PMC9318949. H2 periocular validation gives intra-device TEM ≈ 1.43 %, REM ≈ 0.68 %, with **palpebral-fissure variables the worst (~4–6 %)** `[paper]` PMC8962622.
- **Infraorbital filler volumetry (the "eye bags" analogue).** Honig et al. 2024 (*Aesthet Surg J*, PMC11635449) used VECTRA M3 to track undereye volume over 90 days, defining the ROI geometrically: **width = medial-to-lateral canthus; height = 5 mm above and below the tear trough / lid–cheek junction; peak curvature at mid-pupil**; and they measured in **three gaze positions (open frontal, closed, upward)** because the region deforms. Result: HA volume maintenance 70–81 % at 30 days, 50–70 % at 90 days `[paper]`. **The ROI definition and the multi-gaze protocol are directly liftable into our goal compiler as the canonical periorbital protocol.** They explicitly rejected US and CT as "inconsistent and imprecise" for small volumes in this region.
- **Facial swelling after third molar surgery** is a whole sub-literature of "measure a soft-tissue volume change on a face, repeatedly, with a scanner". Barone et al. 2024 (PMC11575084) built a **fully automated 3D Slicer pipeline**: anonymise → standardise orientation to Frankfurt + midsagittal planes → segment soft tissue → **automated surface registration of follow-up scans** → ROI → colormap → linear (mm) and volumetric (mm³) quantification. Both extensions are on GitHub under **MIT** (§4). Their reported longitudinal deltas are in the thousands of mm³ (≈ 5.6 cm³ at T0–T1) `[paper]`.
- **Standardised clinical photography** is the field's protocol layer. **REPEATABILITY of the protocol itself: no quantitative study found this pass.** The nearest quantitative statement is the forensic ±1 % facial-height perspective tolerance (§2.6).

---

### 2.5 ORTHODONTICS / CRANIOFACIAL — the best "phone-based longitudinal product" precedent

**Dental Monitoring (DM, Dental Monitoring SAS)** is the single closest commercial precedent to our product: weekly patient-captured smartphone photos → deep-learning reconstruction → longitudinal 3D tracking against a baseline intraoral scan.

- **Numbers (vendor-hosted, UIC thesis, DM-acknowledged funding):** 24 patients, ~18 months, DM-reconstructed STL vs iTero Element STL, best-fit aligned in Geomagic Control X. Marginal mean differences **−0.031 to +0.011 mm**, SD 0.026–0.087 mm, ranges −0.29 to +0.27 mm at T2–T10; deviations grow with time and plateau at T8 without crossing the ABO ±0.5 mm clinical-significance band `[vendor-hosted]`.
- **Critical caveat, and it applies to us directly.** The metric is "global deviation after **best-fit alignment**". A best-fit alignment absorbs any rigid or uniform-scale error into the transform. It therefore cannot detect a systematic scale drift, and it is not a per-tooth displacement error. **Our product will be tempted to report exactly this statistic and it would be a lie of the same shape** `[inference]`.
- **The independent literature is weaker than the vendor paper:** the Angle Orthodontist pilot (Moylan et al. 2019) used equivalence bounds of **±0.5 mm** for intercanine/intermolar width and concluded no clinically significant differences `[paper-2nd]` PMC8111833; Morris et al. 2019 (*AJODO* 156(3):420-428) compared photo vs video capture mode `[paper-2nd]`.
- **Superimposition on a provably-stable substructure.** Orthodontics solved "how do I register two scans of a thing that is changing?" by registering on the parts that are *known not to change*: **anterior cranial base** for cephalometrics, **third palatal rugae + palatine raphe** for maxillary models. Validated against CBCT voxel-based registration: **mean 2D mismatch 0.02–0.13 mm** after 4 months of incisor retraction `[paper]` Mordente et al. 2026, PMC12972235. **This is the single most transferable registration idea in the document (§6, C5).**
- **Landmark error is the floor, not the algorithm.** Cephalometric landmark identification error is 0.18–1.67 mm depending on landmark, and specific landmarks (Nasion, Sella, Basion, Porion, point A, ANS, Pogonion, Gnathion, Menton, frontozygomatic sutures, incisors) are the reliable ones `[paper-2nd]`. **Orthodontics maintains a published per-landmark reliability ranking. We should maintain one per body landmark.**

---

### 2.6 OPHTHALMOLOGY / OCULOPLASTICS — and the biggest single import: the cornea as a ruler

- **MRD1/MRD2 repeatability** by method: autorefractometer-image ICC 0.960 > manual ruler 0.903 > **digital photography 0.843** `[paper-2nd]`. Automated-vs-manual bias 0.09–0.15 mm `[paper-2nd]`. Smartphone + built-in markup tools vs ruler: no significant difference, ICC > 0.95 `[paper-2nd]`.
- **Automated periocular tooling exists and is cheap.** "VisionMetric Suite" (2026, PMC13310729) measures **60 periocular parameters** from a frontal photograph using **dlib** plus shape estimation, validated on 226 photographs with ICC/Bland–Altman agreement against manual `[paper]`. dlib is Boost Software License 1.0 (permissive) `[inference — verify]`. **This is a directly relevant prior art and possibly a directly usable approach for the eye-bag question.**
- **THE CORNEA AS AN INTRINSIC SCALE BAR.** Forensic photogrammetry uses anatomical structures of known size to set scale when no ruler is in frame. The 2026 synthesis (Healy & Stephan, *Int J Legal Med* 140(3):1529–1546, PMC13161299, **CC BY**) pools **296,887 corneas from 218,344 individuals**: white-to-white **11.84 mm, SD 0.79 mm**. Palpebral fissure width is worse: 27.4 mm, SD 3.2 mm, and has **four incompatible measurement definitions** in the literature.
  - Between-person SD of 0.79 mm on 11.84 mm is ~6.7 % — poor as an absolute scale.
  - **But within a single adult person the corneal diameter is fixed.** For a longitudinal self-referenced product, the between-person variance is irrelevant: the cornea is a *constant-length ruler that is present in every single face photograph the user will ever take*. `[inference, built directly on the paper's data]`
  - **Caveat found in the same paper:** different biometers disagree by up to **1.45 mm** on the same quantity (Catalys SD-OCT 11.40 mm vs Revo 80 12.85 mm). So the cornea is an excellent *relative* scale and a mediocre *absolute* one.
- **Exophthalmometry (Hertel):** CT-vs-Hertel Pearson r = 0.793, mean inter-eye proptosis difference 2.4 ± 2.0 mm (CT) vs 2.2 ± 2.0 mm (Hertel) `[paper]` PMC9279383. **Hertel test–retest SD: no clean published figure found this pass.**

---

### 2.7 MEDICAL IMAGE REGISTRATION AND COMPUTATIONAL ANATOMY — method source and direct warning

This is the field that already made every mistake our longitudinal pipeline is about to make.

- **The FreeSurfer longitudinal-stream bias literature is a direct warning.** Reuter & Fischl's framing: the failure modes are (i) variability inherent in processing each timepoint cross-sectionally, (ii) **bias introduced by longitudinal processing itself**, and (iii) over-regularisation. The critical sentence: **"it is essential to treat all input images exactly the same; removing only interpolation asymmetries is not sufficient to remove processing bias."** `[paper]` Reuter et al. 2012, *NeuroImage*, and Reuter & Fischl "Avoiding asymmetry-induced bias in longitudinal image processing".
  - **Translation to us:** if you register T2→T1 (treating T1 as the reference), you have built an asymmetric estimator. It will systematically find a different amount of change than registering T1→T2. **The fix is an unbiased within-subject template built by inverse-consistent, robust registration, with every timepoint treated identically, then each timepoint initialised from the template.** This is not optional polish; it is the difference between a trend and an artefact.
  - **Second-order warning:** over-regularisation. If the within-subject template is too strong a prior, real change gets suppressed and every user's trend flattens toward zero.
- **AAPM TG-132** is the quality-assurance standard for image registration in radiotherapy: it defines the metrics (target registration error, Dice, mean distance to agreement) and the phantom-plus-clinical-cases validation workflow that any registration deployment is expected to pass `[paper]` PMC13123574 and the wider TG-132 literature. **We currently have no registration QA protocol. TG-132 is the template for one.**
- **Surface-guided radiotherapy (SGRT)** is the highest-frequency repeated surface-registration application in medicine: thousands of points, daily, on the same patient, with 1 mm / 1° action thresholds. Vendors claim sub-millimetre `[vendor]`. The relevant transfer is not the accuracy claim but the **operating structure**: a reference surface generated once, real-time 6-DoF deltas, and hard numeric gates that trigger recapture.
- **Radiomics / IBSI feature-stability practice.** Radiomics learned the hard way that features are "sensitive to small variations in image acquisition and processing" and now routinely **pre-filters the feature set by test–retest ICC** before any modelling, using either test–retest scans or, when unavailable, an **image-perturbation framework that simulates test–retest by applying small controlled changes to a single image** `[paper]` PMID pending/PMC13178426, and the head-and-neck habitat-stability work. **This is a directly importable design rule for the goal compiler: the compiler should only be allowed to select a metric whose perturbation-simulated repeatability passes a threshold.** And the perturbation trick means we can estimate that on-device from one capture.

---

### 2.8 REHABILITATION / PHYSICAL THERAPY

- Smartphone goniometry produces the split the product must understand: **excellent intra-rater reliability (ICC ≥ 0.944) coexisting with poor criterion validity at the hip and knee** `[paper]` PMC13006017 vs PMC12987158. **Perfectly consistent with the product thesis** (a stable bias is fine) — but the second paper measured only inter-*method* reliability, not between-*day* reliability, and between-day is what we need.
- Markerless pose estimation reaches ICC 0.74–0.93 for hip/knee ROM `[paper]` PMC11783685 — worse than a $20 goniometer's intra-rater figure.

### 2.9 RHEUMATOLOGY

- Dactylitis (finger swelling) is measured clinically with the **Leeds Dactylitis Index**, which combines a **ring-sizer circumference compared against the contralateral digit** with tenderness. **The contralateral digit is the reference** — again the internal-control pattern.
- Ultrasound resolves what circumference cannot: in a 83-digit prospective study, clinical improvement correlated with resolution of **power-Doppler flexor tenosynovitis (OR 15.66) and soft-tissue oedema (OR 6.23)** `[paper]` PMC7601129. **Meaning: "are my knuckles more swollen?" has a real answer that surface geometry cannot reach.** A surface metric will be measuring a proxy.
- **REPEATABILITY of finger circumference / ring-sizer: no published SEM or MDC found this pass.**

### 2.10 ENDOCRINOLOGY / GROWTH (auxology)

- Diurnal stature variation (§1.1) is the dominant error term, and it is 4–17 mm — larger than a month of childhood growth in many age bands `[inference over paper data]`.
- **REPEATABILITY: no clean published stadiometry TEM figure retrieved this pass.** ISAK's 1.0–1.5 % non-skinfold TEM is the nearest defensible proxy `[paper-2nd]`.

### 2.11 TELEMEDICINE / REMOTE MONITORING IMAGE QUALITY

- Teledermatology practice guidelines exist and were updated in 2025 (Australasian College of Dermatologists, PMC12687672) with a specific section on **clinical image acquisition** `[paper]`. They are qualitative.
- **The quantitative standard is not in medicine at all** — it is in biometrics: **ISO/IEC 29794-5 face image quality**, with a free reference implementation (§4, OFIQ). See §8, New Category N3.

---

## 3. STATISTICS AND METROLOGY IMPORTS (the frameworks, not the numbers)

| Framework | Field of origin | What it gives us |
|---|---|---|
| **LSC = 2.77 × RMS-SD**, computed **per-site, per-facility**, from 30 subjects × 2 (or 15 × 3) `[paper]` ISCD / EJNMMI 2024 | Bone densitometry | The exact operational protocol for turning duplicate captures into a defensible "smallest change we will report". **The DXA field mandates that every clinic computes its own; it does not accept the manufacturer's number.** Our analogue: every *user × metric × device* computes its own. |
| **Reference Change Value**: RCV = √2 · Z · √(CV_A² + CV_I²) `[paper]` EFLM Biological Variation Database lineage; PMC13205227, PMC9583397 | Clinical chemistry / laboratory medicine | **The single most important import in this document.** It formally combines *analytical* variation (our measurement error) with *within-subject biological* variation (the body's own noise) into one threshold. It is what the product's "is this change real?" gate should actually be. It also yields **personalised reference intervals** and the **individuality index** (CV_I/CV_G) — which tells you when a population reference is useless and only self-comparison works. **Almost every metric we care about will have a high individuality index.** |
| **Repeatability Coefficient / within-subject CV (wCV)**, and the QIBA Profile "claim" format `[paper-2nd]` QIBA; Obuchowski & Bullen | Quantitative imaging | The publication format we should copy verbatim: *"a measured increase of X % or more indicates a true change with 95 % confidence"*. Also the sample-size rule: **n ≥ 35 subjects to estimate a repeatability coefficient**. |
| **RECIST-style asymmetric thresholds** (−30 % response, +20 % progression, plus an absolute floor of ≥5 mm) `[paper]` PMC13319625 | Oncology | Change rules can be asymmetric and can carry both a relative and an absolute floor. Our thresholds should too — a 20 % change on a 2 mm structure is noise. |
| **Typical Error vs Smallest Worthwhile Change ("usefulness")** `[paper]` PMC13261173, PMC12846252 | Sport science (Hopkins) | Classifies a measure as "Good / Marginal / Poor" by whether TE ≤ SWC, with SWC = 0.2 × between-subject SD. Cheap, honest, and reportable in the UI. Notably, real studies routinely find **TE > SWC → "Marginal usefulness"** — we should expect to publish that verdict about some of our own metrics. |
| **COSMIN + GRRAS** `[paper]` PMC13319625/PMC42486520 lineage | Health measurement methodology | COSMIN separates *reliability* from *measurement error* as distinct measurement properties and demands the latter be reported as SEM/SDD/LoA. GRRAS (2011, currently being updated) is the reporting checklist. **Adopt GRRAS as the internal template for every repeatability probe we run.** |
| **TEM and relative TEM banding** (excellent < 1 %, very good 1–3.5 %, …) `[paper]` PMC8962622 | Anthropometry | A ready-made interpretation scale for relative error, already in use in 3D facial imaging. |
| **AAPM TG-132 metrics** (TRE, Dice, MDA) | Radiation oncology physics | Registration QA acceptance criteria. |

---

## 4. REUSABLE SOFTWARE — CODE LICENCE vs WEIGHTS LICENCE

Verified via GitHub API on 2026-08-28 `[repo]`.

| Project | Purpose | Stars / activity | **CODE licence** | **WEIGHTS licence** | Verdict |
|---|---|---|---|---|---|
| **3D Slicer** (`Slicer/Slicer`) | Full medical imaging platform: registration, segmentation, mesh comparison, colormaps | 2,598★, 777 forks, 666 open issues, pushed 2026-08-26 | BSD-style "Slicer License" (GitHub reports `NOASSERTION`; permissive, commercial use allowed — **read the LICENSE file before shipping**) | n/a (platform) | **ASSESS** — desktop C++/Python, not shippable in a PWA. Value is as a **reference implementation and offline ground-truth harness**, not as a dependency. |
| **SlicerSwellingEvaluation** (`Micheladestito/`) | End-to-end automated facial-swelling pipeline: orient → segment → register → ROI → colormap → linear mm + volumetric mm³ | 0★, last push 2023-06-22 | **MIT** | n/a | **ASSESS** — abandoned research code, but the *workflow* is the deliverable. Read it, don't depend on it. |
| **SlicerMeshVolumeComparison** (`pzaffino/`) | Volume difference between two meshes | 0★, last push 2023-02-02 | **MIT** | n/a | **ASSESS** — trivially reimplementable; MIT means we can port the algorithm directly. |
| **ANTs** (`ANTsX/ANTs`) | Advanced Normalization Tools — the canonical symmetric/diffeomorphic registration suite; source of the unbiased-template methodology | 1,497★, 407 forks, 90 issues, pushed **2026-08-28** (today) | **Apache-2.0** | n/a | **ASSESS** — heavyweight native, but Apache-2.0 and the reference for inverse-consistent registration. Port the *symmetric-template* algorithm, not the binary. |
| **elastix** (`SuperElastix/elastix`) | ITK-based intensity registration toolbox | 582★, 138 forks, 88 issues, pushed 2026-08-24 | **Apache-2.0** | n/a | **ASSESS** — same reasoning. |
| **SlicerAutomatedDentalTools** (`DCBIA-OrthoLab/`) | AMASSS / ALI-CBCT / ALI-IOS — automated dental landmarking | 174★, 40 forks, pushed 2026-08-27 | `NOASSERTION` — **must read LICENSE before any use** | **Separate model weights, licence not verified — assume research-only until proven otherwise** | **HOLD** pending licence check. Canonical example of the permissive-repo / restricted-weights trap. |
| **OFIQ** (`BSI-OFIQ/OFIQ-Project`) | **ISO/IEC 29794-5 face image quality assessment** — reference implementation by the German Federal Office for Information Security | 121★, 45 forks, 6 open issues, pushed 2026-06-18 | **MIT** (LICENSE.md read directly: *"OFIQ is licensed under the MIT licenses… It includes dependencies and files that may be licensed otherwise"*) | **Ships bundled models; dependency licences enumerated in a table in LICENSE.md — MUST be read before shipping** | **TRIAL** — see §8/N3. This is the capture-quality gate, standardised and free. |
| **ofiqpy** (`AVHBAC/ofiqpy`) | Faithful Python port of OFIQ v1.1.0, "matching the reference within ±1" | 0★, pushed 2026-08-17 | **MIT** | inherits OFIQ models | **ASSESS** — useful for offline validation of our own JS implementation. |
| **dlib** (used by VisionMetric Suite for 60 periocular parameters) | Facial landmarking | — | Boost Software License 1.0 `[inference — verify]` | 68-point shape predictor: **trained on iBUG 300-W, which is research-only for the annotations** — this is a live trap | **HOLD** pending weights-licence verification. |
| **ImageJ / Fiji** | The de facto reference planimetry tool in the wound literature | — | Public domain (ImageJ) / GPL (Fiji) | n/a | **ADOPT as ground-truth reference** for our own offline validation harness. |

---

## 5. THE REGULATORY TRAIL — and a genuinely surprising finding

Mined directly from openFDA `[regulatory]`, 2026-08-28.

**Finding: phone-based wound *measurement* in the US is a Class I, largely 510(k)-exempt activity.**

- Product code **FXN** — the code every wound-measurement product is filed under — resolves to **"Tape, Camera, Surgical", 21 CFR 878.4160, device class 1**, specialty "General, Plastic Surgery".
- There have been **only four 510(k)s ever under FXN**: Verge Videometer (K962148, 1996), **ARANZ Silhouette (K070426, 2007)**, PictZar Digital Planimetry Software 7.0 (K130165, 2013), WoundVision (K131596, 2013).
- **eKare Inc. is not 510(k)-cleared as a measurement device.** It appears in the FDA *registration and listing* database under **FXN** (created 2016-01-13) and **FTY** ("Tape, Measuring, Rulers And Calipers", created 2020-12-15). Both Class I.
- **Net Health (Tissue Analytics)** likewise appears only in registration/listing under **FXN** (2018-02-02).
- **Swift Medical's** only 510(k) is **K251678 "Swift Ray 1" (2026-02-24) under QJF** — which is *not* a measurement code at all: QJF is **"Autofluorescence Imaging Adjunct Tool For Wounds", 21 CFR 878.4550, Class II**. The *fluorescence* feature needed clearance; the measurement did not.
- **Bruin Biometrics SEM Scanner** went through **De Novo DEN170021 (2018-12-20), product code QEF** — a genuinely novel biocapacitance measurement.
- **ImpediMed** (bioimpedance/L-Dex/SOZO) has ~16 clearances under OBH / DSB / QJB / MNW, most recently **K253224 MySOZO SW 6.0.1.2 (2026-01-28)**.

**What this means for us.** The entire competitive set for "measure an arbitrary region on a body from a phone photo" operates in the US under Class I codes for *rulers and cameras*. The regulatory burden is not the measurement — it is any **diagnostic, prognostic or physiological-inference claim layered on top** (fluorescence → Class II; tissue-fluid inference → Class II; pressure-injury prediction → De Novo). `[regulatory + inference]`

**Unverified this pass (blocked):**
- FDA **General Wellness: Policy for Low Risk Devices** — the URL I tried 404'd and I did not locate the current canonical URL. **This is the exemption our product most likely sits in and it must be read before any claim language is finalised.**
- **EU MDR Rule 11 / MDCG 2019-11** software qualification — not checked. EU classification of measurement software is materially stricter than the US Class I position above, and this is a real architectural/legal cost. **Open item.**
- **ISO 20685-1** (3D scanning methodologies for internationally compatible anthropometric databases) — iso.org is Cloudflare-blocked. I believe it specifies allowable scan-vs-caliper differences per dimension, which would be an off-the-shelf acceptance criterion for us, but **I could not verify this and am flagging it as unverified** `[inference]`.

---

## 6. COMPOSITIONS — combinations that make a hard capability unnecessary

These are the highest-leverage output of this axis. Each replaces a capability the taxonomy would otherwise have to buy or build.

**C1. Cornea-as-ruler → deletes the metric-scale problem for every facial metric.**
The horizontal white-to-white corneal diameter is present in every frontal face photo, is fixed within an adult, and is pooled at 11.84 mm (SD 0.79 mm across people, n≈297k eyes) `[paper]` PMC13161299. For a self-referenced longitudinal product the between-person SD is irrelevant. *Replaces:* depth sensor / LiDAR / ARKit scale / printed calibration card, for all periorbital and mid-face metrics. *Friction win:* zero — the user just takes a photo. *Risk:* fails on non-frontal gaze, contact lenses/limbal rings, partial lid closure; the paper documents 1.45 mm disagreement between measuring instruments, so it is a relative scale not an absolute one; and any refractive surgery or corneal pathology invalidates it.

**C2. Contralateral / mirrored internal control → deletes global drift.**
Lymphoedema, dactylitis (Leeds Dactylitis Index) and oculoplastics all report *inter-side difference* rather than absolute magnitude. Systemic hydration, whole-body scale error, lighting, and camera changes affect both sides equally and cancel in the difference. *Replaces:* absolute calibration, hydration modelling, and much of the time-of-day control. *Friction win:* none added — same capture. *Risk:* useless for bilateral/symmetric change (both eyes puffy; both forearms), which is a large fraction of our actual questions.

**C3. Same-session duplicate capture → the user computes their own LSC.**
The ISCD DXA protocol (30 subjects × 2 scans → RMS-SD → LSC = 2.77 × RMS-SD) transposed to *one user × N metrics × their own device*: ask for a second capture in the same session (re-approach, don't just re-shoot from the same pose), accumulate RMS-SD over sessions, publish a **personal** smallest-detectable-change per metric. *Replaces:* the need for a population validation study before shipping a metric, and the need to guess a threshold. *Friction win:* costs one extra capture per session — and the DXA field has proven for 20 years that clinicians will pay this. *Risk:* naive duplicates (same pose, same second) massively understate error; the re-approach must be enforced.

**C4. Two 1-D fiducial markers straddling the ROI → beats a laser device on curved surfaces.**
Foltynski & Ladyzynski's adaptive calibration used two one-dimensional markers above and below the wound to recover local curvature, achieving **0.60 % median relative error vs 2.65 % for ARANZ SilhouetteMobile** on cylinders `[independent]` PMID 33000645. *Replaces:* structured light / depth sensing for planar-ish regions on curved body parts (forearm, calf, cheek). *Friction win:* a printed sticker sheet, or any two objects of known size. *Risk:* requires the user to place markers, which is real friction and defeats the "just take a photo" promise; and it only corrects one curvature axis.

**C5. Register on a provably-stable substructure, not on the target.**
Orthodontics registers maxillary scans on the **third palatal rugae**, cephalograms on the **anterior cranial base** — regions chosen because they demonstrably do not change. Validated at **0.02–0.13 mm** mismatch vs CBCT voxel registration `[paper]` PMC12972235. *Replaces:* dense whole-body correspondence, non-rigid full-mesh matching, and template-fitting for the registration step. *Transfer:* for a forearm patch use the styloid process / a stable freckle triplet; for periorbital use the bony orbital rim and lateral canthus, never the lid margin; for rib flare use the sternal notch and xiphoid. *Risk:* the compiler must *know* which structures are stable for a given question — this becomes a curated per-region table, which is work but is work with a bounded end.

**C6. Perimeter-normalised rate instead of absolute delta.**
Wound care abandoned raw area change for **rate of wound margin advance** and **percentage area reduction over 4 weeks** because absolute change scales with initial size `[paper]` PMC10333027. *Replaces:* the need for accurate absolute scale entirely for "is it getting better?" questions — a ratio of two measurements in the same image cancels scale. *Risk:* loses the ability to answer "by how many mm".

**C7. Unbiased within-subject template with inverse-consistent registration.**
FreeSurfer's longitudinal stream `[paper]` Reuter 2012. *Replaces:* nothing — it is the correction that stops the pipeline manufacturing trends. Treat all timepoints identically; never designate the first capture as "the reference". *Risk:* over-regularisation flattens real change; the template must be rebuilt as new timepoints arrive, which means historical trends change retroactively — a UX problem we do not currently have an answer for.

**C8. Image-perturbation surrogate for test–retest.**
Radiomics simulates test–retest by applying small controlled perturbations (translation, rotation, noise, resampling) to a *single* image when test–retest scans are unavailable `[paper]` PMC13178426 and the habitat-stability work. *Replaces:* needing two captures to estimate a metric's stability — the compiler can score candidate metrics for robustness **from the one image it already has, on-device, before choosing**. *Risk:* perturbation stability is a lower bound on real repeatability; it cannot simulate pose, expression or lighting change, which are our dominant error sources.

**C9. RCV instead of a bespoke significance rule.**
RCV = √2 · Z · √(CV_A² + CV_I²) `[paper]` clinical chemistry. *Replaces:* every ad-hoc "we call it a trend if…" heuristic, and correctly refuses to report change when biological noise dominates even with a perfect camera. *Risk:* requires CV_I per metric per region, which for most of our metrics **does not exist in the literature** — but C3 lets each user estimate their own.

**C10. 1-D circumference chain instead of a 3-D mesh for limb volume.**
Truncated-cone volume from circumferences at fixed intervals is **< 2 % error vs water displacement** and has a published intra-rater MDC of 2.39 % `[paper]` PMC11048605, PMC7551255 — comparable to or better than a portable 3D scanner (bias ±1 %, LoA 3–5 %) and far better than smartphone photogrammetry (RC 58 mL) `[paper]` PMC10674972, PMC11611122. *Replaces:* photogrammetric mesh reconstruction for limb-volume questions. *Risk:* requires either a tape measure (friction) or accurate silhouette extraction at each level (which is a segmentation problem, but a much easier one than full 3D).

---

## 7. CONTRADICTIONS AND NEGATIVE RESULTS — kept deliberately

### 7.1 The wound-app ICC numbers do not mean what they appear to mean
eKare's ICC₁,₁ = 0.997 was computed over lesions spanning **0.2 to 23 cm²** — a 100× range of between-subject variance `[paper]` PMID 36721378. ICC is a variance ratio; widening the cohort inflates it without changing the error. **A near-unity ICC is compatible with an error that swamps the change we care about.** The same paper found a statistically significant device difference (iPhone 13 mini vs iPad+Structure, p = 0.049) *inside* that ICC of 0.998.

### 7.2 Best-fit alignment hides exactly the error we most need to see
The Dental Monitoring accuracy paper reports "global deviation after best-fit alignment" `[vendor-hosted]`. A best-fit transform absorbs rigid and uniform-scale error. **Any statistic we report after a best-fit registration is blind to the most likely failure mode of a phone-based system (scale drift).** We should report post-registration residuals *and* the recovered transform.

### 7.3 The gold standard is worst exactly where our flagship example lives
VECTRA M3's largest measurement errors are on **palpebral-fissure variables** (~4–6 %) `[paper]` PMC8962622, because eyelid position is a physiological variable, not a geometric one. The infraorbital-filler study had to measure in **three separate gaze positions** to get stable numbers `[paper]` PMC11635449. "Are my eye bags improving?" is the hardest question in the brief, not the easiest.

### 7.4 The clinical gold standard for swelling cannot see a 3 % change
Perometry: SRD 3.1–4.6 % `[paper-2nd]`. Circumference MDC: 2.39 % whole-arm `[paper]`. Meanwhile the limb itself moves 3 % intraday and a residual limb ±11 % `[paper]`. **For "is my swelling down", biology is the binding constraint and the answer is frequently "unknowable at this cadence".**

### 7.5 Every published number that we would want to borrow was obtained with a cloud pipeline
eKare, Swift, ARANZ, Net Health, Dental Monitoring — all server-side. **There is no published repeatability figure for an on-device-only measurement pipeline.** We cannot cite their numbers as evidence for our architecture; we will have to generate our own. This is a real, quantifiable cost of the no-egress guard: **it costs us the entire existing evidence base.**

### 7.6 The clinical numbers come from the protocol, not the algorithm
Every good figure in §1.2 was obtained under: fixed distance (20–30 cm), perpendicular incidence, a physical marker in frame, controlled posture, controlled time of day, and the same device. **This contradicts the product's "capture friction is a first-class cost" principle head-on.** The honest reading is not "friction is optional"; it is "**friction is where the accuracy is stored, and every unit of friction we remove must be paid back with a specific compensating mechanism**" — which is precisely what §6 enumerates.

### 7.7 Reliable ≠ valid, and within-session reliable ≠ between-day reliable
PhysioMaster: intra-rater ICC ≥ 0.944 but **poor criterion validity at hip and knee** `[paper]` PMC12987158. The product thesis says a stable bias is fine — correct. But the *reliability* figures in most of this literature are **within-session**, and our error term is **between-session**. Almost none of the cited work measures what we actually need.

### 7.8 Longitudinal processing itself introduces bias
Reuter & Fischl: removing interpolation asymmetry is **not sufficient**; asymmetric treatment of timepoints biases the estimated change `[paper]`. A naive "register each new capture to the baseline" design — the obvious one, and probably the one we would build — is a *known-defective* design in the field that studied it hardest.

### 7.9 Lesion matching across visits is an open research problem, in 2026
The current 3D-TBP work opens by naming low pairing accuracy and the absence of annotated lesion-pair datasets as the state of the field `[paper]` PMID 41650794. **"Track this exact patch of my left forearm" is not a solved capability we can shop for.**

---

## 8. NEW CATEGORIES THIS PASS SURFACED

Things absent from the stated capability taxonomy (capture/calibration, body mesh, face/head, skin, hair, hands, feet, posture, segmentation/correspondence, depth/geometry, longitudinal registration, statistics/uncertainty, goal compiler, vendors, licensing, datasets).

**N1. Clinical chemistry / laboratory medicine — biological variation and the Reference Change Value.**
Field: laboratory medicine. The EFLM Biological Variation Database, the BIVAC critical-appraisal checklist, CV_I / CV_G, the individuality index, personalised reference intervals, and RCV. **This is the mathematically correct formulation of the product's core question and it has existed since Fraser & Harris in the 1970s.** `[paper]` PMC13205227, PMC9583397, PMID 40059316. *Leverage: transformative.*

**N2. Bone densitometry precision methodology (ISCD).**
Field: endocrinology/radiology. The mandated per-facility precision assessment and LSC = 2.77 × RMS-SD. Not a technology — an **operating discipline** that makes a per-user, per-device precision figure a shippable feature. `[paper]` PMC11732917. *Leverage: transformative.*

**N3. ISO/IEC 29794-5 face image quality + OFIQ.**
Field: biometrics / identity, not medicine. A published international standard for face image quality with a **free MIT-licensed reference implementation from the German BSI** (121★, active June 2026). Gives a standardised, defensible capture gate (pose, illumination uniformity, sharpness, inter-eye distance, occlusion) instead of a hand-rolled heuristic. `[repo]` BSI-OFIQ/OFIQ-Project. *Leverage: high.*

**N4. Forensic craniofacial photogrammetry.**
Field: forensic anthropology. Gives (a) **anatomical structures as intrinsic scale bars** with pooled statistics over ~300k eyes, (b) the **±1 % facial-height perspective tolerance** and the mid-face registration rule that halves it, and (c) **focus-distance estimation from a scale-free face photograph** — a passive-calibration technique developed since 2017. `[paper]` Healy & Stephan 2023/2024/2026. *Leverage: transformative.*

**N5. QIBA / RSNA quantitative-imaging metrology and the "Profile" publication format.**
Field: radiology metrology. The wCV → repeatability-coefficient → *"a change of ≥X % is real at 95 % confidence"* claim format, plus the n ≥ 35 sample-size rule. **This is the exact shape our public accuracy claims should take.** `[paper-2nd]` PMID 31909700, Radiology 250279. *Leverage: high.*

**N6. Radiomics feature-stability practice and image-perturbation surrogate test–retest.**
Field: oncologic imaging / IBSI. Pre-filtering a metric library by test–retest ICC, and simulating test–retest from a single image by controlled perturbation. **This is a ready-made selection criterion for the goal compiler.** `[paper]` PMC13178426. *Leverage: high.*

**N7. AAPM TG-132 registration QA.**
Field: radiation oncology physics. A published acceptance framework (TRE, Dice, MDA, phantom + clinical cases) for validating an image-registration deployment. `[paper]` PMC13123574. *Leverage: moderate.*

**N8. Surface-guided radiotherapy (SGRT) as the highest-cadence repeated surface registration in medicine.**
Field: radiation oncology. Reference-surface-once, daily 6-DoF deltas, hard numeric gates. VisionRT AlignRT, C-RAD, Varian IDENTIFY. `[vendor]` + `[paper]` PMC10604452. *Leverage: moderate.*

**N9. Prosthetics and orthotics — residual limb volumetry.**
Field: P&O. Gives the ±11 % diurnal volume figure, and an **independent head-to-head of consumer photogrammetry apps (Polycam / Luma / Meshroom) against a structured-light reference on live human limbs** — the closest published analogue to our capture stack. `[independent]` PMC11611122. *Leverage: high.*

**N10. Perceptual colour-difference thresholds from restorative dentistry (CIEDE2000 PT/AT).**
Field: dental materials. Gives the **perceptual** floor: a colour change below ΔE₀₀ ≈ 0.6–1.2 is invisible, below ≈ 1.4–2.2 is acceptable/ignorable — and the thresholds differ by specimen lightness, which maps directly onto skin tone. `[paper]` PMID 37076298. *Leverage: high — it bounds every skin-colour claim we could make.*

**N11. Sport-science "usefulness" framework (Typical Error vs Smallest Worthwhile Change).**
Field: sport & exercise science (Hopkins). A cheaper, more honest, and more user-legible verdict format than MDC, and it is the register our users actually live in. `[paper]` PMC13261173. *Leverage: moderate.*

**N12. Precision livestock farming — 3D body-condition scoring.**
Field: animal science. Depth-camera systems (Deffilait3D) that measure morphology, surface and volume of large moving animals repeatedly, on farms, under cost pressure, with reported repeatability and reproducibility CVs. **A whole parallel industry solving "repeatable longitudinal 3D body measurement of an uncooperative subject with cheap hardware".** `[paper]` PMC10896621, PMC12926017. *Leverage: moderate — worth a dedicated pass.*

**N13. Sleep medicine / nephrology — rostral fluid shift.**
Field: sleep medicine. Quantifies overnight fluid redistribution (neck circumference +0.6 cm evening→morning) — **the physiological mechanism behind morning facial puffiness**, which is the confounder for the product's own eye-bag example. `[paper]` PMC5256151. *Leverage: high, for protocol design.*

**N14. Pressure-injury biocapacitance (SEM Scanner) — a non-imaging early-change sensor.**
Field: nursing / wound prevention. FDA De Novo DEN170021. Detects sub-epidermal moisture change *before* visible change. **A reminder that the most sensitive longitudinal signal is often not optical.** `[regulatory]`. *Leverage: speculative for us.*

**N15. Automated periocular photogrammetry from a single 2D photo (VisionMetric Suite).**
Field: oculoplastics. 60 periocular parameters from a frontal photo via dlib + shape estimation, ICC/Bland–Altman validated on 226 images. **Direct prior art on the product's flagship example, and a warning that a 2026 competitor already exists in the clinical channel.** `[paper]` PMC13310729. *Leverage: high.*

**N16. Wound-care regulatory pathway as a Class I "ruler and camera" activity.**
Field: US medical device regulation. Product codes FXN (21 CFR 878.4160) and FTY. **Materially changes what we can ship and how we must phrase claims.** `[regulatory]`. *Leverage: transformative for go-to-market.*

**N17. Multi-gaze / multi-posture capture as a metric-stabilisation technique.**
Field: aesthetic surgery. Measuring the same ROI in three gaze positions to separate deformation from volume `[paper]` PMC11635449, and the lymphoedema field's orthostatism-vs-clinostatism split `[paper]` PMC11048605. **Generalises: for any deformable region, capture the region across its deformation range and measure the invariant, rather than trying to hold the deformation constant.** *Leverage: high.*

---

## 9. SATURATION — where I stopped finding new things vs where I ran out of budget

**Genuinely saturated (repeat queries returned the same small set of sources):**
- Wound-measurement product landscape and its published repeatability. Four 510(k)s under FXN, ~6 named products, ~8 primary papers. I stopped finding new products or new numbers. **The single most important paper here is Foltynski & Ladyzynski 2022 (PMID 33000645) and it is not widely cited.**
- Lymphoedema volumetry methods and their error terms. The method set (water displacement / tape truncated-cone / perometry / BIS / 3D scan) is closed, and the numbers converge across sources.
- The intrinsic-scale-bar question. Healy & Stephan's 2026 synthesis is definitive and pools essentially the whole ophthalmic biometry literature; there is nothing better to find.
- Orthodontic superimposition-on-stable-structures. The palatal-rugae and anterior-cranial-base answers are stable across decades.
- The statistics/metrology frameworks (LSC, RCV, RC/wCV, TE-vs-SWC, COSMIN/GRRAS, TG-132). Further searching returned applications, not new frameworks.

**Not saturated — I ran out of search budget (the shared WebSearch quota was exhausted mid-pass; the rest of the work was done through the Europe PMC REST API, openFDA, and the GitHub API, which cover papers/regulatory/repos well but cover vendor sites, standards bodies and grey literature badly):**
- **Sequential digital dermoscopy imaging (SDDI)** — I never retrieved its published sensitivity/specificity or the accepted 3-month/6-month monitoring intervals. Named target in the brief; **not done**.
- **Cross-polarisation and standardised clinical photography protocols** — qualitative only; no quantitative repeatability study located.
- **Skin biophysics instrument repeatability** (Cutometer, Corneometer, TEWL/Tewameter, DermaSpectrometer) and the EEMCO guideline CVs — searched, results were noisy, **numbers not obtained**.
- **Infrared thermography repeatability protocols** (TISEM/Glamorgan protocol CVs) — **not obtained**.
- **Acne lesion-count and POSAS/Vancouver scar-scale inter-rater reliability** — **not obtained**.
- **OCT test–retest repeatability and the "cannot compare across devices" rule** — a directly relevant precedent for "changing your phone resets your baseline"; **not obtained**.
- **Exophthalmometry (Hertel) test–retest SD** — only CT-comparison data obtained.
- **Stadiometry TEM / growth-velocity detection limits (auxology)** — **not obtained**.
- **FDA General Wellness policy** (404'd) and **EU MDR Rule 11 / MDCG 2019-11** (not attempted) — the two documents that most constrain claim language. **Highest-priority open item.**
- **ISO 20685-1** scan-vs-caliper tolerances — iso.org Cloudflare-blocked.
- **DICOM dermatologic/ophthalmic photography IODs and IHE profiles** — not investigated.
- **Crisalix, QuantifiCare LifeViz, FotoFinder ATBM/Bodystudio, MoleMap/DermEngine** vendor validation claims — not retrieved (vendor sites need WebSearch/WebFetch, which was constrained).
- **Patent landscape** for wound/lesion longitudinal registration (ARANZ, Canfield, Dental Monitoring hold patents; DM's "tooth tracking algorithm" is explicitly described as patented) — **not investigated at all**.
- **Precision livestock farming (N12)** — surfaced but only skimmed. Deserves its own pass.

**Honest self-assessment.** Sections 1, 2.1, 2.2, 2.5, 2.6, 2.7, 3, 5 and 6 are dense and I believe near-complete for this axis. Sections 2.3, 2.9, 2.10 and 2.11 are thin and are thin because of budget, not because the material is not there. The dermatology follow-up sweep in particular — an explicitly named target in the brief — is **under-delivered**, and SDDI plus teledermatology image-quality standards should be the first thing a follow-up pass picks up.

---

## 10. IF YOU READ ONLY FIVE THINGS

1. **Foltynski P, Ladyzynski P. (2022) PMID 33000645** — two printed markers beat a commercial laser wound scanner by 4× on curved surfaces. Independent, cheap, immediately actionable.
2. **Healy SS, Stephan CN. (2026) *Int J Legal Med* 140(3):1529–1546, PMC13161299, CC BY** — the cornea is a free ruler in every face photo, with n≈297,000 backing.
3. **Reuter M, Fischl B et al. (2012) *NeuroImage*, "Within-subject template estimation for unbiased longitudinal image analysis"** — the design our longitudinal pipeline must copy, and the bias it must avoid.
4. **Tánori-Tapia et al. (2020) *Healthcare* 8(3):285, PMC7551255** + the perometry SRD figures — the honest limit on "has the swelling gone down".
5. **The EFLM/clinical-chemistry Reference Change Value framework** — the correct formulation of "is this change real", combining measurement error and biological variation, which nothing else in the taxonomy currently does.

---

*End of ADJACENT_CLINICAL.md*
