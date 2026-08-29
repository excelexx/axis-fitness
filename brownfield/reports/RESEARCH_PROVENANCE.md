# Research provenance — how this corpus was produced, and how far to trust it

This document is about the corpus itself, not the product. Read it before citing anything
in `brownfield/` in a decision that costs money or ships to users. It answers: who/what
produced each claim, what checked it, where it is known to be weak, and exactly which
claims should be independently re-verified before being load-bearing.

---

## 1. Programme structure — two waves, six personas, one adjudication, eight targeted closes

**Wave 1 — capability taxonomy.** Thirteen dossiers under `capabilities/<area>/`, one per
technical surface (capture, body, face, skin, hair-and-hands, feet-and-posture,
segmentation, depth-and-geometry, registration, statistics, compiler), each following the
fixed contract in `DOSSIER_TEMPLATE.md`: a candidate table, per-candidate detail with
mandatory repeatability reporting (`REPEATABILITY: no published data found` where none
exists, never silently omitted), best-composition slots, a longitudinal verdict, a kill
list, open gaps, and sources. This wave decomposes the problem the way an engineer would —
by technical surface — and is where most of the candidate-level licence and accuracy detail
lives.

**Wave 2 — orthogonal axes plus personas.** Eleven documents under `expansion/`
(`ADJACENT_CLINICAL`, `ADJACENT_INDUSTRY`, `ANATOMY_SWEEP`, `FAILURE_MODES_AND_NEGATIVE_RESULTS`,
`INTEGRATED_SYSTEMS_AND_SUPPLY_CHAIN`, `MATHEMATICAL_FORMULATIONS`,
`MEASUREMENT_PRIMITIVE_ALGEBRA`, `PACKAGE_ECOSYSTEM_SWEEP`, `PERSONALISATION_AND_FRICTION`,
`QUESTION_SPACE_STRESS_TEST`, `SENSOR_SPACE_AND_NON_VISION`) cut across the same problem by
axis instead of surface — anatomy, failure modes, mathematics borrowed from other fields,
question-space demand, sensors, and so on — deliberately structured to surface what a
surface-first decomposition misses. Layered on top, six **expert personas**
(`expansion/personas/{biomech,camera,graphics,medimg,metrology,privacy}.md`) each
adversarially re-read the existing corpus from one professional viewpoint and were
explicitly tasked to find what their own discipline would flag as wrong or missing — this
is where, for example, the metrology persona found that `src/domain/types.ts` cannot
represent a target-anchored measurand at all, and the camera persona established that a
browser PWA has no public API to lock ISP behaviour.

**Adjudication.** `expansion/MISSING_CATEGORIES_AND_SATURATION.md` is the single synthesis
document that reads all of Wave 1 + Wave 2 + personas, deduplicates and ranks new
categories by leverage (§1), documents convergence — independent directions arriving at the
same conclusion (§2) — adjudicates outright contradictions between axes with an explicit
ruling and reasoning for each (§3, ten named conflicts), rates saturation honestly per
capability (§4: High/Medium/Low, with the rating criteria stated up front), and runs one
further unknown-unknown sweep of its own (§5) before scoring the product's eight claimed
differentiators against the full evidence base (§6: three survive, three survive reworded,
two do not survive). This is the highest-trust single document in the corpus precisely
because its job was to find and state contradictions rather than paper over them, and it
does — §3 is ten adjudicated disagreements, each with both sides represented before a
ruling is given.

**Gap-fill — eight targeted closes.** `expansion/gapfill/` (`ISP_RADIOMETRIC_PROVENANCE`,
`DATA_DURABILITY_AND_RECOVERY`, `DEFORMATION_ANALYSIS_AND_CITATION_CHAINS`,
`HAIR_DEEP_AND_DEMAND`, `HUMAN_FACTORS_ADHERENCE_AND_SAFETY`,
`BIOLOGICAL_VARIATION_PARAMETERS`, plus the patents/FTO and competitor re-sweeps under
`patents/` and `competitors/`) were run last, each aimed at a specific saturation-Low or
saturation-Low-Medium gap the adjudication document named — radiometric provenance,
storage durability, the geodesy/registration literature, hair demand, adherence/safety,
biological variation, patent freedom-to-operate, and competitor coverage. This is the layer
this task's own prompt draws its "FINDINGS FROM THE GAP-FILL PASS" section from, and it is
also where the most self-correction happened (§3 below), because closing a named gap means
re-reading claims the earlier waves made in passing.

## 2. Tool and method routing — why different passes used different methods

The corpus is explicit, inline, about routing decisions rather than hiding them, and the
pattern is consistent enough across documents to describe as a real methodology rather than
an accident:

- **WebSearch first, WebFetch and structured APIs as fallback.** Multiple documents record
  hitting a session's WebSearch quota (`expansion/MISSING_CATEGORIES_AND_SATURATION.md` §5:
  "the session's WebSearch budget was already exhausted (200/200) before this document
  started, so no keyword searches were possible") and routing around it to direct `WebFetch`
  against primary sources and structured REST APIs (Europe PMC, arXiv, OpenAlex, MDN, the
  WebKit blog) instead. This is a **degraded-but-disclosed** mode, not a silent one — every
  document that hit this wall says so and tags the resulting claims accordingly (see §4).
- **Primary source over secondary summary, secondary flagged when it's all that's
  reachable.** The dossier contract (`DOSSIER_TEMPLATE.md` §8) requires official docs, the
  paper itself, or the repository LICENSE file over a blog post; where a primary fetch
  failed (cookie walls on PMC/JMIR, 403s, CAPTCHA), documents fall back to a `WebSearch`
  summary and tag it `[secondary-via-search]` rather than presenting it as a direct read —
  `competitors/COMPETITOR_RESWEEP.md`'s introduction states this discipline explicitly and
  applies it per-claim throughout.
- **Adjudication and gap-fill were routed to close specific, named gaps, not to re-cover
  everything.** `expansion/MISSING_CATEGORIES_AND_SATURATION.md` §4 rates saturation
  per-capability first; §7 of that same document explicitly ranks where research risk
  remains; the eight gap-fill documents were each aimed at one specific low-saturation row
  from that table rather than a generic "do more research" instruction. This is why the
  gap-fill pass reads differently from Waves 1–2: it is adversarial and corrective by
  design, checking specific prior claims rather than opening new territory blind.
- **Live-fetch verification was routed separately from narrative research**, via
  `brownfield/probes/verify-licenses.sh`, whose output (`licenses/VERIFIED_LICENSES.md`) is
  the one file in the corpus produced by direct, scripted, repeatable fetches rather than
  narrative research — tagged `[our-verification]` specifically so it is never confused
  with a claim read once and transcribed.

## 3. The adversarial/verification pass, and what it caught

The gap-fill and re-sweep documents functioned as an adversarial pass over the earlier
waves' claims, and it is not merely a formality — it caught real, concrete errors and fixed
them in place, which is the strongest evidence available that the corpus is
self-correcting rather than self-reinforcing:

- **A misidentified patent citation, corrected.** The prior audit's patent watch-list
  carried **US 12,014,484** as a DIC-on-skin freedom-to-operate risk. The dedicated FTO
  gap-fill pass (`patents/FREEDOM_TO_OPERATE_SURVEY.md` §4, §9) read the patent's actual
  claim 1 and found it is Sandia's *Thermographic Phosphor Digital Image Correlation* —
  temperature measurement of a phosphor-coated specimen from a two-camera spectral
  intensity ratio — wrong field entirely, with no bearing on skin imaging. It was struck
  from the risk list, and the document draws the general lesson explicitly: "items enter a
  follow-up list by number, and numbers get transcribed wrong or matched on a
  classification rather than a subject… every number on a watch-list should be confirmed by
  reading its title and claim 1 at least once." The sibling patent on the same list,
  **US 10,555,697**, was similarly re-read in full and downgraded (its claim 1 requires an
  applied speckle pattern our design does not use).
- **A stale/contradicted licence claim, corrected.** Two independent instances: (a)
  `licenses/LICENSE_AND_PATENT_AUDIT.md` §3.0 directly fetched five repositories' LICENSE
  files against what their GitHub API / README metadata claimed and found systematic
  mismatches — most concretely, `DepthAnything/Depth-Anything-V2`'s GitHub API reports a
  blanket `Apache-2.0`, but only the **Small** checkpoint actually carries that licence;
  Base/Large/Giant are **CC-BY-NC-4.0**, confirmed by reading the model-card licence tags
  directly rather than trusting the repo-level badge. (b) The geodesy gap-fill pass
  (`expansion/gapfill/DEFORMATION_ANALYSIS_AND_CITATION_CHAINS.md`) fetched Deformetrica's
  `LICENSE.txt` directly and found it is **INRIA Non-Commercial** ("prohibits commercial
  uses"), directly contradicting the **MIT badge displayed on the project's own GitLab
  page** — the corpus's sixth documented instance of the permissive-badge/restrictive-licence
  pattern, and the first where the badge itself, not just secondary reporting about it, is
  wrong. Both corrections are now the standing record; neither project's badge is trusted
  anywhere else in the corpus.
- **A misidentified vendor/product, corrected.** `expansion/INTEGRATED_SYSTEMS_AND_SUPPLY_CHAIN.md`
  PART 1 records, in-line, that an earlier draft named a Q Bio product "Gemini" that does not
  exist under that name; a direct fetch of `q.bio` this pass corrected it to the real
  product, "Q Exam," and the entry is marked "corrected from an earlier draft… verified
  directly this pass." Separately, `competitors/VENDOR_AND_COMPETITOR_MAP.md` §7 records
  that Nike Adapt (discontinued 2024) was initially conflated with the still-active Nike
  Fit during research, and corrects the record once the two were distinguished by a direct
  fetch.
- **A previously-asserted market-absence claim, retracted.** `competitors/COMPETITOR_RESWEEP.md`
  §1 states outright that the corpus's prior claim — "no dedicated product exists for
  gender-affirming-care progress tracking" — was built on a single CAPTCHA-blocked search
  and is **wrong**: a multi-route re-sweep found a small live/dormant category of
  photo-diary products. The re-sweep narrows the claim to what actually survives
  ("photo-diary tools exist; a quantitative *measurement* product does not") rather than
  quietly dropping the original overreach.

**What this pass did not catch, and should not be assumed to have caught:** the
verification passes were targeted at specific named gaps (§4 saturation ratings, patent
watch-list numbers, licence badges flagged as suspicious by the systematic-pattern finding
in §2.10 of the saturation synthesis) — they were not an exhaustive line-by-line audit of
the other ~20,000 lines. Absence of a documented correction elsewhere in the corpus is not
evidence of correctness; it may simply mean nobody looked there adversarially yet. §6 below
names the highest-value places to look next.

## 4. The claim-tagging scheme

Every load-bearing claim in the corpus carries one of these tags, per `DOSSIER_TEMPLATE.md`'s
hard rules, and this document adds one more used by its sibling `REPRODUCTION_LOG.md`:

| Tag | Meaning | Trust level |
|---|---|---|
| `[vendor]` | A claim from the entity selling the thing, stated as *"vendor claims X under protocol Y"* — never written as fact | Lowest — vendor claims are marketing until independently corroborated, and the corpus enforces this explicitly (e.g. eKare's and Swift Medical's "FDA registered" language is repeatedly flagged as *not* evidence of FDA clearance) |
| `[paper]` | A peer-reviewed or preprint source, ideally read directly; the corpus distinguishes a full direct read from an abstract-only read from a search-engine summary | Medium-high, scaling with how directly it was read — see the `[secondary-via-search]` sub-tag below |
| `[independent]` | A third-party, non-vendor, non-peer-reviewed source (a standards body, a documentation page, a news outlet, a direct fetch of a LICENSE file or API response) | Medium — as reliable as the specific source, stated per-instance |
| `[anecdotal]` | User reports, forum threads, surgeon self-report surveys — explicitly not outcome data | Low — used only where nothing better exists, and always labelled as anecdotal in place |
| `[inference]` | The corpus's own arithmetic, algebra, or reasoned extrapolation from other tagged claims — never presented as an external finding | As reliable as its inputs; always re-derivable from what it cites |
| `[our-verification]` | A live, first-hand, scripted fetch this programme ran (currently: `licenses/VERIFIED_LICENSES.md` only) | Highest — reproducible, dated, and the only tag this corpus can currently back with a re-runnable script |
| `[our-reproduction]` | *(introduced in `reports/REPRODUCTION_LOG.md`, not yet used — nothing has been reproduced)* Reserved for a number this programme generates itself by actually running a candidate | Will be highest once populated — currently an empty category |
| `[secondary-via-search]` | A finding sourced to a WebSearch results summary because the primary page 403'd, cookie-walled, or CAPTCHA-blocked | A real tier below a confirmed direct fetch, used explicitly in `competitors/COMPETITOR_RESWEEP.md` and several gap-fill documents, and called out per-instance rather than silently blended with `[paper]` |
| `UNVERIFIED` | The corpus could not confirm something and says so rather than guessing | Not a trust tier — a flag meaning "do not treat this as established" |

A companion discipline runs throughout: **code licence and model-weights licence are always
separate fields**, never inferred from each other (the SMPL trap — a permissive repo
shipping non-commercial weights — recurs independently at least five times across the
corpus, per `expansion/MISSING_CATEGORIES_AND_SATURATION.md` §2.10), and **absolute accuracy
is never conflated with longitudinal test-retest repeatability** — the latter is reported as
`REPEATABILITY: no published data found` verbatim, rather than silently substituting the
former, whenever no repeatability number exists (which is most of the time; see
`reports/BENCHMARKS.md` §1).

## 5. Known weaknesses — stated plainly

- **Agents self-reported their own saturation.** The Low/Medium/High ratings in
  `expansion/MISSING_CATEGORIES_AND_SATURATION.md` §4, and each gap-fill document's own
  "saturation now: X" header, are the researching agent's own assessment of when to stop
  searching, not an externally audited stopping rule. The document is explicit about its own
  criteria (High requires *convergence and* citation expansion stopping *and* personas
  finding nothing new), which is a real methodological discipline, but it is still a
  self-report. Treat a "High" rating as "this pass didn't find more," not as "no more
  exists."
- **Training-knowledge reliance where a live fetch failed.** `datasets/DATASETS_AND_BENCHMARKS.md`
  §11 states outright that most dataset entries (CAESAR, AGORA, SHAPY/HBW, Human3.6M,
  FaceScape, NoW, FRGC, and roughly a dozen others) are "described from prior
  `[independent]`/`[inference]` domain knowledge as of this model's training and were not
  independently re-fetched and re-verified in this session," due to WebSearch quota
  exhaustion and DNS/network failures on several direct-fetch attempts. This is disclosed
  in place, but it means a meaningful fraction of the dataset dossier's factual content is
  **unrefreshed model knowledge**, not a 2026 fetch, and should be treated with the same
  caution as any pretrained-knowledge claim about a fast-moving field.
- **Searches blocked by CAPTCHA, rate limiting, or paywalls, with the resulting gaps
  disclosed rather than papered over.** Named instances: the original gender-affirming-care
  competitor gap was asserted from a single CAPTCHA-blocked search (corrected, §3 above);
  Semantic Scholar returned HTTP 429 for the Reuter 2012 / Freeborough & Fox 1997
  forward-citation traversal (`expansion/MISSING_CATEGORIES_AND_SATURATION.md` §5.10),
  meaning **zero citation-graph traversal has been done in this entire programme** for what
  the document itself calls the "highest yield per hour available" remaining search;
  `biologicalvariation.eu` returned HTTP 403 to at least two separate passes and is named
  twice as "the single highest-value unfetched source in the whole programme"
  (`expansion/gapfill/BIOLOGICAL_VARIATION_PARAMETERS.md`,
  `expansion/MISSING_CATEGORIES_AND_SATURATION.md` §5.10); PMID 41604623 (the JMIR
  mobile-facial-capture-vs-VISIA-CR validation study) could not be read in full after two
  independent passes and four access routes, and remains, in the corpus's own words, "the
  single highest-value unread document in the corpus" (`competitors/COMPETITOR_RESWEEP.md`).
- **Method itself changed mid-programme in ways that are disclosed but uneven.** Some
  documents (the gap-fill set) explain their search-tool routing and failure modes in a
  dedicated methods section up front; earlier Wave 1/2 documents do this less
  systematically. A reader skimming only the headline findings could miss which specific
  claims sit behind a degraded search mode unless they read the per-claim tags.
- **No line-by-line adversarial audit exists.** As stated in §3, the corrections found were
  targeted, not exhaustive. The corpus's own self-description is a *mapping* pass; nothing
  in it should be read as having been independently re-derived from first principles by a
  second team.

## 6. Specific claims to independently re-verify before betting money on them

In roughly descending order of how much money/risk rides on each:

1. **US9996923B2 (Canfield) claim scope, continuations, and maintenance-fee status** —
   `patents/FREEDOM_TO_OPERATE_SURVEY.md` §3.1 names this "the single highest-value
   correction in this dossier" (the US claim is broader than the EP sibling the prior audit
   relied on) and explicitly flags continuations and fee status as `UNVERIFIED`. This gates
   the entire skin/lesion-tracking product branch and should go to actual patent counsel
   before any correspondence-and-display feature ships, per the document's own repeated
   instruction not to treat it as an FTO opinion.
2. **Whether biologicalvariation.eu contains a within-subject CV for any anthropometric or
   skin-colour measurand** — confirmed absent from the EFLM/Westgard databases this pass
   (`expansion/gapfill/BIOLOGICAL_VARIATION_PARAMETERS.md`), but the site itself has never
   been reached with a working browser session after three attempts across two passes.
   Every reference-change-value calculation in `capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md`
   depends on a CV_I this programme does not have.
3. **MediaPipe's separately-hosted `.task` bundle licence** — the code and in-repo models
   are independently confirmed Apache-2.0, but the production bundles actually served from
   `storage.googleapis.com` carry no inline licence and were not confirmed
   (`licenses/LICENSE_AND_PATENT_AUDIT.md` §3.1). This is the one open question on the
   corpus's single cleanest ADOPT-SAFE candidate.
4. **The ISO 5725 repeatability-limit factor (r ≈ 2.8·s_r)** — `capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md`
   §3.1.3 states this is `[inference]` from the 1.96√2 algebra, not read from the standard
   text itself, because iso.org returned HTTP 403. Buy the standard before citing a clause
   number from it.
5. **Whether the Dovepress "Bridging accessibility and precision" ICCs (0.85–0.95) are
   test-retest or inter-mode/inter-rater** — the article body 403'd
   (`expansion/gapfill/ISP_RADIOMETRIC_PROVENANCE.md`); this is one fetch away from either
   supplying or eliminating the closest thing found anywhere to a phone-app skin-colour
   repeatability number.
6. **PMID 41604623 (JMIR, mobile facial capture vs VISIA-CR) full text** — the closest
   published competitor-adjacent capture methodology found in the entire programme,
   currently known only via a search-engine summary after four failed access routes.
7. **SnapSleep's and imitoMeasure's "entirely on-device" claims** — sourced only from
   marketing copy, never from a network audit (`competitors/COMPETITOR_RESWEEP.md` open
   items). If either is actually on-device, it is the only other consumer product making
   the same architectural claim this product makes and is worth direct comparison.
8. **WebKit bug 209563's current status** (`persist()` not reliably stopping the 7-day ITP
   wipe in a plain Safari tab) — last recorded activity 2025-07-24; no closing changelog
   entry was found for Safari versions released since. This determines whether Home Screen
   installation must remain a hard onboarding gate or can be relaxed.
9. **BodyM's live download path** — the GitHub mirror path returned 404 in-session
   (`datasets/DATASETS_AND_BENCHMARKS.md` §4); the dataset's existence is corroborated by
   prior knowledge of its CVPR paper, but the live path needs re-confirming before
   `reports/REPRODUCTION_LOG.md` item 2 can start.
10. **Whether TRACE (thetrace.app) is still distributed on any app store** — its own
    press-page domain now 301-redirects to an unrelated mahjong storefront
    (`competitors/COMPETITOR_RESWEEP.md` §1.1); the strongest-named prior art in the
    gender-affirming-care category may already belong on a kill list, not a competitor map.
11. **The OpenCap validation paper's exact test-retest figures** — flagged in both
    `datasets/DATASETS_AND_BENCHMARKS.md` and `expansion/MISSING_CATEGORIES_AND_SATURATION.md`
    §2.3 as the one place a real, public, markerless-system repeatability number might exist,
    and never actually extracted from the primary paper in either research pass.
12. **Every anticipated-expiration date in `patents/FREEDOM_TO_OPERATE_SURVEY.md`** — Google
    Patents' field, explicitly not cross-checked against USPTO Patent Center; §7 of that
    document shows two patents sharing a 2005 priority with expiry dates four years apart
    and unresolved.

## 7. Accessed-date convention, and why licences/APIs need re-checking at decision time

Unless a document states otherwise inline, every "accessed" stamp in this corpus reads
**2026-08-28** — the corpus was produced in a single continuous research programme dated to
that day, and per-claim accessed dates were preserved only where a document explicitly
fetched something on a different date (rare; called out inline when it happens). Treat
2026-08-28 as the corpus's epoch, not as evidence of ongoing freshness.

This matters concretely, not as a formality: licence terms, model-weight availability, and
API surfaces are the fastest-moving facts in this entire corpus. The programme itself
documents this happening in real time — Epic acquired Meshcapade in April 2026, closing off
the one commercial path to SMPL/SMPL-X licensing that existed before; HuggingFace `license:`
tags and GitHub licence badges were independently found wrong for at least five actively
maintained repositories (§3 above); DINOv3's terms and gated-download status are newer and
stricter than DINOv2's; and Google's Storage Buckets API, Safari's storage-eviction
heuristics, and iOS's PRF/WebAuthn support are all explicitly named as things that could
change on either platform's next release with no changelog entry the corpus would see. **Any
claim in this corpus that is licence-critical, patent-critical, or API-availability-critical
must be re-verified at the moment it becomes load-bearing for a real decision — not trusted
because it was true on 2026-08-28.** The one component of this corpus built to make
re-verification cheap and repeatable is `brownfield/probes/verify-licenses.sh`; extending
that script, rather than re-reading prose, is the recommended way to re-check licence claims
going forward.

## 8. Sources

This document is a synthesis of the corpus's own self-description rather than a source of
new claims; every factual assertion above cites the specific sibling document it is drawn
from, inline. The three documents most load-bearing for this provenance account are:
`brownfield/DOSSIER_TEMPLATE.md` (the contract every dossier follows),
`brownfield/expansion/MISSING_CATEGORIES_AND_SATURATION.md` (the adjudication and saturation
ratings), and `brownfield/patents/FREEDOM_TO_OPERATE_SURVEY.md` §0 (the most explicit
statement anywhere in the corpus of what a document of this kind is and is not competent to
claim — a model worth reading once for how to write everything else in this workspace).
