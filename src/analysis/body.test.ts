import { describe, expect, it } from 'vitest';
import { circumferenceFromWidth, calibrationFrom, measureBodyFrame } from './body';
import { silhouette, solid } from '../test/raster';

/** Width in pixels at each fraction down the body, for the test figure. */
function profile(t: number): number {
  if (t < 0.13) return 50; // head and neck
  if (t < 0.26) return 100; // shoulders
  if (t < 0.38) return 80; // chest
  if (t < 0.52) return 70; // waist
  if (t < 0.75) return 55; // thighs
  if (t < 0.92) return 45; // calves
  return 30; // ankles
}

const frame = silhouette({ width: 300, height: 600, top: 40, bottom: 560, profile });

describe('body silhouette measurement', () => {
  it('finds the subject', () => {
    const result = measureBodyFrame(frame);
    expect(result.found).toBe(true);
    expect(result.coverage).toBeGreaterThan(0.8);
  });

  it('recovers the width ratios it was drawn with', () => {
    const { widths } = measureBodyFrame(frame);
    expect(widths.waist / widths.shoulder).toBeCloseTo(70 / 100, 1);
    expect(widths.calf / widths.waist).toBeCloseTo(45 / 70, 1);
  });

  it('is scale-invariant, so standing closer does not fake a change', () => {
    const near = silhouette({
      width: 600,
      height: 1200,
      top: 80,
      bottom: 1120,
      profile: (t) => profile(t) * 2,
    });
    const a = measureBodyFrame(frame);
    const b = measureBodyFrame(near);
    expect(b.widths.calf / b.widths.waist).toBeCloseTo(a.widths.calf / a.widths.waist, 1);
  });

  it('refuses to measure an empty frame', () => {
    expect(measureBodyFrame(solid(300, 600, { r: 240, g: 240, b: 240 })).found).toBe(false);
  });

  it('refuses a frame where the subject is a distant speck', () => {
    const tiny = silhouette({ width: 300, height: 600, top: 280, bottom: 330, profile: () => 12 });
    expect(measureBodyFrame(tiny).found).toBe(false);
  });

  it('tracks a real change in one band without moving the others', () => {
    const grown = silhouette({
      width: 300,
      height: 600,
      top: 40,
      bottom: 560,
      profile: (t) => (t >= 0.75 && t < 0.92 ? 55 : profile(t)),
    });
    const before = measureBodyFrame(frame);
    const after = measureBodyFrame(grown);
    expect(after.widths.calf).toBeGreaterThan(before.widths.calf);
    expect(after.widths.waist).toBeCloseTo(before.widths.waist, 0);
  });
});

describe('calibration', () => {
  it('turns a tape measurement into pixels per centimetre', () => {
    expect(calibrationFrom(80, 40)?.pixelsPerCm).toBe(2);
  });

  it('refuses nonsense input', () => {
    expect(calibrationFrom(0, 40)).toBeUndefined();
    expect(calibrationFrom(80, 0)).toBeUndefined();
  });
});

describe('circumference estimate', () => {
  it('sits between a flat ellipse and a circle of the same width', () => {
    const width = 12;
    const circle = Math.PI * width;
    const estimate = circumferenceFromWidth(width, 'calf');
    expect(estimate).toBeLessThan(circle);
    expect(estimate).toBeGreaterThan(circle * 0.85);
  });

  it('rises with width', () => {
    expect(circumferenceFromWidth(13, 'calf')).toBeGreaterThan(circumferenceFromWidth(12, 'calf'));
  });

  it('is zero for a missing measurement rather than NaN', () => {
    expect(circumferenceFromWidth(0, 'waist')).toBe(0);
  });
});
