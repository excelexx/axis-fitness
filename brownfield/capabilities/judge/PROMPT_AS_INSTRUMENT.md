# The prompt as a measuring instrument

**Audience: an agent about to edit `ios/Axis/Judge/JudgePrompt.swift`.** Read
this first. The edit is one line of text and its consequences are not local.

**Status:** the argument is `[inference]` and `[implementation]`. The
sensitivity it argues about is **NOT MEASURED** — `JudgePromptVariant` is the
harness built to measure it and has never been run against a live provider.

---

## 1. The claim

In a product that outputs a longitudinal series, the prompt is not
configuration. It is the instrument, in the same sense that a set of callipers
is an instrument: change it and every subsequent reading is on a different
scale, whether or not anyone notices.

This is not an analogy stretched for effect. Consider what the shipping prompt
actually specifies:

- **The units.** "improved" is defined *in the prompt* as "moved the way the
  user wants", with an explicit fallback mapping for blemishes and muscles.
  Delete that sentence and "improved" means whatever the model thinks it means.
- **The zero point.** "Prefer 'unchanged' over inventing a small change"
  establishes where the needle rests absent signal. Without it the resting
  position is unknown and probably not zero.
- **The exclusions.** The confound list tells the model which observable
  differences are not measurements. That is a calibration statement.
- **The precision.** "at most 3 items each, under 12 words each" bounds the
  output.
- **The refusal condition.** "return 'unclear' and say so" is the instrument
  declining to read rather than reading badly, which is the single behaviour
  this product is built on.

An edit to any of those changes what a verdict means. Two verdicts written
either side of such an edit are not two readings of the same quantity.

## 2. What the codebase already does about it

Better than most, and worth knowing before you add anything.

| Mechanism | Where | What it protects |
| --- | --- | --- |
| `JudgePrompt.version` | `JudgePrompt.swift` | The scale identifier. Recorded per verdict. |
| Cache key includes prompt version | `JudgeCache.key` | A prompt edit **misses** rather than serving an answer measured differently. |
| Cache load filters on version | `JudgeCache.loadIfNeeded` | Answers under an old prompt are dropped, not migrated. |
| Labels partitioned by version | `JudgeAgreement.partitioned` | An agreement rate is never pooled across instruments. |
| One prompt for all providers | `decisions/JUDGE_PROVIDER_SELECTION.md` D5 | A model comparison varies the model only. |

The pattern is deliberate and it mirrors `Template.swift`, which does the same
thing for the *reference photograph*: `referenceEpoch` exists because verdicts
against different baselines are distances from different origins, and epochs are
never pooled. The prompt version is the same idea applied to the question rather
than the baseline.

**Neither mechanism can protect a series across a prompt edit.** They protect
against *silently* comparing across one. The series still breaks; it just breaks
visibly.

## 3. The three tiers of edit

Not all edits are equal, and treating them as equal leads either to paralysis or
to carelessness.

### Tier 1 — free. No version bump.

Changes that cannot alter the distribution of answers:

- Comments and doc comments.
- Whitespace that does not reach the model. **Careful:** the prompt is joined
  with `\n` and filtered for empties, so most whitespace *does* reach it.
- Refactoring `text(for:)` while asserting byte-identical output.

If you cannot state why the model's output distribution is unchanged, it is not
Tier 1.

### Tier 2 — bump the version. Ordinary.

Any change to the words the model receives, however small:

- Adding a confound (e.g. skin oil, time of day — see `CONFOUND_TAXONOMY.md`
  §3, opportunity 3).
- Rewording a rule.
- Changing the goal or interval phrasing.
- Reordering the rules.

**Reordering counts.** Instruction order affects LLM output. A reordering that
"changes nothing" changes the instrument.

Bumping the version costs a cold cache and a partition boundary in the agreement
data. Both are correct outcomes, not costs to be avoided.

### Tier 3 — bump the version and record a decision.

Changes to what the output *means*:

- The definition of "improved".
- The `unchanged` preference.
- The refusal condition.
- The response schema.

These need an entry in `decisions/`, because a later agent reading a verdict
history needs to know that the units changed, not merely that the wording did.
A version number tells them *that* it changed; only a decision record tells them
*how*.

## 4. The batching rule

**If you are making several Tier 2 edits, make them in one commit and bump the
version once.**

Every bump costs a partition boundary in the agreement data. `JudgeAgreement`
declines to report a rate below ten samples, so a series of small bumps produces
a series of sub-threshold partitions and **the app permanently reports "not
enough data"** while accumulating plenty of it. Three careful bumps are worse
than one careless one.

This is the least obvious hazard in this document and the easiest to walk into,
because each individual bump is correct.

## 5. What is not known

The whole of §1 is an argument from first principles. The empirical question —
*how much* does phrasing move the answer, relative to how much the model choice
does — is unmeasured.

Both outcomes are actionable and they point in opposite directions:

- **If sensitivity is low**, the version discipline is cheap insurance and the
  model bake-off measures what it claims to. Carry on.
- **If sensitivity is high**, the bake-off is confounded — a model difference and
  a prompt difference are indistinguishable in its results — and prompt
  engineering becomes higher-leverage than model selection. The default-model
  question would then be the *wrong* question to have spent effort on.

`ios/Axis/Judge/JudgePromptVariant.swift` measures this. Five variants, each
differing from the control in exactly one stated way, each carrying a hypothesis
so a difference is interpreted rather than observed. It is built and unit-tested
and **has never been run against a live provider.**

The single most informative variant is `withoutUnchangedPreference`. If removing
one sentence materially raises the rate of reported change, that sentence is
carrying the product, and it should be treated as Tier 3 rather than as a line
in a list.

## 6. Interaction with the confound taxonomy

`CONFOUND_TAXONOMY.md` §2 shows the comparability gate properly covering exactly
one confound. Everything else rests on the prompt naming it — which means the
prompt is currently doing the work of a control it is not.

An instruction is not a control. It can be ignored, and nothing detects when it
is. The taxonomy's opportunity 3 (adding skin state and time of day to the
prompt) is the cheapest available improvement precisely because it is only a
prompt edit — and it is also the least reliable, for the same reason.

**Prefer a gate over a prompt line where a gate is possible.** The prompt is
where you put a confound you cannot detect, not where you put one you have not
got round to detecting.

## 7. Checklist

Before you edit the prompt:

- [ ] Which tier is this? If unsure, it is Tier 2.
- [ ] Are there other pending prompt edits? Batch them (§4).
- [ ] Bump `JudgePrompt.version` in the same commit as the text change. Never a
      follow-up commit — a build shipping edited text under the old version
      writes mislabelled verdicts, and nothing detects that later.
- [ ] Tier 3? Add a `decisions/` record.
- [ ] Could a gate do this instead (§6)?
- [ ] Run `JudgePromptVariantTests`. The omission variants assert they are
      strict subsets of the control, so a reworded rule they anchor on will
      fail loudly rather than silently stop omitting anything.

That last item is the practical protection: the variant construction anchors on
literal prefixes from the shipping prompt, so rewording an anchored line breaks
a test rather than quietly producing a variant identical to the control.

## 8. Sources

`[implementation]` — `ios/Axis/Judge/JudgePrompt.swift`, `JudgeCache.swift`,
`JudgeAgreement.swift`, `JudgePromptVariant.swift`,
`ios/Axis/Face/Template.swift`.

`[inference]` — the instrument argument in §1, and the claim that instruction
order affects output. Neither is measured here, and §5 says so.

No external source consulted.
