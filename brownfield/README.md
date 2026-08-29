# Brownfield workspace

Research artefact for the **universal longitudinal human measurement system**.
Not application code. Nothing in here ships; `src/` is the product.

The question this workspace answers: **how much of the eventual product can be
assembled from technology that already exists**, and where is the true residual
that we have to invent.

## Read in this order

1. `BROWNFIELD_MASTER_INDEX.md` — canonical entry point, written last.
2. `STATE.md` — where the programme currently stands, what is done, what is next.
3. `reports/` — the synthesis documents (leverage map, recommended stack,
   build-vs-buy, longitudinal measurement, capture friction, open gaps).
4. `capabilities/<area>/` — the per-surface dossiers. These are the primary
   evidence; the synthesis documents are derived from them and cite them.

## Layout

| Path | Contents |
| --- | --- |
| `capabilities/` | Per-surface dossiers. One file per research surface, following `DOSSIER_TEMPLATE.md`. |
| `competitors/` | Vendor and consumer-product mining, including user-reported friction. |
| `licenses/` | Licence, model-weight, patent and regulatory audit. |
| `datasets/` | Dataset inventory and benchmark-harness design. |
| `reports/` | Cross-cutting synthesis. |
| `decisions/` | Selection records: what was chosen over what, and why. |
| `rejected/` | Kill list, so a future agent does not re-walk a dead branch. |
| `repos/` | Cloned upstream source. Git-ignored. Never edited in place — probes live in `probes/`. |
| `papers/` | Openly-available PDFs and citation metadata. PDFs git-ignored. |
| `sdk-docs/`, `model-cards/`, `patents/` | Preserved primary sources. |
| `probes/`, `benchmarks/` | Our own reproduction probes and bake-off harness. |

## Rules that make this workspace worth having

- **Provenance or it did not happen.** Every load-bearing claim carries a URL and
  an accessed date, and is tagged `[vendor]` / `[paper]` / `[independent]` /
  `[anecdotal]` / `[inference]`. These are never blurred together.
- **A vendor number is never written as a fact.** It is written as
  *"vendor claims X under protocol Y"*, and if an independent study disagrees,
  both survive in the document.
- **Absolute accuracy and longitudinal repeatability are different numbers.**
  The second one is the one this product lives on, and it is usually missing from
  the literature. Where it is missing, the dossier says so explicitly rather than
  quietly substituting the first.
- **Code licence and model-weights licence are separate fields.** A permissive
  repo shipping research-only weights is the single most common trap in this
  domain.
- **Rejections are recorded with reasons.** A dead branch that is not written
  down gets rediscovered by the next agent at full cost.

## Status

See `STATE.md`. Written by the discovery programme started 2026-08-28.
