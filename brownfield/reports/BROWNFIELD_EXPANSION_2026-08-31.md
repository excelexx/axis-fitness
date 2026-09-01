# Brownfield expansion — 113 repositories, 93 papers

Accessed 2026-08-31. Every row is in `reports/SOURCE_CATALOG.json` and is
re-checkable with `probes/verify-sources-2026-08-31.sh --papers`, which passes
on all 297 rows carrying that date stamp (184 repo rows, 113 literature rows —
this pass's 206 plus the 91 from earlier the same day).

The catalogue went from 415 rows to 621.

## What was actually verified, and what was not

This matters more than the count, so it comes first.

**Verified, first-hand, by API:**

- Every repository resolves. All 113 were fetched from the GitHub REST API;
  the SPDX licence, the last-push date and the archived flag in each row are
  what the API returned, not what a README or a search result claimed. Six
  slugs silently redirected to a rename (`ChartsOrg/Charts`, `sktime/sktime`,
  `jeffffffli/HybrIK`, `giakoumoglou/pyfeats`, `yfeng95/PRNet`,
  `610265158/face_landmark`); the rows record where they resolved to.
- Every citation resolves. All 93 were looked up through PubMed E-utilities,
  Crossref or the arXiv API and the title, year and venue in each row are what
  that service returned. Nothing here was written from memory — four of the
  first-pass lookups came back as the *wrong* paper (BlazeFace, ZoeDepth,
  BRISQUE, SSIM all matched a same-titled or citing work) and were re-queried
  until the identifier matched the intended paper.

**Not verified, and marked as such in every row:**

- **No full text was read.** Every literature row says so in its
  `repeatability` field. There is not a single extracted accuracy, ICC or
  agreement number from this pass, because extracting one would mean claiming
  to have read a paper that was only cited. The rows are a reading list with
  provenance, not evidence.
- **Licences were machine-read only.** `NOASSERTION` on 27 rows means GitHub
  could not classify the LICENSE file, not that there is no licence. Those are
  YELLOW and must be read by hand before anything is lifted.
- **Model weights were not re-read.** Twelve rows are RED because the code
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

## Where the 113 repositories sit

| Capability | Repos | The ones worth acting on first |
| --- | --- | --- |
| infra-runtime | 29 | `ml-explore/mlx-swift`; `apple/swift-collections`, `swift-argument-parser`, `swiftlang/swift-testing`, `weichsel/ZIPFoundation` (all ADOPT — permissive, maintained, and they replace hand-rolled code) |
| face | 22 | `vitoralbiero/img2pose` and `thohemp/6DRepNet` — pose *without* landmarks, and our two worst shipped defects were both pose derived from landmark geometry |
| capture | 16 | `pterhoer/FaceImageQuality` (SER-FIQ) asks whether a face image is *usable for comparison*, which is our question; `JohannesBuchner/imagehash` catches the same photo submitted twice |
| skin | 14 | the `mahmoudnafifi/*` white-balance cluster, above |
| statistics | 11 | `deepcharles/ruptures`, `zhaokg/Rbeast` and `hildensia/bayesian_changepoint_detection` — "when did this start changing" is a question a trend line cannot answer; `uncertainty-toolbox` would tell us whether our confidence numbers are calibrated, which nobody has ever checked |
| registration | 8 | `zju3dv/LoFTR` matches low-texture surfaces, and skin is low-texture; `matejak/imreg_dft` is the small classical rigid pre-alignment that probably comes first |
| body | 7 | `DavidBoja/SMPL-Anthropometry` — its value is the *measurement protocol*, which names where a circumference is taken; that ambiguity is why body numbers do not repeat |
| segmentation / depth | 6 | mostly recorded for completeness |

Licence split: 72 GREEN, 27 YELLOW (unclassified LICENSE, must be read),
14 RED (12 research-only weights, 1 GPL, 1 AGPL).

Verdicts: 56 ASSESS, 16 TRIAL, 13 HOLD, 12 REJECT-weights-ASSESS-code,
8 ADOPT or ADOPT-reference, 5 other REJECT.

## Three things this pass deliberately did not do

1. **It did not add a repository because it was popular.** Eight candidates
   were dropped after verification for carrying no algorithm this app would
   migrate — `pandas`, `tqdm`, `rich`, `astropy`, `xarray`, `lifelines`,
   `mne-python`, `ImageMagick`. A dependency list is not a brownfield corpus.
2. **It did not write a performance number for anything.** Every repo row says
   `repeatability: NOT MEASURED` and every paper row says the full text was not
   read. Both are true, and both are more useful to the next agent than a
   confident summary would be.
3. **It did not re-walk what was already there.** All 113 repositories are
   absent from the 82 GitHub slugs the catalogue already held, and the
   identifiers are absent from the 8 arXiv IDs and 9 PMIDs already recorded.

## A defect found in the corpus tooling itself

`probes/verify-sources-2026-08-31.sh` reported a transient Crossref HTTP 429 as
`did not resolve` — indistinguishable, in its output, from a dead DOI. A full
run of 113 literature rows reliably trips Crossref's burst limit, so six rows
failed and a re-run silently cleared them: a flaky check, which is a check
nobody ends up believing. It now retries only on 429, with backoff, and it
learned to resolve `pmid:` identifiers, which two rows need because older
journal articles often have no DOI at all.
