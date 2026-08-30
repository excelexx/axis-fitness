# Dossier contract (every capability file MUST follow this)

Each capability dossier is one Markdown file at
`brownfield/capabilities/<area>/<AREA>.md`. It contains, in order:

## 1. Scope
One paragraph: which slice of the product this capability covers, and the
boundary against neighbouring capabilities (say explicitly what you did NOT
cover so the next agent knows).

## 2. Candidate table
One row per candidate. Keep it to candidates that genuinely survived triage —
a long tail of dead repos belongs in §6, not here.

| Name | Kind | Input | Output | Platform | License (code / weights) | Maintained | Verdict |

Kind ∈ {os-api, oss-repo, oss-model, commercial-sdk, commercial-api, paper-only, dataset}
Platform ∈ any of {ios, android, browser, server-gpu, server-cpu}
Verdict ∈ {ADOPT, TRIAL, ASSESS, HOLD, REJECT} (Thoughtworks radar semantics)

## 3. Per-candidate detail
For each ADOPT/TRIAL candidate, a subsection answering as many of the mandate's
30 questions as the evidence supports. MUST include:

- canonical URL, and repo commit SHA / package version / SDK version / OS version
- accessed date (ISO)
- accuracy claims, each tagged `[vendor]`, `[paper]`, `[independent]`,
  `[anecdotal]`, `[inference]`, or `[implementation]`

  `[implementation]` means: sourced from code that ships in this repository,
  re-readable at the path given, and verifiable by running `make verify`. It is
  the strongest tag available and the only one that does not need an external
  URL — but it may only describe *what the code does*, never how well it works.
  A behaviour is `[implementation]`; an accuracy figure never is.
- **repeatability / test-retest / TEM / CV / smallest-detectable-change** if any
  exists anywhere in the literature — this is the number we actually care about.
  If none exists, write `REPEATABILITY: no published data found` explicitly.
  If none exists *and nobody has measured it here either*, write
  `REPEATABILITY: NOT MEASURED`. Do not silently omit it, and never substitute
  an absolute-accuracy number.

  Write the bare marker, not a softened phrase. A later agent reading "limited
  data available" will carry it forward as weak evidence; reading `NOT MEASURED`
  it carries forward nothing, which is correct.
- model size, latency, hardware
- known failure modes
- capture friction: number of views, seconds of user effort, hardware needed
- what portion of OUR product it eliminates, and what remains unsolved after it

## 4. Compositions
`BEST MONOLITHIC` / `BEST COMPOSED` / `BEST COMMERCIAL MVP` / `BEST OPEN
SELF-HOSTED` / `BEST MOBILE`, with a one-line justification each. Omit a slot
only if the distinction is genuinely meaningless here, and say so.

## 5. Longitudinal verdict
Would this detect a small within-person change over weeks? What is the dominant
error term (pose / lighting / focal length / segmentation / expression /
hydration / init)? Is the bias stable (fine) or drifting (fatal)?

## 6. Kill list
Rejected candidates, one line each: `NAME — reason`. Reasons from the mandate's
taxonomy (license, abandoned, unreproducible, temporal instability, friction,
studio hardware, price, no metric scale, research-only weights, worse than OS
primitive, dependency hell).

## 7. Open gaps
What remains genuinely unsolved in this area after brownfielding everything above.

## 8. Sources
Every URL cited, with accessed date. No claim in §1–§7 may lack a source here,
except claims explicitly tagged `[inference]`.

---

## Hard rules

- NEVER write a vendor number as fact. Write `Vendor claims X under protocol Y
  [vendor, url, date]`. If an independent study disagrees, keep BOTH.
- NEVER conflate absolute accuracy with longitudinal repeatability.
- NEVER recommend a repo without checking last-commit date and open-issue health.
- Code license and model-weight license are SEPARATE fields. Many permissive
  repos ship non-commercial weights (SMPL family is the canonical trap).
- If you could not verify something, say `UNVERIFIED` rather than guessing.
- Prefer primary sources: official docs, the paper itself, the LICENSE file in
  the repo, the store listing. Blog posts are last resort and must be labelled.
