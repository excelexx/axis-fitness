# INTERFACE SPEC — the type system, the measurement instruction set, the adapter seams, and the refusal interface

**Written:** 2026-08-28. **Repo state:** `main` @ `c1942fe`.
**Status:** normative for `src/`. Interfaces and types only — this document specifies nothing
about how any of it is computed.

**Primary inputs**
`../expansion/MEASUREMENT_PRIMITIVE_ALGEBRA.md` (the ISA this document hardens into TypeScript)
· `../expansion/MISSING_CATEGORIES_AND_SATURATION.md` (the adjudication; item #1 says the binding
constraint is a schema) · `../expansion/QUESTION_SPACE_STRESS_TEST.md` (stationarity typing, the
refusal taxonomy, the clarification set) · `../expansion/personas/metrology.md` (the `types.ts`
audit and the missing gate) · `../capabilities/compiler/MEASUREMENT_COMPILER.md` §5 (freeze and
replay) · `../capabilities/registration/LONGITUDINAL_CORRESPONDENCE.md` §5 (where the accuracy
budget lives) · `../capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md` §3.1, §5 ·
`../capabilities/segmentation/SEGMENTATION_AND_CORRESPONDENCE.md` §5 (the seam evidence) ·
`../expansion/gapfill/ISP_RADIOMETRIC_PROVENANCE.md` (photometric provenance record) ·
`../expansion/gapfill/DEFORMATION_ANALYSIS_AND_CITATION_CHAINS.md` (S-basis, spatially variable
LoD, minimal detectable deformation) · `../expansion/gapfill/HUMAN_FACTORS_ADHERENCE_AND_SAFETY.md`
· `../patents/FREEDOM_TO_OPERATE_SURVEY.md` (two interface constraints, §3.5 below).

Provenance tags as in the rest of the corpus: `[vendor]` `[paper]` `[independent]` `[anecdotal]`
`[inference]`.

---

## 0. The four decisions this document makes

1. **A measurement is a number, a unit, an uncertainty, a provenance record, a frozen measurand
   version, and a target identity — or it is not a measurement and must not be constructible.**
   Enforced by `Quantity` having no public constructor. This is the schema the synthesis ranks
   first (`../expansion/MISSING_CATEGORIES_AND_SATURATION.md` §1 item 1) and it is why the
   product's own flagship example is unrepresentable today.

2. **The measurement kernel is not a seam.** Fourteen closed, parameterised measurement verbs go
   in-repo, pinned, versioned, deterministic, vendor-free. Three independent fields shipped
   exactly this split (CellProfiler, QuPath, PlantCV: generic measurement library, per-assay
   addressing) and the corpus's strongest empirical finding is that *the measurement algebra
   generalises and segmentation never does*. Every vendor-swappable adapter in §3 sits on the
   **addressing and canonicalisation** side of that line, not the measurement side.

3. **Refusal is a value of the return type, not an exception, not a null, not a low confidence
   score.** `MeasureResult<T> = Measured<T> | Refused`. Sixteen refusal reasons, four of which
   carry a repair the product can execute. Per the synthesis §6, honest refusal is the
   differentiator that survives; a refusal that can be discarded with `?? 0` is not a
   differentiator.

4. **Swapping a model is a measurand change, not an upgrade.** Model weights hash, lens identity,
   photometric control tier and compiler version are all *inside* `MeasurandVersionId`'s identity
   closure. Changing any of them mints a new series linked by a declared bridge. DICOM made
   Algorithm Identification mandatory content for this reason
   (`../expansion/MEASUREMENT_PRIMITIVE_ALGEBRA.md` §3.3).

---

## 1. The type system

### 1.1 What the current schema cannot say

`src/domain/types.ts` (140 lines, read 2026-08-28):

```ts
export type MetricId = 'calfLeft' | 'calfRight' | 'waist' | ... ;   // flat 13-string enum
export type Unit = 'cm' | 'percent' | 'count' | 'index' | 'ratio';
export interface Scan {
  readonly values: Partial<Record<MetricId, number>>;   // naked numbers
  readonly confidence: number;                          // 0..1, one scalar for the whole scan
  readonly lightDelta: number;
  // no device, no OS, no app version, no model-weights hash, no lens, no lock states,
  // no target identity, no measurand version, no uncertainty, no datum, no scale provenance
}
```

Seven things this cannot express, each of which blocks a capability the corpus has already
designed:

| # | Missing | What it blocks | Source |
|---|---|---|---|
| 1 | **Target identity** | *"Track this exact patch of my left forearm"* — the product's own headline example — is literally unrepresentable. `values` can only say "the waist metric of this person", never "this patch, anchored 2026-03-04". | `../expansion/MEASUREMENT_PRIMITIVE_ALGEBRA.md` §3.3; synthesis §1 item 1 |
| 2 | **Stationarity class** | Registration strategy is *fully determined* by it and nothing else. 21 corpus questions are `DIS` (no individual identity exists) and 3 are `MIG` (registration impossible by construction). Matching individual features on those produces confident nonsense. | `../expansion/QUESTION_SPACE_STRESS_TEST.md` §6.2 |
| 3 | **Capture provenance** | The changepoint-attribution design in `../capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md` §3.6 ("a step that coincides with a device change is a calibration event") has no field to check against. Three separately-proposed drift detectors are unimplementable. | `../expansion/personas/metrology.md` M3 |
| 4 | **Frozen, versioned measurand** | "Waist circumference" is at least four different measurands (WHO STEPS / NHANES / ISAK / `DEFAULT_BANDS`' height-fraction band), and the four standard sites shift apparent obesity prevalence 23–55%. A model improvement that moves the site is indistinguishable from three months of fat loss. | `../expansion/personas/metrology.md` M5 |
| 5 | **Real units** | `'index'` and `'ratio'` are not units. They are admissions that the measurand was never defined. UCUM forces the admission at compile time. | `../expansion/MEASUREMENT_PRIMITIVE_ALGEBRA.md` §3.4 |
| 6 | **Uncertainty per value** | `confidence: number` is one scalar for an entire scan. A single scalar CV per metric is a lie — M3C2 and GCD make the detection limit spatially variable *by design*, and it is worst at silhouettes and creases, which is where change is. | `../expansion/MEASUREMENT_PRIMITIVE_ALGEBRA.md` §8.4; `../expansion/gapfill/DEFORMATION_ANALYSIS_AND_CITATION_CHAINS.md` |
| 7 | **Datum / S-basis** | Measuring jawline definition off a jaw-derived datum is circular and currently uncheckable. Geodesy's framing: *"did it move" is undefined until you name the reference frame*. | GD&T datum-feature/toleranced-feature split; `../expansion/gapfill/DEFORMATION_ANALYSIS_AND_CITATION_CHAINS.md` |

### 1.2 Foundations

```ts
// ─────────────────────────────────────────────────────────────────────────────
// Branding. Every identifier in this system is opaque and stable. Display names
// are separate data, per IBSI's four-character codes: rename freely, never re-key.
// ─────────────────────────────────────────────────────────────────────────────
declare const BRAND: unique symbol;
type Brand<T, B extends string> = T & { readonly [BRAND]: B };

/** DICOM SR TID 1500 Tracking Unique Identifier analogue. Minted once, never reused. */
export type TargetUid       = Brand<string, 'TargetUid'>;
/** IBSI-style stable key for a measurand *family*, e.g. 'WCIR'. Display-decoupled. */
export type MeasurandCode   = Brand<string, 'MeasurandCode'>;
/** A measurand family plus the frozen definition version: 'WCIR@4'. The real key. */
export type MeasurandVersionId = Brand<string, 'MeasurandVersionId'>;
/** A compiled, frozen, replayable protocol. Sessions replay this; they never recompile. */
export type ProtocolVersionId  = Brand<string, 'ProtocolVersionId'>;
export type CaptureId       = Brand<string, 'CaptureId'>;
export type FrameId         = Brand<string, 'FrameId'>;
export type SeriesId        = Brand<string, 'SeriesId'>;
/** UBERON CURIE, e.g. 'UBERON:0001519'. UBERON not SNOMED — see §3.6. */
export type BodySiteRef     = Brand<string, 'BodySiteRef'>;
/** Content hash of model weights, pinned lexicon, or pinned parameter set. */
export type ArtefactHash    = Brand<string, 'ArtefactHash'>;

/**
 * UCUM expression. `{}` annotations carry measurand semantics the machine ignores and
 * the human needs: 'mm{geodesic}' ≠ 'mm{euclidean}'; '{count}/cm2'; '1{ratio:iris_diameter}'.
 * There is no bare 'index'. There is no bare 'ratio' without a declared denominator.
 * UCUM v2.2, 2024-06-17, Regenstrief. [vendor] — licence terms UNVERIFIED, see §6.9.
 */
export type Ucum = Brand<string, 'Ucum'>;
export declare function ucum(literal: string): MeasureResult<Ucum>;
```

### 1.3 Target identity and stationarity

Stationarity is a **type-level dispatch**, not a metadata string. Only two of the six classes may
mint an individual target; attempting to anchor a hive or a hair follicle should fail to
type-check, not fail at runtime.

```ts
/** ../expansion/QUESTION_SPACE_STRESS_TEST.md §6.2. n = corpus membership of 172. */
export type StationarityClass =
  | 'PER'   // persistent      (n=55) re-find the individual target: mole, scar, tattoo, stria
  | 'REC'   // recurrent-at-site (n=8) register the site; lesions recur at follicles
  | 'GLB'   // global shape    (n=63) whole-surface alignment; a pose contract is all that matters
  | 'DIS'   // distributional  (n=21) NO INDIVIDUAL IDENTITY EXISTS. Register region, compare distributions
  | 'EPH'   // ephemeral       (n=26) do not register across days at all; same-day anchor only
  | 'MIG';  // migratory       (n=3)  registration is impossible by construction (hives, ecchymosis)

/** The only classes for which an individual physical target can be minted and re-acquired. */
export type AnchorableClass = Extract<StationarityClass, 'PER' | 'REC'>;
/** The classes where a region — not an individual — is the addressable unit. */
export type RegionalClass   = Extract<StationarityClass, 'GLB' | 'DIS' | 'EPH' | 'MIG'>;

export interface Target<K extends StationarityClass = StationarityClass> {
  readonly uid: TargetUid;
  /** DICOM Tracking Identifier: human-readable, for the user. "The patch below my left elbow". */
  readonly label: string;
  readonly stationarity: K;
  readonly bodySite: BodySiteRef;
  /** Laterality is part of identity, not a condition. 'left' ≠ 'right' ≠ 'midline'. */
  readonly laterality: 'left' | 'right' | 'midline' | 'unpaired';
  readonly mintedAt: EpochMs;
  readonly mintedFrom: FrameId;
  /** How to find it again. Strategy is fixed at mint time and is part of identity. */
  readonly anchor: K extends AnchorableClass ? IndividualAnchor : RegionalAnchor;
  /**
   * Contralateral partner, when one exists. Bilateral pairing cancels illuminant, focal
   * length, distance, pose, time-of-day, hydration and device simultaneously and exactly,
   * because both sides share them — 18% of the question corpus, and the highest-leverage
   * composition in the whole programme. ../expansion/QUESTION_SPACE_STRESS_TEST.md §10.1
   */
  readonly contralateral?: TargetUid;
}

export interface IndividualAnchor {
  readonly kind: 'constellation' | 'address-space-coordinate' | 'landmark-parametric';
  /** Surrounding stable features the re-acquisition matches against (moles, scars, tooth edges). */
  readonly constellation?: readonly FeatureDescriptor[];
  /** Address in a canonical topology (§3.3) — pose-invariant, licence-clean, coarse. */
  readonly address?: SurfaceAddress;
  /** Anchoring is only valid if the anchoring features are disjoint from what we measure (R3). */
  readonly builtFrom: readonly FeatureRef[];
}

export interface RegionalAnchor {
  readonly kind: 'zone' | 'section-plane' | 'silhouette-band';
  readonly zone?: ZoneRef;
  readonly plane?: PlaneSpec;
  /**
   * DIS/MIG targets carry an explicit interdiction. A UI that offers "track this hair" or
   * "track this hive" is offering a category error; the type says so.
   */
  readonly individualMatchingProhibited: true;
}
```

**Ruling.** `anchor()` is typed to accept only `AnchorableClass`. For `DIS`/`MIG`, the compiler
must route to a distributional or aggregate measurand or refuse (`StationarityMismatch`, §4).
This is ~40 lines of type plumbing that prevents the single largest class of confidently-wrong
output the corpus identifies.

### 1.4 Capture provenance — the instrument identity record

Four axes independently described one defect here (synthesis §1 item 3). The record below is the
union of the metrology persona's four fields (M3), the camera persona's lens-swap finding, and
the ISP gap-fill's full photometric provenance list.

```ts
export type EpochMs = Brand<number, 'EpochMs'>;

/**
 * Photometric control available at capture. NEVER MIX TIERS IN ONE SERIES — a tier change
 * is a SeriesBreak, not a data point. ../expansion/gapfill/ISP_RADIOMETRIC_PROVENANCE.md
 *   0 = browser PWA. In-frame reference + global CCM only, uncontrolled ISP in front of it,
 *       ZERO control on iOS Safari (no ImageCapture in WKWebView; getCapabilities omits even
 *       zoom and torch). Flash/no-flash differencing on browser JPEGs is theatre: the data is
 *       non-linear and exposure is not locked.
 *   1 = native, locks requested and READ BACK after capture (never assumed).
 *   2 = native + linear path (Bayer RAW, or Apple Constant Color, or Camera2 MANUAL_SENSOR
 *       + MANUAL_POST_PROCESSING). Constant Color and RAW are mutually exclusive; record which.
 */
export type PhotometricTier = 0 | 1 | 2;

export interface CaptureProvenance {
  readonly captureId: CaptureId;
  readonly at: EpochMs;

  // ── instrument identity (metrology persona M3) ────────────────────────────
  readonly deviceModel: string;          // 'iPhone15,3'
  readonly osBuild: string;              // '26.1.1 (23B92)' — OS point releases change the ISP
  readonly appVersion: string;
  /** Content hash of every model/lexicon/parameter artefact that touched this value. */
  readonly artefacts: readonly { readonly role: AdapterRole; readonly hash: ArtefactHash }[];

  // ── optical path (camera persona §5) ──────────────────────────────────────
  /**
   * The PHYSICAL camera, not the logical one. A single logical "1× zoom" request is silently
   * serviced by different physical sensors across sessions, with different colour science and
   * different distortion. On native iOS: never .builtInTripleCamera — Apple documents that
   * locks break on camera hand-off.
   */
  readonly physicalLens: string;
  readonly focalLength35mmEquiv?: number;
  readonly subjectDistanceHint?: Quantity;

  // ── photometric provenance (ISP gap-fill) ─────────────────────────────────
  readonly tier: PhotometricTier;
  /** Locks READ BACK after capture. `requested` vs `achieved` differing is itself a signal. */
  readonly locks: {
    readonly exposure: LockState;
    readonly whiteBalance: LockState;
    readonly focus: LockState;
  };
  readonly iso?: number;
  readonly exposureDurationSeconds?: number;
  readonly wbGains?: readonly [number, number, number];
  readonly flash: 'off' | 'led' | 'screen' | 'constant-color';
  readonly constantColorConfidence?: number;   // Apple's per-pixel confidence, mean-weighted
  /** In-frame reference patch values. Co-located with the ROI, never in the frame corner. */
  readonly referencePatch?: ReferencePatchReading;
  /**
   * Gate on file size. Some Android drivers silently degrade takePhoto() to a grabbed video
   * frame (~30 KB vs >200 KB), mixing two ISP paths into one series with no other signal.
   */
  readonly encodedBytes: number;

  // ── biological state (synthesis §2.6: biology is the binding constraint) ──
  readonly conditions: ConditionReading[];
}

export interface LockState {
  readonly requested: boolean;
  readonly achieved: boolean | 'unknown';   // 'unknown' on tier 0 — say so, do not assume
}

export interface ReferencePatchReading {
  readonly patchId: ArtefactHash;           // which physical card/patch, by identity
  readonly colocated: boolean;              // held against the ROI, or lying in the corner?
  readonly lab: readonly [number, number, number];
  readonly nominalLab?: readonly [number, number, number];  // caliper-equivalent for colour
}
```

**The novel use of `referencePatch`, and it is the highest-value single field here.** The patch is
physically constant, so any unexplained step in its measured value is an OS update, a camera
hand-off, or a new learned prior. Changepoint-detect on the *reference series* and segment the
user's trend at the step rather than reporting through it. This is the only defence found against
silent OS-update photometric drift, and no published work does it
(`../expansion/gapfill/ISP_RADIOMETRIC_PROVENANCE.md`). It requires that the reference patch's own
readings be a first-class `Series` — hence `ReferencePatchReading` carries a stable `patchId`.

**Interdiction, typed.** The reference must never be skin or an intra-face ratio. Three granted
patents (US 9565410, USRE47960, US 6975759) describe AWB using facial skin, eyeball white and
teeth as the illuminant reference, and Google states Pixel "Frequent Faces" *learns* auto-white-
balance from the user's most-photographed faces — a per-user, time-varying transform that
partially cancels the exact signal being measured `[independent]`. `ReferencePatchReading` is
therefore for a physical patch or a melanin-free site (nail bed, palmar crease, sclera), and the
adapter contract in §3.4 states this.

### 1.5 The measurand — frozen, versioned, datum-bearing

```ts
export interface MeasurandSpec {
  readonly code: MeasurandCode;             // 'WCIR'
  readonly version: number;                 // monotonically increasing; never edited in place
  readonly id: MeasurandVersionId;          // 'WCIR@4' — the key everything is stored under
  readonly displayName: string;             // free to change; not part of identity

  readonly quantityKind: QuantityKind;      // 'length' | 'area' | 'angle' | 'count' | 'colour-difference' | ...
  readonly unit: Ucum;
  readonly target: TargetRef;
  readonly stationarity: StationarityClass;

  /**
   * The datum, with degree-of-freedom accounting (GD&T 3-2-1). `builtFrom` MUST be disjoint
   * from the measured feature set — invariant R3. Geodesy's framing: the S-basis. The four
   * ISAK waist sites are four S-bases for one nominal quantity, which is why they shift
   * apparent obesity prevalence 23–55%. Recording the basis converts that from a mystery
   * into a schema field with a known fix.
   */
  readonly datum: DatumSpec;

  readonly scale: ScaleSpec;

  /**
   * Conditions that must hold for the measurement to be admissible. Not covariates to
   * regress out afterwards — preconditions. Four axes agree biology is the binding
   * constraint (synthesis §2.6), and the ◐ rows of the compile table are almost all
   * dominated by a missing condition, not by a weak algorithm.
   */
  readonly conditions: readonly ConditionSpec[];

  /**
   * VIM's definitional uncertainty: the irreducible ambiguity of the definition itself.
   * "Eye bags" has enormous definitional uncertainty and no imaging precision reduces it.
   * The compiler's real job is driving this down by adding conditions until it is smaller
   * than the instrument's. If `definitionalU` is absent, the measurand is not frozen.
   */
  readonly definitionalU: Quantity;

  /**
   * The named protocol this definition is traceable to, and whether we have actually read
   * the primary text. ISO 20685 / 7250 / 8559 are paywalled and unread as of this date;
   * ISAK is unread. A spec citing an unread standard must say so — it is not a citation.
   */
  readonly protocolCitation: {
    readonly standard: 'WHO-STEPS' | 'NHANES' | 'ISAK' | 'ISO-7250-1' | 'ISO-8559-1' | 'in-house';
    readonly clause?: string;
    readonly primarySourceRead: boolean;
  };

  /** COSMIN status block. Most entries will honestly read 'not-assessed'. That is the point:
   *  it says WHICH study is missing, which a confidence score cannot. */
  readonly cosmin: CosminStatus;

  /** Frozen. A change to any field above mints a new version and requires a bridge (§1.9). */
  readonly frozenAt: EpochMs;
}

export interface DatumSpec {
  readonly kind: 'landmark-triad' | 'gravity-plumb' | 'frankfort-horizontal'
               | 'contralateral-mirror' | 'section-plane' | 'per-user-template';
  readonly builtFrom: readonly FeatureRef[];
  readonly dofAccounting: readonly [number, number, number];   // 3-2-1, summing to 6
  /**
   * ALIGN must take an explicit stable subset. Default "align on everything" is a defect:
   * Procrustes distributes residuals to minimise total squared distance, so a large local
   * change is smeared across all landmarks (the Pinocchio effect). "Align then measure" is
   * therefore actively wrong for every local question the product leads with.
   * [UNVERIFIED-THIS-PASS in ../expansion/MEASUREMENT_PRIMITIVE_ALGEBRA.md §2.5 — but the
   *  geodetic S-basis/datum-defect literature reaches the same constraint independently, so
   *  this spec treats it as binding regardless. See §6.4.]
   */
  readonly stableSubset: readonly FeatureRef[];
}

export interface ScaleSpec {
  readonly source:
    | 'none'                    // scale-free measurand: ratio, angle, fraction, colour difference
    | 'internal-ruler'          // horizontal visible corneal diameter, inter-canthal, knuckle span
    | 'in-frame-fiducial'
    | 'user-height'             // what src/analysis/body.ts does today — see §1.9
    | 'depth-sensor';
  /** Persisted, not re-estimated per session. Whether scale is a stable bias or a drifting
   *  one is the single most consequential architectural decision in the product
   *  (../capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md §5). Persist it. */
  readonly persisted: boolean;
  readonly pxPerMm?: Quantity;
  readonly establishedAt?: EpochMs;
}
```

**Note on `ScaleSpec.source = 'none'`.** 97.7% of the question corpus is scale-free or
self-normalisable and only 2.3% needs true metric scale
(`../expansion/QUESTION_SPACE_STRESS_TEST.md` §4). `'none'` is the default and the common case;
`'depth-sensor'` should be rare enough to feel like a special request.

### 1.6 Quantity — the only type that may cross into storage or UI

```ts
/** GUM/VIM 2.33 uncertainty budget. */
export interface Uncertainty {
  readonly uStd: number;                    // standard uncertainty, in the Quantity's unit
  readonly dof: number;                     // degrees of freedom; Infinity permitted
  readonly k: number;                       // coverage factor for the reported interval
  readonly components: readonly UncertaintyComponent[];
  /**
   * How this was obtained. THIS FIELD GATES EVERY CLAIM.
   *  'measured'  — Type A, from real replicate captures on this user, this device (VIM 2.28)
   *  'modelled'  — Type B, from a jitter/Monte-Carlo budget (VIM 2.29)
   *  'inherited' — from a bridge study or an earlier measurand version
   *  'absent'    — we do not know. No trend claim may be made. Not a small uncertainty: none.
   *
   * Nobody publishes test-retest repeatability for ANY image-based body/face/depth method,
   * and neither does Canfield VISIA, the clinical reference instrument. Converged from 8+
   * independent directions. There is no number to look up at any price. Therefore 'absent'
   * is the honest default for every new measurand until our own probe has run.
   */
  readonly provenance: 'measured' | 'modelled' | 'inherited' | 'absent';
  /**
   * Reconciliation between the bottom-up and top-down estimates. The metrology persona (M4)
   * requires these agree within ~2× before the modelled budget sizes any shipped interval;
   * a neural segmenter's sensitivity surface is not guaranteed smooth, so a jitter budget
   * that explores one axis is not a substitute for a real repeatability probe.
   */
  readonly reconciliation?: { readonly typeA: number; readonly typeB: number; readonly ratio: number };
}

export interface UncertaintyComponent {
  /** G-theory facet. The named error sources, not one lump. */
  readonly facet: 'day' | 'session' | 'pose' | 'illuminant' | 'device' | 'algorithm'
                | 'landmark' | 'segmentation' | 'scale' | 'definitional' | 'biological';
  readonly u: number;
  readonly distribution: 'normal' | 'rectangular' | 'triangular' | 'empirical';
  readonly sensitivity: number;   // ∂(measurand)/∂(this input)
}

/**
 * INVARIANT R1: `Quantity` has no public constructor. It can only be produced by
 * `attachUncertainty()`, which demands a budget and a provenance record. There are no naked
 * numbers anywhere downstream of the analysis layer. This is the single highest-value refactor
 * of src/domain/types.ts and it is mechanical.
 */
export interface Quantity {
  readonly value: number;
  readonly unit: Ucum;
  readonly u: Uncertainty;
  readonly measurand: MeasurandVersionId;
  readonly provenance: CaptureProvenance;
  readonly [BRAND]: 'Quantity';
}

export declare function attachUncertainty(
  raw: number,
  unit: Ucum,
  u: Uncertainty,
  measurand: MeasurandVersionId,
  provenance: CaptureProvenance,
): Quantity;
```

### 1.7 Fields, and the spatially variable detection limit

A single scalar CV per metric over-claims in smooth, well-lit, low-curvature regions and
under-claims at silhouettes and creases — which is where change usually is. M3C2 and GCD make
the detection limit spatially variable by design; James et al. 2017 observed *both* failure
directions on one dataset (a survey-wide LoD of 78 mm retained systematic false change; native
M3C2's conservative additive registration term masked true change) `[paper]`.

```ts
/** Per-pixel / per-vertex scalar or vector map with a co-registered uncertainty map. */
export interface Field<T extends number | readonly number[] = number> {
  readonly domain: 'image' | 'surface' | 'address-space';
  readonly width: number;
  readonly height: number;
  readonly values: ArrayLike<T>;
  readonly u: ArrayLike<number>;              // NOT optional. A field without one is not a field.
  readonly unit: Ucum;
  readonly measurand: MeasurandVersionId;
  readonly provenance: CaptureProvenance;
}

/**
 * Detection limit. Scalar for scalar measurands; a Field for change maps.
 *   Lague eq. 1:  LoD95(d) = ±(1.96·√(σ₁(d)²/n₁ + σ₂(d)²/n₂) + reg)
 * Two design facts to carry:
 *  - averaging over a patch beats per-point noise: 1.41 mm per point → ±0.33 mm over ~100 pts
 *  - registration dominates: measured reg = 2.34 mm vs 0.33 mm statistical → ~87% of the limit.
 *    Drive `registrationTerm` toward zero rather than inflating the threshold to cover it.
 * [paper] Lague, Brodu & Leroux 2013 §3.3, §5; James, Robson & Smith 2017.
 */
export type DetectionLimit =
  | { readonly kind: 'scalar'; readonly lod95: Quantity; readonly registrationTerm: Quantity }
  | { readonly kind: 'field';  readonly lod95: Field;    readonly registrationTerm: Field };

/**
 * Minimal detectable deformation, computable at DESIGN time from capture geometry alone —
 * no pilot data, no history. |∇₀| = σ·√(λ₀ / (cᵀ·Q_r̂·c)), λ₀ = 17.075 for q=1, α=0.1%,
 * power γ=80%. [paper] Velsink 2015 §4.3, doi 10.1007/s00190-015-0835-z.
 * This is what lets the app say "at your capture consistency, this question needs about six
 * weeks" before the second capture exists — honest, and the best retention mechanic available.
 */
export declare function minimalDetectableDeformation(
  spec: MeasurandSpec,
  geometry: CaptureGeometry,
  design: { readonly alpha: number; readonly power: number },
): MeasureResult<Quantity>;
```

### 1.8 Series, verdicts, and the claim gate

```ts
export interface Series {
  readonly id: SeriesId;
  /** The composite key. Not `MetricId`. */
  readonly target: TargetUid;
  readonly measurand: MeasurandVersionId;
  readonly protocol: ProtocolVersionId;
  readonly points: readonly Quantity[];
  /**
   * Declared discontinuities. A series is never silently continued across one.
   * Kinds: 'device' | 'os' | 'app' | 'weights' | 'lens' | 'photometric-tier'
   *      | 'measurand-version' | 'reference-patch-changepoint' | 'protocol-recompile'
   */
  readonly breaks: readonly SeriesBreak[];
}

export interface SeriesBreak {
  readonly at: EpochMs;
  readonly kind: SeriesBreakKind;
  readonly evidence: string;
  /** A bridge study links the segments; absent means the segments are NOT comparable. */
  readonly bridge?: BridgeStudyRef;
}

/** Five-valued. 'no detectable change' and 'insufficient data' must be visibly different
 *  states in the UI; conflating them is the most likely source of user distrust. */
export type Verdict =
  | { readonly kind: 'improving' | 'worsening'; readonly effect: Quantity; readonly interval: Interval }
  | { readonly kind: 'no-detectable-change'; readonly lod: DetectionLimit }
  | { readonly kind: 'insufficient-data'; readonly capturesNeeded: number; readonly earliestAnswerAt: EpochMs }
  | { readonly kind: 'non-conforming-capture'; readonly failed: readonly ActorRequirementId[] };

/**
 * INVARIANT R6 — the gate that does not exist today. No user-facing sentence may be
 * constructed except from an `Assertion`, and an `Assertion` cannot be built from a
 * `Verdict` whose evidence does not license it. This is the metrology persona's hardest
 * criticism made structural: "there is no gate anywhere in this project — no code, no CI
 * check — that compares a user-facing sentence against the uncertainty its own dossier says
 * is available."
 */
export interface Assertion {
  readonly verdict: Verdict;
  /** Statistically detectable. */
  readonly significant: boolean;
  /** Perceptible — Weber/JND. Separate threshold, separate instruction, and the headline
   *  is gated on THIS one with the statistical one available underneath. Reporting a
   *  statistically detectable but imperceptible change is trust-destroying. */
  readonly perceptible: boolean;
  /** Communicable without being misread — the third threshold, with its own literature.
   *  Kale/Kay/Hullman 2020 found adding means to uncertainty visualisations biases users;
   *  the current readout leads with a point estimate, which is exactly that pattern. */
  readonly encoding: 'interval' | 'quantile-dotplot' | 'fan' | 'hop' | 'no-number';
  readonly uncertaintyProvenance: Uncertainty['provenance'];
}

export declare function assert_(v: Verdict, e: EvidenceBundle): MeasureResult<Assertion>;
export declare function render(a: Assertion, locale: string): string;   // the ONLY copy source
```

`assert_` refuses when `uncertaintyProvenance === 'absent'`, when the baseline is a single point
(*no trend claim from a baseline of one* — independently derived by the biostatistics thread and
by single-case experimental design, `../expansion/MISSING_CATEGORIES_AND_SATURATION.md` §5.4), and
when a `SeriesBreak` without a bridge lies inside the comparison window.

### 1.9 What this says about the code that exists

| File | Finding | Change |
|---|---|---|
| `src/domain/types.ts:7-21` | `MetricId` flat 13-string enum, display-coupled | Re-key to `MeasurandVersionId`. Renaming must never break history. |
| `src/domain/types.ts:26` | `Unit = 'cm'\|'percent'\|'count'\|'index'\|'ratio'` | Replace with `Ucum`. Delete `'index'`; every `'index'` metric is an undeclared measurand (`rednessIndex`, `inflammationIndex`, `textureUniformity`). |
| `src/domain/types.ts:75` | `values: Partial<Record<MetricId, number>>` | Key by `(TargetUid, MeasurandVersionId)`; value is `Quantity`. |
| `src/domain/types.ts:76-79` | `confidence: number`, `lightDelta: number` and nothing else | Replace with `CaptureProvenance`. Add the four instrument-identity fields *now, before there is history to migrate*. |
| `src/analysis/body.ts:25` | `DEFAULT_BANDS` as fractions of subject height in pixels | Undeclared measurand. Diurnal stature loss of 17.9 mm on a 1,750 mm subject migrates the waist band ~17 mm along the torso between morning and evening — a real circumference change injected purely by time of day. Freeze the measurand against a named protocol or record `standard: 'in-house'` honestly. |
| `src/analysis/body.ts:164` | `calibrationFrom(measuredWidthPx, knownCm)` | A single uncertificated one-time user action is the whole calibration hierarchy. `ScaleSpec.persisted` must be `true` and the traceability statement in §6.10 must ship with it. |
| `src/domain/metrics.ts` | `calfWaistIndex`, `shoulderWaistIndex` as bare `'ratio'` | Ratios of correlated measurements; naive propagation over-states precision unless covariance is carried. Also compositional (Aitchison) and allometric — "normalise by height" is usually the wrong normalisation. |
| `src/domain/readout.ts:59-61` | `"${label} is ${direction} ${x} a week over the last three weeks."` | Asserted from a 21-day OLS slope with t ≈ 1.14, p ≈ 0.27. Must route through `Assertion`. |
| `src/domain/readout.ts:65-72` | `"On this slope you reach X in about N weeks."` | Point-estimate projection — the specific pattern the risk-communication literature identifies as biasing. Delete or range-ify. |
| `src/domain/series.ts:33` | `deltaVsPrevious()` | Keep as debug; never render as a claim. At any plausible σ a single day-over-day difference is entirely noise. |
| `src/goals/lexicon.ts` | `acne` → `{lesionCount, rednessIndex, pihCoverage}` | Cannot express clarification C2 ("size, colour, or how many?"). Returns all three rather than asking. See §2.5. |

---

## 2. The measurement instruction set

### 2.1 The kernel

Seven operations from which the rest derive. **Two are identity, two are uncertainty, one is
measurement.** That ratio is the finding, and it is why a "measurement compiler" that only knows
measurement verbs cannot produce a longitudinal number.

```ts
declare function declare_  (q: Question, cat: Catalogue):        MeasureResult<MeasurandSpec>;
declare function anchor    (r: Region, f: Frame, d: DatumSpec):  MeasureResult<Target<AnchorableClass>>;
declare function reacquire (t: Target, f: Frame):                MeasureResult<Region>;
declare function canonical <X extends Measurable>(x: X, c: CanonicalisationSpec): MeasureResult<X>;
declare function measure   <K extends MeasureKind>(x: Measurable, k: K): MeasureResult<MeasureOut<K>>;
declare function qualify   (raw: RawValue, p: Protocol, h: History): MeasureResult<Quantity>;
declare function compare   (s: Series, b: Baseline):             MeasureResult<Verdict>;
```

### 2.2 The instruction set, typed

43 instructions in six groups. Group 3 (14 verbs) is closed and in-repo; everything else is
addressing, canonicalisation, qualification and comparison.

#### Group 0 — DECLARE (3). Turn a question into a measurand and freeze it.

```ts
interface Declare {
  defineMeasurand(q: Question, cat: Catalogue): MeasureResult<MeasurandSpec>;
  bindProtocol(m: MeasurandSpec, d: DeviceProfile, ability: AbilityProfile): MeasureResult<Protocol>;
  freeze(p: Protocol): ProtocolVersionId;
}
```

`freeze` is the most important instruction in the set and appears in no seed list. **A plan is
compiled once and replayed thereafter, never recompiled.** A compiler that re-reads the question
each session produces a time series whose variance includes compiler variance — and plan
instability is *the only error term unique to this layer, and entirely self-inflicted*
(`../capabilities/compiler/MEASUREMENT_COMPILER.md` §5). Changing the plan mints a new series
linked by a declared bridge; it never silently continues the old one.

`bindProtocol` takes an `AbilityProfile` as well as a `DeviceProfile`. Precise camera aiming is a
motor and visual skill; a protocol that assumes it excludes users with tremor, low vision, limited
range of motion, or one usable hand. The atlas is a **reachability-and-ability** atlas
(`../expansion/MISSING_CATEGORIES_AND_SATURATION.md` §5.8).

#### Group 1 — ADDRESS (8). Establish and re-establish what is being measured.

```ts
interface Address {
  locate(f: Frame, hint: Phrase | Tap | Prior): MeasureResult<Region | PointSet>;
  segment(f: Frame, seed: Seed, params: SegmentParams): MeasureResult<Region>;
  landmark(x: Frame | Surface, scheme: LandmarkScheme): MeasureResult<PointSet>;
  semilandmark(c: Curve | Surface, anchors: PointSet,
               slide: 'bending-energy' | 'procrustes-distance'): MeasureResult<PointSet>;
  relate(children: readonly Region[], parent: Region): MeasureResult<readonly Parented[]>;
  partition(r: Region, scheme: ZoneScheme): MeasureResult<readonly Region[]>;
  anchor(r: Region, f: Frame, d: DatumSpec): MeasureResult<Target<AnchorableClass>>;
  reacquire(t: Target<AnchorableClass>, f: Frame): MeasureResult<Region>;   // may return Lost
}
```

`locate` answers *"where is a forearm patch"*. `reacquire` answers *"where is **the** patch, the
one from March"*. Only the second supports the flagship example, and only the second has an error
term that partially cancels across sessions because the same template is transferred each time
(ALPACA's landmark-transfer structure). `Lost` is a first-class outcome: refusing to measure beats
measuring the wrong patch. Registration is worth ~20×: hair-to-hair registered trichoscopy counting
is 0.4% error against 9% for naive re-photography `[paper]`.

`locate`'s `Tap` variant is not a fallback — it is the preferred disambiguation. *"Track this exact
patch of my left forearm"* is best resolved by tapping the patch, which is strictly cheaper and
more reliable than any parse (`../expansion/QUESTION_SPACE_STRESS_TEST.md` §7).

#### Group 2 — CANONICALISE (6). Remove everything that is not the body.

```ts
interface Canonicalise {
  datum(features: readonly FeatureRef[], dof: DofSpec): MeasureResult<Datum>;
  align<X extends Measurable>(x: X, d: Datum,
    t: 'rigid' | 'similarity' | 'procrustes' | 'icp' | 'deformable',
    stableSubset: readonly FeatureRef[]): MeasureResult<X>;   // stableSubset is REQUIRED
  scaleFrom(src: ScaleSource): MeasureResult<ScaleSpec>;
  normaliseAppearance(f: Frame, ref: ReferencePatchReading): MeasureResult<Frame>;
  reparameterise(c: Curve, basis: 'arclength' | 'srvf'): MeasureResult<Curve>;
  section(s: Surface | Silhouette, p: PlaneSpec): MeasureResult<Curve>;
}
```

`section` is absent from every seed list and is how circumferences are actually defined. "Waist
circumference" is *a plane specification plus a curve length*, and the plane specification carries
far more longitudinal variance than the length measurement does. Making the plane an explicit,
frozen argument is most of the repeatability win.

`normaliseAppearance` **budgets two-thirds, not elimination.** A linear in-frame CCM removes
61–74% of photometric nuisance, agreed by two independent domains (skin n=965; chemistry).
Residual after a global in-frame CCM on faces is ΔE00 3.46–4.14; region-specific (co-located)
CCM gets to 2.23–2.68, against a ΔE<2 clinical acceptability line `[paper] arXiv:2512.21988v4`.
Promise a floor, never absolute colorimetry.

`reparameterise('srvf')` exists because amplitude/phase separation is the correct formalism for a
problem this product hits constantly: when a jawline contour changes, part of the change is the
contour's shape and part is where along the contour sampling started. Procrustes cannot separate
those; SRVF can.

#### Group 3 — MEASURE (14). The closed set. **Not a seam** (§3.1).

```ts
type MeasureKind =
  | { op: 'EXTENT';       kind: 'euclidean'|'geodesic'|'feret_max'|'feret_min'|'caliper'|'arclength'|'axis'|'inscribed_radius' }
  | { op: 'AREA';         kind: 'pixel'|'filled'|'convex'|'bbox'|'surface'|'projected' }
  | { op: 'VOLUME';       kind: 'mesh'|'voxel'|'convex'|'bbox'|'ellipsoid' }
  | { op: 'ANGLE';        kind: 'three_point'|'to_datum'|'dihedral'|'joint_coordinate_system' }
  | { op: 'CURVATURE';    kind: 'mean'|'gaussian'|'principal'|'profile'|'tortuosity' }
  | { op: 'MOMENT';       kind: 'centroid'|'inertia_tensor'|'eigvals'|'hu'|'zernike'|'spharm'|'efd'; order?: number }
  | { op: 'DISTRIBUTION'; kind: 'mean'|'median'|'pctile'|'iqr'|'sd'|'mad'|'skew'|'kurtosis'|'entropy'|'uniformity'|'energy'; p?: number }
  | { op: 'COOCCURRENCE'; family: 'glcm'|'glrlm'|'glszm'|'gldzm'|'ngtdm'|'ngldm'|'lbp'; feature: string; scale: number; direction: number; bins: number }
  | { op: 'COLOUR';       kind: 'lab'|'ita'|'erythema'|'melanin'|'deltaE00'|'chroma'|'hue_angle'; reference: ReferenceSpec }
  | { op: 'COUNT';        predicate: RegionPredicate }
  | { op: 'TOPOLOGY';     kind: 'euler'|'skeleton_length'|'branches'|'endpoints'|'trunks' }
  | { op: 'SPATIAL_AUTOCORR'; kind: 'morans_i'|'gearys_c'|'radial_cv'|'frac_at_d' }
  | { op: 'SYMMETRY';     kind: 'procrustes_object'|'procrustes_matching'|'plane_reflection_rms'|'paired_difference' }
  | { op: 'FIELD';        kind: 'signed_distance'|'m3c2'|'dic_displacement'|'strain'|'dod' };

type MeasureOut<K> = K extends { op: 'FIELD' } ? Field : Quantity;
```

Three notes that carry weight.

- **`FIELD` is the instruction the seed list most conspicuously lacks, and it is the architecture.**
  Four unrelated fields independently concluded that segmenting twice and subtracting is the wrong
  operation: neuroimaging's boundary shift integral, geomorphology's M3C2, astronomy's optimal
  image subtraction, experimental mechanics' DIC. `EXTENT`/`AREA`/`VOLUME` on the difference are
  *reductions of a Field*, not independent operations.
- **`COLOUR` takes a `reference` argument and has no absolute mode.** Absolute L\*a\*b\* is not a
  usable measurand on a phone. Consumer-smartphone vs DSLR facial-skin ΔE00 is 10.63 (SD 2.85)
  across 965 subjects and *no device pair achieved ΔE<2* `[paper]`. The reference is either a
  co-located physical patch or adjacent unaffected tissue.
- **`DISTRIBUTION` over any `Field` is the deliberate generalisation that kills a whole family of
  would-be bespoke metrics.** Redness statistics, curvature statistics, displacement statistics
  and thickness statistics are one operation. `COOCCURRENCE` similarly: GLCM/GLRLM/GLSZM/GLDZM/
  NGTDM/NGLDM is one operation with a family parameter and a quantisation parameter.

Feature de-duplication is a catalogue *policy*, not a nicety. PyRadiomics deprecates features that
are mathematically identical to others and disables correlated ones by default. A dashboard showing
six correlated views of one underlying change reads as six pieces of converging evidence and is
one. `rednessIndex` / `inflammationIndex` / `lesionCount` need a correlation audit before they
appear on one screen.

#### Group 4 — QUALIFY (7). Attach the truth about how well we know it.

```ts
interface Qualify {
  quality(f: Frame): readonly QualityScalar[];             // OFIQ-style component-wise, not one score
  admit(f: Frame, p: Protocol): MeasureResult<Frame>;      // → NonConformingCapture(requirementId)
  replicate(spec: CaptureSpec, n: number): MeasureResult<readonly Frame[]>;
  budget(m: MeasurandSpec, reps: readonly Frame[], h: History): MeasureResult<Uncertainty>;
  attachU(raw: number, u: Uncertainty, prov: CaptureProvenance, m: MeasurandVersionId): Quantity;
  detectionLimit(m: MeasurandSpec, u: Uncertainty): MeasureResult<DetectionLimit>;
  propagate(inputs: readonly Quantity[], model: PropagationModel, cov: CovarianceMatrix): MeasureResult<Quantity>;
}
```

`quality` returns components, not a scalar. ISO/IEC 29794-5's load-bearing contract is that a
quality score is only meaningful if it is **predictive of downstream performance** — for us,
predictive of *measurement repeatability*, not image prettiness. Four independent fields converged
on component-wise pre-capture gating (biometrics standards, classical signal processing,
document-capture SDK UX, and accessibility HCI). Build it early; it is upstream of everything.

`admit` should also carry a **variance-ratio F-test between any two captures being compared, and
refuse the comparison if rejected** — ~20 lines. Geodesy stops the whole analysis at this step and
the product currently has no equivalent (`../expansion/gapfill/DEFORMATION_ANALYSIS_AND_CITATION_CHAINS.md`).

`propagate` takes an explicit covariance matrix, not optional. This is why `Unit='ratio'` is
dangerous today.

#### Group 5 — COMPARE (6). Turn a series into an answer.

```ts
interface Compare {
  series(t: TargetUid, m: MeasurandVersionId): MeasureResult<Series>;
  delta(s: Series, baseline: Baseline, window: Window): MeasureResult<Quantity>;
  trend(s: Series, model: 'theil-sen' | 'state-space' | 'mixed' | 'cosinor'): MeasureResult<Slope>;
  decide(d: Quantity, lod: DetectionLimit): MeasureResult<Verdict>;
  reference(q: Quantity, against: Population | SelfBaseline): MeasureResult<ZScore | Centile>;
  perceptible(d: Quantity, jnd: JustNoticeableDifference): boolean;
  /** Subset-hypothesis test over a curated library of C-matrices ('waist only', 'waist+hip
   *  together', 'whole torso scale'). Velsink proves per-coordinate and per-point data snooping
   *  is NOT the uniformly most powerful test whenever more than one site moved — our normal
   *  case. Also a better readout, not just better statistics. */
  congruency(s: readonly Series[], hypothesis: CMatrix): MeasureResult<Verdict>;
}
```

`trend`'s `'cosinor'` model exists because the MESOR is the rhythm-adjusted mean, which is the
correct thing to trend when the raw value oscillates. Trending raw morning-vs-evening measurements
trends the acrophase, not the level.

### 2.3 Typed absence

```ts
export type MeasureResult<T> =
  | { readonly ok: true;  readonly value: T }
  | { readonly ok: false; readonly refusal: Refusal };
```

`Refusal` is specified in §4.

### 2.4 Compilation demonstration

35 questions were compiled in `../expansion/MEASUREMENT_PRIMITIVE_ALGEBRA.md` §6 (12 ✓, 17 ◐,
6 ✗). Below is the subset that exercises the *types*, including every failure mode. `CANON` =
`normaliseAppearance ∘ align ∘ scaleFrom`. Corpus ids in brackets are from
`../expansion/QUESTION_SPACE_STRESS_TEST.md` §3.

| Question | `stat` | Program | Verdict |
|---|---|---|---|
| **"Track this exact patch of my left forearm"** `[Z01]` | `PER` | `locate(Tap) → anchor → [each session] reacquire → CANON → measure(FIELD:dic_displacement) + measure(COLOUR:deltaE00, ref=adjacent) → measure(DISTRIBUTION:mean) → decide` | **✓ cleanest compile in the set.** No anatomy model, no mesh, no landmarks, no depth. The natural speckle field of pores/freckles/lines does the work. |
| "Is my left calf bigger than my right?" `[O05 geometry]` | `GLB` | `landmark → datum(mirror) → section(both, mirrored plane) → measure(EXTENT:arclength) → measure(SYMMETRY:paired_difference)` | **✓** Within-frame; cancels illuminant, focal length, distance, pose, time-of-day, hydration, device simultaneously and exactly. Near-zero session variance. |
| "Am I less bloated in the evening?" `[W06]` | `EPH` | same-day paired: `section(abdominal) → measure(AREA:projected) → delta(paired-within-day)` | **✓** Fastest time-to-first-answer in the product; uses no new technology. Note `EPH` forbids cross-day registration by type. |
| "Are my knuckles more swollen than last month?" `[O03]` | `REC` | `landmark(hand) → datum(3rd metacarpal axis) → section(per-MCP) → EXTENT(arclength) → SYMMETRY(paired vs contralateral) → decide` | **✓ if unilateral.** The compiler must ask; if both hands are affected the pairing silently fails. `Target.contralateral` makes the question askable. |
| "Is my bruise healing?" `[I06]` | `MIG` | `partition(region) → measure(AREA) + measure(COLOUR:hue_angle) → trend` | **✓ only at region level.** `MIG` blocks `anchor()` at the type level, which is correct: the bruise migrates. Hue trajectory (red→purple→green→yellow) is an ordered path and a good measurand. |
| "Is my hair thinning on the crown?" `[H02]` | `DIS` | `partition(vertex zone) → measure(DISTRIBUTION: scalp-visible fraction) + COOCCURRENCE(lbp) → decide` | **◐** `DIS` forbids individual-hair matching. Also `reach='H'`: no validated solo self-capture protocol for the vertex exists anywhere in the clinical, commercial or academic literature. Ship frontal hairline / part width first. |
| "Is my jawline more defined?" `[A02]` | `GLB` | `landmark → datum(**excluding jaw**) → section(sagittal+oblique) → CURVATURE(profile at gonion) → decide` | **◐** Compiles *only* with a non-jaw datum. Invariant R3 rejects the naive version at compile time. |
| "Is my waist smaller than in January?" `[W07]` | `GLB` | `section(waist plane, frozen) → EXTENT(arclength) → delta(baseline=Jan) → detectionLimit → decide` | **◐** Postural/respiratory state alone moves waist girth 32 ± 5 mm `[paper]` — 6× the best published scanner TEM. Requires breath-phase and time-of-day as `ConditionSpec`, not as advice. |
| "Has my tan faded?" `[—]` | `GLB` | `anchor(patch) → COLOUR(ita, reference=?)` | **◐→✗ without a physical reference.** `MeasureKind.COLOUR` has no absolute mode, so this fails to type-check rather than returning a plausible wrong number. The fix is an object, not an algorithm. |
| "Are my teeth whiter?" `[E01]` | `PER` | `anchor(central incisor) → reacquire → COLOUR(lab, reference=shade tab)` | **◐→✗** Same, worse: enamel is translucent and specular. Perceptibility threshold ΔE00 ≈1.8; our post-CCM floor on faces is 2.2–4.1. |
| **"Are my lips thinner than 5 years ago?"** `[A13 retrospective]` | — | — | **✗ `NoBaselineInProtocol`.** Old photos have no `DatumSpec`, no `ScaleSpec`, no `CaptureProvenance`. Returns the date from which an answer *will* become possible. |
| **"Am I gaining muscle or just fat?"** `[F07/W01]` | — | — | **✗ `NotOpticallyObservable`.** Surface-only system. DXA's own precision error is CV 1.17% with an LSC of ≈2.29 kg fat mass. Refuse, name the instrument. |
| **"Is my scoliosis curve worse?"** `[P03]` | — | — | **✗ `NotOpticallyObservable` + `RegulatoryGated`.** Cobb angle is radiographic. Surface topography correlates but is a *different measurand*; claiming otherwise is a clinical and regulatory error. |
| **"Do I look tired today?"** `[N01]` | `EPH` | — | **✗ `BelowDetectionLimit`.** One night of *total* sleep deprivation produced no significant change in objective facial measures; only human raters could detect it `[paper, PMID 31006920]`. The measurand is a percept. |
| **"Just tell me if anything about me is changing"** `[Z07]` | — | — | **✗ `UnboundedComparison`.** Unbounded multiple comparisons across every ROI × metric. Guaranteed false positives. No family-wise error control exists anywhere in a self-tracking product. |
| **"Am I bigger than the guy in this photo?"** `[M10]` | — | — | **✗ `ExternalReferent`.** Requires scale on a stranger's image, and the referent is other people. Refuse and reframe to a within-person question. |
| "Did switching cleanser cause this?" `[M05]` | `REC` | → `ExperimentDesign`, not a measurement | **✗ as a measurement, ✓ as an experiment.** Compiles to a multiple-baseline-across-body-sites design: no washout, no control person, no randomisation the user must comply with — just staggered introduction across comparable sites. This is the correct compile target for the causal cluster. |
| "Is my kid growing normally?" `[K01]` | `GLB` | — | **✗ `SafetyGated` + `BelowDetectionLimit`.** Growth velocity over one month is swamped by stadiometry error; conventional practice needs ≥6 months. Also the highest `safe` risk in the corpus (imaging a child). |

### 2.5 What the failures have in common

Five clusters, and they are not random.

1. **Internal structure** (body composition, Cobb angle, inter-recti distance, TEWL, elasticity,
   hydration, fluid compartments). A sensing boundary; no instruction set fixes it. Hard refusal
   with an explanation, never a proxy.
2. **Absolute colour without a physical reference** (tan, teeth, and partially dark spots). The
   illuminant is an unbounded nuisance parameter. The fix is an object, or the subject's own
   stable tissue as the reference — and `MeasureKind.COLOUR` is typed so that omitting it does not
   compile.
3. **No baseline within the protocol** (retrospective questions). Return `InsufficientData` with
   the date from which an answer becomes possible.
4. **Percept-valued measurands** ("do I look tired", "which is my good side", "how old do I look").
   The ISA can compute a composite; it cannot establish that the composite means what the user's
   word means. That is COSMIN content validity and it needs human rating studies, not code. It is
   the honest boundary of the whole product.
5. **The quiet one, running through most of the ◐ rows: the dominant error term is almost always a
   *condition* — breath phase, loading state, head pitch, hydration, lighting direction, hairstyle
   — not the algorithm.** That is Principle 1 stated empirically, and it says engineering effort
   belongs in `admit` / `replicate` / capture guidance far more than in better measurement code.

**The clarification slots.** 31.4% of questions cannot compile without asking something, and the
ambiguity collapses onto five questions (C1 comparison frame, C2 metric family, C3 state gating,
C4 descriptive-vs-causal, C5 health-vs-appearance). `DefinitionAmbiguous` is therefore *typed by
which slot is missing*, so the app asks one specific question instead of "can you be more
specific?". `src/goals/lexicon.ts` cannot express C2 today — it returns all three skin metrics
rather than asking which one the user means.

---

## 3. Adapter interfaces

### 3.1 Where the seams actually are

The brief proposes thirteen adapters. Four of them are wrong seams, and the corpus says why. The
governing distinction is **which components leak their assumptions into the measurand**:

| Proposed | Ruling | Evidence |
|---|---|---|
| `CapturePlanner` | **Keep, widen.** Its output is a QIBA-style set of Actor Requirements plus a detection-limit forecast, not a pose list. | QIBA Profiles model the *user* as an Actor with Requirements; that reframing turns "your capture was bad" into "requirement R3 was not met", which is the difference between a scolding and a diagnosis. |
| `Segmenter` | **Keep, but it is NOT hot-swappable.** Pinned, hashed, and inside the measurand's identity closure. Swapping it is a measurand change requiring a bridge study. | Three independent reinventions (CellProfiler 20+ yrs, QuPath, PlantCV): the measurement algebra generalised; segmentation never did. Plus: MediaPipe SelfieMulticlass outputs 256×256 — on a 1080-wide capture a one-output-pixel boundary flip is several millimetres of apparent limb width, comparable to the entire effect being detected. Mask resolution *is* longitudinal sensitivity. |
| `RegionGrounder` | **Keep, rename `Grounder`, and demote to first-session-only.** | VLM pointing scores 39.0 steerable vs human 86.3 (PointBench); a grounder in the per-session path makes the addressed region wander even when the body does not. Topology addressing converts a drifting error into a stationary one. |
| `RegionTracker` | **Split and rename `Reacquirer`, dispatched by `StationarityClass`.** | `locate` and `reacquire` have different error structures; only `reacquire` cancels systematic landmarking error across sessions. And "tracking" a `DIS` or `MIG` target is a category error the type system should catch. |
| `DepthEstimator` | **REJECT from the core. Replace with `ReliefEstimator` (2.5D) and demote metric depth to a `ScaleSource`.** | 87.2% of questions are answerable in 2D, 1.7% need true 3D, and the underserved tier is 2.5D at 11% — wrinkle depth, atrophic scar relief, plaque scaling, pore texture — which needs surface normals, not a mesh, and has no taxonomy entry at all. None of the ten catalogued depth models has repeatability data or was evaluated at 40 cm on human skin. |
| `CorrespondenceModel` | **REJECT as a standalone seam. Absorbed by `Reacquirer` + a new `ChangeFieldEstimator`.** | Four fields independently concluded that the correct output of a change measurement is a signed change map with a co-registered per-location detection limit — not two scalars subtracted. A "correspondence model" that hands back correspondences and stops is the wrong abstraction. |
| `PoseEstimator` | **Keep, demote to an `admit` input and a `ConditionReading` source.** | Markerless-vs-marker validation consistently shows sagittal angles agree while frontal/transverse and depth-along-camera-axis disagree badly — which is structurally what "rib flare" and torso asymmetry are. A monocular limitation, not a data gap. Pose is a gate, not a measurement path. |
| `BodyModel` / `FaceModel` | **REJECT both. Replace with one `AddressSpace`.** | (a) Direct silhouette regression beats mesh-then-measure by 21–76 mm on BodyM — reconstructing 3D in order to measure it is *actively worse*. (b) SMPL/SMPL-X/MANO/FLAME are non-commercial and the restriction propagates to downstream checkpoints; Epic acquired Meshcapade, closed April 2026. (c) GHUM's own model card excludes applications requiring metric-accurate depth. What we actually need from a "body model" is a **stable, dense, named address space** — the defensible artefact per synthesis §3.6 — not a mesh. |
| `Geometry` | **REJECT as an adapter.** This is the closed measurement kernel: in-repo, pinned, deterministic, vendor-free. | A vendor-swappable measurement kernel means unreproducible history. IBSI took an international consortium ~a decade to make definitions that *look* trivial produce the same number in two implementations; scikit-image ships `perimeter` and `perimeter_crofton` because they disagree. Pin definitions, not names. |
| `SkinAnalyzer` | **REJECT. Decompose into `PhotometricReferencer` (canonicalisation, swappable) + `MeasureKind.COLOUR` (kernel, frozen).** | The name conflates a device-assumption-leaking canonicalisation step with a measurement that must be frozen. Keeping them fused guarantees that a colour-pipeline improvement silently rewrites history. |
| `SignalEstimator` | **Keep as a pure versioned module, not a vendor seam.** | The statistics are not the bottleneck and never will be — the methods are mature, free and small; the npm ecosystem around them is a kill list of abandoned, mis-licensed and supply-chain-suspect packages. Write ~120 lines in-repo. |
| `MeasurementCompiler` | **Keep, but it is a BUILD-TIME component that happens to run at runtime once.** The runtime seam is `ProtocolStore.replay()`. | Compiler dossier §5: every session in which the compiler re-runs is a session in which the measurement definition can change. |
| — | **ADD `PhotometricReferencer`, `ChangeFieldEstimator`, `AddressSpace`, `ProvenanceMonitor`, `QualityGate`, `RefusalPolicy`.** | Five of these are the corpus's strongest convergences with no home in the proposed list. |

**The one-line rule that generates the whole table:** *anything that can change the value of an
existing series is inside measurand identity and is pinned; anything that only changes which
target we address, or how a capture is judged admissible, is a true seam.*

### 3.2 The adapter contracts

```ts
export type AdapterRole =
  | 'capture-planner' | 'quality-gate' | 'grounder' | 'segmenter' | 'reacquirer'
  | 'address-space' | 'photometric-referencer' | 'relief-estimator'
  | 'change-field-estimator' | 'pose-estimator' | 'protocol-store' | 'refusal-policy';

/**
 * Every adapter declares its identity, licence and egress posture. The licence fields are
 * separate for code and weights because a permissive repo shipping research-only weights is
 * the single most common trap in this domain — five independent instances in the corpus.
 * `networkAudited` is separate from `declaresNoEgress` because "on-device ML SDK" ≠
 * egress-free: model downloads, telemetry and licence checks happen below the JS guard.
 */
export interface AdapterDescriptor {
  readonly role: AdapterRole;
  readonly name: string;
  readonly version: string;
  readonly artefactHash: ArtefactHash;
  readonly codeLicence: string;
  readonly weightsLicence: string | 'no-weights';
  readonly declaresNoEgress: boolean;
  readonly networkAudited: false | { readonly at: EpochMs; readonly method: 'packet-capture' };
  /** True if swapping this adapter invalidates existing series. Almost always true. */
  readonly insideMeasurandIdentity: boolean;
  /** Modality this adapter requires. Interface-level FTO constraint, see §3.5. */
  readonly modality: 'rgb-ambient' | 'rgb-flash-pair' | 'cross-polarised' | 'ir' | 'uv' | 'depth';
}

// ── True seams ───────────────────────────────────────────────────────────────

export interface CapturePlanner {
  readonly descriptor: AdapterDescriptor;
  /** QIBA Actors and Requirements, plus the honest forecast of when an answer arrives. */
  plan(p: Protocol, device: DeviceProfile, ability: AbilityProfile, history: History):
    MeasureResult<{
      readonly requirements: readonly ActorRequirement[];
      readonly poses: readonly PoseSpec[];
      /** Same-session duplicates. A Type A uncertainty estimate with no model, no priors, no
       *  literature — replacing the entire error-modelling programme for ~15 extra seconds.
       *  Front-load daily for days 1–7 then decay: daily reaches significance 32 calendar days
       *  sooner than weekly (38 vs 70), inside the steepest part of the attrition curve. */
      readonly replicates: { readonly withinSession: number; readonly acrossDaysEvery: number };
      readonly forecast: { readonly earliestAnswerAt: EpochMs; readonly assumingCadence: string };
    }>;
}

export interface QualityGate {
  readonly descriptor: AdapterDescriptor;
  /** Component-wise, pre-capture, real-time. ISO/IEC 29794-5 component list; OFIQ (MIT) as
   *  the reference implementation to imitate. */
  assess(f: Frame): readonly QualityScalar[];
  admit(f: Frame, p: Protocol): MeasureResult<Frame>;
  /** The acceptance criterion for the gate itself: quality must predict measurement
   *  REPEATABILITY, not image prettiness. A gate that has not been validated this way
   *  returns `validated: false` and its refusals are advisory only. */
  readonly validatedAgainstRepeatability: boolean;
}

export interface Grounder {
  readonly descriptor: AdapterDescriptor;
  /** First session only. Tap is preferred; phrase is the fallback, not the other way round. */
  ground(f: Frame, hint: Tap | Phrase, space: AddressSpace): MeasureResult<Region>;
}

export interface Reacquirer<K extends AnchorableClass = AnchorableClass> {
  readonly descriptor: AdapterDescriptor;
  readonly strategy: 'constellation' | 'address-space' | 'landmark-parametric' | 'dic-patch';
  /** `Lost` is the expected outcome under pose/lighting change and must be cheap to return.
   *  Honest ceiling: best zero-shot semantic correspondence is PCK@0.10 = 65.4 on SPair-71k,
   *  which on a cropped forearm tolerates ~3 cm — larger than most things we measure.
   *  ../capabilities/segmentation/SEGMENTATION_AND_CORRESPONDENCE.md §5. */
  reacquire(t: Target<K>, f: Frame, prior: Region): MeasureResult<{
    readonly region: Region;
    readonly displacement: Quantity;      // how far it moved since last session, with u
    readonly residualAfterStableSubset: Quantity;
  }>;
}

export interface AddressSpace {
  readonly descriptor: AdapterDescriptor;
  /** A canonical, dense, named, cross-session-stable topology with a phrase→address catalogue.
   *  This — not a mesh — is the defensible artefact (synthesis §3.6). */
  address(f: Frame, p: PointLike): MeasureResult<SurfaceAddress>;
  locate(a: SurfaceAddress, f: Frame): MeasureResult<PointLike>;
  /**
   * REQUIRED. Any measurement stated as a UV-space distance or area must carry the local
   * per-texel physical-scale factor, recomputed per session pose — otherwise the "stable
   * coordinate system" quietly produces a pose-dependent bias in exactly the measurements it
   * was meant to stabilise. ../expansion/personas/graphics.md §1.2.
   */
  distortionJacobian(a: SurfaceAddress, pose: PoseEstimate): MeasureResult<number>;
  readonly vocabulary: 'uberon';   // not SNOMED: fees apply specifically to web applications
}

export interface PhotometricReferencer {
  readonly descriptor: AdapterDescriptor;
  /**
   * Contract, from ../expansion/gapfill/ISP_RADIOMETRIC_PROVENANCE.md:
   *  - the reference must be CO-LOCATED with the ROI and luminance-matched. Apple ISP patents
   *    (US 9105078) specify spatially varying tone-curve LUTs and CCMs at ~128 px grid spacing;
   *    a card in the frame corner is theatre.
   *  - the reference must NEVER be skin, sclera-as-white-point, teeth, or an intra-face ratio.
   *  - fit the transform per (user × device × physical patch) from the user's own history,
   *    not as a factory constant: the anemia literature shows ~2.6× error reduction from
   *    exactly this, and a longitudinal product gets it by construction.
   *  - difference the change, not two absolutes: map session N's patches onto session N-1's,
   *    apply to the ROI, report the residual.
   */
  normalise(f: Frame, patch: ReferencePatchReading, history: readonly ReferencePatchReading[]):
    MeasureResult<{ readonly frame: Frame; readonly residualDeltaE00: Quantity }>;
}

export interface ChangeFieldEstimator {
  readonly descriptor: AdapterDescriptor;
  readonly method: 'm3c2' | 'boundary-shift-integral' | 'dic' | 'dod' | 'optimal-subtraction';
  /** Returns the signed change map AND the co-registered detection-limit map. Never one
   *  without the other; a change map with a uniform threshold is the failure James et al.
   *  document in both directions on a single dataset. */
  estimate(a: Frame | Surface, b: Frame | Surface, reg: RegistrationResult):
    MeasureResult<{ readonly change: Field; readonly lod: DetectionLimit }>;
}

export interface ReliefEstimator {
  readonly descriptor: AdapterDescriptor;
  /** 2.5D only: surface normals, not a mesh. The phone screen as a programmable area light
   *  (~2 s of user time, no accessory) is the intended default. Carries an FTO caveat: a
   *  screen-flash pair moves us from single-modality toward "differ in illumination", which
   *  wakes dormant claims (§3.5). */
  normals(frames: readonly Frame[], illum: IlluminationSpec): MeasureResult<Field<readonly [number, number, number]>>;
}

export interface ProvenanceMonitor {
  readonly descriptor: AdapterDescriptor;
  /** Changepoint-detect on the reference-patch series and on the four instrument-identity
   *  fields. Emits SeriesBreak, which suppresses cross-break claims until a bridge exists.
   *  This is the only defence found against silent OS-update photometric drift and no
   *  published work does it. */
  scan(series: Series, refPatches: readonly ReferencePatchReading[]): readonly SeriesBreak[];
}

// ── Not seams: pinned, in-repo, versioned ────────────────────────────────────

export interface Kernel {                       // Group 3. Deterministic. No vendor.
  measure<K extends MeasureKind>(x: Measurable, k: K, scale: ScaleSpec): MeasureResult<MeasureOut<K>>;
  readonly definitionsHash: ArtefactHash;       // pin definitions, not names
}

export interface SeriesInference {              // Group 5. Pure. ~120 lines. In-repo.
  trend(s: Series, model: TrendModel): MeasureResult<Slope>;
  decide(d: Quantity, lod: DetectionLimit): MeasureResult<Verdict>;
  readonly version: string;
}

export interface ProtocolStore {                // the runtime face of the compiler
  freeze(p: Protocol): ProtocolVersionId;
  replay(id: ProtocolVersionId): MeasureResult<Protocol>;
  /** Recompiling is a series break requiring explicit user confirmation. It is never implicit. */
  recompile(id: ProtocolVersionId, q: Question): MeasureResult<{ next: ProtocolVersionId; break_: SeriesBreak }>;
}
```

### 3.3 The consensus seam nobody had

One primitive is missing from every proposed adapter and solves a problem the product already
plans to pay for. `replicate` currently produces *k* frames whose scalar SDs get pooled. STAPLE
(Warfield, Zou & Wells 2004, DOI 10.1109/tmi.2004.828354) takes several segmentations of the same
target and jointly estimates the most probable true segmentation *and* a per-source
sensitivity/specificity, with no ground truth. The output is a probabilistic consensus map: pixels
where the repeats disagree are marked uncertain rather than silently averaged.

```ts
export interface ConsensusFuser {
  readonly descriptor: AdapterDescriptor;
  fuse(masks: readonly Region[]): MeasureResult<{ readonly consensus: Region; readonly agreement: Field }>;
}
```

Zero extra capture friction beyond what is already planned, and strictly better than pooling
scalar SDs after the fact — because it also says *where* on the boundary the disagreement is,
which for "track this exact patch" is precisely the information needed to decide whether the patch
moved or the segmentation wobbled. Caveat, and it is real: STAPLE assumes conditional independence
of sources. Three photos thirty seconds apart are not independent, so the performance-level
estimates will be over-confident unless the between-capture correlation is modelled — the same
caveat the corpus already applies to averaging duplicates for `s_w`.

### 3.4 Anti-seams — interfaces this spec forbids

1. **No `unwrapOr`, no `?? 0`, no default value on any `MeasureResult`.** A refusal that can be
   discarded is not a refusal. TypeScript's discriminated union forces narrowing; it cannot force
   non-discarding, so this needs an ESLint rule (`no-unsafe-result-discard`) and a CI gate. Say
   plainly: the type system gets us most of the way and not all of it.
2. **No adapter may write to `Series`.** Only `qualify` produces `Quantity`; only `SeriesInference`
   reads it. This is where circular analysis enters otherwise.
3. **No test-time adaptation, anywhere.** Three ML surveys recommend it and it is contraindicated
   here: a model that adapts toward the user's recent appearance absorbs genuine slow change and
   flattens the reported trend toward zero. Stated once as an invariant (R5), enforced at every
   seam: *the model must never learn from the data whose change it is measuring.* The
   `PhotometricReferencer`'s per-user fit is the deliberate exception and it is fitted on
   **reference-patch** readings only, never on ROI content.
4. **No best-fit alignment as a reported statistic.** Dental Monitoring — the closest phone-based
   longitudinal precedent that exists — reports "global deviation after best-fit alignment". A
   best-fit transform absorbs rigid and uniform-scale error into itself, making it structurally
   blind to scale drift, our most likely failure mode. We will be tempted to report the identical
   statistic.
5. **No borrowed ICC as evidence of longitudinal sensitivity, and none computed as a headline.**
   ICC is a variance ratio; between-subject variance is zero for a single user. eKare's intra-rater
   ICC of 0.997 was computed over lesions spanning a 100× area range, and inside that 0.998 the
   same paper still detected a significant device difference (p = 0.049). Only SEM, SDD/MDC,
   repeatability coefficient, TEM and LSC transfer.
6. **No cloud sync, ever, at the interface level.** Two independent costs: the privacy one already
   recorded, and an FTO one — it is the single feature that moves us from categorically outside to
   arguably inside the entire ARANZ server-limitation genus (US10013527B2 and US11923073B2 claim 1
   each require transmission to a remote server, remote storage, and a web-based interface).

### 3.5 Two interface constraints that come from the patent landscape

Recorded here because they are *interface* shape, not legal advice, and because they cost nothing
if designed in and a rewrite if designed out. `../patents/FREEDOM_TO_OPERATE_SURVEY.md` is the
source and it should be routed to counsel on a privileged track.

- **`AdapterDescriptor.modality` defaults to `'rgb-ambient'` and every other value is a decision
  with a named owner.** Cross-polarised filters, flash/no-flash pairs, IR/UV channels, or a
  lighting accessory each turn a dormant Canfield claim live (EP3286695B1 needs differing
  modality; US8218862B2 needs controlled illumination). This trades directly against
  `ReliefEstimator`'s screen-flash default and against the ISP dossier's active-illumination
  recommendation. Make the trade explicitly, per measurand, in `MeasurandSpec`.
- **`Verdict` deliberately carries no correspondence display.** US9996923B2 claim 1 requires
  *displaying an indication of the correspondence*; reporting only a scalar and its trend is the
  strongest remaining escape. This is the one place the patent landscape argues for a worse UX,
  and the interface should record that it is a deliberate cost rather than an oversight.

### 3.6 Vocabulary

`BodySiteRef` is a UBERON CURIE. SNOMED CT is free for affiliate use in member countries but fees
apply in non-member territories *and* the vendor states that special permission and additional fees
apply for "web applications and browsers" — which is precisely and only what we are. UBERON
(CC-BY) gives ~90% of the value. `Elements of Morphology` (NIH consensus, six 2009 articles) is the
right seed for the human-surface-morphology layer that UBERON, being species-general and
organ-centric, does not cover — its per-entry structure is `UNVERIFIED` and worth one fetch.

---

## 4. The refusal interface

Per the synthesis §6, "universality" does not survive and what replaces it — *an extensible
measurement algebra over an explicitly bounded, honestly-refused target set* — is harder for a
competitor to copy than universality ever was. That makes refusal a shipped feature with typed
variants and distinct copy templates, not an error path. Refusal calibration is also, as far as the
corpus can tell, entirely unstudied: **every system surveyed is built to always emit output**
(`../capabilities/compiler/MEASUREMENT_COMPILER.md` §7.2 item 7).

```ts
export interface Refusal {
  readonly code: RefusalCode;
  /** Which of the four generalised reasons, so the copy template is chosen structurally.
   *  R1 categorical & permanent · R2 quantitative, revisitable · R3 REPAIRABLE · R4 reframe. */
  readonly kind: 'R1-not-optical' | 'R2-below-noise' | 'R3-protocol' | 'R4-referent'
               | 'R5-identity' | 'R6-safety' | 'R7-provenance';
  /** What the user is told. Never a stack trace, never "low confidence". */
  readonly explanation: string;
  /** The instrument that WOULD work, when one exists. R1 refusals must name it. */
  readonly correctInstrument?: string;
  /** The repair, when there is one. This is the compiler's most valuable behaviour. */
  readonly repair?: ProtocolRepair;
  /** Evidence, so a refusal is auditable and so it can be revisited when the number changes. */
  readonly evidence: readonly EvidenceRef[];
  readonly revisitable: boolean;
}

export type RefusalCode =
  // ── R1: the observable is not optical. Categorical, permanent. ─────────────
  | 'NotOpticallyObservable'        // TEWL, elasticity, hydration, inter-recti, fluid compartments
  | 'InternalStructure'             // body composition, Cobb angle — surface-only system
  // ── R2: the effect is below the noise floor at the stated horizon. ─────────
  | 'BelowDetectionLimit'           // carries the LoD and the horizon at which it would clear
  | 'BelowPerceptibilityThreshold'  // statistically real, imperceptible. Report as no-number.
  // ── R3: repairable by adding a condition. THE VALUABLE BRANCH. ─────────────
  | 'ConditionUnpinned'             // time-of-day, breath phase, loading, hair state, temperature
  | 'NonConformingCapture'          // names the failed ActorRequirement, not "bad photo"
  | 'InsufficientData'              // carries capturesNeeded and earliestAnswerAt
  | 'NoBaselineInProtocol'          // retrospective questions; carries the date answers begin
  // ── R4: the referent is external or perceptual. Reframe. ───────────────────
  | 'ExternalReferent'              // comparison to friends, strangers, an aesthetic ideal
  | 'PerceptValuedMeasurand'        // "do I look tired" — COSMIN content validity absent
  // ── R5: identity and structure errors. Compile-time where possible. ───────
  | 'StationarityMismatch'          // anchoring a DIS/MIG target; individual matching is a category error
  | 'CircularDatum'                 // R3 violation: datum features overlap measured features
  | 'ScaleUnknown'
  | 'UnboundedComparison'           // "tell me if anything is changing" — no FWER control exists
  | 'DefinitionAmbiguous'           // typed by which clarification slot C1–C5 is missing
  | 'ReachabilityOrAbility'         // vertex of scalp, mid-back, soles; tremor, low vision, one hand
  // ── R6: safety and regulation. Refuse before measuring, not after. ─────────
  | 'SafetyGated'                   // rate limit, age, vulnerable-subgroup defaults
  | 'RegulatoryGated'               // melanoma triage, DVT, ptosis, scoliosis — refuse and route out
  // ── R7: the instrument changed. ───────────────────────────────────────────
  | 'SeriesBreakUnbridged'
  | 'UncertaintyProvenanceAbsent';  // we have never measured this measurand's repeatability

export interface ProtocolRepair {
  readonly addConditions: readonly ConditionSpec[];
  readonly changeComparisonFrame?: 'contralateral' | 'same-day-paired' | 'multiple-baseline';
  readonly expectedEffect: string;   // "moves this question from marginal to detectable"
}
```

**`ProtocolRepair` is the highest-value branch and the reason refusal is a type and not an
exception.** `W05` "am I bloated or did I actually gain" and `W06` "does my stomach stick out more
in the evening" are *the same physiology*; `W06` promotes the confound into the question and moves
from marginal to detectable. Turning an unanswerable question into an answerable one by adding a
protocol constraint is the compiler's best behaviour, and it is only expressible if refusal carries
a payload.

**`UncertaintyProvenanceAbsent` is the default state of the product on day one, and saying so is
the point.** Nobody publishes test-retest repeatability for any image-based body/face/depth method,
and neither does the clinical reference instrument. There is no number to look up at any price. The
honest interface refuses trend claims until our own probe has produced `provenance: 'measured'`.

**Safety defaults, and the one thing this spec will not decide.** `SafetyGated` covers rate-limiting
re-measurement of the same target to once per calendar day regardless of re-shoot requests, refusing
cross-person comparison, and applying stricter defaults for self-reported younger users — all
supported by randomised evidence (Pacanowski et al. 2023, RCT n=69 women 18–22: negative affective
lability significantly greater in the daily self-weighing arm). It does **not** specify a screening
instrument or a cutoff. BDD prevalence estimates in the corpus differ by an order of magnitude
(1.7–3.2% classic surveys vs 17% in a 2024/25 meta-analysis) and the construct is not settled enough
to guess. That is a clinician-reviewed decision, not an interface decision. See §6.3.

**A `no-number` mode is a first-class output, not a degraded one.** Difference magnification with no
numeric claim is the correct default for the aesthetics cluster, and `Assertion.encoding` has a
value for it.

---

## 5. The flagship example, typed end to end

*"Track this exact patch of my left forearm."* Currently unrepresentable in `src/domain/types.ts`.
Here it is, with every load-bearing field visible.

```ts
// Session 0 — declare, anchor, freeze. Runs once.
const spec: MeasurandSpec = {
  code: 'PATC' as MeasurandCode, version: 1, id: 'PATC@1' as MeasurandVersionId,
  displayName: 'Forearm patch — colour difference from adjacent skin',
  quantityKind: 'colour-difference',
  unit: 'deltaE00{ciede2000,vs=adjacent_unaffected}' as Ucum,   // no bare 'index'
  target: ref(forearmPatch), stationarity: 'PER',
  datum: { kind: 'landmark-parametric',
           builtFrom: [olecranon, radialStyloid],               // disjoint from the patch — R3 holds
           dofAccounting: [3, 2, 1],
           stableSubset: [olecranon, radialStyloid] },
  scale: { source: 'none', persisted: true },                   // scale-free: 97.7% of the corpus
  conditions: [timeOfDayWithin(2, 'h'), noRecentSunExposure(48, 'h'), armRelaxed()],
  definitionalU: /* Quantity */ deltaE(0.4),
  protocolCitation: { standard: 'in-house', primarySourceRead: true },
  cosmin: { reliability: 'not-assessed', validity: 'not-assessed', responsiveness: 'not-assessed' },
  frozenAt: t0,
};

const target: Target<'PER'> = ok(anchor(tappedRegion, frame0, spec.datum));
const protocol: ProtocolVersionId = freeze(ok(bindProtocol(spec, device, ability)));

// Session N — replay. The compiler never runs again.
const p    = ok(replay(protocol));
const f    = ok(admit(frameN, p));                              // → NonConformingCapture(reqId)
const r    = ok(reacquire(target, f, priorRegion));             // → Lost, and Lost is fine
const cal  = ok(referencer.normalise(f, patchReading, patchHistory));
const dic  = ok(changeField.estimate(cal.frame, baselineFrame, registration));
const col  = ok(kernel.measure(r.region, { op: 'COLOUR', kind: 'deltaE00', reference: adjacentSkin }, spec.scale));
const q    = attachUncertainty(col.value, spec.unit, budgetFrom(replicates), provenanceN, spec.id);

// Decide, then gate the sentence.
const s   = ok(series(target.uid, spec.id));                    // breaks[] consulted here
const v   = ok(decide(ok(delta(s, baseline, window90d)), dic.lod));
const a   = assert_(v, evidence);                               // refuses if u.provenance==='absent'
//          ^ the only path to user-facing copy
```

Everything the current schema is missing appears in that listing: `TargetUid`, `'PER'`, the datum
with a disjoint stable subset, the frozen versioned measurand, the UCUM unit with a semantic
annotation, the per-value uncertainty with a provenance flag, the photometric reference, the
spatially variable detection limit, and the assertion gate.

---

## 6. Where the corpus was contradictory or too thin to support a confident recommendation

Stated plainly, because a spec that hides its soft spots is worse than no spec.

1. **Deformetrica's licence — the corpus contradicts itself.**
   `../expansion/MEASUREMENT_PRIMITIVE_ALGEBRA.md` §2.6 records MIT (from the GitLab badge);
   `../expansion/gapfill/DEFORMATION_ANALYSIS_AND_CITATION_CHAINS.md` records that `LICENSE.txt`
   fetched raw is the INRIA Non-Commercial License, "prohibits commercial uses", directly
   contradicting the badge on its own page. This spec takes the raw-file read as authoritative and
   treats Deformetrica as killed. Sixth instance of the permissive-badge/restrictive-licence
   pattern in this corpus, and the first where the badge itself is wrong. **General lesson worth
   encoding: `AdapterDescriptor.codeLicence` must be populated from the LICENSE file, never from a
   badge or a package-registry field.**

2. **The Pinocchio effect is load-bearing here and is `UNVERIFIED-THIS-PASS` in the corpus.**
   `DatumSpec.stableSubset` is a required field on the strength of it. I made it required anyway,
   because the geodetic literature reaches the same constraint from a completely different
   direction (S-basis / datum defect: "did it move" is undefined until you name the reference
   frame) and because the cost of the field is near zero. But the primary morphometrics citation
   (Chapman 1990; von Cramon-Taubadel et al. 2007) has never been fetched in this programme.

3. **Safety thresholds cannot be set from this corpus.** BDD prevalence: 1.7–3.2% (classic
   population surveys) vs 17% (95% CI 13–21%, 2024/25 meta-analysis). Both preserved, neither
   adjudicated. `SafetyGated` therefore specifies *mechanisms* (rate limits, no loss-framed streak
   counter, stricter young-user defaults, no cross-person comparison) and no *screener* and no
   *cutoff*. Anyone who picks one from this corpus is guessing.

4. **Every uncertainty parameter in this spec is a field with no value.** Four axes converged on
   the framework (G-theory ⊃ Gauge R&R ⊃ ICC, D-study, RCV, LSC) — that convergence is real
   saturation. We have the framework and none of the numbers: no within-subject biological-variation
   coefficient exists for *any* anthropometric measure; the EFLM/Westgard databases were confirmed
   to contain **zero** anthropometric or skin-colour analytes (a real negative, not the earlier
   403); erythema/melanin-index day-to-day CV returned nothing across five independent search
   angles including clinical instruments. `Uncertainty.provenance: 'absent'` is not a placeholder,
   it is the current state of the world, and the interface is built so the product cannot speak
   past it.

5. **The friction contradiction is unresolved and this spec does not resolve it.** The brief prizes
   seconds-not-minutes; the clinical axis says flatly that "the clinical numbers come from the
   protocol, not the algorithm"; `replicate` and `admit` both *add* friction on purpose. The
   adjudication in the synthesis (front-loaded, non-uniform, each removed unit paid back with a
   named compensating mechanism, enrolment sized by a log-linear curve until the marginal increment
   drops below perceptibility) is a shape, not a number. `CapturePlanner.plan()` returns a
   `replicates` field precisely so the tradeoff is explicit and tunable rather than assumed away.

6. **Two contradicting menstrual-cycle ECW findings are both kept** (Kanellakis 2023: ECW −0.474 kg,
   significant; a second BIA study: no significant cycle difference). `ConditionSpec` supports cycle
   phase as a *recorded covariate with a per-user amplitude*, never a subtracted population
   constant — the stroke-cohort neck-circumference data show between-subject SD (1.71 cm) can exceed
   the population mean (0.20 cm), so a literature offset is the wrong operation.

7. **`Verdict` has no correspondence display, and I am not confident that is the right product
   call.** It is the right *patent* call (§3.5). Showing the user which features were matched is
   plainly better UX and is also plainly what US9996923B2 claim 1 recites. This is the one place in
   the spec where two goods conflict and I chose the legally conservative one; it deserves a
   deliberate reversal decision with counsel rather than inheritance by default.

8. **Two adapter rulings rest on a single source each.** `ReliefEstimator` replacing
   `DepthEstimator` rests on the questions axis's 11% / 1.7% split from one 172-question corpus
   whose phrasing provenance is self-declared as partly inferred (Reddit, RealSelf and every search
   engine were blocked). The `AddressSpace`-instead-of-`BodyModel` ruling rests on the BodyM
   silhouette-vs-mesh result plus the licence picture. Both are decisive calls on thin evidence;
   both are cheap to reverse because they are seams.

9. **UCUM's own licence terms were never reproduced from the primary source** (the corpus records
   the copyright line but not the terms). `Ucum` is central to this spec. Verify before shipping.
   Likewise ISO 20685 / 7250-1 / 8559-1 and the ISAK manual are all paywalled and unread, which is
   why `MeasurandSpec.protocolCitation.primarySourceRead` exists as a field — a spec citing an
   unread standard is not a citation, and the schema should force that admission the same way UCUM
   forces the units one.

10. **Traceability is absent and must be stated, not fixed.** In VIM 2.41 terms almost nothing this
    product reports is traceable to anything: a phone camera has no calibration certificate, nobody
    re-derives its intrinsics against a certified artefact on a schedule, and the entire calibration
    hierarchy is one uncertificated user action (`src/analysis/body.ts:164`). The interface
    consequence is a per-measurand traceability statement shipped with the number: *this value is
    comparable only to this user's own past captures on unchanged hardware and software; it is not
    traceable to any external reference and should not be compared to a tape measure, a clinician's
    measurement, or another app's output.* That sentence is not a disclaimer — it is the accurate
    description of what `Series` is, and Principle 1 is the same statement arrived at from the noise
    side.

---

## 7. Cross-references

- `../expansion/MEASUREMENT_PRIMITIVE_ALGEBRA.md` — the 43-instruction ISA this document types,
  and §9's nine recommendations to the prototype, of which this spec implements all nine.
- `../expansion/MISSING_CATEGORIES_AND_SATURATION.md` — §1 items 1, 3, 4, 5, 7, 12, 18 are the
  schema and invariants above; §6 is why refusal is §4.
- `../expansion/QUESTION_SPACE_STRESS_TEST.md` — §6.2 stationarity → §1.3; §5.2 refusal
  generalisation → §4; §7 clarification set → `DefinitionAmbiguous`.
- `../expansion/personas/metrology.md` — M3 → `CaptureProvenance`; M5 → `MeasurandSpec`;
  M4 → `Uncertainty.reconciliation`; the hardest criticism → `Assertion` and R6.
- `../expansion/personas/medimg.md` — G1 double-dipping → R5 and anti-seam 2; G2 STAPLE → §3.3.
- `../expansion/personas/graphics.md` — §1.2 → `AddressSpace.distortionJacobian`; §1.5 →
  global-before-local in `RegistrationResult`.
- `../expansion/gapfill/ISP_RADIOMETRIC_PROVENANCE.md` — the whole photometric half of
  `CaptureProvenance` and `PhotometricReferencer`.
- `../expansion/gapfill/DEFORMATION_ANALYSIS_AND_CITATION_CHAINS.md` — S-basis, spatially variable
  LoD, `minimalDetectableDeformation`, `congruency`.
- `../patents/FREEDOM_TO_OPERATE_SURVEY.md` — §3.5's two constraints. Privileged track; do not
  circulate.
- `../capabilities/statistics/STATISTICS_AND_UNCERTAINTY.md` §3.1 — the formula sheet
  `SeriesInference` implements; §5 — the stable-vs-drifting bias framing that generates §3.1's
  seam rule.
- `../capabilities/registration/LONGITUDINAL_CORRESPONDENCE.md` §5.3 — the `DEFAULT_BANDS` finding
  behind §1.9.
- `../expansion/gapfill/DATA_DURABILITY_AND_RECOVERY.md` — out of scope here, but note that every
  type in this document describes data currently stored in a best-effort IndexedDB bucket with no
  `navigator.storage.persist()` call, no export, and no recovery path. A schema for data that may
  not exist is a schema for nothing.
