# Judge leverage map

**Audience: an agent choosing what to work on next in the judge surface.**
Ranked by expected value, with the reasoning for each rank stated so a
disagreement can be argued rather than merely felt.

**Companion to** `BROWNFIELD_LEVERAGE_MAP.md`, which ranks the measurement
surfaces. This one covers only the adjudication surface, which did not exist
when that document was written.

---

> **Superseded in part, 2026-08-30.** The protocol has now been run against a
> live provider on synthetic pairs
> (`benchmarks/results/2026-08-30-judge-trials.md`). Rank 1 is done for the
> synthetic case and the results move rank 2 **down** — the model handled 12° of
> pose rotation with no false positives, while illumination produced the only
> failures. The evidence-backed cheap move is now tightening `brightnessDelta`
> in `Comparability`, which does not appear on the list below at all.
>
> Ranks 3, 6 and 7 stand unchanged. Rank 1 for **real photographs** stands.

## The one-line summary

**Everything about this surface is built and almost nothing about it is
measured.** Three providers, a cache, a budget, diagnostics, an agreement
harness, a bake-off harness and a prompt-variant harness all exist. Not one
number has been produced by any of them. The highest-leverage work is not more
building — it is running what is already built.

---

## Rank 1 — Run the bake-off

**Cost:** ~2 hours plus ~90 API calls. **Blocks:** the default-model decision,
the prompt-sensitivity question, and the confound coverage question.

`benchmarks/JUDGE_BAKEOFF_PROTOCOL.md` exists, `JudgeEvaluationView` ships, and
between them the marginal cost of the first real measurement of this surface is
an afternoon and a few dollars.

What it settles, in order of importance:

1. **Whether `temperature: 0` is actually deterministic** (protocol §3). The
   verdict cache assumes this. If it is false for a provider, the cache is
   unsound for that provider and serves an answer that a fresh call would not
   have given. This is a correctness bug that nobody has looked for, and it is
   the cheapest check in the whole document.
2. **The false-positive rate on acquisition confounds** (§5.1). The number that
   should choose the default model, and the number the current default was
   never measured on.
3. **Per-confound attribution.** Set A varies one factor per pair, so a failure
   points at a row in `CONFOUND_TAXONOMY.md` — which tells capture guidance
   what to enforce, not just which model to pick.

**Why rank 1:** it is the only item that converts an existing pile of
unvalidated machinery into evidence, and three other ranked items below are
gated on its result.

---

## Rank 2 — A pose metric in the comparability gate

**Cost:** moderate. Vision is already linked. **Owner:** Face, not Judge.

`CONFOUND_TAXONOMY.md` §2 is the uncomfortable table: the gate covers **one**
confound properly (distance, via `framingRatio`). Pose is the largest ungated
one, and a 15° yaw changes apparent jawline definition more than weeks of
anything real.

The gate is the only layer that can *refuse*. Capture guidance is advice;
the prompt is an instruction. A confound the gate cannot see is a confound
whose handling is entirely advisory.

**Why rank 2 rather than 1:** it is a build, and rank 1 tells you whether the
model already handles pose well enough that the gate need not. Run the
measurement before building the mitigation.

**Note:** this is in the Face developer's files. It belongs in this map because
the leverage is on the judge's output, but it is not judge work.

---

## Rank 3 — Read the provenance already recorded

**Cost:** low. **Owner:** shared.

`CaptureProvenance` records hardware identifier, OS build, app version, physical
camera and `CaptureSource` on every check-in — deliberately, and with a doc
comment explaining that a library import and a camera capture travel different
image pipelines and that mixing them puts a step in the series that looks like a
change in the subject.

**Nothing reads any of it.**

The data is there, the reasoning is written down, and the consumer was never
built. Flagging a device or source change on a check-in — or feeding it to the
comparability gate as a hard refusal — is a small change against data already
being collected. Highest ratio of value to effort on this list.

---

## Rank 4 — Two prompt lines: skin state and time of day

**Cost:** trivial. **Gated on:** rank 1, weakly.

`CONFOUND_TAXONOMY.md` C5 and C8 are the two confounds least covered by any
layer. C8 (time of day) is covered by *nothing* — the prompt states the interval
in days and never the hour, and facial oedema is greatest on waking.

Two sentences in `JudgePrompt.text`, one version bump.
**Batch them into a single edit** — `PROMPT_AS_INSTRUMENT.md` §4 explains why
two separate bumps are worse than one.

**Why only rank 4 despite being trivial:** it is a prompt line, and
`PROMPT_AS_INSTRUMENT.md` §6 is blunt that an instruction is not a control.
This buys a real but unmeasurable improvement. Do it while doing something
else, not as a day's work.

---

## Rank 5 — Run the prompt-variant harness

**Cost:** ~40 API calls. **Gated on:** rank 1 (share the sample).

`JudgePromptVariant` answers whether the bake-off is measuring what it thinks it
is. If phrasing moves the answer as much as model choice does, rank 1's result
is confounded and prompt engineering outranks model selection entirely.

The single most informative run is `withoutUnchangedPreference`. If deleting one
sentence materially raises the rate of reported change, that sentence is
carrying the product.

**Why rank 5 rather than alongside rank 1:** it needs the same sample, so run it
second and reuse. Running it first tells you about the prompt without a baseline
for the model.

---

## Rank 6 — Reach ten agreement samples

**Cost:** the operator's attention, over time.

`JudgeAgreement` correctly refuses to report a rate below ten samples, which
means the feature currently reports nothing and will keep reporting nothing
until somebody uses it deliberately. It is not a bug and should not be
"fixed" by lowering the threshold.

The fastest honest route is the evaluation screen: it already asks for a reading
after each run, so the bake-off in rank 1 produces agreement samples as a side
effect. **Twenty-four pairs is over the threshold.** Rank 1 and rank 6 are the
same afternoon.

---

## Rank 7 — Walk the on-device branch

**Cost:** high. **Gated on:** rank 1 for a comparison baseline.

`ON_DEVICE_EVALUATION_FRAMEWORK.md` has the acceptance criteria. It would close
gap 5 (model-version drift, currently unmitigated and named as the fatal
property of the surface) and dissolve gap 7 (no cost model), and it would remove
the only exception in every privacy document in the repository.

**Why rank 7 despite the largest payoff:** the criteria are gates, and the
decisive one — false-positive rate against acquisition confounds — needs the
hosted baseline that rank 1 produces. Walking it first risks accepting a local
model that is worse than what ships, or rejecting one that is better, with no
way to tell which.

---

## Not ranked: things that look like work and are not

- **A fourth provider.** Three already exceed what has been measured. Adding a
  fourth increases the unmeasured surface.
- **Automatic fallback on failure.** Explicitly rejected
  (`decisions/JUDGE_PROVIDER_SELECTION.md` D3) and the reasoning has not
  changed.
- **Lowering the agreement threshold to make the screen show something.** The
  threshold is the feature.
- **Wiring the judge into Body.** Blocked by `docs/BODY-SCAN-PLAN.md` until a
  validation claim exists. Doing it would route around the release gate.
- **Tuning the prompt per provider.** Rejected (D5). It would make the bake-off
  meaningless, which is the opposite of rank 1.

---

## The shape of the list

Ranks 1, 5 and 6 are the same afternoon and produce the evidence that ranks 2
and 7 need. Rank 3 is independent and cheap. Rank 4 rides along with anything.

**Nothing on this list is blocked by missing code.** Every harness the top of
this list needs is built, tested, and unused. That is the actual finding: this
surface is over-built relative to what is known about it, and the correction is
measurement rather than construction.

## Sources

`[implementation]` throughout, from the paths named inline. The rankings are
`[inference]` — one agent's ordering, argued rather than measured, and a later
agent with a bake-off result in hand should expect to reorder it.
