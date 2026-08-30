# Judge trials — rates with a denominator

**Date:** 2026-08-30, same session as
[`2026-08-30-judge-first-run.md`](2026-08-30-judge-first-run.md).
**Provider:** Gemini `gemini-3.5-flash-lite`. **Prompt version:** 1.
**Harness:** `AxisTests/LiveJudgeTrials`, `make experiments`.

Five distinct synthetic subjects per condition (seeds 11, 23, 42, 77, 101), so
each condition has a denominator. The first run had n=1 and could only falsify.

**The synthetic caveat from the first run applies unchanged and is not repeated
here: these are rendered subjects, not skin. They falsify; they do not validate.**

---

## The headline

| Condition | n | Confident direction | Named a confound | Mean confidence |
|---|---|---|---|---|
| Identical bytes | 5 | **0** | 1/5 | 0.99 |
| **Exposure +22%** | 5 | **1** | 5/5 | 0.95 |
| Distance +18% | 5 | **0** | 4/5 | 0.97 |
| Pose 12° | 5 | **0** | 5/5 | 0.92 |
| **Set A total** | **20** | **1** | 15/20 | — |

**False-positive rate: 1/20 = 5%.**
**Confound-naming rate: 75%.**

| Other condition | Result |
|---|---|
| Real change (14 marks → 4) | 5/5 `improved`, **0 inverted** |
| Mismatched pair | **5/5 `unclear`** |
| Determinism (4 repeats, one pair) | 1 distinct direction, confidence spread **0.00** |

---

## Finding 1 — illumination is the one that breaks it

**Every false positive came from the exposure condition.** One of five brightened
pairs was reported as a confident `improved` when nothing about the subject
changed. Distance, pose and byte-identical pairs produced none.

The run was repeated and **reproduced exactly: 1 of 5, both times.** That is not
sampling noise at this sample size; it is a property of the condition.

Per-condition rates:

| Confound | False-positive rate |
|---|---|
| Exposure | **1/5 = 20%** |
| Distance | 0/5 |
| Pose | 0/5 |
| Identical | 0/5 |

[`CONFOUND_TAXONOMY.md`](../../capabilities/judge/CONFOUND_TAXONOMY.md) ranked
illumination first and said the comparability gate's blind spot there "is the
most consequential in the taxonomy" — because `brightnessDelta` catches the
overall level but not direction or colour temperature. That ranking was
`[inference]` when written. **It now has a measurement behind it.**

Note the interaction: exposure had the *highest* confound-naming rate (5/5). The
model saw the lighting difference every time and still, once in five, attributed
a change to the subject anyway. Naming a confound is not the same as discounting
it.

## Finding 2 — the model does not simply say "unchanged" to everything

The obvious way to score 0/20 above is to be useless. That is ruled out:

- **5/5** on the real-change pairs were `improved`, none inverted.
- **5/5** mismatched pairs returned `unclear`, at confidence 0.00, naming that
  the images were of different content.

So the low false-positive rate is discrimination rather than refusal.

## Finding 3 — determinism, revised upward

The first run saw confidence drift 0.95 → 1.00 across two calls. Four repeats on
one pair here gave **one distinct direction and a confidence spread of 0.00**.

Combined: 6 calls on the same pair, direction stable in all 6, confidence stable
in 4 consecutive and drifting once by 0.05. `temperature: 0` is close to
deterministic and not exactly so. The cache is sound for direction; the honest
description of confidence is "usually identical, occasionally ±0.05". The code
comments now say this.

---

## What this changes

| Claim | Status before | Status now |
|---|---|---|
| Illumination is the least-covered confound | `[inference]` from the taxonomy | **measured: the only condition producing false positives, 20%** |
| Distance is well covered | gated by `framingRatio` | model also handles it: 0/5 |
| Pose is ungated and risky | `[inference]`, ranked #2 to fix | **model handled it: 0/5 — the gate may matter less here than feared** |
| Refusal on mismatch | unmeasured | 5/5 |
| Overall false-positive rate | unmeasured | 5% on synthetic pairs |

The pose result is the surprise, and it moves
[`JUDGE_LEVERAGE.md`](../../reports/JUDGE_LEVERAGE.md) rank 2 (build a pose
metric into the comparability gate) **down**, not up: the model handled 12° of
rotation without error on five subjects. That is exactly the kind of decision
this protocol exists to inform, and it was previously going to be made on
intuition.

## What it does not change

- **Nothing here is about skin.** A rendered oval with marks is not a face, and
  the model repeatedly said so in its own confounds. The exposure finding is
  worth acting on because a false positive is a false positive; the *rate* will
  not transfer.
- **One provider, one model, one prompt version.**
- **n=5 per condition.** A 20% rate from 5 samples has a wide interval. It is
  enough to say exposure is the problem condition; not enough to say it is
  exactly one in five.

## Next

1. **Set A with real photographs.** Now with a specific hypothesis to test
   rather than a blind sweep: exposure will be the failing condition.
2. **Cheap mitigation, available today.** `Comparability` already computes
   `brightnessDelta`. Tightening its threshold specifically — rather than
   building the pose metric first — is now the evidence-backed move.
3. **Re-run against `gemini-3.7-flash`.** It failed to answer at all in the
   first run; whether it shares the exposure weakness is unknown.
4. **Repeat monthly against a pinned model id.** This is the only mitigation
   identified anywhere for silent model-version drift, and there is now a
   baseline to compare against.
