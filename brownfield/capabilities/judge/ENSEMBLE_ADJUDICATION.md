# Capability dossier — ensemble adjudication (disagreement as signal)

> **Verification status.** Everything tagged `[implementation]` is derived from
> `ios/Axis/Judge/EnsembleJudge.swift`, `JudgeDisagreement.swift` and their tests,
> and is verifiable by reading that code and running `make verify`. Everything
> tagged `[inference]` is reasoning, not evidence. **The central empirical
> question — how often independent models disagree on real check-in photographs
> — is `NOT MEASURED`.** The instrument to measure it ships (§5); no reading has
> been taken. Do not cite this dossier as evidence that ensembling improves
> accuracy. It is not.

## 1. Scope

Covers: asking **more than one** multimodal LLM the same comparison question
about the same pair of photographs, combining the answers into one verdict, and
treating the *degree of disagreement* as information about how much to trust it.

Does **not** cover, so the next agent does not assume it was checked:

- Ensembling for accuracy in the ML sense — bagging, boosting, weighted voting
  learned from labelled data. There is no labelled data for this task
  (`JUDGE.md` §2, gap 2). The combination rules here are hand-specified and
  conservative by construction, not fitted.
- Any claim that agreement implies correctness. §3.2 is explicit that it does
  not, and the implementation enforces the asymmetry.
- Body scans. `ios/Axis/Body/**` still makes no network calls and no judge of
  any kind is wired into it.
- Cross-provider *routing* (pick the best model per case). That is a different
  idea with a different failure mode and was not built.

## 2. The problem this addresses

`benchmarks/results/2026-08-30-judge-trials.md` put forty synthetic pairs past
the default model across eight acquisition confounds. Seven produced nothing.
One did: on a brightened pair where nothing about the subject changed, the model
returned a **confident `improved`** — and had named the lighting difference as a
confound in its own answer. `[paper]`-grade this is not; it is our own
measurement on synthetic subjects, and it falsifies rather than validates.

Two things follow.

**`JudgeExposureGuard` handles that specific case** `[implementation]`, because
exposure is measurable before the call. It is a pre-flight gate with a threshold
derived from the measured luma of the failing pair.

**Most failure modes are not measurable before the call** `[inference]`. A model
that is confidently wrong for an unanticipated reason leaves no signal in a
single verdict: `confidence` is the model's opinion of itself, and a model that
is wrong is generally not aware of it. There is no pre-flight gate for "the
model was wrong for a reason nobody thought of".

Disagreement between independently-prompted models is the cheapest available
signal that survives that. It requires no theory about *why* a model failed, and
it is available precisely on the hard cases — the ones models disagree about.

## 3. As implemented

### 3.1 Combination rules `[implementation]`

`EnsembleJudge.combine` is static and pure; every rule below has a named test in
`ios/AxisTests/EnsembleJudgeTests.swift`.

| Rule | Behaviour | Why |
| --- | --- | --- |
| Majority | The most-voted direction carries. | — |
| Even split | Reports `unclear`, never an average. | Two models saying opposite things is the absence of an answer, not the mean of two. |
| Confidence ceiling | Never above the **lowest** confidence among agreeing members, then scaled by the agreeing share. | See §3.2. |
| Confidence on a split | Capped well below `VerdictNarrator.statableThreshold`. | A split panel must not be able to produce a sentence stating a direction. |
| Magnitude | The most cautious the agreeing members named; **absent** if any declined to name one. | Declining to size a change is a position. Inventing one overstates the panel. |
| Confounds | Unioned across **all** members, including outvoted ones. | Intersecting reports fewer caveats than the panel's most careful member. |
| Failed member | Excluded from both numerator and denominator. | A timeout is not a dissent. Counting it as one lets a flaky network manufacture uncertainty. |
| Tie-break | Fixed order, most-cautious-wins. | A dictionary's iteration order is not a decision. |

### 3.2 The asymmetry, stated `[inference]`

**Agreement may only ever lower a claim, never raise one.** This is the load-
bearing design decision and it is deliberately counter to how ensembles are
usually justified.

The usual justification assumes member errors are somewhat independent. That
assumption is not available here: these models share architecture families,
share large fractions of their pre-training distribution, and — critically —
share the *specific* failure mode this surface cares about. All three read
lighting, pose and framing from the same pixels using broadly similar visual
front-ends. Three models agreeing that a brightened photograph shows improvement
is three instances of one error, not three independent confirmations.

Disagreement carries no such assumption. If two models reach different answers
from identical input, the question is demonstrably hard for models of this kind
— which is a fact about the question, independent of why either one failed.

So: disagreement is evidence, agreement is not. `agreedConfidence` takes the
minimum rather than the mean for the same reason — a panel where one member says
0.9 and another 0.3 contains a model that is not sure, and 0.6 is a confidence
neither of them held.

### 3.3 Cost `[implementation]`

One request per member, per comparison. `JudgeBudgetLedger.check(calls:)`
verifies the **whole** panel fits before any of it runs, because stopping half
way leaves a partial consensus that is neither the panel's answer nor a single
model's. `JudgeCost.project(panel:...)` sums across members rather than
multiplying one member's figure, and refuses to produce a money figure at all
unless a rate is known for **every** provider on the panel — a total covering
one third of the spend reads as the whole of it.

### 3.4 One prepared pair, not N `[implementation]`

`JudgeImagePipeline.Policy.satisfying(_:)` computes the tightest policy across
the panel's providers and prepares **one** pair for all of them.

This matters more than it looks. Preparing per provider would send each model
slightly different pixels, and the panel's answers would then differ partly
because its inputs did — manufacturing exactly the disagreement the panel exists
to read. The signal would be contaminated by the pipeline.

## 4. What this is not

- **Not validated.** No study, ours or anyone's, shows that ensembling improves
  agreement with a human rater on this task. `JUDGE.md` gap 2 (no
  agreement-with-human-rater study exists for *any* provider here) is unchanged
  and is upstream of this dossier. An ensemble of unvalidated instruments is an
  unvalidated instrument.
- **Not a safety mechanism.** It cannot catch an error all members share, which
  is plausibly the largest error class.
- **Not free.** Three members is three bills.

## 5. The instrument, and what to do with it

Two measurements ship, both currently empty.

**`LiveEnsembleTrials`** (`ios/AxisTests/`) — synthetic pairs, skipped without
`AXIS_LIVE_JUDGE_KEY`. Asks the falsifiable pair of questions: does a panel
avoid a confident false positive on the measured exposure case, *and* does it
still report a real change rather than dissolving everything into `unclear`?
Both halves are required — the first is trivially passed by an instrument that
never commits.

Its panel is **homogeneous** (two Gemini models, because that is what one key
buys). This is the weakest form of the idea: two models from one provider share
training data and a serving stack, so they should correlate more than a
mixed-vendor panel. Whatever disagreement survives that is a **floor** on what a
mixed panel would find, not an estimate of it. The measurement understates,
which is the safe direction.

**`JudgeDisagreementLog`** — the rate on real photographs, in production, per
account and scoped per panel composition. `PanelReport.verdict` is written to be
able to say the feature is not worth its cost, in those words, when the split
rate is zero over a sufficient sample.

**Next agent: run the first, then read the second after a fortnight of real
use.** If the production split rate is near zero, this capability should be
withdrawn rather than defended — an ensemble whose members always agree is a
single model with a multiplied bill. That outcome is a legitimate result of the
measurement, not a failure of it.

## 6. Alternatives considered and rejected

| Option | Verdict | Why |
| --- | --- | --- |
| Weighted voting by past accuracy | REJECT | Requires labelled outcomes. None exist. Weights fitted to nothing are noise with authority. |
| Same model, N samples at temperature > 0 | REJECT | `temperature` is 0 throughout, deliberately — determinism is what makes the cache coherent and the prompt lab interpretable. Sampling variance also measures the sampler, not the question. |
| Route to the "best" model per case | HOLD | Needs a case classifier and a per-case accuracy estimate. Neither exists. Revisit only after gap 2 closes. |
| Chain-of-verification (one model checks another's answer) | ASSESS | Cheaper than a full panel and untested here. The obvious next experiment if the split rate proves too low to be useful. |

## 7. Provenance

- §2 failure: `[implementation]` + our own measurement, `benchmarks/results/2026-08-30-judge-trials.md`. Synthetic subjects.
- §3 rules: `[implementation]`, each with a named test.
- §3.2 asymmetry argument: `[inference]`. No citation. It is an argument, and a next agent is invited to attack it.
- §5 rates: `NOT MEASURED`.
