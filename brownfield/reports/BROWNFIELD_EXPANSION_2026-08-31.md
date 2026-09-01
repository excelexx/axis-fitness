# Brownfield expansion — 250 repositories, 112 papers

Accessed 2026-08-31. Every row is in `reports/SOURCE_CATALOG.json` and is
re-checkable with `probes/verify-sources-2026-08-31.sh --papers`, which passes
on all 453 rows carrying that date stamp (321 repository rows, 132 literature
rows — this pass's 362 plus the 91 from earlier the same day).

The catalogue went from 415 rows to 777.

Done in two sweeps. The first went deep on the measurement pipeline —
capture quality, skin colour, landmarks, registration, statistics. The second
went wide, across every functional area the app actually has: identity and the
keychain, the vault and its export formats, the judge transport and its model
clients, the SwiftUI surface, accessibility, testing, health data, the build
toolchain, and presentation-attack detection.

## What was actually verified, and what was not

This matters more than the count, so it comes first.

**Verified, first-hand, by API:**

- Every repository resolves. All 250 were fetched from the GitHub REST API;
  the SPDX licence, the last-push date and the archived flag in each row are
  what the API returned, not what a README or a search result claimed. Six
  slugs in the first sweep silently redirected to a rename (`ChartsOrg/Charts`,
  `sktime/sktime`, `jeffffffli/HybrIK`, `giakoumoglou/pyfeats`,
  `yfeng95/PRNet`, `610265158/face_landmark`) and nine more did in the second
  (`shap/shap`, `meta-pytorch/captum`, `onnxsim/onnxsim`, `swiftlang/swift-format`,
  `swiftlang/swift-markdown`, `swiftlang/swift-syntax`, `ervwalter/trendweight`,
  `argmaxinc/argmax-oss-swift`, `iwill/generic-json-swift`); the rows record
  where they resolved to. One resolved to an obituary: Google's Swift SDK is now
  `google-gemini/deprecated-generative-ai-swift`, archived — which is itself
  evidence for `docs/JUDGE.md`'s decision to hand-write provider adapters.
- Every citation resolves. All 112 were looked up through PubMed E-utilities,
  Crossref or the arXiv API and the title, year and venue in each row are what
  that service returned. Nothing here was written from memory — four of the
  first-pass lookups came back as the *wrong* paper (BlazeFace, ZoeDepth,
  BRISQUE, SSIM all matched a same-titled or citing work) and were re-queried
  until the identifier matched the intended paper. BlazeFace was **dropped**
  after a second attempt still returned a citing work: a missing row is better
  than a wrong citation, and this corpus is read by agents who will not check.

**Not verified, and marked as such in every row:**

- **No full text was read.** Every literature row says so in its
  `repeatability` field. There is not a single extracted accuracy, ICC or
  agreement number from this pass, because extracting one would mean claiming
  to have read a paper that was only cited. The rows are a reading list with
  provenance, not evidence.
- **Licences were machine-read only.** `NOASSERTION` on 39 rows means GitHub
  could not classify the LICENSE file, not that there is no licence. Those are
  YELLOW and must be read by hand before anything is lifted.
- **Model weights were not re-read.** Twelve of the 18 RED rows are RED because the code
  licence and the weights licence differ — the trap `README.md` names as the
  most common in this domain. That judgement is tagged `[inference]` from
  general knowledge of those projects, *not* from re-reading their terms on
  this pass. Re-read before betting on any of them.

## The finding that changes what to build next

**Our erythema index is not invariant to the thing that varies most between
sessions, and there are five repositories that address exactly that.**

`SkinFeatureExtractor` computes an optical-density ratio of channel logarithms.
Scaling all channels by *k* shifts it identically on both sides, so a global
exposure change cancels — which is why the injected-flush probe survived an
exposure sweep. A *channel-wise* scale does not cancel, and channel-wise
rescaling is precisely what automatic white balance does between one capture
and the next, on the same phone, in the same room, at a different time of day.

Nothing in the app estimates or records the illuminant. The
`mahmoudnafifi/*` cluster is five repositories from one group that do:
`WB_sRGB` corrects an already-sRGB image after the fact (which is the only case
we have — we never see raw), `CIE_XYZ_NET` unprocesses toward a
device-independent space, `C5` handles the cross-camera case that matters
because our corpus spans phone models, and `WB_color_augmenter` generates
realistic white-balance errors, which makes it a **test** rather than a
feature: it can answer whether a skin metric survives a WB shift the same way
`VerifyAgainstPhotographs` already perturbs exposure. That is the cheapest of
the five to act on and the one that produces a number rather than a hope.

The supporting literature is in the catalogue under `capability: skin` —
notably PMID 20923467 on what a camera pipeline does to a skin-colour number,
and PMID 8024803 comparing narrow-band reflectance against tristimulus
colorimetry, which is the honest statement of what three channels can recover.

## The paper that should be read before the next judge feature

**PMID 40870387 — "Clinical Failure of General-Purpose AI in Photographic
Scoliosis Assessment: A Diagnostic Accuracy Study" (2025).**

A general-purpose model, an ordinary photograph, a plausible-looking severity
number, and it does not hold up. That is this product's failure mode written
out as a study in an adjacent domain. PMID 42027406 is the same shape without
the AI: visual assessment of foot posture correlating poorly with the
radiographic measurement.

Four more rows under `capability: judge` measure where these systems break
rather than where they work — generalisation across populations (41470188),
skin-tone bias and an attempted remedy (42386833), a general multimodal model
against task-specific ones (41411218), and a prospective rather than
retrospective evaluation of a shipped consumer app (41701029).

## Optical measurement through skin carries a pigmentation-dependent bias

Four rows (PMIDs 36370242, 41045137, 42025790, 42664382) are pulse oximetry,
not dermatology. They are catalogued because they are the cleanest available
demonstration that an **optical measurement through skin** is biased by
pigmentation — laboratory, systematic, prospective and field, in that order.

Our erythema index is an optical measurement through skin. We have never
checked whether it behaves differently across skin tones, and we have no
corpus that would let us. That is a gap, and it is now written down.

## Where the 250 repositories sit

| Capability | Repos | The ones worth acting on first |
| --- | --- | --- |
| infra-runtime | 103 | `yonaskolb/XcodeGen` (already load-bearing here); `swiftlang/swift-syntax` and `jpsim/SourceKitten` — the home-grown gates parse Swift with regexes today, which is why the shim checker compares field *names* and not types; `nalexn/ViewInspector` and `cashapp/AccessibilitySnapshot` close the gap between "compiles", "is reachable" and "renders the right thing" |
| statistics | 28 | `deepcharles/ruptures`, `zhaokg/Rbeast`, `hildensia/bayesian_changepoint_detection` — "when did this start changing" is a question a trend line cannot answer; `uncertainty-toolbox` would say whether our confidence numbers are calibrated, which nobody has ever checked; `fairlearn` is what would answer the skin-tone question below |
| capture | 26 | `pterhoer/FaceImageQuality` (SER-FIQ) asks whether a face image is *usable for comparison*, which is our question; `minivision-ai/Silent-Face-Anti-Spoofing` is the literature-backed version of the screen detector we already ship; `devicekit/DeviceKit` because we do not record which device took a capture and two phones are two instruments |
| face | 22 | `vitoralbiero/img2pose` and `thohemp/6DRepNet` — pose *without* landmarks, and our two worst shipped defects were both pose derived from landmark geometry |
| body | 20 | `DavidBoja/SMPL-Anthropometry` for its measurement *protocol*, which names where a circumference is taken — the ambiguity that makes body numbers unrepeatable; `ervwalter/trendweight` is this product's whole thesis in one measurand |
| skin | 17 | the `mahmoudnafifi/*` white-balance cluster, above |
| registration | 12 | `zju3dv/LoFTR` matches low-texture surfaces, and skin is low-texture; `matejak/imreg_dft` is the small classical rigid pre-alignment that probably comes first |
| judge | 11 | `MacPaw/OpenAI` and `jamesrochabrun/SwiftAnthropic` as maintained references for request shapes our adapters build by hand — especially the vision message format, where an adapter silently sends the wrong thing; `ggml-org/llama.cpp` is the only route to a judge that never egresses |
| segmentation / depth | 11 | mostly recorded for completeness |

Licence split: 193 GREEN, 39 YELLOW (unclassified LICENSE, must be read by hand),
18 RED (12 research-only weights, 6 GPL/AGPL).

Verdicts: 159 ASSESS, 31 TRIAL, 23 HOLD or HOLD-abandoned, 12
REJECT-weights-ASSESS-code, 10 ADOPT or ADOPT-reference, 15 other REJECT.

Roles: 98 `ship-ios`, 84 `offline-tooling`, 51 `port-reference`, 14 `prior-art`,
3 `dataset`.

The 112 papers sit under skin (42), capture (16), statistics (14), face (10),
judge (8), body (6), registration (4), depth (3), infra-runtime (3),
segmentation (2), feet/posture (2) and hair (2).

## What the second sweep added that the first could not see

The first sweep followed the measurement pipeline. The second followed the
*app*, and three things fell out of it that a pipeline-shaped search misses.

**An AGPL trap with an easy export path.** `ultralytics/yolov5` is AGPL-3.0 and
ships a Core ML export. Nothing stops someone converting a model and shipping
it; the licence comes with it. It is RED and recorded precisely because it is
easy to adopt by accident.

**Two crash/analytics SDKs that would break a privacy promise rather than a
licence.** `getsentry/sentry-cocoa` and `PostHog/posthog-ios` are both
permissively licensed and both capable of capturing a screenshot or a view
hierarchy. On an app holding intimate photographs that is not a configuration
detail, it is the whole of `SECURITY.md`. They are `HOLD-legal-review`, not
GREEN, and the reason is in the row.

**A vendor SDK that died.** Google's Swift generative-AI SDK now resolves to
`google-gemini/deprecated-generative-ai-swift`, archived. `docs/JUDGE.md`
already argues for hand-written provider adapters; this is the evidence.

## A defect in the corpus's own documentation

`CAPABILITY_MATRIX.md` opened by calling `SOURCE_CATALOG.json` a companion
holding the "same rows". It was not true, and had not been since the day the
matrix was written: the matrix holds 399 curated rows fixed at 2026-08-28 and
the catalogue kept growing past it — by 453 rows before this was noticed.

The matrix's eighteen curated sections have judgement in them and are not
regenerable, so the fix is not to regenerate them. It is the same fix the
refusal list got: **the part that can be mechanical is now generated.** §19 is
written by `probes/generate_matrix_appendix.py` from the JSON, and
`probes/check-matrix-appendix.sh` regenerates and diffs it, so a row added to
the catalogue without reaching the matrix is a failing check. Both directions
are negative-controlled — it catches a hand-edit inside the block and a
catalogue-only addition.

The same read surfaced a second staleness: sections 12, and parts of 1 and 10,
evaluate browser/WASM/npm options for the React web app archived at
`web-final`. Per `CLAUDE.md`'s fix-or-flag rule the rows are kept — the colour
science and EXIF provenance reasoning is still good — but the header now says
plainly that no browser or npm row describes a shipping dependency, and that
ADOPT in those rows means "adopt for a product that no longer exists".

## Four things this pass deliberately did not do

1. **It did not add a repository because it was popular.** Twenty verified
   candidates were dropped for carrying no algorithm this app would migrate —
   `pandas`, `tqdm`, `rich`, `astropy`, `xarray`, `lifelines`, `mne-python`,
   `ImageMagick`, `nipype`, speech and image-generation models, and a handful
   of SwiftUI ornaments. `seaborn/seaborn` was dropped as a 41-star duplicate
   of `mwaskom/seaborn`. A dependency list is not a brownfield corpus, and the
   count was never the point.
2. **It did not write a performance number for anything.** Every repo row says
   `repeatability: NOT MEASURED` and every paper row says the full text was not
   read. Both are true, and both are more useful to the next agent than a
   confident summary would be.
3. **It did not re-walk what was already there.** All 250 repositories are
   absent from the 82 GitHub slugs the catalogue already held, and the
   identifiers are absent from the 8 arXiv IDs and 9 PMIDs already recorded.
   Seven candidates turned out to be duplicates on verification and were
   dropped rather than filed twice.
4. **It did not record a citation it could not confirm.** BlazeFace is missing
   from this corpus because two lookups returned a citing work rather than the
   paper. A gap a later agent can fill beats a row they would have to discover
   was wrong.

## A defect found in the corpus tooling itself

`probes/verify-sources-2026-08-31.sh` reported a transient Crossref HTTP 429 as
`did not resolve` — indistinguishable, in its output, from a dead DOI. A full
run of 113 literature rows reliably trips Crossref's burst limit, so six rows
failed and a re-run silently cleared them: a flaky check, which is a check
nobody ends up believing. It now retries only on 429, with backoff, and it
learned to resolve `pmid:` identifiers, which two rows need because older
journal articles often have no DOI at all.
