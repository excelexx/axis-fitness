/**
 * Validators for everything the vault stores. Each one is the boundary between
 * "bytes we decrypted" and "a value the app is allowed to believe".
 */

import { METRIC_IDS } from './metrics';
import * as v from './schema';
import {
  FACE_MODEL_HEADS,
  FACE_SIGN_IDS,
  MODULE_IDS,
  type Goal,
  type SkinCorrection,
  type ModuleState,
  type Profile,
  type Scan,
  type Settings,
} from './types';

const idPattern = /^[0-9a-z]{8,64}$/u;
const dayPattern = /^\d{4}-\d{2}-\d{2}$/u;
const clockPattern = /^([01]\d|2[0-3]):[0-5]\d$/u;

export const MAX_GOAL_TEXT = 400;

const metricId = v.literalUnion(METRIC_IDS as readonly string[]);
const moduleId = v.literalUnion(MODULE_IDS);

/** Plausibility bounds. A 4 000 cm calf is not a measurement, it is corruption. */
const measurement = v.number({ min: -1000, max: 10_000 });

export const frameValidator = v.object({
  id: v.string({ pattern: idPattern }),
  pose: v.string({ max: 40 }),
  blobId: v.string({ pattern: idPattern }),
  width: v.number({ min: 1, max: 20_000, int: true }),
  height: v.number({ min: 1, max: 20_000, int: true }),
});

/**
 * The skin profile stored with a face scan.
 *
 * Bounds are tight on purpose. The feature array is the model's input, so a
 * corrupted or hostile value there would be fed straight to the classifier and
 * then to a recommendation; every element is checked to be a real number inside
 * the extractor's own range, and the array length is capped well above the
 * current feature count so an older or newer scan still loads.
 */
export const faceProfileValidator = v.object({
  code: v.string({ max: 8 }),
  primary: v.literalUnion(['oily', 'dry', 'combination', 'normal'] as const),
  confidence: v.number({ min: 0, max: 1 }),
  severities: v.partialRecord(FACE_SIGN_IDS, v.number({ min: 0, max: 100 })),
  features: v.array(v.number({ min: 0, max: 1 }), { max: 128 }),
});

export const scanValidator = v.object({
  id: v.string({ pattern: idPattern }),
  module: moduleId,
  capturedAt: v.number({ min: 0 }),
  day: v.string({ pattern: dayPattern }),
  frames: v.array(frameValidator, { max: 12 }),
  values: v.partialRecord(METRIC_IDS, measurement),
  confidence: v.number({ min: 0, max: 1 }),
  lightDelta: v.number({ min: -100, max: 100 }),
  zones: v.optional(
    v.object({
      forehead: v.number({ min: 0, max: 500, int: true }),
      cheeks: v.number({ min: 0, max: 500, int: true }),
      nose: v.number({ min: 0, max: 500, int: true }),
      jaw: v.number({ min: 0, max: 500, int: true }),
    }),
  ),
  face: v.optional(faceProfileValidator),
}) as v.Validator<Scan>;

/**
 * A correction, on the way back out of the vault.
 *
 * This one guards the most sensitive path in the app: its contents are fed to
 * a training loop and then to a recommendation. A label outside the head's
 * class range would index past the end of the output layer; a feature outside
 * 0..1 would dominate every gradient. Both are rejected here rather than
 * defended against downstream.
 */
export const correctionValidator = v.object({
  id: v.string({ pattern: idPattern }),
  head: v.literalUnion(FACE_MODEL_HEADS),
  label: v.number({ min: 0, max: 15, int: true }),
  features: v.array(v.number({ min: 0, max: 1 }), { max: 128 }),
  createdAt: v.number({ min: 0 }),
}) as v.Validator<SkinCorrection>;

export const goalValidator = v.object({
  id: v.string({ pattern: idPattern }),
  text: v.text({ max: MAX_GOAL_TEXT }),
  title: v.string({ max: 80 }),
  module: moduleId,
  metrics: v.array(metricId, { max: 12 }),
  targets: v.array(
    v.object({
      metric: metricId,
      direction: v.literalUnion(['increase', 'decrease', 'hold'] as const),
      value: v.optional(measurement),
    }),
    { max: 12 },
  ),
  createdAt: v.number({ min: 0 }),
  archived: v.withDefault(v.boolean(), false),
}) as v.Validator<Goal>;

export const moduleStateValidator = v.object({
  id: moduleId,
  started: v.boolean(),
  startedAt: v.withDefault(v.optional(v.number({ min: 0 })), null) as v.Validator<number | null>,
  poses: v.array(v.string({ max: 40 }), { max: 12 }),
}) as v.Validator<ModuleState>;

export const settingsValidator = v.object({
  captureWindowStart: v.string({ pattern: clockPattern }),
  captureWindowEnd: v.string({ pattern: clockPattern }),
  reminderAt: v.string({ pattern: clockPattern }),
  reminderEnabled: v.withDefault(v.boolean(), true),
  autoLockMinutes: v.number({ min: 1, max: 120, int: true }),
  lockOnHide: v.withDefault(v.boolean(), true),
  wipeAfterFailedAttempts: v.withDefault(v.number({ min: 0, max: 50, int: true }), 0),
  keepPhotos: v.withDefault(v.boolean(), true),
}) as v.Validator<Settings>;

export const profileValidator = v.object({
  name: v.string({ min: 1, max: 60 }),
  startedAt: v.number({ min: 0 }),
}) as v.Validator<Profile>;

/** Two initials for the profile square, from whatever the user typed as a name. */
export function initialsOf(name: string): string {
  const parts = name.trim().split(/\s+/u).filter(Boolean);
  if (parts.length === 0) return '—';
  const first = parts[0]?.charAt(0) ?? '';
  const last = parts.length > 1 ? (parts.at(-1)?.charAt(0) ?? '') : '';
  return (first + last).toUpperCase();
}
