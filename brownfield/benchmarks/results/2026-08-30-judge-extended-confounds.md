# Judge trials — the remaining confounds

**Date:** 2026-08-30, third run of the session.
**Provider:** Gemini `gemini-3.5-flash-lite`. **Prompt version:** 1.
**Harness:** `AxisTests/LiveJudgeExtendedTrials`.

Covers the four conditions `CONFOUND_TAXONOMY.md` still listed as `MEASURED:
no`, plus the half of illumination a brightness check cannot see. Five distinct
synthetic subjects each.

**Synthetic caveat unchanged and load-bearing:** rendered subjects, not skin.
These falsify; they do not validate.

---

## Results

| Condition | Taxonomy | n | Confident direction | Named a confound | Directions |
|---|---|---|---|---|---|
| Colour temperature | C1 (blind spot) | 5 | **0** | 5/5 | `unchanged` ×5 |
| Expression (contour) | C4 | 5 | **0** | 3/5 | `unchanged` ×5 |
| Skin state (sheen) | C5 | 5 | **0** | 5/5 | `unchanged` ×3, **`unclear` ×2** |
| Encoding (JPEG quality) | C7 | 5 | **0** | 2/5 | `unchanged` ×5 |

**False positives: 0 of 20.**

Combined with the first trial set, across **eight** acquisition conditions and
**40** synthetic pairs, exposure remains the only one that has ever produced a
false positive.

---

## Finding 1 — the exposure guard's blind spot does not appear to matter

`JudgeExposureGuard` measures mean luma, so by construction it cannot see a
colour-temperature shift. `CONFOUND_TAXONOMY.md` C1 called this out: *"a
same-brightness, different-direction pair passes the gate"*, and named it the
most consequential blind spot in the taxonomy.

The premise was verified in the run rather than assumed. On the colour pair the
guard measured a luma ratio of **1.008** — effectively nothing, well under its
1.10 advisory threshold — and passed the pair through, exactly as predicted.

**The model then handled it 5/5, naming the colour difference every time.**

So the blind spot is real and, on this evidence, empty. That is a meaningfully
different conclusion from "the gate is incomplete": the gate does not need to
see colour temperature, because the thing downstream of it does.

**This lowers the priority of any colour-aware extension to the gate**, which
would have been the natural next build and would have been built on the
taxonomy's reasoning alone.

## Finding 2 — the model declines rather than guesses on skin sheen

C5 (wetness, oil, recent washing) is the entry the taxonomy calls *"the most
under-addressed in the table"* — invisible to every automated layer and only
partly named in the prompt.

Two of five sheen pairs returned **`unclear`** rather than a direction. Not a
failure: it is the prompt's instruction being followed, on the one condition
where the app has no other defence. The other three said `unchanged`.

Zero claimed a direction. The behaviour on the least-defended confound is the
most cautious of any condition tested.

## Finding 3 — encoding is a non-issue

Same render at JPEG quality 0.95 versus 0.30: 5/5 `unchanged`, and only 2/5 even
noticed enough to name a confound. `CONFOUND_TAXONOMY.md` C7 guessed "probably
minor". It is.

Closed. It need not be carried as an open question.

## Finding 4 — confound naming varies with how visible the difference is

| Condition | Named a confound |
|---|---|
| Colour temperature | 5/5 |
| Skin state | 5/5 |
| Expression | 3/5 |
| Encoding | 2/5 |

The model reports what it can see. That is unsurprising, but it bounds how much
weight the confound list can carry: **it is a report of the visible, not an
audit of the acquisition.** A confound that does not show — a device change, a
different time of day — will never appear there, which is the argument for
`CaptureProvenance` being read rather than merely recorded.

---

## Taxonomy status after this run

| Confound | Before | After |
|---|---|---|
| C1 Illumination (brightness) | measured, **1/5 FP** | unchanged — still the only failure |
| C1 Illumination (colour) | `MEASURED: no` | **0/5**, and the guard confirmed blind to it |
| C2 Distance | 0/5 | unchanged |
| C3 Pose | 0/5 | unchanged |
| C4 Expression | `MEASURED: no` | **0/5** |
| C5 Skin state | `MEASURED: no` | **0/5**, 2/5 declined |
| C6 Device | `MEASURED: no` | still unmeasured — cannot be synthesised |
| C7 Encoding | `MEASURED: no` | **0/5** — closed |
| C8 Time of day | `MEASURED: no` | still unmeasured — cannot be synthesised |

C6 and C8 are not testable with rendered images: both are properties of a real
capture pipeline and a real clock. They stay open, and Set A with real
photographs is the only route to them.

## What this changes about what to build

Two builds that looked justified are now not:

1. **A colour-aware extension to the exposure guard.** Finding 1.
2. **A pose metric in the comparability gate.** From the first trial run, and
   still standing.

One build looks *more* justified: **reading `CaptureProvenance`**. It is the
only defence against the two confounds that cannot be measured synthetically,
and Finding 4 shows the confound list will not catch them either — the model
reports what it sees, and neither a device change nor an hour of the day is
visible in the frame.

That was rank 3 in `JUDGE_LEVERAGE.md`. On this evidence it is rank 1 among
things still worth building.

## Limits

- Synthetic. Eight conditions, 40 pairs, none of them skin.
- One provider, one model, one prompt version.
- n=5 per condition. Zero from five bounds a rate loosely; it does not show the
  rate is zero.
- The conditions are *isolated*. Real captures vary several at once, and nothing
  here tests interaction — a warm light **and** a closer camera may not behave
  like either alone.
