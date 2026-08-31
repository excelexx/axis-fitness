# Skin ecosystem — the build inputs, verified first-hand

**Accessed:** 2026-08-31. **Rows added:** 91 (71 repositories, 20 papers).
**Re-run:** [`probes/verify-sources-2026-08-31.sh`](../../probes/verify-sources-2026-08-31.sh).

---

## 1. Scope

`SKIN.md` asks *what could we buy or copy to measure skin?* and answers it against
commercial vendors. This dossier asks the narrower question that came after: **the skin
surface shipped — what were its actual inputs, and what is the licence and health of each?**
It catalogues the open-source repositories and the literature that a Swift on-device skin
pipeline either draws on, deliberately rejects, or would have to reckon with next.

Every row was fetched from a primary API this session — the GitHub REST API for repository
state, `LICENSE`/`README` text where the API returned no SPDX match, and Crossref or the
arXiv Atom API for every paper. Nothing here is recalled.

**Not covered.** No repository was cloned, no model downloaded, and nothing was executed or
benchmarked, so there is not one accuracy or latency number in this file that was produced
here. Vendor and commercial candidates stay in `SKIN.md`. The body, hair and feet surfaces
are touched only where a row happened to be adjacent; they are not swept.

**Why this file exists at all.** `STATE.md` §"Known weaknesses" opens with *"Almost nothing
here is first-hand. One probe, 24 artefacts."* These 91 rows are first-hand, and the probe
above is what makes that checkable instead of a claim.

---

## 2. Candidate table

Full rows are in [`reports/SOURCE_CATALOG.json`](../../reports/SOURCE_CATALOG.json)
(filter `claims[].accessed == "2026-08-31"`). The distribution, which is the finding:

| Cut | Count | |
| --- | ---: | --- |
| Repositories catalogued | 71 | |
| Papers catalogued | 20 | 7 implemented in shipped Swift |
| **Licence GREEN** | **32** | unambiguously usable in a paid closed-source iOS app |
| Licence YELLOW | 29 | code clean, weights unverified or bespoke terms |
| Licence RED | 10 | disqualifying as things stand |
| Could link into the iOS binary | **7** | of 71 |
| Read-and-port references | 33 | |
| Developer-machine tooling only | 16 | |
| Not pushed in 12 months, or archived | 23 | |

A `role` field was added to these rows. It is not in `DOSSIER_TEMPLATE.md`'s vocabulary
because the template predates the product being native iOS, and without it every Python
repository in the catalogue reads as a build candidate when none of them can ever ship.

`role ∈ {ship-ios, port-reference, offline-tooling, dataset, prior-art}`

---

## 3. Per-candidate detail

### 3.1 The finding: reading the licence badge gives the wrong answer 26 times out of 71

Taking each repository's SPDX field from the GitHub API — the licence shown on the repo
page, and the one a dependency scanner reports — yields **56 GREEN of 71**. Asking the
separate question `DOSSIER_TEMPLATE.md` demands, *what are the **weights** licensed under*,
drops that to **32**. Twenty-six rows moved; two moved to RED.

This is the SMPL trap the template names, and it is not rare. It is the **majority** of the
model repositories examined here.

- **`face.insightface` — the trap, now cryptographically enforced.**
  `README.md` §License states the code is MIT with *"no limitation for both academic and
  commercial usage"*, and two lines later that the training data *"and the models trained
  with these data"* are for **non-commercial research purposes only** — explicitly including
  models auto-downloaded by the Python package. The repository now ships signed model
  licences: `server/backend/insightface_server/licensing/defaults/buffalo_l/MODEL.LICENSE`
  is a JSON document with `"grant": "non-commercial"` and an ed25519 signature, alongside a
  trusted public key. `pip install insightface`, use the default `buffalo_l` pack, ship it,
  and you have violated the weights licence while every automated check reports MIT.
  *[independent — LICENSE/README text, repos/deepinsight/insightface, 2026-08-31]*
  **Verdict: REJECT-weights-ASSESS-code.**

- **`face.deep3dfacerecon-pytorch` — MIT code, and the licence-bearing part is not in the
  repo.** The 3DMM basis (Basel Face Model) is fetched separately under academic terms. The
  MIT badge covers the code that is useless without it. **HOLD.**

- **`depth.ml-depth-pro`, `infra-runtime.ml-ane-transformers` — Apple sample-code licence.**
  Read from `LICENSE`: permissive redistribution in source and binary, with or without
  modification. But it is bespoke and grants no patents explicitly, and the Depth Pro
  *weights* come from an Apple CDN under terms the repository does not restate. YELLOW, not
  GREEN, and a lawyer's question rather than an engineer's.

### 3.2 Datasets: the two obvious ones are both non-commercial

- **`datasets-skin.fitzpatrick17k` — CC BY-NC-SA 3.0.** The reflex choice for skin-tone-
  diverse dermatology data. Non-commercial **and** share-alike, so it is disqualified for a
  paid product twice over — and share-alike would reach any derivative. There is no
  `LICENSE` file; the terms are in README §Licensing only. Its images are re-hosted from
  Atlas Dermatologico and DermaAmin, whose own terms the README does not restate, so the
  provenance chain is not closed even for research use.
  **REJECT-commercial-ASSESS-research.**

- **`datasets-body.coco-wholebody` — the README contradicts itself.** It states the
  annotations are *"licensed under a Creative Commons Attribution 4.0 License"* while the
  hyperlink behind that phrase points at `licenses/by-nc/4.0/legalcode`, and the same
  sentence says the dataset is **ONLY** for research and non-commercial use, with a contact
  address for commercial licensing. The prose and the link disagree; only the restrictive
  reading is safe. **REJECT-commercial.** *[independent — README, 2026-08-31]*

- **`datasets-skin.isic-cli` — Apache-2.0, and that tells you nothing about the data.**
  The downloader is cleanly licensed; the archive it downloads is licensed per collection
  (CC-0, CC-BY, and CC-BY-NC all appear in ISIC). A GREEN row for a tool is not a GREEN row
  for its output. **ASSESS-tool-REJECT-assumption.**

### 3.3 Two well-known repositories are archived

- **`capture.albumentations` — ARCHIVED 2025-06-25 at 15,315 stars.** Still the most-cited
  augmentation library; no longer accepting fixes.
- **`depth.midas` — ARCHIVED**, last push 2024-08-23. Superseded by Depth Anything V2, and
  relative-depth-only regardless.

Twenty-three of 71 rows are archived or have had no push in twelve months. Recorded per row
in `maintained.last_push`, and re-checked by the probe.

### 3.4 The structural finding: the ecosystem is Python and the product is Swift

Only **7 of 71** repositories could be linked into the iOS binary at all, and five of those
are runtimes or small utilities rather than capability. Thirty-three are `port-reference` —
their value is the algorithm, read and reimplemented, not the dependency.

That is not a complaint; it is what determines how this catalogue should be used. The
correct question about `scikit-image` is not *"should we adopt it?"* — it cannot be adopted
— but *"does `SkinMorphology.swift` agree with it?"* Two rows are marked
`ADOPT-reference-REJECT-runtime` on exactly that basis:

- **`infra-runtime.scikit-image`** — the clearest readable source for the morphology and
  ridge filters the skin pipeline reimplements.
- **`skin.colour`** (colour-science) — authoritative CIE implementations. `SkinColor.swift`
  computes Lab and ITA° by hand and has never been diffed against it. That diff is a
  half-day and would either confirm the colour maths or find a real bug; today the answer is
  `NOT MEASURED`.

- **`statistics.pingouin` — GPL-3.0.** `REJECT-license-ASSESS-reference`: read its ICC
  implementation, do not link it. It is the clearest reference for Koo & Li's forms.

### 3.5 Literature — 7 of 20 papers are running code

The papers were selected by walking the shipped skin pipeline and asking what each step is
an implementation *of*. Each row records its status in this repository:

| Paper | Where it runs |
| --- | --- |
| Frangi et al. 1998, multiscale vessel enhancement | `SkinMorphology.swift` |
| Chardon et al. 1991, ITA° typology | `SkinColor.swift` |
| Dawson et al. 1980, skin light absorption | `SkinColor.swift` |
| Baumann 2008, 16-type framework | `SkinTypeResult.swift`, `SkinModel.swift` |
| Guo et al. 2017, calibration / temperature scaling | `SkinTraining.swift` |
| Geifman & El-Yaniv 2017, selective classification | `SkinModel.swift` abstention |
| Kirkpatrick et al. 2016, elastic weight consolidation | `SkinPersonalisation.swift` |

Three rows are worth more than their citation:

- **Fitzpatrick 1988 is catalogued as a boundary, not a feature.** The phototype scale is a
  **sun-reactivity questionnaire** — how does your skin respond to first summer exposure —
  not a colour measurement. It cannot be read off a photograph. Binning ITA° and labelling
  the bins "Fitzpatrick type" is a category error, it is what most consumer skin apps do,
  and this product deliberately does not: the scale is recorded here so the next agent does
  not add it as an output believing it to be a measurement.

- **Clarys et al. 2000 bounds what this app may claim.** It compares three *dedicated
  clinical colour instruments* and finds they disagree with one another. If purpose-built
  hardware does not agree with itself, no single device is available as ground truth, and
  the honest ceiling for a phone camera is set below that disagreement — not above it.

- **Esteva et al. 2017 is catalogued as out of scope by design.** Dermatologist-level
  classification is a *disease* result on curated clinical images. Nothing in this product
  is a diagnostic claim, and `SkinSafety` maintains a refusal list for precisely this
  boundary. The row exists so that the boundary is written down with its citation.

Two more are the instruments the corpus keeps saying it lacks: **Bland & Altman 1986**
(agreement between two methods) and **Koo & Li 2016** (which ICC form to report). Both are
`NOT IMPLEMENTED`, because the study `STATE.md` says everything funnels into has still not
been run. Cataloguing them does not move that; it just means the next person does not have
to find them.

---

## 4. Compositions

- **BEST MONOLITHIC** — none. No single repository here does skin typing on iOS. The nearest
  is a commercial SDK in `SKIN.md`, and all of those are cloud-only.
- **BEST COMPOSED** — what already ships: Vision for landmarks, hand-written Swift for
  colour and morphology, a small net over engineered features. This catalogue found nothing
  that would replace a component of it under a licence that permits shipping.
- **BEST COMMERCIAL MVP** — unchanged from `SKIN.md`; nothing here competes.
- **BEST OPEN SELF-HOSTED** — `face-parsing.PyTorch` + `colour` + `scikit-image` on a
  server, if the product ever grows one. Weights licence for face-parsing is UNVERIFIED and
  would need checking first.
- **BEST MOBILE** — the OS primitives. Vision detects faces and landmarks on device, free,
  with no weights licence to audit. Three catalogued repositories (`face-alignment`,
  `retinaface`, and most of `deepface`) are marked
  `REJECT-worse-than-OS-primitive` for that reason.

---

## 5. Longitudinal verdict

**Nothing in this contribution improves longitudinal repeatability, and it should not be
read as if it did.** Every row carries `repeatability: NOT MEASURED`, and that is accurate:
these are build inputs, not instruments that were benchmarked here.

The dominant error term for a skin measurement over weeks remains illumination, and the
literature added here sharpens rather than softens that. Gijsenij et al. 2011 concludes that
no colour-constancy algorithm wins across datasets — so the single cast correction in
`SkinColor.swift` is a choice, not a solution. The 2001 wrinkle-assessment survey records
that image-analysis wrinkle scores are exquisitely sensitive to illumination *angle*, which
is the same failure the synthetic fixture found empirically when a highlight rim was read as
a valley. Two independent directions, one conclusion: **the capture-quality gate is upstream
of every number this surface produces**, and it is still item 2 on `STATE.md`'s unstarted
list.

Bias stability is unknown because nobody has taken the reading.

---

## 6. Kill list

- `face.openface` — licence. LICENSE text restricts to non-commercial academic use.
- `face.deca` — licence. Non-commercial research, code and weights.
- `face.insightface` — research-only weights, cryptographically asserted, under an MIT badge.
- `capture.iqa-pytorch` — licence. Research-only, despite being the broadest NR-IQA collection.
- `body.openpose` — licence. Commercial use requires a paid CMU licence.
- `depth.instant-ngp` — licence. NVIDIA Source Code License, non-commercial; also multi-view.
- `segmentation.ultralytics` — licence. AGPL-3.0 is disqualifying for a shipped closed binary.
- `segmentation.robustvideomatting` — licence. GPL-3.0.
- `infra-runtime.libvips` — licence. LGPL-2.1; dynamic-link only, awkward for an App Store binary.
- `datasets-skin.fitzpatrick17k` — licence. CC BY-NC-SA 3.0, and unclosed image provenance.
- `datasets-body.coco-wholebody` — licence. CC BY-NC 4.0; README prose unreliable.
- `face.deepface` — wrong problem. Identity recognition, plus an egress and privacy liability.
- `face.face-alignment`, `face.retinaface` — worse than the OS primitive.
- `infra-runtime.wandb` — would send training data off-machine for no benefit at this scale.
- `capture.albumentations`, `depth.midas` — abandoned (archived).

---

## 7. Open gaps

1. **`SkinColor.swift` has never been diffed against `colour-science`.** Half a day; either
   confirms the CIE maths or finds a real bug. Highest value-per-hour item here.
2. **Weights licences are UNVERIFIED on 29 rows.** They were marked YELLOW rather than
   guessed. Any row that becomes load-bearing needs its weights terms read before it ships.
3. **No accuracy or latency number was produced.** This catalogue says what may be used, not
   what works. That gap is deliberate and is the next acquisition step, in the order
   `STATE.md` mandates.
4. **The capture-quality gate still does not exist.** Two independent lines of evidence here
   point at it, and `piq` plus `sewar` are catalogued as the reference implementations for
   BRISQUE/NIQE if it is built.
5. **The duplicate-capture instrument does not exist.** LPIPS is catalogued as the candidate
   distance for it; `STATE.md` item 6 says it harvests per-user noise for free.
6. **This dossier is not a freedom-to-operate opinion**, and reading LICENSE files is not
   legal advice. `patents/FREEDOM_TO_OPERATE_SURVEY.md` remains the map for one.

---

## 8. Sources

Every claim in §1–§7 is either sourced from a row in
[`reports/SOURCE_CATALOG.json`](../../reports/SOURCE_CATALOG.json) — each carrying its own
URL, identifier and `accessed: 2026-08-31` — or is tagged `[inference]` in place.

Primary sources used, all fetched 2026-08-31:

- GitHub REST API `repos/{owner}/{repo}`, `/commits`, `/releases/latest`, `/contents/{path}`
  — repository state, SPDX licence field, and raw LICENSE/README text for the eleven
  repositories where the API returned no SPDX match.
- Crossref REST API — 13 DOIs.
- arXiv Atom API — 7 arXiv identifiers.
- `probes/verify-sources-2026-08-31.sh` — re-runs the repository checks and, with
  `--papers`, re-resolves all 20 identifiers. Run 2026-08-31: **71/71 repository rows
  matched**. Negative-controlled against three planted faults (a falsified licence, a
  falsified archived flag, a falsified DOI); all three were caught.

**One row is knowingly incomplete.** `skin.objective-wrinkle-assessment`
(`doi:10.1201/9780824741396-71`, 2001) resolves, but Crossref returns no author list for it.
The row records `AUTHOR LIST UNVERIFIED` in its claim rather than an inferred name.
