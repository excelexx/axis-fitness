import { describe, expect, it } from 'vitest';
import { scanValidator } from '../domain/models';
import { adherence, percentChangeOverWindow, seriesFor } from '../domain/series';
import { sampleGoals, sampleScans } from './history';

const NOW = new Date('2026-08-28T21:30:00').getTime();

describe('sample history', () => {
  const scans = sampleScans(NOW);

  it('produces records the real validators accept', () => {
    for (const scan of scans) expect(() => scanValidator(scan)).not.toThrow();
  });

  it('is identical on every run', () => {
    expect(sampleScans(NOW)).toEqual(scans);
  });

  it('matches the adherence the design shows: day 34, 31 logged', () => {
    const startedAt = NOW - 33 * 86_400_000;
    const result = adherence(scans, NOW, startedAt);
    expect(result.dayNumber).toBe(34);
    expect(result.logged).toBe(31);
    expect(result.streak).toBe(31);
  });

  it('leaves today body scan due and the face scan done', () => {
    const today = scans.filter((scan) => scan.day === '2026-08-28');
    expect(today.map((scan) => scan.module)).toEqual(['face']);
  });

  it('lands on the design headline numbers', () => {
    const body = scans.filter((scan) => scan.module === 'body');
    const face = scans.filter((scan) => scan.module === 'face');
    const last = body.at(-1);
    const lastFace = face.at(-1);
    expect(last?.values.calfLeft).toBeCloseTo(38.4, 1);
    expect(last?.values.calfRight).toBeCloseTo(38.1, 1);
    expect(last?.values.waist).toBeCloseTo(79.1, 1);
    expect(lastFace?.values.lesionCount).toBe(7);
    expect(lastFace?.values.inflammationIndex).toBeGreaterThan(20);
    expect(lastFace?.values.inflammationIndex).toBeLessThan(28);
  });

  it('moves both headline metrics in the intended direction', () => {
    const ratio = seriesFor(scans, 'calfWaistIndex');
    const inflammation = seriesFor(scans, 'inflammationIndex');
    expect(percentChangeOverWindow(ratio, 30, NOW) ?? 0).toBeGreaterThan(0);
    expect(percentChangeOverWindow(inflammation, 30, NOW) ?? 0).toBeLessThan(-20);
  });

  it('has day-to-day noise rather than a smooth curve', () => {
    const waist = seriesFor(scans, 'waist').map((point) => point.value);
    const reversals = waist.filter((value, index) => {
      const previous = waist[index - 1];
      const next = waist[index + 1];
      if (previous === undefined || next === undefined) return false;
      return (value - previous) * (next - value) < 0;
    });
    expect(reversals.length).toBeGreaterThan(4);
  });

  it('derives two goals from the sample sentence', () => {
    const goals = sampleGoals(NOW);
    expect(goals.map((goal) => goal.title)).toEqual(['Calves up, waist flat', 'Clear acne']);
  });
});
