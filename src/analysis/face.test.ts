import { describe, expect, it } from 'vitest';
import { measureFaceFrame, skinMask } from './face';
import { LESION, SKIN, addNoise, fillDisc, solid } from '../test/raster';

function faceWith(lesions: number, seed = 7): ReturnType<typeof solid> {
  const raster = solid(300, 300, SKIN);
  // Deterministic placement on a coarse grid, well inside the frame.
  let placed = 0;
  for (let row = 0; row < 6 && placed < lesions; row += 1) {
    for (let column = 0; column < 6 && placed < lesions; column += 1) {
      fillDisc(raster, 40 + column * 40 + (seed % 3), 40 + row * 40, 3.2, LESION);
      placed += 1;
    }
  }
  return raster;
}

describe('skin detection', () => {
  it('accepts a skin-toned frame', () => {
    const mask = skinMask(solid(20, 20, SKIN));
    expect(mask.every((value) => value === 1)).toBe(true);
  });

  it('rejects a blue wall', () => {
    const mask = skinMask(solid(20, 20, { r: 40, g: 90, b: 200 }));
    expect(mask.some((value) => value === 1)).toBe(false);
  });

  it('reports no measurement when there is no face in frame', () => {
    const result = measureFaceFrame(solid(200, 200, { r: 30, g: 60, b: 160 }));
    expect(result.found).toBe(false);
    expect(result.lesionCount).toBe(0);
  });
});

describe('lesion counting', () => {
  it('counts discrete blemishes', () => {
    const result = measureFaceFrame(faceWith(8));
    expect(result.found).toBe(true);
    expect(result.lesionCount).toBeGreaterThanOrEqual(6);
    expect(result.lesionCount).toBeLessThanOrEqual(10);
  });

  it('counts more when there are more', () => {
    expect(measureFaceFrame(faceWith(16)).lesionCount).toBeGreaterThan(
      measureFaceFrame(faceWith(4)).lesionCount,
    );
  });

  it('finds nothing on clear skin', () => {
    expect(measureFaceFrame(solid(300, 300, SKIN)).lesionCount).toBe(0);
  });
});

describe('redness', () => {
  it('rises with an inflamed complexion', () => {
    const calm = measureFaceFrame(solid(300, 300, { r: 214, g: 176, b: 152 }));
    const inflamed = measureFaceFrame(solid(300, 300, { r: 226, g: 150, b: 132 }));
    expect(inflamed.rednessIndex).toBeGreaterThan(calm.rednessIndex);
  });

  it('stays inside 0..100', () => {
    const extreme = measureFaceFrame(solid(300, 300, { r: 255, g: 130, b: 120 }));
    expect(extreme.rednessIndex).toBeGreaterThanOrEqual(0);
    expect(extreme.rednessIndex).toBeLessThanOrEqual(100);
  });
});

describe('texture', () => {
  it('scores smooth skin near the top of the range', () => {
    expect(measureFaceFrame(solid(300, 300, SKIN)).textureUniformity).toBeGreaterThan(90);
  });

  it('scores a rough frame lower than a smooth one', () => {
    const rough = measureFaceFrame(addNoise(solid(300, 300, SKIN), 14));
    const smooth = measureFaceFrame(solid(300, 300, SKIN));
    expect(rough.textureUniformity).toBeLessThan(smooth.textureUniformity);
  });
});

describe('determinism', () => {
  it('gives the same answer for the same frame every time', () => {
    const frame = faceWith(9);
    expect(measureFaceFrame(frame)).toEqual(measureFaceFrame(frame));
  });
});
