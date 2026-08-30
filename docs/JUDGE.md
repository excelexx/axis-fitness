# The visual judge

Axis compares two photographs of the same part of one person and says which way
it moved. This document is about how that comparison is made, what it costs,
where the secrets live, and which rules exist to stop the app claiming more than
the evidence supports.

## The contract

Everything the rest of the app knows is in `ios/Axis/Judge/VisualJudge.swift`:

```swift
protocol VisualJudge {
    var id: String { get }
    func compare(_ request: CompareRequest) async throws -> Verdict
}
```

A `Verdict` is a direction (`improved`, `worse`, `unchanged`, `unclear`), an
optional magnitude, a confidence, and two short lists — what the model saw, and
what it noticed that was **not** change. Adding a provider means writing one
type that conforms to this. Nothing else in the app should learn a provider's
name.

## Layers

```
FaceCheckView                     a view, four lines
  └── FaceJudgeRunner             the only entry point
        ├── JudgeFactory          provider choice + stored key -> a judge
        ├── JudgeCache            answers already paid for
        ├── JudgeBudgetLedger     what may still be spent
        ├── JudgeDiagnostics      what actually happened
        └── VisualJudge           GeminiJudge | OpenAIJudge | ClaudeJudge
              ├── JudgePrompt     the question, versioned
              ├── JudgeTransport  one HTTP round trip
              └── VerdictDecoder  the answer, clamped

measurement, none of it on the check-in path:
  JudgeEvaluation        one pair, every provider — varies the model
  JudgePromptVariant     one pair, one provider, five phrasings — varies the question
  JudgeAgreement         the model against a person's own reading
  JudgeRequestInspector  what a request actually contains
  JudgeSupportBundle     the above, redacted, as a shareable file
```

The lower half exists because everything in the upper half was unmeasured. See
`brownfield/reports/JUDGE_LEVERAGE.md` — the finding there is that this surface
is over-built relative to what is known about it, and the correction is running
these rather than adding more.

`FaceJudgeRunner.run` is non-throwing. A failed comparison is not a failed
check-in: the photograph is still saved, and the reason is stored beside it.
Mapping a `JudgeError` to a sentence is a judge concern, so the view has no
`catch` to keep in sync.

## Rules that are not negotiable

**The prompt is the measuring instrument.** Editing a line of
`JudgePrompt.text` changes what "improved" means, which means verdicts written
before and after the edit are not on one scale. `JudgePrompt.version` is
recorded so a later reader can tell them apart. **Raise it whenever the text
changes.** This is the same discipline `Template.swift` applies to the baseline
photograph with reference epochs, for the same reason.

**Temperature is 0 everywhere.** Not a style choice. The same pair of photos
must not swing between check-ins because of sampling, and the verdict cache
assumes it does not. Measured once on Gemini: direction was stable across
identical runs, confidence drifted by 0.05. The cache is sound for direction and
approximate for confidence — see
`brownfield/benchmarks/results/2026-08-30-judge-first-run.md`.

**Magnitude is meaningless on `unchanged` and `unclear`.** `VerdictDecoder`
drops it even when a model returns one, so no surface can render a small change
the model also said did not happen.

**Confidence is clamped to 0...1 and shown as a label, never a number.** A
number on screen invites comparison between check-ins that were never measured
against each other. `VerdictNarrator` owns that wording; below 0.5 a direction
is stated as a lean rather than a result.

**Prefer saying nothing.** A wrong "it improved" is worse than a hedged "not
clear enough to call", because the whole product is someone deciding whether
something is working.

## Providers

| Provider | Structured output | Where a refusal hides |
|---|---|---|
| Gemini | `responseSchema` on `generationConfig` | `promptFeedback.blockReason`, or `finishReason == "SAFETY"` |
| OpenAI | `response_format: json_schema`, `strict: true` | a populated `refusal` field **with a 200 status** |
| Anthropic | a forced tool via `tool_choice` | `stop_reason == "refusal"` |

The OpenAI case is the one that bites: a refusal arrives as a successful
response, so an adapter that only checks status codes reads it as an empty
answer. There is a test for it.

`gemini-3.5-flash-lite` is the default. It was measured against
`gemini-3.7-flash` on a small bake-off and matched it on every case that
mattered — including the one that matters most, correctly calling a
same-skin/different-exposure pair "unchanged" — while answering in about a
second rather than tens of seconds. See `brownfield/`. Changing the default
discards that measurement.

## Keys

Keys live in the keychain, never in `axis.json`.

- `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`. `AfterFirstUnlock`
  because a comparison can begin while the device is locked;
  `ThisDeviceOnly` because a key restored onto another handset from an
  encrypted backup is a key its owner did not knowingly move.
- Scoped per account **and** per provider, mirroring how `AccountStore`
  partitions everything else. A development account cannot read a real
  account's key.
- Cleared on account deletion. The keychain outlives the account directory, so
  a key left behind would survive a deletion someone asked for.

An earlier build kept the key as a plain field of `axis.json`.
`JudgeCredentials.migrateLegacyKeyIfNeeded` moves it on first open, and writes
to the keychain **before** clearing the plaintext — never the other way round.

## Cost

**Cache.** Keyed on both image digests, the target, the goal, the interval, the
judge id and the prompt version. A model switch or a prompt edit misses rather
than serving an answer measured with a different instrument. Images are
digested, never stored: the index is a file, and a file of base64 photographs
would undo the point of keeping captures in one protected place.

**Budget.** 120 comparisons a day by default, plus a 30-second cooldown after a
provider reports busy. Generous on purpose — it exists to catch a runaway loop,
not to ration normal use. Reaching it still saves the photograph and says so.
Cache hits are recorded but never charged; charging for them would make caching
bring the ceiling closer rather than push it away.

## Measuring it

None of this is on the check-in path. All of it reaches from
**You → Model comparisons**.

**Compare models** (`JudgeEvaluationView`) runs one pair past every provider
holding a key, concurrently, and reports unanimity, majority, confidence spread
and latency. A tie produces no majority — rounding two-against-two to a winner
would be the manufactured confidence this app avoids everywhere else. Cost is
stated before the button, since it spends one call per provider.

**Agreement** (`JudgeAgreementView`) compares the model against the person's own
reading, recorded after each evaluation run. Rendered as a confusion matrix
rather than one accuracy number: a model claiming a change the person cannot see
manufactures progress, a model missing one they saw is cautious, and a model
disagreeing about direction means one of the two is reading the pair backwards.
Below ten samples no rate is reported at all — **that threshold is the feature,
not a limitation to be tuned away.**

**What gets sent** (`WhatGetsSentView`) is derived from the request the adapter
would actually issue, via `outboundRequest(for:)`, rather than from a
description maintained beside it. A description maintained beside the thing it
describes eventually lies.

**Prompt variants** (`JudgePromptVariant`) hold the model fixed and vary the
question — the mirror of Compare models. Built because a bake-off that varies
both is measuring neither. Adapters take the prompt as a parameter defaulting to
`JudgePrompt.text`; `JudgeFactory` never passes one, so a variant cannot reach a
real check-in.

**Support file** (`JudgeSupportBundle`) collects settings, usage and recent
outcomes into readable text. Reports whether each provider has a key, never the
value. A test asserts no long alphanumeric run appears anywhere in a populated
bundle — that shape is both an API key and base64 image data.

The protocol for using these is
`brownfield/benchmarks/JUDGE_BAKEOFF_PROTOCOL.md`. **It has never been run.**

## Development

`ScriptedJudge` (debug builds only) answers from a digest of the two images.
Every verdict rendering and every failure branch is reachable with no key and no
network, and it is deterministic because the cache assumes judges are. Turn it
on under **You → Model comparisons → Offline judge**, where its behaviour can
also be forced to refuse, be busy, return bad JSON, or fail offline.

## Testing

`JudgeTransport` is the seam. It exists rather than an injectable `URLSession`
because stating what a provider returned should take one line, not a
`URLProtocol` subclass and a global registry:

```swift
let transport = JudgeStubTransport([.ok(JudgeFixture.geminiReply(...))])
let judge = GeminiJudge(apiKey: "k", transport: transport, policy: .immediate)
```

Use `.immediate` in tests so the retry policy keeps its shape without the waits.

Helper types in `AxisTests` carry an owner prefix (`Judge*`, `Auth*`, `Body*`)
because the test target is one compilation unit: two files defining
`makeImage()` is a compile error that blocks every test, not just the two that
collide.

## What is deliberately absent

- **No analytics.** `JudgeDiagnostics` is a bounded, local, 40-entry debugging
  aid. Nothing leaves the device and images are never recorded.
- **No automatic provider fallback.** If the chosen model fails, Axis says so
  rather than quietly asking a different model — a verdict from a provider the
  person did not choose is not the measurement they asked for.
- **No Body judging.** `ios/Axis/Body/` does not use the judge at all, and
  `docs/BODY-SCAN-PLAN.md` gates every Body metric behind a validation claim
  that does not yet exist. Wiring the judge into Body would route around that
  gate.
- **No accuracy claim.** Nothing here has been measured against ground truth,
  and none exists for "did this person's skin improve". The measurement tools
  above check self-consistency, confound resistance and inter-model agreement —
  none of which is accuracy, and the dossier
  (`brownfield/capabilities/judge/JUDGE.md`) says so in those words.
- **No telemetry.** `JudgeDiagnostics` is local and bounded at 40 entries. The
  support file is generated by the person, read by the person, and shared or not
  by the person.
