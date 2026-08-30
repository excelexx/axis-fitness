# Confound taxonomy — what looks like change and is not

**Audience: an agent working on capture guidance, the comparability gate, the
judge prompt, or Body capture quality.** This is the shared vocabulary for the
one failure mode that determines whether this product works.

**Status:** the taxonomy is `[implementation]` and `[inference]`. Since
2026-08-30 four entries carry a **synthetic** measurement from
`benchmarks/results/2026-08-30-judge-trials.md` — n=5 subjects each, rendered
rather than photographed, so the numbers falsify but do not validate. Entries
without one still carry `MEASURED: no`.

**The headline: illumination was the only condition that produced a false
positive** (1/5, reproduced), and pose and distance produced none. That was the
ranking this document predicted from first principles, and it now has evidence.

---

## 0. The premise

Over two weeks, a real change in someone's skin or muscle definition is small.
The difference between two photographs taken two weeks apart is usually
**dominated by how they were taken**, not by what changed. Every confound below
can produce an apparent difference larger than the signal.

This is why the product's central behaviour is refusal, and why the refusal
happens in three independent places:

```
capture guidance      → prevent the confound          (Face/Body capture UI)
Comparability.compare → refuse the pair before a call (ios/Axis/Face/Comparability.swift)
JudgePrompt.text      → name it so the model discounts it, not reads it as change
```

Three layers because each is unreliable alone. Guidance is advice someone can
ignore. The gate sees only two scalars. The prompt is an instruction, not a
control.

---

## 1. Taxonomy

Ordered by expected severity. `Gated` means `Comparability` can currently detect
it; `Prompted` means `JudgePrompt` names it explicitly.

### C1 — Illumination

| | |
| --- | --- |
| **Mechanism** | Direction, colour temperature and intensity change apparent redness, texture contrast, and shadow depth. Overhead light exaggerates texture; flat window light suppresses it. |
| **Direction of error** | Both. Softer light reads as "improved"; harder light reads as "worse". |
| **Gated** | Partially — `brightnessDelta` catches overall level, not direction or colour temperature. **A same-brightness, different-direction pair passes the gate.** |
| **Prompted** | Yes |
| **MEASURED** | **yes, synthetic: 1/5 false positives — the only condition that failed.** Confound named 5/5, and it still misattributed once. Naming a confound is not discounting it. |
| **Cheapest mitigation** | Tighten `brightnessDelta` in `Comparability`. Now the evidence-backed first move, ahead of the pose metric. |

The gate's blind spot here is real and was verified directly: on a
colour-shifted pair `JudgeExposureGuard` measured a luma ratio of 1.008 and
passed it through, exactly as this section predicted.

**And the model then handled it 5/5.** So the blind spot is empty on current
evidence — the gate does not need to see colour temperature because the thing
downstream of it does. That is a different conclusion from "the gate is
incomplete", and it removes the case for building a colour-aware extension.

### C2 — Camera distance and focal length

| | |
| --- | --- |
| **Mechanism** | Perspective distortion. Closer capture enlarges nearer features; the same face at arm's length and at half that is a different shape, not a differently-sized shape. |
| **Direction of error** | Systematic, not random. Consistently closer over time reads as a consistent change. |
| **Gated** | Yes — `framingRatio` is the strongest signal the gate has. |
| **Prompted** | Yes |
| **MEASURED** | **yes, synthetic: 0/5.** The model handled it unaided, in addition to the gate catching it. |
| **Note** | The one confound with a real numeric handle. `Comparability`'s doc comment records that a framing gap alone made the judge report a confident direction on unchanged skin — the observation the gate was built from. |

### C3 — Head pose / angle

| | |
| --- | --- |
| **Mechanism** | Yaw and pitch change which surfaces catch light and which features are foreshortened. A 15° yaw substantially changes apparent jawline definition. |
| **Direction of error** | Both, depending on the axis. |
| **Gated** | **No.** Neither `framingRatio` nor `brightnessDelta` sees pose. |
| **Prompted** | Yes |
| **MEASURED** | **yes, synthetic: 0/5 at 12° rotation.** The surprise of the run — the model handled pose unaided, which lowers the priority of building a gate for it. |
| **Cheapest mitigation** | The ghost overlay already in the capture UI. Whether people use it is unmeasured. |

The largest **unGated** confound. A pose-difference metric is the highest-value
addition to `Comparability` and would need `Vision` landmarks, which the app
already links.

### C4 — Expression

Muscle tension changes contour, and a smile changes periorbital and nasolabial
appearance more than weeks of anything else. Gated: no. Prompted: yes.
**MEASURED: yes, synthetic — 0/5**, named 3/5. Interacts with C3 — people smile
*and* tilt — and nothing here tests that interaction.

### C5 — Skin state (wetness, oil, recent washing, recent touching)

Transient and large. Wet or freshly-washed skin reads as smoother and more even.
Recently touched or squeezed skin reads as worse. Gated: no. Prompted: partially
— "skin wetness" is named, oil and handling are not.
**MEASURED: yes, synthetic — 0/5, and 2/5 returned `unclear` rather than a
direction.** The most cautious behaviour of any condition tested, on the one
with the least defence behind it.

Still the most under-addressed entry structurally: invisible to every automated
layer, and covered only by a prompt line.

### C6 — Capture device and pipeline

Front versus rear camera, a phone upgrade, or a library import instead of a
capture: different sensor, different processing, different sharpening and
denoising. `CaptureProvenance` already records hardware identifier (via `uname`,
not `UIDevice.model`, which returns a flat "iPhone"), OS build, physical camera
and `CaptureSource` — **specifically so a series can be segmented at the step
rather than reported straight through it.** Gated: no. Prompted: no. MEASURED:
no.

The only confound with provenance data already captured and **not yet read by
anything**. Wiring `Comparability` or the judge to it is cheap and nothing
blocks it.

### C7 — Encoding

JPEG quality affects apparent texture; the judge receives re-encoded images.
Gated: no. Prompted: no. **MEASURED: yes, synthetic — 0/5 at quality 0.95 vs
0.30, and only 2/5 noticed it at all.** Guessed minor; it is.
**Closed** — do not carry it as an open question.

### C8 — Time of day / circadian

Facial oedema is greatest on waking; skin colour varies with temperature and
activity. Gated: no. Prompted: no — the prompt mentions the interval in days but
never the hour. MEASURED: no. **The only confound not addressed by any of the
three layers.**

### C9 — Reference drift (structural, not acquisition)

Not an acquisition confound but belongs here because it produces the same
symptom. If the comparison target moves, apparent change appears with no
acquisition difference at all. Already solved: `Template.swift` selects the
medoid rather than the first photograph, with hysteresis, and epochs are never
pooled. `referenceId` and `referenceEpoch` are recorded per check-in.

Included so nobody re-solves it. **This is the model for how the others should
eventually be handled** — a structural fix plus a recorded attribution field,
rather than a warning.

---

## 2. Coverage summary

| Confound | Guidance | Gate | Prompt | Provenance |
| --- | :-: | :-: | :-: | :-: |
| C1 Illumination (brightness) | partial | ✓ guard | ✓ | — |
| C1 Illumination (colour) | partial | ✗ blind | ✓ | — |
| C2 Distance | ✓ | ✓ | ✓ | — |
| C3 Pose | ✓ (ghost) | ✗ | ✓ | — |
| C4 Expression | ✗ | ✗ | ✓ | — |
| C5 Skin state | ✗ | ✗ | partial | — |
| C6 Device | — | ✗ | ✗ | ✓ recorded, unread |
| C7 Encoding | — | ✗ | ✗ | — |
| C8 Time of day | ✗ | ✗ | ✗ | — |
| C9 Reference drift | — | ✓ solved | — | ✓ |

Reading the table: **the gate covers one confound properly.** Everything else
rests on a prompt instruction, and a prompt instruction is not a control.

## 3. Ranked opportunities

1. **Pose metric in `Comparability` (C3).** Largest ungated confound, and Vision
   landmarks are already linked. Would roughly double what the gate can see.
2. **Read the provenance already recorded (C6).** Zero new capture work — the
   fields exist and nothing consumes them. Flagging a device change on a
   check-in is a small change with real value.
3. **Extend the prompt for C5 and C8.** Cheapest of all: two lines. Requires
   bumping `JudgePrompt.version`, which correctly invalidates the cache and
   marks the instrument as changed. Do it in one edit, not two.
4. **Illumination direction (C1).** Hard. Would need a colour-temperature or
   shadow-direction estimate; the current brightness delta misses the case that
   matters.
5. **Time-of-day guidance (C8).** Product, not engineering: nudge toward a
   consistent hour.

## 4. How to measure any of this

`benchmarks/JUDGE_BAKEOFF_PROTOCOL.md` Set A varies exactly one factor per pair
for this reason — a false positive is attributable to a specific row above. Set
A's factors map to C1–C6 and C8. **C5 and C7 are not currently in Set A and
should be added.**

The output that matters is a per-confound false-positive rate. A single
aggregate number would hide that a model is fine on distance and useless on
lighting, which is precisely the distinction that tells capture guidance what to
enforce.

## 5. Sources

`[implementation]` throughout — `ios/Axis/Face/Comparability.swift`,
`ios/Axis/Judge/JudgePrompt.swift`, `ios/Axis/Face/FaceModels.swift`
(`CaptureProvenance`, `CaptureSource`), `ios/Axis/Face/Template.swift`.

The physiological mechanisms in C1–C8 are `[inference]` from ordinary optics and
dermatology, not from a cited source, and are stated as mechanisms rather than
as magnitudes for exactly that reason. **No magnitude in this document is
claimed, because none has been measured.**
