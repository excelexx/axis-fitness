# State

**Last updated:** 2026-08-31, after the schema and question-compiler build.
**Previously:** 2026-08-31, after the measurement-surface build.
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

## 2026-08-31 (later still) — the schema landed, and the corpus became code

**What changed.** Uncontested next action 1 is built, and next actions 3, 4 and
5 with it. The "Current next actions" list at the top of this file is now
complete except for item 4's widening, which is partly done.

| Item | Status |
| --- | --- |
| Schema — target identity, stationarity, UCUM, uncertainty, provenance | **Built.** `ios/Axis/Measurand/` |
| 1. Durability — export, recovery | Built earlier today |
| 2. Capture quality gate | Built earlier today |
| 3. Contralateral pair, end to end | **Built.** `ios/Axis/Bilateral/` |
| 4. The MVP-filter questions | **Partly.** The corpus and compiler exist; 13 of 172 are answerable |
| 5. Refusal list, as redirect | **Built.** `ios/Axis/Questions/Refusal.swift` |
| 6. Duplicate-capture noise harvesting | Built earlier today |

Compositions §10.2 (in-frame negative control) and §10.3 (enrolment noise floor)
are also built, and §10.7 (difference magnification) with the control gate its
risk note demands.

**The corpus is now executable.** All 172 rows of
`expansion/QUESTION_SPACE_STRESS_TEST.md` §3 are generated into
`ios/Axis/Questions/QuestionCorpus.swift` — generated, not retyped, so a row
there and a row here cannot drift. `make report` derives what the product can
answer from that corpus and from which primitives exist:

```
13 of 172 questions answerable today; 97 in scope; 56 will never be answered.

Missing primitives, by how many questions they block:
  P2  outline shape                 37
  P3  angles and proportions        33
  P1  finding the same patch again  32
  P13 change over time              16
```

**That table is the roadmap, and it disagrees with intuition.** P2 — silhouette
extraction and shape descriptors — blocks more questions than anything else and
is not glamorous. P1, finding the same patch again, is what
`capabilities/registration/` is about and is third. Nothing in the skin surface
appears, because the skin primitives are the five that already exist.

**Four findings worth carrying forward.**

**A `PER` target does not imply an individual feature.** The schema first
demanded a tracking identifier on every persistent target, and three corpus rows
broke it: "has my nose gotten smaller", "is my canthal tilt positive", "has my
midface gotten longer". PER means the *target* is stable — the anatomy persists
— not that there is a lesion to follow. The distinction matters because the
registration strategy differs and because a tracked feature must never merge its
history with its site's.

**A scale-free question does not measure a length; it measures a ratio of
lengths.** `SF` is not a note about units, it changes the shape of the record.
The schema rejected "bilateral arm girth" expressed as a ratio, and the
measurand was wrong rather than the unit.

**Reading a repository's licence badge, and reading a measurement's side, fail
the same way.** Both are *consistently* wrong rather than randomly wrong, which
reads as a finding. `BilateralComparison` named the image's side rather than the
person's on every selfie, and no unit-level check caught it — it took wiring the
real extractor to the real region map. Anything with a mirror in it deserves an
end-to-end test.

**The corpus's own safety axis earns its place.** It notes that `safe` is "a
new axis, absent from every capability taxonomy", and building against it makes
the point concrete: nearly everyone is measurably asymmetric, so a product that
reports every asymmetry it can measure tells almost every user their face is
lopsided. True, useless, and harmful. `BilateralComparison.shouldSurface` can
withhold a successful measurement, which is a thing no accuracy metric would
ever suggest building.

**Still NOT MEASURED, and unchanged.** Every threshold in
`QualityThresholds.swift` is calibrated against a synthetic fixture rather than
photographs. `QualityCalibration` would break that circularity and has taken no
reading. The five judge instruments listed above still have none. The
repeatability study has not been run — though `EnrolmentNoiseFloor` now means a
person's own noise floor no longer waits on it.

**Next agent: the highest-value work is still a reading, not a feature.**
After that, `make report` says P2.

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

## 2026-08-31 (final) — where the readings will live

`ios/Axis/Record/` closes the last gap in the loop. Everything upstream was
producing values that vanished: `PlanRunner` built observations and returned
them, `EnrolmentNoiseFloor` computed a noise floor and handed it back,
`ChangepointDetector` needed a control series nobody was keeping.

**The rule worth carrying forward is where it lives, not what it does.** A
series may only be built from readings since the most recent instrument change,
because comparing across one reports an OS update as a change in the person.
That rule is applied *inside* `MeasurementStore.series(for:)` rather than
offered beside it, because this file's own record of `JudgeAgreement.partitioned`
is what happens otherwise — documented, tested, called by nothing, and every
screen pooled anyway.

The unsegmented history is still reachable, under a name a caller cannot pick up
by accident.

**And the module boundary was found by the compiler.** `MeasurementStore` began
in `Measurand/` and did not build there, because a schema must not depend on the
things written against it. `Record/` is the one module that may depend on
everything and that nothing may depend on in turn. That is a better outcome than
a review comment: the layering is now enforced rather than agreed.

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

## 2026-08-31 (last) — 113 repositories and 93 papers, all resolved by API

**What changed.** 206 rows were added to `reports/SOURCE_CATALOG.json`, taking
it from 415 to 621. The synthesis is
[`reports/BROWNFIELD_EXPANSION_2026-08-31.md`](reports/BROWNFIELD_EXPANSION_2026-08-31.md);
this entry records only what a later agent needs to know before trusting it.

**How it was verified.** Every repository was fetched from the GitHub REST API,
so the SPDX licence, last-push date and archived flag on each row are what the
API returned rather than what a README claimed. Six slugs turned out to have
been renamed and the rows record where they now resolve. Every citation was
resolved through PubMed E-utilities, Crossref or the arXiv API; four first-pass
lookups came back as the wrong paper — BlazeFace, ZoeDepth, BRISQUE and SSIM
each matched a same-titled or citing work — and were re-queried until the
identifier matched the intended paper. `probes/verify-sources-2026-08-31.sh
--papers` now passes on all 297 rows carrying this date.

**What is NOT in these rows, and must not be inferred from them.**

- **No full text was read.** Every literature row says so in `repeatability`.
  There is not one extracted accuracy, ICC or agreement figure from this pass.
  The rows are a reading list with provenance. Treating them as evidence is
  exactly the error this workspace exists to prevent.
- **Licences were machine-read.** 27 rows are YELLOW because GitHub could not
  classify the LICENSE file — that is "unclassified", not "unlicensed".
- **Weights terms were not re-read.** 12 rows are RED for research-only model
  licences on `[inference]`, from general knowledge of those projects, not from
  reading their terms on this pass.

**The one finding that should change what gets built.** `SkinFeatureExtractor`'s
erythema index is invariant to a global exposure change and **not** to a
channel-wise one, and channel-wise rescaling is what automatic white balance
does between two captures on the same phone in the same room. Nothing in the
app estimates or records the illuminant. `mahmoudnafifi/WB_color_augmenter` is
the cheapest way to find out how bad this is: it generates realistic
white-balance errors, so it turns the question into a perturbation test of the
kind `VerifyAgainstPhotographs` already runs for exposure, and it produces a
number rather than an opinion. `WB_sRGB` and `CIE_XYZ_NET` are the corrections
if the number is bad.

**Still NOT MEASURED, and now written down.** Our erythema index is an optical
measurement through skin. Four pulse-oximetry rows (PMIDs 36370242, 41045137,
42025790, 42664382) are catalogued because they are the cleanest demonstration
that such measurements carry a pigmentation-dependent bias. We have never
checked whether ours does, and we have no corpus that would let us.

**A defect fixed in the corpus tooling.** The source verifier reported a
transient Crossref HTTP 429 as `did not resolve`, indistinguishable in its
output from a dead DOI; a full literature run reliably trips Crossref's burst
limit, so six rows failed and a re-run silently cleared them. It now retries
only on 429, with backoff, and resolves `pmid:` identifiers, which two rows
need because older journal articles often carry no DOI.

### The same day, doubled — and the matrix defect it surfaced

The repository sweep was doubled on request: **250 repositories and 112 papers**
in total, taking `SOURCE_CATALOG.json` from 415 rows to 777. The second sweep
searched the *app* rather than the measurement pipeline — identity and keychain,
the vault and its export formats, judge transport and model clients, the SwiftUI
surface, accessibility, testing, health data, the build toolchain, and
presentation-attack detection. Same discipline: every row resolved by API, no
performance numbers, twenty candidates dropped for carrying no migratable
algorithm, and BlazeFace left out entirely because two lookups returned a citing
work rather than the paper.

Three findings a pipeline-shaped search would have missed:

- `ultralytics/yolov5` is **AGPL-3.0 and ships a Core ML export**. Easy to adopt
  by accident, and the licence comes with it.
- `getsentry/sentry-cocoa` and `PostHog/posthog-ios` are permissively licensed
  and can capture a screenshot or view hierarchy. On this app that is not a
  configuration detail, it is the whole of `SECURITY.md`. Both are
  `HOLD-legal-review`.
- Google's Swift generative-AI SDK is now
  `google-gemini/deprecated-generative-ai-swift`, **archived** — evidence for
  `docs/JUDGE.md`'s hand-written adapters.

**The documentation defect.** `CAPABILITY_MATRIX.md` opened by calling
`SOURCE_CATALOG.json` a companion holding the "same rows". It was not true and
had not been since the matrix was written: 399 curated rows fixed at 2026-08-28
against a catalogue that grew 453 rows past it. The curated sections have
judgement in them and are not regenerable, so they were not regenerated. The
part that *can* be mechanical now is: **§19 is generated** by
`probes/generate_matrix_appendix.py`, and `probes/check-matrix-appendix.sh`
regenerates and diffs it, negative-controlled in both directions — a hand-edit
inside the block fails, and a row added to the catalogue without reaching the
matrix fails. Same fix the refusal list got the same day, for the same reason.

Reading the matrix also surfaced that sections 12, and parts of 1 and 10,
evaluate browser/WASM/npm options for the web app archived at `web-final`. Per
`CLAUDE.md`'s fix-or-flag rule the rows are kept — the colour science and EXIF
provenance reasoning is still good — and the header now says plainly that no
browser or npm row describes a shipping dependency.

`make corpus` runs both probes. It is deliberately **not** in `make verify`:
both talk to the network, and an API being down is not a reason to block a build.

## 2026-09-01 — the noise floor became measurable

`STATE.md` has said since its first entry that the highest-value work left is to
take a real reading, and that two of the three instruments "need only ordinary
use over a fortnight". They never got one. Every measurand still carries
`hasGroundedNoiseModel == false`.

The obstacle was never neglect. A noise floor has to come from repeat captures
of an unchanged person, and a repeat *photograph* — matched light, matched
distance, matched expression — is a lot to ask often enough to accumulate pairs.
`NoiseHarvest` asks rarely and politely for exactly that reason, and rarely times
a small number is a smaller number.

`Axis/Depth/DepthEnrolment.swift` changes the arithmetic rather than the policy.
Three TrueDepth scans is a forty-second interaction, clothed, in whatever light
is there, and the spread between them is the instrument's own error with the
person held constant. Two captures of an unchanged face differ by measurement
error alone: if a single capture has SD σ, their difference has SD σ√2, so σ is
the observed difference over √2 and the smallest detectable change at 95% is
1.96 times the observed difference — Weir, doi:10.1519/15184.1, a row this
corpus gained on 2026-08-31 and is now using.

**Verified by injection.** A known per-axis noise of 0.2 mm is recovered to
within 15%, three times the noise gives roughly three times the floor, and three
identical captures give a floor of essentially zero rather than an invented one.
`make depth` runs 98 checks in about two seconds.

**What it does NOT establish, and this is the whole caveat.** It is a
*within-session* floor. Across forty seconds the light, the room, the distance
and the hour are all held constant; across a month none of them are, and the
true floor is larger by a factor nobody has measured.
`EnrolmentNoiseFloor.betweenDayInflation` names that factor and is an
assumption. So `DepthValidation` still refuses `establishedChange` **even when
handed one of these estimates**, and a test asserts it stays refused. The
cross-day number remains `NOT MEASURED`, and it is still the number this product
most needs.

**A schema limitation found on the way.** `PlanRunner.noiseKey` is
`property.anatomy.laterality`, which cannot distinguish two whole-face midline
lengths. Surface repeatability and symmetry repeatability are both exactly that,
so only the surface floor is persisted; symmetry's is measured and shown but not
stored, because the second one written would silently overwrite the first.
Widening the key is a change to a shared function and was not made as a side
effect of a depth feature.
