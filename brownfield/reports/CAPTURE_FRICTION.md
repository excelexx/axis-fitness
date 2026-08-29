# Capture Friction — the protocol ladder, ranked by information gained per unit of user friction

**Written:** 2026-08-28
**Inputs:** `capabilities/capture/CAPTURE.md`, `capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md`,
`expansion/PERSONALISATION_AND_FRICTION.md`, `expansion/ANATOMY_SWEEP.md` §2,
`expansion/gapfill/HUMAN_FACTORS_ADHERENCE_AND_SAFETY.md`,
`expansion/MISSING_CATEGORIES_AND_SATURATION.md` §1/§3.1/§5.2/§5.8/§5.9.
**Adjudicates:** the synthesis's ruling in `expansion/MISSING_CATEGORIES_AND_SATURATION.md` §3.1 — the
friction budget is **non-uniform and front-loaded**, every unit of daily friction removed must be paid
back with a **named compensating mechanism**, and the front-loaded budget should be **modest and
derived**, not maximised, because enrolment returns are log-linear (§5.9 of that document).

---

## 0. The rule this ladder obeys

Two findings from the corpus govern every design choice below, and neither is negotiable:

1. **Capture friction is a first-class cost, but it is not a single number.** The clinical literature
   is unambiguous that "the clinical numbers come from the protocol, not the algorithm"
   (`MISSING_CATEGORIES_AND_SATURATION.md` §3.1) — every good published circumference or colour figure
   came from a fixed distance, controlled posture, controlled time of day, a marker in frame. The
   product's daily rung cannot buy that protocol discipline back for free. It has to buy each piece of
   it individually, with a named mechanism, or admit the daily number is unmeasured, not merely noisy.
2. **A one-time expensive enrolment makes every subsequent cheap capture well-posed** — the
   Shape-from-Template result generalised across `math`, `personalisation`, and `medimg` — **but the
   enrolment should be modest, not maximal.** Speaker adaptation is the one field that has quantified
   the enrolment-length-vs-benefit curve to death: WER "decreases log-linearly with the amount of
   adaptation data" (Weninger et al. 2019, arXiv:1907.04916). Log-linear means doubling enrolment time
   buys a *constant* increment, not a cliff. There is no heroic five-minute scan that unlocks
   qualitatively better tracking; there is a curve with rapidly diminishing per-second returns. The
   correct enrolment budget is the point where the marginal increment drops below the perceptibility
   threshold — derived from the D-study below, not asserted.

Everything in §2 is built to make those two rules operational, rung by rung.

---

## 1. The floor under every rung: what no protocol design can buy back

Before ranking rungs, state the ceiling. `capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md` §3.3
found that **biology, not camera quality, sets the noise floor**, and no rung on this ladder — including
the most expensive one — can buy it back:

| nuisance | magnitude | what it means for the ladder |
|---|---|---|
| Voluntary abdominal bracing / breath phase | **32 ± 5 mm** waist girth swing from diaphragm position alone (PMC7922384, n=16) | Breath phase must be an *enforced, on-screen-countdown* part of every torso rung, not "stand naturally" |
| Circadian stature loss | 19.3 mm trough-to-peak, 54% gone within 1 hour of waking (Spine 1985, PMID 4002039) | Capture-window pinning is metric-dependent: waist wants fasted/morning, stature wants evening (flattened creep curve) |
| Menstrual-cycle limb circumference | −0.25 cm mid-upper-arm across the first quarter of a cycle (Kanellakis 2023) | Same order as an entire month's hypertrophy signal (0.25–0.5 cm/mo) — a covariate to capture, not noise to average out |
| Best achievable daily residual SD, rigorous stretch protocol | **SD = 0.19 cm** for stature, over 365 daily measurements (PMID 11293727) | This is the honest ceiling for any *single-view, no-reference* rung, at full protocol discipline |

**Consequence for this document:** no rung below promises a σ tighter than what its stated compensating
mechanism can actually null. Where a rung's number depends on biology it does not control, that is
stated explicitly rather than folded into "device precision."

---

## 2. The ladder

Test–retest SD figures are the calibrated estimates in `PERSONALISATION_AND_FRICTION.md` §6 (labelled
`[inference]` there) cross-checked against the MDC table in `STATISTICS_AND_UNCERTAINTY.md` §3.1.3/§3.4,
not independently re-measured. They are hypotheses for the product's own Gage R&R study, not results —
this is stated once here and not re-qualified per row.

| # | Protocol | User time | Hardware / access | Makes measurable | Test–retest SD (est.) | Compensating mechanism required |
|---|---|---|---|---|---|---|
| **R0** | Passive camera-roll import (one-time) | 0 s ongoing | photo library access | Identity, coarse face/body shape, colour statistics, habitual capture geometry | Unquantifiable — **self-selected sample** | None possible; radiology's *opportunistic screening* caveat applies verbatim (`PERSONALISATION_AND_FRICTION.md` §1.8): the archive is biased toward photos the user liked, so it is a cold-start prior only, never a trend source |
| **R1** | One front selfie, arm's length, unguided | ~2 s | phone camera | Face colour/redness deltas, coarse ratio geometry | Large, dominated by pose+lighting; **distance-dependent lens distortion is pose-correlated** (arXiv:2501.07179) | None — this is the honest "unmeasured" baseline every other rung must beat |
| **R2** | R1 + pre-capture quality gate + flash/no-flash pair + rephotography arrows against the enrolment image | ~8 s | phone camera, screen/LED flash | Everything in R1 at materially lower variance, plus surface relief (puffiness, wrinkle depth) from the flash-minus-ambient difference image | Best seconds-per-unit-variance-reduction in the whole ladder | Quality gate (§3) + rephotography guidance (§4) + in-frame or co-located reference patch for colour (see `brownfield/expansion/gapfill/ISP_RADIOMETRIC_PROVENANCE.md` — co-located, not corner-of-frame) |
| **R3** | Two photos, front + side, self-timer, phone propped on a surface | 45–60 s | flat surface | Silhouette circumference, posture, rib-flare geometry | Commercially attested (3DLOOK, Bodygram both ship this) but **no vendor in either competitor sweep publishes a real repeatability number for it** | A known-object or persistent reference scale re-derived every session (see §5); without it this rung inherits the capture-distance-drift failure below |
| **R4** | Short turning video, ~10–20 s | ~30–40 s | space to turn | Personal metric template; clothed-body geometry | Alldieck et al. claim 5 mm model-fit **accuracy**, not repeatability (arXiv:1803.04758) | Feeds the personal template (R7), does not stand alone as a daily rung |
| **R5** | One-time room sweep (~60 s), repeated every ~6 months | 60 s, amortised to near-zero | textured room; ideally not the worst-case bathroom (low-texture, specular) | Absolute metric scale, absolute camera pose, a repeatable standing spot for *every* subsequent capture | Best amortised trade in the entire ladder | Classical ORB/SIFT map + PnP relocalisation (build item — ACE-class relocalisation is 300× faster but its licence is proprietary/patent-pending, see `PERSONALISATION_AND_FRICTION.md` §0.9) |
| **R6** | Dual-device transfer session, on phone change | ~2 min, once per device cycle (2–4 yr) | old + new phone simultaneously | Preserves the *entire history* across an instrument change | Chemometric Piecewise Direct Standardization needs only "a few samples measured with both devices" | The transfer session itself — this is the mechanism, not merely a rung; skipping it is the single most likely cause of a silent, undetectable step-change misread as body change |
| **R7** | Careful multi-view enrolment scan | ~90 s | space, patience, ideally a helper for the reachability-limited regions (§6) | The personal template: shape space, per-region invariance map, landmark set — the substrate every cheap rung is a fit *against* | The one-time cost the entire product thesis rests on | None needed *of* it — it *is* the compensating mechanism for every rung above |
| **R8** | Full turntable / studio rig, multi-minute, dedicated hardware | minutes+, hardware | studio-grade | Marginal gain over R7 | — | **REJECT.** Violates the friction principle outright; see §7. |

**Ranked by information gained per unit of friction (best first):**

**R2 ≫ R5 (amortised) > R0 > R1 > R6 (amortised) > R3 > R4 > R7 (amortised) ≫ R8.**

R2 wins outright: ~6 seconds over the do-nothing baseline removes three of the four dominant nuisance
variables (viewpoint, ambient illumination, image-quality failure) for close to zero marginal cost, and
it composes with every metric the product ships, not just one target class. R5 wins on amortisation — 60
seconds twice a year buys metric scale and pose for every capture in between, which is the best
return-on-friction trade found anywhere in the corpus.

---

## 3. The pre-capture quality gate — the admission primitive four unrelated fields converged on

This is not optional polish; it is the mechanism that makes R2 the highest-value rung on the ladder. Four
**independent** fields arrived at the identical primitive:

| Field | Instantiation |
|---|---|
| Biometrics / border control | ISO/IEC 29794-5 + OFIQ (BSI's MIT-licensed reference implementation, ~20 named quality components — illumination uniformity, head pose, sharpness, eyes open) |
| Classical signal processing | Laplacian-variance blur + exposure-histogram gating, already free in OpenCV.js |
| Document-capture SDKs | Microblink/Regula-class auto-trigger, glare and blur gating, shipped to hundreds of millions of users |
| Accessibility HCI (new this pass) | Hong et al. (ASSETS 2022, PMID 36916963) independently built "real-time descriptors indicating whether objects are cropped, too small, or if hands/blur are present" for blind users training object recognisers |

The load-bearing contract, inherited from NIST's FATE Quality campaign: **a quality score is only
meaningful if it is predictive of downstream task performance** — for Axis that task is *measurement
repeatability*, not image prettiness. The product design this implies:

1. Score quality **before** committing a capture to the series.
2. Retry is nearly free; a bad datapoint recorded as good is expensive forever — ask for a retry.
3. If retry still fails, record the measurement with an **inflated uncertainty**, never silently.
4. Calibrate the quality→uncertainty mapping empirically, from the user's own repeat captures (§8), not
   from a population default.

**Trap to record and avoid.** OFIQ's *code* is MIT (verified: `LICENSE.md`, © 2024 BSI); its *model
weights* live on a separate ISO portal under separately-documented licences, and GitHub itself reports the
repo licence as `NOASSERTION`. Do not assume the weights are redistributable. The ~20 named components are
reusable as a checklist even under a from-scratch implementation, independent of adopting OFIQ's binary.

**Fourth independent arrival, and a second axis it opens.** The accessibility-HCI literature is not just a
fourth convergence — it names an orthogonal constraint the anatomy sweep's *reachability* axis does not
cover: **ability**. Precise camera aiming is a motor and visual skill; a capture protocol that assumes it
silently excludes users with tremor, low vision, limited range of motion, or one usable hand. The gate
described above (real-time, component-wise, retry-not-refuse) is the same engineering serving both a
measurement-quality goal and an accessibility goal, and should be built once, not twice.

---

## 4. Rephotography guidance — the single highest-value friction-removal item

Bae, Agarwala & Durand (SIGGRAPH Asia 2010) solved "get back to where you stood last time" with **two 2D
arrows** on screen, driven by real-time camera-pose estimation against a stored reference image. Their
user study shows guided users land materially closer to the original viewpoint than unguided ones. Why
this sits at the top of the ladder's leverage list: every downstream capability — registration, colour
normalisation, foreshortening correction, patch correspondence — gets cheaper the moment the second photo
is taken from nearly the right place, and it converts a hard inference problem into a UI problem that
users are already good at (following an arrow beats a computer-vision system undoing a 30° viewpoint
change).

**Build, don't buy.** The 2026-current implementation route (ACE-style relocalisation against a personal
room map, §5) gives the same signal with better robustness, but its licence is "Copyright © Niantic, Inc.
… Patent Pending. All rights reserved," not usable commercially without a negotiated licence. The
classical alternative — store the enrolment image's ORB/SIFT features plus a sparse 3D point set, do PnP
against it live — is ~500 lines, has no licence exposure, and is the recommended path.

**A live, shipped, consumer precedent already exists and validates the UX pattern without validating the
measurement:** `Fitness Camera` and `EZ Progress` (`competitors/COMPETITOR_RESWEEP.md` §5.6) both overlay
the prior session's photo as a live, semi-transparent "ghost" guide and auto-trigger the shutter on pose
match. Neither extracts a quantitative trend from the aligned pair — they stop at visual comparison. This
confirms the UX is buildable and tolerated by real users; it does not confirm any accuracy or
repeatability claim, because none was published for either app.

**Patent caution, carried from the licensing dossier.** Adobe's US11509819B2 claims exactly "retarget
reference body frame from a sample pose image, overlay anchored, iteratively check alignment, auto-capture
when aligned" (expiry 2041-01-19). Build capture guidance as **burst-capture plus retrospective best-frame
selection against an un-retargeted overlay of the user's own prior contour**, not
retarget-and-auto-capture-on-alignment — this is independently better (keeps a human decision point, avoids
false triggers) and sits outside that claim's specific mechanism.

---

## 5. Scale recovery — the mechanism that determines whether a rung is stable or drifting

`capabilities/capture/CAPTURE.md` §5 identifies this as **the single most important capture-layer finding
for this codebase specifically**: `src/analysis/body.ts`'s current design computes `pixelsPerCm` **once**
from a user-entered measurement and caches it indefinitely. If session 40's camera-to-subject distance
differs from session 1's by even 5% — trivially plausible for an unguided, handheld capture in a
bathroom — every derived centimetre in session 40 inherits a proportional 5% error, and it is
indistinguishable from a real 5% body change, because the existing shape-based alignment check
(`assessFrame`) is blind to absolute scale by construction. This is exactly the fatal, drift-shaped error
class Principle 1 warns against, hiding inside a currently-shipped, otherwise-reasonable design.

| Scale-recovery method | Stable or drifting? | Why |
|---|---|---|
| Known-object-in-frame, **every** capture (credit card, ISO/IEC 7810 ID-1, 85.60×53.98 mm) | **Stable** | Same error model every session; does not compound; the *only* method in the survey that works identically, with the same error model, on iOS, Android, and the browser |
| One-off user-entered calibration, cached indefinitely (**this repo's current mechanism**) | **Drifts** | Accumulates any distance/framing inconsistency across all future sessions with zero correction mechanism |
| LiDAR/TrueDepth `.measured` absolute depth | **Stable**, Pro-tier gated | Residual variance is device-thermal (Nissen 2023 found genuine temperature sensitivity in TrueDepth), not user-behaviour-driven |
| ARCore / monocular SfM depth | **Plausibly drifting**, differently | Quality is scene- and motion-dependent per session (well-lit textured bathroom this week vs. dim plain one next week) |
| AE/AWB/focus locks, for colour | **Stable only if** re-anchored against the *same* physical reference every session | Locking to "whatever looks right today" with no re-anchor reintroduces the identical drift risk in the colour domain |

**Concrete, zero-new-capability mitigation:** require the known-object reference to be visible in frame at
*every* capture, not only the one-time calibration session, and re-derive `pixelsPerCm` fresh each time
rather than trusting a cached value. This converts "one calibration, trusted forever" into "self-calibrating
every session," at the honest, bounded UX cost of holding a card in frame — versus the current invisible,
unbounded accuracy cost. This single fix should ship before any new capture rung is built, because it
determines whether every rung above R1 is trustworthy or merely precise-looking.

---

## 6. The reachability-and-ability constraint — regions no friction level fixes

The ladder above assumes the user can point a phone at the target. `expansion/ANATOMY_SWEEP.md` §2
establishes this is false for a real fraction of the anatomy, independent of how much friction budget is
spent:

- **Cannot see at all without a mirror or helper:** scalp crown, upper back, scapulae, posterior ears,
  back of neck, glutes, posterior thighs, soles of feet, sacrum, lumbar spine from the side.
- **Mirror-assisted introduces a new, distinct error source**, not a friction-only cost: a phone
  photographing its own reflection doubles focal-length/distortion error, can flip left-right (a real bug
  class for symmetry scoring), and the mirror plane is rarely perpendicular to the true photography axis —
  a geometric confound the capture protocol must explicitly correct or the "trend" is tracking mirror-angle
  drift, not the body.
- **Caregiver/helper-operated by necessity:** infants, immobile/bedbound patients, some post-surgical
  regions. Clinical skin-self-exam guidance already assumes two-person capture for back/scalp.
- **Genitals and perianal region:** technically self-photographable, carries the highest sensitivity in the
  entire taxonomy. This is where the no-egress architecture stops being a nice-to-have and becomes the
  entire reason a user would trust the tool over a regular camera-roll photo.

The compiler needs a first-class **reachability class** per target (unassisted / mirror-assisted /
helper-required / caregiver-only) that changes the capture flow: voice-guided hands-free capture for
posterior regions, an explicit mirror-flip-correction step, a "hand the phone to someone" mode with an
on-screen alignment overlay built for the *helper* to match, not the subject.

**Orthogonal to reachability: ability.** §3's accessibility-HCI convergence names a second axis —
precise camera aiming is a motor/visual skill a tremor, low-vision, or one-handed user may not have. The
atlas should be a **reachability-and-ability atlas**, and the quality-gate infrastructure of §3 (retry with
tolerance-widening, audio guidance, auto-trigger on satisfied constraints) is the correct engineering
answer to both, built once.

**Combined hard-wall estimate:** the questions-space stress test found 15.7% of the corpus's target
questions are not self-photographable at any friction level; ability constraints narrow that further. The
honest product claim is an extensible measurement algebra over an **explicitly bounded, honestly-refused**
target set — refusal, not universality, is the harder thing for a competitor to copy (adjudicated in
`MISSING_CATEGORIES_AND_SATURATION.md` §6, differentiator #2).

---

## 7. Adherence decay — the constraint on cadence that no capability dossier costed

The D-study in `STATISTICS_AND_UNCERTAINTY.md` §3.2 gives the days-to-detect a 1 cm/month waist trend at
σ = 0.8 cm, 80% power: **38 days daily (n=39) vs. 70 days weekly (n=11)**. That number is worthless if
users stop capturing before it resolves. `expansion/gapfill/HUMAN_FACTORS_ADHERENCE_AND_SAFETY.md`
supplies the missing denominator:

- Median retention across 8 unguided remote digital-health smartphone studies, >100,000 participants:
  **5.5 days** (Pratap et al. 2020) — this is the *unguided-no-clinician-no-compensation* reference class
  Axis actually belongs to, not the guided clinical trials the vendor literature is drawn from.
- Across 35 adherence-quantifying eHealth studies (Gingele et al. 2025, PMID 40577640): median adherence
  78%, IQR 61–86%; of 20 studies assessing temporal trend, **13 declined, 6 were stable, 1 improved.**
- Fitness-app day-30 retention industry benchmarks: 3–4% average, ~25% best-in-class.

**Consequence for the ladder's cadence design, stated bluntly:** daily capture is not useful because any
single day tells the user anything — it is useful because it compresses time-to-first-honest-statement
from ~10 weeks to ~5–6 weeks (§3.2.3 of the statistics dossier), and because it front-loads captures into
the window before attrition bites. The recommended cadence below is therefore **front-loaded and
decaying**, not constant:

- **Days 1–7:** daily R2 capture. This is the steepest part of both the detection-power curve and the
  attrition curve — spend density here.
- **Thereafter:** taper to 2–3× per week. Reaching statistical significance 32 calendar days sooner
  (daily vs. weekly, from the D-study) is worth more in the first two weeks, before the median user has
  already stopped, than it is worth as a permanent daily obligation.
- **Never promise a verdict before week 5–6.** For every metric in the D-study table the fastest honest
  verdict is ~5 weeks even at daily cadence. Onboarding must set this expectation explicitly; anything
  shown earlier is a provisional band, not a claim.
- **First success milestone is "baseline complete" (n=3 captures), not a 90-day trend.** This is
  independently derived twice in the corpus — once from the D-study's own minimum-baseline requirement,
  once from single-case experimental design's stable-baseline rule (`MISSING_CATEGORIES_AND_SATURATION.md`
  §5.4) — and should be promoted from a mitigation to a hard product invariant: **no trend claim from a
  baseline of one.**

---

## 8. The recommended protocol ladder to ship — decisive recommendation

**Onboarding (one time, ~4 minutes total, split across multiple days so it never reads as "4 minutes"):**

1. **R7** careful multi-view enrolment scan (builds the personal template and per-region invariance map).
2. **R5** one-time room sweep (60 s) if a suitable textured space is available; degrade gracefully to
   known-object scale (§5) if not.
3. **One tape measurement**, user-entered manually — the cheapest possible physical calibration artefact,
   and the one that anchors the whole metric scale to something real rather than an assumed constant.
4. Optional **R0** camera-roll import for cold-start priors, labelled explicitly as *"context, not
   measurement"* — never allowed to contribute to a trend line, per the selection-bias finding in
   `PERSONALISATION_AND_FRICTION.md` §1.8.

**Daily / on-demand rung: R2, always, front-loaded per §7's cadence, then tapered.** One protocol, ~8
seconds, quality-gated, rephotography-guided, known-object or persisted-scale referenced. This is the only
rung that should ever be asked of the user as a matter of routine.

**Adaptive escalation, not a full protocol upgrade:** propagate the personal template's covariance through
the requested metric's measurement functional; if the resulting posterior SD exceeds the user's own
Reference Change Value (established from §9's quarterly probe), request **one** additional view from a
small fixed menu (¾ left, ¾ right, closer) — never a blanket escalation to R3/R4.

**Monthly:** a 3-second check-standard capture of a fixed, unchanging artefact (the same credit card, or a
fixed tile in the user's own bathroom), charted on an I-MR/CUSUM control chart. This is the mechanism that
separates "did I change?" from "did the measuring system change?" — a distinction nothing in the current
architecture makes, and it is the same primitive that turns the changepoint detector (already scoped in
`STATISTICS_AND_UNCERTAINTY.md` §3.6) from a body-change detector into a pipeline-drift detector as well.

**Quarterly: the repeatability probe — this is the highest-value 20 seconds in the whole product.** Two
independent R2 captures, ~10 minutes apart, framed to the user as "recalibrating your sensitivity," not
extra work. This is the *only* way the product acquires a per-user, per-metric `s_w` (§3.1.6 of the
statistics dossier) — literature values are a prior, never a substitute, because `s_w` depends on this
body, this phone, this room, this lighting. Without it, the RCV the product reports is assumed, not real.

**On device change: R6, prompted before the old device is traded in**, triggered from a "new device
detected" signal, not left to the user to remember. This is the single most likely cause of an
undetectable phantom trend if skipped (§2, R6) and it is currently **absent from the capability taxonomy
entirely** — the corpus found no product in the entire competitive sweep that handles this event at all.

**Rejected explicitly, and why:**

- **R8 (full turntable/studio rig).** Fails the friction budget before it fails anything else — a
  breathing, swaying human violates multi-view photogrammetry's rigidity assumption independent of any UX
  fix, and skin is a poor photogrammetry subject even frozen perfectly still. This is why dedicated
  structured-light/ToF scanners exist as a separate category rather than everyone using photogrammetry
  apps.
- **Canonical-viewpoint synthesis as a friction reducer** (rendering the user to a standard pose/view before
  measuring). Recorded as a contrarian rejection in `PERSONALISATION_AND_FRICTION.md` §2.7: the synthesis
  network's prior is a *population* prior, its errors correlate with pose/expression/identity — exactly the
  error-that-moves-with-pose class Principle 1 calls fatal — and the bias is systematically toward the
  population mean, which shrinks the small personal deviations that are the entire signal. Synthesis from
  the user's *own* personal template, used only for display and registration initialisation, is fine;
  synthesis as the measurement substrate is not.
- **Caching a one-off calibration indefinitely** (§5) — not rejected as a design (it is honest and
  correctly withholds absolute numbers until calibrated) but flagged as the single highest-priority fix in
  this document, because it is currently shipping and currently invisible to the existing quality checks.
- **Mirror-assisted capture as a load-bearing single-shot-stereo technique.** No literature exists for an
  *unmodified* wall mirror as a calibrated second view (every paper found requires a purpose-built mirror
  or 3D-printed adapter — hardware, which violates the friction rule). This is a genuine white space worth
  a weekend probe, not a roadmap commitment.

---

## 9. Cross-references

- Scale-recovery methods, device-tier gating, and the drift-vs-stable-bias analysis per method:
  `../capabilities/capture/CAPTURE.md` §3, §5, §6.
- D-study cadence math, the measurement-error formula sheet, and the repeatability-probe design:
  `../capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md` §3.1–§3.2.
- Personalisation-as-stability (not accuracy), the full friction-economics table, and the
  enrolment-length log-linear curve: `../expansion/PERSONALISATION_AND_FRICTION.md` §1.11, §6, §5.9 of the
  saturation synthesis.
- Reachability and the ability axis: `../expansion/ANATOMY_SWEEP.md` §2.
- Adherence decay and the safety/reactivity findings that bound daily-capture design:
  `../expansion/gapfill/HUMAN_FACTORS_ADHERENCE_AND_SAFETY.md`.
- Radiometric/ISP provenance constraints on the flash/no-flash and colour-reference mechanisms in R2:
  `../expansion/gapfill/ISP_RADIOMETRIC_PROVENANCE.md`.
- The adjudicating synthesis this document operationalises: `../expansion/MISSING_CATEGORIES_AND_SATURATION.md`
  §1, §2.4, §3.1, §5.2, §5.8, §5.9, §6 (differentiator #7).
- Competitor capture protocols and what they reveal about the friction/repeatability trade-off in the
  market: `COMPETITOR_TECH_MAP.md` §4.

---

## 10. Where the corpus is thin or contradictory on this surface

- **No published test-retest data exists for iPhone rear-LiDAR applied to human body or face measurement**
  despite LiDAR being the most-hyped "obviously correct" scale-recovery answer (`CAPTURE.md` §7). R5/R7's
  reliance on LiDAR-tier devices where available is a plausible bet, not a validated one.
  Session-to-session repeatability of a fixed reference patch on a fixed phone, in a real home, over weeks
  — the number that would validate or refute R2's colour mechanism — has **no published data anywhere**;
  it is the single highest-value thing this product must measure on itself (`ISP_RADIOMETRIC_PROVENANCE.md`
  STILL UNKNOWN §1).
- **No study combines self-report height error with vision-detected pixel-height error** for a phone
  self-measurement context (`CAPTURE.md` §7), so the tape-measurement onboarding step's true σ is an
  unverified assumption, not a measured one.
- **The enrolment-length curve is borrowed from speech recognition, not measured for this product.** It is
  the best available evidence that returns are log-linear, but no vision-based personalisation paper
  reports a comparable curve (`PERSONALISATION_AND_FRICTION.md` §1.3), so R7's specific 90-second figure is
  a plausible starting point to A/B, not a derived optimum.
- **Adherence figures are drawn from clinical, disease-motivated cohorts** (heart-failure eHealth studies,
  ResearchKit health studies) — an *upper bound* on a consumer cosmetic-tracking product, not a like-for-like
  comparison. The true retention curve for Axis specifically is unknowable until the product ships and is
  instrumented; the cadence recommendation in §7 should be treated as a starting hypothesis to validate
  against real usage data in week one, not a settled design.
- **The mirror-assisted white space (§8) and the check-standard mechanism (§9's monthly rung) are both
  `[inference]`-tagged product designs with no prior art found anywhere in the corpus that runs them for a
  self-photographed human target.** They are recommended on structural grounds (the patterns are validated
  in adjacent metrology fields) but are unvalidated for this specific application.
