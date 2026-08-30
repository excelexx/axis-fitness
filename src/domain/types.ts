/** The shapes the whole app agrees on. Persisted forms are validated in models.ts. */

export type ModuleId = 'body' | 'face';

export const MODULE_IDS = ['body', 'face'] as const;

export type MetricId =
  // body
  | 'calfLeft'
  | 'calfRight'
  | 'waist'
  | 'shoulder'
  | 'thigh'
  | 'calfWaistIndex'
  | 'shoulderWaistIndex'
  // face
  | 'lesionCount'
  | 'rednessIndex'
  | 'pihCoverage'
  | 'textureUniformity'
  | 'inflammationIndex'
  // face — from the skin analysis in src/face
  | 'oilinessIndex'
  | 'drynessIndex'
  | 'poreVisibility'
  | 'darkCircleIndex'
  | 'eyeBagIndex'
  | 'lineIndex'
  | 'evennessIndex'
  | 'reactivityIndex'
  | 'skinScore';

/** Which way "better" points for a metric, given the goals that own it. */
export type Direction = 'increase' | 'decrease' | 'hold';

export type Unit = 'cm' | 'percent' | 'count' | 'index' | 'ratio';

export interface MetricDef {
  readonly id: MetricId;
  readonly module: ModuleId;
  /** Long form, as used on the readout rows: "Calf · left". */
  readonly label: string;
  /** Short form for dashboard tiles: "Calf L". */
  readonly short: string;
  readonly unit: Unit;
  readonly decimals: number;
  /** Ratios read as ".486", not "0.486" — the design drops the leading zero. */
  readonly dropLeadingZero?: boolean;
  /**
   * Which way is an improvement when no goal says otherwise. Most skin metrics
   * improve by going down, but texture uniformity improves by going up, so a
   * module-wide guess gets that one wrong.
   */
  readonly better: 'higher' | 'lower';
  /** Derived metrics are computed, never measured directly. */
  readonly derivedFrom?: readonly MetricId[];
}

export interface FrameRef {
  readonly id: string;
  /** Which shot in the module's capture set this is. */
  readonly pose: string;
  /** Key of the encrypted blob holding the photograph. */
  readonly blobId: string;
  readonly width: number;
  readonly height: number;
}

/**
 * The vocabulary of skin signs, owned here because it is persisted.
 *
 * `src/face/signs.ts` derives its own `SignId` from this list rather than the
 * other way round: anything written into the vault has to have its shape and
 * its permitted values defined in the domain, or the validator that guards
 * decryption has nothing to check against.
 */
export const FACE_SIGN_IDS = [
  'oiliness',
  'dryness',
  'dehydration',
  'redness',
  'sensitivity',
  'breakouts',
  'pores',
  'unevenTone',
  'darkCircles',
  'eyeBags',
  'foreheadLines',
  'crowsFeet',
  'smileLines',
  'firmness',
] as const;

export type FaceSignId = (typeof FACE_SIGN_IDS)[number];

/**
 * The part of a skin analysis that is kept with the scan.
 *
 * Not the whole analysis: the routine and the prose are rebuilt from this on
 * demand, because they depend on preferences that can change and there is no
 * reason to store a stale copy of them. The feature vector is kept because a
 * correction needs the measurement it is correcting, and the photograph may be
 * gone — the app lets you keep scans without keeping images.
 */
export interface StoredFaceProfile {
  /** Four-letter Baumann code; '?' where the model abstained. */
  readonly code: string;
  readonly primary: 'oily' | 'dry' | 'combination' | 'normal';
  /** 0..1 confidence in the primary type. */
  readonly confidence: number;
  readonly severities: Partial<Record<FaceSignId, number>>;
  /** The extractor's output, in FEATURE_IDS order. */
  readonly features: readonly number[];
}

/**
 * The four axes the skin model predicts. Persisted with corrections, so like
 * the sign vocabulary it is defined here and imported by the model.
 */
export const FACE_MODEL_HEADS = ['type', 'sensitivity', 'pigment', 'ageing'] as const;

export type FaceModelHead = (typeof FACE_MODEL_HEADS)[number];

/**
 * A correction the user made to a reading.
 *
 * This is the only ground truth the model ever sees. The features are stored
 * alongside because a correction is meaningless without the measurement it
 * corrects, and because fine-tuning needs the input vector, not the photograph.
 */
export interface SkinCorrection {
  readonly id: string;
  readonly head: FaceModelHead;
  /** Index into the head's class list. */
  readonly label: number;
  readonly features: readonly number[];
  readonly createdAt: number;
}

/** Where the lesions sat, from the analysis's geometric split of the face. */
export interface FaceZones {
  readonly forehead: number;
  readonly cheeks: number;
  readonly nose: number;
  readonly jaw: number;
}

export interface Scan {
  readonly id: string;
  readonly module: ModuleId;
  /** Epoch milliseconds. */
  readonly capturedAt: number;
  /** Local calendar day, YYYY-MM-DD — the unit adherence is counted in. */
  readonly day: string;
  readonly frames: readonly FrameRef[];
  readonly values: Partial<Record<MetricId, number>>;
  /** 0..1, from frame quality — sharpness, exposure and alignment. */
  readonly confidence: number;
  /** Exposure change against the previous scan, as a percentage. */
  readonly lightDelta: number;
  /** Face module only, and only when the frames supported a zone split. */
  readonly zones?: FaceZones;
  /** Face module only, and only when the skin analysis produced a reading. */
  readonly face?: StoredFaceProfile;
}

export interface GoalTarget {
  readonly metric: MetricId;
  readonly direction: Direction;
  /** Absolute target, when the goal implies one. */
  readonly value?: number;
}

export interface Goal {
  readonly id: string;
  /** Exactly what the user typed. Never rewritten. */
  readonly text: string;
  /** Short title the parser derived: "Calves up, waist flat". */
  readonly title: string;
  readonly module: ModuleId;
  readonly metrics: readonly MetricId[];
  readonly targets: readonly GoalTarget[];
  readonly createdAt: number;
  readonly archived: boolean;
}

export interface ModuleState {
  readonly id: ModuleId;
  readonly started: boolean;
  readonly startedAt: number | null;
  /** Poses the capture flow walks through, in order. */
  readonly poses: readonly string[];
}

export interface Settings {
  readonly captureWindowStart: string; // "07:00"
  readonly captureWindowEnd: string; // "23:00"
  readonly reminderAt: string; // "21:00"
  readonly reminderEnabled: boolean;
  /** Minutes of inactivity before the vault re-locks. */
  readonly autoLockMinutes: number;
  /** Lock the moment the app is backgrounded. */
  readonly lockOnHide: boolean;
  /** Destroy the vault after this many consecutive failed unlocks. 0 = never. */
  readonly wipeAfterFailedAttempts: number;
  readonly keepPhotos: boolean;
}

export interface Profile {
  readonly name: string;
  readonly startedAt: number;
}

export const DEFAULT_SETTINGS: Settings = {
  captureWindowStart: '07:00',
  captureWindowEnd: '23:00',
  reminderAt: '21:00',
  reminderEnabled: true,
  autoLockMinutes: 5,
  lockOnHide: true,
  wipeAfterFailedAttempts: 0,
  keepPhotos: true,
};
