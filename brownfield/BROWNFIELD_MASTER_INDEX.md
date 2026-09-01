# Brownfield master index

**Programme run:** 2026-08-28. **Repo at start:** `main` @ `c1942fe`.
**Corpus:** 61 documents, ~48,000 lines, **621 catalogued candidates** (325 at programme close; +91 first-hand-verified rows on 2026-08-31, one superseding an earlier unverified row; +206 more later the same day — 113 repositories and 93 papers, see [`reports/BROWNFIELD_EXPANSION_2026-08-31.md`](reports/BROWNFIELD_EXPANSION_2026-08-31.md)).
**Method:** three workflow waves, 55 agents, two independent decompositions, six expert
personas, an adversarial verification pass, and a red team. See
[`reports/RESEARCH_PROVENANCE.md`](reports/RESEARCH_PROVENANCE.md) for how far to trust it.

---

> ### ⚠ Read [`reports/CONSUMER_REFRAME.md`](reports/CONSUMER_REFRAME.md) first
>
> An executive veto (2026-08-28) reprioritised this programme for a **B2C consumer product**
> on the Cal AI standard — low friction > directional correctness > believability > breadth >
> shipping speed > exact accuracy. It vetoes any recommendation justified mainly by absolute
> accuracy, professional consistency or publishability.
>
> **The evidence below is unchanged and still correct. The prioritisation is not.** In
> particular: the metric-scale problem serves 2.3% of demand, the repeatability study is
> harvested from production rather than run as a gate, and **the product is not blocked.**
> The reframe supersedes the prioritisation in `RECOMMENDED_STACK`, `OPEN_GAPS`, `BENCHMARKS`
> and `RED_TEAM_REVIEW` §5–6.

## The answer, in six sentences

**About 56% of the product is brownfieldable**, weighted by engineering effort
([`BROWNFIELD_LEVERAGE_MAP.md`](reports/BROWNFIELD_LEVERAGE_MAP.md) §12). The perception
primitives are essentially free and permissively licensed — segmentation 75%, statistics
85%, the measurement algebra 80%, app shell 90%. The three components that are *not* free
are the three the product is actually made of: **cross-session registration (30%),
radiometric normalisation (25%), and the target address space (15%)**. So the original
thesis was right in shape and wrong in emphasis: the expensive perception is indeed solved,
but the residual is not a research frontier we chose — it is a **schema, a study, and a
calibration discipline**, and two of those three are weeks of unglamorous work rather than
a moat. The single most-converged finding in the entire corpus is an absence: **nobody
publishes test-retest repeatability for any image-based body, face or depth method, and
neither does Canfield VISIA**, the clinical instrument this product is implicitly
benchmarked against — so the number that decides whether any of this works cannot be looked
up at any price and must be measured. That measurement is step one, not step five.

---

## Read in this order

| # | Document | Why |
| --- | --- | --- |
| 0 | [`reports/CONSUMER_REFRAME.md`](reports/CONSUMER_REFRAME.md) | **Start here.** The current prioritisation. What was vetoed, what survives the veto and on what grounds, and the concrete MVP. |
| 1 | [`reports/RED_TEAM_REVIEW.md`](reports/RED_TEAM_REVIEW.md) | **Read before the documents it reviews.** It overturns three of the four architecture-deciding calls and finds a flat contradiction between two normative documents. Reading the stack first means absorbing conclusions it retracts. |
| 2 | [`expansion/MISSING_CATEGORIES_AND_SATURATION.md`](expansion/MISSING_CATEGORIES_AND_SATURATION.md) | The adjudicating synthesis. Convergence, contradiction, saturation per capability, and the eight differentiators judged one by one. |
| 3 | [`reports/OPEN_GAPS.md`](reports/OPEN_GAPS.md) | G-0 to G-13. What is genuinely unsolved, ranked by whether it blocks. |
| 4 | [`reports/LONGITUDINAL_MEASUREMENT.md`](reports/LONGITUDINAL_MEASUREMENT.md) | The deep treatment of the thing the product stands on. |
| 5 | [`reports/RECOMMENDED_STACK.md`](reports/RECOMMENDED_STACK.md) | **A shortlist, not a decision** — see below. |
| 6 | [`reports/BROWNFIELD_LEVERAGE_MAP.md`](reports/BROWNFIELD_LEVERAGE_MAP.md) | The 56% figure, decomposed and weighted. |
| 7 | [`reports/CAPABILITY_MATRIX.md`](reports/CAPABILITY_MATRIX.md) + [`reports/SOURCE_CATALOG.json`](reports/SOURCE_CATALOG.json) | The scan-and-query layer. 621 candidates. Rows with `claims[].accessed == "2026-08-31"` are the first-hand-verified subset (297 of them) and carry a `role` field; `probes/verify-sources-2026-08-31.sh --papers` re-checks all of them against the live APIs. |
| 8 | [`reports/EXECUTIVE_SYNTHESIS.md`](reports/EXECUTIVE_SYNTHESIS.md) | The mandate's closing questions A–T, answered decisively. |

Everything else is evidence, indexed below.

---

## Status of the recommended stack: SHORTLIST, NOT DECISION

The red team's verdict is *"the right set of parts and the wrong decision to be making
yet"*, and I agree with it against the document it reviews. Specifically:

- **The mesh-vs-regression call was made on absolute accuracy** — weighted 4/100 in the
  corpus's own rubric against 18 for repeatability. The conclusion (no mesh stack in v1)
  survives on four other grounds: licence exposure, browser infeasibility, unowned
  geometry-validity, and low 3D demand. The accuracy argument leading it should be deleted.
- **The BodyM comparison is partly circular.** Its ground-truth measurements were computed
  on SMPL-topology meshes, so "reconstructing 3D to measure it is worse" is measured against
  a target produced by reconstructing 3D and measuring it. And BMnet, the recommended
  replacement, uses SMPL in its training loop — making the replacement for the SMPL-tainted
  stack SMPL-tainted itself. No document noticed this.
- **Two normative documents give opposite answers** on whether `pixelsPerCm` is persisted
  per user/device or re-derived every session, and both call it the most consequential
  decision in the product. It is unadjudicable without measurement. **Do not implement
  either until the study reports** — a year of history cannot be migrated between them.
- **The flagship example does not survive its own interface spec.** "Track this exact patch
  of my left forearm" needs a 6-DoF datum the recommended components cannot construct, works
  only if the patch happens to contain a mole (plain skin is DIS-class — no individual
  identity — and the type system correctly refuses it), and anchors skin to bone through the
  one row of the nuisance table the corpus itself calls fatal (skin displaces 4–12 mm
  relative to bone, pose-dependently). **Lead with the contralateral pair instead** — *"is my
  left calf bigger than my right?"* — which every nuisance cancels within a single frame, and
  which the stack can answer today.
- **`[our-verification]` is the only first-hand evidence class here**, and it covers
  [`licenses/VERIFIED_LICENSES.md`](licenses/VERIFIED_LICENSES.md) alone. Everything else is
  read, not run. No model was cloned, installed or executed in this programme.

---

## What is settled enough to act on

These survived the red team intact.

1. **There is nothing to buy.** [`BUILD_VS_BUY.md`](reports/BUILD_VS_BUY.md) is correct and
   correctly reasoned. Every mature commercial option is cloud-only, which is in direct
   conflict with the no-egress commitment — and that commitment strengthens under legal
   scrutiny (BIPA-class statutes trigger on *derived* geometry).
2. **The four composition primitives.** The red team could not break any of them:
   cancel the nuisance against an in-frame reference rather than estimating it; build a
   per-subject template before measuring anything; measure the change directly rather than
   differencing two measurements; gate capture quality before measuring, not after. Each was
   arrived at independently by 4–5 unrelated fields.
3. **The licence sourcing rule**, which is worth more than the audit rows it came from:
   academic *vision* labs ship restrictive licences; robotics, medical imaging and
   scientific computing ship permissive ones — and those happen to be the more repeatable
   formulations anyway.
4. **Two of eight differentiators are dead.** Question-conditioned compilation is prior art
   (VisProg, CellProfiler, constrained decoding) and the interface is wrong anyway — tapping
   beats parsing. Universality is refuted by three independent reinventions showing *the
   measurement algebra generalises; segmentation never does*. What survives is better:
   an extensible algebra over an explicitly bounded, honestly-refused target set.
5. **Personalisation buys comparability, not accuracy.** The accuracy claim is unsupported;
   the stability claim is strongly evidenced. Returns are log-linear, so enrolment should be
   modest and derived, not maximised.

---

## Corpus map

| Area | Path | Note |
| --- | --- | --- |
| Capability dossiers | `capabilities/{capture,body,face,skin,hair,hands,feet,posture,segmentation,depth,registration,statistics,compiler}/` | Wave 1. Taxonomy-organised. |
| Skin build inputs | `capabilities/skin/SKIN_ECOSYSTEM_2026.md` | Added 2026-08-31. 71 repositories and 20 papers, every row fetched from a primary API. **The finding: reading each repository's licence badge gives the wrong answer 26 times out of 71** — asking the separate weights question drops 56 GREEN to 32. Only 7 of 71 could link into the iOS binary at all. |
| Judge leverage map | `reports/JUDGE_LEVERAGE.md` | Added 2026-08-30. What to work on next in this surface, ranked with reasoning. Finding: the surface is over-built relative to what is known about it — every harness the top of the list needs is built, tested and unused. |
| Prompt as instrument | `capabilities/judge/PROMPT_AS_INSTRUMENT.md` | Added 2026-08-30. **Read before editing `JudgePrompt.swift`.** Three tiers of edit, and why several small version bumps are worse than one large one. |
| Judge bake-off protocol | `benchmarks/JUDGE_BAKEOFF_PROTOCOL.md` | Added 2026-08-30. Runnable protocol answering judge gaps 1 and 4. **NOT RUN** — no result exists. |
| Judge decision record | `decisions/JUDGE_PROVIDER_SELECTION.md` | Added 2026-08-30. Nine decisions, each with the evidence that would reverse it. |
| On-device judging | `capabilities/judge/ON_DEVICE_EVALUATION_FRAMEWORK.md` | Added 2026-08-30. Acceptance criteria for the branch `JUDGE.md` §6 holds. Names no model — the criteria are the durable part. |
| Confound taxonomy | `capabilities/judge/CONFOUND_TAXONOMY.md` | Added 2026-08-30. C1–C9, with a coverage table showing the comparability gate properly covers exactly one of them. |
| Judge dossier | `capabilities/judge/JUDGE.md` | Added 2026-08-30, after the corpus run. Covers the multimodal-LLM change adjudicator that now ships in `ios/Axis/Judge/`. **Introduces an `[implementation]` provenance tag** for claims sourced from our own shipped code, and consults no external source — every external figure is written `NOT MEASURED` rather than imported from a model card. |
| Ensemble adjudication | `capabilities/judge/ENSEMBLE_ADJUDICATION.md` | Added 2026-08-30. Asking several models and reading disagreement as signal. **The central rate is `NOT MEASURED`** — the instrument ships, no reading has been taken. Argues that agreement may only ever *lower* confidence, never raise it, and invites attack on that argument. |
| Egress and cost | `capabilities/judge/EGRESS_AND_COST.md` | Added 2026-08-30. What leaves the device, how much, and what it costs in tokens. **Explains why there is deliberately no price table** — read §5 before adding one. §6 records that the token estimate is now self-checking against what providers report.
| Measuring the judge | `capabilities/judge/MEASURING_THE_JUDGE.md` | Added 2026-08-30. Collecting a person's blinded reading and comparing it to the model. **§5 records a rule that was written, tested, and never wired in** — agreement pooled across models for months — and asks the next agent to look for the same shape elsewhere. Every rate is `NOT MEASURED`.
| Orthogonal axes | `expansion/` | Wave 2. Anatomy, primitive algebra, question space, adjacent clinical, adjacent industry, sensors, mathematical formulations, package ecosystem, failure modes, personalisation, integrated systems. |
| Expert critiques | `expansion/personas/` | Graphics, medical imaging, metrology, biomechanics, mobile ISP, privacy. Each required to search and cite, not opine. |
| Gap-fills | `expansion/gapfill/`, `patents/` | Wave 3. Targeted at the areas the saturation audit rated Low. |
| Competitors | `competitors/` | Vendor map plus a re-sweep after coverage was downgraded. |
| Licences | `licenses/` | Audit plus first-hand verification. |
| Decisions | `reports/` | The canonical documents. |
| Kill list | `rejected/REJECTED.md` | So a future agent does not re-walk a dead branch. |
| Probes | `probes/verify-licenses.sh` | Re-runnable. 24 artefacts. |
| Probes | `probes/verify-sources-2026-08-31.sh` | Re-runnable, and **negative-controlled** against planted faults. Re-checks the 71 repository rows added 2026-08-31; `--papers` also re-resolves all 20 identifiers. |

---

## The five things a fresh agent most needs to know

1. **Repeatability, not accuracy.** A stable +2 cm bias is fine. An error term that moves
   with pose, distance, lighting or ISP is fatal. Most published numbers are the wrong kind,
   and the corpus tags every claim so you can tell which you are holding.
2. **Code licence ≠ weights licence.** Depth Anything V2's repo reads Apache-2.0 while its
   Base and Large checkpoints are `cc-by-nc-4.0` — verified first-hand. Sapiens is
   CC-BY-NC. SuperGlue is non-commercial. The SMPL family restriction propagates through
   downstream checkpoints and contaminates most of the human-mesh ecosystem.
3. **The binding constraint is the schema, not the computer vision.** Target identity,
   stationarity class, and capture provenance are absent from `src/domain/types.ts`, and
   their absence makes the flagship feature literally unrepresentable. Days of work, gates
   four capability areas.
4. **Biology sets a floor no camera can beat.** Diurnal stature loss is ~18 mm. Overnight
   fluid shift moves neck circumference measurably. Measurement-site displacement of
   5–20 mm dominates reconstruction error. Time-since-waking and cycle phase are covariates
   to record, not noise to average away.
5. **Adherence is a stack input.** If the retention constant is under ~17 days the product
   cannot detect its design target at *any* measurement precision, and the correct response
   is a different measurand class — same-day paired, contralateral, event-based rather than
   trend-based — not a better estimator.

---

## Where to go next

See [`STATE.md`](STATE.md). The short version: the schema, durability and quality-gate work
is uncontested and can start immediately; the stack decision and the scale decision both
wait on one small study that nobody has ever run.
