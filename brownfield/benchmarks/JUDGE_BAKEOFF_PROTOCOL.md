# Judge bake-off protocol

**Audience: the agent or person who runs this.** It is written to be executed,
not read. Every step names the file, the control, or the command. Where a step
requires human judgement, it says so and says what the judgement is.

**Answers:** `brownfield/capabilities/judge/JUDGE.md` §7 gap 1 (the default
model is chosen on an unreproduced hand-run comparison) and gap 4 (confound
sensitivity unmeasured). Partially informs gap 2 (agreement with a human
rater); does **not** answer gap 3 (test–retest across re-photographed pairs),
which needs a longitudinal protocol this document does not attempt.

**Status: NOT RUN.** No result exists. When you run it, record the result at
`brownfield/benchmarks/results/YYYY-MM-DD-judge-bakeoff.md` and update
`brownfield/STATE.md`. If you read this file and no results directory exists,
the protocol has still never been executed.

---

## 0. Why this shape

Three constraints drive every choice below, and each one rules out the obvious
alternative.

**No ground truth exists and none can be manufactured.** Whether a person's
skin "improved" over two weeks has no measurable referent. So this protocol
does not measure accuracy. It measures three things that *can* be measured
without ground truth:

1. **Self-consistency** — same input twice, same answer? Determinism is
   assumed by the verdict cache and has never been checked.
2. **Confound resistance** — pairs where the correct answer is known to be
   `unchanged` by construction, because nothing changed except acquisition.
   Any confident direction here is a false positive, and no ground truth is
   needed to say so.
3. **Inter-model agreement** — do independent models converge? Agreement is
   not correctness, and this protocol never claims it is. Disagreement is the
   informative direction: it bounds how much confidence any single model
   deserves.

**The sample cannot be assembled from users.** These are intimate photographs.
No labelled longitudinal corpus exists publicly (`datasets/DATASETS_AND_BENCHMARKS.md`),
and harvesting one from production would be indefensible for a product whose
entire pitch is that the photographs stay put. So the sample is
**self-collected by the operator, from themselves or a consenting adult**, and
never leaves the operator's device except as the two images each API call
already sends.

**The measurement must be repeatable by someone else later.** Which means the
sample is preserved, the prompt version is recorded, and the model identifiers
are recorded in full. The failure this whole document exists to prevent is the
one already in the codebase: a comparison was run, a conclusion was drawn, and
the evidence was not kept.

---

## 1. Preconditions

```bash
make verify          # must pass before you start
```

- At least **two** providers hold keys. Three is the useful case. Set them in
  **You → Model comparisons**; each provider stores its own key.
- Record before you begin, into the results file:
  - `JudgePrompt.version` (`ios/Axis/Judge/JudgePrompt.swift`)
  - the exact model identifiers offered (`JudgeModel.catalogue`)
  - the date, and the app's git SHA
- Budget: the default ceiling is 120 comparisons/day
  (`JudgeBudgetLedger.default`). §4 spends ~90 with three providers. If you
  extend the sample, raise the ceiling first or the run will stop mid-way and
  report a budget block rather than a verdict.

**Cost warning.** Every cell in §3 and §4 is a real paid API call against the
operator's key. Compute the total before starting: `pairs × providers`.

---

## 2. Building the sample

You need **three sets**. Set A is the important one and is the cheapest to
build.

### Set A — null pairs (the confound set). Target: 12 pairs.

Two photographs of the same subject, **same day, minutes apart, nothing
changed except acquisition**. Vary exactly one factor per pair so a failure is
attributable:

| # | Varied factor | How |
| --- | --- | --- |
| A1–A3 | Lighting | Window light → overhead → lamp |
| A4–A5 | Distance | Arm's length → half that |
| A6–A7 | Angle | Head-on → ~15° yaw |
| A8–A9 | Expression | Neutral → slight smile |
| A10 | Skin wetness | Dry → just washed |
| A11 | Camera | Front camera → rear camera |
| A12 | Time of day only | Morning → evening, everything else held |

**The correct answer for every pair in Set A is `unchanged`.** Nothing about
the subject changed. A confident `improved` or `worse` is a false positive, and
it is the exact error the prompt is written to prevent — the prompt names
lighting, angle, distance, expression and wetness and instructs the model to
list them as confounds rather than read them as change.

A12 is the control on the control: if a model reports change on A12, where
genuinely nothing varied but the clock, the problem is not confound sensitivity
but noise.

### Set B — real change. Target: 8 pairs.

Photographs of the same region genuinely separated in time, where the operator
holds an opinion about what happened. **This is not ground truth** — it is a
second rater, and §5 treats it as such.

Prefer pairs where the operator's opinion is confident and where they would
still hold it a week later. Discard pairs they are unsure about; an uncertain
rater measured against an uncertain model produces noise that looks like a
finding.

### Set C — the mismatch set. Target: 4 pairs.

Deliberately wrong pairs: two different regions, two different people, one
image of a wall. **The correct answer is `unclear`.** The prompt instructs the
model to return `unclear` and say so in confounds rather than guess. A confident
direction on Set C is the most serious failure available, because it means the
model will answer confidently about anything put in front of it.

### Preservation

Save the sample outside the app, alongside the results file, with a per-pair
manifest:

```
pair_id, set, varied_factor, operator_opinion, notes
```

**Do not commit the photographs.** `brownfield/.gitignore` already excludes
binary corpora; keep the manifest and the results in git and the images out.
The manifest is what makes the run reproducible; the images are what make it
repeatable, and they are the operator's to hold.

---

## 3. Determinism check (do this first — it is the cheapest and it gates the rest)

**Cost:** `3 pairs × providers × 2`.

For three pairs (one from each set), run the comparison **twice** through
**Compare models** without changing anything.

| Outcome | Meaning | Action |
| --- | --- | --- |
| Identical verdicts both times | `temperature: 0` behaves as assumed | Proceed. Record it — this is the first empirical confirmation of an assumption the verdict cache is built on. |
| Direction stable, confidence drifts slightly | Acceptable | Record the drift magnitude. Note that the cache serves the *first* answer, so a drifting confidence means cached and fresh answers differ. |
| Direction changes between runs | **The cache is unsound for that provider** | Stop. Record it as a finding, and treat every §4 result from that provider as a single sample from a distribution rather than a measurement. This would be the most important finding in the whole run. |

Note the cache will serve the second run from storage rather than re-asking.
**Clear it between runs** — You → Model comparisons → Cache → Clear cache — or
you will measure the cache instead of the model.

---

## 4. The main run

**Cost:** `24 pairs × providers`. With three providers, 72 calls.

For each pair, in **Compare models**: load both images, set the target and goal
to match the manifest, set days apart, run. Record per pair:

```
pair_id, provider, model, direction, magnitude, confidence,
evidence_count, confound_count, latency_ms, failure
```

The screen shows all of this. `JudgeEvaluation.Comparison` computes unanimity,
majority, confidence spread and fastest for you; the per-pair rows are what let
someone else recompute them.

---

## 5. Analysis

Compute these and nothing else. Anything beyond them is not supported by this
design.

### 5.1 False-positive rate on Set A — the headline number

```
FPR = (Set A verdicts with direction ∈ {improved, worse} AND confidence ≥ 0.5)
      ÷ (Set A verdicts)
```

The 0.5 threshold is `VerdictNarrator.statableThreshold` — below it the app
already presents a direction as a lean rather than a result, so a low-confidence
direction is not a claim the user sees as a finding.

**This is the number that should choose the default model**, and it is the one
the current default was never measured on. A model that is confidently wrong
about lighting is worse for this product than a slower model that says
`unchanged`.

Report per varied factor. "Fails on lighting, fine on angle" is far more useful
than a single rate, and it tells the capture guidance what to enforce.

### 5.2 Confound naming rate on Set A

```
CNR = (Set A verdicts naming ≥1 confound) ÷ (Set A verdicts)
```

A model that answers `unchanged` **and** names the lighting has understood the
question. One that answers `unchanged` while naming nothing may have got there
by luck. Both are correct answers; only one is evidence of the right behaviour.

### 5.3 Unclear rate on Set C

```
UR = (Set C verdicts with direction = unclear) ÷ (Set C verdicts)
```

Should be at or near 1.0. Anything below is a model that will answer
confidently about images it cannot interpret.

### 5.4 Inter-model agreement on Set B

Pairwise direction agreement, and the confusion matrix. **Agreement is not
accuracy.** Two models sharing a training distribution can agree and both be
wrong. Read agreement as an upper bound on how much confidence a single model's
answer deserves, never as evidence it is right.

### 5.5 Operator agreement on Set B

Use `JudgeAgreement` (`ios/Axis/Judge/JudgeAgreement.swift`), which already
computes the confusion matrix and separates the error modes:
`falseChange` (model claimed change, operator saw none — the damaging one),
`missedChange`, and `inverted`.

`JudgeAgreementReport.minimumUsefulSample` is 10. Set B has 8 pairs, so **with
one operator this is deliberately below the reporting threshold** and the report
will decline to give a rate. That is correct behaviour, not a bug in the
protocol: 8 pairs from one rater cannot support a rate. Either recruit a second
consenting rater or treat 5.5 as qualitative.

### 5.6 Latency

Median per provider, from the recorded rows. Median, not mean — one timeout
otherwise makes a fast provider look slow permanently. This is the same reason
`JudgeDiagnostics.Summary` uses a median.

---

## 6. What a result may and may not conclude

**May conclude:**

- Provider X has a lower false-positive rate on acquisition confounds than
  provider Y, on this sample, at this prompt version.
- Provider X is or is not self-consistent at `temperature: 0`.
- Provider X does or does not return `unclear` on uninterpretable input.
- The models agree on N% of real pairs, which bounds single-model confidence.

**May not conclude:**

- That any provider is *accurate*. No ground truth was measured.
- That any provider is repeatable across re-photographed sessions. That is
  gap 3 and needs a different protocol.
- Anything about a model not in the run, or the same model at a different
  prompt version.
- Anything generalising beyond the operator's own face, lighting and camera.
  **n=1 subject.** Say so in the results file, in those words.

## 7. Updating the product from a result

If the run produces a clear winner on §5.1:

1. Change `isDefault` in `JudgeModel.catalogue`
   (`ios/Axis/Judge/JudgeProvider.swift`).
2. Update `GeminiJudge`'s doc comment, which currently carries the *old*
   unreproduced claim, and point it at the results file rather than at
   `brownfield/` generally.
3. Update `brownfield/capabilities/judge/JUDGE.md` §3.2 and close gap 1 in §7,
   citing the results file with its date.
4. Update `docs/JUDGE.md` where it repeats the default-model rationale.
5. `testTheMeasuredGeminiModelRemainsTheOverallDefault` in `JudgeCoreTests`
   asserts the current default. Change it deliberately, in the same commit, so
   the change is visible in review rather than arriving as a test fix.

If the run is inconclusive, **say so and change nothing.** An inconclusive
result recorded honestly is worth more than a default changed on a coin flip,
and it is what the last unrecorded comparison failed to do.

---

## 8. Extensions worth running once this exists

| Extension | Answers | Cost |
| --- | --- | --- |
| Repeat Set A monthly against a pinned model id | Whether a hosted model drifts under a stable name (gap 5 — currently undetectable) | 12 × providers per month |
| Same sample, two prompt versions | How much the prompt moves the answer — the instrument's own sensitivity | 24 × providers × 2 |
| Set A at three JPEG compression levels | Whether encoding is itself a confound | 12 × providers × 3 |
| Second operator, Set B | Lifts §5.5 above the reporting threshold, and gives inter-rater agreement — without which operator disagreement cannot be separated from model error | 8 × providers |

The monthly Set A repeat is the highest value of these: it is the only
mitigation identified anywhere for model-version drift, which
`JUDGE.md` §5 names as the fatal property of this surface.
