# Capability dossier — visual judge (multimodal LLM as change adjudicator)


> **Added 2026-08-31, and not folded into the text below.** **11 repositories** and **8 papers** were catalogued against this capability and are *not* discussed anywhere in this dossier. They are in [`../../reports/SOURCE_CATALOG.json`](../../reports/SOURCE_CATALOG.json) (filter on `capability`), tabulated in `reports/CAPABILITY_MATRIX.md` §19, and synthesised in [`../../reports/BROWNFIELD_EXPANSION_2026-08-31.md`](../../reports/BROWNFIELD_EXPANSION_2026-08-31.md).
>
> Every one carries `NOT MEASURED` for repeatability, and the paper rows record that the full text was not read. Treat them as a verified reading list, not as evidence.

> **Verification status of this dossier.** Sections 3.x "as implemented" are
> derived from `ios/Axis/Judge/**` in this repository and are verifiable by
> reading that code and running `make verify`; they are tagged
> `[implementation]`, a tag this dossier introduces and which the corpus should
> adopt for claims sourced from our own shipped code. **No external vendor claim,
> benchmark figure, price, or latency number has been re-verified in this pass**,
> and none is asserted below. Where the corpus template asks for an accuracy or
> repeatability number and we do not have one, this dossier writes
> `NOT MEASURED` rather than importing a number from a model card. That is the
> honest state: this surface is the one place in Axis where a third party
> produces the user-facing judgement, and it has the least evidence behind it.

## 1. Scope

Covers: using a general-purpose multimodal LLM to compare **two photographs of
the same region of the same person, taken at different times**, and return a
direction of change (`improved` / `worse` / `unchanged` / `unclear`), a
magnitude, a confidence, and short lists of supporting evidence and confounds.

Explicitly does **not** cover, so the next agent does not assume it was checked:

- Any metric measurement. Circumference, volume, composition and landmark
  geometry belong to `capabilities/body/`, `capabilities/geometry/` and
  `capabilities/statistics/`. Nothing in this surface produces a number with a
  unit.
- Body scans. `ios/Axis/Body/**` makes no network calls at all and no judge is
  wired into it. `docs/BODY-SCAN-PLAN.md` gates every Body metric behind a
  validation claim that does not exist yet; routing a judge into Body would
  route around that gate.
- Face detection, alignment, segmentation, or the comparability gate that
  decides whether a pair is worth judging at all. That gate runs *before* this
  surface (`ios/Axis/Face/Comparability.swift`) and belongs to
  `capabilities/registration/`.
- Fine-tuning, distillation, or self-hosting. Only hosted general-purpose APIs
  were considered, for the reason in §6.

## 2. Candidate table

| Name | Kind | Input | Output | Platform | License (code / weights) | Maintained | Verdict |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Google Gemini (`gemini-3.5-flash-lite`) | commercial-api | 2 JPEG + text | JSON, schema-constrained | ios (HTTPS) | n/a / closed | yes | **ADOPT** (current default) |
| Google Gemini (`gemini-3.7-flash`) | commercial-api | 2 JPEG + text | JSON, schema-constrained | ios (HTTPS) | n/a / closed | yes | ASSESS |
| OpenAI (`gpt-5.2`, `gpt-5.2-mini`) | commercial-api | 2 image_url + text | JSON, `strict` schema | ios (HTTPS) | n/a / closed | yes | **TRIAL** (implemented, unmeasured) |
| Anthropic (`claude-sonnet-5`, `claude-opus-5`) | commercial-api | 2 image blocks + text | forced tool input | ios (HTTPS) | n/a / closed | yes | **TRIAL** (implemented, unmeasured) |
| On-device VLM (any) | oss-model | 2 images | free text | ios | varies | varies | HOLD — see §6 |
| Classical CV difference metrics | — | 2 images | scalar | ios | — | — | REJECT for this surface — see §6 |

All three ADOPT/TRIAL entries are implemented behind one protocol and are
selectable at runtime (`ios/Axis/Judge/JudgeProvider.swift`). Switching provider
is a settings change, not a code change.

## 3. Per-candidate detail

### 3.1 Common contract (applies to all three) `[implementation]`

- Interface: `VisualJudge` — `ios/Axis/Judge/VisualJudge.swift`. One method,
  `compare(_:) async throws -> Verdict`. Adding a provider means writing one
  conforming type.
- Prompt: single shared text, `ios/Axis/Judge/JudgePrompt.swift`, carrying an
  explicit integer `version`. Providers are asked the identical question.
- Response shape: one JSON object, five required fields, expressed as a JSON
  Schema shared across providers and adapted per provider (§3.2–3.4).
- `temperature: 0` on all three. Not a style choice — the verdict cache assumes
  the same pair judged twice returns the same answer.
- Retry: `[429, 500, 502, 503, 504]`, three attempts, `0.4 × 2ⁿ` backoff,
  honouring `Retry-After` capped at 8 s.
- Post-processing, applied identically regardless of provider: confidence
  clamped to `0...1`; magnitude discarded when direction is `unchanged` or
  `unclear`; evidence and confounds truncated to 3 items.
- **Input to the model is two JPEGs, the target name, the goal, and the interval
  in days. Nothing else.** No identifier, no history, no prior verdict, no
  device or location data. Asserted by `JudgeRequestInspectorTests`.

**ACCURACY: NOT MEASURED.** No agreement-with-human-rater study has been run for
any provider on this task.

**REPEATABILITY: NOT MEASURED for run-to-run variance.** `temperature: 0` is
expected to make a provider self-consistent on an identical pair
`[inference]`, and the verdict cache is built on that assumption, but **this has
not been empirically verified against any provider** and should not be
described as though it has. Note the distinction the corpus insists on: even
perfect run-to-run determinism would say nothing about test–retest
repeatability across *re-photographed* pairs, which is the number this product
actually lives on and which is entirely unmeasured here.

**Known failure modes** `[implementation]` — each is handled in code, and each
is a case a naive adapter gets wrong:

- A refusal can arrive as a **200 response**, not an error status (§3.3).
- A provider may fence JSON in a markdown code block despite a schema.
- A provider may return `magnitude` on an `unchanged` verdict, contradicting
  itself. Dropped rather than rendered.
- A provider may return confidence outside `0...1`.
- Lighting, angle, distance and expression differences are read as change unless
  the prompt forbids it. This is the dominant error term (§5) and is the reason
  the comparability gate runs first and refuses pairs before a call is spent.

**Capture friction:** zero additional. This surface consumes photographs the
product already takes.

**What it eliminates:** the entire hand-built change-detection pipeline for
qualitative appearance — no segmentation, no landmarking, no per-attribute
classifier, no training data, no labelling.

**What remains unsolved after it:** everything numeric, everything validated,
and any claim of longitudinal comparability. See §5 and §7.

### 3.2 Google Gemini — ADOPT (default) `[implementation]`

- Endpoint: `https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent`
- Auth header: `x-goog-api-key`
- Structured output: `generationConfig.responseSchema` + `responseMimeType`
- Images: `inlineData` parts, base64, `image/jpeg`
- Refusal surfaces at `promptFeedback.blockReason`, or `finishReason == "SAFETY"`
- Adapter: `ios/Axis/Judge/GeminiJudge.swift`

Default-model rationale carried forward from the repository's own earlier
bake-off, recorded in `GeminiJudge`'s doc comment: `gemini-3.5-flash-lite` was
compared against `gemini-3.7-flash` and matched it on the cases tested —
including a same-skin/different-exposure pair correctly called `unchanged` —
while answering in roughly a second rather than tens of seconds.

**Status of that claim: `[anecdotal]`.** It is a small hand-run comparison, the
sample is not recorded here, and it has not been reproduced. It is the weakest
load-bearing claim in the judge layer, and it currently determines the default
model for every user. §7 treats this as the top open gap.

**REPEATABILITY: no published data found** for this task. Provider model cards
do not report appearance-change adjudication.

### 3.3 OpenAI — TRIAL `[implementation]`

- Endpoint: `https://api.openai.com/v1/chat/completions`
- Auth header: `Authorization: Bearer`
- Structured output: `response_format: json_schema` with `strict: true`
- Images: `image_url` parts carrying `data:image/jpeg;base64,…`
- Adapter: `ios/Axis/Judge/OpenAIJudge.swift`

**The trap worth recording for anyone adding a provider:** a structured-output
refusal arrives as a **200 response** with a populated `refusal` field and a
null `content`. An adapter that only inspects status codes reads this as an
empty answer rather than as a decision, and will report "malformed response"
for a case that is actually the provider declining. Covered by
`testOpenAITreatsAPopulatedRefusalFieldAsRefusal`.

**ACCURACY / REPEATABILITY: NOT MEASURED.** Implemented and unit-tested against
recorded responses; never run against real photographs in a comparison study.

### 3.4 Anthropic — TRIAL `[implementation]`

- Endpoint: `https://api.anthropic.com/v1/messages`
- Auth headers: `x-api-key` + `anthropic-version: 2023-06-01`
- Structured output: **no `response_format`.** The schema is expressed as a tool
  and forced via `tool_choice`, so the verdict arrives as a `tool_use` block's
  `input` — already an object, with no text to unfence.
- Images: `image` content blocks, base64 source
- Refusal surfaces at `stop_reason == "refusal"`
- Adapter: `ios/Axis/Judge/ClaudeJudge.swift`

**ACCURACY / REPEATABILITY: NOT MEASURED.**

## 4. Compositions

- **BEST MONOLITHIC** — a single hosted multimodal API doing prompt-to-verdict.
  This is what ships. The whole surface is one HTTPS call.
- **BEST COMPOSED** — comparability gate (ours, on-device) → hosted judge →
  local narration and clamping (ours). Also what ships, and the composition is
  the point: the two ends are where the app's honesty rules are enforced, and
  neither is delegated to the provider.
- **BEST COMMERCIAL MVP** — Gemini Flash-class. Latency dominates perceived
  quality here because the person is standing in a bathroom waiting.
- **BEST OPEN SELF-HOSTED** — none identified. See §6.
- **BEST MOBILE (fully on-device)** — none identified at usable quality. See §6.

## 5. Longitudinal verdict

**Would this detect a small within-person change over weeks?** Unknown, and that
is the correct answer today rather than a hedge — see NOT MEASURED above.

**Dominant error term:** acquisition, not the model. Lighting, angle, distance,
expression and skin wetness all produce apparent change larger than the real
signal over a short interval. The prompt names each and instructs the model to
list them as confounds rather than read them as change, but a prompt is a
mitigation, not a control.

**Is the bias stable or drifting?** **Drifting, and this is the fatal property
of the surface.** Three independent sources of drift:

1. **The model is not ours and can change under us.** A provider silently
   updating a model behind a name changes the instrument between two check-ins
   of the same series. Nothing in the API surfaces that. `judgeId` is recorded
   on every verdict so a series *can* be segmented by model afterwards, but a
   version change within one identifier is invisible.
2. **The prompt is the instrument.** Editing it changes what "improved" means.
   Mitigated by `JudgePrompt.version`, recorded per verdict, and the verdict
   cache misses across versions rather than serving an answer measured
   differently. This is the same discipline `Template.swift` applies to the
   baseline photograph with reference epochs.
3. **Sampling.** Mitigated by `temperature: 0`, unverified (§3.1).

Mitigations 2 and 3 are ours and are in place. **Mitigation 1 does not exist**,
and is not fully solvable against a hosted model. Any future claim of numeric
longitudinal change built on this surface has to confront it.

## 6. Kill list

- **On-device VLM (any current open model)** — HOLD, not REJECT. Would remove
  the network boundary entirely, which is the single largest privacy win
  available to this product, and would remove drift source 1 by pinning weights.
  Held because no candidate was evaluated for this task in this pass, and the
  quality bar is set by a hosted frontier model. **This is the most valuable
  unexplored branch in this dossier** — worth a dedicated pass, not a line here.
- **Classical CV difference metrics (SSIM, histogram, pixel diff)** — REJECT for
  *this* surface: no metric scale, and they measure image difference rather than
  change in the named attribute, so lighting dominates the signal. Retained
  in a different role — `Comparability.swift` uses framing ratio and brightness
  delta precisely as a *confound detector*, which is what they are good for.
- **Fine-tuning a smaller model on labelled pairs** — REJECT for now: requires a
  labelled longitudinal dataset of intimate photographs, which the product
  cannot ethically assemble from users and which does not exist publicly. See
  `datasets/DATASETS_AND_BENCHMARKS.md`.
- **Automatic provider fallback on failure** — REJECT, deliberately. A verdict
  from a model the person did not choose is not the measurement they asked for,
  and silently substituting one would break the attributability that `judgeId`
  exists to provide. Implemented as an explicit non-feature; recorded in
  `docs/JUDGE.md`.

## 7. Open gaps

Ordered by how much they would change a decision.

1. **The default-model claim is unreproduced.** `gemini-3.5-flash-lite` is the
   default for every user on the strength of one hand-run comparison whose
   sample is not preserved. `JudgeEvaluation`
   (`ios/Axis/Judge/JudgeEvaluation.swift`) is the harness that makes this
   repeatable — it runs one pair past every configured provider concurrently and
   reports unanimity, majority, confidence spread and latency, and it refuses to
   manufacture a winner from a tie. **It has never been run on real
   photographs.** Doing so, on a preserved sample, is the highest-value next
   action for this surface.
2. **No agreement-with-human-rater study for any provider.** Without it,
   "the judge said improved" has no known relationship to "it improved".
3. **No test–retest study on re-photographed pairs.** Run-to-run determinism is
   not repeatability, and the corpus's core distinction applies here as
   everywhere: this is the number the product lives on and it is missing.
4. **No measurement of confound sensitivity.** The obvious experiment — the same
   subject, same day, deliberately varied lighting/angle/distance, expecting
   `unchanged` — is cheap, needs no ground truth, and directly tests the failure
   mode the prompt is written against. Nothing blocks it.
5. **Model-version drift is undetectable.** No mitigation identified for a
   hosted model updated behind a stable name.
6. **On-device inference unexplored** (§6).
7. **No cost model.** Per-comparison price is not recorded, so the daily budget
   ceiling (120, `JudgeBudgetLedger`) is a runaway guard chosen without a cost
   figure behind it, not a spend limit.

## 8. Sources

Provider API surface details in §3.2–3.4 are `[implementation]` — sourced from
the adapters in `ios/Axis/Judge/` and from the recorded response fixtures in
`ios/AxisTests/JudgeFixtures.swift`, both of which are in this repository and
can be re-read.

Canonical vendor documentation entry points, listed for the next agent to work
from and **not re-verified in this pass** — treat any figure found there as
`[vendor]` and record an accessed date when you use it:

- Google Gemini API — `https://ai.google.dev/gemini-api/docs`
- OpenAI API — `https://platform.openai.com/docs`
- Anthropic API — `https://docs.anthropic.com/en/api`

The `gemini-3.5-flash-lite` default-model comparison is `[anecdotal]`, sourced
from the doc comment on `ios/Axis/Judge/GeminiJudge.swift`. **Its underlying
sample and numbers are not preserved anywhere in this repository**, which is
itself the finding recorded as gap 1.

No claim in §1–§7 rests on an unlisted external source, because no external
source was consulted in this pass.
