import { describe, expect, it } from 'vitest';
import type { Scan } from './types';
import {
  adherence,
  bucketise,
  changeOverWindow,
  deltaVsPrevious,
  percentChangeOverWindow,
  seriesFor,
  slopePerWeek,
  smooth,
} from './series';
import { dayKey } from './time';

const DAY = 86_400_000;
const NOW = new Date('2026-08-28T21:07:00').getTime();

function scan(daysAgo: number, values: Scan['values']): Scan {
  const capturedAt = NOW - daysAgo * DAY;
  return {
    id: `scan-${daysAgo}`,
    module: 'body',
    capturedAt,
    day: dayKey(capturedAt),
    frames: [],
    values,
    confidence: 0.94,
    lightDelta: 0,
  };
}

describe('series extraction', () => {
  it('pulls one metric out in chronological order, skipping scans without it', () => {
    const scans = [scan(2, { waist: 79.3 }), scan(0, { calfLeft: 38.4 }), scan(1, { waist: 79.2 })];
    expect(seriesFor(scans, 'waist').map((p) => p.value)).toEqual([79.3, 79.2]);
  });
});

describe('deltas', () => {
  const points = [
    { at: NOW - 2 * DAY, value: 38.0 },
    { at: NOW - DAY, value: 38.1 },
    { at: NOW, value: 38.4 },
  ];

  it('compares against the previous scan', () => {
    expect(deltaVsPrevious(points)).toBeCloseTo(0.3, 5);
  });

  it('has no delta from a single scan', () => {
    expect(deltaVsPrevious(points.slice(0, 1))).toBeUndefined();
  });

  it('measures change and percentage change across a window', () => {
    expect(changeOverWindow(points, 30, NOW)).toBeCloseTo(0.4, 5);
    expect(percentChangeOverWindow(points, 30, NOW)).toBeCloseTo((0.4 / 38) * 100, 5);
  });

  it('ignores points outside the window', () => {
    const withOld = [{ at: NOW - 90 * DAY, value: 10 }, ...points];
    expect(changeOverWindow(withOld, 30, NOW)).toBeCloseTo(0.4, 5);
  });
});

describe('slope', () => {
  it('fits units per week over the trailing window', () => {
    const points = Array.from({ length: 7 }, (_, i) => ({
      at: NOW - (6 - i) * DAY,
      value: 38.0 + i * 0.1,
    }));
    expect(slopePerWeek(points, 7, NOW)).toBeCloseTo(0.7, 5);
  });

  it('declines to guess from fewer than three points', () => {
    expect(
      slopePerWeek(
        [
          { at: NOW, value: 1 },
          { at: NOW - DAY, value: 2 },
        ],
        7,
        NOW,
      ),
    ).toBeUndefined();
  });

  it('returns zero slope for a flat series rather than NaN', () => {
    const flat = Array.from({ length: 5 }, (_, i) => ({ at: NOW - i * DAY, value: 79.1 }));
    expect(slopePerWeek(flat, 7, NOW)).toBeCloseTo(0, 5);
  });
});

describe('smoothing', () => {
  it('averages within the window and keeps the point count', () => {
    const points = [1, 5, 1, 5, 1].map((value, i) => ({ at: NOW - (4 - i) * DAY, value }));
    const result = smooth(points, 3);
    expect(result).toHaveLength(5);
    expect(result[2]?.value).toBeCloseTo((5 + 1 + 5) / 3, 5);
  });
});

describe('bucketise', () => {
  it('produces at most the requested bucket count, normalised 0.3..1', () => {
    const points = Array.from({ length: 30 }, (_, i) => ({
      at: NOW - (29 - i) * DAY,
      value: 0.45 + i * 0.001,
    }));
    const buckets = bucketise(points, 12, 30, NOW);
    expect(buckets.length).toBeLessThanOrEqual(12);
    expect(buckets.length).toBeGreaterThan(6);
    expect(Math.min(...buckets.map((b) => b.normalised))).toBeCloseTo(0.3, 5);
    expect(Math.max(...buckets.map((b) => b.normalised))).toBeCloseTo(1, 5);
  });

  it('drops empty buckets instead of drawing them as zero', () => {
    const points = [{ at: NOW, value: 5 }];
    expect(bucketise(points, 12, 30, NOW)).toHaveLength(1);
  });

  it('survives a flat series', () => {
    const points = Array.from({ length: 12 }, (_, i) => ({ at: NOW - i * DAY, value: 3 }));
    for (const bucket of bucketise(points, 12, 30, NOW)) {
      expect(Number.isFinite(bucket.normalised)).toBe(true);
    }
  });
});

describe('adherence', () => {
  it('counts the day number, logged days and streak', () => {
    const scans = [
      scan(3, { waist: 1 }),
      scan(2, { waist: 1 }),
      scan(1, { waist: 1 }),
      scan(0, { waist: 1 }),
    ];
    const result = adherence(scans, NOW);
    expect(result.dayNumber).toBe(4);
    expect(result.logged).toBe(4);
    expect(result.streak).toBe(4);
  });

  it('keeps a streak alive when today has not been logged yet', () => {
    const scans = [scan(2, { waist: 1 }), scan(1, { waist: 1 })];
    expect(adherence(scans, NOW).streak).toBe(2);
  });

  it('breaks the streak on a missed day', () => {
    const scans = [scan(5, { waist: 1 }), scan(4, { waist: 1 }), scan(0, { waist: 1 })];
    expect(adherence(scans, NOW).streak).toBe(1);
  });

  it('handles an empty history', () => {
    expect(adherence([], NOW)).toEqual({ dayNumber: 1, logged: 0, streak: 0 });
  });
});
