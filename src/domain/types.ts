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
  | 'inflammationIndex';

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
