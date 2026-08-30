/**
 * Face check-ins.
 *
 * The whole MVP data model: a named thing you are watching on your face, a
 * baseline photograph, and a list of later photographs each carrying the
 * judge's verdict against that baseline.
 *
 * Deliberately not a general "tracker" yet. One region (the face), one capture
 * (a selfie), no crop boxes and no anatomy. Generalising this is a later
 * decision that wants evidence from real use, not a guess made up front.
 */

import type { DataStore } from '../storage/dataStore';
import type { Verdict } from '../judge';
import { DEFAULT_CADENCE_DAYS } from './cadence';

export const FACE_COLLECTION = 'faceCheckIns';
export const FACE_TARGET_COLLECTION = 'faceTargets';

/** What the user said they are watching: "my acne", "under-eye puffiness". */
export interface FaceTarget {
  readonly id: string;
  readonly label: string;
  readonly goal: 'increase' | 'decrease' | 'unspecified';
  readonly createdAt: number;
  /**
   * How many days between check-ins. Optional because targets created before
   * cadence existed do not have it; readers fall back to the default rather
   * than treating a missing value as zero.
   */
  readonly cadenceDays?: number;
}

/**
 * How comparable this check-in was to the baseline, recorded at capture time.
 *
 * The thresholds in `comparability.ts` are currently fitted to three pairs of
 * photographs, which is not enough to calibrate anything. Storing the measured
 * values next to every verdict is what turns them into numbers that can be
 * read off real usage — including the cases the gate let through that it
 * should not have, which is the half no synthetic test can supply.
 */
export interface CaptureMetrics {
  /** Ratio of skin-in-frame between the two photos, always >= 1. */
  readonly framingRatio: number;
  /** Mean luma difference, 0-255. */
  readonly brightnessDelta: number;
  /** True when the pair was blocked outright rather than merely flagged. */
  readonly blocked: boolean;
  /** True when it was judged but the user was warned. */
  readonly warned: boolean;
}

export interface FaceCheckIn {
  readonly id: string;
  readonly targetId: string;
  /**
   * Position in this target's series, 0 for the baseline.
   *
   * Ordering cannot rest on `at` alone. Two check-ins recorded in the same
   * millisecond tie, and the sort order of a tie is arbitrary — which would
   * silently promote a later photo to index 0 and compare every subsequent
   * check-in against the wrong baseline. A flaky test caught exactly that.
   */
  readonly seq: number;
  readonly at: number;
  readonly blobId: string;
  /** Absent on the baseline, which has nothing to be compared against. */
  readonly metrics: CaptureMetrics | null;
  /** Null on the baseline, and on any check-in whose judgement failed. */
  readonly verdict: Verdict | null;
  /** Which judge produced the verdict, so results stay attributable. */
  readonly judgeId: string | null;
  /** Set when the judge could not be reached or declined. */
  readonly error: string | null;
}

function newId(prefix: string): string {
  return `${prefix}_${crypto.randomUUID()}`;
}

export function createTarget(
  label: string,
  goal: FaceTarget['goal'],
  cadenceDays = DEFAULT_CADENCE_DAYS,
): FaceTarget {
  return { id: newId('tgt'), label: label.trim(), goal, createdAt: Date.now(), cadenceDays };
}

export async function saveTarget(vault: DataStore, target: FaceTarget): Promise<void> {
  await vault.put(FACE_TARGET_COLLECTION, target.id, target);
}

/** Changes only the cadence, leaving every other field as it was. */
export async function setCadence(
  vault: DataStore,
  target: FaceTarget,
  cadenceDays: number,
): Promise<FaceTarget> {
  const updated: FaceTarget = { ...target, cadenceDays };
  await saveTarget(vault, updated);
  return updated;
}

export async function listTargets(vault: DataStore): Promise<FaceTarget[]> {
  const rows = (await vault.list(FACE_TARGET_COLLECTION)) as FaceTarget[];
  return rows.sort((a, b) => a.createdAt - b.createdAt);
}

export async function deleteTarget(vault: DataStore, targetId: string): Promise<void> {
  for (const checkIn of await listCheckIns(vault, targetId)) {
    await vault.deleteBlob(checkIn.blobId).catch(() => undefined);
    await vault.delete(FACE_COLLECTION, checkIn.id);
  }
  await vault.delete(FACE_TARGET_COLLECTION, targetId);
}

export async function saveCheckIn(vault: DataStore, checkIn: FaceCheckIn): Promise<void> {
  await vault.put(FACE_COLLECTION, checkIn.id, checkIn);
}

/** Oldest first, so `[0]` is always the baseline. */
export async function listCheckIns(vault: DataStore, targetId: string): Promise<FaceCheckIn[]> {
  const rows = (await vault.list(FACE_COLLECTION)) as FaceCheckIn[];
  return rows
    .filter((row) => row.targetId === targetId)
    .sort((a, b) => (a.seq ?? 0) - (b.seq ?? 0) || a.at - b.at || a.id.localeCompare(b.id));
}

/**
 * Stores the photograph and the record together.
 *
 * The blob goes in first: a record pointing at a missing photograph renders as
 * a broken check-in forever, whereas an orphan blob is invisible and harmless.
 */
export async function recordCheckIn(
  vault: DataStore,
  input: {
    targetId: string;
    bytes: Uint8Array;
    mimeType: string;
    verdict: Verdict | null;
    judgeId: string | null;
    error: string | null;
    metrics?: CaptureMetrics | null;
    /** Position in the series. The caller knows how many already exist. */
    seq: number;
  },
): Promise<FaceCheckIn> {
  const blobId = newId('blob');
  await vault.putBlob(blobId, input.bytes, input.mimeType);
  const checkIn: FaceCheckIn = {
    id: newId('chk'),
    targetId: input.targetId,
    seq: input.seq,
    at: Date.now(),
    blobId,
    verdict: input.verdict,
    judgeId: input.judgeId,
    error: input.error,
    metrics: input.metrics ?? null,
  };
  await saveCheckIn(vault, checkIn);
  return checkIn;
}

export function daysBetween(a: number, b: number): number {
  return Math.max(0, Math.round(Math.abs(b - a) / 86_400_000));
}

/**
 * Plain-language summary of a verdict.
 *
 * Buckets and direction only — no numbers. The corpus is clear that a
 * self-consistent ordinal read is more useful longitudinally than a precise
 * one, and a decimal here would imply a precision we have not earned.
 */
export function describe(verdict: Verdict, label: string): string {
  const subject = label.trim() === '' ? 'This' : label.trim();
  if (verdict.direction === 'unclear') return `Not enough to go on for ${subject} yet.`;
  if (verdict.direction === 'unchanged') return `No clear change in ${subject} yet.`;
  const size =
    verdict.magnitude === 'major'
      ? 'clearly'
      : verdict.magnitude === 'noticeable'
        ? 'noticeably'
        : 'slightly';
  return verdict.direction === 'improved'
    ? `${subject} looks ${size} better than your baseline.`
    : `${subject} looks ${size} worse than your baseline.`;
}
