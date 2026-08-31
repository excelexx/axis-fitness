# State

**Last updated:** 2026-08-31, after the measurement-surface build.
**Previously:** 2026-08-31, after the skin build-input verification pass.
**Previously:** 2026-08-30, after the judge-surface pass.
**Phase:** research and ecosystem mapping — **complete**. Prioritisation — **reset for B2C**.
**Product status: NOT BLOCKED. Build the MVP.**

Read [`reports/CONSUMER_REFRAME.md`](reports/CONSUMER_REFRAME.md) first, then
[`BROWNFIELD_MASTER_INDEX.md`](BROWNFIELD_MASTER_INDEX.md). This file is the handoff.

> **Superseded below:** the "Blocked on one small study" section and the ordering in
> "Next actions" were written under a scientific-rigour standard that has since been
> vetoed. The product is not blocked. The repeatability study is harvested from production,
> not run as a gate; the `pixelsPerCm` contradiction affects 2.3% of demand and is deferred
> with unitless outputs. Both sections are kept for the reasoning, not the ordering.
>
> **Current next actions, in order:**
> 1. Durability fix — `navigator.storage.persist()`, export, recovery. Not rigour; data loss.
> 2. Capture quality gate (OpenCV.js blur/exposure/framing) — hours, protects believability.
> 3. Ship the contralateral-pair question end to end. Zero nuisance, answerable today.
> 4. Widen to the 84 MVP-filter questions with bucket + direction + percentile outputs.
> 5. Refusal list for the ~15% undetectable set, phrased as redirect not rejection.
> 6. Instrument occasional duplicate captures to harvest per-user noise for free.

---

## 2026-08-30 — judge surface added

**What changed in the product since this corpus ran:** the web app in `src/` was
archived at tag `web-final` and the product is iOS-only. The adjudication
surface — a multimodal LLM deciding whether a person's appearance changed — now
ships in `ios/Axis/Judge/` with three providers behind one protocol. That
capability did not exist when this corpus was written, so it had no dossier.

**Added:**

| Document | What it settles |
| --- | --- |
| `capabilities/judge/JUDGE.md` | The dossier. Introduces the `[implementation]` provenance tag. |
| `capabilities/judge/CONFOUND_TAXONOMY.md` | C1–C9 and a coverage table across the three defence layers. |
| `capabilities/judge/PROMPT_AS_INSTRUMENT.md` | Why editing the prompt is an instrument change, and the three tiers of edit. |
| `capabilities/judge/ON_DEVICE_EVALUATION_FRAMEWORK.md` | Acceptance criteria for the held on-device branch. |
| `benchmarks/JUDGE_BAKEOFF_PROTOCOL.md` | A runnable protocol. **NOT RUN.** |
| `decisions/JUDGE_PROVIDER_SELECTION.md` | Nine decisions, each with its reversal condition. |
| `reports/JUDGE_LEVERAGE.md` | What to do next in this surface, ranked. |

**The finding worth carrying forward.** This surface is over-built relative to
what is known about it. Three providers, a cache, a budget ledger, diagnostics,
an agreement harness, a bake-off harness and a prompt-variant harness all exist
and are tested. **Not one number has been produced by any of them.** The default
model is chosen on a hand-run comparison whose sample was never preserved; no
agreement-with-human-rater study exists; run-to-run determinism is assumed by
the verdict cache and unverified; and the comparability gate properly covers one
confound out of nine.

That is not a criticism of the build — the harnesses had to exist before
anything could be measured. It is the statement of where the next effort goes.

**Next action for this surface:** run `benchmarks/JUDGE_BAKEOFF_PROTOCOL.md`.
Ranks 1, 5 and 6 of `reports/JUDGE_LEVERAGE.md` are one afternoon and produce
the evidence three other ranked items are waiting on.

**Note on the ordering above.** The "Current next actions" list at the top of
this file is written against the web app — `navigator.storage.persist()`,
OpenCV.js — and predates the archive. Its reasoning about durability and capture
quality still holds; its implementations do not.

---

## What was done

Three workflow waves, 55 agents, ~9.5M subagent tokens, zero agent failures.

| Wave | Shape | Output |
| --- | --- | --- |
| 1 — discovery | 14 capability surfaces + 6 adversarial verifiers | `capabilities/`, `competitors/`, `licenses/`, `datasets/` |
| 2 — expansion | 11 orthogonal decompositions + 6 expert personas + synthesis | `expansion/` |
| 3 — close | 8 targeted gap-fills + 8 canonical documents + red team | `expansion/gapfill/`, `patents/`, `reports/` |

Wave 2 existed because the wave-1 taxonomy is only one basis for the search space.
Agreement between two independent decompositions is the only honest saturation evidence
here, and where they converged is recorded in
[`expansion/MISSING_CATEGORIES_AND_SATURATION.md`](expansion/MISSING_CATEGORIES_AND_SATURATION.md) §2.

**Not done, deliberately:** no repository was cloned, no model downloaded, installed or
executed, no benchmark run. The mandate sequenced acquisition after mapping so that
acquisition is driven by the ranking rather than by enthusiasm. The single exception is
[`probes/verify-licenses.sh`](probes/verify-licenses.sh), which is executable and was run.

---

## Saturation by capability

Honest, and low where it is low. From the saturation audit, updated by wave 3.

| Capability | Saturation | Note |
| --- | --- | --- |
| statistics & uncertainty | **High** on framework, **Low** on parameters | Four axes converged on one stack. We have the formulas and none of the numbers. |
| segmentation & correspondence | High | The generalisation result is settled and negative. |
| licences | Medium-High | Systematic pattern found; first-hand verification exists for 24 artefacts. |
| body / anthropometry | Medium on candidates, **Low on what matters** | Saturated on the wrong axis — no repeatability data for any candidate. |
| capture — geometry & scale | Medium-High | |
| face, feet/posture, depth, datasets, compiler | Medium | |
| skin | Medium-High on method, **Low on optics primaries** | Two smartphone-colour studies flatly disagree. |
| registration / longitudinal | **Low-Medium** | *This is where the accuracy budget lives.* |
| **capture — radiometric / ISP** | **Low** | Highest-uncertainty area in the product. Wave 3 improved it materially but the browser ceiling is normative. |
| hair, hands | Low | Hair is the least-covered surface relative to plausible demand. |
| patents / FTO | Low → Medium | Wave 3 ran the first survey. Not an FTO opinion. |
| data durability, human factors, adherence, safety | Low | Opened by wave 2/3. Little prior art reachable. |

**Where more searching would still pay:** ISP/radiometric behaviour, hair, refusal-UX
design literature, and forward citation chains that were rate-limited
(Reuter 2012, Freeborough & Fox 1997). **Where it would not:** the absence of published
test-retest data. That is saturated across eight independent directions. Stop searching it
and run the study.

---

## Decisions taken

1. **No mesh/SMPL stack in v1.** Four independent grounds: licence exposure, browser
   infeasibility, unowned geometry-validity preconditions, low 3D demand. *Not* on the
   accuracy grounds originally given — see below.
2. **Nothing to buy.** Every mature commercial option is cloud-only and conflicts with the
   no-egress commitment, which strengthens rather than weakens under legal scrutiny.
3. **Adopt the four composition primitives**: in-frame reference, per-subject template,
   direct change estimation, pre-capture quality gating. Unbroken by the red team.
4. **Reword three differentiators, drop two.** Universality and question-conditioned
   compilation do not survive. Personalisation buys comparability, not accuracy.
5. **Change the flagship example** to the contralateral pair (*"is my left calf bigger than
   my right?"*). Every nuisance cancels within one frame; answerable by the stack today.

## Decisions explicitly NOT taken

- **The stack is a shortlist.** The red team's verdict — right parts, wrong time — stands.
- **`pixelsPerCm`: persist vs re-derive per session is UNRESOLVED.** Two normative documents
  give opposite answers and both call it the most consequential decision in the product.
  Persisting converts scale error to a stable bias (which Principle 1 accepts); re-deriving
  injects fresh independent noise per capture (~0.57–1.1 cm on a waist for 1–2 px of card
  edge error, against a 1 cm/month design target). **Do not implement either until the study
  reports.** A year of history cannot be migrated between them.

---

## Blocked on one small study

Almost every remaining decision funnels into a test-retest study that has never been run by
anyone, for any method, at any friction level. Design is in
[`reports/BENCHMARKS.md`](reports/BENCHMARKS.md).

Shape: ≥30 subjects × ≥5 within-session repeats **with full repositioning between repeats**
× ≥2 same-day sessions. It needs no ground truth — rescan noise on an unchanged subject is
computable without knowing the true value, which is precisely the number we care about and
precisely the one nobody publishes. It requires ethics review and informed consent for body
and face photography.

It settles: the scale contradiction, the mesh-vs-regression question on the correct axis,
the per-user detection limit, the N-per-session protocol, and whether the product's core
promise is deliverable at all.

---

## Next actions, in order

**Uncontested — start now, does not depend on the stack decision:**

1. **Schema.** Add target identity (DICOM Tracking UID pattern), stationarity class
   (PER/REC/MIG/DIS), and capture provenance (device, OS, app version, weights hash, lens,
   lock states) to `src/domain/types.ts`. Replace the `'index'|'ratio'` non-units with UCUM.
   Carry uncertainty with every value. Days of work; gates four capability areas; and the
   flagship feature is unrepresentable without it. Do it *before* there is history to migrate.
2. **Durability.** The app stores multi-year encrypted history in IndexedDB and never calls
   `navigator.storage.persist()`. Verify the current iOS Safari eviction policy against
   WebKit's own documentation — it has changed more than once — then fix, and add an export
   and recovery path. A longitudinal product currently keeps its only asset in an evictable
   bucket with no recovery from passphrase loss.
3. **Quality gate.** Reject a bad capture *before* it becomes a data point. Four unrelated
   fields converged on this and OpenCV.js gives it away nearly free. Acceptance criterion is
   OFIQ's: quality must predict measurement repeatability, not image prettiness.
4. **Reference-patch drift detector.** The in-frame patch is physically constant, so any
   unexplained step in its measured value is an OS update, a lens hand-off, or a new learned
   prior. Changepoint-detect on it and segment the trend at the step rather than reporting
   through it. No published work does this, and it is the only defence found against silent
   photometric drift.

**Then:**

5. Run the repeatability study. Everything above is uncontested; everything below waits on it.
6. Re-open the stack decision with the study's numbers, on the repeatability axis.
7. Commission a real freedom-to-operate opinion. [`patents/FREEDOM_TO_OPERATE_SURVEY.md`](patents/FREEDOM_TO_OPERATE_SURVEY.md)
   is a map for one, explicitly not one.

---

## Known weaknesses of this corpus

Stated so they get the same scrutiny as the findings.

- **Almost nothing here is first-hand.** One probe, 24 artefacts. Everything else is read.
  Treat `[our-verification]` as the only strong tag.
- **Agents self-reported their own saturation**, which is exactly the wrong incentive. The
  cross-wave convergence analysis partly compensates; it does not fully.
- **Several searches were blocked** by CAPTCHA, HTTP 403 and rate limiting, and a few
  reports fell back on training knowledge where a fetch failed — those are marked
  UNVERIFIED in place. `expansion/ANATOMY_SWEEP.md` has the highest density of them.
- **The demand estimates are weak.** The question corpus is 164/172 invented rather than
  sampled from real users, and the red team flagged the derived fractions accordingly. Any
  roadmap weighted by them inherits that.
- **Licences and API surfaces drift.** Re-run the probe before betting on any licence row.

The adversarial pass caught a fabricated vendor accuracy statistic, a wrong-paper citation
and a stale licence claim; the red team then caught a circular benchmark, an arithmetic
error, and a contradiction between two normative documents. The corpus is self-correcting
under scrutiny, which is the argument for applying more of it rather than less.

---

## 2026-08-30 (later) — the judge surface became measurable about itself

**What changed.** Three capabilities landed on top of the judge dossier, all in
`ios/Axis/Judge/**`, all with `[implementation]`-grade dossiers:

1. **Egress** — photographs are resized, made symmetric, and stripped of
   identifying metadata before transmission. `capabilities/judge/EGRESS_AND_COST.md`.
2. **Ensemble adjudication** — several models can be asked the same question and
   their disagreement read as signal. `capabilities/judge/ENSEMBLE_ADJUDICATION.md`.
3. **Cost accounting** — tokens counted, prices deliberately not asserted, and
   the token estimate scored against what providers actually report.

**The thing worth carrying forward** is not any of those three. It is that all
three shipped with an instrument attached and **no reading taken**, and every
one of those instruments is built to be able to return the answer "this was not
worth doing":

| Instrument | Question | Reading |
| --- | --- | --- |
| `JudgeDisagreementLog` → `PanelReport` | Do models actually disagree on real photographs? | `NOT MEASURED` |
| `LiveEnsembleTrials` | Does a panel outvote the measured false positive without dissolving real changes into `unclear`? | `NOT MEASURED` — needs `AXIS_LIVE_JUDGE_KEY` |
| `JudgeUsageMonitor` → `UsageCalibration` | Is the token estimate right? | `NOT MEASURED` |

`PanelReport.verdict` will say *"the extra requests are not buying anything —
consider turning the panel off"* verbatim if the split rate is zero over ten or
more comparisons. `UsageCalibration.summary` will say the estimate is running N%
over or under. Neither is a hedge; both are outcomes the code is written to
produce.

**Next agent: take the readings before building anything further on this
surface.** Two of the three need only a fortnight of ordinary use; the third
needs a key and about forty API calls. Building a fourth capability on top of
three unmeasured ones is how a surface accumulates unfalsifiable machinery.

**Unchanged and still upstream of everything here:** `JUDGE.md` gap 2 — no
agreement-with-human-rater study exists for any provider on this task. An
ensemble of unvalidated instruments is an unvalidated instrument, and no amount
of ensembling, calibrating or resizing closes that gap. `JudgeAgreement` is the
instrument for it and it is also empty.

---

## 2026-08-30 (later still) — the judge became measurable *against a person*

**What changed.** `JudgeAgreementView` could report an agreement rate from the
day it shipped and never had one, because nothing in the app recorded a reading.
It does now, blinded: `capabilities/judge/MEASURING_THE_JUDGE.md`.

**The finding worth carrying forward is §5 of that dossier**, and it is not
about the judge. `JudgeAgreement.partitioned` documented the rule that labels
are only comparable within one model at one prompt version. It was tested. It
was called by nothing — so every screen pooled, and two further instruments were
built on the pooled number before anyone noticed.

**A rule written as a helper, tested, and never wired in is invisible.** It
passes review, it passes CI (when there is CI), and it reads as enforced. The
next agent should go looking for the same shape: the cache keys on prompt
version and the reference epochs partition photographs, so the discipline exists
elsewhere and was simply missing here. `Comparability` and the Body validation
gates are worth the same question.

**Five instruments now ship with no readings taken:**

| Instrument | Reading |
| --- | --- |
| `PanelReport` — do models disagree? | `NOT MEASURED` |
| `LiveEnsembleTrials` — does a panel catch the measured false positive? | `NOT MEASURED` |
| `UsageCalibration` — is the token estimate right? | `NOT MEASURED` |
| `JudgeAgreementReport` — does the model match the person? | `NOT MEASURED` |
| `JudgeCalibrationCurve` — does its confidence mean anything? | `NOT MEASURED` |

Each is written to be able to return "this was not worth doing". None has been
run on real photographs. **Building a sixth is how a surface accumulates
unfalsifiable machinery** — take a reading first. Four of the five need only a
fortnight of ordinary use.


---

## 2026-08-31 — the corpus got its first large first-hand contribution

**What changed.** 91 rows were added to `reports/SOURCE_CATALOG.json` (71 repositories,
20 papers), every one fetched from a primary API rather than recalled, and
`capabilities/skin/SKIN_ECOSYSTEM_2026.md` was written over them. This is the first pass
that materially moves the weakness this file opens its own critique with — *"Almost nothing
here is first-hand. One probe, 24 artefacts."* It is now two probes, 115 artefacts.

**The finding worth carrying forward.** Reading a repository's licence badge — the SPDX
field the GitHub API returns, the one a dependency scanner reports — gives the **wrong
answer 26 times out of 71**. Asking `DOSSIER_TEMPLATE.md`'s separate weights question drops
56 GREEN to 32. The template already names this trap ("the SMPL family is the canonical
trap"); the correction is that it is not a trap, it is the **majority case** for model
repositories, and two rows flip all the way to RED:

- **InsightFace** states in one README section that its code is MIT with *"no limitation for
  both academic and commercial usage"*, and two lines later that every published model is
  non-commercial research only. It now ships ed25519-signed `MODEL.LICENSE` files asserting
  `"grant": "non-commercial"`. Every automated check reports MIT.
- **fitzpatrick17k**, the reflex choice for skin-tone-diverse data, is CC BY-NC-SA 3.0 with
  no LICENSE file — terms in README prose only — and its images are re-hosted from two
  dermatology atlases whose own terms are not restated.

**The structural finding.** Only **7 of 71** repositories could link into the iOS binary.
Thirty-three are read-and-port references. The open-source CV ecosystem is Python and this
product is Swift, so the catalogue's value is as a source of *algorithms to check against*,
not dependencies to adopt. A `role` field was added to those rows to stop them reading as
build candidates.

**The probe is negative-controlled.** `probes/verify-sources-2026-08-31.sh` was run against
the real catalogue (71/71 matched) *and* against a copy with three planted faults — a
falsified licence, a falsified archived flag, a falsified DOI. All three were caught. Given
how much of this file is about instruments that ship without readings, a probe that had only
ever returned OK would have been worth nothing.

**Next action for this surface, and it is small.** `SkinColor.swift` computes CIE Lab and
ITA° by hand and has never been diffed against `colour-science`, which is catalogued
`ADOPT-reference-REJECT-runtime` for exactly this. Half a day; it either confirms the colour
maths or finds a real bug. Everything else in `SKIN_ECOSYSTEM_2026.md` §7 is larger.

**What this pass did NOT do.** No repository was cloned, no model downloaded, nothing
executed or benchmarked. There is not one accuracy or latency number in the new dossier.
Twenty-nine rows carry `UNVERIFIED` weights terms — marked rather than guessed — and any row
that becomes load-bearing needs its weights licence read before it ships.


---

## 2026-08-31 (later) — three of the six next actions shipped

**What changed.** The "Current next actions" list at the top of this file has
been the standing plan through three revisions. Items 1, 2 and 6 are now built,
and item 3's precondition is in place.

| Item | Status |
| --- | --- |
| 1. Durability — export, recovery | **Built.** `ios/Axis/Vault/VaultArchive.swift`, `VaultSnapshot.swift` |
| 2. Capture quality gate | **Built.** `ios/Axis/Quality/`, 13 files, wired into `SkinAnalysis` |
| 3. Contralateral-pair question | Unblocked — `QualityImpact` can now say when symmetry is unreadable |
| 4. Widen to the 84 MVP-filter questions | Not started |
| 5. Refusal list for the undetectable set | Partly — `QualityMeasure.Defect.remedy` is the redirect vocabulary |
| 6. Duplicate-capture noise harvesting | **Built.** `ios/Axis/Repeatability/` |

The web-era mechanisms those items named are gone with the web app;
`navigator.storage.persist()` and OpenCV.js have iOS equivalents and the
reasoning ported intact. Details are in the commit messages, which are the real
record.

**The two findings worth carrying forward.**

**First — the durability gap was worse than this file described it.** The
existing `BackupManager` exported targets, check-ins and photographs. It was
written when those were the whole product. `skinProfiles`, `skinCorrections`,
`skinPreferences` and `bodyGoals` had all landed since and **none of them was in
any backup**. Someone who exported, deleted the app and restored got their face
history back and silently lost every skin reading they had ever taken. Nothing
reported an error at any point.

That is the shape to go looking for elsewhere: not a missing feature, but a
feature that was complete when written and quietly stopped covering the thing it
is named after. `JudgeRecordExport` and `BodyExportPackage` are worth the same
question.

**Second — a quality gate cannot honestly produce a score.** The acceptance
criterion in item 3 above is OFIQ's: quality must predict measurement
repeatability, not image prettiness. A scalar cannot meet it, because it cannot
say *which reading* to distrust. A frame with a hard shadow down one cheek is
fine for pigmentation on the other cheek and useless for symmetry, and the only
way to express that is to produce defects that name the measurands they
invalidate. `Quality/QualityImpact.swift` is that table, and it is the file to
correct when a reading is suppressed that should not be.

**What is still NOT MEASURED, and this is the important part.** Every threshold
in `QualityThresholds.swift` was calibrated against a synthetic fixture, not
against photographs. That is circular in the way `RED_TEAM_REVIEW` flagged
elsewhere in this corpus, and the file says so at the top rather than burying it.
What transfers from the fixture is ordering and specificity — that each metric
separates its own defect and fires on none of the other fifteen — and not the
absolute values.

`Repeatability/QualityCalibration.swift` is the instrument that would break the
circularity, using pairs the app harvests in ordinary use. Its reading is
`NOT MEASURED`, and it is written to be able to report that a gate buys nothing
and should be deleted rather than tuned.

**So the instrument count went up, not down.** This file has said twice that
building another instrument on top of unmeasured ones is how a surface
accumulates unfalsifiable machinery. The defence taken here is that every new
instrument is negative-controlled — driven with data that should make it report
failure, and checked that it does — and that `verify-sources`, `verify-quality`,
`verify-stats`, `verify-repeatability` and `verify-vault` all run on a machine
with no Xcode, so the checks are cheap enough to actually be run. 348 executed
behaviour checks across seven `make` targets.

That is not the same as a reading on real photographs. **Next agent: the highest
value work on this surface is still to take one.** Two of the three instruments
need only ordinary use over a fortnight.


---

## 2026-08-31 (later still) — picking up the two leads above, and what they found

The previous entry named two things to go looking for and one thing to build.
Both leads were followed. The larger finding was not either of them.

### First: `make verify` did not pass at `5a9aa15d`

The entry above reports "348 executed behaviour checks across seven `make`
targets". That is true and it was the wrong number to be reassured by, because
**the XCTest target could not compile, and had not been able to for some time.**
`AxisTests` is one compilation unit, so all 849 tests were failing to build —
not the four that had the mistake in them.

The mistake was three constructor calls in `VaultArchiveTests`. The reason it
was invisible is the part worth keeping:

> `check-tests.sh` compiles the XCTest suites against `Tools/VaultShim.swift`,
> not against the real types.

The shim had drifted. `FaceTarget.name` had been renamed `label`; `FaceCheckIn`
had gained required `seq` and `at`. So a test written against the old shape
compiled against the shim, `make tests` printed **OK**, and `make test` could
not build the target at all. The shim's own header said "any field added here
must mirror the real one exactly" — a rule with nothing enforcing it, which is
a comment.

This is the same defect class the entry above describes, one level up: not a
missing gate, but a gate that was correct when written and quietly stopped
covering the thing it is named after. A stand-in for a type is a second,
unversioned copy of a declaration, and a copy nothing compares to its original
drifts.

`make shims` (`Tools/check-shim-drift.sh`) now reads the real declarations and
compares them. The rule it enforces is asymmetric, and only one direction is
dangerous: a field in the shim the real type lacks, or a **required** real field
missing from the shim, both let a call compile that Xcode rejects. An optional
or defaulted real field missing from the shim can only cause a false alarm, so
it stays allowed — that is what makes a cut-down shim possible at all. It is
negative-controlled against the actual historical drift.

`check-tests.sh` also used to print "the tests compile against the API". It now
says against the API *as the shims describe it*, because the shorter sentence
was believed.

**With the target building, 849 tests run and one failed.** `StatisticsTests`
expected ICC(3,1) on Shrout & Fleiss's worked example to band as `good`. The
value is 0.7148 — their published figure, confirmed independently — and Koo &
Li put 0.5–0.75 in `moderate`. The implementation was right; the expectation had
never been executed. It now asserts the number as well as the band.

`1bfc5e8d` reached the same conclusion independently and landed the same
correction. Two people finding one bug within hours of each other is what a
suite that had not run for a while looks like when it starts running again —
and it is the argument for `make shims`, which is what stops the next one
sitting undiscovered for as long.

### Second: the durability fix was not reachable

`VaultArchive`, `VaultSnapshot` and `VaultBackupView` are recorded above as
**Built.** They were. Nothing presented `VaultBackupView`, and the single Backup
entry in You still went to `BackupSettingsView`, which exports targets,
check-ins and photographs — the very screen `VaultArchive` was written to
replace.

So for as long as that was true the data-loss gap was **still open in the
shipped app.** Someone who tapped Backup, exported, deleted the app and restored
got their face history back and lost every skin reading. That is the same
sentence as the entry above, describing the same product, after the fix landed.

Seven green gates coexisted with it because `check-surfaces-ui.sh` typechecks
the screen. It proved the screen *compiles*. Nothing proved it was *reachable*,
and a test that constructs a view cannot tell the difference, because
constructing it is what the test does.

`make reachable` (`Tools/check-reachable-ui.sh`) now asserts that every
`struct …View: View` is constructed somewhere. It is a weak claim on purpose —
it cannot walk a navigation graph — but it is exactly the claim that was false,
and it costs one grep. It found a third: `MeasurementTrustView`, also built,
also presented by nothing.

The Backup route now goes to `VaultArchive`, and the old screen is deleted
rather than left beside it: `VaultArchive.parse` already accepts
`kind == "axis-face-backup"` at version 1, so every file anyone has exported
still restores, and two backup doors is how someone uses the wrong one.

**Left alone deliberately:** `ios/Axis/Face/Backup.swift` now has no callers.
It is Face's file, not this pass's, and `VaultArchive` cites its reasoning. It
is dead code and should go, but deleting another area's module on the way past
is how the ownership table stops meaning anything. Whoever owns Face: this is
yours to remove.

### Third: `profile` had already slipped through the new format

`VaultArchive.excludedFields` was written so "a field added to
`AccountStoreData` later cannot silently start travelling". It does not do the
other half. Asserting that excluded fields stay out of the file says nothing
about a field in **neither** list — which is what a newly added one is.

`profile` was already such a field: not exported, not declared excluded. It
carries `heightCentimeters`, the account-level value Body snapshots into every
new capture, so an export without it restored a history whose future readings
were worse than its past ones. The defect the format was written to close had
reopened inside the file that closed it, before that file had shipped.

The coverage check is now bidirectional and reads the keys back out of a real
encoding rather than a transcribed list, so **adding a field to
`AccountStoreData` is what breaks the gate.** It caught `noisePairs` and
`noiseHarvest` the moment they landed, which is the only reason those two are in
the archive.

### The two named candidates, checked

| Candidate | Verdict |
| --- | --- |
| `BodyExportPackage` | **Clean.** Carries all seven `BodyScanSession` fields. |
| `JudgeRecordExport` | **Not drift, but narrower than it reads.** Its opening sentence names four things the judge layer measures — agreement, calibration, panel disagreement, estimate accuracy — as dying with the phone. It rescues the first two. `JudgeDisagreement` and `JudgeEvaluation` both predate it and neither is in the file. Nothing is silently *lost*, so this is a scope question rather than the BackupManager shape, but the sentence reads as coverage. |

### Fourth, and the largest: item 6 could not have taken a reading

The entry above closes by saying the highest-value work left is to take a
reading on real photographs, and that "two of the three instruments need only
ordinary use over a fortnight".

**Ordinary use would have produced nothing.** `PersonalNoise`, `NoiseHarvest`,
`QualityCalibration` and `ChangeReport` had no callers anywhere in the app.
Nothing harvested a pair, nothing persisted one, nothing computed an estimate.
The module was four pure functions over a `[PersonalNoise.Pair]` that nothing
constructed. A fortnight would have returned the same `NOT MEASURED`.

Now wired end to end:

- `AccountStoreData` carries `noisePairs` and `noiseHarvest`, both
  optional-with-default, both in the archive.
- `NoiseStore` is the only thing that puts a pair in the vault.
- `SkinStore.analyse` closes an outstanding ask and then decides whether to make
  a new one — in that order, so the second capture of a pair can never also be
  counted as the first of the next.
- `SkinScanView` shows the ask, in `NoiseHarvest`'s own words, with
  "Don't ask again" at the same weight as "Not now".
- `MeasurementTrustView` is reachable from You.

**The rule that made this worth doing carefully.** It is tempting to harvest for
free: the vault timestamps every reading, so pairs of near-simultaneous readings
appear to be lying there already. They are not test-retest pairs. A person
rescans immediately *when they did not believe the first reading*, which
correlates with capture quality, which inflates apparent noise by a factor
nobody can bound. That number would be worse than none, because on screen it
would be indistinguishable from a real one. So a pair counts only while the app
has an outstanding ask, and only `NoiseHarvest.decide` can create one. It is the
first assertion in `RepeatabilityNoiseStoreTests` for that reason.

### What is still NOT MEASURED

Unchanged from the entry above, plus one that is now specific:

- **Every `QualityThresholds` value is still calibrated against a synthetic
  fixture.** What transfers is ordering and specificity, not absolute values.
- **`QualityCalibration` still has no reading, and now there is a named reason.**
  It needs a `QualityReport` per capture keyed by date.
  `SkinAnalysisResult.quality` carries them and **nothing persists them**, so
  there is nothing to look up. `MeasurementTrustContainer` passes an empty
  calibration array and the screen renders no calibration section, which is the
  correct behaviour for "not measured" and is why it was not filled with
  something plausible. **Persisting those reports is the next piece of this
  surface**, and it is small.
- **`PersonalNoise` can now take a reading, and has not taken one.** The
  harvester is wired; nobody has used the app for a fortnight. The difference
  from before is that a fortnight would now produce something.

### Fifth: item 5, the refusal list, is now a screen

Item 5 read "Refusal list for the ~15% undetectable set, phrased as redirect
not rejection", and was recorded above as "Partly — `QualityMeasure.Defect.remedy`
is the redirect vocabulary". That vocabulary is about a bad *photograph*. It has
nothing to say about a question that no photograph can answer.

`expansion/question_corpus.py` already had the list, machine-readable: the 26
rows of 172 carrying `snr = "U"`. `reports/CONSUMER_REFRAME.md` §2.1 already had
the argument. Neither had reached the app.

- `ios/Axis/Refusals/` carries all 26, each keeping its corpus id, each with the
  specific reason and a redirect.
- `ios/Axis/UI/RefusalsView.swift` shows them, grouped by *why* rather than
  alphabetically — "no camera can measure this" and "the change is real but
  below our error" lead somewhere different, and flattening them would make the
  honest cases read as hedging.
- Reachable from You, which `make reachable` now enforces.

**`make refusals` compares the shipped list to the corpus in both directions.**
The dangerous direction is the quiet one: a question added to the undetectable
set that the app still answers produces exactly the "confident noise that users
will read as progress" the list exists to prevent. Negative-controlled against
both directions.

What the gate does **not** check is whether the wording of any individual
refusal is right, and it says so when it passes. Twenty-six pieces of copy about
the limits of the product are worth a human read.

### Gate count

Ten no-Xcode targets, and `make verify` passes for the first time in this
sequence. Three of the ten exist because a green gate was not the same as a
working product — `make shims`, `make reachable`, `make refusals` — and all
three are negative-controlled against the actual failure they were written for
rather than an invented one.

### One thing found on the way out, and fixed from the other direction

`QualityGateTests` was taking **9.4 minutes for 29 tests** — essentially the
whole runtime of the suite — and on one of two full runs it tripped the test
runner's timeout ("Restarting after unexpected exit, crash, or test timeout"),
reporting eight cases as failures that pass when re-run alone. A gate that goes
red for reasons unrelated to the change is a gate people learn to re-run until
it goes green, which is how a real failure eventually gets waved through.

It was not the fixtures. Measured directly, building the clean face and its mask
costs 0.15s; a single `QualityAssessor.assess` was 24.7s at `-Onone` — which is
what `make test` builds — against 0.16s at `-O`, which is what
`verify-quality.sh` builds. Each test performs about one assessment, so the
suite could not go below ~9 minutes.

This was written up here as diagnosed-but-not-fixed, because the fixes visible
from that side were both bad: optimising the app target in Debug trades away
every breakpoint in the app to speed up a test, and thinning the suite gives up
coverage that `verify-quality.sh` does not fully duplicate.

**`b1507488` fixed it properly and from the other end**, arriving while this was
being written. `QualitySignal.boxBlur` was O(pixels x radius); it is now a
running-window sum, O(pixels), with `testBoxBlurMatchesNaiveEdgeClampedReference`
asserting equivalence against the naive implementation across five shapes
including a radius larger than the image. Measured after the merge:

| | One `assess` at `-Onone` | Whole XCTest suite |
| --- | --- | --- |
| Before | 24.7s | 583s |
| After | **1.83s** | **65s** |

Worth recording as a method note rather than just a number: the measurement was
taken from the test side and the fix came from the algorithm side, and the fix
is strictly better than either option the measurement suggested. Diagnosing a
slow gate did not require guessing what to change.

### What is still open from the next-actions list

| Item | Status |
| --- | --- |
| 1. Durability | **Done and now reachable.** |
| 2. Capture quality gate | Built; thresholds still calibrated on a synthetic fixture. |
| 3. Contralateral-pair question end to end | **Still not started.** Unblocked since the last entry. |
| 4. Widen to the 84 MVP-filter questions | **Still not started.** The corpus enumerates them; nothing consumes it. |
| 5. Refusal list | **Done.** 26 questions, gated against the corpus. |
| 6. Duplicate-capture noise harvesting | **Now actually wired.** Was a library with no callers. |

Items 3 and 4 are the honest remainder. Item 4 is the larger one and the corpus
is machine-readable, so the same trick used for the refusals — generate from
`question_corpus.py`, gate the result against it — is available and is the
obvious next move.


---

## 2026-08-31 — merging `origin/main` and the guided-capture branch

Five commits had landed on `main` while the work above was in flight, and three
of them touched the same files. Recorded because two of the overlaps say
something about the gates.

**The same bug was found twice.** `1bfc5e8d` corrected the ICC band expectation
independently, within hours. Two people finding one bug that fast is what a
suite looks like when it starts running again after a while of not compiling.

**`b1507488` fixed the slow quality suite from the algorithm side**, which is
strictly better than either option available from the measurement side. See the
section above; the numbers there are post-merge.

**`e2314d98` fixed the drifted vault shim more thoroughly than this pass did.**
It mirrors all of `FaceCheckIn` and adds `CaptureMetrics`, `CaptureProvenance`,
`CaptureSource` and `FaceTrackingCategory`; the version here carried only the
required fields. Its shim was taken wholesale and the `/// Mirrors` markers were
added to the new types, so `make shims` now covers ten declarations instead of
five. The two halves compose: their fidelity, and a gate that keeps it.

### `codex/face-ui-capture-review`

Merged, with one deliberate loss.

`FaceAutoCapture` — the pure, Vision-independent framing decision — plus its 345
lines of gate tests, and the `CameraView` and `FaceCheckView` changes that use
it, all came in cleanly. The feature is reachable: `FaceCheckView` holds the
gate and `TodayView` still presents `FaceCheckView` with an unchanged
signature.

**Its `TodayView` changes were dropped.** The branch rewrote that file (+712)
and `d036ea98` had independently rewritten the same file (-907); 793 of 1041
lines conflicted. Two people rewrote one screen, and `main`'s version won
because it was already merged and green. `FaceAutoCapture` never referenced
`TodayView`, so nothing about guided capture depends on the discarded half.
**Whoever wrote the branch's Face-dashboard alignment needs to re-apply it on
top of `main`'s Today** — it is not in this history anywhere but on the branch.

### The shim gate earned itself immediately

The branch adds `isUnavailable` and `configurationFailed` to `CameraController`
and publishes a `FacePositionObservation`. `UIShim`'s stand-in did not have
them, and `check-skin-ui.sh` failed on the exact member, by name, on the first
run after the merge — before anything was built anywhere else.

That is the failure mode from the top of this entry, caught in a few seconds
instead of hiding behind a green gate. The shim now mirrors the controller's new
surface, and `FacePositionObservation` is mirrored rather than the real file
compiled, because `FaceAutoCapture` reaches `Comparability`, which imports
UIKit.

---

## 2026-08-31 — item 4: the 84 MVP-filter questions, consumed

The next-actions table above has said "the corpus enumerates them; nothing
consumes it" since the list was written. It does now, and the shape of the
result is worth recording because it was not the shape the item implied.

### What the item implied, and what it turned out to be

Read plainly, item 4 is "ship the 84". Built plainly, that is a screen listing
eighty-four questions, and it would have been false for fifty-five of them. The
MVP predicate is a statement about the *question* — detectable or marginal at
the horizon asked about, scale-free, 2D, one or two casual frames, self or
mirror, short of a medical claim. It says nothing about whether this app can do
it, and conflating those two is the same overclaim the refusal list exists to
prevent, pointed the other way.

So the feature is two layers, and the lower one is the point:

- `QuestionPrimitive` — the fourteen measurement primitives the corpus tags
  rows with, each carrying what Axis actually has (`present`, `restricted`,
  `absent`), the type that has it, and — for `restricted` — exactly how the
  implementation is narrower than the corpus's definition.
- `Question.answerability` — computed as the weakest primitive under the
  question. Not settable. `QuestionCatalogue` and the generated file cannot
  raise it, and neither can a screen.

**18 ready, 41 answerable-with-a-stated-narrowing, 25 blocked.**

### The catalogue is generated

The refusal list is twenty-six entries of hand-written copy and that was the
right trade at twenty-six. Eighty-four rows of eleven classification fields is
about nine hundred chances to mistype a field nothing downstream would question,
so `Tools/generate_questions.py` emits the Swift and `make questions`
regenerates and diffs byte-for-byte. The prose a person has to write is attached
to the primitive and the evidence class, where there are fourteen and two of
them instead of eighty-four.

The MVP predicate is transcribed into the generator rather than imported — the
corpus defines it below the rows, inside an output section that writes files
when executed — so the gate also asserts the transcription is still a literal
substring of the corpus. That check exists because a filter that drifts produces
a catalogue that is internally consistent and wrong, which the byte diff alone
cannot see.

### The blockers are the roadmap, and they are derived

Two capabilities account for all twenty-five blocked questions:

| Missing | Blocks | Status |
| --- | --- | --- |
| `P12` contemporaneous bilateral comparison | 18 | **Open item 3 on this list.** Unblocked, not started. |
| `P9` girth at a landmark-defined height | 9 | `BodyAnalysisMetricID` declares ten circumferences and withholds all ten. |

Item 3 turns out to be the single highest-leverage thing left: eighteen of the
eighty-four are waiting on it, it needs no longitudinal registration, and the
detail screen for each of those eighteen currently names it by hand-free
derivation. That number came out of the data rather than an estimate, which is
the argument for building the capability layer rather than a list.

### `make reachable` was green while the screen was unreachable

Worth writing down as its own item, because it is the second time this exact
class of failure has been paid for and the first fix did not cover this case.

`ProfileView`'s stack is `@State private var path: [YouDestination]` — a
homogeneous typed path. `QuestionsView` pushed its detail with
`NavigationLink(value: QuestionRoute(...))`, and a typed path silently discards
a value of any other type: no crash, no log, the row simply does not respond.

Every gate passed. `check-surfaces-ui.sh` compiled the screen.
`check-reachable-ui.sh` passed because `QuestionDetailView` is *mentioned* in
`QuestionsView` whether or not the link works — which is precisely the limit
that gate prints in its own closing line, "not covered: whether the reference is
on a path a person can walk". Eighty-four dead rows shipped through ten green
targets, and the thing that found it was tapping one in the simulator.

Fixed by pushing with `NavigationLink { destination } label:`, which does not go
through the path, so the feature stays self-contained instead of widening the
shared router. Recorded in CLAUDE.md's traps.

No new gate for it. A gate that could tell a live link from a dead one would
have to run the app, and `check-reachable-ui.sh` already says out loud that it
cannot — the honest fix is the habit, not a tenth grep.

### Gate count

Eleven no-Xcode targets. `make questions` is two: `check-questions.sh` for the
corpus join and the capability witnesses, `verify-questions.sh` for the sixty
executed checks over the derivation. Both negative-controlled — a renamed
witness, a hand-edited generated file, and an absent primitive claiming a
witness were each confirmed to fail the gate before the gate was kept.

`make verify` passes: 878 tests, 0 failures.

### What is still open from the next-actions list

| Item | Status |
| --- | --- |
| 1. Durability | Done and reachable. |
| 2. Capture quality gate | Built; thresholds still calibrated on a synthetic fixture. |
| 3. Contralateral-pair question end to end | **Still not started — and now measured: 18 of the 84.** |
| 4. Widen to the 84 MVP-filter questions | **Done.** Generated, gated, reachable, 26 tests. |
| 5. Refusal list | Done. 26 questions, gated against the corpus. |
| 6. Duplicate-capture noise harvesting | Wired. |

Item 3 is the whole honest remainder now, and it is the top blocker by count.

---

## 2026-08-31 — item 3: the contralateral pair, built and then cut back

`ios/Axis/Bilateral/` is `P12`. The previous entry measured that it blocked
eighteen of the eighty-four; sixteen have moved. The other two need girth as
well, which is now the only capability blocking anything at all.

**18 ready, 57 answerable-with-a-stated-narrowing, 9 blocked.**

What is worth recording is not that it was built. It is that it was built twice
as large as it shipped, and each cut was forced by a measurement.

### The confound that sets the whole design

The case for bilateral comparison is that both sides come from one frame, so
none of the between-session drift applies. That is true and it invites the wrong
conclusion, which is that no gating applies either.

Turning the head by θ is harmless to a left/right *ratio* under an orthographic
camera: a point at face-local `u` projects to `u·cos θ` on both sides equally.
What does not cancel is that a real camera is a finite distance away. At yaw θ,
half-face width `w`, camera distance `D`, the near side is magnified relative to
the far side by `(D + w·sin θ)/(D − w·sin θ) ≈ 1 + 2·(w/D)·sin θ`.

At arm's length — `w ≈ 7 cm`, `D ≈ 40 cm` — **a ten-degree turn manufactures
about 6% of apparent asymmetry.** The lay perceptual threshold for facial
asymmetry is ~3.4 mm on a ~63 mm interocular distance, under 5%. A barely
noticeable head turn therefore produces more apparent asymmetry than the
smallest real asymmetry anyone can see, in a consistent direction that looks
exactly like a finding. The gates are the feature.

### Cut one: texture, caught by a face drawn symmetric

`SkinFixture` draws a face symmetric to the pixel apart from a fine random
grain, so "a symmetric face produces no findings" is the strongest negative
control available. The first version failed it, reporting a texture asymmetry
on **all five** region pairs.

The floor at that point came from the spread of *brightness* residuals across
pairs. That is a good estimate of what the lighting correction leaves behind and
a bad estimate of anything else: roughness is a variance statistic over a
band-passed field, and band-passing correlates neighbouring pixels, so its
effective sample size is far below its pixel count. The floor was understated by
roughly an order of magnitude.

Two fixes followed, and the second is the general one:

- **`BilateralControl`** judges each pair against the spread of the *same
  statistic* across the other pairs. Region pairs share the frame but not any
  one condition, which makes them a negative control needing no reference value
  — the same move `ChangeReport` makes across time, taken across the face.
- **Scaled by sample size.** The pairs are not exchangeable: a crow's-feet patch
  is a fraction of a cheek and its statistic is noisier by construction.
  Assuming otherwise left two findings standing on the smallest two regions.

That took it from five spurious findings to zero for colour, and from five to
two for texture. Two is not zero, and the mechanism was understood but the
correlation factor was not measured — so texture is withheld rather than
tuned until the fixture went quiet. Fitting a constant to one drawing would have
produced a floor calibrated to a cartoon.

### Cut two: shape, caught by real photographs

The pose gate estimated yaw two ways — from the nose tip's offset off the
midline, and from the contour's half-widths — and required them to agree.

Run over the twenty-one images in a real simulator photo library, Vision located
nine faces. **The two estimators agreed on none of them**, and the nose-based
one returned 34°, 43° and 60° for photographs that are plainly front-on.

The cause is upstream, and the numbers are unambiguous. In the face-local frame,
on near-frontal shots:

| file | noseU | browU | mouthU | chinU |
| --- | --- | --- | --- | --- |
| IMG_0007 | 0.179 | −0.013 | −0.007 | −0.017 |
| IMG_0009 | 0.344 | 0.072 | 0.059 | 0.031 |
| IMG_0011 | 0.299 | 0.099 | 0.094 | 0.082 |
| IMG_0016 | 0.277 | 0.040 | 0.059 | 0.046 |

Brow, mouth and chin find the midline to within 0.02–0.1 interocular units. The
`noseTip` landmark is out by 0.18–0.34 — 11 to 22 mm — with an inconsistent
sign. Dividing that by a 0.32 lever arm is measuring the landmark's own error.

**The synthetic fixture could not have caught this**, because it draws the nose
exactly on the midline by construction. That is a limit of testing against
drawings worth remembering: a fixture cannot falsify an assumption it was built
from.

So shape is withheld too, and colour — which barely depends on pose — carries
the feature alone. Spun out as a task against the landmark; fixing it re-enables
shape by changing one line in `BilateralMeasure.hasGroundedNoiseModel`.

### What shipped

One measurement: regional erythema, per mirrored region pair, with

- a lighting decomposition into a global tilt (median across pairs, so one
  affected region cannot be counted as the lighting and erase itself) and
  per-pair residuals, refusing outright past a 25% brightness difference;
- an in-frame control per measurement, scaled by sample size;
- four outcomes — withheld, indistinguishable, **below perception**, present.
  The third exists because every face is asymmetric under a precise enough
  measurement, and a tool that reports every measurable difference to someone
  already anxious about their face is not a measurement tool.

The whole-side component is reported separately rather than folded in: a person
genuinely more sun-damaged down one side and a person standing next to a window
are not separable from one frame, and `G04` is exactly that question. Saying so
is the honest answer.

### A note on handedness, now settled

`BilateralSide` is frame-relative and never names an anatomical side, because
`SkinLandmarks` clamps its roll denominator with
`max(1, rightPupil.x - leftPupil.x)`, which is only safe if Vision names eyes by
image side rather than anatomically. Measured on all nine located faces:
`leftPupil.x < rightPupil.x` every time. **The clamp is safe.** The hedge in
`BilateralSide` can be relaxed, though the design — a person marks their own
side rather than the app inferring one — is worth keeping regardless.

### Vision does not run in the simulator

Every `VNDetectFaceLandmarksRequest` on the iOS Simulator fails with
`com.apple.Vision` code 9, *"Could not create inference context"*. The model
cannot load there. It works on macOS, which is why the harnesses can drive it.

This is now in CLAUDE.md's traps, because CLAUDE.md tells agents to verify in
the simulator and this makes every face-dependent screen look broken. It also
produced a real bug: the error is a bridged `NSError`, so
`error as? LocalizedError` is nil, and the fallback message blamed the user's
photograph for an environment failure — sending them off to take a better one
that would fail identically.

### Gate count

Twelve no-Xcode targets. `make bilateral` is 86 executed checks, most of them
negative controls. `make verify` passes: 899 tests, 0 failures.

### What is still open

| Item | Status |
| --- | --- |
| 1. Durability | Done. |
| 2. Capture quality gate | Built; thresholds still calibrated on a synthetic fixture. |
| 3. Contralateral pair | **Colour shipped. Shape and texture withheld, each behind a named, measured gap.** |
| 4. The 84 MVP questions | Done. |
| 5. Refusal list | Done. |
| 6. Duplicate-capture noise harvesting | Wired. |

The two gaps that would buy the most now, in order:

1. **The `noseTip` midline landmark.** Re-enables shape comparison for the
   whole bilateral set, and is a landmark-selection problem rather than a
   modelling one.
2. **A measured test-retest figure for bilateral readings.**
   `BilateralNorms.bilateralTestRetest` is `.notMeasured` and it is what
   texture, area and any trend over time all wait on.
   `Repeatability/NoiseHarvest` already collects this shape of data; the
   prompted-rescan rule applies unchanged.

---

## 2026-08-31 — the nose is not the midline, and two shipped defects behind it

Follow-up to the bilateral entry, which withdrew shape comparison because two
yaw estimators disagreed on all nine real faces. The cause is now measured, and
it was not in the estimator.

`Tools/InspectLandmarks.swift` is the harness — `make landmarks PHOTOS=<dir>`.
It runs Vision against a directory of photographs and prints every landmark in
the face-local frame. It is not part of `make verify` and cannot be: there are
no photographs in this repository and there should not be.

### `noseTip` is off the midline, and no choice of point fixes it

Over the nine faces Vision located, mean `|u|` in the face-local frame where the
midline is `u = 0`:

| reference | mean | median | worst |
| --- | --- | --- | --- |
| `noseTip` | **0.551** | 0.290 | 1.653 |
| crest mean | 0.313 | 0.102 | 1.158 |
| nose centroid | 0.279 | 0.086 | 1.105 |
| mouth centre | 0.341 | 0.074 | 1.586 |
| chin | 0.406 | 0.064 | 1.833 |
| brow centre | 0.062 | 0.049 | 0.183 |
| **inner canthi midpoint** | **0.036** | 0.026 | 0.082 |

Answering the three questions the task asked:

1. **`max(by: { $0.y < $1.y })` picks the right end.** After the y-flip the
   largest `y` is the lowest point on screen, which is the tip. It is not
   inverted.
2. **Vision's `noseCrest` is not a midline structure.** It drifts steadily
   off-centre as it descends — about 0.02–0.16 at the bridge, 0.17–0.35 at the
   tip — in the same direction on every near-frontal face. So the *correct*
   anatomical end is necessarily the *most* off-centre one, and no point along
   the crest recovers a midline. A different landmark is required, not a
   different point on this one.
3. **Two other consumers.** `SkinFrame.noseV` uses only the vertical component
   and is unaffected — asserted now in `SkinPoseTests`. `QualityFraming
   .estimateYaw` used the horizontal component and was badly affected.

Note the inner canthi are the best reference and the *pupil midpoint the frame
already uses* is nearly as good — brow, mouth and chin all cluster near zero.
The frame was never the problem. **The nose was, and only ever as a horizontal
reference.** So nothing about the midline changed; what changed is that nothing
uses the nose horizontally any more, and `noseTip` now carries the table above
in its documentation so the next person does not try again.

### Defect one: every front-on face was told to look straight at the camera

`QualityFraming.estimateYaw` computed yaw as the nose's offset from the pupil
midpoint, normalised by interocular distance, times 78. On the six faces Vision
independently classified as frontal it returned **15.7, 24.6, 15.7, 18.0, 22.6
and 16.5 degrees**, against thresholds of 12 marginal and 24 disqualifying. All
six fired `.posed` — *"Head turned. Look straight at the camera."* — and one was
disqualified outright.

It was honestly documented as a proxy and marked
`PROVENANCE: [inference] — never validated against a measured pose`. It simply
had never been validated, and it was wrong.

Replaced with `VNFaceObservation.yaw`, which Vision has reported all along and
which `FaceAutoCapture` was already using. It is coarsely quantised — the
observed values are 0, ±45 and ±90, nothing between — so it cannot support a
fine angle and answers exactly the question this gate asks, which its own
comment already said was "near frontal or not". Against the unchanged
thresholds 0 passes and 45 disqualifies. `nil` skips the yaw half of the check
rather than guessing.

### Defect two: every real face was disqualified for roll

`SkinAnalysis` passed `geometry.roll * 180 / Double.pi` into the framing gate.
`geometry.roll` is already in degrees. A 5.8° roll arrived as **334°**; the roll
thresholds are 10 and 22, so all nine faces were disqualified for roll alone,
independently of the yaw defect.

### Why neither was caught, which is the durable lesson

`SkinFixture` draws both pupils at the same height and the nose exactly on the
midline. Its roll is 0, and 0 × 57.3 is 0. Its nose offset is 0, so the yaw
estimator returned 0 and every test agreed with it.

**A fixture cannot falsify an assumption it was built from.** `SkinPoseTests`
therefore builds its own `SkinFacePoints` — rolled, and with the nose displaced
— rather than using the fixture, and asserts the units at every hop.

### Measured before and after, same nine photographs

| | flagged "Head turned" |
| --- | --- |
| before | **9 of 9** |
| after | **4 of 9** |

The four are correct: Vision yaw 45 on one, ±90 on two profile shots, and one
genuine 35° roll. The five front-on upright faces now pass cleanly.

### Shape comparison stays withheld, and now the reason is quantitative

The pose estimator is sound now, and it is still not enough. Vision quantises
yaw to 0, ±45 and ±90, so a reported 0 covers everything up to about 22 degrees
— and 22 degrees manufactures roughly **19%** of apparent asymmetry through
perspective, far more than the ~5% lay perceptual threshold. A floor built on
that bound would be so wide nothing could ever clear it, which is a capability
that finds nothing rather than one that is honest.

So `BilateralMeasure.hasGroundedNoiseModel` is unchanged: colour only. What
would restore shape is a *continuous* yaw — a 3D fit, catalogued as
`face.3ddfa-v2` and marked ASSESS — not a better landmark. That is a different
and larger piece of work than this entry expected to hand over, and it is the
honest size of it.

What did improve: `BilateralPose` no longer reports a fabricated angle, and
`SymmetryView` no longer displays one. It says "near enough straight on,
reported coarsely" or "turned about 45°", which are both true.

### Gate count

Twelve no-Xcode targets, plus `make landmarks`, which takes a directory and is
not a gate. `make verify` passes: **912 tests, 0 failures.**

---

## 2026-08-31 — the bilateral comparison, measured against real photographs and withdrawn

`make photos PHOTOS=<dir>` runs the whole face pipeline over a directory of
photographs: invariants that must hold for any face, the distribution of every
published statistic against its threshold, a mirror-invariance property test, a
perturbation suite, and a positive control. It is not part of `make verify` and
cannot be — no photographs live here.

It was written to answer one open caveat and it answered several questions
nobody had asked, including whether the feature it was pointed at works. It does
not.

### What it established, in order

**1. A measured test-retest figure, where there had been none.**
`BilateralNorms.bilateralTestRetest` was `.notMeasured`. Mirroring a photograph
mirrors the subject, the light and the lens together; Vision then re-detects the
face independently and every regional statistic is recomputed over different
pixels. That is a real re-measurement with pose and expression held fixed — a
lower bound. Over nine faces: erythema median 0.021, p90 0.040 as a fraction.

**2. Melanin is five times noisier than erythema, so pigment came out.**
Median 0.102, p90 0.177 over the same photographs and the same masks. Three of
the four pigment differences large enough to report were 0.125 to 0.209: at or
below the channel's own noise. The mechanism is plain — `erythemaIndex` is a
ratio between channels so illumination largely cancels, `melaninIndex` is closer
to an absolute reflectance and does not. Added and withdrawn the same day.

**3. The lighting gate was not a reproducible decision.** One photograph sat at
a tilt of 0.185 one way round and 0.246 the other, straddling the 0.220 refusal,
so whether its comparisons were admitted depended on which way the image was
flipped. The gate now fails closed by the measured worst tilt movement (0.060).

**4. Comparing an optical density by ratio reintroduces the exposure dependence
the index cancels.** This was a real design error. `erythemaIndex` is
`100·(1.335·log₁₀Rᵣ − log₁₀R_g)`, so scaling both channels by `k` shifts it by
`33.5·log₁₀ k` — **identically on both sides**. The difference is invariant; the
fraction is not, because the mean in its denominator moves. Measured: a 6%
exposure change moved a regional index of ~8.9 by ~0.85, shrinking every
fractional difference by ~9%. `BilateralMeasure.ComparisonBasis` now compares
log-domain quantities by subtraction and linear ones by ratio.

**5. A pair was acting as its own control.** Injecting a flush into one cheek
raised the control's spread from 0.55 to 2.20 index points — the effect
inflating the floor it then had to clear. `BilateralControl` is leave-one-out
now, and `minimumPairs` went from three to four: on a three-pair face the
injection moved the control's *centre* from −0.47 to −0.90, so the centre
followed the injection and the residual vanished.

### And then the positive control, which is why it is all withdrawn

Every negative control passed at every stage. That is exactly the problem: a
negative control is satisfied perfectly by a pipeline that reports nothing.

So: inject a known flush into one cheek of a real photograph — 12 of 255 on the
red channel, inside the skin gate, a visible change — and require it to be
found, on the right side, and to survive a small re-take.

It is found, on the right side. It does not survive.

| | measured left/right difference, index points |
| --- | --- |
| baseline | +0.13 |
| **with the flush injected** | **−2.32** |
| flush, exposure +6% | **−0.14** |
| flush, exposure −6% | **−3.30** |

A six percent exposure change moves the answer across a range wider than the
injected signal. Two mechanisms, both measured, neither closable by a constant:

- **Clipping.** Subtraction removes exposure dependence exactly, until a
  highlight clips. The signature is unmistakable: +6% drifts the difference by
  0.14 at the median and 0.59 at worst; −6% by 0.03 and 0.07.
- **Regions overlap.** `SkinRegions` assigns a pixel to every region whose
  ellipse contains it, so a change confined to one cheek also lands in the smile
  line and the jaw. The control's premise — the other pairs share the frame but
  not the condition — fails near a boundary.

An answer that changes with the exposure of the same scene is arbitrary, not
merely uncertain. So **nothing is compared**: `hasGroundedNoiseModel` is false
for all seven measurements, `P12` is `.absent` again, and the eighteen bilateral
questions are blocked. Counts are back to **18 ready / 41 narrowed / 25
blocked**, with `P12` the larger blocker.

The engine still reads every pair and withholds every comparison, and the tests
assert both halves. A module that stopped measuring could not be re-enabled.

### What would unblock it, in order of tractability

1. **Non-overlapping region masks.** A pixel should belong to one region. This
   is the cheapest of the three and it is what makes the control's premise true.
2. **A clipping gate.** Refuse frames with saturated skin inside a measured
   region. The specular share already exists and its threshold (12% of a region)
   is far too loose to catch this.
3. **A real test-retest figure** from prompted duplicate captures through
   `Repeatability/NoiseHarvest`. The mirror bound understates it and always will.

### Two shipped defects fixed on the way

Both in the capture-quality gate, both invisible to the fixture, both found by
running against faces:

- **Every front-on photograph was told "Head turned. Look straight at the
  camera."** `QualityFraming.estimateYaw` derived yaw from the nose tip's offset
  from the midline and returned 15.7° to 24.6° on the six faces Vision
  independently classified as frontal, against thresholds of 12 and 24. Now
  taken from `VNFaceObservation.yaw`.
- **Every real face was disqualified for roll.** `SkinAnalysis` passed
  `geometry.roll * 180 / Double.pi` when `roll` was already degrees; 5.8° arrived
  as 334°, against a threshold of 22°.

Measured before and after on the same nine photographs: **9 of 9 flagged → 4 of
9**, and the four are correct.

### Gate count

Thirteen no-Xcode targets, plus `make landmarks` and `make photos`, which take a
directory and are not gates. `make verify` passes: **914 tests, 0 failures**.
`make photos` runs 336 invariant checks over nine faces.

---

## 2026-08-31 — the first two unblockers, built and measured

The previous entry named three things that would unblock the bilateral
comparison, in order of tractability. The first two are done. The third needs
the app in people's hands and is untouched.

### 1. Disjoint region masks — `BilateralRegions`

`SkinRegions.build` assigns a pixel to **every** region whose ellipse contains
it. Correct for the skin readout, fatal for a control: `BilateralControl` judges
one pair against the others on the premise that they share the frame but not the
condition, and overlapping masks mean a flush confined to one cheek also lands
in the smile line and the jaw.

**`SkinRegions` was not changed.** `SkinWeights` is trained on a simulator of
`SkinFeatureExtractor`, which measures over those masks; narrowing them would
shift every feature the model was fitted to and decalibrate the skin readout
silently. The disjoint version is scoped to the bilateral module.

Resolution assigns each pixel to the region it sits furthest inside, by
normalised radius rather than distance to centre — the regions differ enough in
size that a pixel deep inside a cheek can be nearer the centre of a crow's-feet
patch. Midline regions compete and are then discarded, so a pixel shared between
a cheek and the nose is *excluded* rather than handed to the cheek.

Measured on the sample: 227 to 2153 pixels per face were claimed twice before
resolution. A symmetric fixture resolves evenly, within 12% per pair, which the
verifier asserts — resolution that introduced its own handedness would be worse
than the overlap it fixes.

One side effect worth recording: on turned faces the jaw pair resolves very
unevenly (1092 against 25 on a 45° face), which `supportIsBalanced` then
withholds. That is the gate working, but it costs a pair on frames that had four.

### 2. A clipping gate

Subtraction cancels exposure exactly — `erythemaIndex` shifts by `33.5·log₁₀ k`
identically on both sides — right up to the point a channel saturates, and then
it fails completely, because a clipped pixel stops moving with the exposure.

That is what the earlier asymmetry was: +6% exposure drifted a regional
difference by 0.14 at the median and 0.59 at worst, −6% by 0.03 and 0.07.

`refuseAboveClippedShare` is 1% of a region, tested **per channel** at 250 —
not on luma, because a warmly lit face clips red while green and blue are still
in range, and red is the channel `erythemaIndex` weights at 1.335. The specular
gate did not catch this and could not: it thresholds at 12%, the right order for
"under a highlight" and two orders too loose for "the invariance no longer
holds".

Refused as `.overexposed` rather than `.unevenLight`, because they are different
things to do about it. Someone told one side is brighter moves; someone told
they are overexposed reduces the light.

### What that changed, and what it did not

It did not make the comparison shippable. `hasGroundedNoiseModel` is still false
for every measurement and `P12` is still `.absent`.

What it produced instead is a complete characterisation of what a photograph has
to be. Over the same nine faces, **none is eligible for a bilateral colour
comparison at all**:

| ineligible because | faces |
| --- | --- |
| midline incoherent (profiles, one strongly rolled) | 4 |
| lit unevenly beyond the effective threshold | 3 |
| overexposed — clipped skin inside a measured region | 1 |
| paired regions too unequal after resolution | 1 |

Zero of nine. That is not a failure of the harness and the harness does not
report it as one; it prints the reasons and says that a set taken under even,
unclipped light would be needed to exercise the positive control at all.

It is, though, the most useful single number this work has produced. The gates
required to make the measurement valid exclude every ordinary photograph in a
normal camera roll. A feature that only works on photographs taken specifically
for it is a feature that has to *ask* for them — which is exactly what
`SymmetryView` tells people to do, and now there is evidence for how strictly it
has to be followed.

### Gate count

`make verify` passes: **916 tests, 0 failures**. `make bilateral` is 110
executed checks. `make photos` runs 314 invariant checks over nine faces.

---

## 2026-08-31 — the subject was missing, and the catalogue was overclaiming by half

`Question.answerability` was computed from `QuestionPrimitive` alone: does Axis
have landmark geometry, regional colour, blob counting. That is one of two
questions and it was answering as though it were both.

A primitive is only ever available **for some anatomy**. The catalogue was
reporting eighteen questions as answerable today. Among them:

| question | claimed on | actually |
| --- | --- | --- |
| *can I lift my arm higher than last week* | `P3`, landmark angles | the witness is `SkinLandmarks`, which finds **faces** |
| *are my eyes less red than yesterday* | `P4`, regional colour | the sclera is an **occluder**, cut out before any colour is read |
| *is my hairline lower after FFS* | landmark geometry | Vision reports no trichion; `foreheadHeight` is the constant `0.95` |
| *how many hairs did I lose in the shower* | `P5`, blob counting | that counts blobs **inside a registered facial ROI** |
| *is my midline off* | landmark geometry | there is no dental landmark of any kind |

Every one was a confident claim that Axis could answer a question whose subject
it cannot see.

### `QuestionSite`

A second axis of availability with the same three states, so the two combine
without a special case. Fourteen sites; two are present, three restricted, nine
absent. Each present or restricted site names a witness the gate greps for, and
each absent one owes a reason.

`Question.answerability` is now the weakest of *every primitive* **and** the
site. `isBlockedBySite` separates "Axis has no measurement for this" from "Axis
cannot see the part of you this is about", because those send a person somewhere
different and the second is the more surprising.

### The correction

| | before | after |
| --- | --- | --- |
| ready | 18 | **9** |
| narrowed | 41 | **31** |
| blocked | 25 | **44** |

Nine of the eighteen "ready" questions were false claims. Every question that
remains ready is about a face, which is asserted rather than observed — it is
the only subject Axis sees without a caveat.

Where the eighty-four actually point:

| subject | questions | |
| --- | --- | --- |
| body silhouette | 20 | restricted |
| facial landmarks | 12 | present |
| facial skin | 12 | present |
| limb girth | 6 | absent |
| hair | 5 | absent |
| skin, site unstated | 5 | restricted |
| hairline | 4 | absent |
| skin off the face | 4 | absent |
| teeth, extremities, occluded surfaces, not-an-observable | 3 each | absent |
| a pointed-at patch | 3 | restricted |
| something not on you | 1 | absent |

Twenty-four of eighty-four are about a face. That is the honest shape of a face
app pointed at a corpus of questions about whole people.

### Why the assignment is a table

The corpus's `target` column is free text written for a human — "scleral vessel
redness", "trichion position", "whole physique". Keyword-matching it would be a
guess dressed as a derivation, and guessing wrong is exactly the overclaim this
exists to stop. So it is one token per question in
`Tools/generate_questions.py`, emitted into the generated catalogue and gated
both directions: a row that passes the MVP filter with no site fails the build,
and a site naming a row that no longer passes fails it too.

Three negative controls, all firing: a dropped site entry, an absent site
claiming to be present, and a witness renamed out from under one.

### A parser bug found by its own negative control

The second control did not fire at first. The gate's switch parser only
collected cases from lines beginning `case .`, so a case list wrapped across two
lines —

```swift
case .facialFeatureSurface, .hairline, .hair, .teeth, .bodySkin,
     .limbGirth, .extremity, .external, .notAnObservable:
```

— lost everything after the break, and four sites went unchecked. A gate that
reads source has to parse the shape the source is actually written in. Fixed,
and the control now fires.

### Gate count

`make verify` passes: **919 tests, 0 failures**. `make questions` is 80 executed
checks plus the corpus join.

---

## 2026-08-31 — the skin readout, run against faces for the first time

`make photos` now runs the whole skin pipeline — extractor, feature vector,
sign scores — and prints the readout the app would actually show. It is the
product's flagship measurement and it had never been run against a face:
`verify-skin.sh` exercises it on drawn fixtures, which is the same blindness
that hid two pose defects.

The good news first: it works. Fifty-three of fifty-seven features vary across
faces, the signs discriminate with spreads of 13 to 45 points, and the
confidences move sensibly with frame quality. This is not a broken feature.

It had one bug that mattered a great deal, and it was visible the moment the
numbers were laid side by side.

### Every user was being told they had moderate under-eye puffiness

`eyeBags` read **40 to 62 across nine different faces** and never once reached
`clear` or `mild`. The cause:

```swift
bagShadow: clamp01(mean(shadows) / max(1, unit * 0.06))
```

`dip` is a difference of row-mean luma, in 0..255. `unit` is the interocular
distance **in pixels**. Dividing a brightness by a length is dimensionally
meaningless, and for a typical face the divisor came out near 3.4 — so any dip
over about three luma units clamped to 1.0.

Measured over nine faces, the dip runs **11 to 57 luma units**, median 18. All
nine saturated. `eyeBagShadow` carries weight 0.40 in the sign, so it
contributed a constant **forty severity points to every person**, which is
precisely where the sign sat.

The irony is three lines above it. The row-count floor exists because narrow
rows "manufacture a dip in every profile, **which would report an eye bag on
everyone**". The hazard was seen, guarded, and then delivered by the divisor.

Normalised by `pronouncedShadowLuma = 40.0` — the order of a shadow plainly
visible in a photograph. `eyeBagShadow` now spans 0.274 to 1.000, and the sign
moved from *8 moderate, 1 marked* to *8 mild, 1 moderate*, which is a plausible
reading of nine young adult faces.

### Why nothing caught it, and the check that now does

Every skin test asserts a **relative** property: more shadow scores higher. Two
saturated values satisfy that perfectly. A fixture drawn with controlled amounts
cannot fail an absolute-scale bug, and a relative assertion will not either.

So: **no feature may hold the same value on every face.** A feature that does
not vary across different people is not measuring those people; it is reporting
its own constant, and every sign leaning on it runs on a prior. Opt-out is by
name with a reason, the way `check-reachable-ui.sh` handles screens.

It found three more immediately.

### Three silent detectors, and one honest vendor constant

| feature | value on 9/9 | |
| --- | --- | --- |
| `poreDensityNose` | 0.000 | detector returns nothing on any real nose |
| `poreSizeNose` | 0.000 | same detector |
| `vesselDensity` | 0.000 | same class of failure |
| `landmarkConfidence` | 1.000 | **not a defect** — Vision reports 1.00 for every located face |

The first two carry 0.56 of the `pores` sign between them, which is why
**`pores` scored `clear` on 9 of 9 faces**, median severity 0. The app tells
everyone their pores are clear regardless of their skin. `smileLines` is in the
same state for a different reason — its features are not pinned but sit near
zero.

All four are named in the allowlist with reasons and spun out as a task. Naming
them is the point: the gate now fails if a fifth appears, and fails again the
moment one is removed from the list without being fixed.

The `landmarkConfidence` entry is worth keeping visible for a different reason.
It is constant because Vision's output is, which means the term
`SkinSigns.score` multiplies periorbital confidence by never does anything.

### A band label the score cannot support

`SkinSignScore.severity` documents itself as *"comparable across days for one
person, not between people"*. The readout renders it as a number out of 100, a
progress bar, and a coloured population-shaped badge — CLEAR, MILD, MODERATE,
MARKED — with no caveat anywhere on the row.

Measured, six of fourteen signs never leave one band across nine different
faces. Four never reach `clear`; two never leave it. Those labels are not
grading people.

Not changed yet, because the fix is a product decision rather than a bug fix:
either the bands get a population calibration this repository has no data for,
or the readout stops using population words and presents the number as the
within-person baseline it actually is. Recorded here with the evidence so the
choice is made deliberately.

### Gate count

`make verify` passes: **919 tests, 0 failures**. `make photos` runs 314
invariant checks over nine faces, and now covers the skin readout.

---

## 2026-08-31 — three silent detectors: two broken, one working

Follow-up to the pinned-feature finding. All three are resolved; the answers
were not the same.

### `pores` — the noise floor included the signal

`measurePores` estimated its noise as `percentile(magnitudes, 0.5)` — the
**median** band-pass magnitude over the same region the pores are in. So the
pores contributed to the estimate of the noise they were being measured
against, and the threshold rose with the signal.

Measured on the fixture, drawing more pores raised the median from 0.95 to 1.53
and the threshold from 4.74 to 7.65. The reported density ran:

| drawn pores | 0.0 | 0.3 | 0.6 | 0.9 |
| --- | --- | --- | --- | --- |
| density | 3.94 | 3.94 | 7.88 | **3.94** |

Non-monotonic, with the most porous nose scoring the same as a clear one. On
real faces `noise * 5` came out at 5.4 to 10.5 while the 96.5th percentile of
darkness was 2.7 to 7.8 — **the threshold sat above the data on seven of nine
faces**, so nothing could ever be counted.

Estimating the floor at the quarter-percentile — ordinary skin between the
pores, which is what a noise floor is meant to describe — makes the fixture
monotonic and real faces vary from 0 to 13.6. The guard still exists for its
original purpose and no longer chases what it is guarding.

The `/8` divisor was re-derived to `/24`: it had been chosen against a
measurement that never fired. The zero point is deliberately **not** taken from
the fixture, whose default grain clusters into pore-shaped blobs and reads 11.8
with no pores drawn, while four of nine real faces measure exactly zero.

`pores` moved from **9/9 clear** to 7 clear, 2 mild. It grades now.

### `vesselDensity` — a threshold above every possible input

The ridge threshold had been raised from 0.35 to 0.6, with the reasoning that
"a value this high is a genuine linear structure, not the strongest speck of
grain". Conservative in intent; unreachable in fact.

`SkinFixture` had no way to draw a linear red structure, and diffuse `redness`
is not a substitute — the detector looks for ridges and a uniform flush raises
none. So no test and no photograph had ever put a vessel in front of it. Adding
that capability settled it in one run:

| drawn vessels | 0 | 4 | 10 | 20 | 40 |
| --- | --- | --- | --- | --- | --- |
| max ridge strength | 0.006 | **0.585** | 0.487 | 0.465 | 0.465 |

Unambiguous, deliberately drawn telangiectasia peaks at 0.585. The threshold was
above every input the detector can receive; the feature was a constant zero by
construction. Real faces reach 0.429 at most.

Restored to 0.35, which separates cleanly — zero pixels on a clean fixture, 25
with four vessels drawn — and `verify-skin.sh` now proves it fires.

### `smileLines` — working correctly, and the fixture was the problem

The third suspicion was wrong, which is worth recording as clearly as the two
that were right.

`SkinFixture` could not draw a nasolabial fold either, so `smileLines` had no
behavioural test. Adding one appeared at first to show a detector barely
responding — severity 10 to 12 across the full range.

That was my fold, not the detector. `SkinRegions` places the nasolabial ellipse
at `u = ±0.46 ± 0.20`, and I had drawn from beside the nostril, mostly outside
it. Placed from the region geometry instead:

| fold depth | 0.0 | 0.3 | 0.6 | 1.0 |
| --- | --- | --- | --- | --- |
| severity | 10 | 22 | 50 | **67** |

So `smileLines` reads `clear` on nine real faces because those faces are young
adults with no visible folds. **That is the correct answer**, and it had simply
never been demonstrated.

### What the gates hold now

`make skin` is 84 checks, up from 78. Four are new and each is
negative-controlled — reverting the vessel threshold to 0.6 fails "drawn vessels
are detected at all", and reverting the pore noise estimator to the median fails
"pore density never falls as pores are added".

The added ones are absolute or multi-point, not single relative comparisons. The
old pore check —"openings raise pore visibility" — passed throughout, because
the two amounts it compared happened to straddle the one place the broken
detector rose.

`make photos` now reports **56 of 57 features varying**, with one pin left:
`landmarkConfidence`, constant because Vision reports 1.00 for every face it
locates. That is the vendor's output, not a defect, and it means the term
`SkinSigns.score` multiplies periorbital confidence by never does anything.

`make verify` passes: **919 tests, 0 failures.**

### The pattern across all three

Every existing skin test asserts a relative property between two fixture
settings. Three detectors were silent and all three survived that, because a
relative comparison is satisfied by two identical wrong answers, and because a
fixture can only exercise what it can draw.

The additions that catch this class: multi-point monotonicity rather than a
single pair, positive controls that prove a detector fires at all, and the
cross-face variation check in `make photos`. A fixture that cannot draw the
thing is indistinguishable from a detector that cannot see it — and until this
week, both were true here and neither was visible.

---

## 2026-08-31 — the orchestrator, and a confidence a quarter of which was a constant

`make photos` now runs `SkinAnalysis.analyse` — the whole orchestrated result,
not just the extractor. It is pure once the pixels are in hand, so the layer
that merges frames, applies the reliability gate, runs the model, builds a
routine and writes the headline can be exercised on a real photograph without a
vault or a camera. None of it ever had been.

### It works, and it works well

Nine faces produced nine plausible readouts: four distinct skin-type codes
(`ORPT`, `DRNT`, `ORNT`, `?RPT`), different leading signs, different routines,
and the colour-cast reliability finding firing on three indoor shots without
blocking them.

The abstain path is particularly good. One face came back `?RPT` — *"Skin type
unclear from this scan… The reading could not settle oil and moisture from this
photograph, so nothing below depends on it"* — with a primary confidence of 0.55
and a routine that leans only on the axes that did commit. That is the product
behaving exactly as its documentation says it should.

### The defect: a confidence with a floor it could not fall below

The composite was a weighted sum of four terms:

```
0.35·frameQuality + 0.25·landmarkConfidence
  + 0.25·(regionsUsed/total) + 0.15·(1 − missing/total)
```

Two of those could not fall.

`landmarkConfidence` is pinned at 1.000 by Vision on every real face, so **0.25
was contributed unconditionally**. And `SkinFrameQuality` is measured over the
whole raster rather than over the face — so greying out half a face *raised* it,
from 0.89 to 0.95, because the flat area improved the exposure and clipping
statistics.

Measured by occluding a located face from one side:

| regions used | 14 | 13 | 11 | 9 |
| --- | --- | --- | --- | --- |
| confidence | 0.94 | 0.94 | 0.91 | **0.88** |

**A reading taken with a third of the face invisible was offered at 88%
confidence.**

### The fix was already written, one level down

`SkinSigns.score` carries a long comment about precisely this, and the change it
describes was applied there and nowhere else:

> Coverage multiplies the rest rather than being one term among four, and the
> difference is not cosmetic. As a sum, the frame and landmark terms contributed
> a quarter of the total unconditionally — so a sign whose features were almost
> entirely unmeasurable still scored 0.38 and cleared the actionable floor.

The per-sign confidence was fixed. The confidence for the reading as a whole was
left as a sum. Now:

```
coverage = (regionsUsed/total) × (1 − missing/total)
look     = frameQuality × landmarkConfidence
confidence = coverage × look
```

| | full face | half occluded |
| --- | --- | --- |
| before | 0.94 – 0.97 | 0.83 – 0.90 |
| after | **0.82 – 0.91** | **0.50 – 0.63** |

Confidences fall by roughly a tenth across the board. That is the correction and
not a regression: a quarter of the old number was a constant.

### How the degradation was chosen

Two attempts failed before one worked, and both failures are informative.

**Blur** does not test this: the reliability gate checks sharpness first and
blocks a blurred frame outright with a confidence of zero, which is correct
behaviour. **Sliding the frame** does not test it either — the face simply moves
within the frame and Vision re-finds all of it, so no regions are lost.

What was needed was a frame that is *sharp but incomplete*: occlusion relative
to the **detected face box**, in neutral grey rather than black so the exposure
and clipping gates do not fire and catch it for a different reason than the one
under test.

Negative-controlled: restoring the weighted sum fails four assertions, naming
the exact frames and confidences.

### Still open, and still a product decision

The band label on each sign — CLEAR / MILD / MODERATE / MARKED — remains a
population-shaped word attached to a score documented as *"not between
people"*. Six of fourteen signs never leave one band across nine faces. That is
recorded in the entry above and is unchanged: it needs either a population
calibration this repository has no data for, or a decision to stop using
population words.

`make verify` passes: **919 tests, 0 failures.** `make photos` runs 327
invariant checks over nine faces.

---

## 2026-08-31 — frame quality was measuring the room

Follow-up to the confidence entry, which recorded an oddity without acting on
it: greying out half a face **raised** `SkinFrameQuality.confidence` from 0.89
to 0.95.

The cause is plain once stated. `measure` took its sharpness, exposure and
clipping over the **whole photograph**, background included, so none of the
three was about the thing being measured. A busy background reads as sharp
while the face is soft; a dark room drags the exposure score down although the
face is lit; and a flat grey rectangle over half a face improves the exposure
and clipping statistics outright.

A quality measure that rewards hiding the subject is measuring the wrong thing.

### The fix, and the one case that keeps the old behaviour

`measure(_:mask:)` now takes an optional skin mask. `SkinAnalysis` measures
twice on purpose: once over the whole frame, because that is the only number
available if no face turns up, and again over the skin once there is one.

The Laplacian reads its four neighbours whether or not they are inside the
mask — only the *centre* has to be — because skipping the neighbours would
measure the mask's edge rather than the skin.

### A test I wrote that was wrong, and what it taught

The obvious assertion is that occluding a face must not improve its quality
score. It fired immediately, on one frame going 0.93 to 0.99 with a third of the
face hidden.

The assertion was wrong, not the code. Greying out part of a face removes those
pixels from the **skin mask** — grey is not skin-coloured and the chrominance
gate drops it — so the measure is then taken over the skin that survived, which
may genuinely be the better-lit, sharper part. "The skin we looked at was good"
and "we looked at very little of them" are both true at once.

That is precisely why coverage has to be a separate, multiplied term rather than
folded into quality. The two answer different questions and can move in opposite
directions; only their product is fit to show anyone. On the same frame the
confidence still fell, 0.81 to 0.66, which is the assertion that was worth
keeping.

The over-strict check was removed and the reasoning written down in its place.

### Measured

| | full face | a third hidden | half hidden |
| --- | --- | --- | --- |
| quality, whole frame | 0.89 | 0.94 | 0.95 |
| quality, face only | 0.99 | 0.87 | 0.82 |
| confidence | 0.93 | 0.64 | 0.49 |

The whole-frame row rises as the subject disappears. The face-only row falls.
The confidence, which multiplies coverage by quality, falls further and faster
than either.

`make verify` passes: **919 tests, 0 failures.** `make photos` runs 327
invariant checks over nine faces.
