# Personalisation as a Technology Multiplier, and the Friction-Reduction Landscape

**Axis:** `personalisation` (expansion wave)
**Accessed / verified:** 2026-08-28. Every live claim below was fetched in this session unless marked
`UNVERIFIED`.
**Relationship to the rest of the workspace:** deliberately **orthogonal** to
`capabilities/capture/CAPTURE.md`, `capabilities/depth/`, `capabilities/body/` and
`capabilities/statistics/`. Before writing I read the headings of those dossiers. They already own:
ARKit/ARCore APIs, LiDAR/TrueDepth, EXIF focal length, known-object and IPD/iris scale, the SMPL
licensing gate, monocular depth models, ICC/TEM computation. **This document does not re-derive any of
them.** What follows is the material that a capability-by-capability decomposition structurally cannot
reach: technologies that live in *other disciplines under other names*, and the economics of buying
longitudinal sensitivity with a one-time personal calibration.

**Evidence tags:** `[vendor]` `[paper]` `[independent]` `[anecdotal]` `[inference]` `[standard]`.
A `[paper]` tag means the claim is the authors' own claim about their own method. `[independent]` means a
third party measured someone else's system.

**A search-budget disclosure, because it changes how you should read the "saturation" section:** this
session's shared WebSearch quota (200 calls) was exhausted by the parallel wave partway through my work.
From that point I discovered new material by hitting **structured APIs directly** — the arXiv API
(`export.arxiv.org/api/query`), NCBI E-utilities (`esearch`/`efetch`/`esummary`), the GitHub REST API, and
raw file URLs — which is actually a *better* primary-source path than keyword search, but it is a poorer
*discovery* path, because it only finds things you can already name. Several leads below are therefore
tagged `NOT VERIFIED THIS SESSION` and listed in §12 rather than being quietly asserted. Search-engine
proxies (DuckDuckGo HTML endpoint) were tried and returned a CAPTCHA challenge; I did not attempt to solve
it.

---

## 0. Executive summary — the eleven things worth acting on

1. **The single strongest empirical proof of the personalisation thesis is not in computer vision. It is in
   neuroimaging.** The FreeSurfer *longitudinal stream* (Reuter, Schmansky, Rosas & Fischl, *NeuroImage*
   2012) builds an **unbiased within-subject template** from all of a subject's timepoints and initialises
   every later timepoint from it. The authors report the resulting measurements are "significantly more
   reliable" in test–retest, simulated noise and simulated atrophy, with "significantly increase[d]
   reliability and statistical power" `[paper]`. Crucially they also establish the *negative* result that
   matters most to us: processing each timepoint independently **injects a bias**, and even symmetric-looking
   pipelines are not inverse-consistent. This is the exact architecture our product needs and it has 14
   years of clinical validation behind it.
   <https://surfer.nmr.mgh.harvard.edu/ftp/articles/2012/2012_-_Reuter_et_al._-_NeuroImage.pdf>

2. **The "user buys a new phone" problem is a solved problem in a different industry.** Chemometrics calls
   it **calibration transfer / instrument standardization**, and has ~35 years of method development
   (slope-and-bias correction, Direct Standardization, **Piecewise Direct Standardization (PDS)**, wavelet
   packet transform standardization, robust-by-construction multi-instrument calibration). PDS "proceeds by
   determining a structured transformation matrix using the spectra of *a few samples measured with both
   devices*" `[paper/review]`. The product analogue is: when the user changes phone, ask for **one dual-device
   capture session** and fit a transfer function, rather than resetting their history. Nobody in the human-
   measurement literature frames it this way. Review sources:
   <https://journals.sagepub.com/doi/full/10.1177/0003702817736064> (Workman, *Appl. Spectrosc.* 2018),
   <https://eigenvector.com/training/short-course-topics/calibration-transfer-and-instrument-standardization/>

3. **The decision rule the product ships should be the Reference Change Value, not a trend line.** Lab
   medicine's RCV combines within-subject biological variation (CV_I) and analytical variation (CV_A) into
   "is this change bigger than noise?" and the EFLM Biological Variation Database auto-computes RCVs and
   analytical performance specifications per measurand `[standard]`. This gives us a defensible,
   pre-existing, clinically-literate framework for "are my eye bags improving?" — and it makes explicit that
   **biological noise is usually larger than instrument noise**, which is the thing a CV-accuracy mindset
   gets wrong. <https://biologicalvariation.eu/> (via
   <https://www.eflm.eu/upload/publications/2030-2024-ClinChemLabMed-Sandberg-et-al.pdf.pdf>)

4. **The industrial-metrology framing gives us a shippable product KPI the CV literature does not have:
   "number of distinct categories" (ndc).** Gage R&R / Measurement Systems Analysis asks not "what is the
   MAE" but "how many distinguishable levels of the true quantity can this system resolve across the range
   we care about", ndc = √2 × (part variation / measurement variation), with AIAG's threshold ndc ≥ 5
   `[standard]`. For us, "part variation" is *the user's own plausible range of change over 90 days*. This
   converts every metric into a single honest number: **how many steps of your own change can we see.**
   <https://www.1factory.com/quality-academy/guide-gage-r-and-r.html>

5. **Remote sensing has already built our appearance-normalisation engine and calls it Relative Radiometric
   Normalization with Pseudo-Invariant Features.** Satellites re-image the same patch of ground under
   different sun angle, atmosphere and sensor, and must decide whether the ground changed. RRN finds
   **pseudo-invariant features** — regions whose true reflectance is assumed unchanged — and fits a
   (usually linear, often robust-regressed) transform mapping today's image onto the reference epoch, with
   no in-situ calibration data required `[paper]`. Human analogue: the user's *own* non-target skin
   (mid-forehead, sternum, dorsal hand) is a pseudo-invariant feature for normalising a periorbital or
   forearm patch. This removes the colour-card from the daily loop.
   <https://isprs-annals.copernicus.org/articles/V-2-2020/845/2020/>,
   <https://www.sciencedirect.com/science/article/abs/pii/S0924271618303034>

6. **Astronomy has already built our change-detector and calls it difference imaging / optimal image
   subtraction.** Before subtracting two epochs, Alard–Lupton-style methods **convolve one epoch with a
   spatially-varying kernel that matches its PSF and photometric scale to the other**, so that differences
   in seeing/focus/transparency do not manufacture false change `[paper]`. Directly transferable to "is this
   patch of forearm changing" where today's photo is slightly softer than last month's.
   <https://arxiv.org/abs/1202.2902> (regularised PSF-matching kernels),
   <https://arxiv.org/abs/1901.09999> (Pan-STARRS), <https://arxiv.org/abs/1608.01733> (iPTF pipeline)

7. **Pre-capture quality gating is a standardised, benchmarked, MIT-licensed discipline — in biometrics.**
   ISO/IEC 29794-5 defines a unified face-image quality score (0–100) *predictive of downstream recognition
   performance*, plus ~20 named quality components (illumination uniformity, head pose, sharpness, eyes
   open) `[standard]`. **OFIQ 1.0** is BSI's reference implementation, MIT-licensed C++ `[verified: LICENSE.md
   is MIT, © 2024 Federal Office for Information Security]`, 121 stars, last push 2026-06-18, 6 open issues
   `[verified via GitHub API]`. **The trap:** the model files are downloaded separately from an ISO portal and
   "the license situation of the model files is documented separately in license files placed in the
   sub-directories after download" — GitHub reports the repo licence as `NOASSERTION`. **Permissive code,
   unresolved weights.** <https://github.com/BSI-OFIQ/OFIQ-Project>,
   <https://www.bsi.bund.de/EN/Themen/Unternehmen-und-Organisationen/Informationen-und-Empfehlungen/Freie-Software/OFIQ/OFIQ_node.html>

8. **Computational Rephotography is the missing capture UX primitive and it is 16 years old.** Bae,
   Agarwala & Durand (SIGGRAPH Asia 2010 / *ACM TOG*) take a reference photo and guide the user *in real
   time, with two 2D arrows*, back to the original viewpoint. It resolves monocular scale ambiguity using a
   deliberately wide-baseline second image, and their user study shows guided users land substantially
   closer to the reference than unguided ones `[paper]`. Our whole longitudinal-registration burden shrinks
   if the second capture is *taken from nearly the right place in the first instance*.
   <https://graphics.csail.mit.edu/research/computational-rephotography/>,
   <https://dl.acm.org/doi/10.1145/1805964.1805968>

9. **The user's room is a free calibration rig, and AR research calls the technique visual relocalisation.**
   Niantic's ACE ("Accelerated Coordinate Encoding") maps a scene in **under 5 minutes** and then relocalises
   a camera in it in milliseconds, ~300× faster mapping than prior scene-coordinate methods `[paper]`. If the
   user always captures in the same bathroom, a one-time room map gives metric scale, absolute camera pose
   and a repeatable standing spot *without any body-specific technology at all*. **Licence trap:** ACE ships
   under a bespoke "Copyright © Niantic, Inc. 2023. Patent Pending. All rights reserved." licence covering
   both code and the pretrained encoder — not usable commercially without permission `[verified on repo]`.
   <https://github.com/nianticlabs/ace>, <https://arxiv.org/abs/2305.14059>, follow-on
   <https://arxiv.org/abs/2404.14351> (ACE0/Scene Coordinate Reconstruction)

10. **The camera roll is a longitudinal dataset the user already owns, and radiology has the right word for
    exploiting it: *opportunistic screening*.** Radiology routinely re-mines CT scans acquired for unrelated
    reasons to extract L3 skeletal-muscle index, visceral/subcutaneous adipose area and hepatic attenuation;
    one cohort followed **9,223 asymptomatic adults scanned 2004–2016 with ~9-year follow-up** purely from
    scans taken for something else `[paper]`. The graphics-side analogue exists too: **MyTimeMachine**
    (arXiv:2411.14521) personalises facial ageing from **as few as 50 personal photos spanning 20–40 years**,
    and reports that *global* ageing priors produce plausible but **non-lookalike** results — personalisation
    is what restores likeness `[paper]`.

11. **For subjective targets ("eye bags", "rib flare"), a validated ordinal photonumeric scale may beat a
    geometric measurement — and those scales come with published reliability.** Aesthetic dermatology has
    formally validated infraorbital-hollow scales with **weighted κ 0.79 intra-rater / 0.70 inter-rater**
    (Allergan Infraorbital Hollows Scale, *Dermatol Surg* 2016) and **ICC 0.78–0.86 intra / 0.91–0.98 inter**
    live, 0.76–0.82 / 0.86–0.91 from photographs (AIRS, *Dermatol Surg* 2017) `[paper]`. A geometric
    eye-bag metric we invent has *no* such pedigree. See §7.4 — and note the stronger idea there: replace
    absolute rating with **pairwise comparison of the user's own photos**.

---

## 1. PART 1 — The personalisation thesis: where this pattern already exists

The claim under test: *a one-time calibration cost buys months of cheap, low-friction, and — critically —
**drift-stable** measurement.* The second property is the whole product. I looked for instances of the
pattern in eleven disciplines. Ranked by how much evidence they give us.

### 1.1 Within-subject template estimation (neuroimaging) — the canonical proof — **ADOPT the architecture**

**What it is.** FreeSurfer's longitudinal stream (`recon-all -long`, built on `mri_robust_template`)
constructs an **unbiased, robust within-subject template** across *all* of a subject's timepoints using
**inverse-consistent** robust registration, then initialises skull-stripping, Talairach transform, atlas
registration, spherical surface registration and parcellation for every timepoint from that common template.
Segmentation and surface reconstruction are then allowed to evolve freely — "higher precision is achieved
solely by common initialization" `[paper]`.

**Why it matters here, precisely.** The authors' framing is the same as our Overriding Principle 1: they are
not chasing absolute anatomical accuracy, they are chasing the ability to detect *within-person change*. And
they document the failure mode we must avoid: **processing timepoints independently introduces bias into
longitudinal analysis**, and asymmetric treatment of timepoints (e.g. always registering later scans to the
first) introduces a *directional* bias that masquerades as real change.

**Quantified?** The abstract-level claim is "significantly more reliable … significantly increases
reliability and statistical power". I attempted to fetch the full PDF for the effect sizes and the PDF
extraction failed (the file is 1.5 MB and returned structural data only). **REPEATABILITY: the direction and
significance are published; the exact percentage improvement is NOT captured in this session.** Follow-up:
<https://www.sciencedirect.com/science/article/abs/pii/S1053811912002765>.

**Product translation.**
- Never process capture *N* independently. Always initialise from the personal template.
- Build the template from *all* sessions and **rebuild it as sessions accrue** — do not privilege session 1.
- Any registration used must be inverse-consistent, or the trend line acquires a sign-biased artefact.
- This is a *pure software* win with **zero additional user friction**. It is probably the highest
  benefit-per-unit-friction item in this entire document.

**Related, newer:** "Learning to Compare Longitudinal Images" (arXiv:2304.02531) — a learned
change-detector operating on image *pairs*, explicitly designed to avoid the independent-processing bias.
`NOT READ IN FULL THIS SESSION.`

### 1.2 Calibration transfer / instrument standardization (chemometrics) — **ADOPT the concept, port the maths**

Chemometrics has the cleanest formalisation of "the same subject, measured on a different instrument or in a
different session, must land on the same scale." From the reviews `[paper/review]`:

| Family | Mechanism | Standardization samples needed | Human-measurement analogue |
|---|---|---|---|
| Robust calibration by design | Train the model on data pooled across many instruments so it never depended on one | none at transfer time | Train on many phone models / lighting conditions up front |
| Slope-and-bias correction | Fit `y' = a·y + b` on the *predictions* | very few (often 3–10) | The cheapest possible new-phone fix; one dual-device session |
| Direct Standardization (DS) | Global linear map between instrument response spaces | modest | Map new-camera features onto old-camera feature space |
| **Piecewise Direct Standardization (PDS)** | Local, windowed transformation matrix estimated from samples measured on *both* devices | "a few samples measured with both devices" | **The recommended pattern**: one session where the user captures with old and new phone back-to-back |
| Wavelet packet transform standardization (WPTS) | Transfer in a multi-resolution basis with entropy criteria | few | Transfer in a scale-space basis — matches the PSF/blur mismatch problem |
| Standard-free / orthogonal-signal-correction | Project out the instrument-varying subspace | none | Learn a nuisance subspace (device, lighting) and project it out |

**The framing gift.** Chemometrics distinguishes *making the model robust* from *correcting the signal* from
*correcting the prediction*. Our product should do all three at different layers, and the taxonomy has no
place to put that decision today.

**Failure modes recorded in the literature** (kept because the mandate asks for negative results): calibration
transfer degrades when the new instrument's response is not a smooth function of the old one; when the
standardization samples do not span the range of interest; and when the difference is not instrumental at all
but a genuine change in the analyte. All three have exact human analogues (a phone with a fundamentally
different pipeline e.g. aggressive computational photography; a transfer session done at one body state; a
transfer session done while the body was actually changing).

**Direct product consequence, stated plainly:** *the day the user upgrades their phone, their entire history
becomes suspect unless a transfer step exists.* This is a real, foreseeable, high-frequency product event
(2–4 year device cycles) and it is **absent from the capability taxonomy entirely**. It is arguably the
single most likely cause of a product-destroying phantom trend.

### 1.3 Few-shot / one-shot avatar personalisation on top of a universal prior (graphics) — **ASSESS**

The dominant modern pattern: train a **generalisable prior** on many identities, then **specialise** it to
one person from a tiny capture. Verified this session via the arXiv API:

| Method | arXiv | Date | Personal data required | What the prior buys |
|---|---|---|---|---|
| **Authentic Volumetric Avatars from a Phone Scan** (Cao et al., Meta, SIGGRAPH 2022) | — | 2022 | "a short mobile phone capture" | Architecture "avoids directly modeling the entire manifold of human appearance", generating a model "that can be specialized to novel identities using only small amounts of data" `[paper]` |
| One2Avatar | 2402.11909 | 2024-02 | "only a single or a few images per user" | Generative prior trained on **2,407 subjects** `[paper]` |
| HeadGAP | 2408.06019 | 2024-08 | few in-the-wild images | Generalisable Gaussian priors from large multi-view data → "fast head avatar personalization" `[paper]` |
| FFAvatar | 2605.15320 | 2026-05 | few unposed portraits; **500 optimisation steps ≈ 10 s** | Pretraining on **>1M identities** `[paper]` |
| 3DRealHead | 2604.13171 | 2026-04 | "a few pictures of themselves" | Style U-Net prior on NeRSemble |
| PFAvatar | 2511.12935 | 2025-11 | everyday outfit photos; **5 min personalisation, 48× speedup** | Pre-trained diffusion/ControlNet |
| Alldieck et al., *Video Based Reconstruction of 3D People Models* | 1803.04758 | 2018 | **single monocular video of a person turning**, smartphone or webcam | "3D model fits with **5 mm accuracy** also for clothed people" `[paper]` |

**Honest assessment for our product.** These are *appearance* personalisation systems, optimised for
photorealism and drivability, not for metrological stability. **REPEATABILITY: no published test–retest data
found for any of them.** None reports what happens if you re-enrol the same person a week later and compare
the resulting geometry. That is the number we need and it does not exist. Their value to us is
**architectural**, not as components:

> The universal-prior-plus-tiny-specialisation pattern is *the* dominant shape of modern personalisation, it
> works at "a few images / 10 seconds" scale, and the field has independently converged on it from six
> directions. It is safe to design around. It is not safe to assume any specific published model is stable
> enough to measure with.

Alldieck 1803.04758 is the outlier worth a probe: it is the closest thing to "one careful video → personal
metric template", at claimed 5 mm, on commodity hardware, from 2018 — i.e. cheap to reproduce.

### 1.4 Test-time optimisation and test-time adaptation (ML) — **TRIAL, with a strong caveat**

Two distinct things that the literature confusingly merges:

- **Test-time *optimisation* (TTO)** — per-sample or per-sequence refinement of an estimate by minimising a
  reconstruction/consistency loss at inference. Verified examples: "Uncertainty-Aware Testing-Time
  Optimization for 3D Human Pose Estimation" (2402.02339) reports **5.5% improvement on Human3.6M**
  `[paper]`; "Meta-Learned Adaptive Optimization for Robust Human Mesh Recovery" (2603.26447) reports
  **10.3 MPJPE reduction on 3DPW** `[paper]`; "Incorporating Test-Time Optimization into Training with Dual
  Networks" (2401.14121).
- **Test-time *adaptation* (TTA)** — updating model parameters online against a shifted test distribution.
  Surveys verified: "A Comprehensive Survey on TTA under Distribution Shifts" (2303.15361, updated
  2024-12); "Beyond Model Adaptation at Test Time: A Survey" (2411.03687, **>400 papers**); "Continual
  Test-Time Adaptation in Computer Vision" (2607.08164, 2026-08) which is explicitly about **preventing
  catastrophic forgetting and error accumulation** in continual TTA.

**THE CAVEAT, AND IT IS FATAL IF IGNORED.** TTA changes the measuring instrument as a function of the data
being measured. In a longitudinal product this is not a bug-shaped risk, it is a *guaranteed* source of
drift: the model adapts toward the user's recent appearance, so genuine slow change is progressively
absorbed into the model and **the reported trend flattens toward zero**. The continual-TTA literature's own
central problem — error accumulation and forgetting — is our contraindication.

**Recommended discipline:**
- TTO **within a session** to sharpen a single measurement: acceptable, because it is a deterministic
  function of that session's pixels and is reproducible.
- TTA **across sessions** that mutates the measurement model: **forbidden**, unless the adapted state is
  versioned and every historical measurement is re-run under the new state ("reprocess-all-on-model-change").
- **Corollary the product must adopt regardless:** *any* model change — TTA, a shipped update, a new backbone —
  invalidates the historical series unless all history is reprocessed. This is the software analogue of
  §1.2's new-phone problem and it deserves an architectural invariant: **measurements are (pixels, model
  version, personal template version) → value, and the tuple is stored.**

### 1.5 Subject-specific calibration in BCI (neurotech) — **ASSESS the alignment maths**

EEG BCIs need per-subject calibration; the field's response is **alignment**: transform each
subject's/session's data so distributions coincide before a shared decoder is applied. **Euclidean
Alignment** (2020) and Riemannian tangent-space alignment are the standard. A 2025 reassessment
("Revisiting Euclidean Alignment for Transfer Learning in EEG-Based BCIs", arXiv:2502.09203, published
*J. Neural Eng.* 2025) evaluated **18 databases / 349 subjects / 3 paradigms** and found significant
improvement for ERPs and **no deterioration** for motor imagery and SSVEP `[paper]`. A Riemannian transfer
method for c-VEP BCIs reports reduced training time `[paper]`, *Sci Rep* 2022.

**Transferable idea, not transferable code.** The structural insight is: **align the *second-order
statistics* of today's session to a reference before decoding.** For us that is: whiten/align today's
capture's feature distribution (illumination statistics, colour covariance, texture-energy covariance) to
the enrolment session's, using a reference matrix estimated per-session from the *whole* image rather than
per-pixel. It is cheap, closed-form, and it is a *session-level* correction, which is exactly the class of
error the mandate calls fatal. `pyRiemann` is the reference implementation family — **licence not verified
this session.**

### 1.6 Normative modelling with per-individual deviations (clinical neuroscience) — **ASSESS**

Normative modelling fits a population model of a measure as a function of covariates (age, sex, site) and
reports **per-individual deviation scores (z-scores / centiles)** — growth charts, generalised. Verified
examples: "Normative Modelling in Neuroimaging: A Practical Guide" (2509.07237, updated 2025-10);
"A Bayesian Longitudinal Spatial Normative Model for Individualized Brain Deviation Mapping"
(2605.14565, 2026-05); Brain MoNoCle (2406.01107), an open web platform with pre-trained models
<https://cnnplab.shinyapps.io/BrainMoNoCle/>; Gaussian-process tensor regression normative models
(1808.00036).

**Why this belongs on the personalisation axis.** It is the **cold-start** half of the thesis. Before the
user has any history, the only prior available is a population one, and normative modelling is the mature
way to (a) place a new user on a population curve given a few covariates, and (b) hand off smoothly to a
personal prior as their own history accumulates. The Bayesian framing makes the handoff principled:
population prior → posterior shrinks toward personal data as n grows (partial pooling / empirical Bayes).

**Quantified benefit for us:** none found. `REPEATABILITY: no published data found` for normative-model
deviation scores as a *repeated* measure. The field reports cross-sectional deviation validity, not
test–retest of the deviation.

### 1.7 Personalisation from the user's own photo history (graphics) — **TRIAL for cold-start**

- **MyTimeMachine** (arXiv:2411.14521, 2024-11). Personalised facial age transformation. **~50 personal
  images spanning 20–40 years**; combines a global ageing prior with an Adapter Network over StyleGAN2 and
  three bespoke losses (personalised ageing, extrapolation regularisation, adaptive w-norm). Headline
  finding for us: global ageing methods are "realistic and plausible" but **fail to preserve likeness at the
  target age**; personalisation is what fixes it `[paper]`.
- **Person Recognition in Personal Photo Collections** (1509.03502 / 1710.03224) — recognising the same
  person across years of casual photos with "great changes in appearance", occluded faces, different
  clothing `[paper]`. This is the *indexing* problem for a camera-roll mining feature.
- Predecessors I could **not** re-verify this session because they predate arXiv-indexed CV and the search
  budget was gone: Kemelmacher-Shlizerman's *Exploring Photobios* (SIGGRAPH 2011) and *Total Moving Face
  Reconstruction* (ECCV 2014), both of which build temporally-ordered, aligned models of one person from
  their unstructured personal photos. `NOT VERIFIED THIS SESSION` — but they are the direct ancestors of the
  camera-roll idea and worth 20 minutes of a future agent's time.

### 1.8 Opportunistic screening (radiology) — **the correct name for the camera-roll idea**

Radiology's *opportunistic screening* means: extract a measurement from imaging acquired for an unrelated
purpose. Verified this session: AI-automated L3-level analysis extracts skeletal muscle index (with
attenuation in HU), visceral adipose tissue area, subcutaneous adipose tissue area, visceral-to-subcutaneous
ratio and hepatic attenuation from routine CT; one cohort used **CT colonography scans of 9,223 asymptomatic
adults acquired 2004–2016**, with median ~9-year outcome follow-up, purely opportunistically `[paper]`
(PMIDs 40593410 / 40631924 / 38995381).

**Why this matters for cold-start.** It reframes the camera roll from "a nice extra" to "a recognised
methodology with a name, a literature, and known caveats". The known caveats transfer almost verbatim:

| Radiology caveat | Our analogue |
|---|---|
| Scan protocol varies (kVp, slice thickness, contrast phase) → measurements not comparable without harmonisation | Camera model, focal length, computational-photography pipeline, lighting all vary photo-to-photo |
| Patient positioning varies | Pose, distance, expression vary wildly |
| Selection bias — scans exist because something prompted them | Photos exist because the user liked how they looked, or because it was an event. **The camera roll is systematically non-random**, and probably biased toward flattering images |
| The measurement was not the reason for the scan → no quality gating happened | No quality gating happened |

**The selection-bias point is the killer and I want it recorded loudly.** A personal photo archive is a
*self-selected* sample. Any trend extracted from it is confounded by changes in what the user chose to
photograph. Use it for **cold-start priors** (identity, rough shape, colour statistics, a prior on the
user's habitual capture geometry) — **never** as a source of trend measurements without an explicit
selection model. `[inference, but strongly grounded]`

### 1.9 Speaker/writer adaptation analogues — **CONCEPT ONLY, unverified**

The mandate asked for these explicitly. Speech recognition's classical adaptation stack — MLLR/CMLLR
(constrained maximum-likelihood linear regression), feature-space MLLR, i-vectors / x-vectors as speaker
embeddings appended to every frame, and speaker-adaptive training — is the *original* mass-market instance
of "a few seconds of enrolment reweights a population model into a personal one", and MAP adaptation gives
the exact Bayesian interpolation between population and personal statistics as enrolment data grows.
Handwriting recognition has the same literature as *writer adaptation*.
**`NOT VERIFIED THIS SESSION` — the search budget was gone before I could pull primary sources, and I will
not assert numbers from memory.** Flagged in §12 as a genuine remaining gap. The reason it is worth doing:
speech adaptation is the one field that has *quantified the enrolment-length/benefit curve* to death
(seconds of enrolment vs WER reduction), which is precisely the curve §9 needs and currently estimates.

### 1.10 Personalisation in aesthetics/derm instrumentation — **the incumbent we are displacing**

Cosmetic efficacy trials achieve longitudinal sensitivity by *brute-force friction*: a fixed studio rig
(Canfield VISIA-CR and equivalents), chin rest, fixed lighting, cross-polarised and UV channels, and a
technician. That is the "personalisation" they buy — a per-subject fixed geometry, re-established manually
at every visit. **The strategic read: our personal-template + rephotography-guidance stack is an attempt to
buy the same invariance in software.** Their reproducibility data is the bar. `NOT VERIFIED THIS SESSION` —
I did not obtain VISIA-CR reproducibility figures; listed in §12.

### 1.11 What personalisation is quantified to buy — the honest answer

The mandate asked: does personalisation turn 3 cm into 1 cm, and does it turn a drifting error into a stable
one? **After this session I can answer the second question and not the first.**

| Question | Evidence found | Verdict |
|---|---|---|
| Does a personal prior reduce *absolute* error? | Only indirect: TTO gains of 5.5% (H36M) and 10.3 mm MPJPE (3DPW) `[paper]`; Alldieck's 5 mm from personal monocular video `[paper]`; avatar work reports likeness not millimetres | **Weak, indirect, and mostly about the wrong quantity.** |
| Does a personal template reduce *drift and processing bias* across sessions? | **Yes, and this is the well-evidenced part.** FreeSurfer longitudinal stream: significantly higher reliability in test–retest, simulated noise and simulated atrophy; documented bias from independent per-timepoint processing `[paper]`. Chemometrics: calibration transfer exists precisely because instrument drift destroys cross-session comparability `[paper]` | **Strong, in the discipline that cares about exactly our problem.** |
| Do the CV/graphics personalisation methods report test–retest? | **No.** Zero of the seven avatar/mesh papers surfaced report re-enrolment stability | `REPEATABILITY: no published data found` |

**So the defensible claim to build the product on is not "personalisation makes us more accurate". It is
"personalisation makes us *stable*, and stability is the product."** That is a stronger and more honest
claim, and it happens to be the one Overriding Principle 1 asks for.

---

## 2. PART 2 — Friction-reduction technology

Valued for making capture easy, not for benchmark accuracy.

### 2.1 Rephotography guidance — **ADOPT (highest-value single friction item)**

Covered in §0.8. Additional detail verified from the paper PDF: the system estimates **camera pose in real
time** as the user moves, translates the 6-DoF correction into **two 2D arrows** on screen, and requires a
reference image plus a deliberately **wide-baseline second image** to break monocular scale ambiguity. The
user study shows guided users reach markedly closer alignment than unguided `[paper]`. I was unable to
extract the exact error units from the PDF (the fetch summarised rather than tabulated); **the direction and
significance are confirmed, the magnitude is not.**

**Why this is the top item.** Every downstream capability — registration, appearance normalisation,
foreshortening correction, patch correspondence — gets cheaper if the second photo is taken from nearly the
right place. It converts an *inference* problem into a *user-interface* problem, and users are much better
at following an arrow than algorithms are at undoing a 30° viewpoint change. It is also almost free in
compute terms relative to reconstruction.

**Modern implementation route (2026):** ACE-style relocalisation (§0.9) against a one-time personal map
gives the same guidance signal with better robustness, at the cost of a restrictive licence. A
classical alternative: store the enrolment image's ORB/SIFT features + a sparse 3D point set, do PnP against
it live. **This is a build item, not a buy item** — the classical version is ~500 lines and has no licence
problem.

### 2.2 Pre-capture quality gating — **ADOPT the standard, build the implementation**

ISO/IEC 29794-5 + OFIQ (§0.7). The product-shaping insight is not the code, it is the **contract**:

> *A quality score is only meaningful if it is predictive of downstream task performance.*

NIST's FATE Quality (SIDD) campaign evaluates quality algorithms specifically on whether they **assign low
scores to images that will fail** `[standard]`. For us, "downstream task" = "measurement repeatability", so
the correct product design is:

1. Estimate quality **before** committing a measurement to the series.
2. Ask the user to retry — *retry is nearly free; a bad datapoint is expensive forever*.
3. If retry fails, record the measurement **with an inflated uncertainty**, not silently.
4. Calibrate the quality→uncertainty mapping empirically on the user's own repeat captures.

**Component verdicts.** OFIQ code MIT `[verified]`; OFIQ **model weights on a separate ISO portal with
separately-documented licences** `[verified from LICENSE.md]` — do not assume redistributable, and note
GitHub reports `NOASSERTION`. The ~20 named quality components (illumination uniformity, head pose,
sharpness, eyes open, and per the BSI page "over 20") are directly reusable as a **checklist** even if we
implement them ourselves. Adjacent literature verified: "A Study on the Impact of Face Image Quality on Face
Recognition in the Wild" (2307.02679); **"Radial Distortion in Face Images: Detection and Impact"
(2501.07179)** — the latter is important to us because selfie-distance lens distortion is a
*pose-correlated* error, i.e. exactly the fatal class.

**Adjacent industry not otherwise in the taxonomy:** ID-document and cheque-capture SDKs (Microblink,
Regula, Onfido and similar) have shipped auto-trigger, glare detection, blur detection and pose gating to
hundreds of millions of consumers. `NOT VERIFIED THIS SESSION` — listed in §12 as a UX-pattern mining
target, not a component.

### 2.3 Flash / no-flash as free illumination normalisation — **TRIAL, cheap, underexplored**

Verified: **FlashNormal — "Detailed Surface Normal Estimation from Flash and No-Flash Images"**
(arXiv:2608.25360, 2026-08-26) uses the **smartphone flash as a controlled light source**, exploiting
"flash-induced shading variations" with curvature-guided enhancement to recover fine geometric detail and
mitigate shape–reflectance ambiguity `[paper]`.

**Why this is a big deal for friction.** A flash/no-flash *pair* costs the user ~0 extra seconds and buys:
- an illumination channel whose geometry is **known and fixed** (the flash is co-located with the camera,
  at a known-ish distance from the subject), so it is **independent of ambient lighting** — the single
  biggest nuisance variable in skin and periorbital measurement;
- near-field photometric-stereo-like normal information → surface relief (wrinkle depth, under-eye
  puffiness) rather than just colour;
- a difference image (flash minus ambient) which is close to a **pure reflectance × 1/r² image**, giving both
  albedo normalisation *and* a distance cue.

Classical antecedent: flash/no-flash image pairs (Petschnigg et al. / Eisemann & Durand, SIGGRAPH 2004) —
`NOT RE-VERIFIED THIS SESSION`.

**Browser caveat that the capture dossier already owns:** the `torch` constraint's availability in Safari is
the gating question. Cross-reference `capabilities/capture/CAPTURE.md §3.21`. Flagged rather than
duplicated.

### 2.4 Mirror-assisted capture — **ASSESS; weaker than hoped**

Hypothesis: a bathroom mirror gives a second virtual viewpoint for free, i.e. single-shot stereo without a
helper. What the literature actually offers, verified:

- **"Catadioptric Stereo on a Smartphone"** (arXiv:2109.11872, 2021) — requires **a 3D-printed adapter with
  planar mirrors**. Hardware. Violates our friction rules.
- **"Camera Calibration and Stereo via a Single Image of a Spherical Mirror"** (arXiv:2409.16386, 2024) —
  requires a spherical mirror in scene. Hardware.

**Negative result, recorded as such:** I found **no** work on using an *ordinary wall mirror the user
already owns* as a calibrated second view for human measurement. The physics is sound (a planar mirror is a
virtual camera reflected about the mirror plane; the mirror plane and hence the virtual extrinsics can be
recovered from the reflection of the phone itself, which is a known-size planar object visible in frame).
This is a **genuine white space** — and note it composes beautifully with the room-as-rig idea (§2.6):
the mirror is a fixed plane in the room map. Novelty is also a risk signal: nobody has done it, possibly
because mirror surface quality, mirror-plane estimation error, and the fact that the phone occludes the
face all bite. **Worth one weekend probe, not a roadmap commitment.**

### 2.5 Next-best-view / value of information — **ADOPT the framing, build the simplest version**

The mandate's "ask for one extra view only when needed" is a mature field. Verified this session (arXiv
API), a representative sample of ~20 hits:

| Paper | arXiv | Mechanism |
|---|---|---|
| Active Implicit Object Reconstruction using Uncertainty-guided NBV | 2303.16739 | Entropy of occupancy field → information gain, gradient-descent view optimisation |
| NeU-NBV | 2303.01284 | Uncertainty in image-based neural rendering guides where to measure next |
| Uncertainty Guided Policy for Active Robotic 3D Reconstruction (NeRF) | 2209.08409 | Ray-based volumetric uncertainty as entropy of weight distribution |
| A Bayesian Approach for **Task-Specific** NBV with Uncertain Geometry | 2605.05095 | **Bayesian decision theory**: pick the view that best serves the *downstream task*, not reconstruction quality |
| GO-PRE | 2607.29037 | Maximise reduction in marginal predictive entropy over a *target* view manifold |
| Instant Uncertainty Calibration of NeRFs (meta-calibrator) | 2312.02350 | **Calibrating** the uncertainty so NBV decisions are trustworthy |
| Density-aware NeRF Ensembles | 2209.08718 | Epistemic uncertainty via ensembling |
| Pred-NBV | 2304.11465 | Shape *prediction* + information gain + control effort |

**Two of these are disproportionately relevant.** 2605.05095 (task-specific Bayesian NBV) is the right
formulation for us: we do not want a good mesh, we want a low-variance *waist circumference*, and those
imply different next views. And 2312.02350 (uncertainty calibration) encodes the trap: an uncalibrated
uncertainty makes NBV *worse than a fixed protocol*, because it asks for extra views at the wrong times and
burns the user's patience budget on nothing.

**Recommended minimal implementation, no neural rendering required `[inference]`:** propagate the personal
template's parameter covariance through the measurement functional analytically; if the resulting posterior
SD for *this specific requested metric* exceeds the user's established RCV (§3.1), request one extra view
chosen from a small fixed menu (¾ left, ¾ right, closer) by expected variance reduction. This is a
~200-line Bayesian calculation, not a research programme, and it is the honest version of "adaptive
friction".

### 2.6 The room as a calibration rig (visual relocalisation) — **ASSESS; strongest new capture idea**

Covered in §0.9. Additional verified context: ACE trains scene-specific heads on top of a **scene-agnostic
pretrained encoder** in "less than 5 minutes", up to **300× faster mapping** than prior scene-coordinate
regression, relocalising with RANSAC-PnP on dense predicted scene coordinates `[paper, arXiv:2305.14059]`.
Successors: ACE0 / Scene Coordinate Reconstruction (2404.14351) removes the need for pose priors, doing SfM
via incremental relocaliser learning; ACE-G (2510.11605) pre-trains on thousands of scenes for
cross-condition generalisation; Scene Coordinate Reconstruction Priors (2510.12387) adds 3D diffusion priors.

**Why it is transformative here.** It relocates the *entire calibration burden off the body and onto the
environment*, which is (a) rigid, (b) textured, (c) unchanging, (d) not privacy-sensitive in the way a body
is, and (e) **something the user does not have to pose**. Metric scale, absolute camera pose, and a
repeatable standing position all fall out of one 60-second room sweep that is repeated maybe twice a year.

**Blockers, stated:** ACE's licence is proprietary with a pending patent `[verified]`; pose accuracy in
cm/degrees was not extractable from the abstracts I fetched (`REPEATABILITY: not established in this
session`); and a bathroom is a **low-texture, specular, variably-cluttered** scene, which is close to the
worst case for feature-based relocalisation. A classical ORB-SLAM-style map or a simple AprilTag/printed
target on the wall (see §3.7, check standards) may be more robust and is unencumbered.

### 2.7 Novel-view synthesis / canonical-viewpoint normalisation — **HOLD**

The mandate lists "synthetic viewpoint normalisation to a canonical viewpoint" as a friction reducer. I
want to record a **contrarian position** rather than a survey, because I think this one is a trap:

Rendering the user to a canonical view means **hallucinating pixels that were never measured**, then
measuring the hallucination. The synthesis network's prior is a *population* prior, so its errors are
correlated with pose, expression and identity — precisely the "error term that moves with pose" that
Overriding Principle 1 calls fatal. Worse, the error is **systematically toward the population mean**,
which biases small personal deviations (the entire signal) toward zero.

**The exception that makes it safe:** if the synthesis is driven by the *personal* template (the user's own
prior scan) rather than a population prior, and the synthesised view is only used for **display and for
registration initialisation** — never as the substrate of the measurement — then it is fine and genuinely
useful. **Measure in the observed view; synthesise only to show the user, and to bootstrap correspondence.**
`[inference]`

### 2.8 Incremental rather than full re-reconstruction — **ADOPT, and it falls out of §1.1**

The within-subject-template architecture already implies this: a new session is a *fit to the existing
personal template*, with a small number of free parameters (rigid pose, a low-dimensional shape delta, an
appearance/illumination latent), not a from-scratch reconstruction. This is simultaneously:
- cheaper (seconds, on-device, browser-feasible),
- lower-variance (few free parameters → the estimator cannot wander),
- and **the reason the trend is trustworthy** (the same template, so the same systematic bias, cancels in
  the difference — Overriding Principle 1's "a stable +2 cm bias is fine").

**Per-capture nuisance latents are the key trick, and graphics already validated it.** NeRF-in-the-Wild-style
**per-image appearance embeddings** absorb illumination/colour variation into a small learned code so the
underlying geometry stays shared across captures. `NOT RE-VERIFIED THIS SESSION` (search budget) but the
technique is well established and the *pattern* is what we need: **give every capture a small nuisance
vector whose job is to soak up everything that is not the body.** Anything not in that vector and not in the
shared template becomes signal — so the design of the nuisance vector *is* the design of the measurement.

### 2.9 Uncertainty-aware fallback and the "quality ladder"

Design rule, from §2.2 and §2.5: **never refuse to measure, and never record a bad measurement as a good
one.** Every capture produces `(value, σ, quality vector, protocol id, model version, template version)`.
The trend engine consumes σ. Low-quality captures still contribute — with wide error bars they simply have
little influence on the fitted trend. This is strictly better than the common product behaviour of
discarding, because discards are **non-random** (bad captures correlate with bad lighting correlates with
winter correlates with weight gain), and non-random discards create phantom trends.

---

## 3. NEW CATEGORIES THIS PASS SURFACED

Things absent from the stated capability taxonomy (capture/calibration, body mesh, face/head, skin, hair,
hands, feet, posture, segmentation/correspondence, depth/geometry, longitudinal registration,
statistics/uncertainty, goal compiler, vendors, licensing/patents, datasets).

### 3.1 Reference Change Value and biological variation (laboratory medicine)
The decision rule. RCV = 2^0.5 × Z × (CV_A² + CV_I²)^0.5, where CV_I is **within-subject biological
variation** and CV_A is analytical variation; a change smaller than RCV is not evidence of change. The EFLM
Biological Variation Database curates critically-appraised CV_I/CV_G estimates per measurand and
**auto-computes analytical performance specifications and RCVs** `[standard]`. The related
**index of individuality** (CV_I / CV_G) tells you whether population reference ranges are useful for an
individual at all — when it is low, *only the person's own baseline is informative*, which is our entire
product thesis expressed in a 1970s clinical-chemistry statistic.
Sources: <https://www.eflm.eu/upload/publications/2030-2024-ClinChemLabMed-Sandberg-et-al.pdf.pdf>;
<https://academic.oup.com/clinchem/article/71/2/307/7874401> (estimating RCVs from routine data, *Clin
Chem* 2025); <https://www.westgard.com/clia-and-quality-regulation-requirements/quality-requirements/biodatabase1.html>
**Gap found:** I could not locate CV_I estimates for *body* measures (weight, waist circumference) — a
targeted PubMed search returned only irrelevant hits. `REPEATABILITY: no published within-subject biological
variation data found for anthropometric measures in this session.` This is a real hole; see §12.

### 3.2 Gage R&R / Measurement Systems Analysis / ndc (industrial metrology)
Decomposes total observed variation into part variation, **repeatability** (same operator, same part,
equipment variation) and **reproducibility** (operator/appraiser variation). AIAG thresholds: %GRR <10%
acceptable, 10–30% marginal, >30% unacceptable; **ndc ≥ 5** required `[standard]`. Research note verified:
ndc and %GRR "are not independent … linked by an exact relationship" (*Measurement*, 2013), so quoting both
is redundant — quote ndc, it is the interpretable one.
**Product translation:** our "operator" is the *user*, our "part" is the *body on a given day*, and
reproducibility is **capture-protocol variation**. A Gage R&R study over our own protocol ladder is the
single most informative experiment this product could run, and it is entirely doable at home with one
person and 30 captures.
<https://www.1factory.com/quality-academy/guide-gage-r-and-r.html>,
<https://www.sciencedirect.com/science/article/abs/pii/S0263224113001760>

### 3.3 Calibration transfer / instrument standardization (chemometrics) — §1.2

### 3.4 Relative radiometric normalization + pseudo-invariant features (remote sensing) — §0.5
Also brings: **change-detection** methodology as a discipline, and time-series break detection (LandTrendr /
CCDC / BFAST families). `NOT VERIFIED THIS SESSION` for the specific algorithms, but the RRN/PIF core is
verified. Key transferable assumption, stated so it can be tested: RRN assumes "the relationship between
the at-sensor radiances recorded at two different times from regions of constant reflectance is spatially
homogeneous and can be approximated by linear functions" `[paper]`. For skin, "spatially homogeneous" is
questionable across face vs limb, which suggests **per-region** normalisation.
Known failure mode from the literature, directly relevant: RRN methods are "mainly developed for bi-temporal
images and are limited to time-series … finding features that are maintained through the whole period of
time becomes arduous" `[paper]`. Our version of that is: **which patch of the user's skin is genuinely
invariant over 12 months?** Possibly none. Candidate answer: use the *sclera* and *teeth* (near-neutral,
biologically stable) — the dental shade-matching literature (§3.9) is the place to check.

### 3.5 Difference imaging / optimal image subtraction (astronomy) — §0.6
Alard–Lupton convolution-kernel PSF matching, ZOGY, and the regularisation literature for kernel bases
(arXiv:1202.2902). Also verified: a ConvNet that absorbs the whole pipeline — "image registration,
background subtraction, noise removal, psf matching, and subtraction" — into one network
(arXiv:1710.01422). And a subtlety worth stealing: arXiv:1004.2166 shows it is better to **separate
photometric alignment from PSF matching** rather than fold both into one kernel.

### 3.6 Biometric sample quality assessment as a standard (ISO/IEC 29794-5, OFIQ, NIST FATE) — §0.7, §2.2

### 3.7 Check standards / control artefacts and SPC on the instrument (metrology + quality engineering)
A distinct idea from "calibrate once": periodically re-measure a **known, unchanging artefact** and chart
the result to detect *pipeline* drift independent of *body* change. Concretely: ship a printable target (or
use a credit card, or a specific tile in the user's bathroom), have the user capture it once a month, and
run an **individuals (I-MR) control chart / CUSUM / EWMA** on the measured dimension and colour. If the
check standard moves, the body measurements from that period are suspect and can be flagged retrospectively.
**This separates "did I change?" from "did the measuring system change?" — a distinction the product
currently has no way to make.** `[inference; the SPC and check-standard machinery is standard metrology
practice]`

### 3.8 Validated photonumeric ordinal severity scales (aesthetic dermatology) — §0.11, §7.4
With verified reliability numbers (weighted κ 0.79/0.70; ICC 0.78–0.86 / 0.91–0.98) — better-evidenced than
any geometric eye-bag metric we could invent.

### 3.9 Smartphone colour/shade metrology (prosthodontics)
Dental shade matching is a mature smartphone-colorimetry literature with real repeatability data. Verified:
- Tew et al., *Int J Prosthodont* 2023 — "higher repeatability … in the virtual [smartphone] technique than
  the conventional technique, with higher intra-rater and inter-rater reliability", improvement significant
  at P<.001 `[paper]`.
- Vohra & Shenoy, *Cureus* 2024 — smartphone ΔE = **12.09**, the *lowest precision* of four methods tested;
  ICCs 0.885–0.992 across L*a*b* `[paper]`. **Contradicts the above and is kept.**
- Tam & Lee, *J Prosthodont Res* 2017 — top-1 accuracy 0.86–0.97, top-3 0.98–1.00, at 4000 K, 14–20 cm, no
  flash `[paper]`.
- Morsy & Holiel, *Syst Rev* 2023 meta-analysis — smartphone showed the greatest mean difference vs visual,
  ΔE −2.98 (95% CI −3.37 to −2.59) `[paper]`.
**Reading:** smartphone colour is *repeatable* but not *accurate*, and it is only repeatable under
controlled lighting. Since we need repeatability and not accuracy, this is encouraging — conditional on the
lighting being controlled, which argues for §2.3 (flash) and §3.4 (self-referential normalisation).

### 3.10 Image-based plant phenotyping (PlantCV and the phenotyping field)
The closest methodological sibling to our product that exists: repeated cheap images of the *same
individual* over time, with reference objects for scale and colour, producing growth trajectories. PlantCV
is modular and multi-modal — "standard RGB colour images ('VIS'), grayscale (NIR), thermal infrared,
chlorophyll fluorescence ('PSII'), and hyperspectral ('ENVI')" `[docs, verified]` —
<https://docs.plantcv.org/en/stable/>. **I could not verify from the landing page** whether it ships
colour-card correction, size-marker scaling or time-series tooling; the docs excerpt did not cover it and
`NOT VERIFIED THIS SESSION`. The **licence was also not visible** on the landing page. Worth a proper look:
the field has solved "cheap repeated imaging of one individual with a reference card" at scale, on a budget,
in the open.

### 3.11 Biometric template ageing / longitudinal recognition (how fast a personal prior goes stale) — §8

### 3.12 Visual relocalisation / scene coordinate regression as a calibration substrate — §2.6

### 3.13 Computational rephotography as a capture UX primitive — §2.1

### 3.14 Opportunistic screening as the framing for camera-roll mining — §1.8

### 3.15 Subject alignment methods from BCI (Euclidean/Riemannian alignment) — §1.5

### 3.16 Digital Image Correlation (experimental mechanics)
Full-field displacement/strain measurement by tracking natural or applied speckle texture between images.
Verified for skin specifically: arXiv:1302.3022 (DIC for 2D strain in excised human skin) and arXiv:2301.03419
("Evaluation of Image Registration for Measuring Deformation Fields in Soft Tissue Mechanics" — compares
non-rigid registration against standard DIC, **using natural tissue texture rather than applied speckle**)
`[paper]`. **Why it is a new category and not just "registration":** DIC is a *metrology* discipline with
its own uncertainty quantification, subset-size/noise trade-offs and standards (the DIC Challenge, iDICs
Good Practices Guide). It answers "track this exact patch of my left forearm" more rigorously than optical
flow does, and it comes with the machinery to say *how uncertain the tracked displacement is*.

### 3.17 Test equating / linking (psychometrics) — `CONCEPT, NOT VERIFIED`
Psychometrics has a formal apparatus for placing scores from *different instruments or forms* onto a common
scale using a set of common items or a common-person design (equipercentile equating, IRT linking, Stocking–
Lord). This is structurally identical to §1.2's calibration transfer but with a different statistical
tradition and, notably, **a well-developed theory of how many common items/persons you need**. Listed here
because the *pairing* of chemometric calibration transfer with psychometric linking is a genuinely
non-obvious cross-reference for anyone building a multi-protocol measurement ladder. `NOT VERIFIED THIS
SESSION.`

### 3.18 Pairwise-comparison / forced-choice scaling (psychophysics) — see §7.4
Thurstone / Bradley–Terry / TrueSkill-style latent scaling from **2-alternative forced choice** judgements.
`CONCEPT — the underlying methods are standard; I did not fetch primary sources this session.` The reason it
belongs in this document is in §7.4: it is the one metric family whose noise does **not** move with pose and
lighting in the way absolute measurement does, because both stimuli in a comparison are the user's own
photos.

---

## 4. Compositions that remove a hard capability

Ranked by how much hard capability they delete.

| # | Composition | Replaces / removes the need for | Friction win | Risk |
|---|---|---|---|---|
| C1 | **Within-subject template + fit-not-reconstruct** (§1.1, §2.8): every session is a few-parameter fit to the user's own template, template rebuilt over all sessions with inverse-consistent registration | Robust per-session absolute reconstruction; a large part of "longitudinal registration" as a separate problem | Zero added user friction — it is purely an architecture choice | Template must be versioned; changing it invalidates history unless all sessions are reprocessed |
| C2 | **Room-as-rig relocalisation + one 60 s room sweep** (§2.6) | Metric depth sensing, per-session scale estimation, standing-position instructions, and arguably the whole monocular-scale problem | One 60 s sweep every ~6 months; daily capture unchanged | Low-texture/specular bathrooms; ACE licence is proprietary; must build classical alternative |
| C3 | **Rephotography guidance from the enrolment image** (§2.1) | Pose-invariant measurement; heavy view normalisation; novel-view synthesis | ~5–10 s of arrow-following per capture, and users are good at it | Fails if the user genuinely cannot reach the viewpoint (different room) — needs graceful degradation |
| C4 | **Pseudo-invariant own-skin normalisation** (§3.4) + **flash/no-flash pair** (§2.3) | Colour calibration card, controlled lighting, and most of "skin colour repeatability" | Zero (flash pair is one extra frame; PIF regions are chosen automatically) | Requires a genuinely invariant region; PIF assumption may fail over 12 months; `torch` availability in-browser is the gate |
| C5 | **PSF-matched difference imaging** (§3.5) for local patches | Absolute per-epoch measurement of small features (moles, eye bags, knuckles); focus/sharpness consistency requirements | Zero | Only gives *change*, not absolute value — fine, since change is what was asked |
| C6 | **RCV from the user's own duplicate captures** (§3.1) + **ndc reporting** (§3.2) | External accuracy validation, ground-truth datasets, and the entire "is our MAE good enough" question | One duplicate capture per session occasionally (a "measure twice" week) | Users must be persuaded to do the duplicate; mitigate by auto-capturing two frames every time and treating them as a repeat |
| C7 | **Calibration transfer on device change** (§1.2) | Resetting the user's history when they upgrade phones; per-device model zoo | One dual-device session (~2 min), once per device change | Needs the old phone to still exist — prompt *before* trade-in; degrade to slope/bias on population priors if not |
| C8 | **Photonumeric ordinal scale + pairwise comparison of own photos** (§7.4) | Geometric measurement of intrinsically fuzzy targets (eye bags, rib flare, "puffiness") | Lower — comparisons are fast and the user can do them | Ordinal, so no metric units; needs careful anti-anchoring UX |
| C9 | **Task-specific Bayesian NBV over a fixed 3-view menu** (§2.5) | A fixed expensive protocol for everyone | Most sessions stay at 1 view; extra views only when the posterior demands | Requires *calibrated* uncertainty or it degrades below a fixed protocol |
| C10 | **Check standard + I-MR/CUSUM chart** (§3.7) | Any need to trust the pipeline blindly; retrospective detection of a silent regression | One artefact photo per month | Users may lose the artefact; use a fixed feature of their own room instead |

**The composition that matters most is C1 + C3 + C6.** Personal template, guided re-capture, own-data-derived
change threshold. None of the three requires a model licence, cloud egress, special hardware, or a research
breakthrough. Together they deliver the product thesis.

---

## 5. Contradictions and negative results

Kept deliberately, per the mandate.

1. **Smartphone colour is both the most and the least repeatable method, depending on who you ask.** Tew 2023
   found smartphone shade matching *more* repeatable than the conventional clinical technique; Vohra & Shenoy
   2024 found the smartphone the *least* precise of four methods (ΔE 12.09). Both are `[paper]`. The likely
   reconciliation is lighting control, which is exactly the variable we cannot count on. **We should assume
   the pessimistic number until we measure our own.**

2. **Test-time adaptation is recommended by the ML literature and contraindicated by our thesis.** §1.4.
   A method that improves average accuracy on shifted data will, in a longitudinal product, absorb real
   change into the model. The mandate's Principle 1 and the ML field's default advice point in opposite
   directions here.

3. **Novel-view synthesis to a canonical viewpoint is listed in the mandate as a friction reducer; I argue
   it is a bias generator** unless personal-prior-driven and used only for display/initialisation (§2.7).
   This contradicts an assumption in my own brief.

4. **Personalisation's accuracy benefit is much weaker-evidenced than its stability benefit.** §1.11. If the
   product thesis is stated as "personalisation makes measurements more accurate", the literature does not
   support it. Stated as "personalisation makes measurements *comparable across time*", it is well
   supported. The pitch should be worded accordingly.

5. **SMPL's licence is more restrictive than "CC-BY 4.0" suggests, and the restriction lands exactly where
   we need it.** The SMPL licence page states SMPL-**Body** (mesh, skeleton rig, pose blendshapes, dynamic
   blendshapes) is CC-BY 4.0, while SMPL-**Model** — explicitly **"excludes shape blendshapes and tools to
   create 3D bodies using shape parameters"** — is not covered, and the model is protected by patents
   US10395411B2 / EP3314577A1 / WO2016207311A1 `[verified 2026-08-28,
   <https://smpl.is.tue.mpg.de/license.html>]`. **The shape space is the part a measurement product needs.**
   `capabilities/body/BODY.md §3.0` already owns this decision; I record it here only because the
   *permissive-looking-headline / restricted-substance* pattern recurs (OFIQ weights, ACE) and is worth
   naming as a class.

6. **The camera roll is a biased sample** (§1.8). It is a cold-start asset, not a trend source. Any
   marketing claim of "we can show you your last five years" is measuring the user's photographic habits at
   least as much as their body.

7. **Mirror-assisted capture has no literature for the no-hardware case** (§2.4). Every mirror/catadioptric
   paper found requires a purpose-built mirror rig. Either an opportunity or a warning.

8. **Every avatar personalisation paper reports likeness; none reports re-enrolment repeatability**
   (§1.3). The field's evaluation culture is orthogonal to our needs. Do not adopt their metrics.

---

## 6. Friction / capture-protocol economics — the information-per-unit-friction ladder

Uncertainty figures below are `[inference]` unless a source is attached; they are my calibrated estimates
built from the numbers this session verified plus the reliability figures the `body` and `capture` dossiers
already hold. **They are hypotheses for the Gage R&R study of §3.2, not results.** I have deliberately
expressed them as *test–retest SD* (which is what matters) rather than accuracy.

| # | Protocol | User time | Cognitive load | Needs | Makes measurable | Test–retest SD (est.) | Evidence base |
|---|---|---|---|---|---|---|---|
| P0 | **Passive: mine existing camera roll** | 0 s ongoing (one import) | none | photo access | Identity, coarse face shape, colour statistics, habitual capture geometry, *very* coarse weight trend | Unquantifiable; selection-biased | `[paper]` opportunistic-screening analogy §1.8; MyTimeMachine §1.7 |
| P1 | **One front selfie, arm's length, no guidance** | ~2 s | trivial | nothing | Face colour/redness deltas, eye region ordinal severity, coarse face width ratios | Colour: large unless normalised; ratios: moderate. **Distance-dependent lens distortion is a pose-correlated error** | `[paper]` arXiv:2501.07179 radial distortion in face images |
| P2 | **P1 + quality gate + flash/no-flash pair + rephotography arrows** | ~8 s | low | flash, prior reference image | Everything in P1 at materially lower variance; plus surface relief (puffiness, wrinkle depth) | The single biggest improvement per second spent | `[paper]` OFIQ §2.2; FlashNormal §2.3; Rephotography §2.1 |
| P3 | **Two photos, front + side, self-timer on a surface** | ~45–60 s | moderate (must set phone down, step back) | flat surface | Silhouette-based circumferences, posture, rib flare geometry | Vendor-verified protocol exists (3DLOOK: two photos, <3 min, hands-free voice mode) `[vendor]` | `[vendor]` <https://3dlook.ai/mobile-tailor/> |
| P4 | **Short turning video (~10–20 s)** | ~30–40 s | moderate | space to turn | Personal metric template; clothed-body geometry | Alldieck claims **5 mm** model fit from monocular video `[paper, arXiv:1803.04758]` — accuracy, not repeatability | `[paper]` |
| P5 | **Room sweep (one-time) + P2 daily** | 60 s once per ~6 months, then P2 | low after setup | textured room | Absolute metric scale, absolute camera pose, repeatable standing spot — for *all* subsequent captures | ACE maps in **<5 min**, relocalises in ms `[paper]` | `[paper]` arXiv:2305.14059 |
| P6 | **Dual-device transfer session** (on phone change) | ~2 min, once per device | low | old + new phone simultaneously | Preserves the entire history across an instrument change | PDS needs "a few samples measured with both devices" `[paper]` | `[paper]` §1.2 |
| P7 | **Careful multi-view enrolment scan** | ~90 s | high | space, patience, ideally a helper | The personal template itself: shape space, texture, landmark set, per-region invariance map | The one-time cost the whole thesis rests on | — |
| P8 | **Full turntable / studio / 360 rig** | minutes + hardware | very high | hardware | Marginal gain over P7 | — | **REJECT** — violates the friction principle outright |

**Information per unit friction, ranked (best first):**
**P2 ≫ P5 (amortised) > P0 > P1 > P6 (amortised) > P3 > P4 > P7 (amortised) ≫ P8.**

P2 wins because it costs ~6 extra seconds over the do-nothing baseline and removes three of the four dominant
nuisance variables (viewpoint, ambient illumination, image quality). P5 wins on amortisation: 60 seconds
twice a year, buying metric scale and pose on every subsequent capture, is the best trade in the table.

### 6.1 Recommended protocol ladder to ship

- **Onboarding (one time, ~4 minutes total, split across days so it never feels like 4 minutes):**
  P7 enrolment scan → P5 room sweep → **one tape measurement** the user enters manually (this anchors the
  metric scale to something physical and is the cheapest possible calibration artefact) → optional P0 camera-roll
  import for cold-start priors, clearly labelled as "context, not measurement".
- **Daily / on-demand:** **P2**. Always. One protocol, ~8 seconds, guided.
- **Adaptive escalation (§2.5):** if the posterior SD for the *specific requested metric* exceeds the user's
  RCV, request **one** extra view. Not a full protocol upgrade — one view.
- **Monthly:** check-standard capture (§3.7), 3 seconds, charted separately.
- **Quarterly:** a "measure twice" session — two independent P2 captures 10 minutes apart. This is how the
  user's *personal* CV_A gets estimated, which is what makes their RCV real rather than assumed. **This is
  the highest-value 20 seconds in the whole product** and it should be framed to the user as "recalibrating
  your sensitivity", not as extra work.
- **On device change:** prompt P6 **before** the old device is traded in. This prompt is time-critical and
  the product should trigger it from a "new device detected" signal.
- **Re-enrolment (P7) trigger:** see §8.

---

## 7. Four ideas the taxonomy has no place for

### 7.1 The measurement tuple, and reprocessing as a first-class operation
Every stored measurement should be `(raw capture, protocol id, model version, personal template version,
device id, quality vector) → (value, σ)`. The value is a *derived* quantity, recomputable. Then a model
update, a template rebuild, or a device transfer triggers **reprocessing of the entire history**, and the
displayed trend is always internally consistent. Without this, every improvement we ship creates a
discontinuity in every user's chart — a step change that looks exactly like a real body change. This is
FreeSurfer's lesson (§1.1) generalised to a shipping product. `[inference]`

### 7.2 The user is the operator, so reproducibility is a UX property
Gage R&R (§3.2) splits repeatability (equipment) from reproducibility (operator). In our product the
operator is the user, and their variation *is* the dominant term. This reframes capture UX from "nice to
have" to "the majority of the error budget". Rephotography guidance, quality gating and auto-trigger are
therefore not polish — they are **metrology**.

### 7.3 Estimate the personal invariant map, don't assume it
Which regions of *this* person are pseudo-invariant (§3.4) is itself something to learn from their history:
regions whose measured colour/texture varies only with the session-level nuisance latent, not with time, are
the good normalisation anchors. This is a small, cheap, entirely on-device computation that gets better with
every capture — a *second* personalisation loop layered on the shape template.

### 7.4 Pairwise comparison beats absolute measurement for fuzzy targets
For "are my eye bags improving?", the metrologically strongest move may be to **stop measuring** and start
comparing. Show the user (or an on-device model) two of their *own* photos and ask which is worse; fit a
Bradley–Terry / Thurstone latent severity per timepoint. Why this is good:
- **Both stimuli come from the same person and the same capture distribution**, so identity, skin tone and
  facial structure cancel — the comparison is *within-subject by construction*.
- Human and model 2AFC judgements have far lower variance than absolute ratings, and no anchoring drift over
  months (the classic failure of "rate your eye bags 1–5" over time).
- It composes with the validated photonumeric scales (§3.8): use the published anchors to *calibrate the
  latent scale into clinically meaningful units*, borrowing their κ 0.79 / ICC 0.78–0.86 reliability
  `[paper]` rather than inventing a metric with no pedigree.
- It fits the goal compiler: many natural-language questions ("is it improving?") are **ordinal comparison**
  questions, not metric ones. The compiler currently has no ordinal output type; it should.
`[inference, built on verified reliability data for the scales]`

---

## 8. How fast does a personal prior go stale?

The mandate asks for evidence. Here is what exists and what does not.

**Direct evidence — biometric template ageing.** The face-recognition community has run exactly this
experiment: enrol once, verify later, measure degradation vs elapsed time. Verified this session:
- "Face Recognition In Children: A Longitudinal Study" (arXiv:2204.01760, 2022) — "a statistically
  significant and **matcher independent decaying relationship**" between match score and age-gap,
  **detectable even at 6-month intervals** in children `[paper]`.
- "Longitudinal Evaluation of Child Face Recognition and the Impact of Underlying Age" (arXiv:2408.07225,
  2024) — **8 years** of data at **6-month** collection intervals `[paper]`.
- "Longitudinal Study of Child Face Recognition" (arXiv:1711.03990) — multilevel models over up to 6 years.
- "Mitigating Longitudinal Performance Degradation in Child Face Recognition Using Synthetic Data"
  (arXiv:2601.01689, 2026) — attributes drift to "rapid and nonlinear facial growth" `[paper]`.

**The pattern is unambiguous: templates decay continuously, at a rate proportional to the rate of underlying
physical change.** The child studies show the fast end. The adult end is much slower — Best-Rowden & Jain's
adult longitudinal face study is the canonical reference and `NOT VERIFIED THIS SESSION`.

**Indirect evidence:** MyTimeMachine works over **20–40 year** personal photo spans (§1.7), implying the
identity-level prior is stable over decades even as the appearance-level prior is not `[paper]`.

**The synthesis, and it is the important part `[inference]`:** a personal prior has **layers with different
half-lives**.

| Prior layer | What it encodes | Staleness driver | Suggested refresh |
|---|---|---|---|
| Identity / landmark topology | who this is, where the landmarks are | essentially none in adults | never |
| Skeletal proportions | limb lengths, frame width, bi-acromial breadth | none in adults (fracture/surgery aside) | never; re-anchor opportunistically |
| Soft-tissue shape space | circumferences, fat distribution | **body-mass change** | **event-driven, not time-driven** |
| Surface appearance / texture | skin colour, texture, hair | season, tan, ageing, hydration | continuously, via the per-session nuisance latent (§2.8) — never a full re-enrolment |
| Capture-geometry prior | how this user habitually holds the phone | new phone, new room | on device change (§1.2, P6) and on room change |

**Concrete recommendation:** do **not** ship "re-enrol every 3 months". Ship an **event-driven trigger**:
re-enrol (P7) when (a) the template's fit residual rises above its own historical control limits — i.e. an
SPC signal on the residual, §3.7 — or (b) a coarse proxy for body-mass change (user-entered weight, or the
silhouette area from routine P2 captures) moves beyond a threshold, or (c) device/room change. This is
strictly better than a calendar because it asks for the expensive thing **only when it has become
necessary**, which is the mandate's own next-best-view principle applied to the enrolment itself.

**Honest gap:** `REPEATABILITY: no published data found` on how fast a *body-shape* template degrades as a
function of weight change. The nearest evidence is the child-face-recognition rate-proportional-to-change
pattern, which is an analogy, not a measurement. Determining "how many kg of change before the template
must be rebuilt" is an **experiment we would have to run**, and it is a good one: it is cheap (simulate by
re-fitting old sessions with a stale template) and it directly sets a product parameter.

---

## 9. What I would build first, in order

1. **Within-subject template + inverse-consistent registration + reprocess-on-change** (§1.1, §7.1). No
   licence risk, no user friction, largest evidenced stability gain, and it is a precondition for everything
   below.
2. **P2 capture protocol**: quality gate → rephotography arrows → flash/no-flash pair (§2.1–2.3). This is the
   product's whole capture surface.
3. **Personal RCV from "measure twice" sessions + ndc as the headline honesty metric** (§3.1, §3.2). Ship
   "we can see changes larger than X" instead of "our accuracy is Y".
4. **Pseudo-invariant own-skin normalisation + per-session nuisance latent** (§3.4, §2.8).
5. **Calibration-transfer flow on device change** (§1.2, P6). Cheap to build, prevents a class of
   catastrophic phantom trends, and no competitor will have it.
6. **Check standard + control chart** (§3.7).
7. **Ordinal / pairwise-comparison metric family for fuzzy targets** (§7.4), calibrated against published
   photonumeric scale anchors.
8. **Task-specific Bayesian NBV over a 3-view menu** (§2.5), only once uncertainty is calibrated.
9. **Room-as-rig relocalisation** (§2.6) — highest ceiling, highest uncertainty; build the classical version,
   not ACE.
10. **Camera-roll import as cold-start prior only** (§1.8), with the selection-bias caveat surfaced *in the
    UI*, not just in the docs.

---

## 10. Licence and provenance audit for everything named here

Code licence and weights licence are separate columns, per workspace rules.

| Artefact | Code licence | Weights licence | Verified how | Verdict |
|---|---|---|---|---|
| OFIQ (BSI) | **MIT** (LICENSE.md, © 2024 BSI) | **Separate, per-subdirectory, downloaded from an ISO portal; "documented separately"** — GitHub reports repo as `NOASSERTION` | raw LICENSE.md + GitHub REST API, 2026-08-28 | **TRIAL the code; do not assume the weights are redistributable.** 121★, last push 2026-06-18, 6 open issues |
| Niantic ACE | **Bespoke Niantic licence, "Patent Pending. All rights reserved."** | Same licence covers `ace_encoder_pretrained.pt` | repo page, 2026-08-28 | **HOLD** — reimplement the idea classically |
| SMPL | SMPL-Body: **CC-BY 4.0** | SMPL-**Model** (incl. **shape blendshapes**) excluded; patents US10395411B2 / EP3314577A1 / WO2016207311A1 | smpl.is.tue.mpg.de/license.html, 2026-08-28 | **HOLD** for the shape space — see `capabilities/body/BODY.md §3.0` |
| PlantCV | Open-source, **specific licence NOT VERIFIED** | n/a (classical CV) | docs landing page only | **ASSESS** — verify licence before use |
| pyRiemann (BCI alignment) | **NOT VERIFIED** | n/a | — | **ASSESS** |
| Alldieck video-based body models (1803.04758) | **NOT VERIFIED** | Depends on SMPL → inherits the trap | arXiv abstract only | **ASSESS**, expect SMPL contamination |
| Avatar personalisation family (One2Avatar, HeadGAP, FFAvatar, 3DRealHead, PFAvatar, Meta phone-scan) | **NOT VERIFIED individually** | Meta/Niantic-adjacent research code is usually research-only | arXiv metadata only | **ASSESS as architecture, not as components** |
| ISO/IEC 29794-5, ISO/IEC 39794-5 | Paid ISO standards | n/a | BSI page | Buy the standard if we implement quality scoring seriously |
| EFLM Biological Variation Database | Free web resource | n/a | EFLM publication PDF | **ADOPT the methodology** |

---

## 11. SATURATION — where I stopped finding new things, and where I ran out

**Saturated (repeated queries returned the same names; confident the space is mapped):**
- Next-best-view / active reconstruction under uncertainty. ~20 results, one clear taxonomy, obvious
  convergence, and I found the two papers that actually matter (task-specific Bayesian NBV; uncertainty
  calibration for NBV). Further search would return more NeRF/3DGS variants of the same idea.
- Few-shot avatar personalisation from a universal prior. Six independent groups, same architecture, and a
  uniform absence of the repeatability data we need. Confident that absence is real, not a search artefact.
- Test-time adaptation. Three surveys, one of them covering >400 papers. Saturated by construction.
- Normative modelling with individual deviation scores. Same handful of groups and toolkits recur.
- Calibration transfer in chemometrics. Two comprehensive reviews found; the method taxonomy is stable and
  ~35 years old.

**Not saturated — I found something and kept looking but ran out of budget:**
- **Mirror-assisted capture.** Two hits, both requiring custom hardware. The no-hardware case may be
  literature-free or may be under a term I did not guess ("planar mirror self-calibration", "specular
  virtual camera", "mirror symmetry constraint"). Worth one more pass.
- **Difference imaging.** Found the astronomy core, did not chase the medical-imaging or industrial
  inspection equivalents, which certainly exist.
- **Digital image correlation for skin *in vivo* from casual photos** (as opposed to lab tensile tests). Two
  hits, both lab. There is very likely a dermatology/plastic-surgery literature under different terms.
- **Plant phenotyping.** Confirmed the field is the right sibling; did not mine it. High expected yield per
  hour: they have solved cheap repeated imaging of one individual with reference objects, in the open, on a
  budget, and they publish their repeatability.

**Ran out of budget entirely — genuinely unexplored (see §12):** speaker/writer adaptation primary sources,
livestock/animal-biometrics one-image measurement, VISIA-CR reproducibility, ID-capture SDK UX patterns,
test equating, remote-sensing time-series break detection (CCDC/BFAST/LandTrendr), NeRF-in-the-Wild
appearance-embedding primary sources, biological variation of anthropometric measures.

**Confidence statement:** on the *personalisation* half of the axis I believe I found the load-bearing
literature, including the one paper (Reuter 2012) that I think justifies the whole thesis. On the
*friction* half I am less confident — friction-reduction techniques are scattered across product
engineering rather than papers, and the two search vectors I lost (general web search, and the ability to
browse vendor SDK docs at scale) are exactly the ones that find them.

---

## 12. Self-interrogation passes — what I had not considered, and what I did about it

The mandate requires at least two explicit passes. Both are recorded honestly, including which follow-ups I
actually executed and which I could not.

### Pass 1 (mid-research)
*Question asked: what field repeatedly measures the same object under uncontrolled conditions and must
decide whether it changed?*
**Answers generated:** remote sensing; astronomy; industrial metrology; laboratory medicine; plant
phenotyping; biometrics.
**Executed:** searched and verified relative radiometric normalization + PIFs (§3.4); difference imaging /
PSF matching (§3.5); Gage R&R / ndc (§3.2); reference change value / EFLM BVD (§3.1); PlantCV (§3.10);
ISO 29794-5 / OFIQ / NIST FATE (§3.6); biometric template ageing (§8).
**Yield: 7 new categories.** This was by far the highest-yield question I asked.

### Pass 2 (late)
*Question asked: what carries the calibration burden if not the body — and what other discipline names the
"same person, different instrument" problem?*
**Answers generated:** the environment (visual relocalisation); the phone's own flash; a mirror; a printed
check standard; chemometrics' calibration transfer; psychometrics' test equating; BCI session alignment.
**Executed:** verified ACE / scene coordinate regression and its licence (§2.6); FlashNormal (§2.3);
catadioptric stereo — **negative result** (§2.4); calibration transfer reviews (§1.2); Euclidean/Riemannian
alignment in BCI (§1.5); DIC (§3.16).
**Could not execute (budget exhausted mid-pass):** test equating primary sources (§3.17), check-standard
metrology primary sources (§3.7 rests on standard practice, not a fetched citation).
**Yield: 5 new categories + 1 documented negative result.**

### Pass 3 (final, on the friction half specifically)
*Question asked: what is the user already doing that we could measure for free, and who else has commercial
experience of making a consumer take a good photo?*
**Answers generated:** the camera roll (→ radiology's *opportunistic screening*, §1.8, executed and
verified); ID-document/cheque capture SDKs (**not executed**); livestock weight-from-one-image, an entire
industry built on exactly our constraint (**not executed**); dental shade matching (executed, §3.9);
aesthetic-clinic photo rigs (**not executed**).
**Yield: 2 new categories executed, 3 named-and-unexecuted.**

### Still unexplored — the honest list, not disguised as future work
These are things I identified as probably-valuable and did **not** get to. They are the highest-value
starting points for the next agent on this axis.

1. **Speaker adaptation's enrolment-length/benefit curve** (MLLR/CMLLR, i-vectors, MAP adaptation). The one
   field that has thoroughly quantified "how many seconds of enrolment buys how much improvement" — which is
   the exact curve §6 currently estimates rather than knows.
2. **Livestock weight/body-condition estimation from a single image.** A commercial industry operating under
   our precise constraints (one uncooperative subject, one cheap camera, repeated over time, must detect
   small change), with published repeatability. Probably the highest expected yield remaining.
3. **VISIA-CR / Canfield and cosmetic-claims photography reproducibility.** The incumbent bar for
   longitudinal facial imaging, and the thing our software has to beat or match.
4. **Consumer document-capture SDK UX** (auto-trigger, glare/blur gating, framing coaching). Hundreds of
   millions of users of solved capture UX; mine the patterns, not the code.
5. **Within-subject biological variation (CV_I) of anthropometric measures.** Searched, found nothing; may
   require different terms (diurnal variation, day-to-day variability, hydration effects on circumference).
   **This blocks a real RCV for body metrics.**
6. **Remote-sensing time-series break detection** — CCDC, BFAST, LandTrendr. Mature change-point detection
   on irregularly-sampled noisy series, which is precisely our trend engine's problem.
7. **NeRF-in-the-Wild / Ha-NeRF appearance-embedding primary sources**, to ground §2.8's nuisance-latent
   design in measured results rather than a remembered pattern.
8. **Kemelmacher-Shlizerman's Photobios / Total Moving Face Reconstruction** — the direct ancestors of
   camera-roll mining.
9. **Test equating / IRT linking** (§3.17) — the psychometric theory of how many common observations you
   need to place two instruments on one scale. Pairs with §1.2.
10. **The full text of Reuter et al. 2012** — the effect sizes for the reliability improvement from a
    within-subject template are the single most useful missing number in this document, because they
    quantify the product's core thesis. The PDF fetch failed on binary extraction; a different route (the
    ScienceDirect HTML, or the MGH FTP mirror through a PDF-aware reader) would get it.

---

## 13. Sources

Primary sources fetched and verified in this session, 2026-08-28.

- Reuter, Schmansky, Rosas & Fischl (2012), *Within-subject template estimation for unbiased longitudinal
  image analysis*, NeuroImage — <https://surfer.nmr.mgh.harvard.edu/ftp/articles/2012/2012_-_Reuter_et_al._-_NeuroImage.pdf>,
  <https://www.sciencedirect.com/science/article/abs/pii/S1053811912002765>; `mri_robust_template` —
  <https://surfer.nmr.mgh.harvard.edu/fswiki/mri_robust_template>
- Workman (2018), *A Review of Calibration Transfer Practices and Instrument Differences in Spectroscopy*,
  Appl. Spectrosc. — <https://journals.sagepub.com/doi/full/10.1177/0003702817736064>
- Spectroscopy Online, *Calibration Transfer Chemometrics* Parts I & II —
  <https://www.spectroscopyonline.com/view/transfer-chemometrics-part-i-review-subject-0> (403 on direct
  fetch; content summarised from search-result excerpts, **labelled secondary**)
- Eigenvector, *Calibration Transfer and Instrument Standardization* —
  <https://eigenvector.com/training/short-course-topics/calibration-transfer-and-instrument-standardization/>
- EFLM / Sandberg et al., analytical performance specifications based on biological variation —
  <https://www.eflm.eu/upload/publications/2030-2024-ClinChemLabMed-Sandberg-et-al.pdf.pdf>;
  *Clin Chem* 2025 RCVs from routine data — <https://academic.oup.com/clinchem/article/71/2/307/7874401>
- Gage R&R / ndc — <https://www.1factory.com/quality-academy/guide-gage-r-and-r.html>;
  *Measurement* 2013 ndc↔%GRR relationship — <https://www.sciencedirect.com/science/article/abs/pii/S0263224113001760>
- Relative radiometric normalization / PIFs — <https://isprs-annals.copernicus.org/articles/V-2-2020/845/2020/>;
  <https://www.sciencedirect.com/science/article/abs/pii/S0924271618303034>
- Difference imaging — arXiv:1202.2902, arXiv:1901.09999, arXiv:1608.01733, arXiv:1710.01422, arXiv:1004.2166
- OFIQ / ISO-IEC 29794-5 — <https://github.com/BSI-OFIQ/OFIQ-Project>,
  <https://raw.githubusercontent.com/BSI-OFIQ/OFIQ-Project/main/LICENSE.md>,
  <https://api.github.com/repos/BSI-OFIQ/OFIQ-Project>,
  <https://www.bsi.bund.de/EN/Themen/Unternehmen-und-Organisationen/Informationen-und-Empfehlungen/Freie-Software/OFIQ/OFIQ_node.html>;
  related arXiv:2307.02679, arXiv:2501.07179
- Computational Rephotography — <https://graphics.csail.mit.edu/research/computational-rephotography/>,
  <https://dl.acm.org/doi/10.1145/1805964.1805968>, <https://people.csail.mit.edu/soonmin/rephoto/rephoto.pdf>
- ACE / scene coordinate regression — <https://github.com/nianticlabs/ace>, arXiv:2305.14059, arXiv:2404.14351,
  arXiv:2510.11605, arXiv:2510.12387
- Avatar personalisation — arXiv:2402.11909, 2408.06019, 2605.15320, 2604.13171, 2511.12935, 1803.04758;
  Cao et al. SIGGRAPH 2022 — <https://history.siggraph.org/learning/authentic-volumetric-avatars-from-a-phone-scan-by-cao-simon-kim-schwartz-zollhoefer-et-al/>
- Test-time adaptation/optimisation — arXiv:2303.15361, 2411.03687, 2607.08164, 2402.02339, 2603.26447, 2401.14121
- Next-best-view — arXiv:2303.16739, 2303.01284, 2209.08409, 2605.05095, 2607.29037, 2312.02350, 2209.08718, 2304.11465
- Normative modelling — arXiv:2509.07237, 2605.14565, 2406.01107, 1808.00036
- BCI alignment — arXiv:2502.09203 / *J Neural Eng* 2025 (<https://iopscience.iop.org/article/10.1088/1741-2552/addd49>);
  *Sci Rep* 2022 (<https://www.nature.com/articles/s41598-022-14026-y>)
- MyTimeMachine — <https://arxiv.org/abs/2411.14521>; personal photo collections — arXiv:1509.03502, 1710.03224
- Opportunistic CT screening — PubMed 40593410, 40631924, 38995381 (via NCBI E-utilities)
- Photonumeric periorbital scales — PubMed 37564461 (*Aesthet Surg J Open Forum* 2023), 36607759 (*JDD* 2023),
  27661748 (*Dermatol Surg* 2016), 28375974 (*Dermatol Surg* 2017), 19021672 (*Dermatol Surg* 2008)
- Smartphone shade matching — PubMed 35234751, 39498231, 38361673, 37291652
- 3D body scanner reliability — PubMed 28042607 (*Obes Open Access* 2016), 28130628 (*Eur J Appl Physiol* 2017),
  31334579 (*J Hum Nutr Diet* 2019), 29288245 (*Eur J Clin Nutr* 2018)
- DIC on skin/soft tissue — arXiv:1302.3022, arXiv:2301.03419
- Flash/no-flash normals — arXiv:2608.25360; catadioptric — arXiv:2109.11872, arXiv:2409.16386
- MediaPipe Iris (iris-as-ruler, 11.7 ± 0.5 mm; **4.3% mean relative depth error, SD 2.4%**; 4.8% with
  glasses; validated against iPhone 11 depth sensor which itself showed <2% error to 2 m) `[vendor]` —
  <https://research.google/blog/mediapipe-iris-real-time-iris-tracking-depth-estimation/> — *reported here
  only because §2.1's scale ambiguity discussion needs it; the primary treatment is in `capabilities/capture/`*
- SMPL licence — <https://smpl.is.tue.mpg.de/license.html>
- 3DLOOK Mobile Tailor `[vendor]` — <https://3dlook.ai/mobile-tailor/>; Bodygram `[vendor]` —
  <https://bodygram.com/> (no numeric accuracy claim published on the landing page; business metrics only)
- PlantCV — <https://docs.plantcv.org/en/stable/>
- WebXR support (no iOS Safari support, any version) — <https://caniuse.com/webxr>;
  `applyConstraints` support — <https://caniuse.com/mdn-api_mediastreamtrack_applyconstraints>;
  MediaTrackConstraints property list — <https://developer.mozilla.org/en-US/docs/Web/API/MediaTrackConstraints>
