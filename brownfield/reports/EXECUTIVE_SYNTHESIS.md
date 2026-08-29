# Executive synthesis

Answers to the mandate's closing questions (A–T), written after the red team and taking its
corrections as binding. Decisive by instruction; where the honest answer is "unknown", that
is stated as the answer rather than hedged into one.

---

## A. How much can genuinely be assembled today?

**~56%**, weighted by engineering effort, not by component count
([`BROWNFIELD_LEVERAGE_MAP.md`](BROWNFIELD_LEVERAGE_MAP.md) §12). Counting components
instead gives a much rosier and much more misleading number, because the free components
are small and the expensive ones are the product.

The shape matters more than the figure: app shell 90%, statistics 85%, measurement algebra
80%, segmentation 75%, landmarking 70% — against **registration 30%, radiometric
normalisation 25%, target address space 15%, and our own validation harness 0%**. Every
cheap thing is a primitive. Every expensive thing is longitudinal.

## B. What is already production-grade?

Segmentation (SAM 2.1, MediaPipe, DINOv2 — Apache-2.0 on both code and weights), 2D pose
and face/hand landmarking, the browser inference runtimes, the classical CV toolbox via
OpenCV.js, and the entire statistical methodology, which is free as published formulas.
Platform capture APIs on native iOS are excellent and first-party.

## C. Which maturity claims are only marketing?

Nearly every accuracy claim in the consumer body/skin scanning industry. Concretely: the
adversarial pass found **3DLOOK's widely-repeated "96–97% accuracy" does not exist on their
page** — the source makes only qualitative claims, so the statistic was fabricated
somewhere upstream and laundered by repetition. Perfect Corp, Haut.AI, Revieve and Orbo all
make "dermatologist-grade" claims and **none publishes an ICC, TEM or test-retest figure**.
Styku's headline ICC of 0.997 is *within-day*; between-day is materially worse, which is
exactly the distinction this product lives on. Prism Labs markets privacy-first while its
own policy confirms imagery goes to its servers via subprocessors.

## D. Strongest open-source options

SAM 2.1 (segmentation), DINOv2 (dense correspondence), MediaPipe (landmarks, with a caveat
— see I), OpenCV.js (classical geometry and quality gating), elastix/ANTs lineage
(registration method), `colorjs.io` (CIEDE2000). The sourcing rule that predicts this
better than any individual audit: **robotics, medical imaging and scientific computing ship
permissive licences; academic vision labs do not** — and those fields also happen to ship
the more repeatable formulations.

## E. Strongest commercial options

For our architecture, **none worth taking**. The best commercial engines are the wound-care
platforms (eKare inSight, Swift Medical, ARANZ Silhouette) — FDA/CE-cleared products doing
literally our problem for one lesion class, and the closest shipped prior art in existence.
They are cloud pipelines. Every published number in that industry came from a cloud
pipeline. Taking any of them forfeits the no-egress commitment, which is the product's
strongest legal and competitive asset.

## F. What runs entirely on-device?

All of the above. The whole v1 stack is client-side WASM/WebGPU. This is not a compromise —
it is the correct architecture, and it is what the privacy posture requires.

## G. What needs servers or GPUs?

Nothing in v1. Training anything, or any mesh-recovery path, would — which is one of the
four sound reasons not to have a mesh stack.

## H. Biggest privacy implications

The product accumulates years of intimate full-body and face imagery of one identifiable
person. Biometric statutes (BIPA and successors, Washington My Health My Data, GDPR Art. 9)
trigger on *derived geometry*, not just on raw identifiers, so on-device processing does not
automatically exempt us. Two threats the existing model omits: **the coercive intimate
partner with legitimate device access** — statistically the most relevant adversary for a
body-imagery app — and compelled-passcode doctrine. Also: "on-device ML SDK" ≠ egress-free,
because model downloads and telemetry sit below the JS guard.

## I. Biggest licensing blockers

The SMPL/SMPL-X/MANO/FLAME family is non-commercial and **the restriction propagates
through downstream checkpoints**, contaminating most of the human-mesh ecosystem including
HaMeR. Epic acquired Meshcapade (closed April 2026); licensing now routes through Max
Planck. Depth Anything V2's repo reads Apache while its Base and Large weights are
`cc-by-nc-4.0` — verified first-hand. Sapiens is CC-BY-NC. SuperGlue is non-commercial.
Ultralytics is AGPL, which for a PWA that ships its bundle to every visitor is a real
problem, not a theoretical one.

**The unresolved one:** the red team found Google publishes **no licence for MediaPipe's
`.task` model bundles** — the page grants Apache-2.0 to *code samples* and CC-BY-4.0 to
*content*. Our landmarking layer depends on those bundles. This needs resolving before ship.

## J. Biggest capture-friction blockers

Regions that cannot be self-photographed at any friction level — scalp vertex above all,
which is precisely what the entire hair-loss market cares about. The in-frame reference
requirement, which the ISP work showed must be **co-located with the ROI**, not lying in the
frame corner, because phone ISPs apply spatially varying tone curves. And **adherence**: if
the retention constant is under ~17 days the product cannot detect its design target at any
measurement precision.

## K. Biggest accuracy blockers

Measurement-site localisation, not reconstruction quality. 5–20 mm of ISAK site
displacement dominates; which of four standard waist sites you choose shifts apparent
obesity prevalence by 23–55%. Then metric scale: 1% of scale error is 0.85 cm on an 85 cm
waist, exactly and with no attenuation.

## L. Biggest *longitudinal* accuracy blockers

1. **Cross-session re-localisation of the same physical target.** State of the art is 4.9 mm
   mean geodesic error — on studio 60-camera rigs, same-session. The entire genuinely
   longitudinal evidence base is 34 lesions, 3 subjects, degrading 94% → 70% by the third
   session.
2. **Silent capture-chain drift.** OS updates, lens hand-offs and learned per-user
   auto-white-balance change photometric output with no signal. Google's Pixel "Frequent
   Faces" *learns AWB from the user's most-photographed faces* — a per-user, time-varying
   transform that partially cancels the exact signal we measure.
3. **Biology.** ~18 mm diurnal stature loss, overnight fluid shift, cycle-phase water
   retention. This is a floor no camera beats.
4. **Skin-to-bone displacement of 4–12 mm, pose-dependent** — an error term correlated with
   the pose used to normalise the capture, which is the fatal class by definition.

## M. Use immediately for an MVP

ONNX Runtime Web + OpenCV.js + MediaPipe + SAM 2.1-tiny + DINOv2 ViT-S, statistics in-repo,
no vendor SDK, no cloud. **But ship the contralateral-pair question first** (*"is my left
calf bigger than my right?"*): every nuisance cancels within a single frame, it needs no
registration, no scale reference, no template and no cross-session correspondence, and the
stack answers it today.

## N. Commercial dependencies to replace eventually

There are none to replace, because there are none to take. The dependency to watch is
MediaPipe's unlicensed weight bundles (I).

## O. What we should absolutely not build ourselves

Segmentation, landmarking, dense visual features, inference runtimes, colour-difference
maths, registration algorithms, and any parametric body model. Also: do not invent severity
scales — POSAS, PASI, Norwood and their kin are pre-validated, carry published MCIDs, and
inherit a defensible ceiling.

## P. What genuinely remains moat-worthy

Three things, and only one is glamorous.

1. **The frozen, versioned, replayable measurement contract with target identity.** Nothing
   in VisProg, ViperGPT, CellProfiler or any tool-calling API has a concept of *the same
   physical target across time*. ~0% brownfieldable.
2. **Calibrated refusal.** Every system surveyed is built to always emit output. Knowing
   which questions are undetectable — because biological noise exceeds the effect — and
   declining them is the hardest thing here for a competitor to copy, because it requires
   the measurement discipline they skipped.
3. **The repeatability numbers themselves.** Nobody has them, for anything, at any price.
   Measuring them is cheap and creates an asset that cannot be searched for.

Not moat-worthy, despite the brief: question-conditioned compilation (prior art, and
tapping beats parsing anyway) and universality (refuted — the algebra generalises,
segmentation never does).

## Q. Cheapest path to a convincing prototype

Contralateral-pair comparison from a single frame, with quality gating and honest
uncertainty. No registration, no scale, no template. Weeks, using components already
audited as Apache-2.0 on both halves.

## R. Prototype → production

Schema first (target identity, stationarity, provenance, UCUM units, uncertainty), then
durability, then the quality gate, then the reference-patch drift detector — all
uncontested and independent of the stack decision. Then the repeatability study. Then, and
only then, re-open the stack decision on the repeatability axis. Adopting artefacts before
the study produces better-looking numbers with no way to tell whether they mean anything.

## S. Which assumptions were wrong?

- **"Most expensive foundational perception is solved; our work is the novel layer above."**
  Half right. Perception is solved, but the residual is not the exotic layer we hoped for —
  it is a schema, a study and a calibration discipline. Two of those three are unglamorous
  engineering, not research.
- **"Personalisation turns a 3 cm error into a 1 cm error."** Unsupported. It buys
  *comparability*, not accuracy — a better claim, and the one we actually need.
- **"Unknown focal length is a dominant error term."** Not longitudinally; a constant
  nuisance cancels in a difference. The real term is *undetected protocol change*.
- **"Minimise capture friction."** Too blunt. The clinical numbers come from the protocol,
  not the algorithm. Friction is non-uniform and front-loaded, and every unit removed from
  the daily loop must be repaid by a named compensating mechanism.
- **"Universality."** Wrong, and three fields independently proved it wrong.
- **The flagship example itself.** "Track this exact patch of my left forearm" works only if
  the patch contains a mole, needs a datum the components cannot construct, and anchors skin
  to bone through the fatal row of the nuisance table.

## T. Is this substantially easier than it looks?

**Easier to start, harder to finish, and honest about which — which is the useful answer.**

A credible prototype is weeks away on permissively-licensed parts, and there is nothing to
buy and no licence negotiation on the critical path. That is genuinely easier than it
appeared.

But the thing that makes it a *product* rather than a demo — that a reported change is real
— cannot be bought, cannot be looked up, and has never been measured by anyone, including
the clinical instrument this category benchmarks against. Every competitor ships without it.
That is simultaneously the hardest part and the clearest opportunity: the moat is not a
model, it is the willingness to measure your own noise floor and refuse the questions that
fall below it.
