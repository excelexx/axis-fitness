# Capability dossier — measuring the judge against a human reading

> **Verification status.** `[implementation]` claims derive from
> `ios/Axis/Judge/{JudgeAgreement,JudgeReviewQueue,JudgeVerdictReviewView,JudgeCalibrationCurve,JudgeInstrument,JudgeRejudge,JudgeRecordExport}.swift`
> and their tests. **Every rate this layer can report is currently `NOT
> MEASURED`** — the instruments ship, no reading has been taken beyond a
> four-comparison walkthrough on seeded data. Do not cite this dossier as
> evidence about any model.

## 1. Scope

Covers: collecting a person's own reading of a photograph pair, comparing it to
what the model said, and reporting that comparison honestly.

Does **not** cover: accuracy. Nothing here measures whether a verdict is
*correct*, because nobody knows what correct is — `JUDGE.md` gap 2. Every
number this layer produces is agreement with a second opinion, and the word
"accuracy" is absent from the shipped copy by test.

## 2. The gap this addresses `[implementation]`

`JudgeAgreementView` shipped able to report an agreement rate and never had
one. `JudgeLabelStore` could record a reading; **nothing in the app ever
recorded one**. The instrument existed with no input.

That is the shape of the whole problem: `JUDGE.md` gap 2 is not open because
the study is hard, it is open because the cheapest possible instrument — the
person already looking at the two photographs — had no way to answer.

## 3. The blinding, and why it is load-bearing `[inference]`

**A reading collected after showing the model's answer measures compliance, not
agreement**, and it measures it in the direction that flatters the product.
This screen would be anchoring's ideal habitat: an ambiguous stimulus, a
confident-sounding claim, and no cost to going along with it.

So `JudgeVerdictReviewView` shows the photographs, asks, and only then reveals
the verdict. The list that feeds it shows dates and intervals and **never
answers**, so nothing leaks before a review is opened.

The cost is a step for someone who only wants to see the verdict. That is the
correct trade: a measurement that flatters is worth less than no measurement,
because it will be believed.

**A prediction, recorded before the data exists:** the first real finding from
this instrument will be that *people* anchor on brightness. The seeded
walkthrough already produced it — on a pair where only the exposure changed, a
reader called it "there is less of it" and the model correctly refused. If that
reproduces on real photographs, the interesting asymmetry is that the model's
exposure failure is *measurable before the call* (`JudgeExposureGuard`) and the
person's is not.

## 4. What the layer reports, and what it refuses to `[implementation]`

| Instrument | Question | Refuses to |
| --- | --- | --- |
| `JudgeAgreementReport` | How often did the model match you? | Report a rate below 10 observations. |
| `JudgeCalibrationCurve` | When it said 90%, did it match nine times in ten? | Report a band below 5; name an under-confident band as a defect; use the word "accuracy". |
| `JudgeTimeline` | What did every verdict for this target say, in order? | Fit a trend, project, or say "improving". Tested by asserting the absence of those words. |
| `JudgeRecordExport` | All of it, portable. | Emit a rate below the floor as `0.0` rather than as absent. |

Two floors that are decisions rather than defaults: `statableThreshold` is a
**calibration bin edge**, so no band mixes claims the app states as findings
with claims it hedges; and the curve's own floor is higher than a single band's,
because a curve needs several populated bands to say more than one rate does.

## 5. The instrument split — a rule that was stated and not enforced

`JudgeAgreement.partitioned` documented from the day it shipped that labels are
only comparable within one prompt version and one judge. It was tested. **It was
called by nothing**, so every screen pooled — and two more consumers (the
reliability diagram, the export) were built on the pooled number before anyone
noticed.

The failure is concrete: one model agreeing always and one never pool to exactly
0.5, a figure describing neither, which moves when the person changes nothing
but which model answers. `JudgeInstrument` is now the seam everything goes
through, and **there is deliberately no "all instruments" option anywhere** —
offering a combined figure as a convenient default guarantees it becomes the
number people quote.

**For the next agent:** the same class of defect is worth looking for elsewhere.
The pattern is *a rule written as a helper, tested, and never wired in*. The
cache keys on prompt version; the reference epochs partition photographs; this
one did not. Check `Comparability` and the Body validation gates against the
same question.

## 6. Re-judging: the cost of §5, and its repair `[implementation]`

Splitting by instrument means a model switch turns twenty comparisons into two
records of ten. `JudgeRejudge` asks the current instrument about the old pairs
so the readings — which do not expire when a model does — reattach.

Never automatic, and the reasoning is worth keeping: forty requests spent
because somebody tapped a different model in a picker is the arrives-as-a-bill
failure the budget ledger exists to prevent. Sequential rather than concurrent,
budget re-checked per call, pairs-with-a-reading first so an interrupted run
spent its requests on the ones that produced comparisons.

## 7. Pooling, and the file that makes it possible

`JudgeRecordExport` writes the measurement with **every limitation embedded in
the file**. A rate pasted out of it into a document without its caveats would be
the exact overclaim this layer prevents, and at that distance the only available
defence is making the caveat impossible to leave behind.

It carries no photograph, no tracker name, no target id and no check-in id —
positional pseudonyms only. The test for that is adversarial: it serialises the
whole file and greps the bytes, rather than asserting field by field and
catching only the fields somebody remembered.

**Six limitations travel with it**, including that readings were collected blind
— because a rate collected the other way round measures compliance and must not
be pooled with one collected this way.

## 8. For the next agent

- **Take a reading before building anything else here.** Ten comparisons is the
  floor for a rate; a fortnight of ordinary use reaches it.
- **Do not add an "overall" agreement number.** §5 explains why. If you disagree,
  argue with §5.
- **Do not present any of this as accuracy.** §1. A test enforces it in one
  place; the discipline is yours everywhere else.
- The disagreement rate (`ENSEMBLE_ADJUDICATION.md` §5), the estimate
  calibration (`EGRESS_AND_COST.md` §6) and every rate here are all still
  `NOT MEASURED`. That is now five instruments with no readings. Building a
  sixth is how a surface accumulates unfalsifiable machinery.
