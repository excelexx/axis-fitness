import { describe, expect, it } from 'vitest';
import { assessFrame, contrast, lightDelta } from './quality';
import { addNoise, blurRaster, silhouette, solid } from '../test/raster';

const sharp = silhouette({
  width: 300,
  height: 600,
  top: 40,
  bottom: 560,
  profile: (t) => (t < 0.5 ? 90 : 50),
});
const soft = blurRaster(sharp, 4);

describe('frame quality', () => {
  it('scores a sharp frame above a blurred one', () => {
    expect(assessFrame(sharp).sharpness).toBeGreaterThan(assessFrame(soft).sharpness);
    expect(assessFrame(sharp).confidence).toBeGreaterThan(assessFrame(soft).confidence);
  });

  it('reports exposure as mean luma', () => {
    expect(assessFrame(solid(64, 64, { r: 0, g: 0, b: 0 })).exposure).toBeCloseTo(0, 1);
    expect(assessFrame(solid(64, 64, { r: 255, g: 255, b: 255 })).exposure).toBeCloseTo(255, 0);
  });

  it('notices clipping at both ends', () => {
    expect(assessFrame(solid(64, 64, { r: 0, g: 0, b: 0 })).clipping).toBeCloseTo(1, 2);
    expect(assessFrame(solid(64, 64, { r: 255, g: 255, b: 255 })).clipping).toBeCloseTo(1, 2);
    expect(assessFrame(solid(64, 64, { r: 128, g: 128, b: 128 })).clipping).toBeCloseTo(0, 2);
  });

  it('keeps confidence inside 0..1 for any input', () => {
    for (const frame of [sharp, soft, solid(64, 64, { r: 0, g: 0, b: 0 }), addNoise(sharp, 60)]) {
      const { confidence } = assessFrame(frame);
      expect(confidence).toBeGreaterThanOrEqual(0);
      expect(confidence).toBeLessThanOrEqual(1);
    }
  });
});

describe('alignment', () => {
  it('scores a repeated pose highly', () => {
    expect(assessFrame(sharp, sharp).alignment).toBeGreaterThan(0.95);
  });

  it('scores a different pose lower', () => {
    const shifted = silhouette({
      width: 300,
      height: 600,
      top: 40,
      bottom: 560,
      profile: (t) => (t < 0.5 ? 200 : 160),
    });
    expect(assessFrame(shifted, sharp).alignment).toBeLessThan(assessFrame(sharp, sharp).alignment);
  });
});

describe('lighting drift', () => {
  it('reports the change as a signed percentage', () => {
    const bright = solid(64, 64, { r: 200, g: 200, b: 200 });
    const dim = solid(64, 64, { r: 176, g: 176, b: 176 });
    expect(lightDelta(dim, bright)).toBe(-12);
    expect(lightDelta(bright, dim)).toBeGreaterThan(0);
  });

  it('does not divide by a black reference frame', () => {
    expect(
      lightDelta(solid(8, 8, { r: 100, g: 100, b: 100 }), solid(8, 8, { r: 0, g: 0, b: 0 })),
    ).toBe(0);
  });
});

describe('contrast', () => {
  it('is zero on a flat frame and positive on a structured one', () => {
    expect(contrast(solid(64, 64, { r: 120, g: 120, b: 120 }))).toBeCloseTo(0, 5);
    expect(contrast(sharp)).toBeGreaterThan(10);
  });
});
