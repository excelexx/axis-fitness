# Human factors, adherence economics, and safety — the gap-fill pass

**Status:** targeted fill of the three areas `MISSING_CATEGORIES_AND_SATURATION.md` §4
rated **Low** and named as the remaining research risk: readout human factors (§5.6 of
that document), adherence & data-quantity economics (§5.2), and safety/reactivity
(§5.3, §4 row "NEW — safety & measurement reactivity"). Read that document first; this
one does not repeat its findings, it deepens them and adds the concrete design rules it
asked for but did not derive. Accessed dates below are 2026-08-28 unless stated
otherwise.

**Method note.** `WebSearch` and `WebFetch` were both available this pass (the prior
pass's session had exhausted its search budget; this is why this document can go
further on exactly the three areas that pass flagged as cheapest-and-most-skipped).
PMC and Nature both cookie-walled several primary sources — the same failure mode
§5.10 of the prior document documented — so several numbers below are sourced from
search-result summaries rather than the primary abstract/full text and are tagged
`[secondary, unverified against primary text]` accordingly. Where a fetch of the
primary abstract succeeded, it is tagged `[paper]`.

**Grounding.** Before writing recommendations, the actual `src/` was read, not
inferred:
- `src/screens/Readout.tsx` and `src/domain/readout.ts` are the shipped readout. They
  already implement the prior pass's "no baseline of one" invariant
  (`MINIMUM_SCANS_FOR_TREND = 3`, `readout.ts:16`) — good, this is not a gap. But past
  that gate, the headline sentence is an unqualified point statement
  (`"${label} is down/up X a week over the last three weeks"`, `readout.ts:59-63`) and,
  when a goal target exists, a **point-estimate time-to-target projection**
  (`readout.ts:65-72`: `weeks = (target.value - current) / slope`) with no interval, no
  significance gate, and no mention of the confidence figure shown elsewhere on the
  same screen. `Readout.tsx:104` renders `view.deltaFormatted` — a bare signed number —
  next to a metric value, with no propagated uncertainty. This is the literal shape the
  literature in §1 below identifies as the biasing pattern, not a hypothetical risk.
- `src/screens/Gate.tsx` is a passphrase/vault screen, not a safety gate. `grep -rn
  "refuse\|decline\|BDD\|disorder\|screen" src/screens/*.tsx src/goals/*.ts` returns
  zero hits. There is currently no screening, refusal, or rate-limiting surface
  anywhere in the app. This confirms the prior pass's "Low" rating was not
  conservative — the surface is empty, not merely thin.

---

## 1. Uncertainty communication — literature and concrete readout rules

The prior pass established the core citations (Kale/Kay/Hullman on HOPs and biasing
means, arXiv:2007.14516; Oral et al., arXiv:2312.12921; NetHOPs, arXiv:2108.09870) and
the finding that leading with a point estimate is not a taste choice but a documented
bias. This section adds the risk-communication literature proper (which that pass did
not reach), the general-population numeracy floor the design has to work above, and
turns both into rules that name specific lines in `readout.ts`/`Readout.tsx`.

### 1.1 What the risk-communication field has established

- **Winton Centre for Risk and Evidence Communication** (Cambridge, active 2016–2023
  under David Spiegelhalter). `[independent/paper, wintoncentre.maths.cam.ac.uk,
  accessed 2026-08-28]` Ran controlled experiments on how presentation of uncertainty
  affects trust and decision quality, distinguishing **quantifiable risk** (well
  served by expected-frequency formats) from **deep/structural uncertainty about the
  estimate itself** (needs explicit verbal + numerical + graphical framing or it reads
  as false precision). The distinction matters directly for us: our detection-limit
  problem is the second kind — we are not uncertain about a known distribution, we are
  frequently uncertain about whether we have enough data to have an estimate at all —
  and the field explicitly warns against dressing that up in the vocabulary of the
  first kind (a percentage, a slope) without saying so.
- **IPDAS Collaboration** (International Patient Decision Aid Standards), most recent
  Evidence Update 2.0, 2021, *Medical Decision Making* / PMC8474333.
  `[paper, pubmed.ncbi.nlm.nih.gov/34416841, accessed 2026-08-28]` Standing
  recommendations for presenting probabilities in decision aids: use **event rates
  over a defined time period with a consistent denominator**, present **absolute risk
  before/instead of relative risk**, use **numbers not verbal-only quantifiers**
  ("likely", "common"), and pair numeric with graphic (icon array/bar) formats. IPDAS
  is written for clinical shared decision-making, not consumer trend-reading, but the
  compile target is the same task: a lay person must act on an uncertain number. The
  absolute-vs-relative rule is directly actionable: our target-reach projection (below)
  is exactly a relative-framing hazard if ever phrased as "% faster."
- **The cone-of-uncertainty literature** — the best-studied uncertainty display that
  fails in the wild. Broad, Leiserowitz, Weinkle & Steketee's field study of the 2004
  Florida hurricane season `[paper, climatecommunication.yale.edu, accessed
  2026-08-28]` and Boone, Gunalp & Hegarty (2018, *J. Experimental Psychology:
  Applied*) `[paper, cited via APA summary and NOAA/AOML bibliography, accessed
  2026-08-28]` document two specific, named misreadings: the **size misconception**
  (the band's width read as the event's physical size/strength, not as positional
  uncertainty) and the **containment effect** (everything outside the drawn boundary
  read as "safe," everything inside read as "will happen there") — even though the
  cone is only calibrated to enclose the storm's *center* roughly two-thirds of the
  time. NOAA has been iterating the graphic since; a 2024 redesign adds explicit
  watch/warning overlays because the boundary-as-safety-line reading persisted for two
  decades of otherwise-well-communicated forecasts `[independent, news.miami.edu,
  accessed 2026-08-28]`. **The transferable lesson for us is specific, not generic**:
  any hard visual boundary we draw (a confidence band edge, a "detected" threshold
  line) will be read by a meaningful fraction of users as a containment boundary —
  inside is real, outside is safe — regardless of what the boundary is actually
  calibrated to mean. A band's *edge* is the least safe place to put meaning.
- **Icon arrays / frequency framing.** Theoretically well-motivated (natural
  frequencies reduce denominator neglect, help low-numeracy readers) and shown to
  improve risk-*estimation* accuracy in several trials, e.g. combined icon array + bar
  chart in familial breast-cancer counselling `[paper, BMC Med Inform Decis Mak
  2013;13:55, accessed 2026-08-28]`. But two caveats the prior pass didn't carry: (a)
  a recent review states plainly there is "surprisingly little" evidence icon arrays
  improve *decisions* as opposed to *estimates* `[independent, cambridge.org/core
  summary of Blase et al. and related JDM work, accessed 2026-08-28]`; (b) icon arrays
  are **not effective at buffering motivated reasoning / undue optimism**
  `[independent, same source]`. This is the sharpest caveat for an appearance-tracking
  product specifically: our users have a directional stake in the outcome, which is
  exactly the condition under which icon arrays are documented to fail at their one
  job. An icon array is necessary (numeracy floor, below) but must not be treated as
  sufcient protection against wishful misreading.
- **Error-bar / confidence-interval misinterpretation, even among scientists.** Belia,
  Fidler, Williams & Cumming (2005), *Psychological Methods*, n=473 researchers in
  psychology, behavioural neuroscience and medicine. `[paper,
  sci.utah.edu/~kpotter/Library/Papers/belia:2005, accessed 2026-08-28]` Most
  respondents could not correctly judge significance from overlapping error bars;
  critically, **a 95% CI captures the true value in a replication on average 83.4% of
  the time**, yet most respondents believed it would be 95% — i.e., the modal
  misunderstanding of a CI *overstates* its own reliability, in the direction that
  favours false confidence. If domain scientists routinely over-trust an error bar,
  a lay user reading a slimmer band as "device is very sure" is the expected, not the
  edge-case, outcome. **Do not ship a bare error bar as the sole uncertainty display.**
- **Numeracy and graph literacy in the general population** — the floor every display
  above is designed against. `[paper/independent, synthesised from PMC4041683 and
  PMC11129894, accessed 2026-08-28]` In US-population studies, roughly **29% of US
  adults score in the lowest numeracy tiers** and **roughly 40% have inadequate graph
  literacy**; about a third of the population in both the US and Germany is
  low on *both* simultaneously. Even clinicians are not exempt: 71.6% of general
  practitioners in one study "greatly overestimated" the true predictive value of a
  screening test `[paper, PMC7362657, accessed 2026-08-28]`. Design implication:
  whatever the primary display is, the product cannot assume the reader can parse a
  percentage, let alone a slope-with-CI, without a redundant plain-language sentence.
- **Weather "percent chance of rain."** The single most consumed uncertainty number in
  daily life is also chronically misread: NWS itself calls probability-of-precipitation
  "one of the most misunderstood elements of a weather forecast"
  `[independent, foxweather.com / slashgear.com summaries, accessed 2026-08-28]`, and
  research finds users "do not interpret the percentage... the way it was intended" —
  yet the same research finds **users prefer numeric PoP over verbal-only forecasts and
  trust it more**, even while misunderstanding its exact definition
  `[independent, rmets.onlinelibrary.wiley.com/doi/10.1002/met.2205, accessed
  2026-08-28]`. The actionable reading: a number that is imperfectly understood but
  trusted and directionally correct beats a "more accurate" formulation nobody reads.
  This argues for keeping a single headline number (we already have one, the
  confidence percentage in `Readout.tsx:75`) rather than replacing it with a
  technically purer but less legible display — the fix is in what that number is
  computed from and what accompanies it, not in removing it.
- **Hypothetical outcome plots (HOPs).** Confirmed again this pass: Kale, Nguyen, Kay
  & Hullman (2018) found HOPs "help untrained observers judge trends in ambiguous
  data" `[paper, cited in Padilla/Kay/Hullman uncertainty-visualization survey,
  accessed 2026-08-28]`, and static interval displays (including plain 95% CIs) "can
  lead to errors and biases" by comparison `[paper, same survey]`. This corroborates
  rather than supersedes the prior pass's citations; nothing here changes the prior
  verdict that HOPs/quantile dotplots outperform bare error bars for exactly our task
  (is this noisy line actually trending).

### 1.2 What this means for `readout.ts` / `Readout.tsx`, specifically

| # | Rule | Why (cite) | Where it bites in the current code |
|---|---|---|---|
| 1 | Never render a slope or delta without a paired plain-language confidence qualifier drawn from the same computation that produces `confidence`/significance — not a decorative word. | Belia 2005 (bare intervals misread); Winton Centre (deep vs quantifiable uncertainty must be marked as such) | `readout.ts:59-63` states `"X is down 0.4 cm a week"` as fact; `Readout.tsx:104` renders `view.deltaFormatted` unqualified next to the value. |
| 2 | Delete or gate the point-estimate "you'll reach target in ~N weeks" sentence until an interval is available. If it must ship before the CI machinery exists, render it as a **range** (e.g. "in 4 to 11 weeks, if this pace holds") never a single number, and never as a percentage/relative claim. | Kale/Kay/Hullman: adding a mean to an uncertainty display biases judgment even when the mean is technically correct; IPDAS: absolute over relative framing | `readout.ts:65-72`, the `weeks = (target.value - current) / slope` line — a single float projected from one OLS slope with no propagated variance. |
| 3 | Treat the confidence-band **edge** as the least meaningful pixel on the screen. Never let "detected" vs "not detected" hinge on a single visual boundary the user can eyeball as in/out; pair any boundary with the word "roughly" and a repeated (not one-time-onboarding) explanation of what's inside vs outside it. | Cone-of-uncertainty containment effect: the same misreading recurs for two decades despite good graphic design, because the misreading is about boundaries generically, not this boundary. | No band exists yet in `Readout.tsx` — this is a rule for whoever builds one next, before it ships with the same shape as a hurricane cone. |
| 4 | Default uncertainty display = a static quantile/gradient band on the trend line (cheap, no animation budget, works offline in a PWA), not a bare CI whisker. Offer an *opt-in* animated HOP ("wiggle it") behind an explicit affordance for the subset of users who want the stronger read — do not force animation on every visit (battery/accessibility cost on a PWA that already competes with Safari's 7-day storage eviction clock, per the prior pass §5.1). | HOPs outperform static CIs, but forced animation is a friction/accessibility cost the corpus's own capture-friction principle argues against paying by default. | Net-new; there's no trend chart in `Readout.tsx` yet, only the per-metric row. |
| 5 | Use a numeric headline (keep the `confidence` percentage at `Readout.tsx:75`) — do not replace it with a purely verbal ("fairly confident") or purely graphical display. Add a redundant one-sentence plain-language gloss next to it for the ~29–40% of users with low numeracy/graph literacy, worded as a frequency ("in about 4 of 5 similar cases like this one, this pattern holds"), not a bare percentage. | Weather-PoP evidence: trusted and used despite imperfect comprehension, i.e. don't remove the number; numeracy-floor evidence: a lay redundant sentence is required for a third-plus of users. | `Readout.tsx:74-77`, the `confidenceValue`/`confidenceLabel` block — currently a bare `Math.round(lastScan.confidence * 100)}%` with a two-word label and nothing else. |
| 6 | When in the `MINIMUM_SCANS_FOR_TREND` gated state, do not just count down days remaining (`readout.ts:31-35`: `"${remaining} more days"`) — show *progress toward the number itself*, and frame it as accrual, never as absence. See §2.5 below for why this is also the highest-leverage retention lever, not just a wording nicety. | Cone-of-uncertainty "explain the boundary repeatedly, not once" principle, applied to the detection threshold rather than a spatial one; corroborated by the adherence literature in §2 that frames "not yet" as the majority-case user experience, not an edge case. | `readout.ts:28-35`. |
| 7 | Never phrase a projection or a "still improving" verdict as a percentage of a baseline ("30% faster") when an absolute unit (cm/week, days-to-target) is available. | IPDAS: absolute risk over relative risk, for the same reason relative-risk framing misleads in medicine — the reader cannot recover the denominator. | Applies to any future feature computing rate-of-change ratios; not currently violated, note it before someone adds a "% progress" bar for engagement reasons (a very likely growth-team request, see §2's retention pressure). |

### 1.3 Verdict on the readout claim

Item 4 in the prior pass's differentiator table ("per-measurement uncertainty
estimation") was rated **survives, strongest evidential support**. This section does
not change that verdict, but narrows it: the current shipped implementation does not
yet embody it. The gap between "the statistics framework says do this" and "the
screen the user actually sees does something else" is exactly the metrology persona's
warning quoted in the prior pass's closing section — a correct paragraph in a dossier,
absent from `src/`. Rules 1 and 2 above are the two cheapest, highest-value fixes
(no new UI, just change what the sentence says) and should ship before any new chart
work.

---

## 2. Adherence decay — how many observations the product actually gets, with numbers

The prior pass established the clinical upper bound (JMIR heart-failure scoping
review, median 78% adherence, 13/20 series declining) and correctly flagged it as an
upper bound, not a comparable, for a non-disease consumer product. This section
supplies the lower and middle bounds that pass didn't have time to fetch, and does the
arithmetic against the product's own D-study table.

### 2.1 The retention curves, worst case to best case

| Population / analogue | Metric | Number | Tag | Source |
|---|---|---|---|---|
| **Unguided remote digital-health smartphone studies** (8 studies, >100,000 participants, ResearchKit-era, no clinician contact, self-directed) | Median participant retention | **5.5 days median across studies; per-study medians range 2–26 days** | `[paper, abstract fetched directly]` for the effect-size findings; the specific 5.5-day/2–26-day figures are `[secondary, via search-result summary of the same paper, primary full text cookie-walled — same failure mode as the prior pass's PMC fetches]` | Pratap A, Chaibub Neto E, et al. *Indicators of retention in remote digital health studies: a cross-study evaluation of 100,000 participants*, npj Digital Medicine 2020; also arXiv:1910.01165 (abstract fetched 2026-08-28, confirms study scale and 4 retention-boosting factors: clinician referral +40 days, compensation +22 days, having the studied condition +7 days, older age +4 days — all `[paper]` from the fetched abstract) |
| MyHeart Counts (ResearchKit cardiovascular study) | Mean engagement | **4.1 days** | `[secondary, via search summary, accessed 2026-08-28]` | cited within the Pratap et al. literature and JMIR 2022 e35120 review |
| Asthma Mobile Health Study (ResearchKit) | Retention to 6-month milestone | **175 of 7,593 enrolled (≈2.3%)** completed the 6-month survey; median retention **12 days** | `[secondary, via search summary of Nielsen et al., Sci Data 2018, accessed 2026-08-28]` | same review chain |
| Fitness/wellness apps, industry average | Day-30 retention | **3–4%** average; **~25%** for the best-in-class quartile | `[independent, industry benchmarking blogs (Plotline, Sahha), not peer-reviewed — treat as directional only]`, accessed 2026-08-28 | plotline.so, sahha.ai |
| Mental-health apps (unguided) | Day-15 / day-30 retention | **3.9% / 3.3% median** | `[independent, industry usage-analytics summary, accessed 2026-08-28]` | cited in search results, original source a mobile-analytics vendor study; not independently verified this pass |
| Calorie/food-diary apps (MyFitnessPal-class) | Retention | **~43% at 1 month, ~14% at 6 months** (industry averages) | `[independent, nutrola.app retention-benchmark blog, accessed 2026-08-28 — a commercial blog, not a study; treat as directional]` | nutrola.app |
| Food-diary self-monitoring generally | Early attrition | **50–70% quit within the first month; only 20–30% still logging at 3 months** | `[independent, secondary summary, primary citation not identified/verified this pass]` — flagged low-confidence, consistent with numbers above but could not be traced to a specific study | search-result synthesis, accessed 2026-08-28 |
| Smartphone app vs. website vs. paper diary, 6-month weight-loss RCT | Retention / mean days recorded | **93% (app) vs 55% (website) vs 53% (paper); 92 vs 35 vs 29 mean days of recording** | `[paper, JMIR 2013;15(4):e32, title confirmed via search — full text cookie-walled on both jmir.org and PMC, numbers not independently re-verified against primary text this pass]` | jmir.org/2013/4/e32 |
| Wearable activity trackers | Abandonment | **~1/3 of owners abandon within a few months; ~50% of US adults who ever owned a tracker no longer use one** | `[independent, review synthesis, accessed 2026-08-28]` | sciencedirect.com/science/article/abs/pii/S0747563219303127 (Attig & Franke review) |
| Heart-failure eHealth adherence (clinical, disease-motivated) — **already in prior pass, restated for the table's completeness** | % days used | **median 78%, IQR 61–86%; 13/20 series declining over time** | `[paper]` | Gingele et al., JMIR mHealth uHealth 2025, PMID 40577640 |
| Melanoma survivors, monthly total-skin-self-exam with tablet-based support (motivated by cancer risk, closest *photograph-your-own-body* analogue) | Adherence trajectory | 12-month longitudinal study exists; found adherence trajectories differ by baseline demographic/cognitive/emotional factors — **specific % figures not retrieved this pass** | `UNVERIFIED — study located, numeric adherence rate not extracted` | ncbi.nlm.nih.gov/pmc/articles/PMC9438032 (ASICA intervention), accessed 2026-08-28 |

**Reading the spread.** The range is enormous — 2 days to 180+ days of median
engagement — and it is enormous *for a reason the corpus can name*: retention scales
with external motivation the product doesn't have. Clinician referral alone is worth
+40 days; having the disease the app tracks is worth +7 days; being paid is worth +22
days `[paper, Pratap et al., abstract]`. Axis has none of these levers by design —
it's a self-directed consumer product with no clinician, no diagnosed condition
requirement, and (per the on-device, no-egress architecture) no natural mechanism for
compensation or social accountability either. **The correct reference class for Axis
is the unguided end of this table** (Pratap et al.'s 5.5-day median, the 3–4%
fitness-app day-30 average), not the clinical end, and definitely not the motivated
melanoma-survivor end — cancer risk is not a comparable motivator for a waist
circumference or under-eye-darkness trend.

### 2.2 The arithmetic against the D-study table the corpus already has

`capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md` §3.2.2 already computes, for
waist circumference at a tight-protocol σ = 0.8 cm and a plausible 1 cm/month true
change, 80% power at α = 0.05:

- **Daily cadence:** n = 39 captures, 38 calendar days to significance.
- **Weekly cadence:** n = 11 captures, 70 calendar days to significance.

Overlaying the retention table:

| Regime | Retention model | Still active at day 38 (daily protocol's finish line) | Still active at day 70 (weekly protocol's finish line) |
|---|---|---|---|
| Unguided, worst case | Pratap et al. median 5.5 days | Median user is already gone by day 6; day-38 survivors are a small right tail | Smaller still |
| Unguided, better case | Fitness-app 3–4% day-30 average | Roughly the 3–4% day-30 cohort, decaying further | A fraction of that 3–4% |
| Best consumer-app quartile | ~25% day-30 retention | Interpolating downward from 25%, plausibly high single digits to low teens by day 38 | Lower again by day 70 |
| Motivated logging tool (MyFitnessPal-class) | 43% at 1 month, 14% at 6 months | Between 14% and 43%, closer to the 1-month figure since day 38 ≈ 1 month | Between 14% and 43%, closer to 14% since day 70 ≈ month 2–3 |
| Clinical, disease-motivated (not our comparable, shown for contrast) | 78% median days-used | The great majority | The great majority, with 13/20 studies' declining trend already discounted into that median |

The multiplication of "% still active" × "did they capture enough of those active
days" is not something this pass can run without real usage data — it needs Axis's
own week-one cohort, not a literature number, and that is the single most important
number the team can generate for itself, cheaply, in week one of a beta (`[inference]`
— this specific combined estimate has not been run by anyone, on this product, and
cannot be reliably fabricated from other apps' curves). But the qualitative conclusion
is not in doubt at either end of the range: **under the unguided reference class,
which is the honest comparable, most users will not still be active at day 38, let
alone day 70.** Under the motivated-logging-tool reference class (still optimistic —
Axis asks for a photograph, not a barcode scan, which is categorically higher friction
than food logging, so even MyFitnessPal's curve is likely an upper bound on Axis), a
minority reach day 38 and a smaller minority reach day 70.

**This is the answer to the question the brief asked for explicitly.** No, realistic
adherence does not reliably satisfy the tight-protocol detection-limit requirement at
either cadence, under the reference class that actually applies to this product. Two
consequences follow, not one:

1. **Daily beats weekly on the metric that matters, which is calendar days to
   detection, not because daily is less painful (it plainly is not) but because it
   reaches its finish line 32 days sooner** — and those 32 days sit in exactly the
   region where every curve in §2.1 is steepest. A cadence choice that trades "fewer
   total actions" for "more calendar days exposed to the steep part of the attrition
   curve" is the wrong trade, on these numbers. This inverts a plausible-sounding
   design instinct (reduce friction, go weekly) and the corpus should say so plainly:
   **weekly cadence is not obviously the friction-reducing choice once attrition is
   priced in — it can be the choice that guarantees the trend is never reached.**
2. **But the product cannot be designed around "daily forever" either**, because daily
   asks for 39 total captures against retention curves whose median is measured in
   single-digit days. The honest resolution is neither extreme; it's §2.4 below.

### 2.3 Habit-formation and design-lever evidence

- **Reminders vs. event-based cues.** A systematic review of digital behaviour-change
  interventions for habit formation found that **relying on reminders supported
  repetition but actively hindered the development of automaticity**, whereas
  **event-based cues** (tied to an existing routine — brushing teeth, first coffee —
  rather than a clock time) led to more automatic behaviour
  `[paper, ScienceDirect/systematic review synthesis, accessed 2026-08-28]`. Direct
  implication: a push notification at a fixed hour is the weaker mechanism; anchoring
  the capture prompt to an existing daily ritual is the stronger one, and it is also
  the lower-engineering-cost option (no server-side scheduling needed beyond what a
  local reminder already requires).
- **Implementation intentions.** Gollwitzer's classic finding — specifying *when,
  where, and how* nearly doubles follow-through versus a vague intention
  `[paper, well-established, cited via multiple secondary syntheses, accessed
  2026-08-28]` — is directly actionable at onboarding: ask the user to name their
  capture ritual explicitly ("after I brush my teeth, in the bathroom, phone
  propped against the mirror") rather than just setting a reminder time.
- **Streaks and loss aversion.** Streak mechanics work because the loss of a streak is
  a stronger motivator than the gain of extending one `[independent, UX-literature
  synthesis, accessed 2026-08-28]` — but see §3.4: for an appearance-quantification
  product specifically, "the psychological discomfort of a broken streak" is not a
  neutral engagement lever, it is a designed-in daily low-grade aversive stimulus tied
  to looking at one's own body, and the RCT evidence in §3.2 says the closely related
  behaviour (daily self-weighing) already produces measurable negative affect in a
  named subgroup without any streak mechanic added on top. **Recommend against a
  visible loss-framed streak counter for this specific product category**, even though
  it is a generically effective retention lever elsewhere — this is a case where a
  proven engagement mechanism and the safety evidence in §3 point in opposite
  directions, and safety should win. State this as a direct trade-off, not a silent
  omission.
- **Logging speed.** "Under five seconds" is repeatedly cited as the threshold above
  which logging retention drops sharply in food-diary contexts `[independent,
  secondary, accessed 2026-08-28]`. A photo-based capture protocol is categorically
  slower than a barcode scan or a tap-to-log, which is the single strongest argument
  in the whole corpus (combined with the friction-cost principle stated in the
  product's own PRINCIPLE 2) for treating every second of capture friction as directly
  fungible with retained users, not just with per-session annoyance.

### 2.4 Redesign recommendation, stated as a rule set

1. **Front-load, then decay the cadence — mirror the attrition curve instead of
   fighting it.** Days 1–7: daily capture (this is also when the corpus's own
   log-linear personalisation-enrolment finding, §5.9 of the prior pass, says the
   marginal value per capture is highest). After day 7, or after `n=3`
   (`MINIMUM_SCANS_FOR_TREND`) is satisfied, step down to 2–3×/week. This keeps the
   highest-value, highest-motivation window at the cadence that reaches a usable
   baseline fastest, and stops asking for daily action once the steepest part of every
   attrition curve in §2.1 has already happened — asking a user who has survived past
   day 7 (already a minority) to keep doing the highest-friction thing forever is
   spending retained goodwill on the wrong ask.
2. **Anchor the prompt to an existing routine, not a clock.** Onboarding should collect
   an explicit implementation intention ("when," "where," "how") rather than only a
   notification time; the reminder should reference that ritual by name.
3. **No visible loss-framed streak counter.** Track internal engagement metrics however
   is useful, but do not surface a "day 14, don't break it" UI for a body-photograph
   habit; §3 explains why this specific mechanic is contraindicated here even though
   it is a real, generically effective lever.
4. **Redefine the product's first success milestone as "baseline complete" (n=3), not
   "90-day trend."** Given the retention numbers in §2.1, the 3-scan baseline is the
   only milestone the median unguided user will plausibly reach. Design the app to
   treat that milestone as a genuine, celebrated deliverable in its own right (see
   rule 6 in §1.2 — frame it as accrual, not absence, while it's pending) rather than
   as a preamble to a trend most users will never see. This also converts the
   uncertainty-communication fix in §1 into a retention fix: the corpus's own line
   from the prior pass — "retention is bought with trust" (Han & Zhao 2026, trust
   B=0.47 on continued use) — means an honest, well-framed "not yet, and here's your
   progress" state is not a consolation prize, it is the primary lever available for
   getting the user back for capture #4.
5. **Instrument week-one cohort retention from day one of any beta**, specifically as
   captures-per-user-per-day-since-install, and treat it as the load-bearing number
   the whole D-study depends on — because no published curve above is actually this
   product's curve, and the gap between "food diary" and "daily photograph of your own
   waist in front of a mirror" is large enough that none of the analogues in §2.1
   should be trusted as more than a bracket.
6. **Do not promise a calendar date for "you'll know."** Given that most users will not
   reach the tight-protocol n, any "we'll know by ~date X" feature (named as a
   genuine differentiator by the prior pass, §6 item 5) must be phrased and gated as
   conditional on continued capture at the observed rate, re-estimated after every
   capture, never as a fixed commitment made once at baseline.

---

## 3. Safety and measurement reactivity — literature, contradictions kept, and rules

### 3.1 Prevalence and mechanism literature, including a contradiction worth keeping

- **Body dysmorphic disorder prevalence — two irreconcilable numbers, both kept.**
  Classic population-based surveys report BDD prevalence in the **1.7–3.2%** range:
  Rief et al. (German population-based survey, cited widely, ~1.7%), Koran et al.
  (~2.4%), and Buhlmann's later work is in a similar band
  `[paper, converged range cited across multiple population-based surveys, accessed
  2026-08-28]`. A **2024–2025 systematic review and meta-analysis** (published in
  *Journal of Cosmetic Dermatology*, fetched directly this pass) reports the overall
  general-population prevalence as **17% (95% CI 13–21%)**, with subgroup estimates of
  24% in plastic-surgery patients, 18% in psychiatric patients, 16% in dermatology
  patients, and a striking regional split (Latin America 31%, North America 12%)
  `[paper, onlinelibrary.wiley.com/doi/10.1111/jocd.70121, fetched 2026-08-28]`. These
  two literatures disagree by roughly an order of magnitude on the same construct in
  the same target population. This document does not adjudicate which is right — that
  is a job for a clinician-reviewed screening design, not a CV/product research pass —
  but it flags the disagreement explicitly per the sourcing rules, and recommends
  **using the conservative, decades-replicated 2–3% figure for population-risk sizing
  decisions** (e.g., "how many of our users plausibly meet diagnostic threshold") while
  treating the *dimensional* behaviours BDD is defined by — mirror-checking,
  appearance comparison, camouflaging, reassurance-seeking `[paper, converged across
  multiple BDD phenomenology studies, accessed 2026-08-28]` — as present on a spectrum
  far more broadly than the diagnostic threshold in either estimate. A product that
  quantifies appearance daily is interacting with that broader spectrum, not just the
  2–3% (or 17%) who meet a clinical cutoff.
- **Selfie and photo-editing behaviour, body dissatisfaction — correlational, not
  causal, and said so explicitly.** Frequent selfie-editing among female high-school
  students correlates with higher body dissatisfaction; more editing time before
  posting correlates with worse post-posting mood; higher "photo investment" correlates
  with body dissatisfaction and dietary restraint `[paper, multiple correlational
  studies synthesised, accessed 2026-08-28, e.g. International Journal of Eating
  Disorders coverage of adolescent girls' photo-editing]`. All of this is
  cross-sectional/correlational; none of it demonstrates that the *tool* causes the
  dissatisfaction rather than dissatisfaction driving tool use. Kept distinct from the
  randomised evidence below on purpose.
- **"Snapchat dysmorphia" — a surgeon-reported trend, not a patient-outcome study.**
  55% of surgeons in a 2017 AAFPRS survey, rising to **79% in a 2022 survey**, reported
  seeing patients who wanted to look like their filtered selfies
  `[anecdotal/independent — a professional-association member survey of surgeons'
  perceptions, not of patients directly, accessed 2026-08-28]`. Useful as a directional
  signal that appearance-comparison-to-an-edited-reference is a live, growing
  phenomenon, but it is self-report by clinicians about clinical demand, not evidence
  about a tracking app's effect — do not cite it as if it were.
- **Randomised evidence — already established by the prior pass, restated with one
  sharpened moderator.** The prior pass's §5.3 already has Pacanowski et al. 2023
  (daily self-weighing causes greater negative affective lability than a temperature-
  taking control, in university women 18–22), Wiedemann et al. 2020 (harm concentrated
  in a food-addiction subgroup), and Doody et al. 2025 (large pragmatic RCT, n=1,607,
  net benefit — greater weight loss and *lower* disordered-eating symptom scores in the
  intervention arm). This pass adds a **moderator that sharpens "design for the
  subgroup" into "design for the age band"**: a meta-analysis found no overall
  association between self-weighing and disordered eating, but specifically flagged
  that **self-weighing may be particularly harmful for disordered eating among younger
  samples, especially college-age adults** `[paper, meta-analytic synthesis, accessed
  2026-08-28]` — which is the exact demographic in the Pacanowski RCT (18–22-year-old
  women) that showed the harm. Two independently-sourced findings now point at the
  same age band. This is a materially more actionable finding than "some subgroup is
  at risk" — it says which subgroup, concretely enough to gate on.
- **Orthorexia and self-quantification — a risk-factor overlap, not a demonstrated
  causal chain, worth naming as a structural hazard specific to this product
  category.** Orthorexia risk factors converge on **perfectionism, obsessive-
  compulsive traits, drive for thinness, and poor body image**
  `[paper, ScienceDirect risk-factor review, accessed 2026-08-28]`; a qualitative
  study of diet/fitness apps found evidence the apps can reinforce "reductive personal
  tracking metrics" in ways that feed disordered eating behaviour in vulnerable users
  `[paper, BJPsych Open qualitative study, accessed 2026-08-28]`. No RCT establishes
  that a daily quantification habit *causes* orthorexia. But there is a structural
  point the literature does not state explicitly and this document adds `[inference]`:
  **the users most capable of sustaining the exact daily-capture adherence the D-study
  needs (§2) — high conscientiousness, high tolerance for repetitive precise
  self-measurement, motivated by a numeric target — draw disproportionately from the
  same personality profile the orthorexia risk-factor literature names (perfectionism,
  rigidity, drive for a number).** The population the statistics team most wants as
  power users and the population the safety literature most wants protected from
  power-user-level engagement may be the same population. This is not a reason not to
  build the product; it is a reason the adherence-maximising design pressure from §2
  and the safety design pressure from this section will not just coexist but actively
  compete for the same UI decisions, and product leadership should know that going in
  rather than discover it in a growth-metrics review eighteen months from now.

### 3.2 Regulatory and app-store landscape

- **Google Play Developer Program Policy** explicitly states apps may not "promote
  negative body or self-image, including apps that depict for entertainment purposes
  plastic surgery, weight loss, and other cosmetic adjustments to a person's physical
  appearance," and separately requires health-content/health-functionality apps to
  comply with applicable regulations or carry disclaimers
  `[independent, support.google.com/googleplay/android-developer/answer/16679511 and
  /answer/17190352, accessed 2026-08-28]`. Axis is a measurement tool, not an
  entertainment depiction of surgery/weight-loss outcomes, which is plausibly outside
  the literal target of that clause — but **this has not been confirmed with Google**,
  and any in-app or marketing copy that frames results as a before/after
  transformation narrative (rather than as a measurement with uncertainty) risks
  reading exactly like the prohibited category. `UNVERIFIED: whether Axis's specific
  feature set and copy would be classified under this policy` — flagged for legal
  review before a Play Store listing is drafted, not something a CV/product research
  pass can resolve.
- **EU AI Act, biometric categorisation / emotion recognition.** Systems that
  "categorise individuals based on biometric data" are classified high-risk under
  Annex III, and any emotion-recognition system (regardless of risk tier) carries a
  standing transparency obligation under Article 50(3) to inform the person it is
  being used on `[independent, multiple law-firm summaries of the AI Act, accessed
  2026-08-28 — none of these are the primary legal text, treat as directional]`. Axis
  measures geometric attributes of the face and body over time; whether that
  constitutes "categorisation based on biometric data" under the Act's specific
  definitions, as opposed to a personal geometric measurement with no categorical
  inference, is a live legal question this pass cannot resolve and should not
  guess at. `UNVERIFIED — needs counsel opinion before an EU launch`, but it is now on
  record as a named, specific pre-launch checklist item rather than an assumption that
  the on-device architecture (which the prior pass's privacy persona already
  identified as legally load-bearing, §6 item 6) automatically clears every biometric
  regulation as well as the data-protection ones.
- **France (2017) and Norway (2022) altered-image disclosure laws.** France requires a
  "photographie retouchée" label on commercially published images where a model's body
  has been slimmed/fleshed out by editing software, penalty up to €37,500
  `[independent, France 24 / Forbes coverage of the 2017 decree, accessed
  2026-08-28]`. Norway's 2022 Marketing Control Act amendment requires an "edited
  person" label, sized to at least 7% of the image, on any advertising image where
  body shape, size, or skin has been digitally altered, across all major platforms
  `[independent, corq.studio / dpreview.com coverage, accessed 2026-08-28]`. Neither
  law applies to Axis today — Axis does not publish or advertise retouched images of
  people, it privately measures unretouched ones for the person themself. It is
  included here as **precedent, not obligation**: two jurisdictions have already
  legislated that an "altered appearance representation" carries a disclosure duty.
  If any future Axis feature renders a *synthetic* or *smoothed* comparison image
  (e.g., an interpolated "projected in 8 weeks" face/body render, a natural extension
  of the existing point-projection pattern flagged as a problem in §1.2 rule 2), that
  feature would land squarely inside the category these laws already regulate, in at
  least two jurisdictions, and should be designed with that in mind from day one
  rather than retrofitted `[inference]`.
- **FTC enforcement, weight-loss and health claims, active as of 2025.** The FTC's
  final order against telehealth provider NextMed (2025) for deceptive weight-loss
  advertising and unsubstantiated outcome claims `[independent, ftc.gov press release,
  accessed 2026-08-28]` shows the agency actively enforcing against overstated
  efficacy claims in exactly this product space, in the current year. This is directly
  relevant to §1: an app readout that states a trend as fact when the underlying
  significance test would not support it is not merely a UX ethics problem, it sits in
  a category the FTC is currently and visibly enforcing against for adjacent products.
  The uncertainty-communication fixes in §1.2 are therefore also a compliance
  mitigation, not only a design-quality one.

### 3.3 Design rules: refusal, rate-limiting, framing, and off-ramps

1. **No visible daily loss-framed streak.** Stated in §2.4 rule 3; restated here as a
   safety rule, not just a retention trade-off, because the mechanism it avoids
   (a daily aversive stimulus tied to looking at and quantifying one's own body,
   reinforced by loss aversion) is the same mechanism the Pacanowski RCT measured harm
   from, with a mechanic added on top that the RCT's protocol didn't even include.
2. **Rate-limit capture, don't just allow it.** Cap captures to one per module per
   calendar day regardless of user-initiated re-shoot requests. This directly targets
   the mirror-checking / repeated-comparison compulsion pattern named in the BDD
   phenomenology literature `[paper, cited in §3.1]` — a tool that will happily let a
   user re-photograph the same body part six times in an hour because "the light
   wasn't right" is structurally indistinguishable, to the user, from a checking
   compulsion with a UI. This is also good measurement practice independently (repeat
   same-day captures are a different facet in the G-theory design than the
   between-day facet the trend actually needs), so it costs nothing on the statistics
   side to enforce it on the safety side too.
3. **No side-by-side before/after comparison view without an uncertainty caption.**
   Any UI that puts two capture dates next to each other for visual comparison must
   carry the same qualifier discipline as §1.2 rule 1 — a bare visual "here's before,
   here's now" for a device this precise is exactly the artifact that turns ordinary
   measurement noise into a story the user tells themselves about their body, which is
   the mechanism the reactivity literature (§3.1, plus the prior pass's §5.3
   "measurement reactivity" validity-threat discussion) is about.
4. **Compiler-level refusal for medically implausible or unsafe targets.** The prior
   pass rated the compiler capability "Medium-High on prior art, Low on grounding" and
   named "refusal calibration is unstudied" as an open item. This document adds the
   safety-specific instance: `src/goals/lexicon.ts` and `parser.ts` currently contain
   **no** guardrail logic (`grep` returned zero hits for refuse/decline/disorder/
   threshold-style terms) — a goal string implying an extreme or rapid target (e.g., a
   BMI target below a clinically defined underweight threshold, or a rate of loss
   exceeding a clinically recognised safe maximum) is compiled and tracked exactly like
   any other goal today. Recommend the compiler refuse or require an explicit
   "I understand this is outside a typical safe range" acknowledgement for such
   targets, sourced from a clinician-reviewed threshold table (not fabricated by this
   research pass — building the actual threshold table is a follow-on clinical-review
   task, not a CV/product one).
5. **Age-gate stricter defaults.** Given the moderator finding in §3.1 (harm
   concentrated in younger/college-age samples in two independently-sourced findings),
   default to the least-frequent, least-comparison-forward configuration for
   self-reported younger users, and require an explicit opt-up rather than an
   opt-down for higher-frequency or side-by-side features in that age band.
6. **An explicit "skip today" affordance that is not framed as failure.** Ties directly
   to the "not yet enough data ≠ failure" requirement in the brief and to §1.2 rule 6:
   the RCT evidence (Doody et al. 2025, the largest and most positive trial in this
   literature) used a *structured, clinician-supported* program, not raw
   self-directed daily photography — the safest known version of this behaviour is not
   "as often as possible," it is "on a designed schedule with slack built in." Building
   a first-class "skip, no penalty, no broken-anything" action operationalises that
   finding directly.
7. **No screener has been chosen, and this document does not choose one.** Brief
   validated instruments exist for appearance-checking and BDD-adjacent concern (e.g.
   the Dysmorphic Concern Questionnaire, short BDD screeners used in dermatology and
   cosmetic-surgery intake) but selecting one, licensing it if required, and validating
   its cutoff for a non-clinical consumer context is a clinical-validation task this
   research pass is not positioned to complete responsibly — fabricating a screening
   threshold here would be exactly the kind of confident guess the sourcing rules
   prohibit. **`UNVERIFIED / explicitly deferred`**: which screener, what cutoff, and
   what the product does with a positive screen (block signup entirely vs. redirect to
   a resource vs. quietly reduce feature exposure) all need a clinician on the design,
   not a literature synthesis.

### 3.4 The genuinely new synthesis point, stated once, plainly

Section 2 argues the product needs highly adherent daily-then-tapering users to ever
reach statistical significance. Section 3 argues the personality profile most capable
of sustained, precise, daily self-quantification overlaps with the profile the
orthorexia and BDD-adjacent literature flags as most at risk from exactly that
behaviour. **These two facts are in tension inside the same product, not just in the
abstract**, and no axis in the prior 24,000-line corpus stated this pairing directly —
the prior pass's own summary line noted the adherence and safety areas as two separate
"Low" rows opened by the same pass, not as a single interacting risk. Treat them as
one. The practical resolution is not "reduce adherence pressure" (that breaks the
statistics) or "loosen the safety rules" (that breaks the harm profile) — it is that
the specific mechanisms recommended in §2.4 (front-load then decay, no loss-framed
streak, milestone reframed as baseline-not-trend) and in §3.3 (rate limits, no
comparison view without a caption, no penalty for skipping) were chosen, where
possible, to be the *same* mechanisms on both lists rather than opposing ones. Where
they still conflict (a power user who wants more frequent capture than the rate limit
allows, precisely because they find it reassuring) the safety rule should win, and the
product should say so to that user rather than silently degrade their experience.

---

## 4. Consolidated rule list (implementable, cross-referenced)

| # | Rule | Area | Cost | Cross-ref |
|---|---|---|---|---|
| 1 | Never state a slope/delta without a paired confidence qualifier from the same computation | Uncertainty | Low — copy change | §1.2.1 |
| 2 | Point-estimate "reach target in ~N weeks" → range, or remove until CI exists | Uncertainty | Low — copy/math change | §1.2.2 |
| 3 | Any future confidence-band edge gets a repeated plain-language explanation, not a one-time onboarding note | Uncertainty | Low, applies to unbuilt feature | §1.2.3 |
| 4 | Static quantile/gradient band by default; animated HOP opt-in only | Uncertainty | Medium — new chart component | §1.2.4 |
| 5 | Keep the numeric confidence %, add a redundant plain-language frequency sentence | Uncertainty | Low | §1.2.5 |
| 6 | "Not yet enough data" state shows progress-toward, not days-remaining-from-nothing | Uncertainty + Adherence | Low | §1.2.6, §2.4.4 |
| 7 | No relative-percentage framing for projections; absolute units only | Uncertainty | Low, preventive | §1.2.7 |
| 8 | Front-load daily capture days 1–7, decay to 2–3×/week after baseline | Adherence | Medium — cadence/reminder logic | §2.4.1 |
| 9 | Onboarding collects an implementation intention (when/where/how), not just a reminder time | Adherence | Low | §2.4.2 |
| 10 | No visible loss-framed streak counter | Adherence + Safety | Low, a thing *not* to build | §2.4.3, §3.3.1 |
| 11 | "Baseline complete" (n=3) is the first celebrated milestone, not a preamble | Adherence | Low–Medium — copy + a state | §2.4.4 |
| 12 | Instrument week-one cohort capture-retention from first beta build | Adherence | Low — analytics, on-device aggregate only | §2.4.5 |
| 13 | No fixed-date "you'll know by X" promise; always re-estimated, always conditional | Adherence + Uncertainty | Low | §2.4.6 |
| 14 | Rate-limit captures to one per module per day, independent of user request | Safety | Low | §3.3.2 |
| 15 | No before/after side-by-side view without an uncertainty caption | Safety + Uncertainty | Low | §3.3.3 |
| 16 | Compiler refuses or double-confirms medically implausible/unsafe targets | Safety | Medium — needs a clinician-sourced threshold table | §3.3.4 |
| 17 | Stricter defaults (lower frequency, no comparison view) for self-reported younger users | Safety | Medium | §3.3.5 |
| 18 | First-class "skip today," never penalised, never framed as failure | Safety + Adherence | Low | §3.3.6 |
| 19 | Defer screener choice/validation to a clinician-reviewed follow-on task; do not ship a guessed threshold | Safety | N/A — explicitly not done here | §3.3.7 |
| 20 | Pre-launch legal checklist: Google Play negative-body-image policy fit, EU AI Act biometric-categorisation classification | Regulatory | N/A — legal review, not engineering | §3.2 |

---

## 5. What remains unverified after this pass

- The exact combined "% still active × captures produced" curve for *this* product —
  cannot be sourced from the literature, only from Axis's own week-one cohort (§2.4.5).
- The BDD prevalence contradiction (2–3% vs. 17%) is reported, not resolved; a
  clinician should adjudicate which figure (or which subgroup framing) is appropriate
  for risk-sizing decisions.
- Several retention numbers in §2.1's table are sourced from industry blogs rather
  than peer-reviewed studies (explicitly flagged `[independent]`, not `[paper]`, in
  that table) and from search-result summaries of primary sources this pass could not
  fetch directly because PMC/JMIR/Nature were cookie-walled — the same access failure
  the prior pass documented for its own sources. A follow-on pass with authenticated
  access to PMC/JMIR would upgrade several `[secondary]` tags to `[paper]`.
- The melanoma total-skin-self-exam adherence study (PMC9438032) was located but its
  numeric adherence rate was not extracted this pass — it is the closest published
  analogue to "photograph your own body repeatedly over months" and is worth a
  dedicated fetch.
- Whether Axis's feature set and marketing copy fall inside Google Play's
  negative-body-image policy, and whether Axis's measurement pipeline constitutes
  "biometric categorisation" under the EU AI Act, are both legal questions this pass
  flags but does not answer.
- Which validated screening instrument (if any) is appropriate, and what cutoff and
  product response it should drive, is deliberately left to a clinician, not guessed.

## 6. Sources consulted this pass (in addition to those already in the corpus)

- Winton Centre for Risk and Evidence Communication — wintoncentre.maths.cam.ac.uk
  (accessed 2026-08-28)
- IPDAS Collaboration Evidence Update 2.0 — pubmed.ncbi.nlm.nih.gov/34416841 (accessed
  2026-08-28)
- Broad, Leiserowitz, Weinkle & Steketee, cone-of-uncertainty misinterpretation,
  2004 Florida season — climatecommunication.yale.edu (accessed 2026-08-28)
- NOAA/AOML cone-of-uncertainty literature review; Miami 2024 graphic update —
  news.miami.edu (accessed 2026-08-28)
- Icon-array effectiveness/limits synthesis — cambridge.org/core (Judgment and
  Decision Making) (accessed 2026-08-28)
- Belia, Fidler, Williams & Cumming 2005, error-bar misinterpretation —
  sci.utah.edu/~kpotter/Library/Papers/belia:2005 (accessed 2026-08-28)
- Numeracy/graph-literacy population estimates — PMC4041683, PMC11129894, PMC7362657
  (accessed 2026-08-28)
- Weather PoP comprehension — foxweather.com, slashgear.com, rmets.onlinelibrary.
  wiley.com/doi/10.1002/met.2205 (accessed 2026-08-28)
- Kale, Nguyen, Kay & Hullman 2018 HOPs; Padilla/Kay/Hullman uncertainty-visualization
  survey — cross-referenced via space.ucmerced.edu (accessed 2026-08-28)
- Pratap et al. 2020, retention in remote digital health studies — arXiv:1910.01165
  (abstract fetched directly, 2026-08-28); npj Digital Medicine version cookie-walled
- JMIR 2013;15(4):e32, smartphone vs. website vs. paper diary RCT — jmir.org/2013/4/e32
  (title/URL confirmed, full text cookie-walled, accessed 2026-08-28)
- Attig & Franke, wearable abandonment review — sciencedirect.com/science/article/abs/
  pii/S0747563219303127 (accessed 2026-08-28)
- BDD prevalence meta-analysis — onlinelibrary.wiley.com/doi/10.1111/jocd.70121
  (fetched directly, 2026-08-28)
- Self-weighing/disordered-eating age-moderator meta-analysis — synthesised via search,
  accessed 2026-08-28
- Orthorexia risk-factor review; diet/fitness app qualitative study — ScienceDirect,
  BJPsych Open (Cambridge Core), accessed 2026-08-28
- AAFPRS "Snapchat dysmorphia" surgeon surveys (2017, 2022) — cbsnews.com, cnbc.com
  (accessed 2026-08-28)
- Google Play Developer Program Policy — support.google.com/googleplay/android-
  developer/answer/16679511, /answer/17190352 (accessed 2026-08-28)
- EU AI Act biometric categorisation/emotion recognition summaries — multiple law-firm
  sources, artificialintelligenceact.eu/annex/3 (accessed 2026-08-28) — secondary, not
  the primary legal text
- France 2017 retouched-image law — france24.com, forbes.com (accessed 2026-08-28)
- Norway 2022 edited-image labelling law — corq.studio, dpreview.com (accessed
  2026-08-28)
- FTC v. NextMed final order, 2025 — ftc.gov press release (accessed 2026-08-28)
