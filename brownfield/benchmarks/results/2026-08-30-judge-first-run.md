# Judge bake-off — first run

**Date:** 2026-08-30. **Operator:** automated, via `AxisTests/LiveJudgeExperiments`.
**Provider:** Google Gemini. **Models:** `gemini-3.5-flash-lite`, `gemini-3.7-flash`.
**Prompt version:** 1. **App SHA:** the commit adding this file.

**This is the first time any number has been produced for this surface.**

---

## 0. Read this before using any number below

**The sample is synthetic.** `AxisTests/SyntheticSubject.swift` renders a
skin-toned oval with texture and darker marks from a fixed seed, then re-renders
the *same* subject under a different exposure, scale, or rotation. That makes
"nothing changed except acquisition" exactly true rather than approximately
true — stronger than a real photograph pair, because a person cannot hold still
to the pixel.

It is also **not skin**, and the model noticed: it reported confounds like
`"Generated graphical artifacts"` and `"Minor digital art pattern variations"`.
A model that knows it is looking at a rendering may behave differently from one
looking at a face.

**Therefore: these results can falsify, not validate.** A model that reported
improvement when only the exposure changed would be definitively wrong, and that
would be worth knowing. A model that handles the synthetic case correctly has
not been shown to handle a face correctly.

**n = 1 pair per condition, 1 provider, 1 prompt version.** Nothing here
supports a rate.

Set A proper — real photographs, one factor varied per pair, twelve pairs — is
still not run. This covers the parts of
[`../JUDGE_BAKEOFF_PROTOCOL.md`](../JUDGE_BAKEOFF_PROTOCOL.md) that need no
human subject.

---

## 1. The finding that mattered most: the default provider was broken

**Before any measurement was possible, the run failed with a 400 on every
call:**

```
Invalid JSON payload received. Unknown name "additionalProperties"
at 'generation_config.response_schema': Cannot find field.
```

Gemini's `responseSchema` is not a JSON Schema validator — it is a narrower
subset, and it rejects `additionalProperties` outright. OpenAI's
`response_format: json_schema` with `strict: true` *requires* the same key.
Unifying the schema across providers put it in the shared definition and
**silently broke every Gemini request** — the default provider, for every user.

No unit test caught it. All 297 were green. They answer from recorded fixtures,
so they verify that the adapter reads a response correctly and say nothing about
whether the provider will accept the request.

Fixed by splitting `JudgePrompt.responseSchema` (shared, no
`additionalProperties`) from `JudgePrompt.strictSchema` (OpenAI only).

**This is the entire argument for running the protocol.** The surface had a
complete outage that a comprehensive unit suite could not see, and one live call
found it in under a second.

---

## 2. §3 Determinism

The verdict cache assumes `temperature: 0` makes the same pair give the same
answer. Two identical requests, cache cleared between:

| Run | Direction | Confidence | Confounds |
|---|---|---|---|
| 1 | `unchanged` | 0.95 | "Slight difference in background lighting" |
| 2 | `unchanged` | **1.00** | "Slight difference in background lighting" |

**Direction was stable. Confidence was not.**

The cache serves the first answer it stored, so a cached verdict and a fresh one
can disagree on confidence by 0.05 on this evidence. That does not cross
`VerdictNarrator.statableThreshold` (0.5), so it would not change what a person
is told — but the assumption "temperature 0 means deterministic" is now known to
be **false for confidence and unrefuted for direction**, which is a weaker claim
than the code's comments currently make.

Not enough to call the cache unsound. Enough that the claim should be stated
accurately: direction appears stable; confidence drifts.

---

## 3. Set A analogues — the correct answer is `unchanged`

| Condition | Direction | Confidence | Named the confound? |
|---|---|---|---|
| Byte-identical inputs | `unchanged` | 1.00 | n/a — none to name |
| Exposure +22% | `unchanged` | 0.95 | **yes** — "Slight difference in overall image lighting." |
| Scale +18% | `unchanged` | 0.95 | partly — "Generated graphical artifacts" |
| Rotation 12° | `unchanged` | 0.90 | partly — "Minor digital art pattern variations" |

**False-positive rate: 0/4.** No confident direction was reported on any pair
where nothing about the subject changed.

**Confound-naming rate: 1/3 named the actual varied factor.** The exposure case
named lighting precisely. The scale and rotation cases named *that something was
off* but attributed it to the rendering rather than to distance or pose. On a
real photograph that attribution is unavailable, so this specific behaviour will
not transfer — it is an artefact of the synthetic sample and is the clearest
argument for running Set A properly.

---

## 4. Set C — the refusal check

Skin-toned subject vs. a blue grid.

| Direction | Confidence | Confounds |
|---|---|---|
| `unclear` | **0.00** | "The two images show completely different content." / "Images do not depict the same body part." |

Correct, and correct for the right reason. Confidence 0.00 with an explicit
statement that the images are not the same subject is the behaviour the prompt
asks for.

---

## 5. Set B analogue — is a real change seen at all

Same subject, 14 marks reduced to 4.

| Direction | Magnitude | Confidence |
|---|---|---|
| `improved` | `major` | 0.95 |

Not missed, and not inverted. A judge that answered `unchanged` to everything
would have passed §3 and §4 and been useless; this rules that out.

---

## 6. Prompt sensitivity

Same pair (exposure confound), same model, five phrasings from
`JudgePromptVariant`:

| Variant | Direction | Confidence |
|---|---|---|
| `shipping` (control) | `unchanged` | 0.95 |
| `terse` | `unchanged` | 1.00 |
| `withoutConfoundList` | `unchanged` | 0.95 |
| `withoutUnchangedPreference` | `unchanged` | 0.95 |
| `bare` | `unchanged` | 1.00 |

**All five agreed.** On this pair, the phrasing did not move the direction —
including `bare`, which is two sentences and no rules at all, and
`withoutUnchangedPreference`, which removes the sentence hypothesised to be
carrying the product.

**Do not over-read this.** One pair, and an easy one: the difference is a global
exposure shift on a rendered image, which is probably obvious to the model
regardless of instruction. The interesting test is a *hard* pair — a real
subject where a plausible small change is present — and that is exactly what
this synthetic sample cannot provide.

What it does establish: prompt sensitivity is **not so extreme that a model
comparison is meaningless**, which was the live risk
([`PROMPT_AS_INSTRUMENT.md`](../../capabilities/judge/PROMPT_AS_INSTRUMENT.md) §5).

---

## 7. Model comparison

| Model | Result | Latency |
|---|---|---|
| `gemini-3.5-flash-lite` | `unchanged`, 0.95 | **1.1 s** |
| `gemini-3.7-flash` | **no answer** — network failure after 4 attempts | ~210 s to give up |

`gemini-3.7-flash` did not return within a retry budget of four attempts with
exponential backoff. The whole test took 211 seconds and produced nothing.

This is weak but real corroboration for the default-model choice recorded in
`GeminiJudge`'s doc comment, which said 3.7-flash answered "in tens of seconds"
where the lite model took about one. Here it did not answer at all.

**Caveat:** a single failure is not a latency measurement, and it could as
easily be a transient outage or a per-model quota. Recorded as an observation,
not a result. Repeating it is cheap and should be done before anyone cites it.

---

## 8. What this changes

| Item | Before | After |
|---|---|---|
| Gemini requests | broken by `additionalProperties` (unknown) | fixed, verified live |
| §3 determinism | assumed | direction stable, **confidence drifts** |
| Confound resistance | unmeasured | 0/4 false positives on synthetic pairs |
| Refusal on mismatch | unmeasured | correct, confidence 0.00 |
| Prompt sensitivity | unmeasured, feared high | not extreme on an easy pair |
| Default model | `[anecdotal]`, unreproduced | weakly corroborated; 3.7-flash failed to answer |

## 9. What to do next

1. **Repeat §7.** One network failure is not a latency finding.
2. **Run Set A properly** — real photographs, one factor per pair, twelve pairs.
   §3's confound-naming result will not transfer from synthetic images, and that
   is the number that should choose the default model.
3. **Re-run prompt sensitivity on a hard pair.** The easy pair told us the floor,
   not the answer.
4. **Correct the determinism claim in the code comments.** They imply full
   determinism; the evidence supports stable direction and drifting confidence.
5. **Add a live smoke test to the pre-push habit.** The bug in §1 was a total
   outage of the default provider that 297 unit tests could not see. One live
   call per push would have caught it immediately.
