import { describe, expect, it } from 'vitest';
import { solid } from '../test/raster';
import {
  colourStats,
  deltaE,
  erythemaIndex,
  individualTypologyAngle,
  melaninIndex,
  rgbToLab,
  skinCastDeviation,
  srgbToLinear,
  toneClassOf,
  tonePosition,
} from './colour';

describe('sRGB transfer', () => {
  it('maps the endpoints exactly', () => {
    expect(srgbToLinear(0)).toBe(0);
    expect(srgbToLinear(255)).toBeCloseTo(1, 6);
  });

  it('uses the linear segment near black rather than a pure power law', () => {
    // At 8/255 the piecewise curve and x^2.4 disagree by a factor of ~2, which
    // is exactly the range where averaging in gamma space biases a measurement.
    expect(srgbToLinear(8)).toBeCloseTo(8 / 255 / 12.92, 6);
  });
});

describe('CIE Lab', () => {
  it('puts white at L*100 with no chroma', () => {
    const lab = rgbToLab({ r: 255, g: 255, b: 255 });
    expect(lab.l).toBeCloseTo(100, 1);
    expect(Math.hypot(lab.a, lab.b)).toBeLessThan(0.1);
  });

  it('puts mid grey on the neutral axis', () => {
    const lab = rgbToLab({ r: 128, g: 128, b: 128 });
    expect(Math.hypot(lab.a, lab.b)).toBeLessThan(0.2);
    expect(lab.l).toBeGreaterThan(45);
    expect(lab.l).toBeLessThan(60);
  });

  it('gives red a positive a* and blue a negative b*', () => {
    expect(rgbToLab({ r: 220, g: 90, b: 90 }).a).toBeGreaterThan(30);
    expect(rgbToLab({ r: 90, g: 90, b: 220 }).b).toBeLessThan(-30);
  });

  it('reports zero difference for identical colours', () => {
    const lab = rgbToLab({ r: 200, g: 150, b: 120 });
    expect(deltaE(lab, lab)).toBe(0);
  });
});

describe('individual typology angle', () => {
  it('falls as skin darkens', () => {
    const light = individualTypologyAngle(rgbToLab({ r: 245, g: 215, b: 195 }));
    const mid = individualTypologyAngle(rgbToLab({ r: 200, g: 150, b: 120 }));
    const deep = individualTypologyAngle(rgbToLab({ r: 96, g: 66, b: 52 }));
    expect(light).toBeGreaterThan(mid);
    expect(mid).toBeGreaterThan(deep);
  });

  it('classifies the ends of the published scale', () => {
    expect(toneClassOf(60)).toBe('very light');
    expect(toneClassOf(45)).toBe('light');
    expect(toneClassOf(30)).toBe('intermediate');
    expect(toneClassOf(15)).toBe('tan');
    expect(toneClassOf(-10)).toBe('brown');
    expect(toneClassOf(-40)).toBe('dark');
  });

  it('places every tone inside 0..1 for threshold scaling', () => {
    for (const ita of [-70, -30, 0, 30, 70]) {
      expect(tonePosition(ita)).toBeGreaterThanOrEqual(0);
      expect(tonePosition(ita)).toBeLessThanOrEqual(1);
    }
  });
});

describe('optical density indices', () => {
  it('raises the melanin index as skin darkens', () => {
    expect(melaninIndex({ r: 96, g: 66, b: 52 })).toBeGreaterThan(
      melaninIndex({ r: 235, g: 200, b: 180 }),
    );
  });

  /**
   * The reason the erythema index exists rather than "red minus green": on a
   * deeply pigmented face the red channel is low everywhere, and a naive
   * difference reads that as inflammation.
   */
  it('separates redness from pigment where a plain difference cannot', () => {
    const paleCalm = { r: 226, g: 186, b: 166 };
    const deepCalm = { r: 120, g: 84, b: 68 };
    const naive = (c: typeof paleCalm) => c.r - (c.g + c.b) / 2;

    expect(naive(deepCalm)).toBeLessThan(naive(paleCalm));
    // The corrected index puts two calm faces much closer together.
    const gap = Math.abs(erythemaIndex(deepCalm) - erythemaIndex(paleCalm));
    expect(gap).toBeLessThan(Math.abs(naive(deepCalm) - naive(paleCalm)));
  });

  it('rises when the same skin becomes inflamed', () => {
    expect(erythemaIndex({ r: 236, g: 172, b: 158 })).toBeGreaterThan(
      erythemaIndex({ r: 226, g: 190, b: 172 }),
    );
  });
});

describe('colour cast', () => {
  it('reports almost nothing for skin under white light', () => {
    expect(skinCastDeviation({ r: 218, g: 168, b: 140 })).toBeLessThan(0.35);
  });

  it('reports a cast when the light is coloured', () => {
    // The same skin under a heavily warm bulb.
    expect(skinCastDeviation({ r: 240, g: 150, b: 96 })).toBeGreaterThan(0.6);
  });

  it('does not call a dark complexion a colour cast', () => {
    // Deep skin has the same chromaticity as pale skin, only less light comes
    // back — which is the whole reason a chrominance gate finds every face.
    const pale = skinCastDeviation({ r: 232, g: 180, b: 152 });
    const deep = skinCastDeviation({ r: 116, g: 90, b: 76 });
    expect(Math.abs(pale - deep)).toBeLessThan(0.3);
  });
});

describe('colour statistics over a mask', () => {
  it('returns nothing for an empty mask', () => {
    const stats = colourStats(solid(8, 8, { r: 200, g: 160, b: 140 }), new Uint8Array(64));
    expect(stats.pixels).toBe(0);
  });

  it('recovers a flat colour exactly', () => {
    const mask = new Uint8Array(64).fill(1);
    const stats = colourStats(solid(8, 8, { r: 200, g: 160, b: 140 }), mask);
    expect(stats.pixels).toBe(64);
    expect(stats.mean.r).toBeCloseTo(200, 0);
    expect(stats.lightnessSpread).toBeCloseTo(0, 4);
  });

  it('reports spread when the region is not uniform', () => {
    const raster = solid(8, 8, { r: 200, g: 160, b: 140 });
    for (let p = 0; p < 32 * 4; p += 4) {
      raster.data[p] = 120;
      raster.data[p + 1] = 90;
      raster.data[p + 2] = 78;
    }
    const stats = colourStats(raster, new Uint8Array(64).fill(1));
    expect(stats.lightnessSpread).toBeGreaterThan(5);
  });
});
