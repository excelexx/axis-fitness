# Capability dossier — THE GOAL/QUESTION → MEASUREMENT COMPILER

Area: `compiler`
Author: brownfield survey agent
Accessed / researched: **2026-08-28** (all "accessed" stamps below are this date unless stated)
Repo state at time of writing: `main` @ `c1942fe`, prototype compiler lives in
`/Users/fireheartjerry/Code/axis-fitness/src/goals/parser.ts` (275 lines) and
`/Users/fireheartjerry/Code/axis-fitness/src/goals/lexicon.ts` (194 lines).

---

## 1. Scope

This dossier covers the layer that turns a natural-language question about a
user's own body ("are my eye bags improving?", "track this exact patch of my
left forearm", "are my calves getting bigger?") into an **executable measurement
plan**: infer the observable target, resolve that target to pixels/anatomy, pick
a metric with a defined unit, pick a capture protocol, and emit something the
rest of the system can run and re-run identically weeks later. Concretely I
covered: (a) the *composition mechanism* — LLM/VLM structured output, constrained
decoding, tool calling, program synthesis, visual-programming precedents;
(b) the *grounding step* — whether any model can reliably localise "the area
under my left eye" or "the outer edge of my calf", and what the measured
accuracy actually is; (c) *architectural precedents*, principally bioimage
analysis (CellProfiler / ImageJ / napari / BioImage.IO), which built this exact
product shape for cells two decades ago; (d) *ontologies and standards* that
could seed a metric catalogue instead of us inventing one (UBERON, FMA,
SNOMED CT, ISO 7250-1 / 8559-1 / 20685, ANSUR II); and (e) *adversarial
evidence* on whether a VLM can simply BE the product — i.e. whether it can see a
small longitudinal change at all.

**Explicitly NOT covered here** (belongs to sibling dossiers, do not duplicate):
the actual measurement primitives (`geometry`, `body`, `face`, `skin`), the
segmentation backbones themselves (`segmentation`), monocular depth and metric
scale recovery (`depth`), cross-session pose/patch re-identification and
alignment (`registration`), capture UX and pose guidance (`capture`), and the
trend/uncertainty statistics that consume the compiler's output (`statistics`).
Where a candidate straddles a boundary — SAM 3 is both a grounding tool for the
compiler and a segmentation backbone — I evaluate it **only as a target
localiser driven by a text phrase**, and say so.

One framing note that shapes every verdict below: the compiler's output is not
an answer, it is a **protocol**. A protocol that is 100% right once and 60%
right on the re-ask is worse than useless, because the metric it produces will
change for reasons unrelated to the body. So the number I hunt for throughout is
not "does the model understand the question" but **"does it emit the same plan,
grounded on the same physical target, on re-ask, on a different day, on a
slightly different photo."** That number is essentially absent from the
literature. That absence is the single most important finding in this dossier.

---

## 2. Candidate table

| Name | Kind | Input | Output | Platform | License (code / weights) | Maintained | Verdict |
|---|---|---|---|---|---|---|---|
| **Anthropic tool use + `strict: true`** | commercial-api | NL question + JSON schema | schema-conformant plan object | server-cpu (cloud) | proprietary / n-a | yes (Opus 5 current) | **ADOPT** (authoring-time / opt-in cloud tier only) |
| **Chrome Prompt API (Gemini Nano) `responseConstraint`** | os-api | NL question + JSON Schema | constrained JSON | browser | proprietary browser API / proprietary on-device weights | yes (stable Chrome 148) | **TRIAL** |
| **WebLLM + XGrammar** | oss-repo | NL question + JSON schema | constrained JSON, in-browser | browser (WebGPU) | Apache-2.0 / per-model (varies) | yes (18.6k★) | **TRIAL** |
| **MediaPipe Face Landmarker** | oss-model | face image | 478 3-D landmarks + 52 blendshapes | browser, ios, android | Apache-2.0 (samples) / model card UNVERIFIED | yes | **ADOPT** (as the *face* target address space) |
| **UBERON anatomy ontology** | dataset | — | body-structure term graph + synonyms | any | CC-BY | yes | **ADOPT** (vocabulary spine) |
| **ANSUR II public data** | dataset | — | 93 measurements × 6,082 subjects | any | UNLIMITED PUBLIC RELEASE | frozen (2017 release) | **ADOPT** (plausibility priors) |
| **ISO 7250-1 / 8559-1 / 20685-1** | paper-only (standard) | — | landmark + measurement definitions | any | paywalled ISO copyright | yes (7250-1 corrected 2025-04) | **ADOPT** (definitions, re-expressed; never copy text) |
| **CellProfiler architecture** | oss-repo | images + pipeline | per-object measurements | server-cpu (desktop) | BSD-3-Clause / n-a | yes | **TRIAL** (architecture; not the code) |
| **VisProg** | oss-repo | NL instruction | executable module program | server-gpu | Apache-2.0 / n-a (uses external LMs) | low (successor: CodeNav) | **ASSESS** (prior art, architecture) |
| **DSPy** | oss-repo | declarative module graph | optimised prompts/weights | server-cpu | MIT / n-a | yes (37.6k★) | **ASSESS** (offline plan-optimiser) |
| **Molmo 2 / MolmoPoint-8B** | oss-model | image + phrase | point(s) | server-gpu | UNVERIFIED (see §3.7) / UNVERIFIED | yes (Ai2, 2026) | **ASSESS** |
| **SAM 3 (promptable concept segmentation)** | oss-model | image + noun phrase | masks + instance ids | server-gpu | SAM License / gated on HF | yes (11.5k★, 264 issues) | **ASSESS** |
| **Outlines** | oss-repo | schema + LM | constrained decoding | server-cpu/gpu | Apache-2.0 / n-a | yes (15.7k★) | **ASSESS** (server tier only) |
| **BioImage.IO Chatbot / Omega** | oss-repo | NL task | generated + executed analysis code | server-cpu | UNVERIFIED | yes | **ASSESS** (precedent, not dependency) |
| **Gemini API detection + segmentation** | commercial-api | image + phrase | boxes/masks, 0–1000 normalised | server (cloud) | proprietary / n-a | yes (gemini-3.7-flash) | **HOLD** (egress) |
| **SNOMED CT body structure hierarchy** | dataset | — | clinical anatomy terms | any | Affiliate licence; **extra fees for web apps/browsers** | yes | **HOLD** (licence) |
| **ViperGPT** | oss-repo | NL query | Python program over vision APIs | server-gpu | **CC BY-NC 4.0** / n-a | low (25 commits) | **REJECT** (non-commercial) |
| **DiffSpot** | dataset/benchmark | image pairs | change-detection eval | — | UNVERIFIED | new (2026-05) | **ASSESS** (evidence, adopt the *method*) |
| **VLM-SubtleBench** | dataset/benchmark | image pairs | subtle-comparison eval | — | UNVERIFIED | new (2026-03) | **ASSESS** (evidence) |
| **PointArena / Point-Bench** | dataset/benchmark | image + phrase | pointing eval | — | paper CC BY 4.0; data UNVERIFIED | yes | **ASSESS** (evidence; must be re-cut for bodies) |
| **Partonomy / PACO** | dataset | images | part masks + attributes | — | PACO: MIT; Partonomy UNVERIFIED | yes | **ASSESS** (evidence: **no human parts**) |

---

## 3. Per-candidate detail

### 3.1 Anthropic tool use with strict schema conformance — **ADOPT (constrained tier)**

- Canonical URL: https://platform.claude.com/docs/en/agents-and-tools/tool-use/overview — accessed 2026-08-28
- Current model referenced throughout the docs: `claude-opus-5`; `claude-sonnet-5`,
  `claude-haiku-4.5` also current. Tool-use system-prompt overhead for Opus 5 is
  **286 tokens** (`auto`/`none`) or **406 tokens** (`any`/`tool`) [vendor].
- Mechanism: you pass a tool with an `input_schema` (JSON Schema); the model
  returns a `tool_use` block whose `input` is your plan object. Docs state:
  *"Add `strict: true` to your custom tool definitions to ensure Claude's tool
  calls always match your schema exactly."* [vendor,
  https://platform.claude.com/docs/en/agents-and-tools/tool-use/strict-tool-use,
  2026-08-28]

**Accuracy claims.** Vendor claims exact schema conformance under `strict: true`
[vendor]. Note what this does and does not buy: it guarantees the plan is
*well-formed*, never that it is *correct* or *stable*. The same docs contain an
explicit reliability caveat that matters enormously to us [vendor, verbatim]:

> "If the user's prompt doesn't include enough information to fill all the
> required parameters for a tool, Claude Opus is much more likely to recognize
> that a parameter is missing and ask for it. Claude Sonnet might ask... But it
> might also infer a reasonable value. ... This behavior is not guaranteed."

For a measurement compiler this is the whole ballgame. "Are my eye bags
improving?" underspecifies laterality, illumination, gaze, and whether the
metric is area, protrusion shadow, or colour. A model that *silently infers a
reasonable value* for those will infer a **different** reasonable value next
month, and the resulting time series will move for compiler reasons. The
mitigation is architectural, not prompt-level: make every under-determined field
non-inferable by construction (enum with no default, plus a `clarify` branch),
and **freeze the resolved plan into the target record on first capture** so
later sessions replay it rather than recompile it.

- REPEATABILITY: **no published data found** for plan-level test-retest of
  tool-calling compilers — not from Anthropic, not from any third party I could
  locate. There is no published "same question, N re-asks, how many identical
  plans" number for any frontier model.
- Latency/hardware: cloud; no on-device cost.
- Capture friction: zero (text only).
- **Architectural cost under our privacy commitment: text-only is fine, images
  are not.** Sending the question text to a cloud model is a much smaller
  commitment than sending body/face imagery, but it is still egress and the
  repo's hard no-egress guard (`src/security/egress.ts`) currently forbids it
  outright. If used, it must be an explicit, off-by-default, text-only tier, and
  the guard must be able to prove images never travel with it.
- What it eliminates from our product: the entire NL→structured-plan mechanism,
  including clause splitting, negation handling and multi-goal decomposition
  that `parser.ts` implements by hand. What remains unsolved: everything about
  *grounding to pixels*, *metric validity*, *protocol reproducibility*, and
  *uncertainty*. It gets you a JSON object, not a measurement.

### 3.2 Chrome Prompt API — Gemini Nano with `responseConstraint` — **TRIAL**

- Canonical URL: https://developer.chrome.com/docs/ai/prompt-api — accessed 2026-08-28
- Status [vendor]: **stable in Chrome 148**; initial release Chrome 138; an
  origin trial covers sampling parameters in 148; extension support carries
  legacy sampling params.
- Model: "Gemini Nano model in Chrome" [vendor].
- Structured output [vendor, verbatim]: *"Add the `responseConstraint` field to
  `prompt()` or `promptStreaming()` method to pass a JSON Schema."*
- Hardware requirements [vendor]: Windows 10/11, macOS 13+, Linux, or ChromeOS
  Platform 16389.0.0+; **at least 22 GB free** on the Chrome-profile volume;
  **>4 GB VRAM**, or **16 GB RAM and 4 CPU cores**; unmetered connection for the
  one-time model download.

This is the single best fit for our privacy posture: an on-device LLM with
JSON-Schema-constrained decoding, no egress, no bundle cost (the model is the
browser's, not ours), reachable from a PWA. It is the reason a
frontier-model-quality compiler is plausible *without* breaking the no-egress
guard.

- Accuracy: **no published accuracy numbers for Gemini Nano on plan-generation
  or schema-following** were found [inference: absence, not a negative result].
  Nano is a small model; expect materially worse ambiguity handling and clause
  decomposition than Opus/Gemini Pro class.
- REPEATABILITY: **no published data found.**
- Failure modes: availability is conditional (22 GB free disk is a real
  exclusion on cheap laptops and most tablets; the API is Chromium-only, so
  Safari/iOS users have nothing). Any design must degrade to the deterministic
  `parser.ts` path, not error.
- Capture friction: zero.
- What it eliminates: the NL front end for the ~60–70% of our users on desktop
  Chromium [inference]. What remains: the whole grounding and protocol problem,
  plus a hard fallback obligation for everyone else.

### 3.3 WebLLM + XGrammar — **TRIAL**

- WebLLM: https://github.com/mlc-ai/web-llm — accessed 2026-08-28. **Apache-2.0**,
  18.6k★, 1.4k forks, 437 commits, active. "High-performance in-browser LLM
  inference engine ... with hardware acceleration", WebGPU, no server. Supports
  Llama 3, Phi-3, Gemma-2B, Mistral, Qwen 0.5B/1.5B/7B via
  `prebuiltAppConfig.model_list`; OpenAI-compatible API; Web Worker / Service
  Worker; **structured JSON generation** [vendor].
- XGrammar: https://github.com/mlc-ai/xgrammar — accessed 2026-08-28.
  **Apache-2.0**, 1.8k★, 194 forks, 523 commits, 45 open issues; **XGrammar-2
  released May 2026** [vendor]. Claims *"constrained decoding to ensure 100%
  structural correctness"* for JSON, regex and custom CFGs with "near-zero
  overhead" [vendor]. JS API exists; WebLLM is listed as a collaborator project.
  Explicit browser/WASM/WebGPU support for XGrammar itself: **UNVERIFIED** from
  the repo page — verify before committing.

This is the licence-clean, cross-browser version of §3.2. It works on Safari and
Firefox wherever WebGPU is available, and it lets us pin an exact model version —
which matters more than raw quality, because **a compiler that silently upgrades
is a compiler whose historical plans no longer reproduce**. Pinning is a
first-class requirement, and only the self-hosted-weights path gives it to us.

- Cost: model weights must be downloaded to the client. A 1.5B–3B quantised
  model is roughly 0.9–2.0 GB [inference from typical q4 sizes; verify]. That is
  a serious first-run friction cost for a PWA whose current value proposition is
  "opens instantly, works offline".
- REPEATABILITY: **no published data found.** However this stack uniquely
  permits us to *manufacture* determinism: fixed weights + greedy decoding
  (temperature 0) + a grammar makes plan generation reproducible bit-for-bit on
  the same machine. That is a genuine advantage over any cloud API, where the
  serving stack can change under you.
- Model weights licence: **varies per model and must be checked individually.**
  Llama models carry the Llama Community Licence (acceptable-use + >700M MAU
  clause); Gemma carries the Gemma Terms; Qwen and Phi are more permissive. Do
  not assume WebLLM's Apache-2.0 covers weights — it does not.
- What it eliminates: the same NL front end as §3.2, cross-browser, offline,
  pinnable. What remains: grounding, protocol, uncertainty; plus a download-size
  UX problem.

### 3.4 MediaPipe Face Landmarker — **ADOPT (as the face target address space)**

- Canonical URL: https://developers.google.com/edge/mediapipe/solutions/vision/face_landmarker
  — accessed 2026-08-28 (the `ai.google.dev` path 301s here).
- Output [vendor]: *"an estimate of 478 3-dimensional face landmarks"*, plus a
  blendshape model predicting **52 blendshape scores**.
- Platforms [vendor]: Android, Python, **Web (JavaScript)**, iOS.
- Licence: page content CC BY 4.0, code samples Apache 2.0 [vendor]. The
  **model-card licence for FaceMesh-V2 / Blendshape is UNVERIFIED** — the
  documented model-card PDF URL I tried returned 404. Verify before shipping;
  historically MediaPipe task models ship under Apache 2.0, but do not assert it.
- Accuracy: the docs give **no quantified accuracy or latency**; they say only
  that the detector is "lightweight and accurate" and "optimized for mobile GPU
  inference" [vendor]. Treat the absence as an absence.
- REPEATABILITY: **no published data found** for landmark test-retest under
  re-capture. This is a real hole: for "are my eye bags improving?" the whole
  measurement is the few-millimetre region under the lower lid, and landmark
  jitter is directly additive to the metric.

**Why this is nonetheless the most important entry in the dossier.** The hardest
step of the compiler is not parsing the sentence, it is *addressing the target*.
The literature's answer to "point at the area under my left eye" is a VLM
pointing at pixels, and §3.7 shows that is not accurate or stable enough. The
alternative answer is: **do not ground in pixels at all — ground in a canonical
topology.** A 478-vertex face mesh is a dense, named, cross-session-stable
coordinate system for the face. "Under my left eye" becomes a *fixed set of mesh
vertex indices*, defined once by us, not re-inferred per session. The compiler's
grounding step then reduces to `phrase → region-of-mesh` — a lookup into a
catalogue we author — and the per-session variance collapses from "VLM pointing
error" to "landmark fitting error", which is smaller and, crucially, has
*stationary* bias rather than drifting bias.

The same trick generalises: for the body, a dense surface parameterisation
(DensePose-style UV, SMPL-family templates — see the `registration` and
`geometry` dossiers, and note the SMPL commercial-licence trap lives there) plays
the same role. For arbitrary skin patches, the address is a registered patch
descriptor, not a phrase.

- Capture friction: one selfie frame, sub-second, no special hardware.
- What it eliminates: the entire face-region grounding problem, for the subset of
  targets that lie on the face mesh. What remains: everything off-mesh (hairline,
  jaw swelling extending below the mesh boundary, arbitrary forearm patches), and
  the empirical question of landmark repeatability, which we must measure
  ourselves.

### 3.5 UBERON — **ADOPT (vocabulary spine)**

- Canonical URLs: https://bioregistry.io/uberon , https://www.ebi.ac.uk/ols4/ontologies/uberon
  — accessed 2026-08-28. Paper: Mungall et al., *Genome Biology* 2012,
  https://genomebiology.biomedcentral.com/articles/10.1186/gb-2012-13-1-r5
- Licence: *"Uberon content and its derivatives are licensed under CC-BY"*
  [vendor/bioregistry]. This is the cleanest anatomy licence available.
- Content: cross-species anatomy ontology, species-neutral, with extensive
  cross-references into species-specific ontologies **including FMA**, and
  semantics-free cross-references to SNOMED (the Uberon docs note SNOMED
  mappings are deliberately *not* formalised because of SNOMED's
  Structure-Entire-Parts construction) [vendor].

**Fit assessment.** Uberon gives us, for free and under CC-BY: a canonical id per
body structure, a rich synonym set (which is exactly what `lexicon.ts` is
hand-rolling today — "calves/calf/lower legs/gastrocnemius" is a synonym set
Uberon already curates), and a part-of hierarchy that lets the compiler resolve
"my leg" to a set of measurable sub-structures. It is *not* a measurement
ontology: it has no notion of "circumference at the maximal girth of the
gastrocnemius". So the correct brownfield is **Uberon as the noun space, ISO/
ANSUR as the verb space**, and our metric catalogue as the product of the two.

- Caveat: Uberon is huge and multi-species. Shipping it whole into a PWA is
  absurd. The right move is a build-time extraction of the human-relevant,
  externally-visible subtree (order 10²–10³ terms), with synonyms, baked into a
  static JSON asset with the CC-BY attribution carried in the bundle.
- REPEATABILITY: n/a (static resource — which is itself the point: a static
  vocabulary cannot drift).

### 3.6 ANSUR II + ISO 7250-1 / 8559-1 / 20685-1 — **ADOPT (definitions and priors)**

**ANSUR II** — https://www.openlab.psu.edu/datasets/ansur2/ and the release
memo http://tools.openlab.psu.edu/publicData/ANSURII-MFR.pdf — accessed 2026-08-28.
- Content: **93 directly-measured anthropometric variables** plus 15
  demographic/administrative variables, on **6,082 subjects (4,082 men, 1,986
  women)**, collected Oct 2010 – Apr 2012 by NSRDEC, published internally 2012,
  released publicly 2017 [paper/vendor].
- Licence: the release memo states the databases and documentation are
  *"reviewed and cleared for UNLIMITED PUBLIC RELEASE"* [vendor]. The OPEN Design
  Lab page carries no separate terms-of-use statement [vendor]. Treat as public
  domain (US Government work) but keep the memo alongside the data.
- Units gotcha [vendor]: all measurements in **millimetres**, except the variable
  named `weightkg`, which is in **hectograms**. A silent factor-of-10 waiting to
  happen.
- Known limitation, stated by the publishers [vendor]: the sample is US military
  personnel and *"will not accommodate most user populations in the intended
  manner"*. So it is a **plausibility prior, not a norm**. Its legitimate uses
  for us: (i) sanity bounds — reject a compiled plan whose predicted output falls
  outside physiological range; (ii) inter-measurement covariance — a strong prior
  for detecting when one metric moves implausibly relative to another, which is
  a *drift detector*, i.e. exactly the longitudinal-safety machinery we want;
  (iii) seeding the metric catalogue with 93 measurement names that real
  practitioners agreed on.

**ISO standards.** ISO 7250-1:2017 (basic human body measurement definitions and
landmarks; corrected version 2025-04), ISO 8559-1 (anthropometric definitions for
garment body measurement), ISO 20685-1:2018 (protocols for extracting the
ISO 7250-1 measurements from 3-D surface scans), ISO 15535 (anthropometric
databases). URLs: https://www.iso.org/standard/65246.html and
https://standards.globalspec.com/std/9897827/ISO%208559-1 — accessed 2026-08-28.

- **Licence trap, stated plainly:** ISO standards are copyrighted and sold per
  seat. You may implement the *measurement definitions* (facts and procedures are
  not copyrightable), and you may cite the clause numbers, but you **may not
  copy the definition text into the app, the repo, or the metric catalogue**.
  Budget for purchasing 7250-1 and 20685-1 (order low hundreds of GBP each) and
  write our own prose.
- Why these matter more than they look: ISO 20685-1 is literally the standard for
  *"protocols for the use of 3-D surface scanning systems to acquire data and
  measurements of the human body shape defined in ISO 7250-1"* [vendor]. That is
  a published, agreed, protocol-level specification of the thing our compiler
  emits. It is the closest existing artefact to "a measurement plan format", and
  it comes with landmark definitions that make measurements comparable across
  operators — which is the human analogue of our cross-session repeatability
  problem. Reusing it is exactly the brownfielding the brief asks for.
- REPEATABILITY: ISO 20685-2 (and the 20685 family generally) concerns evaluating
  the conformance of scanner-derived measurements to manually-taken ones,
  including inter-observer variation. I could **not** retrieve the numeric
  tolerance tables (paywalled) — **UNVERIFIED**, and worth buying the standard
  specifically to extract them, because they define the field's accepted
  test-retest envelope for exactly our measurements.

### 3.7 Visual grounding: Molmo 2 / MolmoPoint, SAM 3, Gemini, PACO, Partonomy — **ASSESS, and the news is bad**

This is the sub-section the brief cares most about: *can a VLM reliably ground
"the area under my left eye" to pixels?* Here is every number I could find.

**PointBench, as reported in the MolmoPoint paper**
(arXiv:2603.28069v1, submitted 2026-03-30, https://arxiv.org/html/2603.28069v1,
accessed 2026-08-28) [paper]:

| Model | Afford. | Spatial | Reason | Steerable | Count | **Avg** |
|---|---|---|---|---|---|---|
| **Human** | 92.3 | 83.6 | 87.8 | 86.3 | 95.6 | **89.1** |
| MolmoPoint-8B | 85.9 | 76.9 | 77.2 | **39.0** | 74.5 | **70.7** |
| Molmo2-8B | 84.8 | 71.3 | 71.5 | 44.5 | 71.4 | 68.7 |
| Gemini-2.5-Pro | 72.7 | 70.3 | 71.0 | 41.0 | 59.2 | 62.8 |

**PointArena / Point-Bench** (arXiv:2505.09990, https://arxiv.org/html/2505.09990v2,
accessed 2026-08-28) [paper]: ~1,000 pointing tasks across Spatial, Affordance,
Counting, Steerable, Reasoning. Molmo-72B ≈63% average, GPT-4o ≈51%,
Gemini-2.5-Pro ≈49%, Qwen2.5-VL-7B ≈49%, Claude ≈33%, LLaVA ≈28%; human
reference ≈95%+. **These are read off Figure 3 and are approximate — treat as
±3 pts** [paper, with reading caveat].

**Read the "Steerable" column.** Steerable pointing is *relative, instruction-
conditioned* pointing — "point to the left of X", "point at the outer edge of
Y". SOTA is **39.0** against a human **86.3**. That column is our use case
almost exactly. "The outer edge of my calf", "the area *under* my left eye",
"the patch just below the mole on my left forearm" are all steerable-relative
targets. **The best open pointing model in the world is at 45% of human
performance on the one category that matches our product.**

**Part-level grounding is worse, and does not cover humans.**
- Partonomy (arXiv:2505.20759, accessed 2026-08-28) [paper]: 862 part labels,
  534 object labels, built from PASCAL-Part + PartImageNet + PACO. Zero-shot
  part-identification macro-gIoU: **LISA-13B 7.0, GLaMM 5.9**, their new
  Plum-13B 27.4; fine-tuned LISA-13B 35.4, Plum-13B 41.6. GPT-4o scores 81.7 on
  the *multiple-choice* variant — i.e. models can *talk* about parts far better
  than they can *localise* them. The paper reports SOTA models "occasionally
  regurgitate object parts memorized from text-only pre-training" and that
  segmenting LMMs "lack the ability to ground fine-grained regions despite being
  trained on part segmentation data" [paper]. **The dataset contains no human
  body parts** — it is aircraft components, animal anatomy, tool parts.
- PACO (arXiv:2301.01795; PACO-LVIS is **MIT** licensed [dataset]) similarly
  **lacks the human class and its parts** — noted explicitly in the MMR paper
  (arXiv:2503.13881) [paper].

**Therefore:** *there is no published benchmark of fine-grained human-body-part
visual grounding.* Not for face sub-regions, not for limb landmarks, not for
"this patch of forearm". The closest proxies are human-parsing segmentation
datasets (LIP, CIHP, MHP) which are coarse (≈20 semantic classes: "left-arm",
"hair", "face") and, in most cases, research-use-only — licences **UNVERIFIED**,
flag before any use. Coarse human parsing does not answer "the area under my left
eye"; it answers "face".

**SAM 3** (arXiv:2511.16719, released 2025-11-19; repo
https://github.com/facebookresearch/sam3, accessed 2026-08-28): promptable
concept segmentation from a **short noun phrase** or image exemplar, returning
all instances; vendor claims a **2× gain over existing systems on PCS** [vendor].
Repo: 11.5k★, 264 open issues; weights **gated behind an access request on
Hugging Face**. Licence is the custom **SAM License**, which grants a
"non-exclusive, worldwide, non-transferable and royalty-free limited license ...
to use, reproduce, distribute, copy, create derivative works of, and make
modifications to the SAM Materials", subject to ITAR/Trade-Controls and
weapons/nuclear/espionage acceptable-use exclusions, a reverse-engineering
prohibition, and a research-publication attribution requirement [vendor, verbatim
from LICENSE]. **Commercial use is permitted** under those terms — SAM 3 is *not*
an SMPL-class trap — but it is not OSI-open, and the gating means you cannot
`npm install` your way to it. Critically: SAM 3's prompt is a **noun phrase**
("yellow school bus"). It is a *concept* segmenter, not a *steerable relative
region* segmenter. "The area under my left eye" is not a concept SAM 3 was built
to take.

**Gemini API** (https://ai.google.dev/gemini-api/docs/image-understanding,
accessed 2026-08-28) [vendor]: officially documents bounding boxes and
segmentation masks from natural-language prompts, coordinates normalised to
[0, 1000], demonstrated on `gemini-3.7-flash`; the page **does not document
point output**. No accuracy guarantees or caveats are given on that page. This
would require sending face/body imagery to Google — a direct violation of the
product's privacy commitment and the repo's egress guard. **HOLD.**

**Molmo licensing — check this properly before adopting.** The historical
`allenai/Molmo-7B-D-0924` model card states licence **`apache-2.0`**, base model
Qwen2-7B, vision backbone OpenAI CLIP ViT-L/14-336, and adds that the model is
"intended for research and educational use" with reference to Ai2 Responsible Use
Guidelines [vendor, https://huggingface.co/allenai/Molmo-7B-D-0924, accessed
2026-08-28]. **The weights licence for Molmo 2 and MolmoPoint-8B is UNVERIFIED** —
the arXiv "CC BY 4.0" tag applies to the *paper*, not the weights, and I did not
reach their model cards. Do not assume Apache-2.0 carries forward. Also note: an
8B model is a server-GPU proposition; it does not run in a browser, so adopting
it means either an egress tier or a native app with a multi-GB download.

- Capture friction of the whole grounding family: one frame, no special hardware.
  Friction is not the problem here; **accuracy and stability are**.
- REPEATABILITY: **no published data found** for pointing/grounding test-retest
  on re-captured images of the same target. Every number above is single-shot
  accuracy against a single annotation. Nobody has published "point at the same
  physical spot twice, on two photos of the same person, how far apart are the
  two points". That is the number that decides whether VLM grounding can carry a
  longitudinal product, and it does not exist.
- What it eliminates from our product: for coarse, nameable, concept-like targets
  ("my left calf", "my forehead"), SAM 3 or a pointing VLM plausibly solves
  target localisation. What remains unsolved: **every fine-grained, relative,
  or user-specific target** — which is most of the brief's motivating examples.

### 3.8 CellProfiler — **TRIAL (as architecture)**

- Canonical URL: https://cellprofiler.org ; repo https://github.com/CellProfiler/CellProfiler
- Licence: **BSD-3-Clause**, verified by fetching the LICENSE file at
  `https://raw.githubusercontent.com/CellProfiler/CellProfiler/main/LICENSE`
  (Broad Institute copyright; standard 3-clause terms including the
  no-endorsement clause) — accessed 2026-08-28. Note the 2011 paper text says
  "GPL v.2" for CellProfiler 2.0 [paper, PMC3072555] — **the licence changed**;
  the current LICENSE file is authoritative and is BSD-3-Clause. This is exactly
  the kind of stale-secondary-source error the mandate warns about.
- Papers: CellProfiler 3.0, *PLOS Biology* 2018 (PMC6029841); CellProfiler 4,
  *BMC Bioinformatics* 2021 (PMC8431850).

**Why this is the most instructive precedent in the dossier.** CellProfiler's
core abstraction is *"the image analysis pipeline, a series of steps that each
perform an image processing function such as illumination correction, object
identification (segmentation), and object measurement"* [paper, PMC3072555].
Modules are placed in sequence; the pipeline is a saved, shareable, re-runnable
artefact; measurement modules produce named, unit-bearing features (size, shape,
intensity, texture) per object. Twenty years of biology has run on this. It is
our architecture with cells in place of body parts.

Three lessons transfer directly, and one warning:

1. **The pipeline is the artefact, not the answer.** CellProfiler users share
   `.cppipe` files. Reproducibility comes from replaying a *frozen* pipeline over
   new plates, not from re-deciding the analysis each time. Our compiler must
   emit a durable, versioned, human-inspectable plan object that later sessions
   *execute* rather than *regenerate*. If the compiler runs every session, the
   compiler becomes an error term in the time series.
2. **Illumination correction is a first-class module, placed first.** Biology
   learned that the dominant longitudinal error term in plate imaging is
   illumination, and made correcting it a mandatory pipeline stage. The direct
   analogue for us is lighting/white-balance/exposure normalisation before any
   colour-derived metric (our `rednessIndex`, `pihCoverage`). It should be a
   compiler-inserted stage that the user cannot omit, not an optional quality gate.
3. **A closed catalogue of composable measurement primitives beats open-ended
   code generation.** CellProfiler does not ask an LLM to write novel image
   analysis; it exposes a finite, validated module set. This is precisely the
   argument `lexicon.ts` already makes in its header comment — a fixed vocabulary
   "cannot hallucinate a metric the app cannot measure". Keep that property.
   Constrained decoding over a closed metric catalogue is the right shape;
   free-form program synthesis (VisProg/ViperGPT style) is not, for a product
   that must produce a defensible number.
4. **Warning:** CellProfiler itself is a Python desktop application. We cannot
   ship it. This is a TRIAL of the *architecture*, an unambiguous REJECT of the
   *dependency*. Ditto napari (https://github.com/napari/napari, **BSD-3-Clause**,
   2.7k★, **1.1k open issues**, Qt desktop — accessed 2026-08-28) and the ImageJ
   macro language (https://imagej.net/scripting/macro, accessed 2026-08-28),
   whose recorder produces macros that, per the docs, *"often contain
   image-specific references that require manual editing for reuse"* — a
   cautionary note about naive record-and-replay of a plan that embedded
   session-specific coordinates. Our plan objects must be parameterised by
   *anatomical address*, never by pixel coordinates from the first session.

### 3.9 VisProg, ViperGPT, and the LLM-as-scientist line — **ASSESS / REJECT**

- **VisProg** — arXiv:2211.11559 (submitted 2022-11-18; **CVPR 2023 Best Paper**);
  repo https://github.com/allenai/visprog, **Apache-2.0**, 773★, 13 open issues,
  14 commits, maintainers now point to a successor project **CodeNav** — accessed
  2026-08-28. Mechanism: uses in-context learning to generate "python-like modular
  programs" whose each line invokes an off-the-shelf CV model, an image-processing
  routine, or a Python function; intermediate outputs feed later lines; produces
  an interpretable rationale alongside the answer [paper]. Demonstrated on
  compositional VQA, zero-shot reasoning on **image pairs**, knowledge tagging,
  and language-guided editing. The abstract reports no headline accuracy [paper].
- **ViperGPT** — repo https://github.com/cvlab-columbia/viper, 1.7k★, 15 open
  issues, 25 commits. **LICENSE is CC BY-NC 4.0** — verified verbatim: *"reproduce
  and Share the Licensed Material, in whole or in part, for NonCommercial purposes
  only"*, with NonCommercial defined as "not primarily intended for or directed
  towards commercial advantage or monetary compensation" — accessed 2026-08-28.
  **REJECT on licence.** This is the exact trap class the mandate flags, appearing
  outside the SMPL family: a famous, heavily-cited, apparently-open repo that is
  legally unusable in a commercial product.
- **LLM-as-scientist**: *"Why LLMs Aren't Scientists Yet: Lessons from Four
  Autonomous Research Attempts"*, Trehan & Chopra, arXiv:2601.03315, submitted
  2026-01-06 — accessed 2026-08-28 [paper]. Three of four autonomous
  paper-generation attempts failed. Six documented failure modes: training-data
  bias toward conventional approaches; implementation drift under execution
  pressure; context degradation over long multi-step tasks; **premature success
  declarations** (claiming completion while overlooking obvious errors);
  insufficient domain expertise; and **poor experimental judgment — weak ability
  to design scientifically meaningful experiments**.

  The last two are a direct indictment of the naive version of our product. A
  measurement compiler *is* an automatic experiment designer. The published
  evidence says frontier LLMs are specifically weak at this, and specifically
  prone to declaring success on a broken design. In a fitness app, "premature
  success declaration" cashes out as: the compiler emits a plan, the plan
  produces numbers, the numbers trend downward because of a protocol artefact,
  and the app confidently tells a user their acne is clearing when it is not.
  Related surveys: arXiv:2503.24047 (LLM-based scientific agents),
  arXiv:2501.04227 (Agent Laboratory), arXiv:2408.06292 (The AI Scientist) —
  accessed 2026-08-28.

- **Bioimage-analysis agents**, the closest live deployment of this idea:
  BioImage.IO Chatbot (*Nature Methods* 2024,
  https://www.nature.com/articles/s41592-024-02370-y) pairs an LLM with RAG over
  community-curated documentation plus specialised agents, and "autonomously runs
  analysis tasks from plain-language prompts" [paper]. Omega
  (https://zenodo.org/records/8240289) generates and executes code inside the
  napari viewer from prompts like "segment the nuclei" [paper]. Both are
  ASSESS-only for us: neither is a browser dependency, neither publishes
  reproducibility numbers, and both generate *code*, which is the property we
  most want to avoid in a measurement product.
- REPEATABILITY across this whole family: **no published data found.** Not one
  of these systems reports "same prompt, N runs, how many identical programs".

### 3.10 Constrained-decoding libraries: Outlines, XGrammar — **ASSESS / see §3.3**

- **Outlines** — https://github.com/dottxt-ai/outlines, **Apache-2.0**, 15.7k★,
  98 open issues, 1,325 commits; backends: transformers, llama.cpp, vLLM, Ollama,
  OpenAI, Gemini, Dottxt [vendor, accessed 2026-08-28]. Guarantees generated text
  matches a Pydantic model / JSON schema. Server-side only for our purposes; no
  browser story. ASSESS.
- **XGrammar** — see §3.3. The one to watch because of the WebLLM tie-in.
- **DSPy** — https://github.com/stanfordnlp/dspy, **MIT**, 37.6k★, 319 open
  issues [vendor, accessed 2026-08-28]. "Declarative Self-improving Python":
  compositional modules whose prompts and weights are *optimised* rather than
  hand-written. Relevance to us is offline, not runtime: DSPy is a plausible
  harness for **optimising our compiler against a held-out set of question→plan
  pairs**, then freezing the result into the shipped prompt/grammar. That is a
  legitimate, high-value use — it turns "prompt engineering" into a measurable
  engineering loop with a regression suite. It is not something we ship.

### 3.11 The evidence that a VLM cannot be the whole product — **the moat argument**

Two 2026 benchmarks, both very recent, both directly on point.

**DiffSpot** (arXiv:2605.29615, submitted 2026-05-28; Zhang, Liu, Liu, Zhou;
https://arxiv.org/html/2605.29615v1, accessed 2026-08-28) [paper]. Construction:
mutate a **single CSS property** of one element in self-contained HTML, re-render,
keep only pairs whose rendered pixel difference is confined to that element.
4,400 pairs: 3,900 has-diff across 13 CSS operators × 3 difficulty tiers, plus
**500 no-diff pairs as a hallucination control**. 13 frontier VLMs evaluated
zero-shot — proprietary: Gemini 3.1 Pro, Gemini 3 Flash, Claude Opus 4.7,
GPT-5.4; open-weight: Kimi K2.5, Qwen3.5-VL-397B, GLM-4.6V variants, Qwen3-VL
variants, InternVL3.5-30B-A3B.

| Model | Overall acc. | Diff recall |
|---|---|---|
| Gemini 3.1 Pro | 47.2% | **40.7%** (best) |
| Kimi K2.5 | 42.2% | 36.4% |
| Qwen3.5-VL-397B | 37.6% | 30.1% |

Tier breakdown across all 13 models: Easy recall 4.7–60.5%, Medium 3.0–40.7%,
**Hard 3.8–22.7% — below 23% for every model tested**. And the headline finding
that matters most to us: *"neither pixel magnitude nor CLIP distance reliably
predicts Recall"* [paper]. That is, you cannot even *predict* when the VLM will
miss a change from how big the change is. There is no human baseline; an
independent three-reviewer audit validated the LLM judge at 97.1% agreement
[paper].

**VLM-SubtleBench** (arXiv:2603.07888v1, 2026-03-09;
https://openreview.net/forum?id=pBTXsu1i77, accessed 2026-08-28) [paper]. 13,000
QA triplets (11.7K test / 1.3K val), ten difference types (Attribute, State,
Emotion, Temporal, Spatial, Existence, Quantity, Quality, Viewpoint, Action) over
six domains including **medical imaging**.

| Model | Overall acc. |
|---|---|
| **Human** | **95.5%** |
| GPT-5-thinking | 77.8% |
| o3 | 75.7% |
| GPT-5-main | 71.3% |
| Gemini-2.5-pro | 68.2% |
| Qwen2.5-VL-72B | 65.4% |
| Claude-sonnet-4 | 62.6% |
| Gemini-2.5-flash | 62.5% |
| GPT-4o | 61.6% |

Findings: strong sensitivity to object size and count; spatial, temporal and
viewpoint reasoning trail humans by **over 30 points** [paper].

**What this means.** Our product's core question is literally "is this image
subtly different from that image, in a specified small region, in a specified
direction, by how much". The best frontier VLM in the world, on a benchmark
purpose-built for that question with a *known ground truth and a single
controlled variable*, recovers **40.7%** of true changes and under **23%** on
hard cases. A human on the semantically easier SubtleBench task scores 95.5%
where the best model scores 77.8%. Multiply that by our real setting — which adds
uncontrolled pose, lighting, expression, camera, and a change that is genuinely
small (a 3 mm calf gain, a 5% reduction in lesion count) — and the honest
conclusion is that **"just ask a VLM if it looks better" is not a product.**

Two honest caveats against over-claiming this: (i) DiffSpot is rendered web UI,
not human skin — transfer is an inference, not a measurement; (ii) both
benchmarks test *open-ended detection* ("what changed?"), which is harder than
*directed comparison* ("did the region under the left eye get darker?"), the
task we would actually pose. Nobody has published the directed-comparison-on-
human-bodies number. **We should generate it ourselves** — it is a cheap,
high-value internal probe (see §7.2).

---

## 4. Compositions

- **BEST MONOLITHIC** — *Frontier cloud VLM, one prompt, image in, verdict out.*
  Rejected on evidence, not taste: §3.11 shows 40.7% recall on controlled
  single-variable change and <23% on hard cases, plus it violates the no-egress
  commitment outright. Named here only so the file records why it loses.
- **BEST COMPOSED (recommended)** — **on-device constrained LLM (Chrome Prompt
  API `responseConstraint`, falling back to WebLLM+XGrammar, falling back to the
  existing deterministic `parser.ts`) → plan object validated against a closed
  metric catalogue seeded from UBERON nouns × ISO 7250-1/8559-1 measurement verbs
  → target addressed in a canonical topology (MediaPipe 478-point face mesh for
  face, dense body parameterisation for body, registered patch descriptor for
  arbitrary skin) → classical CV primitives execute → ANSUR II priors as
  plausibility and drift bounds → plan frozen into the target record and
  *replayed*, never recompiled.** Every component is licence-clean, on-device,
  and pinnable.
- **BEST COMMERCIAL MVP** — Anthropic tool use with `strict: true` (§3.1) as a
  **text-only, off-by-default** compiler tier, for the ambiguity-resolution
  quality it buys on unusual phrasings. Ship it behind an explicit consent gate
  that the egress guard can verify sends no pixels. Everything downstream stays
  local.
- **BEST OPEN SELF-HOSTED** — WebLLM + XGrammar with a pinned quantised 1.5–3B
  model, greedy decoding, grammar-constrained to the metric catalogue. Slower and
  dumber than the cloud option; the only option that gives **bit-reproducible
  plan generation**, which is worth more here than raw quality.
- **BEST MOBILE** — On iOS/Safari, neither Chrome Prompt API nor (reliably)
  WebGPU is available today. The mobile answer is the **existing deterministic
  `parser.ts`**, extended with UBERON-derived synonyms, plus a native tier later
  if the product moves off the PWA. This is not a placeholder: a lexicon-based
  compiler with a good synonym set covers the head of the query distribution and
  cannot drift, which is the property we actually need.

---

## 5. Longitudinal verdict

**Would this layer detect a small within-person change over weeks?** Only if it
is designed to *get out of the way* after the first session. Stated as a
principle: **the compiler is a build-time component that happens to run at
runtime once.** Every session in which the compiler re-runs is a session in which
the measurement definition can change.

**Dominant error terms, ranked.**

1. **Plan instability (compiler-induced drift) — fatal if uncontrolled, and
   entirely under our control.** If "are my eye bags improving?" compiles to
   `undereyeShadowArea` in March and `undereyePuffinessProtrusion` in May, the
   series is meaningless. This error term does not exist in any of the sibling
   capability areas — it is unique to this layer, and it is a *self-inflicted*
   error. Mitigation: compile once, freeze, version, and treat any recompile as a
   series break requiring explicit user confirmation. This single design decision
   is worth more than any model upgrade.
2. **Grounding instability — fatal if pixel-grounded, benign if topology-
   grounded.** VLM pointing at 39.0 on steerable targets (§3.7) means the
   addressed region wanders session to session; the region's *content* changes
   even when the body does not. Mesh-index or UV addressing converts this from a
   drifting error into a stationary one (landmark fit noise), which the mandate's
   Principle 1 says is acceptable.
3. **Silent parameter inference.** Documented vendor behaviour (§3.1): under-
   specified fields get "a reasonable value" inferred, non-deterministically.
   Mitigation: no defaults on protocol-critical fields; force a `clarify` return.
4. **Model version drift.** A cloud model updates; plans change; nobody is told.
   Mitigation: pin, or self-host, and store the compiler version + weights hash in
   every plan record so a future engineer can tell whether a step change in the
   series is a body or a build.
5. **Catalogue drift.** We add a metric, redefine a boundary, and old series
   silently rebase. Mitigation: metric definitions are immutable once shipped;
   changes create new metric ids, never edit old ones.

**Is the bias stable or drifting?** For a topology-addressed, frozen-plan design:
**stable**, and therefore fine — a constant offset in `calfCircumference` is
irrelevant to "are my calves getting bigger". For a re-compile-every-session,
VLM-pixel-grounded design: **drifting**, and therefore fatal. The architecture
choice, not the model choice, decides which one we get.

**Smallest detectable change:** not estimable for this layer from published data —
**no published data found** for plan-level or grounding-level test-retest anywhere
in §3. Our own probe (§7.2) is the only route to a number.

---

## 6. Kill list

- **ViperGPT** — licence. LICENSE file is CC BY-NC 4.0, verbatim "NonCommercial
  purposes only". Legally unusable regardless of technical merit.
- **Gemini API grounding / segmentation** — architectural. Requires shipping
  face and body imagery to a vendor cloud; violates the product's stated privacy
  commitment and the repo's hard egress guard. Kept as HOLD only because it is
  the obvious competitor path.
- **"Frontier VLM as the whole product"** — temporal instability + measured
  insensitivity. 40.7% best-case recall on single-variable controlled change,
  <23% on hard tier (DiffSpot); no metric scale; no uncertainty; no
  reproducibility story.
- **napari** — friction / wrong platform. Qt desktop application, 1.1k open
  issues; cannot ship in a browser. Architecture noted, code rejected.
- **CellProfiler as a dependency** — wrong platform (Python desktop). Retained
  as architecture only; see §3.8.
- **ImageJ macro record-and-replay, naively applied** — unreproducible. Recorded
  macros embed image-specific references that "require manual editing for reuse"
  [vendor]; the direct analogue would be freezing first-session pixel coordinates
  into the plan, which breaks on the second capture.
- **SNOMED CT** — licence + price. Free affiliate use in member countries, but
  fees apply in non-member territories *and* the vendor page states special
  permission and additional fees apply for "web applications and browsers" —
  which is precisely and only what we are. UBERON gives us 90% of the value at
  CC-BY.
- **FMA (Foundational Model of Anatomy)** — **UNVERIFIED**, not rejected.
  BioPortal returned HTTP 403; I could not confirm the licence, class count, or
  release date. Do not use until verified. UBERON already cross-references FMA,
  so the incremental value is low.
- **LIP / CIHP / MHP human-parsing datasets** — likely research-only (licences
  **UNVERIFIED**) and too coarse (~20 classes) to address sub-regions like "under
  the left eye". Do not build the address space on them.
- **PACO / Partonomy as a grounding training source for us** — no metric scale
  for our purposes and, decisively, **no human class**. Valuable as evidence that
  part grounding is hard; useless as a source of human-part supervision.
- **Autonomous "AI scientist" experiment design at runtime** — unreproducible,
  and independently documented to exhibit premature success declaration and poor
  experimental judgment (arXiv:2601.03315). Fine as an offline design aid, never
  in the measurement path.
- **DensePose original repo** (`facebookresearch/DensePose`) — abandoned;
  archived 2023-10-31, "no longer supported"; use the Detectron2 implementation
  and evaluate it in the `registration` dossier, not here.
- **Outlines for the client** — dependency hell / wrong platform. Python-side
  only; no browser target. Fine on a server tier we do not want.

---

## 7. Open gaps

### 7.1 Adversarial novelty assessment (mandated)

**The strongest case that this layer is NOT novel.** It is uncomfortably strong,
and it should be written down honestly.

The pattern "natural-language question → LLM emits a structured program over a
catalogue of vision primitives → execute → return an interpretable rationale" was
published as **VisProg** in November 2022 and won **CVPR 2023 Best Paper**. Its
sibling ViperGPT landed the same year. Both explicitly demonstrate *"zero-shot
reasoning on image pairs"* — comparing two images under a language instruction —
which is the shape of a longitudinal query. The mechanism has since been fully
commoditised: JSON-Schema-constrained tool calling is a documented, guaranteed
feature of every frontier API (Anthropic `strict: true`), is a **stable web
platform API in Chrome 148** (`responseConstraint`), and has three mature
open-source implementations (Outlines 15.7k★, XGrammar, WebLLM's JSON mode). The
catalogue-of-measurement-primitives-driven-by-a-protocol architecture was built
for cells by **CellProfiler** and has been in production since 2005 under a
BSD-3-Clause licence that lets anyone copy the design outright. Even the
LLM-driving-the-catalogue step exists in production bioimaging: BioImage.IO
Chatbot published in *Nature Methods* in 2024. The ontology layer is public
(UBERON CC-BY, ANSUR II unlimited public release, ISO definitions purchasable for
a few hundred pounds). And our own repo's `lexicon.ts` header concedes the point
in writing: today the "compiler" is 470 lines of lexicon and regex. A competent
team with a frontier API key and a copy of the ISO 7250-1 measurement list
reproduces the *demo* in a fortnight. That is not a straw man; it is what I would
argue if I were them.

**The strongest case that it IS a real moat.** The fortnight version produces a
plan. It does not produce a *repeatable measurement*, and the gap between those
two things is where the entire product lives.

- The published evidence says the naive version fails at exactly our task. Best
  frontier VLM: **40.7%** recall on a single controlled visual change, **<23%**
  on hard cases, with the damning property that *change magnitude does not
  predict detection* (DiffSpot). Humans 95.5% vs best model 77.8% on subtle
  comparison (VLM-SubtleBench). The competitor who ships the fortnight version
  ships something that confidently reports noise.
- The grounding step — the compiler's *first* step — has no benchmark, no
  dataset, and no working model for human body sub-regions. PACO has no human
  class. Partonomy has no human parts. Best-in-world steerable pointing is **39.0
  vs human 86.3**. Nobody can currently ground "the outer edge of my calf"
  reliably, and nobody has even measured how badly they fail. Whoever builds the
  human-body-part **address space** — a canonical, dense, named, cross-session-
  stable topology with a phrase→address catalogue on top — owns the step that no
  API sells. That artefact is not a prompt. It is a dataset plus an ontology plus
  an evaluation suite, and it takes quarters, not fortnights.
- The genuinely novel object is not the parser and not the catalogue. It is the
  **frozen, versioned, replayable measurement contract**: a plan that binds a
  question to an anatomical address, a protocol, an uncertainty model, and a
  compiler version, such that session 14 is comparable to session 1. Nothing in
  VisProg, ViperGPT, CellProfiler-as-driven-by-an-LLM, or any tool-calling API
  has a concept of *the same physical target across time*. CellProfiler's
  pipelines are re-run across plates, but plates are interchangeable; a person's
  left forearm at t=0 and t=90d is not. The longitudinal binding is the missing
  primitive in all prior art I found.
- Compounding asset: every user's frozen plan plus its realised repeatability is
  a private measurement of which metrics are stable for which body under which
  protocol. That is a data flywheel a competitor cannot copy from a paper.

**Which argument wins, and why.** *The "not novel" argument wins on the mechanism;
the "moat" argument wins on the product — but only conditionally, and the
conditions are demanding.* The compiler-as-prompt-wrapper is definitively not
defensible: it is prior art with a CVPR best-paper award and a stable web API.
Anyone claiming novelty for "LLM emits a JSON measurement plan" is wrong and
should be told so. What is defensible is the layer nobody has built: **the
human-body address space and the frozen measurement contract that rides on it.**

For that moat to be real, three things must be true, and each is falsifiable:

1. **A canonical human target address space must exist and be shown stable.** Not
   a VLM pointing at pixels — a topology (face mesh indices, body surface UV,
   registered patch descriptors) with a curated phrase→address catalogue. Falsify
   by measuring: re-address the same target across 20 re-captures; if the
   addressed region's centroid wanders more than the region's own extent, the
   moat is fake and the whole product reduces to coarse body metrics.
2. **The frozen plan must demonstrably beat the recompiled plan on
   repeatability.** Falsify by running both arms on the same image series; if
   recompiling every session produces the same CV, freezing bought nothing and
   the architectural claim is empty.
3. **The compiler must know when to refuse.** The product's credibility rests on
   answering "I cannot measure that reliably" for targets whose smallest
   detectable change exceeds the change a user could plausibly achieve. A
   compiler that always emits a plan is a compiler that always produces a number,
   and a number always trends. Refusal capability is the hardest thing to copy in
   a fortnight, because it requires having measured your own repeatability — the
   very number that is absent from the entire literature surveyed here.

If any of the three fails, this layer is a thin wrapper and should be treated as
commodity, with the product's defensibility relocated to `registration` and
`statistics`.

### 7.2 What remains genuinely unsolved

1. **No human-body-part grounding benchmark exists.** Not for face sub-regions,
   not for limb landmarks, not for user-designated skin patches. PACO excludes
   humans; Partonomy excludes humans; human-parsing datasets are ~20 coarse
   classes. This is the largest single hole in the surface, and it is a hole
   nobody else has filled either.
2. **No plan-level test-retest number exists, anywhere.** Not for tool-calling
   APIs, not for VisProg-class systems, not for bioimage agents. Nobody publishes
   "same question, N re-asks, how many identical plans". Cheapest high-value
   internal probe available to us: 200 phrasings × 20 re-asks × {Opus 5, Gemini
   Nano, pinned 3B greedy}, measure exact-match plan rate and field-level
   disagreement. A day of work; it would be, as far as I can tell, novel data.
3. **No grounding test-retest number exists.** Point at the same physical target
   on two photos of the same person taken minutes apart; measure the displacement
   distribution in millimetres of body surface. Also apparently unpublished. Also
   cheap. This number decides candidate §3.7's verdict.
4. **Directed comparison on human bodies is unmeasured.** DiffSpot and
   SubtleBench test open-ended "what changed?"; we would ask directed "did region
   R change in direction D?". The directed task is easier, and the gap is
   unquantified. Our probe should include a no-change control arm (borrow
   DiffSpot's 500-no-diff-pair design directly — it is the right methodology) to
   measure the false-positive rate, which for a product that tells people their
   body is improving is the metric that matters most ethically.
5. **ISO 20685 tolerance tables are behind a paywall** and I could not retrieve
   them. They likely contain the field's accepted inter-observer/scanner
   repeatability envelope for exactly our measurements. Buying ISO 20685-1:2018
   and ISO 7250-1:2017 is the highest-value few hundred pounds available in this
   whole survey.
6. **Ontology→metric bridge does not exist.** UBERON gives nouns; ISO gives
   measurement procedures; nothing maps "UBERON:0001519 (calf)" to "circumference
   at maximal girth, measured perpendicular to the long axis, from a frontal
   silhouette with a known scale". That mapping — the metric catalogue — must be
   authored by us. It is a few hundred rows, it is the product's actual IP, and
   no amount of LLM cleverness substitutes for writing it carefully.
7. **Refusal calibration is unsolved and unstudied.** There is no literature on
   an LLM planner declining a measurement request on repeatability grounds. Every
   system surveyed is built to always produce output.
8. **Molmo 2 / MolmoPoint weights licence UNVERIFIED**; **MediaPipe FaceMesh-V2
   model-card licence UNVERIFIED** (404 on the documented model-card URL); **FMA
   licence UNVERIFIED** (403). **Patent landscape entirely UNVERIFIED** — Google
   Patents returned no usable content and the session's search budget was
   exhausted; a proper freedom-to-operate search on "measurement plan from
   natural language" + "longitudinal body measurement from photographs" has NOT
   been done and must be before any commercial launch.
9. **Search saturation was not reached.** The session's shared WebSearch budget
   (200 calls) was consumed before I could cover: LLM-as-judge position-bias
   literature, on-device VLM options beyond Gemini Nano, medical/dermatology
   protocol-generation systems, and the patent landscape. Treat this dossier's
   coverage of §7.2(8) topics as incomplete rather than negative.

---

## 8. Sources

All accessed **2026-08-28**.

**Composition mechanism / structured output**
- Anthropic tool use overview — https://platform.claude.com/docs/en/agents-and-tools/tool-use/overview
- Anthropic strict tool use — https://platform.claude.com/docs/en/agents-and-tools/tool-use/strict-tool-use
- Chrome Prompt API — https://developer.chrome.com/docs/ai/prompt-api
- WebLLM — https://github.com/mlc-ai/web-llm
- XGrammar — https://github.com/mlc-ai/xgrammar
- Outlines — https://github.com/dottxt-ai/outlines
- DSPy — https://github.com/stanfordnlp/dspy
- Gemini API image understanding (detection / segmentation) — https://ai.google.dev/gemini-api/docs/image-understanding

**Visual programming / program synthesis prior art**
- VisProg, Gupta & Kembhavi, arXiv:2211.11559 — https://arxiv.org/abs/2211.11559
- VisProg repo (Apache-2.0) — https://github.com/allenai/visprog
- VisProg project page — https://prior.allenai.org/projects/visprog
- ViperGPT repo — https://github.com/cvlab-columbia/viper
- ViperGPT LICENSE (CC BY-NC 4.0) — https://raw.githubusercontent.com/cvlab-columbia/viper/main/LICENSE
- LLMs as Programmers (zero-shot compositional visual reasoning), arXiv:2401.01974 — https://arxiv.org/html/2401.01974v2

**Grounding / pointing**
- MolmoPoint, arXiv:2603.28069 — https://arxiv.org/html/2603.28069v1
- Molmo 2, arXiv:2601.10611 — https://arxiv.org/abs/2601.10611
- MolmoPoint blog (Ai2) — https://allenai.org/blog/molmopoint
- Molmo 2 blog (Ai2) — https://allenai.org/blog/molmo2
- Molmo-7B-D-0924 model card (apache-2.0) — https://huggingface.co/allenai/Molmo-7B-D-0924
- PointArena, arXiv:2505.09990 — https://arxiv.org/html/2505.09990v2
- SAM 3, arXiv:2511.16719 — https://arxiv.org/abs/2511.16719
- SAM 3 repo — https://github.com/facebookresearch/sam3
- SAM 3 LICENSE — https://raw.githubusercontent.com/facebookresearch/sam3/main/LICENSE
- Partonomy, arXiv:2505.20759 — https://arxiv.org/html/2505.20759
- PACO, arXiv:2301.01795 — https://arxiv.org/pdf/2301.01795
- PACO-LVIS dataset record (MIT) — https://datasetninja.com/paco-lvis
- MMR reasoning-segmentation benchmark (notes PACO's lack of human class), arXiv:2503.13881 — https://arxiv.org/pdf/2503.13881
- Part-level point grounding for open-source MLLMs (CVPR 2026), arXiv:2606.29267 — https://arxiv.org/abs/2606.29267
- MediaPipe Face Landmarker — https://developers.google.com/edge/mediapipe/solutions/vision/face_landmarker
- Evaluating Segmentation of Human Body Parts Across Datasets (paywalled, not retrieved) — https://link.springer.com/chapter/10.1007/978-3-031-77389-1_3

**Fine-grained change detection / VLM-as-judge evidence**
- DiffSpot, arXiv:2605.29615 — https://arxiv.org/abs/2605.29615 and https://arxiv.org/html/2605.29615v1
- VLM-SubtleBench, arXiv:2603.07888 — https://arxiv.org/html/2603.07888v1 ; OpenReview — https://openreview.net/forum?id=pBTXsu1i77
- VisMin (visual minimal-change understanding), arXiv:2407.16772 — https://arxiv.org/pdf/2407.16772

**Bioimage-analysis architectural precedent**
- CellProfiler LICENSE (BSD-3-Clause, authoritative) — https://raw.githubusercontent.com/CellProfiler/CellProfiler/main/LICENSE
- CellProfiler 2.0 modular architecture paper (states GPL v2 — superseded) — https://pmc.ncbi.nlm.nih.gov/articles/PMC3072555/
- CellProfiler 3.0, PLOS Biology 2018 — https://www.ncbi.nlm.nih.gov/pmc/articles/PMC6029841/
- CellProfiler 4, BMC Bioinformatics 2021 — https://www.ncbi.nlm.nih.gov/pmc/articles/PMC8431850/
- napari repo (BSD-3-Clause) — https://github.com/napari/napari
- ImageJ macro language — https://imagej.net/scripting/macro
- BioImage.IO Chatbot, Nature Methods 2024 — https://www.nature.com/articles/s41592-024-02370-y
- Omega (napari LLM agent) — https://zenodo.org/records/8240289
- MLLMs for bioimage analysis, arXiv:2407.19778 — https://arxiv.org/abs/2407.19778

**LLM-as-scientist / automatic experiment design**
- Why LLMs Aren't Scientists Yet, arXiv:2601.03315 — https://arxiv.org/abs/2601.03315
- Survey of LLM-based scientific agents, arXiv:2503.24047 — https://arxiv.org/pdf/2503.24047
- Agent Laboratory, arXiv:2501.04227 — https://arxiv.org/pdf/2501.04227
- The AI Scientist, arXiv:2408.06292 — https://arxiv.org/pdf/2408.06292

**Ontologies, standards and anthropometric data**
- UBERON (Bioregistry, CC-BY) — https://bioregistry.io/uberon
- UBERON (EBI OLS) — https://www.ebi.ac.uk/ols4/ontologies/uberon
- Uberon paper, Genome Biology 2012 — https://genomebiology.biomedcentral.com/articles/10.1186/gb-2012-13-1-r5
- SNOMED CT licensing — https://www.snomed.org/get-snomed
- FMA on BioPortal (HTTP 403, UNVERIFIED) — https://bioportal.bioontology.org/ontologies/FMA
- ISO 7250-1:2017 — https://www.iso.org/standard/65246.html
- ISO 8559-1 — https://standards.globalspec.com/std/9897827/ISO%208559-1
- ISO standards overview (secondary source, labelled as such) — https://3dmeasureup.ai/blog/iso-standards-related-to-body-measurements/
- ANSUR II dataset page — https://www.openlab.psu.edu/datasets/ansur2/
- ANSUR II public-release memorandum — http://tools.openlab.psu.edu/publicData/ANSURII-MFR.pdf
- ANSUR II release announcement (US Army, secondary) — https://www.army.mil/article/188601/for_good_measure_natick_releases_raw_data_from_army_wide_anthropometric_survey

**Adjacent (referenced, not adopted)**
- DensePose repo (archived 2023-10-31) — https://github.com/facebookresearch/DensePose

**In-repo primary sources (read directly)**
- `/Users/fireheartjerry/Code/axis-fitness/src/goals/parser.ts`
- `/Users/fireheartjerry/Code/axis-fitness/src/goals/lexicon.ts`
- `/Users/fireheartjerry/Code/axis-fitness/brownfield/DOSSIER_TEMPLATE.md`
