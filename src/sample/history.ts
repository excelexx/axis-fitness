/**
 * Reproducible sample history, so the app can be explored with a year's worth
 * of shape before anyone has photographed anything.
 *
 * It is generated, not fabricated at the pixel level: the same measurement
 * pipeline the real app uses would produce records of exactly this shape, and
 * every number here is a plausible measurement with plausible day-to-day noise
 * rather than a smooth curve. The seed is fixed, so the demo looks the same on
 * every device and the tests can assert on it.
 *
 * Loading it is always an explicit development choice — nothing is ever seeded
 * behind the user's back.
 */

import { deriveValues } from '../domain/metrics';
import { dayKey } from '../domain/time';
import type { Goal, MetricId, ModuleId, Scan } from '../domain/types';
import { parseGoal } from '../goals/parser';
import { hashSeed, mulberry32 } from '../lib/prng';
import { saveGoal, saveModule, saveScan } from '../storage/repository';
import { defaultModuleState } from '../storage/repository';
import type { DataStore } from '../storage/dataStore';

export const SAMPLE_GOAL_TEXT =
  'I want bigger calves without increasing my waist, and I want to clear up my acne.';

const DAYS = 34;
/** Days skipped at the start of the record — the demo is 31 of 34 logged. */
const MISSED_DAYS = [33, 32, 31];

interface Track {
  readonly metric: MetricId;
  readonly from: number;
  readonly to: number;
  /** Day-to-day measurement noise, in the metric's own units. */
  readonly noise: number;
  readonly decimals: number;
}

const BODY_TRACKS: readonly Track[] = [
  { metric: 'calfLeft', from: 37.0, to: 38.4, noise: 0.12, decimals: 1 },
  { metric: 'calfRight', from: 37.0, to: 38.1, noise: 0.12, decimals: 1 },
  { metric: 'waist', from: 79.5, to: 79.1, noise: 0.18, decimals: 1 },
  { metric: 'shoulder', from: 111.4, to: 112.3, noise: 0.25, decimals: 1 },
];

const FACE_TRACKS: readonly Track[] = [
  { metric: 'lesionCount', from: 18, to: 7, noise: 1.4, decimals: 0 },
  { metric: 'rednessIndex', from: 24.3, to: 18, noise: 1.6, decimals: 0 },
  { metric: 'pihCoverage', from: 4.5, to: 4.2, noise: 0.15, decimals: 1 },
  { metric: 'textureUniformity', from: 72, to: 81, noise: 1.2, decimals: 0 },
];

/** Progress is not linear: an ease-out curve, which is how bodies actually move. */
function easeOut(t: number): number {
  return 1 - (1 - t) ** 1.6;
}

function valueAt(track: Track, t: number, random: () => number): number {
  const trend = track.from + (track.to - track.from) * easeOut(t);
  // Noise shrinks to nothing on the final day so the demo lands on round numbers.
  const jitter = (random() - 0.5) * 2 * track.noise * (1 - t);
  const value = trend + jitter;
  const factor = 10 ** track.decimals;
  return Math.round(value * factor) / factor;
}

function buildScans(module: ModuleId, tracks: readonly Track[], now: number): Scan[] {
  const random = mulberry32(hashSeed(`axis-sample-${module}`));
  const scans: Scan[] = [];

  for (let daysAgo = DAYS - 1; daysAgo >= 0; daysAgo -= 1) {
    if (MISSED_DAYS.includes(daysAgo)) continue;
    // Today's body scan is still due — that is what the Today screen shows.
    if (daysAgo === 0 && module === 'body') continue;

    const t = (DAYS - 1 - daysAgo) / (DAYS - 1);
    const capturedAt = capturedTime(now, daysAgo, module);
    const measured: Partial<Record<MetricId, number>> = {};
    for (const track of tracks) measured[track.metric] = valueAt(track, t, random);

    const lesions = measured.lesionCount;
    scans.push({
      id: `sample${module}${`${daysAgo}`.padStart(3, '0')}0000000`,
      module,
      capturedAt,
      day: dayKey(capturedAt),
      frames: [],
      values: deriveValues(measured),
      confidence: Math.round((0.9 + random() * 0.07) * 100) / 100,
      lightDelta: Math.round((random() - 0.5) * 20),
      // Cheeks carry most of it, the nose least — a common enough pattern, and
      // this is sample data, so it must never appear without an explicit action.
      ...(lesions === undefined ? {} : { zones: splitZones(lesions) }),
    });
  }

  return scans;
}

function splitZones(total: number): {
  forehead: number;
  cheeks: number;
  nose: number;
  jaw: number;
} {
  const cheeks = Math.round(total * 0.42);
  const jaw = Math.round(total * 0.28);
  const forehead = Math.round(total * 0.2);
  return { cheeks, jaw, forehead, nose: Math.max(0, total - cheeks - jaw - forehead) };
}

/** Body scans land in the evening, face scans in the morning, as the design shows. */
function capturedTime(now: number, daysAgo: number, module: ModuleId): number {
  const date = new Date(now);
  date.setDate(date.getDate() - daysAgo);
  date.setHours(module === 'body' ? 21 : 9, module === 'body' ? 7 : 12, 0, 0);
  return date.getTime();
}

export function sampleScans(now: number): Scan[] {
  return [...buildScans('body', BODY_TRACKS, now), ...buildScans('face', FACE_TRACKS, now)].sort(
    (a, b) => a.capturedAt - b.capturedAt,
  );
}

export function sampleGoals(now: number): Goal[] {
  const parsed = parseGoal(SAMPLE_GOAL_TEXT);
  return parsed.goals.map((goal, index) => ({
    id: `samplegoal${index}00000000`,
    text: SAMPLE_GOAL_TEXT,
    title: goal.title,
    module: goal.module,
    metrics: [...goal.metrics],
    targets: goal.targets.map((target) => ({ ...target })),
    createdAt: now - (DAYS - 1) * 86_400_000,
    archived: false,
  }));
}

/** Writes the sample history into an open account store. */
export async function seedSampleHistory(vault: DataStore, now: number): Promise<void> {
  for (const goal of sampleGoals(now)) await saveGoal(vault, goal);
  for (const scan of sampleScans(now)) await saveScan(vault, scan);
  for (const module of ['body', 'face'] as const) {
    await saveModule(vault, {
      ...defaultModuleState(module),
      started: true,
      startedAt: now - (DAYS - 1) * 86_400_000,
    });
  }
}
