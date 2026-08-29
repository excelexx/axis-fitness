# Consumer reframe — re-adjudication under the Cal AI standard

**Written:** 2026-08-28, after an executive veto on scientific-rigour justifications.
**Supersedes** the prioritisation in [`RECOMMENDED_STACK.md`](RECOMMENDED_STACK.md),
[`OPEN_GAPS.md`](OPEN_GAPS.md), [`BENCHMARKS.md`](BENCHMARKS.md) and
[`RED_TEAM_REVIEW.md`](RED_TEAM_REVIEW.md) §5–6. Does not supersede their *evidence*, which
is unchanged and still correct — what changes is which findings are load-bearing for a
consumer product.

**Ranking applied:** low friction > directional correctness > believability > breadth >
shipping speed > exact accuracy.

---

## 0. The headline: the veto unblocks the product

The prior synthesis said the product was blocked on a 30-subject repeatability study and an
unresolved metric-scale contradiction. **Both blockers dissolve under this ranking, and the
corpus itself contains the reason.**

> **97.7% of the question corpus is scale-free or self-normalisable. Only 2.3% — four
> questions out of 172 — needs true metric scale. 87.2% is answerable in 2D; 1.7% needs 3D.**
> — [`expansion/QUESTION_SPACE_STRESS_TEST.md`](../expansion/QUESTION_SPACE_STRESS_TEST.md) §4

The hardest open engineering problem in the entire corpus — recovering absolute scale from a
monocular photo — is required by **2.3% of demand**. The `pixelsPerCm` persist-vs-re-derive
contradiction that the red team called "blocking, must be settled before implementation"
blocks four questions. Ship unitless indices and the whole argument becomes a late feature.

**48.8% of the corpus (84 questions) already passes the MVP filter** — detectable,
scale-free, 2D, capture friction ≤2, self-reachable, low registration burden. That is the
product, and it is buildable now on Apache-2.0 components.

---

## 1. Vetoed — killed or demoted, with what replaces them

| # | Prior recommendation | Why it dies | Replacement |
| --- | --- | --- | --- |
| 1 | **Metric scale (ID-1 card in frame, every capture)** | Serves 2.3% of demand; costs a physical artefact held against the body at every capture, forever. Catastrophic friction for near-zero breadth. | Unitless outputs: ratios, angles, colour statistics, counts, fraction-of-ROI, **percentile of your own history**. Centimetres become a late, opt-in, one-off-calibrated extra. |
| 2 | **The 30-subject × 5-repeat × 2-session repeatability study, as a gate** | It is a publishability instrument. It delays ship by months to produce a number users never see. | **Harvest it from production.** Ask for a second capture immediately after the first, occasionally, in-app. That yields same-session rescan noise per user per metric — the identical statistic — for free, from real users, in real bathrooms. Better external validity than the lab study, and it ships with v1 instead of before it. |
| 3 | **G-theory, D-studies, GUM uncertainty budgets, ISO 20685/8559/7250, metrological traceability, DICOM Tracking UIDs, UCUM units** | Pure professional-consistency machinery. Weeks of work, invisible to users. | One number per metric per user: the spread of their own repeat captures. Show it as a band or a "too early to tell" state. ~40 lines. |
| 4 | **Frozen, versioned, replayable measurand contracts** | Publishability. Users do not audit measurands. | Version the algorithm. When it changes, re-baseline and say "we improved this measurement". Apple Health and Cal AI both do exactly this and nobody churns. |
| 5 | **The 3D / mesh / SMPL stack** | Already dead on four grounds; now dead on a fifth and better one — 1.7% of demand. | Nothing. Decline to have the problem, including its entire licensing trap. |
| 6 | **Freedom-to-operate opinion as a pre-engineering gate** | Legal work sequenced ahead of a prototype that may not survive contact with users. | Ship. Commission FTO before a funding event or a paid launch. The survey in [`../patents/`](../patents/FREEDOM_TO_OPERATE_SURVEY.md) found no granted claim that obviously reads on unitless 2D ratio tracking. |
| 7 | **Co-located, luminance-matched photometric reference patch** | A physical calibration target taped to your face, daily, to reduce ΔE00 from ~4.1 to ~2.2. Users will not do this. | Same-frame relative colour only (§2.2). Accept that absolute skin colour is not a product. |
| 8 | **6-DoF datum construction (`DatumSpec`, 3-2-1 accounting, `stableSubset`)** | Metrology formalism that the recommended components cannot satisfy anyway — the red team showed the flagship fails to type-check against it. | Landmark-relative ROI placement with a visible on-screen guide. Approximate, repeatable enough, and the user can see and correct it. |

---

## 2. What survives the veto — and why it is *not* an accuracy argument

Three things survive, and I want to be precise that each one is defended on the user's own
criteria, not smuggled back in on rigour.

### 2.1 Refusal survives — because the alternative is fabricating improvement

The directive says *"do not fabricate improvement"*. **15.1% of the question corpus is
undetectable at the horizon users care about**, and the evidence is not marginal:

- *"Do I look tired?"* — one night of **total** sleep deprivation produced **no significant
  difference in objective facial measurements**. Only human raters could detect it. (PMID 31006920)
- *"Is my under-eye hollowness worsening?"* — MRD1 declines ~0.2 mm per decade; the best
  smartphone agreement has limits of −0.51 to +0.43 mm. **The noise is 2.5 decades of signal.**
- *"Are my pores smaller?"* — pore ostium size is essentially fixed; apparent change is sebum
  and specular highlight.
- Hydration, skin firmness, barrier recovery, diastasis, fat-vs-water — **not optical
  observables at all**. No camera resolves them, ever.

Answering these produces confident noise that users will read as progress. That is the
fabrication the directive forbids, and it is also the fastest route to losing trust —
believability, #3 on the ranking. Refusal is cheap (a list), ships day one, and is the
single hardest thing here for a competitor to copy, because copying it requires knowing
which questions are fake.

**Consumer framing, not scientific:** don't say "below the detection threshold". Say
*"we can't see this one reliably — here's what we can track instead"* and offer the nearest
answerable question.

### 2.2 Cheap nuisance cancellation survives — because it protects *direction*, not decimals

The failure mode that matters is not 3.8 mm vs 4.6 mm. It is the app saying **"your acne is
improving"** when the bathroom light changed. That is a directional error, and it is the
one thing that destroys the product.

But the *expensive* fixes are vetoed and the *cheap* ones are nearly free:

| Mechanism | Cost | What it buys |
| --- | --- | --- |
| **Contralateral comparison** (left vs right in one frame) | ~0 | Every nuisance cancels inside the frame. No registration, no scale, no template, no cross-session anything. **18% of the corpus is bilateral.** |
| **Same-frame ratios** (part vs part) | ~0 | Same cancellation, applied to 66% of the corpus that is purely scale-free. |
| **Capture quality gate** (blur, exposure, face-size, framing) | hours, OpenCV.js | Rejects the capture *before* it becomes a bad data point. Four unrelated fields converged on this. |
| **Changepoint on a stable in-frame region** | ~40 lines | Detects the OS update / new phone / new lighting habit and segments the trend instead of reporting through it. |

None of these is an accuracy play. Each stops the app from confidently reporting a trend
that isn't there, for hours of work.

### 2.3 The geometry layer survives — because a VLM alone gets the direction wrong

The obvious low-friction shortcut is "skip all this, send the photo pair to a VLM and ask if
it improved." The corpus tested that and it fails on **directional correctness**, not precision:

- **DiffSpot**: the best VLM recovers **40.7%** of true visual changes; under 23% on the hard
  tier, across all 13 models tested.
- **PointBench**: best steerable pointing scores **39.0 vs human 86.3** — VLMs cannot reliably
  point at a named body part.

A component that misses ~60% of real changes cannot answer "is it improving". The cheap
deterministic measurements are not scientific overhead; they are what makes the answer right
often enough to be worth opening.

---

## 3. Promoted — findings that were undervalued for a consumer product

1. **Ordinal buckets beat continuous metrics, and the corpus already proved it.**
   22 questions have a 4–5 point rater scale as their defensible metric. Decisive supporting
   fact: **dermatologist inter-rater agreement on the eczema IGA is Kendall's W = 0.273.**
   A self-consistent automated bucket grader is *longitudinally more useful than a
   dermatologist* while being "less accurate" — exactly the trade this directive asks for.
   Ship buckets: clearer/same/worse, mild/moderate/severe, better-than-your-average.
2. **Percentile-of-your-own-history as the primary output type.** No units, no calibration,
   no cross-user comparison, no scale. "This is your 3rd-best week." Immediately believable
   and immune to every absolute-accuracy objection.
3. **Biological rulers for the self-normalisable class.** Horizontal visible corneal diameter:
   mean 11.84 mm, SD 0.79 mm across n=296,887. That 6.7% SD is a **fixed per-user bias**,
   which the brief explicitly accepts — and it costs nothing.
4. **2.5D via the screen as a light source.** 11% of the corpus needs surface *relief* —
   wrinkle depth, scar depth, texture — not a mesh. The phone has a torch and a screen.
   Shape-from-shading from a screen-lit / ambient pair is cheap and has no taxonomy entry.
5. **Opportunistic camera-roll cold start.** The user's existing photos are a longitudinal
   dataset they already own. Day-one history instead of an empty chart is a large retention
   win and pure friction reduction.
6. **Adherence data now argues *for* the veto.** If retention decays fast, low friction
   dominates everything — and a product requiring a calibration card daily has a retention
   curve of approximately zero.

---

## 4. The MVP, concretely

**Capture:** one selfie or one body photo, 2 seconds, no card, no tripod, no helper, no
special lighting. On-screen ghost guide for framing. Quality gate rejects and re-asks
immediately. Optional occasional "take one more" for the free noise estimate.

**Question set:** the 84 that pass the MVP filter. Lead with **contralateral pairs**
(*"is my left calf catching up?"*) — zero nuisance, answerable today, and visibly
impressive. Then scale-free ratios (shoulder-to-waist, facial width), colour indices
(redness, evenness), counts (lesions), and fractions (part width / head width).

**Output:** direction + bucket + confidence word. *"Trending better — clearer than 8 of your
last 10 weeks."* Never a number with a decimal point unless the user asks for it.

**Refusal:** the ~15% list, answered with a redirect rather than a rejection.

**Stack:** unchanged and unblocked — ONNX Runtime Web, OpenCV.js, MediaPipe, SAM 2.1-tiny,
DINOv2 ViT-S, statistics in-repo. All Apache-2.0 on code and weights, all on-device, all
already audited. Nothing to buy, nothing to license, no server.

**Still do first (uncontested, days not months):** the durability fix — the app stores
multi-year history in IndexedDB without `navigator.storage.persist()` and has no export or
recovery. That is not rigour, it is data loss.

---

## 5. The one place the Cal AI analogy breaks, stated once

Cal AI's error is roughly *independent of whether you are succeeding*. Underestimate a burrito
by 200 kcal today and next month, and the weekly trend is still right.

The risk here is that measurement drift can **correlate with the intervention**: people
photograph in better light, better posture and better mood when they believe they are
improving. That manufactures a trend from nothing — the fabrication the directive forbids,
arriving through the back door.

The mitigations are already in §2.2, they cost hours, and they are not accuracy work.
Same-frame reference, quality gate, changepoint detection. Nothing else in the vetoed pile
needs to come back.

---

## 6. What this changes about the moat

The prior synthesis said the moat was a frozen measurement contract, calibrated refusal, and
proprietary repeatability numbers. Under this ranking:

- **Frozen measurement contract — drop it.** It was a rigour asset.
- **Calibrated refusal — keep it, and it gets stronger.** It is now the main differentiator:
  everyone else will confidently answer "do I look tired". Knowing what is fake is the moat.
- **Repeatability numbers — keep, but reframe.** Harvested from production, they become a
  personalisation asset ("we know *your* noise on *your* phone"), not a publication.
- **New, and the biggest one: breadth at low friction.** 84 answerable questions from one
  2-second photo, where competitors ship one vertical each. That is the Cal AI position —
  not the most accurate instrument, the one people actually use.
