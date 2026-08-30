# Decision record — judge provider architecture

**Date:** 2026-08-30. **Status:** implemented, shipped in `ios/Axis/Judge/`.
**Supersedes:** the implicit single-provider decision embedded in the original
`GeminiJudge`.

**Audience: an agent deciding whether to change any of this.** Each section
states what was chosen, what it was chosen over, and — most importantly — **what
evidence would justify reversing it**. A decision with no stated reversal
condition is dogma, and the next agent has no way to tell the two apart.

---

## D1. Three providers behind one protocol, rather than one provider

**Chosen:** `VisualJudge` protocol with Gemini, OpenAI and Anthropic adapters,
selected at runtime from settings.

**Over:** staying single-provider; a server-side proxy that abstracts providers;
an off-the-shelf multi-provider SDK.

**Because:**

- The protocol already existed and was written for exactly this ("swapping
  providers later should mean writing one new type conforming to this
  protocol"). The cost of the second and third adapter was ~280 lines each,
  most of it envelope shape.
- A single provider makes the product's central claim hostage to one vendor's
  availability, pricing, and content policy. A refusal from one provider on a
  photograph of someone's own skin is not a rare event.
- It makes the bake-off possible at all. With one provider there is nothing to
  compare against, and the default-model question is unanswerable.

**Rejected — server-side proxy:** would introduce an Axis server, which the
product does not have and whose absence is a load-bearing privacy claim
(`SECURITY.md`: "there is no Axis server"). Adding one to abstract three HTTPS
calls would be the single largest architectural regression available.

**Rejected — multi-provider SDK:** three adapters totalling ~840 lines, of which
the genuinely provider-specific part is the envelope and the refusal location.
A dependency to avoid that is a dependency with app authority
(`THREAT_MODEL.md`) in exchange for very little.

**Reverse if:** two of the three providers are removed from the catalogue, at
which point the abstraction costs more than it returns.

---

## D2. `gemini-3.5-flash-lite` remains the default

**Chosen:** unchanged from the pre-existing default.

**Over:** switching to a newer or larger model; making the user choose on first
run with no default.

**Because:** the existing choice has *some* evidence behind it — a hand-run
comparison recorded in `GeminiJudge`'s doc comment — and the new providers have
**none**. Replacing a weakly-evidenced default with an unevidenced one is not an
improvement, it is churn that discards the only measurement anyone made.

**This is the weakest decision in this record.** The evidence is `[anecdotal]`,
the sample was not preserved, and it currently determines the instrument for
every user. It is carried forward on the principle that you do not discard the
only measurement you have because it is imperfect — not because it is good.

**Reverse if:** `benchmarks/JUDGE_BAKEOFF_PROTOCOL.md` produces a clear winner
on false-positive rate against acquisition confounds (§5.1 of that document).
That is the number that should decide this and it has never been measured.

**Rejected — no default, force a choice:** a first-run screen asking someone to
pick between three model names they have no basis to distinguish is a worse
experience than a default, and it would produce an effectively random selection
that then looks like a preference.

---

## D3. No automatic fallback to another provider on failure

**Chosen:** a failed comparison reports the failure. It does not silently retry
against a different model.

**Over:** the obvious reliability feature.

**Because:** a verdict from a model the person did not select is not the
measurement they asked for. Three consequences, in increasing severity:

1. `judgeId` is recorded per verdict so a series can be segmented by model.
   Silent substitution makes that record a description of what *happened*
   rather than of what was *chosen*, which is fine — but the person then has a
   series measured by two instruments without ever deciding to.
2. The verdict cache keys on `judgeId`. A fallback populates the cache under a
   model the person is not using, so later comparisons miss unpredictably.
3. Most seriously: the models disagree (this is the premise of the whole
   bake-off). A fallback silently substitutes one answer for a different one, at
   exactly the moment the person is least able to notice.

**Reverse if:** the bake-off shows inter-model agreement high enough that
substitution is not a change of instrument — and even then, only with the
substitution disclosed on the check-in.

---

## D4. Keychain, per account and per provider

**Chosen:** `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`, one item per
`(accountID, provider)`.

**Over:** the pre-existing plaintext field in `axis.json`; a single global item;
`WhenUnlocked` accessibility.

**Because:**

- `axis.json` is protected at rest but is still a secret in a document beside
  the check-in history, carried by anything that copies the account directory,
  and present in a device backup.
- `AfterFirstUnlock` rather than `WhenUnlocked`: a comparison can begin while
  the device is locked, and `WhenUnlocked` would fail those with an error
  indistinguishable from a bad key.
- `ThisDeviceOnly`: a key restored onto a different handset from an encrypted
  backup is a key its owner did not knowingly move.
- Scoped per account because a development account and a real account are
  different `accountID`s, mirroring how `AccountStore` already partitions
  everything else. Per provider because a single item would let a Gemini key be
  handed to an OpenAI request.

**Reverse if:** nothing identified. This is the strongest decision in the
record.

---

## D5. The prompt is shared and versioned; providers are not asked different questions

**Chosen:** one `JudgePrompt.text`, one response schema, one
`JudgePrompt.version`, adapted per provider only in envelope.

**Over:** per-provider prompt tuning.

**Because:** per-provider tuning would make the bake-off meaningless — a
difference in result would be attributable to the prompt rather than the model,
and there would be no way to separate them. It would also multiply the
versioning problem by three.

It is very likely each provider would perform better with a tuned prompt. That
is accepted as a cost. **Comparability is worth more than per-provider
performance** for a product whose output is a longitudinal series.

**Reverse if:** the bake-off shows one provider failing specifically because of
prompt phrasing rather than capability — and then only by versioning the tuned
prompts separately and never pooling their verdicts.

---

## D6. `temperature: 0` everywhere, and the cache assumes it

**Chosen:** deterministic sampling, verdict cache keyed on content.

**Over:** default temperature; no cache.

**Because:** the same two photographs judged twice must not give different
answers between check-ins. A person re-opening a check-in and seeing a different
verdict would have no way to know which one to believe, and both would be
recorded as measurements of the same pair.

**This assumption is unverified.** No provider has been checked for
self-consistency at `temperature: 0`; §3 of the bake-off protocol exists to do
it, and is the first step because everything else depends on it.

**Reverse if:** §3 shows a provider whose direction changes between identical
runs. The cache is then unsound for that provider and must either be disabled
for it or keyed differently.

---

## D7. A budget ceiling, not a spend limit

**Chosen:** 120 comparisons/day per account, 30 s cooldown after `busy`.

**Over:** no limit; a cost-based limit; a user-set limit at first run.

**Because:** nothing limited calls, and the failure mode is silent — a retry
loop or a re-running view spends someone's key with nothing on screen, and the
evidence arrives as a bill. The number is deliberately far above normal use
(four check-ins a day never approaches it) because it is a runaway guard, not
rationing.

**Weakness, recorded:** there is no cost model. Per-comparison price was never
established, so 120 is a plausible-looking number rather than a derived one.

**Reverse if:** a cost model exists, at which point this should become a spend
ceiling denominated in money, which is what a person actually cares about.

---

## D8. Diagnostics are local, bounded, and not analytics

**Chosen:** 40 entries per account, outcome/provider/duration only, never
transmitted.

**Over:** no diagnostics; full request logging; remote telemetry.

**Because:** four distinct failures — rejected key, rate limit, provider
outage, incomparable pair — all present identically as a saved check-in with no
verdict. Without a record there is no way to tell them apart after the fact.
Bounded at 40 because an unbounded log becomes a second, worse copy of the
check-in record. Never transmitted because the product's claim is that nothing
does.

**Reverse if:** nothing identified.

---

## D9. Photographs declared as collected in the privacy manifest

**Chosen:** declare `NSPrivacyCollectedDataTypePhotosorVideos`, not linked to
identity, no tracking.

**Over:** not declaring, on the argument that Axis itself receives nothing.

**Because:** the narrower reading is defensible — no data reaches Axis or its
developer, and the provider is chosen by the person using their own key. It was
rejected anyway. The images do travel to a third party, photographs are the
entire subject of this app, and someone deciding whether to trust it should not
have to read the source to find out where they go.

**Reverse if:** never, while any image leaves the device.

---

## Cross-cutting principle

Every decision above resolves the same way when it is close: **prefer the option
that makes a later measurement possible over the option that performs better
now.** Shared prompt over tuned prompts. No fallback over resilience.
Determinism over quality. Recorded `judgeId` and `promptVersion` over a smaller
record.

This is a product that produces a series over months. An improvement that makes
two points in the series incomparable is not an improvement, and this surface —
where a third party produces the user-facing judgement — is where that is
easiest to lose without noticing.
