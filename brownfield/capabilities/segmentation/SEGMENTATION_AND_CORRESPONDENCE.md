# Segmentation & Correspondence


> **Added 2026-08-31, and not folded into the text below.** **6 repositories** and **2 papers** were catalogued against this capability and are *not* discussed anywhere in this dossier. They are in [`../../reports/SOURCE_CATALOG.json`](../../reports/SOURCE_CATALOG.json) (filter on `capability`), tabulated in `reports/CAPABILITY_MATRIX.md` §19, and synthesised in [`../../reports/BROWNFIELD_EXPANSION_2026-08-31.md`](../../reports/BROWNFIELD_EXPANSION_2026-08-31.md).
>
> Every one carries `NOT MEASURED` for repeatability, and the paper rows record that the full text was not read. Treat them as a verified reading list, not as evidence.

**Surface:** generic visual understanding — promptable segmentation, visual grounding,
human parsing, dense correspondence, point tracking.
**Author:** brownfield mapping pass
**All sources accessed:** 2026-08-28 unless otherwise stated.
**Status of this file:** mapping pass only. Nothing was cloned, downloaded, or run.

---

## 1. Scope

This dossier covers the machinery that turns *"track THIS thing"* into a stable
pixel region, and — much harder — into the **same physical region six weeks later**.
Concretely: promptable segmentation (SAM family and its efficient descendants),
open-vocabulary grounding (text → box/mask), human parsing (semantic body-part
labels), dense human correspondence (DensePose and successors), semantic
correspondence from self-supervised features (DINOv2/v3, diffusion features),
point tracking (CoTracker, TAPIR family), optical flow, and classical local
feature matching.

**What this dossier does NOT cover, and who should:**

- **Metric scale.** Nothing here converts pixels to centimetres. Segmentation gives
  you a region; `capabilities/depth/` and `capabilities/geometry/` own scale.
- **Body model fitting** (SMPL/SMPL-X/SUPR, HMR, mesh regression). Owned by
  `capabilities/body/`. I touch SMPL only where a correspondence method depends on it.
- **Face landmarks and face-specific geometry.** Owned by `capabilities/face/`.
  I cover *face parsing* (dense semantic masks) but not 468-point landmark meshes.
- **Camera/capture protocol, pose guidance, auto-capture.** Owned by
  `capabilities/capture/`. I state friction costs but do not design the protocol.
- **The registration algorithm itself** (how you fuse a correspondence estimate with
  a prior, temporal smoothing, drift correction). Owned by
  `capabilities/registration/`. I supply the primitives it would consume, and I flag
  loudly where those primitives are too weak to build on.
- **Skin lesion classification / dermoscopy diagnosis.** Owned by
  `capabilities/skin/`. I cover lesion *tracking* because it is the only literature
  that has actually measured "same physical skin point over time."

**The one-line finding.** The product's central primitive — *find the same physical
point on a body across weeks, from casual monocular photos* — **has never been
demonstrated, let alone measured, in the published literature.** The closest thing
that exists requires a room-sized 3D total-body-photography rig, and at that
enormous friction cost the current state of the art still only lands 89.9% of
lesions within **10 mm**, with the prior generation of methods at ~50%. Everything
below is downstream of that fact.

---

## 2. Candidate table

| Name | Kind | Input | Output | Platform | License (code / weights) | Maintained | Verdict |
|---|---|---|---|---|---|---|---|
| **SAM 3 / SAM 3.1** | oss-model | image or video + text noun phrase, point, box, mask, or image exemplar | instance masks + IDs, tracked | server-gpu; browser via ONNX (partial) | SAM License / SAM License (same file; gated on HF) | yes — pushed 2026-08-26 | **TRIAL** |
| **SAM 2.1** | oss-model | image/video + point/box/mask | mask + video propagation | server-gpu, server-cpu, browser (ONNX/WebGPU) | Apache-2.0 / **Apache-2.0** | yes — pushed 2026-05-30 | **ADOPT** |
| **MediaPipe Image Segmenter (SelfieMulticlass)** | os-api | image, 256×256 | 6-class mask incl. `body-skin`, `face-skin`, `hair` | browser (WASM/WebGL), android, ios, server-cpu | Apache-2.0 / Apache-2.0 (repo-level; per-bundle card UNVERIFIED) | yes — pushed 2026-08-28 | **ADOPT** |
| **MediaPipe Interactive Segmenter (MagicTouch)** | os-api | image 768×768 + point/scribble | binary object mask | browser, android, python | Apache-2.0 / UNVERIFIED per-bundle | yes | **TRIAL** |
| **DINOv2** | oss-model | image | dense patch features | server-gpu, browser (transformers.js) | Apache-2.0 / **Apache-2.0** | yes — pushed 2026-06-03 | **ADOPT** |
| **DINOv3** | oss-model | image | dense patch features (Gram-anchored) | server-gpu, browser (transformers.js) | DINOv3 License / DINOv3 License | yes — pushed 2026-07-15 | **TRIAL** |
| **MobileSAM** | oss-model | image + point/box | mask | browser, mobile, server-cpu | Apache-2.0 / Apache-2.0 | yes — pushed 2026-05-05 | **TRIAL** |
| **DensePose (CSE + chart)** | oss-repo | image | per-pixel → SMPL surface (IUV or embedding) | server-gpu | Apache-2.0 (detectron2) / **weights derived from SMPL topology — see §3.7** | project frozen since 2021-03 | **ASSESS** |
| **Sapiens2** | oss-model | image 1K/4K | 29-class body parts, 308 kp, normals, camera-frame pointmaps, matting | server-gpu | Sapiens2 License / Sapiens2 License — **prohibits "biometric processing"** | yes — pushed 2026-05-24 | **HOLD** |
| **TAPIR / BootsTAP (tapnet)** | oss-model | video + query points | per-frame point tracks + occlusion | server-gpu | Apache-2.0 / Apache-2.0 | yes — pushed 2026-07-22 | **ASSESS** |
| **SAM-HQ** | oss-model | image + prompt | high-quality mask (crisp boundaries) | server-gpu | Apache-2.0 / Apache-2.0 | yes — pushed 2025-09-12 | **ASSESS** |
| **Grounding DINO (1.0)** | oss-model | image + text | boxes | server-gpu, browser (transformers.js) | Apache-2.0 / Apache-2.0 (HF `IDEA-Research/grounding-dino-base`) | **stale — pushed 2024-08-12** | **ASSESS** |
| **XFeat** | oss-model | image pair | sparse/semi-dense matches | browser, mobile, server-cpu | Apache-2.0 / Apache-2.0 | stale-ish — pushed 2025-01-15 | **ASSESS** |
| **RAFT** | oss-repo | image pair | dense optical flow | server-gpu | BSD-3-Clause / BSD-3-Clause | yes — pushed 2025-08-24 | **ASSESS** |
| **SCHP (human parsing)** | oss-repo | image | 20-class (LIP) / 18-class (ATR) parsing | server-gpu | MIT / **weights license unstated, Google Drive** | stale — pushed 2024-08-30 | **HOLD** |
| **3D-TBP lesion tracking (Huang et al. 2024)** | paper-only | 2× 3D textured full-body meshes | lesion correspondences | server-gpu + studio rig | n/a | n/a | **ASSESS (as evidence, not as component)** |

Rejected candidates are in §6. There are a lot of them, and several are rejected
for licence reasons that are not obvious from the repo badge.

---

## 3. Per-candidate detail

### 3.1 SAM 2.1 — the one I would actually ship

- **Canonical URL:** https://github.com/facebookresearch/sam2
- **Paper:** SAM 2, arXiv:2408.00714
- **Repo health (accessed 2026-08-28, GitHub API):** 19,776 stars, 482 open issues,
  last push `2026-05-30T02:29:40Z`, licence `Apache-2.0`, not archived.
- **Licence — code:** Apache-2.0.
- **Licence — weights:** Apache-2.0. The README states verbatim: *"The SAM 2 model
  checkpoints, SAM 2 demo code (front-end and back-end), and SAM 2 training code are
  licensed under Apache 2.0."* This is the **single most important licensing fact in
  this dossier**: SAM 2.1's weights are more permissively licensed than SAM 3's.
  Newer is not freer here.
- **Model sizes and speed [vendor, repo README, accessed 2026-08-28]:**

  | Variant | Params | FPS (A100, torch 2.5.1 / CUDA 12.4) |
  |---|---|---|
  | 2.1 hiera-tiny | 38.9 M | 91.2 |
  | 2.1 hiera-small | 46 M | 84.8 |
  | 2.1 hiera-base-plus | 80.8 M | 64.1 |
  | 2.1 hiera-large | 224.4 M | 39.5 |

  Vendor FPS is on a datacentre GPU and tells us almost nothing about a phone
  browser. Treat as an ordering, not a budget.
- **Why it matters to us:** 38.9 M params at int8 is a plausible browser payload.
  It takes a **point prompt** — which is literally the product's interaction ("user
  taps a point on their forearm"). It is the only candidate that is simultaneously
  (a) point-promptable, (b) small enough for on-device, and (c) fully Apache-2.0
  including weights.
- **REPEATABILITY: no published data found.** I found no study reporting test-retest
  mask agreement for SAM 2 across two independent captures of the same physical
  scene. All published numbers are single-pass accuracy (J&F on DAVIS/SA-V, mIoU).
  This absence is not incidental — see §5.
- **Known failure modes:** prompt ambiguity (a tap on a forearm can return "forearm",
  "arm", or "person" — SAM's multimask output is a symptom, not a fix); boundary
  bleed on low-contrast skin-against-skin edges; video propagation assumes temporal
  continuity that a 6-week gap does not provide.
- **Capture friction:** one view, one tap, sub-second. Essentially free. This is the
  friction profile we want.
- **What it eliminates:** the fragile margin-comparison background separation in
  `src/analysis/body.ts` (which currently requires the subject to contrast with the
  background and sets `found=false` otherwise), and the crude geometric
  forehead/cheeks/nose/jaw bounding-box split in `src/analysis/face.ts`.
- **What remains unsolved after it:** everything that matters. SAM 2 segments *this
  image*. It has no notion that today's forearm is the same forearm as six weeks
  ago. It gives you a region, not a registration.

### 3.2 SAM 3 / SAM 3.1 — better grounding, worse licence, much bigger

- **Canonical URL:** https://github.com/facebookresearch/sam3
- **Paper:** *SAM 3: Segment Anything with Concepts*, arXiv:2511.16719
- **Repo health (accessed 2026-08-28):** 11,511 stars, 345 open issues, last push
  `2026-08-26T11:37:20Z`, licence `NOASSERTION` (= custom SAM License), not archived.
  Very actively maintained.
- **Release timeline (verified):** SAM 3 released 2025-11-19. **SAM 3.1 Object
  Multiplex released 2026-03-27** per `RELEASE_SAM3p1.md` in the repo.
- **Model size:** README says 848 M params total (detector + tracker sharing one
  vision encoder); the HF card for `facebook/sam3` says 0.9 B params, F32. Detector
  is DETR-based conditioned on text/geometry/image exemplars; tracker inherits the
  SAM 2 encoder-decoder.
- **Prompting:** the HF model card confirms it accepts **text or visual prompts
  (points, boxes, masks)** — so it is a strict superset of SAM 2's interaction, not
  a replacement of it with text-only.
- **Licence — code AND weights:** the SAM License (one file covers both). I read
  `LICENSE` directly. Grant is *"non-exclusive, worldwide, non-transferable and
  royalty-free"*, commercial use permitted, **no MAU or revenue threshold** (unlike
  Llama). The only prohibited-use clause is §1.b.v:

  > *"You agree not to use, or permit others to use, SAM Materials for any activities
  > subject to the International Traffic in Arms Regulations (ITAR) or end uses
  > prohibited by Trade Controls, including those related to military or warfare
  > purposes, nuclear industries or applications, espionage, or the development or use
  > of guns or illegal weapons."*

  **There is no biometric-processing clause and no medical-use clause.** For our
  product that is the important read. There *is* a no-reverse-engineering clause and
  a redistribution clause requiring the agreement to travel with the materials.
- **Access friction:** weights are **gated on Hugging Face** — you must agree to
  share contact information under Meta's Privacy Policy. That is an operational
  hurdle for CI and for reproducible builds, and it is worth noting for a project
  whose whole posture is "no data leaves the device."
- **Accuracy [paper, arXiv:2511.16719, accessed 2026-08-28]:** on SA-Co/Gold,
  SAM 3 scores **54.1 cgF1**. Baselines on the same benchmark: OWLv2 17.3,
  OWLv2* (partly LVIS-trained) 24.6, APE-D 16.4, Gemini 2.5 13.0, LLMDet-L 6.5,
  **Grounding DINO-T 3.3**. Estimated human performance is **72.8 cgF1**.
  So SAM 3 roughly doubles the best prior system and still sits ~26% below human.
- **Latency [paper]:** *"30 ms for a single image with 100+ detected objects"* on an
  **H200**. Video sustains near-real-time for ~5 concurrent objects. H200 numbers do
  not transfer to a phone; treat as an upper bound on what the architecture costs.
- **SAM 3.1 delta [vendor, repo `RELEASE_SAM3p1.md`, accessed 2026-08-28]:**
  Object Multiplex groups objects into fixed-capacity buckets and processes them
  jointly. **~7× speedup at 128 objects on a single H100** vs the Nov-2025 release.
  Accuracy is **mixed, not uniformly better**: +2.1 on YT-Temporal-1B, +2.0 on
  MOSEv2, VOS improved on 6 of 7 benchmarks, but **LVVIS test mAP dropped 36.3 → 34.3**.
  That regression matters: it means "upgrade to 3.1" is not automatically correct,
  it is workload-dependent. A widely repeated secondary claim that 3.1 halves VRAM
  [secondary — substack/blog summaries surfaced in search, NOT in the release doc I
  read] is **UNVERIFIED**; the release note I fetched says nothing about memory.
- **REPEATABILITY: no published data found.** SA-Co, LVIS, MOSEv2, DAVIS are all
  single-pass accuracy benchmarks. Nobody reports mask-area or mask-boundary
  agreement across re-captures.
- **Why this is TRIAL not ADOPT:** 0.9 B params is a hard problem for an on-device
  browser PWA. The realistic use is server-side or a distilled student. The concept
  prompting is genuinely valuable for the *goal parser* (`src/goals/`) — mapping
  "eye bags" or "the swelling under my jaw" to a region without a bespoke model per
  body part is exactly SAM 3's pitch. But 54.1 cgF1 against 72.8 human means roughly
  **one in three concept prompts is materially wrong**, and our product cannot
  silently mis-target a region and then report a confident trend on it.
- **Capture friction:** one view, one text phrase or one tap. Excellent.
- **Browser status:** `transformers.js` documentation lists SAM3 as supported, and
  `onnx-community/sam3-tracker-ONNX` exists on Hugging Face along with several
  third-party ONNX exports (`wkentaro/sam3-onnx-models-v0.3.0`,
  `eyepop-ai/sam3-onnx-models-opset-19`). Whether a 0.9 B model is *usable* in a
  browser at acceptable latency is **UNVERIFIED** — I did not benchmark and found no
  published in-browser numbers.

### 3.3 MediaPipe Image Segmenter — the boring one that actually fits the product

- **Canonical URL:** https://developers.google.com/edge/mediapipe/solutions/vision/image_segmenter
- **Repo:** https://github.com/google-ai-edge/mediapipe — 36,759 stars, 549 open
  issues, last push `2026-08-28T03:00:01Z` (today), `Apache-2.0`.
- **Models offered [vendor docs, accessed 2026-08-28]:**

  | Model | Input | Output classes | Quant | Web |
  |---|---|---|---|---|
  | SelfieSegmenter (square) | 256×256 | 2 (bg, person) | float16 | yes |
  | SelfieSegmenter (landscape) | 144×256 | 2 | float16 | yes |
  | Hair Segmenter | 512×512 | 2 (bg, hair) | float32 | yes |
  | **SelfieMulticlass** | 256×256 | **6: background, hair, body-skin, face-skin, clothes, accessories** | float32 | yes |
  | DeepLab-v3 | 257×257 | person, cat, dog, potted plant, … | float32 | yes |

- **Why SelfieMulticlass is directly useful:** it emits `body-skin` and `face-skin`
  as *separate* classes. `src/analysis/face.ts` currently gates skin with a
  hand-rolled YCbCr threshold and then splits zones by bounding box. A learned
  skin mask that distinguishes face-skin from body-skin from clothes from hair would
  remove the single largest source of noise in the existing lesion-count metric
  (clothing edges and hair strands entering the high-passed redness blob count).
- **Licence:** repo is Apache-2.0 and the docs pages are CC-BY-4.0 with code samples
  Apache-2.0. The **per-bundle `.tflite` model card licence is UNVERIFIED** — the
  docs page links a model-card PDF I did not fetch. Google's MediaPipe solution
  bundles have historically been Apache-2.0, but *do not ship on that assumption
  without opening the model card.* Flagging as an action item.
- **Model size:** **UNVERIFIED** — the docs table does not give MB figures. From
  256×256 MobileNet-class architecture I'd expect low single-digit MB
  [inference], but that is a guess, not a source.
- **Latency:** not given for Image Segmenter. For the sibling Interactive Segmenter
  the docs do give numbers (below), which anchors the family.
- **REPEATABILITY: no published data found.** Google publishes no test-retest or
  frame-to-frame mask-stability metric for these bundles.
- **Known failure modes:** 256×256 is *coarse*. Upsampled to a 1080-wide photo, one
  output pixel is ~4 input pixels. For "are my calves getting bigger" measured as a
  silhouette width, a one-output-pixel boundary wobble is several millimetres of
  apparent limb width. That quantisation is a floor on longitudinal sensitivity and
  it is **the reason a bigger model may genuinely be worth it** despite the friction.
- **Capture friction:** zero beyond taking the photo. Runs in-browser, offline,
  no egress. Perfectly compatible with the project's privacy commitment.
- **What it eliminates:** the `found=false` background-contrast dependency in
  `body.ts`, and the YCbCr skin gate in `face.ts`.
- **What remains:** no correspondence whatsoever. Six semantic classes is not
  "this patch of my left forearm."

### 3.4 MediaPipe Interactive Segmenter (MagicTouch)

- **Canonical URL:** https://developers.google.com/edge/mediapipe/solutions/vision/interactive_segmenter
- **Model [vendor docs, accessed 2026-08-28]:** MagicTouch — MobileNetV3-like CNN
  with a custom decoder, input **768×768×3**, **int8** quantised.
- **Latency [vendor]:** **CPU 208.2 ms, GPU 580.6 ms on a Pixel 10.** Note the GPU
  number is *worse* than CPU — that is in Google's own table and is a useful warning
  that GPU delegation is not free.
- **Prompts:** points and brush strokes. Stateful: set image once, then segment
  repeatedly with different prompts — good fit for a "tap to refine" UI.
- **Platforms:** Android, Python, **Web/JS**.
- **Verdict TRIAL:** 768×768 is 9× the linear resolution of SelfieMulticlass, which
  materially helps boundary precision, and ~200 ms on a phone CPU is acceptable for
  a deliberate capture (not for a live viewfinder). It is the closest thing to
  "SAM-lite that Google will support" and it is in the browser today.
- **REPEATABILITY: no published data found.**
- **Licence:** model bundle licence **UNVERIFIED** (same caveat as §3.3).

### 3.5 DINOv2 — the correspondence workhorse you can actually ship

- **Canonical URL:** https://github.com/facebookresearch/dinov2
- **Repo health (accessed 2026-08-28):** 13,272 stars, 297 open issues, last push
  `2026-06-03T15:32:00Z`, licence **`Apache-2.0`**, not archived. Still maintained
  three years on.
- **Licence — code and weights:** Apache-2.0 for both. No gating, no contact-info
  wall, no acceptable-use policy to lawyer.
- **Why it is here:** dense patch features from DINOv2 are the standard substrate for
  zero-shot semantic correspondence. You embed image A and image B, take the patch
  token at the user's tapped location in A, and nearest-neighbour it in B. No
  training, no body-part-specific model. That is exactly the "no bespoke model per
  body part" property the product needs.
- **How accurate is that, really?** See §3.6 and §5 — this is the crux, and the
  honest answer is *far too coarse, and nobody has measured it on skin.*
- **REPEATABILITY: no published data found** for within-person, cross-session patch
  re-localisation. The published correspondence numbers are cross-*instance*
  semantic correspondence (cat A's ear ↔ cat B's ear), which is a different and
  in some ways easier problem than "the same 2 cm² of my forearm."
- **Browser:** supported by `transformers.js` (Apache-2.0, 16,277 stars, pushed
  `2026-08-28`), with WebGPU and q4/q8/fp16 dtypes. ViT-S/14 at q8 is a realistic
  browser payload.
- **Verdict ADOPT** — but adopt it as *a feature extractor whose correspondence
  output you must treat as a coarse prior with centimetre-scale error*, never as a
  precise locator. Adopting it and then trusting it is the failure mode.

### 3.6 DINOv3 — better dense features, custom licence, worth trialling

- **Canonical URL:** https://github.com/facebookresearch/dinov3
- **Paper:** arXiv:2508.10104, submitted 2025-08-13.
- **Repo health (accessed 2026-08-28):** 11,260 stars, 157 open issues, last push
  `2026-07-15T13:57:04Z`, licence `NOASSERTION` (custom DINOv3 License).
- **Variants [paper]:** ViT-S 21 M, ViT-S+ 29 M, ViT-B 86 M, ViT-L 0.3 B,
  ViT-H+ 0.8 B, ViT-7B 6.7 B, plus ConvNeXt variants for constrained deployment.
- **The technically relevant contribution:** *Gram anchoring*, introduced specifically
  to stop **dense feature degradation** during long training. DINOv2's patch features
  are known to degrade in quality relative to its global features at scale and at
  high resolution; DINOv3 targets exactly that. Since our entire use of these models
  is *dense* (patch-level), this is the property we care about most.
- **Licence — code and weights (I read `LICENSE.md` directly):** grant is
  *"non-exclusive, worldwide, non-transferable and royalty-free limited license"*.
  **Commercial use is permitted.** No MAU/revenue threshold. The sole prohibited-use
  clause is the same §1.b.v ITAR/weapons/nuclear/espionage text as the SAM License.
  **No biometric clause, no medical clause, no "Built with DINOv3" naming
  requirement.** There is a publication-acknowledgement requirement (§1.b.ii) and a
  no-reverse-engineering clause (§1.b.iv), and redistribution must carry the licence.
- **Access friction:** community reports [secondary — GitHub issues #28 and #31 on
  `facebookresearch/dinov3`, "License intent" and "[request] Release under a more
  standard license"] that access requires submitting personal information including
  date of birth and passing an approval flow. There was visible community pushback
  about the move away from DINOv2's Apache-2.0. I did not personally complete the
  gating flow, so the exact fields requested are **UNVERIFIED**.
- **Dense benchmark numbers:** the paper evaluates 3D correspondence on **NAVI** and
  video segmentation tracking on **DAVIS** across resolutions (Fig. 11(d), §6.1.3,
  §6.1.5). **I could not extract the numeric tables** — the arXiv HTML rendering
  truncated before the results tables in every fetch I attempted, including with a
  section anchor. `UNVERIFIED — numbers exist in the paper, I did not obtain them.`
  This is a concrete follow-up: pull the PDF and read Table 4 onward.
- **REPEATABILITY: no published data found.**
- **Verdict TRIAL, not ADOPT:** the custom licence plus the gated download plus the
  unextracted dense numbers means DINOv2 (Apache-2.0, ungated) remains the default
  and DINOv3 must earn the swap with a measured win on *our* task.

### 3.7 DensePose — the right idea, frozen in 2021, with a licence trap underneath

- **Canonical URL:** https://github.com/facebookresearch/detectron2/tree/main/projects/DensePose
- **Papers:** DensePose arXiv:1802.00434; Continuous Surface Embeddings,
  NeurIPS 2020, arXiv:2011.12438.
- **Repo health:** lives inside `facebookresearch/detectron2` — 34,692 stars, 585
  open issues, last push `2026-08-19T05:38:53Z`, `Apache-2.0`, not archived.
  **But that push is detectron2 as a whole.** The DensePose project's own release
  documentation stops at `RELEASE_2021_03.md` (the CSE release). Treat DensePose as
  **maintained-adjacent but functionally frozen for five years**.
- **Why it is a first-class candidate conceptually:** DensePose is *literally* the
  "same patch of skin over time" primitive. It maps every person-pixel to a
  coordinate on a canonical human surface (chart index + UV, or a continuous
  embedding). Two photos taken six weeks apart, in different poses, from different
  cameras, both map to the *same* canonical surface. Correspondence is then a lookup,
  not a matching problem. Nothing else in this dossier has that property.
- **The licence trap:** detectron2 is Apache-2.0, and the DensePose *code* is
  Apache-2.0. But the canonical surface DensePose maps to is the **SMPL body
  surface**, and the CSE variant's meshes are SMPL-family. This is the exact trap the
  mandate warned about: *permissive code, encumbered geometry.* Whether shipping a
  DensePose IUV predictor commercially requires an SMPL commercial licence from
  Max Planck is **a question for counsel, and I am flagging it as UNVERIFIED rather
  than guessing.** The pretrained weights' own licence is likewise **UNVERIFIED** —
  I did not find a weights-specific licence file distinct from detectron2's Apache-2.0.
  See `capabilities/body/` for the SMPL commercial-licence situation in detail.
- **Accuracy:** DensePose is evaluated with GPS/GPSm (geodesic point similarity)
  averaged into an AP-style number. **The critical problem for us: GPS is a
  similarity score in [0,1] derived from geodesic distance on the template mesh with
  a Gaussian kernel — it is not a millimetre error.** I could not find any paper
  reporting DensePose correspondence error in *centimetres on the body surface* for
  the same person across two sessions. `REPEATABILITY: no published data found.`
  The absence here is glaring, because DensePose has been the field's canonical
  human-correspondence method for eight years.
- **Known failure modes:** degrades on distal extremities (hands, feet, fingers);
  clothing confuses the surface mapping; the annotation ground truth itself was
  collected by human annotators clicking on a rendered template, so the *label noise
  floor* is coarse (order centimetres) — which caps what any DensePose-derived
  method can achieve, permanently.
- **Capture friction:** one monocular RGB image. Excellent — this is the friction
  profile the product needs, which is exactly why it is painful that the accuracy is
  unquantified.
- **What it would eliminate:** the entire "which body part is this" problem, and it
  would give a pose-invariant coordinate to key a longitudinal series on.
- **What remains:** metric scale (DensePose UV is unitless surface coordinate, not
  centimetres), and the accuracy of the mapping at the few-centimetre scale we need.
- **Verdict ASSESS:** conceptually the best fit in this entire dossier, practically
  the least measured. Worth a probe: run DensePose on two sessions of the same person
  and measure the UV drift of a marked physical point. That probe does not exist in
  the literature and would be genuinely novel information for the product.

### 3.8 Sapiens2 — the best human-vision model available, and we probably cannot use it

- **Canonical URL:** https://github.com/facebookresearch/sapiens2
- **Paper:** arXiv:2604.21681, submitted **2026-04-23**, authors Khirodkar, Wen,
  Martinez, Dong, Zhaoen, Saito.
- **Repo health (accessed 2026-08-28):** 922 stars, **5** open issues, last push
  `2026-05-24T18:03:47Z`, licence `NOASSERTION` (Sapiens2 License).
- **Release timeline [repo README]:** initial release **2026-04-24** (pose,
  segmentation, normals, pointmaps); **1B matting model added 2026-05-15**.
- **Variants:** 0.1 B, 0.4 B, 0.8 B, 1 B, 1 B (4K), 5 B. Patch size 16. Native
  1024×768; the 4K variant runs 4096×3072 with windowed attention.
- **Tasks:** pose (**308 keypoints**), **body-part segmentation (29 classes** — the
  28 of Sapiens v1 plus eyeglasses), surface normals, **pointmaps**, human matting.
- **Accuracy [paper, arXiv:2604.21681]:**
  - Body-part segmentation: **Sapiens2-1B reaches 81.7% mIoU and 91.6% mAcc** on
    their own 5K in-the-wild test set, **+27.9 mIoU** over Sapiens v1. (The abstract's
    headline "+24.3 mIoU" is the cross-benchmark figure; 27.9 is the in-the-wild one.)
  - vs SCHP's 59.36% mIoU on LIP (§3.14) — different benchmark, not directly
    comparable, but the generational gap is real.
  - Pointmaps: Sapiens2-1B L2 0.178 / RMSE 0.478; 5B L2 0.167; outperforms MoGe.
    Evaluated on a **10K-image synthetic test set**.
- **The pointmap disappointment — read this carefully.** I went looking for
  "pointmap = DensePose successor" and it is **not that**. The paper states the model
  *"regress[es] a per-pixel 3D pointmap P(u) ∈ R³ **in the camera frame**"* with
  focal-length normalisation for unknown intrinsics. Camera frame, not canonical body
  frame. So it gives you 3D geometry of the person as seen from *this* camera — it
  does **not** give you a pose-invariant surface coordinate that is stable across
  sessions. It is a depth/geometry primitive, not a correspondence primitive.
  Anyone skimming the release notes will get this wrong; it is worth writing down.
- **THE LICENCE TRAP — this is the headline for this candidate.** I read
  `LICENSE.md` directly. The grant is commercially permissive in the same shape as
  the SAM and DINOv3 licences. But the prohibited-use section explicitly forbids use:

  > **"for biometric processing"**

  and

  > **"for attempting to identify or re-identify any individual included in the
  > Sapiens Materials"**

  and to *"create deepfakes, surveillance, or other misleading, deceptive, or
  inappropriate content."*

  Our product measures a named individual's body from their own photographs and
  builds a longitudinal record keyed to that individual. Under most statutory
  definitions (GDPR Art. 4(14), Illinois BIPA, Texas CUBI), *"biometric processing"*
  covers automated processing of physical/physiological characteristics for the
  purpose of identifying or characterising a natural person. **The licence draws no
  distinction between processing a stranger and processing yourself.** A reasonable
  reading is that this clause makes Sapiens2 unusable for us. An aggressive reading
  is that "re-identify any individual **included in the Sapiens Materials**" narrows
  the second clause to the training data — but the *first* clause, "for biometric
  processing", carries no such qualifier.
- **Sapiens v1 is worse, not better:** the v1 weights on Hugging Face
  (`facebook/sapiens-seg-1b`, 28-class, 1024×768) are **CC-BY-NC 4.0** — flatly
  non-commercial. So the older model is a hard no and the newer model is a
  probable no for a different reason.
- **REPEATABILITY: no published data found.** The paper contains no temporal
  consistency, test-retest, or repeatability evaluation of any kind. I checked.
- **Verdict HOLD.** Technically the strongest human-parsing model in existence;
  legally the most dangerous thing in this dossier for a commercial body-measurement
  app. Do not build on it without written counsel sign-off on the biometric clause.
  If counsel clears it, it jumps to TRIAL immediately.

### 3.9 MobileSAM

- **Canonical URL:** https://github.com/ChaoningZhang/MobileSAM
- **Paper:** arXiv:2306.14289.
- **Repo health (accessed 2026-08-28):** 5,858 stars, 119 open issues, last push
  `2026-05-05T11:00:13Z`, `Apache-2.0`. Genuinely still alive.
- **Licence — code and weights:** Apache-2.0.
- **Claims [paper]:** *">60× smaller"* than SAM ViT-H; *"around 10 ms per image:
  8 ms on the image encoder and 4 ms on the mask decoder"* on a single GPU;
  *"around 5× faster than the concurrent FastSAM"*; runs *"relatively smoothly on
  CPU."* All [paper], all on unspecified/GPU hardware — not a browser budget.
- **REPEATABILITY: no published data found.**
- **Verdict TRIAL:** a legitimate Apache-2.0 fallback if SAM 2.1-tiny proves too
  heavy in-browser. Distilled from SAM 1, so mask quality is below SAM 2.1.

### 3.10 SAM-HQ

- https://github.com/SysCV/sam-hq — 4,256 stars, 110 open issues, last push
  `2025-09-12T00:00:27Z`, `Apache-2.0` (code and weights).
- Adds a high-quality output token for crisp boundaries. **Relevant to us for a
  specific reason:** longitudinal silhouette-width measurement is dominated by
  boundary placement error, so boundary quality converts directly into longitudinal
  sensitivity. A sharper, more consistent edge is worth more to us than a higher mIoU.
- **REPEATABILITY: no published data found** — HQ-SAM reports boundary IoU on
  single images, never edge stability across re-captures.
- **Verdict ASSESS.** Worth a probe specifically measuring *edge jitter across two
  captures*, which is the metric nobody publishes.

### 3.11 Grounding DINO and the grounded-segmentation family

- **Grounding DINO:** https://github.com/IDEA-Research/GroundingDINO — 10,522 stars,
  325 open issues, **last push `2024-08-12T08:52:02Z`**. Two years stale.
  Code `Apache-2.0`; HF weights `IDEA-Research/grounding-dino-base` are
  **`apache-2.0`, 0.2 B params, 52.5 AP zero-shot COCO** [vendor model card].
  Supported in `transformers.js`.
- **The damning number:** on SA-Co/Gold, Grounding DINO-T scores **3.3 cgF1** against
  SAM 3's 54.1 and human 72.8 [paper, arXiv:2511.16719]. Open-vocabulary grounding
  of the kind our goal parser needs has moved on decisively.
- **Grounded-Segment-Anything:** 17,713 stars, 310 open, last push `2024-09-05`,
  `Apache-2.0`. Stale.
- **Grounded-SAM-2:** 3,710 stars, 58 open, last push `2025-11-11`, `Apache-2.0`.
  The living member of the family, and the pragmatic Apache-2.0 route to
  text→mask if the SAM License is unacceptable.
- **Grounding DINO 1.5 / 1.6 and DINO-X:** these are IDEA Research **commercial API
  products**, not open weights. Any use ships user body imagery to a vendor cloud and
  therefore violates the project's no-egress commitment outright. Not evaluated
  further. See §6.
- **REPEATABILITY: no published data found** for any member of this family.
- **Verdict ASSESS** for Grounded-SAM-2 only; the 2024-era repos are HOLD/REJECT.

### 3.12 TAPIR / BootsTAP (google-deepmind/tapnet)

- https://github.com/google-deepmind/tapnet — 1,969 stars, 32 open issues, last push
  `2026-07-22T21:53:12Z`, **`Apache-2.0`** (I fetched the LICENSE file; it is plain
  Apache 2.0 with **no separate weights carve-out**).
- **This is the licence-clean point tracker.** CoTracker is not (§6).
- **The architectural problem, which no licence fixes:** point trackers consume
  *video*. They estimate where a query point went **frame to frame**, exploiting
  temporal continuity, small inter-frame motion, and constant appearance. A six-week
  gap between two photographs has none of those. Feeding a 2-frame "video"
  {today, six weeks ago} to TAPIR is asking a video tracker to solve a wide-baseline
  matching problem it was never trained for, on a subject whose shape has changed.
- **Where they *are* useful for us:** *within a single capture session.* If the
  capture protocol records 2–3 seconds of video rather than one still, a point
  tracker can (a) verify the tap landed on a stable feature, (b) average the
  measurement over frames to beat down per-frame noise, and (c) give a
  within-session variance estimate — which is a *free empirical uncertainty
  bound*, and this product desperately needs uncertainty bounds. That is a real,
  shippable use.
- **Evidence that skin is tractable at short range [paper, arXiv:2405.04943,
  "Unsupervised Skin Feature Tracking with Deep Neural Networks"]:** tracks facial
  and hand skin features for imaging ballistocardiography and Parkinson's motor
  quantification, reporting **mean error 0.6–3.3 pixels** against SIFT/SURF/
  Lucas-Kanade and against **PIPs++ and CoTracker**. The abstract does not state
  whether tracking is within-video or across sessions; from the applications
  (heart-rate from micro-motion) it is **within a single continuous video**
  [inference]. So: sub-pixel skin tracking works over *seconds*. It says nothing
  about weeks.
- **Corroborating short-range numbers:** stereo surgical tissue tracking with two
  CoTracker models reports *"Euclidean distance errors as low as 1.1 mm at
  10 mm/s"* [paper, arXiv:2508.07851]; echocardiography strain tracking reports
  0.65 mm mean distance error [paper, arXiv:2511.02210]. Both are continuous video,
  both on non-rigid tissue, both millimetre-accurate. **The gap is entirely temporal,
  not a fundamental limit of tracking soft tissue.**
- **REPEATABILITY:** within-video δ-average metrics on TAP-Vid are published widely;
  **cross-session repeatability: no published data found.**
- **Verdict ASSESS** — adopt only for within-session variance estimation, never for
  cross-session correspondence.

### 3.13 Classical local features — and the licence minefield under them

The mandate asked me to check the licences here specifically. It was right to.

| Component | Code licence | Weights licence | Verdict |
|---|---|---|---|
| **SuperPoint** (magicleap) | non-commercial | **non-commercial** | REJECT |
| **SuperGlue** (magicleap) | non-commercial | **non-commercial** | REJECT |
| **LightGlue** (cvg) | Apache-2.0 | Apache-2.0 for LightGlue itself | **conditional** |
| **XFeat** (verlab/accelerated_features) | Apache-2.0 | Apache-2.0 | ASSESS |
| **LoFTR** (zju3dv) | Apache-2.0 | Apache-2.0 | stale (pushed 2024-05-31) |

- **SuperPoint/SuperGlue, verified by reading the LICENSE files directly:** both say
  *"The Software may be used for your own **noncommercial internal research
  purposes**"* and *"You may not sell, rent, lease, sublicense, lend, time-share or
  transfer…"*. Commercial use is prohibited. This is well known for SuperGlue and
  **less well known for SuperPoint**, which is the actual trap: many pipelines pair
  Apache-2.0 LightGlue with SuperPoint weights and believe they are clean.
- **The LightGlue conditional:** LightGlue is Apache-2.0 (4,739 stars, 101 open, last
  push `2026-02-18`), but its headline configuration is *SuperPoint + LightGlue*.
  **Using LightGlue with SuperPoint weights inherits SuperPoint's non-commercial
  restriction.** LightGlue also supports DISK and ALIKED front-ends; those licences
  are **UNVERIFIED** (the repos did not resolve in my API sweep) and must be checked
  before use. XFeat is the safest Apache-2.0 detector+descriptor.
- **THE REASON NONE OF THIS MATTERS MUCH ANYWAY:** classical local feature matching
  requires *texture*. Human skin over a 5 cm patch is close to a smooth, low-contrast
  Lambertian surface with a small number of repeated, self-similar structures
  (pores, follicles) and a few distinctive ones (moles, scars). Detectors fire on
  moles and hair, which are the *only* reliable anchors, and produce almost nothing
  in between. The arXiv literature on textureless matching is a continuous stream of
  papers whose premise is that this fails — e.g. *"feature matching remains prone to
  failure in textureless environments"* [paper, arXiv:2606.21258],
  *"textureless regions and reflective surfaces, where feature matching fails"*
  [paper, arXiv:2507.11333], *"brittle correspondence matching, instability in
  texture-sparse regions"* [paper, arXiv:2603.20045]. None of these are *about skin*,
  which is itself informative: **I found no paper that quantifies classical keypoint
  density or match precision on human skin specifically.** `REPEATABILITY /
  DENSITY ON SKIN: no published data found.`
- **The one real use:** if a user has a mole, scar, or tattoo within the patch of
  interest, that single blob is a genuine, physically persistent, high-contrast
  anchor — and moles are exactly what the 3D-TBP lesion-tracking literature keys on
  (§3.15). A pipeline that opportunistically anchors on pigmented lesions when
  present, and degrades gracefully to semantic correspondence when not, is the
  realistic design. See §4.

### 3.14 SCHP and the classical human-parsing generation

- https://github.com/GoGoDuck912/Self-Correction-Human-Parsing — 1,253 stars,
  42 open issues, last push `2024-08-30T23:55:03Z`, code **MIT**.
- **Accuracy [repo README]:** LIP val **59.36% mIoU**; ATR test **82.29% mIoU**;
  Pascal-Person-Part val **71.46% mIoU**.
- **The weights problem:** README badge is MIT for the *code*; there is **no licence
  statement for the pretrained checkpoints**, which are hosted on **Google Drive**.
  The checkpoints are trained on LIP / ATR / CIHP / Pascal-Person-Part, which are
  academic datasets with their own terms. This is the same class of trap as SMPL:
  MIT code, undocumented weights, research-dataset provenance. `WEIGHTS LICENCE:
  UNVERIFIED — treat as encumbered until proven otherwise.`
- **Also:** Google-Drive-hosted weights are an availability risk and cannot be
  fetched reproducibly in CI.
- **Graphonomy** is the same generation and the same set of problems; its repo did not
  resolve in my sweep and it has not been a live project for years.
- **Verdict HOLD.** Superseded on accuracy by Sapiens2 (81.7% mIoU in the wild) and
  on shippability by MediaPipe SelfieMulticlass. Its only advantage is 20-class
  granularity, and it is not worth an unresolved weights licence to get it.

### 3.15 3D total-body-photography lesion tracking — the only real evidence in the field

This is not a component we can ship. It is the **only body of work that has actually
measured the thing our product is built on**, so it belongs in this dossier as
evidence.

**Three papers, one lineage:**

1. **Skin3D** — Zhao, Kawahara et al., arXiv:2105.00374 (v2 2022-01-12),
   published as *Medical Image Analysis* 77:102329 (2022). Unwraps 3D textured body
   meshes to 2D texture images, detects lesions with Faster R-CNN, maps back to the
   surface, matches across scans with a graph-based algorithm. Dataset:
   **3DBodyTex, 200 subjects**, 25,000+ released annotations. Reports **~88%
   accuracy on corresponding lesion pairs** and **71% longitudinal accuracy once
   detection errors are included** [paper].
2. **Skin Lesion Correspondence Localization in Total Body Photography** —
   arXiv:2307.09642 (v2). Builds a feature vector per mesh vertex from **geodesic
   distances to sparse body landmarks**, localises coarsely from geometry, then
   refines with texture. Reports **0.57 (σ 0.14) success at the 10 mm criterion** on
   Skin3D, and re-evaluates Zhao et al. at **0.50 (σ 0.38)** under the same
   criterion [paper]. Note the enormous σ on the baseline — 0.38 on a rate in [0,1]
   means it works well for some subjects and essentially not at all for others.
   The paper is explicit that *"large CLE occurs when the local texture is not well
   preserved across scans"* and that the method *"assumes that the local texture
   enclosing the lesion and its surroundings should be similar from scan to scan,"*
   which *"may not hold when the appearance of the lesion changes dramatically."*
   That assumption is exactly what our product violates by design — we are
   photographing things *because* we expect them to change.
3. **Revisiting Lesion Tracking in 3D Total Body Photography** — Huang, Xue, Liu,
   Tashayyod, Kang, Gandjbakhche, Kazhdan, Armand; arXiv:2412.07132 (v2,
   2024-12-10). Template-mesh correspondence → alignment flow fields → vector-field
   advection refinement → assignment. Releases **25 K lesion pairs across 198
   subjects**. Results at the **10 mm criterion**:

   | Method | Success @ 10 mm |
   |---|---|
   | **Huang et al. (2024)** | **89.9% (σ 4.7%)** |
   | Huang et al., subjects with >200 lesions | 98.2% |
   | SMPL-NICP | 30.9% (σ 13.9%) |
   | DiffusionNet | 12% (σ 7%) |
   | Zhao et al. / Skin3D (as re-evaluated in [2]) | ~50% (σ 38%) |

   Stated failure modes: **(1) large non-isometric deformation**, **(2) template mesh
   incorrectly registered to the input mesh**, **(3) limited annotations of distal
   extremities** (fingers, toes).

**What to take from this, and it is a lot:**

- **The tolerance is 10 mm, and that is the *loose* criterion.** Nobody in this
  literature reports success at 5 mm. When the field's headline metric is "within a
  centimetre," a product promising to track a specific 2 cm patch is operating below
  the measured resolution of the entire field.
- **This is with studio-grade 3D input.** The inputs are 3D *textured meshes* from
  total-body photography — 3DBodyTex-class captures, and a photogrammetry rig
  ("IRTBP") in [2]. A related system paper reports **0.068 mm/pixel** resolution with
  85–95% of body surface in focus [paper, arXiv:2505.16228], which tells you the
  class of hardware involved. Our product has a phone and one view.
- **Learned descriptors did badly.** DiffusionNet as a feature extractor got **12%**.
  SMPL-based non-rigid ICP got **30.9%**. The winner is a *geometric* method built on
  template registration and flow advection, not a learned-feature method.
  **No DINOv2/DINOv3 baseline was evaluated in any of the three papers.** That is a
  real gap and a cheap experiment.
- **The 89.9% is on *lesions*, the easiest possible targets** — high-contrast,
  pigmented, locally distinctive point features on skin. Our product must handle
  *"this exact patch of my left forearm"* with no lesion in it at all. There is no
  reason to expect the featureless case to do better and every reason to expect worse.

---

## 4. Compositions

**BEST MONOLITHIC** — **SAM 3.1**, server-side. One model takes a noun phrase
("eye bags", "left forearm", "the swelling under my jaw"), a tap, a box, or an image
exemplar, and returns tracked instance masks. It is the only single artefact that
covers the whole question-to-region span. Cost: 0.9 B params (not browser-viable
today), gated weights, and 54.1 vs 72.8 human cgF1 — roughly one prompt in three is
materially wrong, which our uncertainty reporting must absorb rather than hide.

**BEST COMPOSED** — the pipeline I would actually build:

```
  goal text ──▶ [rule parser, existing src/goals/]  ──▶ target class
                              │  (fallback: SAM 3 concept prompt, server or opt-in)
                              ▼
  photo ──▶ [MediaPipe SelfieMulticlass 256²] ──▶ coarse region gate
                              │                    (body-skin / face-skin / hair / clothes)
                              ▼
        ──▶ [SAM 2.1-tiny, point-prompted] ──▶ crisp instance mask (Apache-2.0)
                              │
                              ▼
        ──▶ [DINOv2 ViT-S/14 patch features] ──▶ coarse cross-session anchor
                              │                   (ACCEPT ±2–5 cm ERROR — see §5)
                              ▼
        ──▶ [pigmented-lesion blob anchors, existing src/analysis/face.ts machinery]
                              │  ── if ≥2 moles/marks in patch: rigid-fit, error → mm
                              │  ── else: report the wider DINO-scale uncertainty, honestly
                              ▼
        ──▶ [within-session video burst + TAPIR] ──▶ empirical per-session variance
```

Every component is Apache-2.0 or Google-Apache. Nothing leaves the device except the
optional SAM 3 concept-prompt path, which must be opt-in and clearly labelled if it
is ever built. The lesion-anchor branch is the only path that reaches millimetre
correspondence, and it is exactly the branch the 3D-TBP literature validates — the
honest product move is to **tell the user which branch they are on**, and to widen
the confidence interval dramatically when there is no anchor.

**BEST COMMERCIAL MVP** — SAM 2.1-tiny + MediaPipe SelfieMulticlass + DINOv2 ViT-S,
all in-browser via `transformers.js`/ONNX Runtime Web with WebGPU. Fully Apache-2.0
including weights, no gating, no egress, no vendor account, ships as a PWA today.
This is genuinely the strongest position and it happens to be the free one.

**BEST OPEN SELF-HOSTED** — SAM 3.1 + DINOv3 ViT-L + Grounded-SAM-2, on a GPU box.
Accept the SAM License and DINOv3 License (both commercially permissive, both
ITAR-only restrictions). Explicitly **exclude Sapiens2** despite it being the best
human model available, because of the biometric-processing clause (§3.8).

**BEST MOBILE** — MediaPipe end-to-end (Image Segmenter + Interactive Segmenter),
because it is the only option with vendor-published on-device latency
(MagicTouch: 208.2 ms CPU on a Pixel 10) and first-party Android/iOS/Web bindings.
MobileSAM is the Apache-2.0 escape hatch if MediaPipe's granularity proves too coarse.

*No slot omitted.*

---

## 5. Longitudinal verdict

**Would any of this detect a small within-person change over weeks? Not reliably,
and the literature does not let us claim otherwise.**

### The central question, answered

*"A user taps a point on their forearm today. What is the most reliable existing way
to find THE SAME physical point six weeks later, across pose change, lighting change,
camera change, and slight body-shape change?"*

Ranked, honestly:

1. **If there is a mole, scar, or tattoo in or near the patch:** anchor on it. This
   is the only route with demonstrated millimetre-class performance, and it is
   demonstrated only with 3D studio capture (89.9% within 10 mm, §3.15). Monocular
   phone version: plausible, unmeasured.
2. **DensePose / continuous surface embeddings:** map both images to canonical body
   surface coordinates, look up the UV. Conceptually correct, pose-invariant,
   single-view, low-friction — and **its centimetre-scale accuracy has never been
   published**, its project has been frozen since March 2021, and there is an
   unresolved SMPL-topology licence question underneath it.
3. **DINOv2/v3 dense patch nearest-neighbour:** works with zero training, but see
   the error budget below. Coarse.
4. **Semantic landmarks + parametric interpolation** (e.g. "40% of the way from
   elbow to wrist, 30° around the circumference"): unglamorous, fully deterministic,
   and probably the best *practical* answer today, because its error is dominated by
   landmark repeatability rather than by an unbounded matching failure. Nobody
   publishes on it because it is not a paper.
5. **Classical feature matching (SIFT/SuperPoint/LightGlue):** fails. Skin is
   textureless. Also mostly non-commercially licensed (§3.13).
6. **Point tracking (CoTracker/TAPIR):** category error across a 6-week gap. They
   need video. Excellent *within* a session.

### The error budget — quantified where possible, flagged where not

**The semantic-correspondence ceiling.** The best zero-shot semantic correspondence
result I found is **PCK@0.10 = 65.4** (supervised 85.6) on SPair-71k
[paper, arXiv:2311.17034, *Telling Left from Right*]. That metric deserves
translating, because it is routinely misread:

> PCK@0.1_bbox counts a keypoint correct if it lands within **10% of the object
> bounding box dimension** of the truth.

For a standing adult in frame, the bbox is ~1.7 m, so **PCK@0.1 tolerates ~17 cm**.
For a tightly-cropped forearm (~30 cm bbox), it tolerates **~3 cm**. So the honest
statement is: *state-of-the-art zero-shot semantic correspondence gets roughly
two-thirds of points within about three centimetres on a cropped limb, and one-third
worse than that* [inference from the published PCK definition and result — the
conversion to centimetres is mine, not the paper's]. Three centimetres is larger than
most things this product wants to measure. **This is the quantification the mandate
asked for, and it confirms the pessimistic prior.**

**The segmentation quantisation floor.** MediaPipe SelfieMulticlass outputs 256×256.
On a 1080-wide capture that is ~4 input pixels per output pixel. A one-output-pixel
boundary flip is several millimetres of apparent limb width — comparable to the
entire effect size we are trying to detect for "are my calves getting bigger."
Higher-resolution masks (SAM 2.1, MagicTouch at 768²) directly buy longitudinal
sensitivity. **This is the clearest lever in the dossier.**

**The dominant error term.** In rank order, for a monocular phone pipeline:

1. **Pose** — dominant, and worse than it looks. Pose changes the silhouette
   *and* the surface correspondence *and* the foreshortening simultaneously. The
   3D-TBP work names *"large non-isometric deformation"* as failure mode #1 even
   with full 3D input.
2. **Focal length / subject-camera distance** — a perspective change is
   indistinguishable from a size change in a silhouette measurement. This is a
   *drifting* bias, not a stable one, because the user does not stand in the same
   place twice. `src/analysis/body.ts` is fully exposed to this today.
3. **Segmentation boundary placement** — mask resolution + threshold + lighting on
   the boundary.
4. **Lighting** — moves the skin gate, moves the redness index, moves boundary
   contrast. `src/analysis/face.ts`'s redness and PIH metrics are directly exposed.
5. **Correspondence init** — which patch got matched at all.
6. Expression, hydration, clothing — real but smaller than the above.

**Is the bias stable or drifting?** This is the question the mandate says overrides
headline numbers, and the answer is bad: **the dominant terms drift.** A constant
+2 cm from a systematically thick mask edge would be *fine*. But pose, distance, and
lighting vary session to session, so ε(t) moves, and it moves by more than the
biological signal. A calf circumference changing 1% over six weeks is ~3 mm; the
pose-and-perspective term alone plausibly exceeds that [inference — I found no study
that measures it].

**The headline absence.** I searched arXiv systematically for test-retest /
repeatability / scan-rescan studies of body segmentation and body measurement. The
results are *entirely* medical imaging: CT-FM whole-body segmentation across
test-retest [arXiv:2501.09001], FatSegNet abdominal MRI with ICC 0.998/0.996
[arXiv:1904.02082], UK Biobank kidney MRI [arXiv:2006.06996]. The one non-medical hit
is **dairy cattle body weight from depth video** [arXiv:2307.01383]. There were
**zero RGB-photograph human external body measurement studies reporting test-retest
data.**

Read that again. The medical imaging community routinely reports ICC and test-retest
reliability because clinicians will not accept a measurement without it. The computer
vision community, which supplies every model in this dossier, essentially never does.
**Our product's core quality metric is one that our entire upstream supply chain
declines to measure.** We will have to measure it ourselves, on ourselves, and it
should be the first probe we run — before adopting anything.

---

## 6. Kill list

- **Sapiens v1 (all weights)** — research-only weights: `facebook/sapiens-*` on
  Hugging Face are **CC-BY-NC 4.0**. Flatly non-commercial.
- **CoTracker / CoTracker3** — research-only weights: repo `LICENSE.md` is
  **Creative Commons Attribution-NonCommercial 4.0**, verified by fetching the file.
  (Repo is otherwise healthy: 5,081 stars, pushed 2026-03-03.) Use TAPIR instead.
- **DUSt3R** — research-only weights: LICENSE reads *"licensed under the Creative
  Commons Attribution-NonCommercial-ShareAlike 4.0 license"*, verified directly.
- **MASt3R** — same Naver licence family as DUSt3R; `NOASSERTION` on GitHub.
  Assume non-commercial.
- **FastSAM** — license: **AGPL-3.0**, verified by fetching the LICENSE file
  (Ultralytics lineage). Network-copyleft is incompatible with a proprietary product.
- **YOLO-World** — license: **GPL-3.0** on `AILab-CVC/YOLO-World`; the Ultralytics
  packaging is AGPL-3.0. Also superseded — SAM 3 crushes this class of model.
- **SuperGlue** — license: Magic Leap non-commercial, *"noncommercial internal
  research purposes"*, verified.
- **SuperPoint** — license: same Magic Leap non-commercial text, verified. **This is
  the less-obvious half of the trap; LightGlue's Apache-2.0 does not launder it.**
- **EdgeSAM** — license: **S-Lab License 1.0** — *"In the event that redistribution
  and/or use for commercial purpose … is required, please contact the contributor(s)"*.
  Requires negotiation; not shippable off the shelf.
- **NanoSAM** — abandoned: last push `2023-11-20`, nearly three years cold.
- **EfficientSAM** — abandoned: last push `2024-12-24`; superseded by SAM 2.1-tiny
  which is smaller-in-practice and better maintained.
- **Grounding DINO 1.5 / 1.6, DINO-X** — commercial API only; sending user body and
  face imagery to a vendor cloud breaks the product's no-egress commitment outright.
  Non-negotiable given the stated privacy posture.
- **Florence-2** — worse than OS/OSS primitive for our task: it is a
  captioning/grounding generalist whose segmentation output is coarse polygon-level;
  SAM 2.1 + MediaPipe dominates it on mask quality at lower cost. (Licence is MIT on
  the Microsoft HF cards — **UNVERIFIED**, I did not fetch the card; noting because
  it is the one kill here made on capability rather than licence.)
- **OWLv2** — worse than alternatives: **17.3 cgF1** on SA-Co vs SAM 3's 54.1
  [paper, arXiv:2511.16719]. Apache-2.0 and honourable, just outclassed.
- **APE-D** — worse: 16.4 cgF1, same source.
- **Graphonomy** — abandoned; repo did not resolve; superseded by Sapiens2/MediaPipe.
- **GeoAware-SC (`Junyi42/GeoAware-SC`)** — license: **no LICENSE file at all**
  (GitHub API returns null). The *paper's* numbers are load-bearing for §5, but the
  code cannot be used. 152 stars, pushed 2025-07-31.
- **DIFT** — MIT and honest (775 stars), but diffusion-feature extraction requires
  running a Stable Diffusion UNet forward pass per image. Friction and payload are
  absurd for a browser PWA, and the underlying SD weights carry their own
  CreativeML/OpenRAIL terms. Rejected on dependency weight, not on licence.
- **VGGT** — licence is the **"VGGT License"** (Meta "Research Materials" family).
  I read the grant: it is *not* explicitly non-commercial and is shaped like the SAM
  and DINOv3 licences. However it **incorporates an Acceptable Use Policy by
  reference which I did not fetch**. `UNVERIFIED — do not assume clean.` Held out of
  the main table for that reason, not rejected on the merits (14,304 stars, pushed
  2026-05-19).
- **LoFTR** — stale (last push 2024-05-31) and, more fundamentally, a
  texture-matching method applied to a textureless surface. See §3.13.
- **SCHP / classical human parsing** — weights licence unstated, Google-Drive-hosted,
  research-dataset provenance; superseded on accuracy by a wide margin.
- **TinySAM 2 / EfficientSAM3 / PicoSAM2 / Q-SAM2** — all promising-looking 2025–26
  efficiency work (arXiv:2605.18013, 2511.15833, 2506.18807, 2506.09782). Not
  rejected on merit; **deferred** because none had a verified weights licence or a
  maintenance track record at the time of this pass. PicoSAM2's *"14.3 ms on IMX500,
  1.3 M parameters"* [paper] is striking and worth a follow-up if in-sensor or
  ultra-low-power deployment ever matters.

---

## 7. Open gaps

Ordered by how much they should worry us.

1. **Nobody has measured cross-session skin-patch re-localisation from monocular
   photos. At all.** Not accuracy, not repeatability, not failure rate. The nearest
   evidence requires a 3D total-body-photography rig and tops out at 89.9% within
   10 mm on high-contrast lesions. **This is the product's central primitive and it
   is unevidenced.** Everything else on this list is a footnote to it.

2. **No test-retest data exists for any segmentation model in this dossier.** Zero.
   A systematic arXiv search for repeatability/test-retest/scan-rescan in body
   segmentation returned only medical imaging (CT/MRI) and one dairy-cattle paper.
   The CV field publishes single-pass mIoU and stops. We must generate this ourselves.

3. **DensePose's error has never been expressed in centimetres.** GPS/GPSm are
   kernel-weighted similarity scores, not distances. The single most conceptually
   correct primitive for our product cannot be budgeted for, because its error is
   reported in units that do not convert. A probe measuring UV drift of a physically
   marked point across two sessions would be genuinely new information.

4. **No DINOv2/DINOv3 baseline exists in the lesion-tracking literature.** All three
   3D-TBP papers predate or ignore modern self-supervised dense features; the learned
   baselines tried were DiffusionNet (12%) and SMPL-NICP (30.9%). Running DINOv3
   features against the released 25 K-lesion-pair benchmark is a cheap, high-value
   experiment that would tell us the ceiling of the composed pipeline in §4.

5. **The Sapiens2 "biometric processing" clause is unresolved and blocking.** It
   gates the best human-parsing model in existence. This needs a written legal read,
   not an engineering opinion. Note that the same clause does **not** appear in the
   SAM License or the DINOv3 License — Meta is clearly drawing a deliberate
   distinction between human-specific and general models, which is itself a signal.

6. **In-browser latency for anything above ~50 M params is unmeasured.**
   `transformers.js` lists SAM3/DINOv3 support and WebGPU, and ONNX exports exist on
   the Hub, but I found **no published in-browser benchmark** for any of them. The
   entire client-side thesis rests on an unbenchmarked assumption.

7. **MediaPipe model-bundle licences are unverified.** The repo is Apache-2.0 and the
   docs are CC-BY-4.0, but I did not open the per-bundle model-card PDFs. Two ADOPT
   verdicts partially rest on this. Cheap to close; close it before shipping.

8. **DINOv3's NAVI 3D-correspondence and DAVIS tracking tables were not extracted.**
   The arXiv HTML truncated on every attempt. The numbers exist; get the PDF.

9. **Focal length / subject distance is an uncontrolled, drifting confounder and no
   candidate here addresses it.** It is arguably a bigger threat to longitudinal
   sensitivity than segmentation quality, and it belongs to `capabilities/capture/`
   and `capabilities/depth/` — but it will silently destroy any measurement this
   surface produces if those capabilities do not solve it.

10. **The "no lesion in the patch" case has no evidence and no plan.** Every
    demonstrated millimetre-class result in the literature keys on pigmented lesions.
    For featureless skin the honest current answer is "±3 cm, per SPair-derived
    inference," and the product must either say so or not offer the feature.

---

## 8. Sources

All accessed **2026-08-28**.

**Repositories (health data from the GitHub REST API):**
- https://github.com/facebookresearch/sam3 — 11,511★, 345 open, pushed 2026-08-26
- https://github.com/facebookresearch/sam3/blob/main/LICENSE — SAM License text
- https://github.com/facebookresearch/sam3/blob/main/RELEASE_SAM3p1.md — SAM 3.1 notes
- https://github.com/facebookresearch/sam2 — 19,776★, 482 open, pushed 2026-05-30
- https://raw.githubusercontent.com/facebookresearch/sam2/main/README.md — checkpoint table, Apache-2.0 weights statement
- https://github.com/facebookresearch/dinov3 — 11,260★, 157 open, pushed 2026-07-15
- https://github.com/facebookresearch/dinov3/blob/main/LICENSE.md — DINOv3 License text
- https://github.com/facebookresearch/dinov3/issues/28 , /issues/31 — licence-intent discussion [secondary]
- https://github.com/facebookresearch/dinov2 — 13,272★, 297 open, pushed 2026-06-03, Apache-2.0
- https://github.com/facebookresearch/sapiens2 — 922★, 5 open, pushed 2026-05-24
- https://raw.githubusercontent.com/facebookresearch/sapiens2/main/README.md — release dates, variants, tasks
- https://github.com/facebookresearch/sapiens2/blob/main/LICENSE.md — biometric-processing prohibition
- https://github.com/facebookresearch/detectron2 — 34,692★, 585 open, pushed 2026-08-19, Apache-2.0
- https://github.com/facebookresearch/detectron2/blob/main/projects/DensePose/README.md
- https://github.com/facebookresearch/detectron2/blob/main/projects/DensePose/doc/DENSEPOSE_CSE.md
- https://github.com/facebookresearch/detectron2/blob/main/projects/DensePose/doc/RELEASE_2021_03.md
- https://github.com/google-ai-edge/mediapipe — 36,759★, 549 open, pushed 2026-08-28, Apache-2.0
- https://github.com/google-deepmind/tapnet — 1,969★, 32 open, pushed 2026-07-22
- https://raw.githubusercontent.com/google-deepmind/tapnet/main/LICENSE — Apache-2.0
- https://github.com/facebookresearch/co-tracker — 5,081★, 102 open, pushed 2026-03-03
- https://raw.githubusercontent.com/facebookresearch/co-tracker/main/LICENSE.md — CC BY-NC 4.0
- https://github.com/ChaoningZhang/MobileSAM — 5,858★, 119 open, pushed 2026-05-05, Apache-2.0
- https://github.com/yformer/EfficientSAM — 2,492★, pushed 2024-12-24, Apache-2.0
- https://github.com/chongzhou96/EdgeSAM — 1,174★, pushed 2025-05-24
- https://raw.githubusercontent.com/chongzhou96/EdgeSAM/master/LICENSE — S-Lab License 1.0
- https://github.com/NVIDIA-AI-IOT/nanosam — 910★, pushed 2023-11-20
- https://github.com/SysCV/sam-hq — 4,256★, 110 open, pushed 2025-09-12, Apache-2.0
- https://raw.githubusercontent.com/CASIA-IVA-Lab/FastSAM/main/LICENSE — AGPL-3.0
- https://github.com/IDEA-Research/GroundingDINO — 10,522★, 325 open, pushed 2024-08-12
- https://github.com/IDEA-Research/Grounded-Segment-Anything — 17,713★, pushed 2024-09-05
- https://github.com/IDEA-Research/Grounded-SAM-2 — 3,710★, 58 open, pushed 2025-11-11
- https://github.com/AILab-CVC/YOLO-World — 6,530★, pushed 2025-02-26, GPL-3.0
- https://github.com/cvg/LightGlue — 4,739★, 101 open, pushed 2026-02-18, Apache-2.0
- https://raw.githubusercontent.com/magicleap/SuperGluePretrainedNetwork/master/LICENSE — non-commercial
- https://raw.githubusercontent.com/magicleap/SuperPointPretrainedNetwork/master/LICENSE — non-commercial
- https://github.com/verlab/accelerated_features (XFeat) — 1,718★, 74 open, pushed 2025-01-15, Apache-2.0
- https://github.com/zju3dv/LoFTR — 2,950★, pushed 2024-05-31, Apache-2.0
- https://github.com/princeton-vl/RAFT — 4,091★, pushed 2025-08-24, BSD-3-Clause
- https://github.com/Tsingularity/dift — 775★, pushed 2024-05-14, MIT
- https://github.com/Junyi42/GeoAware-SC — 152★, pushed 2025-07-31, **no licence file**
- https://github.com/GoGoDuck912/Self-Correction-Human-Parsing — 1,253★, pushed 2024-08-30, MIT (code only)
- https://raw.githubusercontent.com/GoGoDuck912/Self-Correction-Human-Parsing/master/README.md — mIoU figures
- https://github.com/facebookresearch/vggt — 14,304★, pushed 2026-05-19
- https://raw.githubusercontent.com/facebookresearch/vggt/main/LICENSE.txt — VGGT License grant
- https://raw.githubusercontent.com/naver/dust3r/main/LICENSE — CC BY-NC-SA 4.0
- https://github.com/naver/mast3r — 3,090★, pushed 2025-06-30
- https://github.com/huggingface/transformers.js — 16,277★, 274 open, pushed 2026-08-28, Apache-2.0

**Papers:**
- SAM 3: Segment Anything with Concepts — https://arxiv.org/abs/2511.16719 (+ https://arxiv.org/html/2511.16719v1)
- Sapiens2 — https://arxiv.org/abs/2604.21681 (+ https://arxiv.org/html/2604.21681v1), submitted 2026-04-23
- DINOv3 — https://arxiv.org/abs/2508.10104 (+ https://arxiv.org/html/2508.10104v1), submitted 2025-08-13
- Sapiens (v1) — https://arxiv.org/html/2408.12569v1
- MobileSAM — https://arxiv.org/abs/2306.14289
- DensePose — https://arxiv.org/abs/1802.00434
- Continuous Surface Embeddings — https://arxiv.org/pdf/2011.12438
- Telling Left from Right: Identifying Geometry-Aware Semantic Correspondence — https://arxiv.org/abs/2311.17034
- Skin3D — https://arxiv.org/abs/2105.00374 (Medical Image Analysis 77:102329, 2022)
- Skin Lesion Correspondence Localization in Total Body Photography — https://arxiv.org/abs/2307.09642 (+ https://arxiv.org/html/2307.09642v2)
- Revisiting Lesion Tracking in 3D Total Body Photography — https://arxiv.org/abs/2412.07132 (+ https://arxiv.org/html/2412.07132v2)
- A Shape-Aware Total Body Photography System — https://arxiv.org/abs/2505.16228
- The iToBoS dataset — https://arxiv.org/abs/2501.18270
- Unsupervised Skin Feature Tracking with Deep Neural Networks — https://arxiv.org/abs/2405.04943
- TAP-Vid — https://arxiv.org/abs/2211.03726
- CoTracker — https://arxiv.org/abs/2307.07635
- LocoTrack (Local All-Pair Correspondence for Point Tracking) — https://arxiv.org/abs/2407.15420
- Tracking Any Point Methods for Markerless 3D Tissue Tracking — https://arxiv.org/abs/2508.07851
- Segmental Longitudinal Strain in Transesophageal Echocardiography — https://arxiv.org/abs/2511.02210
- EfficientSAM3 — https://arxiv.org/abs/2511.15833
- TinySAM 2 — https://arxiv.org/abs/2605.18013
- PicoSAM2 — https://arxiv.org/abs/2506.18807
- Q-SAM2 — https://arxiv.org/abs/2506.09782
- CT-FM (test-retest, medical) — https://arxiv.org/abs/2501.09001
- FatSegNet (test-retest ICC, medical) — https://arxiv.org/abs/1904.02082
- UK Biobank kidney MRI — https://arxiv.org/abs/2006.06996
- Depth-video dairy cow body weight (repeatability) — https://arxiv.org/abs/2307.01383
- Textureless-matching context: https://arxiv.org/abs/2606.21258 , https://arxiv.org/abs/2507.11333 , https://arxiv.org/abs/2603.20045 , https://arxiv.org/abs/2607.25389

**Vendor documentation and model cards:**
- https://developers.google.com/edge/mediapipe/solutions/vision/image_segmenter
- https://developers.google.com/edge/mediapipe/solutions/vision/interactive_segmenter
- https://huggingface.co/docs/transformers.js/index
- https://huggingface.co/facebook/sam3 — 0.9 B params, gated, licence "other"
- https://huggingface.co/facebook/sapiens-seg-1b — CC-BY-NC 4.0, 28 classes, 1024×768
- https://huggingface.co/facebook/sapiens
- https://huggingface.co/IDEA-Research/grounding-dino-base — apache-2.0, 0.2 B, 52.5 AP
- https://huggingface.co/models?other=onnx&search=sam3 — ONNX export listing
- https://ai.meta.com/blog/segment-anything-model-3/ [vendor blog — referenced via search index, not fetched directly]

**Secondary sources (labelled as such, not relied upon for any number in §1–§7):**
- https://blog.roboflow.com/what-is-sam3/
- https://the-decoder.com/meta-makes-its-state-of-the-art-dinov3-image-analysis-model-available-for-commercial-projects/
- https://biggo.com/news/202508160125_DINOv3_Commercial_License_Controversy
- https://www.labellerr.com/blog/sam-3-vs-sam-3-1-performance-comparison/
- https://mlhonk.substack.com/p/60-sapiens-and-sapiens2

**Local repo files consulted for grounding:**
- `/Users/fireheartjerry/Code/axis-fitness/src/analysis/body.ts`
- `/Users/fireheartjerry/Code/axis-fitness/src/analysis/face.ts`
- `/Users/fireheartjerry/Code/axis-fitness/brownfield/DOSSIER_TEMPLATE.md`
