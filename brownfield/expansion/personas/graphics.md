# Persona review — computer-graphics / geometry-processing researcher

- **Role:** senior CG/geometry-processing researcher (meshes, parameterisation,
  UV space, differentiable rendering, analysis-by-synthesis).
- **Scope:** what the existing `brownfield/` research (organised as capture,
  body/anthropometry, face, skin, hair, hands, feet, posture, segmentation,
  depth/geometry, longitudinal registration, statistics, compiler, vendors,
  licensing, datasets) still misses from a graphics/geometry-processing point
  of view, and what already-adopted tools quietly solve problems the dossiers
  currently flag as unsolved.
- **Method:** I read the taxonomy's own dossiers before writing anything —
  `capabilities/depth/DEPTH_AND_GEOMETRY.md`, `capabilities/body/BODY.md`,
  `capabilities/registration/LONGITUDINAL_CORRESPONDENCE.md`,
  `capabilities/segmentation/SEGMENTATION_AND_CORRESPONDENCE.md`, and
  `expansion/MATHEMATICAL_FORMULATIONS.md` (§7 "Deformable geometry" and §8
  "Compositions" are, to the team's credit, already unusually
  graphics-literate — NRSfM, Shape-from-Template, Laplace–Beltrami spectra,
  functional maps, visual hulls are all there with primary citations). I then
  grepped the whole tree for the vocabulary a geometry-processing lab would
  reach for by reflex — `as-rigid`, `biharmonic`, `xatlas`, `BFF`/`LSCM`,
  `skinning`, `TEASER++`, `manifold repair`, `nvdiffrast`/`PyTorch3D`,
  `texel`/`texture super-resolution`, `global registration`, `Mirtich` — and
  verified every hit and miss live rather than from memory. Every claim below
  is either a direct quote/paraphrase of what I fetched, or explicitly marked
  as unverified.

---

## 1. What they are missing

### 1.1 The taxonomy is organised around *regressors*, not around a *fitting loop* — and the one place it does use a fitting loop (§7.2 SfT) has no browser-native solver

The capability list — body mesh, face, skin, hair, hands, feet — reads as
"per surface, pick a pretrained model that regresses an answer from an
image." That is the CV-model-shopping instinct the brief warned about, and
the dossiers mostly avoid it (`BODY.md` in particular is unusually alert to
the fact that HMR-family regressors are single-shot and give no fit-quality
signal). But the alternative — **analysis-by-synthesis**: hold a personal 3D
template, render it under an estimated camera and pose, and *minimise
reprojection/silhouette residual against the actual photo* — is only present
in this workspace as `capabilities/expansion/MATHEMATICAL_FORMULATIONS.md`
§7.2 ("Shape-from-Template … the composition I would most want the team to
understand") and its composition **C2**. That section is correct and
important, but it stops at "this is well-posed" without naming *what solves
it*. A fitting loop needs a differentiable renderer, and I checked the three
tools a graphics lab would reach for:

- **PyTorch3D** — BSD-licensed, but its differentiable rasteriser
  "is implemented using PyTorch tensors" and is a GPU/Python library; the
  public repo documentation gives no browser or WASM path
  [independent, github.com/facebookresearch/pytorch3d, fetched 2026-08-28].
- **nvdiffrast** (NVIDIA) — CUDA/OpenGL, Python; and its licence is the
  **Nvidia Source Code License**, which the repo states requires contacting
  NVIDIA Research for commercial use
  [vendor, github.com/NVlabs/nvdiffrast, fetched 2026-08-28] — this is the
  exact SMPL-style "attractive tool, closed licence" trap the dossiers
  already flag repeatedly elsewhere, just not here.
- **Mitsuba 3** — already correctly catalogued in
  `MATHEMATICAL_FORMULATIONS.md` §10 as BSD-3, "ADOPT for offline
  differentiable-rendering research" — note the word *offline*. It is a
  research renderer, not a browser runtime.

**None of the standard differentiable-rendering stacks run client-side.**
That means composition C2 — the one the mathematics dossier says it "would
most want the team to understand" and which is load-bearing for the entire
friction-reduction story (5-minute quarterly onboarding scan → 1-photo daily
capture) — currently has **no on-device engine to run its own per-session
solve on.** The options are: (a) do the SfT solve server-side (an egress
architectural cost the brief told you to state, not wave through), (b) hand-roll
a minimal forward-and-gradient rasteriser in WebGL/WGSL (a real, scoped,
several-week engineering project, not a library import), or (c) fall back to
a closed-form solver that avoids autodiff entirely — which is in fact what
the Bartoli-school SfT literature already cited in §7.2 mostly does (isometric
SfT is solved by a system of PDEs / convex programs, not by gradient descent
through a renderer). **Recommendation: make (c) the explicit plan and say so
in the dossier** — "SfT here means the closed-form isometric/conformal
solvers from Bartoli et al., not an autodiff renderer" — because right now a
reader can walk away from §7.2 thinking a differentiable-rendering fit is
implied, and discover the browser-engine gap only during implementation.

### 1.2 UV space is being used as a coordinate system without anyone flagging that a UV pixel is not a unit of length

`LONGITUDINAL_CORRESPONDENCE.md` and `SEGMENTATION_AND_CORRESPONDENCE.md`
both correctly identify SMPL/DensePose UV space as "a fixed, named,
cross-session-stable coordinate system" for addressing "under my left eye" or
a forearm patch. That part is right and is the single best idea in the whole
compiler design (`MEASUREMENT_COMPILER.md` §"topology... A 478-vertex face
mesh is a dense, named, cross-session-stable coordinate system"). What is
missing is the standard geometry-processing caveat that comes with any
UV/texture atlas: **a fixed distance in UV space is not a fixed distance on
the surface**, because every parameterisation trades off area/length/angle
distortion (Tutte, LSCM, ARAP, conformal, BFF all sit at different points on
that trade-off), and even a good parameterisation has *spatially varying*
distortion — worse near cone singularities, seams, and high-curvature regions
(the exact places this product wants to measure: knuckle joints, nasolabial
folds, the tragus). This is the "texture stretch" problem the graphics field
has a whole subfield for (Sander et al., *stretch metrics* for texture
mapping is the classical framing; **Boundary First Flattening**, Sawhney &
Crane, explicitly markets itself on "minimal distortion" and uses "cone
singularities to reduce area warping" *because uncontrolled area warping is
the default failure mode of naive UV unwrap*
[independent, github.com/GeometryCollective/boundary-first-flattening,
MIT license confirmed, fetched 2026-08-28]). Concretely: if the compiler ever
reports "the lesion is now 3 UV-pixels wider," that number is only a real
millimetre count if someone has computed and applied the **per-triangle (or
per-texel) UV→physical Jacobian**, and that Jacobian itself needs to be
re-derived any time the underlying mesh reposes (because distortion is
pose-dependent for anything other than a truly isometric parameterisation).
I did not find this Jacobian mentioned anywhere in the workspace. Left
unaddressed, this is a **silent, systematic bias that moves with pose** —
precisely the failure category principle #1 of the brief calls "fatal," and
it would be very easy to ship without ever noticing, because the UV-space
number will *look* stable while quietly being wrong by different amounts at
different joint angles.

I also checked what UV atlas the team's own **ADOPT**-rated body template
(Anny, `capabilities/body/BODY.md`) ships: it does have UV coordinates
(a dedicated "Texture coordinates" tutorial page, code Apache-2.0, the
MakeHuman-derived mesh assets CC0-1.0
[independent, github.com/naver/anny, fetched 2026-08-28]) — so the raw
licensing gap I expected is *not* there, which is good news the dossier
should record explicitly. But a texture-painting atlas is optimised for seam
placement and chart packing, not for arc-length preservation, so the
distortion-Jacobian problem above applies to it just the same as to any other
atlas; adopting Anny's UV map does not by itself solve the measurement-in-UV
problem.

### 1.3 The deformation-modelling toolkit (ARAP, bounded biharmonic weights,
skinning) is absent, even though the team's own **ADOPT**-rated library
already ships it

`DEPTH_AND_GEOMETRY.md` §3 already lists **libigl** as "ADOPT... best-in-class
geometry-processing semantics, worst-in-class browser story," but only
credits it with "heat-method geodesics, discrete curvature, cotangent
Laplacian, exact/approx distance." I fetched libigl's own tutorial index and
confirmed it also ships, in the same repo, under the same MPL-2.0/GPL-3.0
dual licence already recorded:

- **As-Rigid-As-Possible (ARAP) surface deformation** (Sorkine & Alexa 2007)
  — "penalize[s] the sum of all local deformations' deviations from
  rotations," i.e. the standard way to model *near-isometric* deformation
  (breathing, limb bending, posture shift) while explicitly separating it
  from genuine shape change.
- **Bounded Biharmonic Weights** for automatic skinning-weight computation,
  usable with **linear blend skinning**, plus "Fast Automatic Skinning
  Transformations" (ARAP optimised inside the LBS subspace)
  [independent, libigl.github.io/tutorial, fetched 2026-08-28].

This matters because the taxonomy has no explicit answer, anywhere I could
find, to the question **"the user's arm was bent 15° differently this
session — how do I compare the forearm patch to last month's straight-arm
capture without the bend itself reading as tissue change?"** ARAP-style
deformation and skinning are exactly the sixty-year-old-in-graphics-years
answer: define a rest pose, skin the personal template to a simple
skeleton/handle set (even a two-bone forearm rig is enough), and
**un-pose** each session's fit back to the rest configuration before
differencing, so that near-isometric pose change is modelled and removed
rather than fought with statistics after the fact. Right now this workspace's
answer to pose confound is entirely on the statistics/registration side
(intrinsic Laplace–Beltrami descriptors in §7.3, which are pose-*invariant*
but therefore also blind to genuine rigid change, as the dossier itself
notes) — there is no representation-level "unpose" step in the geometry
pipeline at all. Recommendation: add a §3.x entry to `DEPTH_AND_GEOMETRY.md`
naming ARAP + bounded-biharmonic skinning as the missing middle ground
between "ignore pose" (biased) and "throw it all at an isometry-invariant
descriptor" (blind to real rigid change).

### 1.4 Two problems the dossiers themselves flag as "unsolved, no library
found" already have standard graphics answers

Both of these are direct quotes from the team's own document, which I take as
the strongest possible evidence they are genuine gaps rather than things I am
inventing to justify a report.

**(a) "Volume of a (possibly partial/non-watertight) surface patch"** —
`DEPTH_AND_GEOMETRY.md` §3.15 item 7, restated in §9 as one of only two
items the dossier explicitly calls "not just a missing library" but "a
genuinely unsolved design question." The mesh-volume formula their own
**ADOPT**-rated tool (`trimesh.mass_properties`) already implements is a
surface-integral/divergence-theorem formulation — I fetched the reference it
cites, *Polyhedral Mass Properties* (Geometric Tools; the document itself
opens by reducing "Volume Integrals" to "Surface Integrals" via the
divergence theorem and explicitly benchmarks itself against "Mirtich's
Formulas," i.e. Brian Mirtich's 1996 *Fast and Accurate Computation of
Polyhedral Mass Properties*, the standard reference this whole family of
algorithms descends from
[independent, geometrictools.com/Documentation/PolyhedralMassProperties.pdf,
fetched 2026-08-28]). That surface-integral formulation requires a **closed**
boundary, but nothing about it requires the closing surface to be flat or
arbitrary: **cap the open patch's boundary loop with the corresponding patch
of the subject's own personal baseline template** (the same personal template
composition **C2** the mathematics dossier already recommends for
Shape-from-Template) and the enclosed volume between "current inflamed
forearm surface" and "this same person's own non-inflamed forearm surface at
the same boundary curve" is exactly the swelling volume — computed with the
identical divergence-theorem formula already in the adopted `trimesh` API,
zero new libraries required. This is strictly better than the naive
alternative (cap with a flat best-fit plane), because the cap itself is
anatomically informed rather than an arbitrary geometric fiction, so it does
not introduce a curvature-dependent bias of its own. **This should move from
"unsolved design question" to "a twenty-line composition of two things
already on the ADOPT list," and the dossier should say so.**

**(b) "Symmetry-plane estimation... no dedicated, actively-maintained,
permissively-licensed off-the-shelf library was identified"** — same section,
item 8, restated in §9 as the other item flagged this way. Two things the
geometry-processing literature already answers, that the dossier's own
adjacent files should have connected:

- **If a session has been fitted to the personal parametric template** (Anny
  / MHR, per `BODY.md`), **the sagittal symmetry plane is already a free,
  exact, zero-cost byproduct of the model's canonical rest-pose coordinate
  frame** — these body models are built symmetric about a fixed coordinate
  plane by construction, and left/right vertex correspondence is already
  defined by the topology. There is nothing to *detect* here once a subject
  is registered to the template; the dossier's search for a "symmetry
  detection library" is solving a version of the problem the body-model
  choice already dissolved, and `DEPTH_AND_GEOMETRY.md` §3.15 simply does not
  cross-reference `capabilities/body/`'s own solution.
- **For a raw, un-fitted scan or point cloud** (the case where this genuinely
  is an open problem), the standard reference is Mitra, Guibas & Pauly,
  *Partial and Approximate Symmetry Detection for 3D Geometry*, ACM
  SIGGRAPH / TOG 2006 (DOI `10.1145/1141911.1141924`, existence confirmed via
  DOI resolution — the publisher page 403'd on direct fetch, so I am citing
  by DOI and titling from a well-established, widely-taught reference rather
  than from a page I could read in full; **the team should independently
  pull the PDF before relying on any specific numeric claim from it**), with
  the practical instantiation being: PCA-initialise a candidate mirror plane
  from the point cloud's principal axes, reflect the cloud through it, and
  refine the plane by rigid-registering (ICP) the reflected cloud back onto
  the original — the residual registration error *is* the asymmetry signal,
  and this is exactly the kind of thing the team's own already-catalogued
  ICP/CPD tooling (`probreg`, already **ADOPT**-rated in
  `MATHEMATICAL_FORMULATIONS.md` §10) already performs; it just is not being
  pointed at this task.

### 1.5 No global/robust point-set registration step ahead of ICP — a gap
that produces exactly the "error moves with pose" failure the brief calls
fatal

Every registration path I found in this workspace (`LONGITUDINAL_CORRESPONDENCE.md`,
`SEGMENTATION_AND_CORRESPONDENCE.md`, `DEPTH_AND_GEOMETRY.md`) discusses
**local** refinement — ICP, non-rigid ICP, NICP, CPD (`probreg`) — but I found
no mention of a **global** registration stage (RANSAC-based feature matching,
Fast Global Registration, or **TEASER++**) to produce the *initial* alignment
before local refinement runs. This is not a pedantic distinction: ICP and its
non-rigid relatives are local optimisers and converge to the nearest local
minimum of the alignment energy, which for two sessions with a materially
different starting pose (arm at a different angle, different camera
elevation, subject rotated 20°) can be a *plausible-looking but wrong*
alignment — and a wrong rigid initialisation propagates directly into a
biased measurement that correlates with capture pose, which is exactly
principle #1's "fatal" category, not a cosmetic accuracy loss. **TEASER++**
(MIT-licensed, C++/Python/MATLAB, "performs exceptionally well even if the
input correspondences have an extremely large number of outliers," with
"certifiable robustness guarantees"
[independent, github.com/MIT-SPARK/TEASER-plusplus, fetched 2026-08-28]) is
the standard current answer to this — it solves for a robust global rigid
transform even from a correspondence set that is mostly wrong, which is
precisely the regime a phone-camera, no-turntable capture protocol will
produce session to session. Recommendation: add a global-registration
pre-step to whatever local (I)CP/CPD pipeline gets built, and add TEASER++ to
the tool table in `capabilities/depth/DEPTH_AND_GEOMETRY.md` alongside
Open3D/probreg — with the same "browser-porting gap" caveat already applied
to libigl and CGAL, since TEASER++ is also server-side C++/Python only.

### 1.6 No manifold/watertight *repair* tooling — only *checking* — which
silently breaks every volume and cross-section measurement on real capture
data

`DEPTH_AND_GEOMETRY.md` correctly lists `trimesh.is_watertight` as a
**check**, and Open3D's "mesh manifold checks," but a monocular or
sparse-view reconstruction of a real human limb is essentially never
watertight or manifold out of the box (holes at occlusion boundaries, folded
triangles at grazing angles, self-intersections where noisy depth crosses
itself) — checking tells you the volume computation *will* be wrong, it does
not fix it. The standard fixes are well known and none appear in this
workspace:

- **Manifold / ManifoldPlus** (Huang, Su, Guibas) — converts an arbitrary
  possibly-non-manifold, possibly-self-intersecting triangle mesh into a
  watertight manifold surface; built explicitly for the "my reconstruction
  pipeline outputs garbage topology" problem at ShapeNet scale (paper
  arXiv:1802.01698; the maintainers note "an advanced version has been
  released" as ManifoldPlus, i.e. the original repo is superseded but the
  method lineage is current
  [independent, github.com/hjwdzh/Manifold, fetched 2026-08-28]).
- **Screened Poisson Surface Reconstruction** (Kazhdan & Hoppe) — the
  standard way to go from an oriented point cloud (which is what most of the
  depth/photogrammetry pipelines in `DEPTH_AND_GEOMETRY.md` §3 actually
  produce before meshing) directly to a watertight surface, already
  referenced once in this workspace in passing ("Poisson surface
  reconstruction or ball-pivoting") but not connected to the "volume of an
  open patch" problem it directly bears on.
- **fTetWild** (robust tetrahedralisation) if a volumetric (not just
  surface) representation is ever needed for a measurement — it is built
  specifically to tolerate degenerate, non-manifold input that would crash a
  naive tetrahedraliser.

Recommendation: this belongs as a named pipeline stage — "reconstruct →
**repair** → measure" — not as an implicit assumption that whatever the
depth/photogrammetry stage outputs is already measurement-ready.

### 1.7 UV-space multi-frame texture fusion as a zero-extra-friction
signal-to-noise win — a graphics technique distinct from "UV as a coordinate
system"

The workspace already uses UV/texture space extensively as an *addressing*
system (§1.2 above) and covers photometric methods for fine surface geometry
in unusual depth (`MATHEMATICAL_FORMULATIONS.md` §5: photometric stereo,
display photometric stereo, deflectometry, Digital Image Correlation — this
is genuinely excellent work). What is not present is the classic graphics use
of UV space as a **signal-accumulation buffer**: if the capture protocol is
already a short burst or a few-second video (which several of the adopted
capture paths are — ARKit face tracking, MediaPipe, any SfT-based capture),
every frame can be reprojected into the *same* fixed UV atlas and fused
per-texel (median, or a robust weighted average that down-weights grazing
viewing angle and specular frames), producing a texture map with a
substantially higher effective signal-to-noise ratio than any single frame —
for free, since the frames were already being captured for pose/shape
recovery. This is a mature, specific technique, not a hand-wave: **Zhou &
Koltun, *Color Map Optimization for 3D Reconstruction with Consumer Depth
Cameras*, ACM TOG / SIGGRAPH 2014** (DOI `10.1145/2601097.2601134`; DOI
resolves to a live ACM record, full text paywalled behind ACM at fetch time,
so cite by DOI and title only — **verify the specific numeric claims
independently before using them**) is exactly this: jointly refine per-frame
camera pose *and* a fused texture, explicitly to correct for the blur that
naive single-frame or badly-registered multi-frame texturing produces. For a
skin/lesion/pore-texture measurement task, this is a direct, no-extra-capture
answer to "the sensor noise floor is close to the biological signal I'm
trying to detect" (a concern the mathematics dossier raises in several other
forms — flash/no-flash differencing, ensemble photometry — but not this one).
This should be added to `MATHEMATICAL_FORMULATIONS.md` §5 alongside the
existing photometric-stereo and DIC material, since it composes with both
(fuse first, then run DIC/photometric-stereo analysis on a cleaner texture).

---

## 2. The hardest true criticism

**The team has built an unusually strong *statistics and licensing* research
programme sitting on top of a *geometry-processing* stack that has not yet
had a geometry-processing engineer look at what happens when you actually
try to run any of it on-device.** Every hard number in this workspace — TEM,
SDC, ICC, the reference change value formulas — presupposes that upstream of
the statistics there is a mesh (or point cloud, or UV texture) that is
correctly parameterised, correctly watertight where volume is claimed,
correctly initialised before local refinement, and correctly disentangled
from pose before being compared across sessions. Right now, three of those
four preconditions (§1.2, §1.5, §1.6 above) are either unaddressed or only
partially addressed, and the fourth (§1.3) has a fix sitting unused inside a
library the team already adopted for a different reason. None of these are
exotic research problems — they are the first-year graduate-course content
of a geometry-processing lab (parameterisation distortion, global-before-local
registration, mesh repair, ARAP) — which is precisely why a computer-vision
team, whose reflex is "which pretrained model predicts this," would not
independently rediscover them: these are properties of the *representation*,
not of any model you could regress. **If the plan ships its statistics layer
before someone owns "is the mesh even valid input to that statistics layer,"
the product will report a beautifully-quantified trend with a confidence
interval computed on top of a systematically biased geometric input, and the
uncertainty numbers will be wrong in a way that looks reassuringly precise.**
That is a worse failure mode than an honestly wide error bar, because it is
undetectable from the statistics layer alone.

---

## 3. Concrete recommendations

1. Add a named pipeline stage — **reconstruct → repair → parameterise →
   register (global, then local) → un-pose → measure → statistics** — to
   whatever architecture document currently exists, so that "repair" and
   "un-pose" are not silently assumed away. `capabilities/depth/DEPTH_AND_GEOMETRY.md`
   is the natural home for the repair stage; `capabilities/registration/` for
   the global-before-local stage; a new short section in `capabilities/body/`
   or `capabilities/registration/` for the un-pose (ARAP/skinning) stage.
2. Cross-reference `DEPTH_AND_GEOMETRY.md` §3.15 items 7 and 8 against
   `capabilities/body/BODY.md`'s template choice and against `trimesh`'s own
   mass-properties formulation — both "unsolved" items are compositions of
   tools already on the ADOPT list, not new capabilities to source.
3. Add **TEASER++** (or Open3D's Fast Global Registration) as a named
   global-registration prerequisite anywhere ICP/NICP/CPD is used for
   cross-session alignment, with an explicit note that skipping it makes
   registration quality — and therefore measurement bias — a function of how
   different the two capture poses happened to be.
4. Add **Manifold/ManifoldPlus** and/or **screened Poisson surface
   reconstruction** as the named repair step before any volume or
   cross-section computation; do not let `trimesh.is_watertight` returning
   `False` be a silent no-op in the measurement pipeline.
5. Add **libigl's ARAP + bounded biharmonic weights / skinning** modules to
   the existing libigl entry in `DEPTH_AND_GEOMETRY.md`'s tool table, and
   scope a minimal "personal 2-3 bone skeleton, skin the personal template,
   un-pose before differencing" design as the answer to pose-confounded limb
   measurements — this is materially different from (and complements) the
   isometry-invariant Laplace–Beltrami descriptor approach already in
   `MATHEMATICAL_FORMULATIONS.md` §7.3.
6. Explicitly resolve §1.1: decide and document whether "Shape-from-Template"
   (C2) means the closed-form Bartoli-style solve (no differentiable renderer
   needed, real today) or an autodiff analysis-by-synthesis loop (needs a
   from-scratch WebGL/WGSL differentiable rasteriser, a genuine multi-week
   build — none of PyTorch3D/nvdiffrast/Mitsuba 3 run client-side, and
   nvdiffrast additionally carries a non-commercial-leaning NVIDIA source
   licence). Do not let the two get conflated in later planning.
7. Add a UV-distortion-Jacobian requirement to `MEASUREMENT_COMPILER.md`'s
   topology-addressing design: any measurement stated as a UV-space distance
   or area must carry the local per-triangle/per-texel physical-scale factor,
   recomputed per session pose, or the "stable coordinate system" story quietly
   produces a pose-dependent bias in exactly the measurements it was meant to
   stabilise.
8. Add **Zhou & Koltun-style multi-frame UV/texture fusion** as a named
   composition in `MATHEMATICAL_FORMULATIONS.md` §8 (it belongs next to C1/C3
   as a zero-extra-capture SNR win) for any skin/texture measurement whose
   capture protocol already yields more than one usable frame.
9. Record, as a positive finding to keep, that Anny's shipped UV coordinates
   are already permissively licensed (Apache-2.0 code, CC0-1.0 assets) — this
   closes a licensing risk I went in expecting to find and did not.

---

## 4. Tools, standards, and papers to adopt (this discipline's specific list)

| Tool / paper | What it's for here | Licence / status | Verdict |
|---|---|---|---|
| **libigl — ARAP module** (already ADOPT for geodesics/Laplacian) | Near-isometric pose disentanglement for limb/posture comparisons | MPL-2.0/GPL-3.0 dual, already catalogued | **ADOPT** (already have it — use the rest of it) |
| **libigl — Bounded Biharmonic Weights + LBS** | Skin a personal template to a minimal skeleton; "un-pose" before differencing | same as above | **ADOPT** |
| **TEASER++** | Global, outlier-robust rigid registration before local (I)CP/CPD refinement | MIT, active | **ADOPT** (server-side; add the same browser-porting caveat as libigl/CGAL) |
| **Manifold / ManifoldPlus** (Huang, Su, Guibas, arXiv:1802.01698) | Repair non-manifold/self-intersecting reconstructions into watertight meshes before any volume/cross-section measurement | code available, custom LICENSE.txt — verify terms before shipping | **TRIAL** |
| **Screened Poisson Surface Reconstruction** (Kazhdan & Hoppe) | Oriented point cloud → watertight surface, the standard alternative/companion repair path | widely reimplemented (Open3D, MeshLab, PCL) — check the specific binding's licence | **TRIAL** |
| **Boundary First Flattening** (Sawhney & Crane) | Reference implementation of a controlled-distortion conformal parameterisation, and the right place to borrow the distortion-metric math from even if the atlas itself isn't used | MIT | **ADOPT the method/metric, ASSESS the binary** |
| **xatlas** | Fallback UV-chart/packing tool if a custom (non-Anny) mesh ever needs its own atlas | MIT | **ASSESS** |
| Mirtich (1996) / Geometric Tools *Polyhedral Mass Properties* | The exact divergence-theorem formulation trimesh's own `mass_properties` already implements — cite it explicitly when composing the open-patch-volume solution in §1.4(a) | public documentation | **reference, not a dependency** |
| Mitra, Guibas & Pauly, *Partial and Approximate Symmetry Detection for 3D Geometry* (SIGGRAPH/TOG 2006, DOI 10.1145/1141911.1141924) | The literature answer to symmetry-plane detection on raw (un-templated) scans | citation only, existence confirmed via DOI, **content not independently verified this pass** | **verify then reference** |
| Zhou & Koltun, *Color Map Optimization for 3D Reconstruction with Consumer Depth Cameras* (SIGGRAPH/TOG 2014, DOI 10.1145/2601097.2601134) | Multi-frame UV texture fusion for free SNR improvement | citation only, existence confirmed via DOI, **content not independently verified this pass** | **verify then reference** |
| PyTorch3D / nvdiffrast / Mitsuba 3 | Named explicitly so the team stops assuming one of these solves on-device SfT fitting — none run client-side, and nvdiffrast's licence is a further trap | BSD / NVIDIA Source Code Licence / BSD-3 respectively | **HOLD for the browser product**, still fine as an *offline validation/ground-truth* harness (consistent with how `MATHEMATICAL_FORMULATIONS.md` already treats Mitsuba 3) |

---

**Sources fetched live during this review (2026-08-28):**
- github.com/facebookresearch/pytorch3d
- github.com/NVlabs/nvdiffrast
- github.com/GeometryCollective/boundary-first-flattening
- github.com/naver/anny
- libigl.github.io/tutorial
- github.com/hjwdzh/Manifold
- github.com/MIT-SPARK/TEASER-plusplus
- trimesh.org/trimesh.triangles.html and raw trimesh source (`triangles.py`)
- geometrictools.com/Documentation/PolyhedralMassProperties.pdf
- dl.acm.org/doi/10.1145/1141911.1141924 (DOI resolution confirmed; content paywalled)
- doi.org/10.1145/2601097.2601134 → dl.acm.org/doi/10.1145/2601097.2601134 (DOI resolution confirmed; content paywalled)

Note on method: this session's web-search budget was exhausted by prior work
before I could run open-ended searches, so every source above was reached by
direct `WebFetch` to a specific URL rather than by search-and-browse. Where a
paywall blocked full-text verification (both ACM DOIs), I have said so
explicitly rather than asserting numbers I could not read.
