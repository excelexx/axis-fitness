# Computational anatomist's review — what a longitudinal-neuroimaging lab would flag

**Persona:** medical-imaging / computational-anatomy researcher (registration, atlases,
unbiased templates, statistical shape models, longitudinal processing bias).
**Accessed / verified:** 2026-08-28.
**Search conditions, stated up front because they shape how to read this document.**
This session's shared WebSearch budget was already exhausted (200/200) by the time I
started — the parallel research wave used it before me, same as reported in
`MATHEMATICAL_FORMULATIONS.md` and `PERSONALISATION_AND_FRICTION.md`. Every citation
below was obtained instead via **direct fetches to structured APIs**: NCBI E-utilities
(`esearch`/`esummary`), Europe PMC REST, and the arXiv API. This is a *stricter* bar
than keyword search — I did not accept a claim unless a PMID/DOI/arXiv-ID resolved —
but it has a specific, honest blind spot: **Europe PMC and PubMed do not index the core
venues of this field** (IJCV, SIAM Journal on Imaging Sciences, IPMI, MICCAI, Annual
Review of Applied Mathematics). Several of the most important papers below are
therefore flagged `UNVERIFIED-THIS-SESSION` even though they are canonical,
decades-cited results I am confident of from training knowledge — I would rather tell
you which citations I could not re-derive from a live source than silently upgrade
their confidence.

**What I read before writing, to avoid restating it.** This workspace has already had
at least one, and by internal evidence several, medical-imaging-literate passes:
`capabilities/registration/LONGITUDINAL_CORRESPONDENCE.md` already adopts the
FreeSurfer unbiased-within-subject-template architecture (Reuter et al. 2012) as the
core longitudinal design, with the correct warning about over-regularisation and the
correct citation of ANTs/SyN as the permissive re-implementation target.
`expansion/MATHEMATICAL_FORMULATIONS.md` already covers **Boundary Shift Integral and
SIENA** (direct-change estimation vs. segment-then-subtract), **Generalizability
Theory**, and the **FSL non-commercial licence trap**. `expansion/ADJACENT_CLINICAL.md`
§2.7 already covers **AAPM TG-132** registration QA and **radiomics feature-stability
screening**. `expansion/MEASUREMENT_PRIMITIVE_ALGEBRA.md` §2.6 already audits
**ShapeWorks / Deformetrica / Scalismo / SlicerMorph / SPHARM-PDM** licences and flags
their LDDMM/geodesic-regression/parallel-transport capabilities as
`UNVERIFIED-THIS-PASS`. `capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md`
independently derives most of the correct measurement-error formalism (TEM, ICC(3,1),
MDC95, conformal prediction). **I am not re-deriving any of this.** What follows is
specifically what a computational-anatomy researcher would still flag as missing after
reading all of the above — and it is a shorter, more surgical list than it would have
been against a blank workspace, which is itself worth saying plainly: this team has
done unusually good homework.

**Evidence tags:** `[paper]` primary source read/confirmed via a live fetch this
session · `[UNVERIFIED-THIS-SESSION]` a claim I am confident of from training
knowledge but could not independently re-confirm through the tools available this
session (see the blind-spot note above) · `[inference]` my own reasoning, not a
citation.

---

## What they are missing

### G1. The template-construction architecture they adopted has a textbook failure mode they have not adopted the fix for: circular analysis / "double dipping"

`LONGITUDINAL_CORRESPONDENCE.md` §3.1 correctly adopts Reuter's unbiased
within-subject template — build a template from *all* of a user's sessions, register
every session (including old ones) to that template, never to the previous session.
This is the right architecture for removing **initialisation bias**. It introduces a
different, unrelated statistical hazard that neuroscience gave a name to fifteen years
ago and the dossier does not mention: **circular analysis, or "double dipping."**

Kriegeskorte, Simmons, Bellgowan & Baker, "Circular analysis in systems neuroscience:
the dangers of double dipping," *Nature Neuroscience* 12(5):535–540, 2009. DOI
10.1038/nn.2303, PMID 19396166 `[paper, confirmed via NCBI E-utilities 2026-08-28]`.
The paper's core definition: analysis is circular "when the same data set... is used
both to define a hypothesis and to test it," and it names the specific mechanism most
relevant here — a *selection statistic* derived from the full data, then treated as
independent evidence when the same data is tested against it.

**Two concrete places this bites the current architecture, both real, neither
hypothetical:**

1. **The template itself is not independent of the session being tested against it.**
   If session *t*'s deviation from the personal template is the thing being tested for
   significance, and session *t* was itself one of the observations that built the
   template (which it is, under the "rebuild on every new observation" rule the
   dossier correctly recommends for bias-avoidance), then the template has partially
   absorbed session *t*'s own signal. This *shrinks* the apparent deviation of exactly
   the session you are testing — a leave-one-out asymmetry in the opposite direction
   from Reuter's initialisation bias, and one Reuter's paper does not address because
   FreeSurfer's clinical use case tests *group* differences against templates built
   from *other* subjects, not a single subject's own deviation from their own
   template. **The correct fix, standard in cross-validated atlas-building, is
   leave-one-out (or leave-recent-out) template construction**: session *t*'s
   deviation is always measured against a template built from every session *except*
   t, not the full-history template. This is an extra pass per test, not a new
   algorithm, and it is currently unimplemented and unmentioned anywhere in this
   workspace `[inference, grep-verified: no dossier mentions leave-one-out template
   construction]`.
2. **The goal-to-measurement compiler is a selection procedure, and "which ROI shows
   the most change" is a canonical example from the same literature.** If the compiler
   ever scores multiple candidate ROIs or metrics for a question and reports the one
   with the largest apparent effect (or the one that best matches the user's stated
   goal), and then reports that ROI's own change statistic as evidence, this is
   structurally the same error as Vul, Harris, Winkielman & Pashler's "Puzzlingly high
   correlations in fMRI studies of emotion, personality, and social cognition"
   (*Perspectives on Psychological Science* 2009, the companion scandal to
   Kriegeskorte's paper, widely known as "voodoo correlations") — selecting the
   best-looking region from noisy data and then quoting its own noise as if it were an
   independent effect size. **The discipline's fix is a strict train/test split: use
   one subset of history (or one image modality/crop) to select the ROI, a disjoint
   subset to estimate its change.** I found no mention of a held-out selection step
   anywhere in `capabilities/compiler/`.

**Why a CV-centric team would not catch this.** It is invisible in a single held-out
test set of the kind CV teams routinely build, because it only appears when the same
*person's own accumulating history* is simultaneously the training data for a
personalisation step and the evidence for a claim about that person. This is precisely
the situation single-subject/N-of-1 neuroimaging spent a decade learning to avoid, and
it is precisely the situation this product is in on every single user, every day.

### G2. There is no primitive for combining several noisy captures of the same target into a confidence-weighted consensus — STAPLE exists and solves exactly this

The statistics dossier already recommends "3 captures in immediate succession" (§3.1.6)
and pools their *scalar* SDs. Nowhere in the workspace is there a primitive for
combining several *segmentations* (not scalars) of the same target into a single
consensus with a calibrated confidence map — which is a solved problem, twenty-two
years old, with a name: **STAPLE**.

Warfield, Zou & Wells, "Simultaneous truth and performance level estimation (STAPLE):
an algorithm for the validation of image segmentation," *IEEE Transactions on Medical
Imaging* 23(7):903–921, 2004. DOI 10.1109/tmi.2004.828354, PMID 15250643 `[paper,
confirmed via Europe PMC 2026-08-28]`. STAPLE is an expectation-maximisation algorithm
that takes several segmentations of the same object — from several raters, several
algorithms, or (the relevant case here) **several repeat captures of the same
target** — and jointly estimates (a) the most probable true segmentation and (b) a
per-source sensitivity/specificity, without needing ground truth. The output is a
probabilistic consensus map, not a majority vote: pixels where the repeat captures
disagree are marked as *uncertain*, not silently averaged away.

**Direct product application.** Every place in `src/analysis/` that currently takes
one segmentation mask and measures it (silhouette width, lesion count, redness blob)
would instead take the *k* masks from a burst capture, run STAPLE (or its simpler
majority-vote-with-learned-weights cousin, SIMPLE, Langerak et al. 2010), and measure
the consensus mask together with its own uncertainty map. This is a strictly better use
of the burst-capture friction the product already plans to spend (§3.1.6 of the
statistics dossier) than pooling scalar SDs after the fact, because it also tells you
*where* on the boundary the disagreement is concentrated — which for a "track this
exact patch" question is directly the information needed to decide whether the patch
itself moved or the segmentation wobbled.

- **Capture friction added: zero** beyond what is already planned.
- **Licence:** the algorithm is public method; a maintained open implementation ships
  inside **3D Slicer** (already catalogued in `ADJACENT_CLINICAL.md` §4 as
  `NOASSERTION`/permissive, ASSESS-only for reference) and inside ITK
  (`InsightSoftwareConsortium/ITK`, Apache-2.0, already in the registration dossier's
  candidate table). Reimplementing the EM loop directly is realistic — it is
  substantially smaller than the state-space model already being written for §3.5 of
  the statistics dossier.
- **What remains unsolved:** STAPLE assumes the *sources* are conditionally
  independent given the truth. Three photos taken thirty seconds apart, same lighting,
  same pose, are not independent in the way three different human raters are — the
  performance-level estimates will be over-confident unless the between-capture
  correlation is modelled. This is a real caveat, not a reason to skip it, and it is
  the same caveat the product already correctly applies to averaging duplicate
  captures for `s_w` (§3.1.6 already notes "step away, step back" is what makes the
  repeats independent — the same discipline applies here).

### G3. ComBat exists, is the field's actual production answer to "the user changed instruments," and it structurally conflicts with the no-egress architecture in a way worth stating out loud

`PERSONALISATION_AND_FRICTION.md` correctly reaches for chemometrics' calibration
transfer (PDS) as the analogy for "the user bought a new phone." Neuroimaging has its
own, more statistically developed answer to the identical problem — new scanner, same
subject — and it is not in this workspace under any name.

- Fortin, Parker, Tunç et al., "Harmonization of multi-site diffusion tensor imaging
  data," *NeuroImage* 161:149–170, 2017. DOI 10.1016/j.neuroimage.2017.08.047, PMID
  28826946 `[paper, confirmed 2026-08-28]`.
- Fortin, Cullen, Sheline et al., "Harmonization of cortical thickness measurements
  across scanners and sites," *NeuroImage* 167:104–120, 2018. DOI
  10.1016/j.neuroimage.2017.11.024, PMID 29155184 `[paper, confirmed 2026-08-28]`.
- Beer, Tustison, Cook et al., "Longitudinal ComBat: A method for harmonizing
  longitudinal multi-scanner imaging data," *NeuroImage* 220:117129, 2020. DOI
  10.1016/j.neuroimage.2020.117129, PMID 32640273 `[paper, confirmed 2026-08-28]` — the
  member of this family built specifically for **the same subject, scanned repeatedly,
  who changes scanner partway through the series**, which is our exact "new phone"
  case, not the cross-sectional multi-site case the first two papers address.

**What ComBat actually is, and why it is a genuine step up from PDS.** ComBat (from
Johnson, Li & Rabinovic's 2007 genomics batch-effect paper, re-purposed for imaging by
the Fortin lineage above) fits an **empirical-Bayes location-and-scale model**: each
"batch" (scanner/site/device) gets its own additive and multiplicative shift, but those
per-batch parameters are shrunk toward a population estimate rather than fit
independently, which is what lets it work with a *modest* number of subjects per batch
— and critically, it is fit **jointly with an explicit biological covariate of
interest**, so the correction is constrained not to remove the signal you are trying to
measure. PDS, by contrast, needs a dedicated dual-device calibration session and fits a
purely instrumental transform with no mechanism to protect a signal of interest from
being partially absorbed into the correction.

**The uncomfortable finding, and the reason this belongs in this document rather than
being a straightforward "adopt" line.** ComBat's empirical-Bayes shrinkage gets its
statistical power from **borrowing strength across many batches** — many sites, many
subjects per site, in the published applications. Axis's "new phone" event, for a
single user, is **one subject with exactly one batch transition and a handful of
timepoints on the new device** — there is no population of batches to borrow strength
from *unless Axis pools de-identified device-transition statistics across many users
centrally*, which is precisely the architecture the product's hard no-egress guard
exists to prevent. This is a genuine, structural tension, not a solved problem
dressed up as one: **the single best statistical technique for the device-change
problem in this field's toolkit requires the one thing the product's central design
principle forbids.** The honest options are (a) fall back to the weaker, single-pair
PDS/slope-bias transform already proposed, accepting its weaker guarantees, (b) collect
enough of the user's *own* pre/post-transition overlap captures to fit a personal,
single-batch version of the location-scale model (which recovers only the "location"
half of ComBat, not the cross-population shrinkage that makes it robust with little
data), or (c) explicitly break the no-egress principle for this one, opt-in, anonymised
statistic and say so to the user. **Whichever is chosen, the product should say
explicitly which one it did, because "we harmonised across your device change" reads
identically to a user whether it happened on-device from three overlap photos or via a
cross-user model trained in the cloud, and those have very different privacy
properties.**

### G4. The moment this product draws a "where on you changed" map, it inherits neuroimaging's most infamous false-positive scandal

- Eklund, Nichols & Knutsson, "Cluster failure: Why fMRI inferences for spatial extent
  have inflated false-positive rates," *PNAS* 113(28):7900–7905, 2016. DOI
  10.1073/pnas.1602413113, PMID 27357684 `[paper, confirmed via NCBI E-utilities
  2026-08-28]`. The finding, in the field's own words at the time: the standard
  parametric cluster-inference software used in tens of thousands of published fMRI
  studies had **up to 70% false-positive rates** for a nominal 5% threshold, because
  the spatial autocorrelation of the residual field was not what the Gaussian
  random-field theory in the software assumed. A follow-up methods paper (same group,
  *Human Brain Mapping* 2019, DOI 10.1002/hbm.24350, PMID 30318709 `[paper, confirmed
  2026-08-28]`) found the problem concentrated in event-related designs and physiological
  noise, and traced roughly 10% of the surveyed literature to the single worst offending
  default setting.

**Why this belongs in a persona document about a fitness/measurement app.** It is
tempting to file this under "not our problem, we're not doing cluster inference." But
the failure mode is completely general and this product is walking directly toward it:
the moment the compiler or a future feature produces a **spatial map of change** — "here
is where on your face things got worse," a redness heatmap, a swelling overlay — and
puts *any* per-pixel or per-region significance threshold on it, it has built exactly
the apparatus Eklund's paper is about: **many spatially correlated tests, evaluated
against a parametric null that assumes an autocorrelation structure the actual data
does not have.** The statistics dossier already flags AR(1) correction for *temporal*
autocorrelation in a single scalar series (§3.2.3) — this is the same discipline
applied in the *spatial* dimension, and it is currently absent, because no spatial-map
feature exists yet to force the question. The concrete, cheap mitigation the field
converged on is **non-parametric permutation/randomisation testing of the actual
residual field** rather than a closed-form Gaussian-random-field p-value — expensive in
a scanner, computationally trivial for a phone-sized 2D crop. **Recommendation: treat
"never ship a closed-form spatial p-value without validating it against a permutation
null on this user's own residuals" as a standing invariant, the same class of rule as
the already-adopted "never quote ICC as evidence of instrument quality."**

### G5. The formal discipline this product is reinventing piecemeal already has a name, and adopting its object (a diffeomorphic personal shape trajectory) rather than its symptoms (a template + a scalar slope) would change the architecture

This is the most consequential single item in this document, and it is a criticism of
*framing*, not a missing citation, so read the citations as evidence for the framing
rather than as independent line items.

**The framing already half-adopted.** `LONGITUDINAL_CORRESPONDENCE.md` adopts an
unbiased within-subject *template* (a Fréchet/Karcher mean, in the field's vocabulary,
though it is not named as such anywhere in the workspace). `STATISTICS_AND_UNCERTAINTY.md`
independently adopts a *local-linear-trend state-space model* for the scalar output of
a single chosen metric. These are two halves of a single, formally unified object that
the field of **computational anatomy** — a name coined explicitly for this problem —
has spent thirty years building:

- Miller, Trouvé & Younes, "Hamiltonian Systems and Optimal Control in Computational
  Anatomy: 100 Years Since D'Arcy Thompson," *Annual Review of Biomedical Engineering*
  17:447–509, 2015. DOI 10.1146/annurev-bioeng-071114-040601 `[paper, confirmed via
  Europe PMC 2026-08-28]`. This is the modern review-level statement of the field: shape
  change is modelled as a **geodesic flow of diffeomorphisms** acting on an anatomical
  template, so that "how much did this shape change" has a well-defined **metric
  distance** (the geodesic length) rather than being whatever scalar a human happened to
  pick.
- Beg, Miller, Trouvé & Younes, "Computing Large Deformation Metric Mappings via
  Geodesic Flows of Diffeomorphisms," *International Journal of Computer Vision*
  61(2):139–157, 2005 `[UNVERIFIED-THIS-SESSION — IJCV is not PubMed/PMC-indexed; this
  is the field's most-cited foundational LDDMM paper from training knowledge, DOI
  10.1023/B:VISI.0000043755.93987.aa, and I could not independently re-confirm it via
  the tools available this session]`. The original algorithm: register two shapes not
  by a single deformation but by the geodesic (shortest, in a Riemannian metric on the
  diffeomorphism group) path between them, so the deformation itself, not just the
  endpoint, carries meaning.
- Charon & Trouvé and collaborators' **varifold/current** representations solve the
  specific problem `LONGITUDINAL_CORRESPONDENCE.md` §3.6 and §3.10 struggle with —
  needing exact point correspondence (lesion-to-lesion, landmark-to-landmark) before
  you can compare two shapes. Currents (Vaillant & Glaunès, 2005,
  `[UNVERIFIED-THIS-SESSION]`) and varifolds represent a shape as a *measure* (a
  generalised surface integral) rather than a set of labelled points, so two surfaces
  can be compared — including partially, and without caring about orientation or
  sampling density — **without ever solving correspondence at all**. This is an active
  research line, verified live this session: Hsieh & Charon, "Diffeomorphic
  registration of discrete geometric distributions," arXiv:1801.09778 `[paper,
  confirmed via arXiv API 2026-08-28]`; the same pair's "Metrics, quantization and
  registration in varifold spaces," arXiv:1903.11196 `[paper, confirmed 2026-08-28]`;
  and Antonsanti, Glaunès et al., "Partial Matching in the Space of Varifolds,"
  arXiv:2103.12441 `[paper, confirmed 2026-08-28]` — the last of which is specifically
  about matching a shape to only *part* of another shape, i.e. exactly "track this one
  patch, not the whole forearm," without a correspondence-solving step at all. **This
  is a materially better answer than the template-flow-field lesion correspondence
  approach the registration dossier already rates ASSESS (§3.6), because it removes the
  entire correspondence-solving stage rather than regularising it.**
- **Geodesic regression** generalises "fit an OLS slope to a scalar time series"
  (§3.2 of the statistics dossier) to the case where the observations are *shapes*
  rather than numbers: instead of picking one scalar (a circumference, a count) and
  fitting a line to it, fit a single geodesic trajectory directly to the sequence of
  observed shapes, and read off whatever scalar projection the user actually asked
  about afterward. The trajectory's initial velocity **is** the "rate of change" the
  product wants to report, in the same units as the shape space, for every question
  the compiler might generate, from one fitted object. The concrete instance of this
  for *populations* of individual trajectories — exactly the shape of "many Axis
  users, each with their own trajectory, wanting a population norm to compare
  against" — is the **hierarchical geodesic model**: Singh, Hinkle, Joshi & Fletcher,
  "A Hierarchical Geodesic Model for Diffeomorphic Longitudinal Shape Analysis,"
  *IPMI* 2013, DOI 10.1007/978-3-642-38868-2_47 `[paper, confirmed via Europe PMC
  2026-08-28]` — a two-level model with an individual-subject geodesic nested inside a
  population-level geodesic, fit jointly. A more recent, freely readable, and directly
  verified continuation of the same idea: Nava-Yazdani, Hege & von Tycowicz, "A
  Hierarchical Geodesic Model for Longitudinal Analysis on Manifolds," arXiv:2111.15371
  `[paper, confirmed via arXiv API 2026-08-28]`, which fits the same model on Kendall's
  shape space (a manifold of *pure shape*, scale and pose already removed by
  construction — directly relevant to the "shape space vs. form space" trap
  `MATHEMATICAL_FORMULATIONS.md` §1.1 already flags but does not resolve) and applies
  it to exactly the kind of small, repeated-measures longitudinal dataset this product
  will have.

**Why this is a framing criticism and not a "go adopt this library" criticism.** None
of the shipped implementations (Deformetrica, the reference LDDMM/varifold codes) are
realistic dependencies for a browser PWA — the workspace's own licence audit is
correct that this corner of the ecosystem is unusually clean (MIT/Apache/BSD-2) but
these are optimisation-heavy native/Python tools, not something you compile to WASM for
a daily capture flow. **The point is not to ship LDDMM. It is that the product's
current plan — a personal template (§registration) plus an independently-chosen scalar
metric with an independently-fit trend model (§statistics) plus an independently
hand-engineered goal-to-metric mapping (§compiler) — is exactly the set of symptoms you
get when you do not have the single unifying object this field built specifically to
avoid needing three separate, ad hoc solutions to what is structurally one problem.**
The concrete near-term consequence, achievable without adopting the heavy machinery:

1. **Name the personal template what it actually is** — a Fréchet mean under whatever
   deformation model is chosen — and require any two shapes compared against it to be
   compared via the *same* deformation model, not via three different ad hoc
   registration steps (elastix for skin, MediaPipe Procrustes for face, silhouette IoU
   for body) that currently do not share a metric or a notion of distance. Right now a
   "5 mm of forearm patch drift" and "a 0.03 change in inflammation index" are
   incommensurable; in a proper shape-space formulation they would both be geodesic
   distances in *some* metric, which at minimum forces the team to be honest about
   which metric each one implicitly uses.
2. When the product eventually needs to compare **one user's trajectory against a
   population norm** (a "your skin under this treatment is deforming *more/less* than
   typical" claim) rather than only against their own baseline, the hierarchical
   geodesic model is the correct citation to build against, not an ad hoc mixed-effects
   model on a hand-picked scalar. That day is not today, but the data model chosen
   today (one flat scalar time series per metric) will make that day much harder than
   it needs to be if a richer per-session shape descriptor is not also retained.

### G6. The correct experimental design for "the user changed phones" already exists in a form more rigorous than a single dual-device session

`PERSONALISATION_AND_FRICTION.md` proposes a single dual-device capture session to fit
a calibration transfer. Neuroimaging's harmonisation literature runs a more disciplined
version of the same idea and gives it a name and a variance decomposition:

Yamashita, Yahata, Itahashi et al., "Harmonization of resting-state functional MRI data
across multiple imaging sites via the separation of site differences into sampling bias
and measurement bias," *PLoS Biology* 17(4):e3000042, 2019. DOI
10.1371/journal.pbio.3000042, PMID 30998673 `[paper, confirmed via NCBI E-utilities and
esummary 2026-08-28]`. The **traveling-subject design**: a small number of subjects are
each scanned at *every* site/instrument being harmonised, which lets the model formally
decompose the total site-to-site difference into (a) **measurement bias** — the
instrument's own systematic offset, which a traveling-subject design estimates directly
because the same person's true state is known to be unchanged across scans taken the
same day — and (b) **sampling bias** — the fact that the *population* scanned at
different sites also differs demographically, which is a separate, non-instrumental
effect that a naive single-session transfer conflates with instrument drift.

**Direct product application.** The already-proposed "one dual-device session" is a
degenerate one-subject, two-instrument version of exactly this design, and it inherits
the design's main weakness at n=1: without *multiple* traveling subjects there is no way
to separate "this phone reads 2% high" (a real, transferable instrument fact) from
"this particular user's forearm looked slightly different that day" (noise that a
single-session estimate cannot distinguish from bias). **Recommendation, concretely
cheaper than it sounds:** ask for the dual-device session **twice**, a few days apart,
rather than once. Two independent traveling-subject observations of the same
user/old-device/new-device triple let the product separate the two variance components
exactly as Yamashita's decomposition does, using the same "step away and recapture"
independence trick the statistics dossier already relies on for `s_w` (§3.1.6) — this
is a one-line change to an already-planned feature, not new infrastructure.

### G7. A vocabulary gap worth naming even though the tools are already found: statistical shape models did not start with ShapeWorks

`MEASUREMENT_PRIMITIVE_ALGEBRA.md` §2.6 correctly audits ShapeWorks, Deformetrica,
Scalismo and SlicerMorph and correctly reports "high saturation" on toolkits. What is
missing is the field's own name for the *foundational* idea those toolkits all
implement a modern version of: the **Point Distribution Model / Active Shape
Model**, Cootes, Taylor, Cooper & Graham, "Active Shape Models — Their Training and
Application," *Computer Vision and Image Understanding* 61(1):38–59, 1995
`[UNVERIFIED-THIS-SESSION — pre-PubMed-era CS venue, not resolvable via the tools
available this session; this is the single most-cited founding paper of statistical
shape modelling from training knowledge]`. The idea, stated plainly: align a set of
corresponding landmarks across a training population by Procrustes analysis, then run
PCA on the aligned landmark coordinates — the resulting principal components are
interpretable "modes of shape variation," and a new observation's projection onto them
is a compact, data-driven, low-dimensional shape descriptor. **Why this matters
independent of which toolkit implements it:** the registration dossier's §5.3 finding —
that Axis currently defines measurement bands as fractions of pixel height rather than
from anatomical landmarks — is a symptom of not having a personal shape space at all. A
PDM fit to *one user's own accumulating history of landmarked captures* would give a
handful of numbers ("this user's mode-1 score today") that are, by construction, the
directions their own body/face actually varies in — a strictly better and
cheaper-to-compute alternative to hand-picking which circumference or landmark ratio to
track per question, and it is the same PCA-on-aligned-coordinates idea underlying
`fdasrvf`'s SRVF elastic shape analysis already found in that same section, just at the
landmark level rather than the outline level. This is a naming and provenance gap, not
a capability gap — the team already found the modern tools, but not the reason those
tools all converge on the same handful of mathematical objects, which matters if they
ever need to justify a design choice to a reviewer or explain it to a new hire who
learned this field in the classical order.

---

## The hardest true criticism

**This product's longitudinal design is three independently-invented, partial
solutions to one problem the discipline solved as a single object thirty years ago, and
stitching the three together after the fact will reproduce exactly the failure modes
each sub-discipline already learned to avoid, on a schedule this team cannot see
coming because no single sub-discipline's warning signs will fire in isolation.**

Concretely: the registration team will get the *template* right (Reuter's
architecture, already adopted) and will not notice that testing a session against a
template partially built from that session is circular (G1), because circularity is
not a registration failure — the registered coordinates will look perfectly fine. The
statistics team will get the *trend* right (state-space model, conformal calibration,
already largely adopted) and will not notice that the trend is being fit to whichever
scalar the compiler happened to choose, with no guarantee that scalar is the one that
actually carries the signal, because from the statistics side a well-calibrated trend
on the wrong quantity is indistinguishable from a well-calibrated trend on the right
one. The compiler team will get the *goal parsing* right and will not notice that
picking the best-looking ROI from the user's own history and then reporting that ROI's
own apparent effect is doubly circular (G1's second form), because from the compiler's
side it looks like sensible metric selection, not like the specific, famous, named
mistake (Vul et al.'s "voodoo correlations," Kriegeskorte's "double dipping") that an
entire subfield spent 2009–2012 publicly correcting itself over. **Each team will ship
something individually defensible and the seams between them are exactly where every
comparable failure in this field's own history has happened.** The fix is not more
rigor within each capability area — this workspace already has more rigor within each
area than most published clinical imaging papers — it is a single, named, owned
invariant that spans all three: *no statistic is ever computed from data that also
selected, trained, or initialised the model producing that statistic*, checked at every
seam, not just within each dossier's own boundary.

## Concrete recommendations

1. **Make template construction leave-one-out**, immediately, before any user-facing
   "is this different from your baseline" claim ships. This is a cheap change to
   already-planned code (compute the template N times instead of once, or use an
   incremental/online Fréchet-mean update that naturally excludes the current point) and
   it closes G1's first form for free.
2. **Add a held-out split to the compiler's metric/ROI selection step**, if one does not
   already exist: whichever subset of history or capture is used to decide *which*
   region or metric answers a question must be disjoint from the subset used to
   *quantify* the change in that region. If the compiler currently has no explicit
   selection step (it may pick the metric purely from the parsed goal text, not from
   the imagery), state that explicitly in the compiler dossier as the reason G1's
   second form does not currently apply — but audit for this the day any
   "which of your regions changed most" feature is proposed.
3. **Prototype STAPLE (or SIMPLE) on the already-planned burst captures** before
   building anything more elaborate for combining repeat segmentations. It is a
   two-hundred-line EM loop, it is free, and it directly upgrades the already-planned
   "3 captures → pooled SD" step into a spatial confidence map at no added friction.
4. **Decide, explicitly and in writing, which of the three ComBat-adjacent postures
   (single-user PDS, opt-in cross-user pooling, or accept the weaker guarantee) the
   product takes for device changes, and say so to the user in whatever language
   describes the feature.** Do not let "we corrected for your new phone" quietly
   default to whichever one an engineer implements first — the three have materially
   different privacy properties and materially different statistical power, and the
   product's own stated principle (no cloud upload of body/face imagery) makes this a
   product decision, not an implementation detail.
5. **Adopt "no closed-form spatial p-value without a permutation check against this
   user's own residual field" as a standing invariant now**, before the first
   spatial-heatmap feature is designed, the same way the team already adopted "never
   quote ICC as evidence of instrument quality" ahead of needing it.
6. **Run the dual-device calibration session twice, days apart, not once**, the moment
   that feature is built — one line of product copy ("we'll ask you to do this twice
   over the next week, so we can tell your phone's quirks from your body's noise
   apart"), and it upgrades a single confounded estimate into a proper
   measurement-bias/sampling-bias decomposition.
7. **Give the personal template and the registration steps a shared name and a shared
   notion of distance** before adding a fourth region-specific registration method
   (elastix for skin, Procrustes for face, silhouette IoU for body, whatever comes
   next for hands/feet). It does not have to be full LDDMM — it has to stop being four
   incommensurable ad hoc pipelines that all quietly call themselves "registration."

## Specific standards, tools and papers to adopt (beyond what is already cited)

| Item | What it gives the product | Verdict |
|---|---|---|
| Kriegeskorte et al. 2009, *Nat Neurosci* — circular analysis | The named failure mode for template-leakage and compiler-selection bias; adopt the *vocabulary* and the leave-one-out fix | **ADOPT (as a design invariant, not software)** |
| STAPLE (Warfield et al. 2004) / SIMPLE (Langerak et al. 2010) | Confidence-weighted consensus segmentation from repeat captures, for free given the already-planned burst capture | **ADOPT (reimplement, ~200 lines)** |
| ComBat / Longitudinal ComBat (Fortin 2017/2018, Beer 2020) | The field's production answer to instrument change, with an honest architectural conflict flagged for product decision | **ASSESS (decide the privacy posture first)** |
| Eklund et al. 2016, *PNAS* — cluster failure | A standing invariant against naive spatial multiple-comparisons, to adopt before the first heatmap feature, not after | **ADOPT (as a design invariant)** |
| Miller/Trouvé/Younes 2015 *Ann Rev Biomed Eng*; hierarchical geodesic models (Singh et al. 2013 IPMI; Nava-Yazdani et al. 2021) | The unifying formalism the template + trend + compiler design is a partial, uncoordinated reinvention of; adopt the *framing* now, the machinery only when a population-norm feature is actually built | **ADOPT (framing) / HOLD (implementation)** |
| Varifolds/currents (Charon–Trouvé lineage; Hsieh & Charon arXiv:1801.09778, 1903.11196; Antonsanti et al. arXiv:2103.12441) | Correspondence-free, partial shape matching — a better answer than the template-flow-field ASSESS item already in the registration dossier for "track this exact patch" | **ASSESS** |
| Yamashita et al. 2019, *PLoS Biol* — traveling-subject harmonisation | The two-session (not one-session) protocol for separating instrument bias from user-day noise when a device changes | **ADOPT (protocol change, zero new infrastructure)** |
| Cootes, Taylor, Cooper & Graham 1995 — Active Shape Models / Point Distribution Models | The founding vocabulary and construction (Procrustes-align, then PCA) underlying every toolkit already found in `MEASUREMENT_PRIMITIVE_ALGEBRA.md` §2.6 | **ADOPT (vocabulary/provenance, tools already found)** |

## What I did not find, honestly

I could not independently re-confirm three of the citations above
(`Beg et al. 2005`, `Vaillant & Glaunès 2005`, `Cootes et al. 1995`) through Europe
PMC, PubMed, or the arXiv API this session, because they were published in venues
(IJCV, a pre-arXiv-era proceedings, CVIU) that those three indices do not cover. I am
confident of them from training knowledge and flagged each `UNVERIFIED-THIS-SESSION`
rather than silently presenting them at the same evidentiary weight as the seven
citations I did re-confirm live. Whoever next has WebSearch budget should spend three
queries closing exactly these three gaps — a full bibliographic resolution (correct
volume/page/DOI) takes under a minute per paper once search is available again, and it
is the honest difference between "this researcher is confident" and "this researcher
checked."

I did not find, and did not go looking hard for given the time budget, any published
work applying G-theory, RCV, or ComBat-style harmonisation specifically to **phone-
camera-based** longitudinal self-measurement (as opposed to their native domains of
laboratory assay and MRI) — `STATISTICS_AND_UNCERTAINTY.md` and
`MATHEMATICAL_FORMULATIONS.md` already note this gap for G-theory and RCV
respectively, and it applies identically to everything in this document: **every
recommendation above is a transfer from a field with a controlled instrument to a
field with an uncontrolled one, and the transfer itself is the unpublished, first-mover
work this product would actually be doing.** That is the honest scale of what remains
unvalidated, and it is not smaller than the rest of this document's confidence would
suggest.
