# On-device judging — evaluation framework

**Status: BRANCH NOT WALKED.** `capabilities/judge/JUDGE.md` §6 holds on-device
VLM inference rather than rejecting it, and calls it the most valuable
unexplored branch in that dossier. This document is the framework for walking
it. It is **not** a survey: no model has been evaluated, and this file names no
model, no parameter count, and no benchmark figure, because none has been
verified in this pass and inventing them would be worse than leaving the
section empty.

**What this document is for:** so that the agent who does walk the branch spends
its effort on measurement rather than on re-deriving what "good enough" means
for this specific task. The criteria below are the hard part and they are
task-specific; the model landscape is the easy part and it will have changed by
the time anyone reads this.

---

## 1. Why the branch is worth walking at all

Three things, in order of how much they matter.

**It removes the network boundary entirely.** Every privacy document in this
repository has the same shape of caveat: nothing leaves the device *except* the
two images a comparison sends (`SECURITY.md`, `docs/THREAT_MODEL.md`,
`PrivacyInfo.xcprivacy`, and the whole of `WhatGetsSentView`). On-device
inference deletes that exception. The privacy manifest would stop declaring
photographs as collected. The app's central promise would become
unconditional rather than conditional, which for a product holding intimate
photographs is a categorical change, not an incremental one.

**It removes drift source 1**, which `JUDGE.md` §5 names as the fatal property
of this surface and for which no mitigation currently exists. A hosted model can
be updated behind a stable identifier, silently changing the instrument between
two check-ins of the same series. Pinned local weights cannot. For a product
whose output is a longitudinal series, this is arguably the stronger argument of
the three — the privacy win is more visible, but the drift problem is the one
that makes the series itself unsound.

**It removes cost and the budget machinery.** `JudgeBudgetLedger`, the daily
ceiling, the cooldown, and the "this spends one call per provider" disclosure
all exist because comparisons cost money. Locally they do not, and the whole
apparatus becomes a thermal/battery question instead.

## 2. Why it is held rather than adopted

The quality bar is set by a hosted frontier model, and the task is unusually
hard for a small one. It is not classification — it requires holding two images
in context simultaneously, reasoning about the difference between them, and
then **declining to answer** when the difference is attributable to
acquisition. That last requirement is the product, and it is the capability most
likely to be absent in a smaller model, which will tend to answer whatever it is
asked.

A small model that confidently reports change on a lighting difference is worse
than no judge at all, because the app would present it with the same UI it
presents a good answer.

---

## 3. Acceptance criteria

Run `benchmarks/JUDGE_BAKEOFF_PROTOCOL.md` with the candidate as one of the
providers. These are the thresholds; every one of them is a **rejection**
criterion, not a scoring dimension.

### 3.1 Hard gates — fail any one and the candidate is rejected

| Gate | Threshold | Why this number |
| --- | --- | --- |
| **False-positive rate on Set A** (null pairs) | Must not exceed the hosted default's rate, measured in the same run | The error that manufactures progress. A local model that is worse here is a regression no privacy win offsets. |
| **`unclear` rate on Set C** (mismatch pairs) | ≥ 0.9 | A model that answers confidently about a photograph of a wall will answer confidently about anything. |
| **Schema conformance** | 100% over ≥ 50 attempts, after `VerdictDecoder` | `VerdictDecoder` already tolerates fenced JSON and coerces magnitude. If a candidate needs *more* leniency than that, its output is not structured, it is prose that sometimes parses. |
| **Self-consistency** | Identical verdict on identical input, ≥ 95% | The verdict cache assumes it. A local model with no server-side sampling should do better than a hosted one; if it does not, that is disqualifying. |
| **Cold-start to first verdict** | ≤ 10 s on the oldest supported device | The person is standing in a bathroom holding a phone. Model load is included. |
| **Peak memory** | Must not cause a jetsam kill when the capture pipeline is also resident | `BodyCaptureCamera` and `CameraController` hold buffers. Measure together, not in isolation. |
| **Thermal** | No sustained-performance throttle across 5 consecutive comparisons | A check-in is not a one-shot; someone reviewing history will trigger several. |
| **Weights licence** | Permits commercial redistribution inside a shipped app | The single most common trap in this domain per `brownfield/README.md`: a permissively-licensed repo shipping research-only weights. **Code licence and weights licence are separate fields and must be recorded separately.** |
| **App size delta** | State it, and get an explicit product decision | Not a threshold — a disclosure. Quantised weights are tens to hundreds of MB and this is a consumer app. |

### 3.2 Soft criteria — record, do not gate

- Confound naming rate (§5.2 of the protocol). A model that says `unchanged`
  *and* names the lighting has understood the question.
- Latency at steady state, after load.
- Battery per comparison.
- Whether the same weights could serve the Body capture-quality path, which is
  currently pure Vision.

### 3.3 Explicitly not a criterion

**Benchmark scores.** Published VLM benchmarks measure captioning, VQA, OCR,
and reasoning over single images. None of them measures two-image longitudinal
difference adjudication with a refusal option, which is this task. A candidate's
benchmark ranking is **not evidence** for this use and must not be recorded as
though it were. Tag any such number `[vendor]` and treat it as marketing.

---

## 4. Integration cost, if a candidate passes

Low, by construction. The abstraction that made three hosted providers cheap
makes a local one cheap for the same reason.

1. One new type conforming to `VisualJudge`
   (`ios/Axis/Judge/VisualJudge.swift`). It returns `nil` from
   `outboundRequest(for:)`, which the transparency screen already handles —
   `WhatGetsSentView` renders "nothing would leave the device", a message that
   currently only the debug `ScriptedJudge` can produce and which would become
   the real headline.
2. One case in `JudgeProvider`, entries in `JudgeModel.catalogue`, one branch
   in `JudgeFactory.make`.
3. `JudgeCredentials` is not involved — there is no key. `JudgeFactory` must
   not report `.noKey` for it. **This is the one place the existing code
   assumes a key exists**, and the assumption is in the factory's `guard`.
4. `JudgeBudgetLedger` should not charge it. The ledger's per-call accounting
   is about money; a free local call consuming budget would make the ceiling
   arrive sooner for someone who chose the *more* private option, which is
   backwards.

Estimated: ~250 lines of adapter plus whatever the inference runtime demands,
against ~840 lines for the three hosted adapters combined.

## 5. Interaction with the existing gaps

Walking this branch changes the status of three entries in `JUDGE.md` §7:

| Gap | Effect |
| --- | --- |
| 5 — model-version drift undetectable | **Closed** for a local candidate. Weights are pinned; the instrument stops moving. |
| 7 — no cost model | **Dissolved.** There is no per-comparison cost, and the budget machinery becomes a thermal question. |
| 2 — no agreement-with-human-rater study | **Unaffected.** A local model needs it exactly as much, and `JudgeAgreement` works against it unchanged. |

It does not touch gaps 1, 3 or 4, which are about measurement rather than
deployment.

## 6. What would kill the branch

Recorded now, so the next agent recognises a dead end early rather than
optimising toward one:

- **Confound sensitivity worse than the hosted default.** The privacy win does
  not offset a model that manufactures progress. This is the likeliest failure
  and should be tested first, before any engineering effort.
- **Research-only or non-commercial weights.** Not negotiable and cheap to
  check — check it before running anything.
- **Refusal capability absent.** If the candidate cannot reliably answer
  `unclear` on Set C, no prompt engineering rescues it. Test with the shared
  prompt unchanged; a candidate that needs a different prompt is not comparable
  (`decisions/JUDGE_PROVIDER_SELECTION.md` D5).
- **App size the product will not accept.** Get the decision before the
  engineering, not after.

## 7. Recommended order

1. Weights licence. Minutes, and it eliminates candidates outright.
2. Schema conformance and Set C refusal, on a laptop, before any iOS work.
   Both are disqualifying and neither needs a device.
3. Set A false-positive rate, still off-device. The decisive number.
4. Only then: device integration, memory, thermal, cold start.

Steps 1–3 need no Swift. **Do not start with the integration** — the adapter is
the cheap part, and building it first creates sunk cost that will argue against
a rejection the evidence supports.

## 8. Sources

None. No external source was consulted in this pass, and no external claim is
made. Every threshold in §3 is derived from this repository's own code and
product contracts, cited inline by path, and is therefore `[implementation]` or
`[inference]` — never `[vendor]`.

When you walk this branch, this section becomes the largest in the document.
