import type { MetricId, Scan } from './types';
import { daysBetween } from './time';

/**
 * Time-series maths over the scan history.
 *
 * The product distinction that matters: a day-over-day delta is mostly noise —
 * posture, hydration, where the camera was standing — while a fitted slope over
 * a week is not. The UI shows the raw latest number because that is what the
 * user photographed, and the readout leans on the slope because that is what is
 * actually moving. Both come from here so they can never disagree.
 */

export interface Point {
  readonly at: number;
  readonly value: number;
}

export function seriesFor(scans: readonly Scan[], metric: MetricId): Point[] {
  return scans
    .flatMap((scan) => {
      const value = scan.values[metric];
      return value === undefined ? [] : [{ at: scan.capturedAt, value }];
    })
    .sort((a, b) => a.at - b.at);
}

export function latest(points: readonly Point[]): Point | undefined {
  return points.at(-1);
}

/** Change against the immediately preceding scan. */
export function deltaVsPrevious(points: readonly Point[]): number | undefined {
  if (points.length < 2) return undefined;
  const last = points.at(-1);
  const previous = points.at(-2);
  if (!last || !previous) return undefined;
  return last.value - previous.value;
}

/** Percentage change across a window, measured from the first point inside it. */
export function percentChangeOverWindow(
  points: readonly Point[],
  windowDays: number,
  now = Date.now(),
): number | undefined {
  const cutoff = now - windowDays * 86_400_000;
  const inWindow = points.filter((point) => point.at >= cutoff);
  const first = inWindow[0];
  const last = inWindow.at(-1);
  if (!first || !last || first === last || first.value === 0) return undefined;
  return ((last.value - first.value) / Math.abs(first.value)) * 100;
}

export function changeOverWindow(
  points: readonly Point[],
  windowDays: number,
  now = Date.now(),
): number | undefined {
  const cutoff = now - windowDays * 86_400_000;
  const inWindow = points.filter((point) => point.at >= cutoff);
  const first = inWindow[0];
  const last = inWindow.at(-1);
  if (!first || !last || first === last) return undefined;
  return last.value - first.value;
}

/**
 * Ordinary least-squares slope in units per week over the trailing window.
 * Returns undefined below three points: two points make a line, not a trend.
 */
export function slopePerWeek(
  points: readonly Point[],
  windowDays = 7,
  now = Date.now(),
): number | undefined {
  const cutoff = now - windowDays * 86_400_000;
  const inWindow = points.filter((point) => point.at >= cutoff);
  if (inWindow.length < 3) return undefined;

  const base = inWindow[0]?.at ?? 0;
  const xs = inWindow.map((point) => (point.at - base) / 86_400_000);
  const ys = inWindow.map((point) => point.value);
  const n = xs.length;
  const meanX = xs.reduce((sum, x) => sum + x, 0) / n;
  const meanY = ys.reduce((sum, y) => sum + y, 0) / n;

  let numerator = 0;
  let denominator = 0;
  for (let i = 0; i < n; i += 1) {
    const dx = (xs[i] ?? 0) - meanX;
    numerator += dx * ((ys[i] ?? 0) - meanY);
    denominator += dx * dx;
  }
  if (denominator === 0) return undefined;
  return (numerator / denominator) * 7;
}

/** Centred moving average — the "daily noise filtered out" line in the copy. */
export function smooth(points: readonly Point[], window = 7): Point[] {
  if (points.length === 0) return [];
  const half = Math.floor(window / 2);
  return points.map((point, index) => {
    const from = Math.max(0, index - half);
    const to = Math.min(points.length, index + half + 1);
    const slice = points.slice(from, to);
    const mean = slice.reduce((sum, p) => sum + p.value, 0) / slice.length;
    return { at: point.at, value: mean };
  });
}

export interface Bucket {
  readonly at: number;
  readonly value: number;
  /** 0..1 within the chart's own min/max, for bar heights. */
  readonly normalised: number;
}

/**
 * Collapses a series into a fixed number of chart buckets (12 in the design).
 * Empty buckets are dropped rather than drawn as zero — a missed day is a gap
 * in the record, and drawing it as a floor-height bar would be a lie.
 */
export function bucketise(
  points: readonly Point[],
  bucketCount: number,
  windowDays: number,
  now = Date.now(),
): Bucket[] {
  if (points.length === 0 || bucketCount <= 0) return [];
  const end = now;
  const start = end - windowDays * 86_400_000;
  const span = Math.max(1, end - start);
  const sums = new Array<number>(bucketCount).fill(0);
  const counts = new Array<number>(bucketCount).fill(0);

  for (const point of points) {
    if (point.at < start) continue;
    const index = Math.min(bucketCount - 1, Math.floor(((point.at - start) / span) * bucketCount));
    sums[index] = (sums[index] ?? 0) + point.value;
    counts[index] = (counts[index] ?? 0) + 1;
  }

  const filled: { at: number; value: number }[] = [];
  for (let i = 0; i < bucketCount; i += 1) {
    const count = counts[i] ?? 0;
    if (count === 0) continue;
    filled.push({
      at: start + ((i + 0.5) / bucketCount) * span,
      value: (sums[i] ?? 0) / count,
    });
  }

  const values = filled.map((bucket) => bucket.value);
  const min = Math.min(...values);
  const max = Math.max(...values);
  // A flat series should read as a full-height flat line, not a divide-by-zero.
  const range = max - min || Math.abs(max) || 1;
  // Bars start at 30% so a small real change is still visible as a change,
  // which is the shape the design's ramp has.
  return filled.map((bucket) => ({
    ...bucket,
    normalised: 0.3 + ((bucket.value - min) / range) * 0.7,
  }));
}

export interface Adherence {
  /** Days since the first scan, inclusive — "Day 34". */
  readonly dayNumber: number;
  /** Distinct days with at least one scan. */
  readonly logged: number;
  /** Consecutive days with a scan, counting back from today. */
  readonly streak: number;
}

/**
 * `startedAt` is when tracking began, which is not the same as the first scan:
 * someone who starts a module and misses the first three days is on day four,
 * not day one. The Today header counts from the start; adherence counts scans.
 */
export function adherence(
  scans: readonly Scan[],
  now = Date.now(),
  startedAt?: number | null,
): Adherence {
  if (scans.length === 0) {
    return { dayNumber: startedAt ? daysBetween(startedAt, now) + 1 : 1, logged: 0, streak: 0 };
  }

  const days = new Set(scans.map((scan) => scan.day));
  const firstScan = scans.reduce(
    (min, scan) => Math.min(min, scan.capturedAt),
    Number.POSITIVE_INFINITY,
  );
  const dayNumber = daysBetween(startedAt ?? firstScan, now) + 1;

  let streak = 0;
  for (let offset = 0; offset < 3650; offset += 1) {
    const date = new Date(now);
    date.setDate(date.getDate() - offset);
    const key = `${date.getFullYear()}-${`${date.getMonth() + 1}`.padStart(2, '0')}-${`${date.getDate()}`.padStart(2, '0')}`;
    if (days.has(key)) {
      streak += 1;
    } else if (offset > 0) {
      break;
    }
    // Today not being logged yet does not break a streak that is otherwise live.
  }

  return { dayNumber, logged: days.size, streak };
}
