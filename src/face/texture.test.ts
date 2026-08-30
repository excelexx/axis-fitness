import { describe, expect, it } from 'vitest';
import { luma } from '../analysis/pixels';
import { mulberry32 } from '../lib/prng';
import { solid } from '../test/raster';
import {
  angleDifference,
  bandPass,
  gaussianBlur,
  labelBlobs,
  measureLines,
  measurePores,
  measureSpecular,
  multiScaleRidges,
  percentile,
  ridgeFilter,
} from './texture';

const WIDTH = 96;
const HEIGHT = 96;

function fullMask(): Uint8Array {
  return new Uint8Array(WIDTH * HEIGHT).fill(1);
}

function flat(value: number): Float32Array {
  return new Float32Array(WIDTH * HEIGHT).fill(value);
}

/** A field with dark horizontal creases at a given depth and spacing. */
function horizontalLines(depth: number, spacing = 16, thickness = 3): Float32Array {
  const field = flat(180);
  for (let y = 0; y < HEIGHT; y += 1) {
    if (y % spacing >= thickness) continue;
    for (let x = 0; x < WIDTH; x += 1) field[y * WIDTH + x] = 180 - depth;
  }
  return field;
}

describe('gaussian blur', () => {
  it('leaves a constant field alone', () => {
    const out = gaussianBlur(flat(120), WIDTH, HEIGHT, 2);
    expect(out[WIDTH * 48 + 48]).toBeCloseTo(120, 3);
  });

  it('reduces the spread of noise', () => {
    const random = mulberry32(4);
    const field = new Float32Array(WIDTH * HEIGHT);
    for (let i = 0; i < field.length; i += 1) field[i] = 120 + (random() - 0.5) * 60;
    expect(spread(gaussianBlur(field, WIDTH, HEIGHT, 3))).toBeLessThan(spread(field) / 2);
  });

  it('returns a copy when sigma is zero', () => {
    const source = flat(50);
    const out = gaussianBlur(source, WIDTH, HEIGHT, 0);
    expect(out).not.toBe(source);
    expect(out[0]).toBe(50);
  });
});

describe('band pass', () => {
  it('removes a constant offset', () => {
    const out = bandPass(flat(200), WIDTH, HEIGHT, 2);
    expect(Math.abs(out[WIDTH * 48 + 48] ?? 0)).toBeLessThan(0.01);
  });
});

describe('ridge filter', () => {
  /**
   * The property that matters most: a smooth surface has to come back near
   * zero. Frangi's own normalisation divides by the frame's largest response,
   * which on a flat surface promotes the largest speck of noise to a strong
   * ridge — so without the absolute floor every face measures as lined.
   */
  it('returns almost nothing on a smooth surface', () => {
    const random = mulberry32(9);
    const field = new Float32Array(WIDTH * HEIGHT);
    for (let i = 0; i < field.length; i += 1) field[i] = 180 + (random() - 0.5) * 4;

    const ridges = ridgeFilter(field, WIDTH, HEIGHT, 2);
    expect(mean(ridges.strength)).toBeLessThan(0.05);
  });

  it('responds to a dark crease', () => {
    const ridges = ridgeFilter(horizontalLines(40), WIDTH, HEIGHT, 2);
    expect(mean(ridges.strength)).toBeGreaterThan(0.08);
  });

  it('responds more to a deeper crease', () => {
    const shallow = mean(ridgeFilter(horizontalLines(8), WIDTH, HEIGHT, 2).strength);
    const deep = mean(ridgeFilter(horizontalLines(45), WIDTH, HEIGHT, 2).strength);
    expect(deep).toBeGreaterThan(shallow);
  });

  it('ignores a bright ridge, which is a highlight rather than a crease', () => {
    const field = flat(140);
    for (let y = 20; y < 23; y += 1) {
      for (let x = 0; x < WIDTH; x += 1) field[y * WIDTH + x] = 210;
    }
    const ridges = ridgeFilter(field, WIDTH, HEIGHT, 2);
    // The bright band itself contributes nothing; only its dark shoulders can.
    expect(ridges.strength[21 * WIDTH + 48] ?? 0).toBe(0);
  });

  it('takes the strongest response across scales', () => {
    const single = mean(ridgeFilter(horizontalLines(30), WIDTH, HEIGHT, 2).strength);
    const multi = mean(multiScaleRidges(horizontalLines(30), WIDTH, HEIGHT, [1, 2, 4]).strength);
    expect(multi).toBeGreaterThanOrEqual(single * 0.95);
  });
});

describe('line orientation', () => {
  it('reports horizontal lines as aligned with horizontal', () => {
    const ridges = multiScaleRidges(horizontalLines(40), WIDTH, HEIGHT, [1.5, 2.5]);
    const along = measureLines(ridges, fullMask(), WIDTH, 0, Math.PI / 5, 20);
    const across = measureLines(ridges, fullMask(), WIDTH, Math.PI / 2, Math.PI / 5, 20);
    expect(along.alignment).toBeGreaterThan(across.alignment);
    expect(along.alignment).toBeGreaterThan(0.7);
  });

  it('measures the reach of a line that crosses the region', () => {
    const ridges = multiScaleRidges(horizontalLines(40), WIDTH, HEIGHT, [1.5, 2.5]);
    const measured = measureLines(ridges, fullMask(), WIDTH, 0, Math.PI / 5, 20);
    // The lines span the full 96 pixels, which is 4.8 units of 20.
    expect(measured.longest).toBeGreaterThan(3);
  });

  it('returns nothing for an empty region', () => {
    const ridges = multiScaleRidges(horizontalLines(40), WIDTH, HEIGHT, [2]);
    const measured = measureLines(ridges, new Uint8Array(WIDTH * HEIGHT), WIDTH, 0, 1, 20);
    expect(measured.density).toBe(0);
  });

  it('folds angles so opposite directions are the same orientation', () => {
    expect(angleDifference(0, Math.PI)).toBeCloseTo(0, 6);
    expect(angleDifference(0, Math.PI / 2)).toBeCloseTo(Math.PI / 2, 6);
  });
});

describe('specular highlights', () => {
  /**
   * Skin grain raises the minimum channel one pixel at a time, and sebum raises
   * it over a patch. Telling those apart is the difference between "matte but
   * textured" and "oily", which is the most consequential call this measurement
   * makes.
   */
  it('does not mistake grain for a sebum film', () => {
    const random = mulberry32(3);
    const raster = solid(WIDTH, HEIGHT, { r: 218, g: 168, b: 140 });
    for (let p = 0; p < raster.data.length; p += 4) {
      const jitter = (random() - 0.5) * 26;
      raster.data[p] = (raster.data[p] ?? 0) + jitter;
      raster.data[p + 1] = (raster.data[p + 1] ?? 0) + jitter;
      raster.data[p + 2] = (raster.data[p + 2] ?? 0) + jitter;
    }
    expect(measureSpecular(raster, fullMask(), WIDTH, HEIGHT, 40).coverage).toBeLessThan(0.12);
  });

  it('finds a film covering part of the region', () => {
    const raster = solid(WIDTH, HEIGHT, { r: 218, g: 168, b: 140 });
    for (let y = 10; y < 50; y += 1) {
      for (let x = 10; x < 80; x += 1) {
        const p = (y * WIDTH + x) * 4;
        raster.data[p] = (raster.data[p] ?? 0) + 30;
        raster.data[p + 1] = (raster.data[p + 1] ?? 0) + 34;
        raster.data[p + 2] = (raster.data[p + 2] ?? 0) + 38;
      }
    }
    const measured = measureSpecular(raster, fullMask(), WIDTH, HEIGHT, 40);
    expect(measured.coverage).toBeGreaterThan(0.15);
    expect(measured.intensity).toBeGreaterThan(0);
  });

  it('reports nothing on a flat matte surface', () => {
    const flatSkin = solid(WIDTH, HEIGHT, { r: 218, g: 168, b: 140 });
    expect(measureSpecular(flatSkin, fullMask(), WIDTH, HEIGHT, 40).coverage).toBe(0);
  });

  it('needs enough pixels to say anything', () => {
    const mask = new Uint8Array(WIDTH * HEIGHT);
    mask[0] = 1;
    const raster = solid(WIDTH, HEIGHT, { r: 218, g: 168, b: 140 });
    expect(measureSpecular(raster, mask, WIDTH, HEIGHT, 40).coverage).toBe(0);
  });
});

describe('pores', () => {
  it('finds nothing on smooth skin', () => {
    const raster = solid(WIDTH, HEIGHT, { r: 218, g: 168, b: 140 });
    const measured = measurePores(luma(raster), fullMask(), WIDTH, HEIGHT, 60);
    expect(measured.density).toBe(0);
  });

  it('counts small dark round openings', () => {
    const field = flat(180);
    let placed = 0;
    for (let y = 8; y < HEIGHT - 8; y += 9) {
      for (let x = 8; x < WIDTH - 8; x += 9) {
        for (const [dx, dy] of [
          [0, 0],
          [1, 0],
          [0, 1],
          [1, 1],
        ] as const) {
          field[(y + dy) * WIDTH + (x + dx)] = 150;
        }
        placed += 1;
      }
    }
    expect(placed).toBeGreaterThan(50);
    expect(measurePores(field, fullMask(), WIDTH, HEIGHT, 60).density).toBeGreaterThan(0);
  });
});

describe('blob labelling', () => {
  it('rejects blobs outside the size gate', () => {
    const mask = new Uint8Array(WIDTH * HEIGHT);
    mask[10 * WIDTH + 10] = 1;
    for (let y = 20; y < 30; y += 1) for (let x = 20; x < 30; x += 1) mask[y * WIDTH + x] = 1;

    expect(labelBlobs(mask, WIDTH, HEIGHT, 4, 200)).toHaveLength(1);
    expect(labelBlobs(mask, WIDTH, HEIGHT, 4, 20)).toHaveLength(0);
  });

  it('rejects an elongated blob when roundness is required', () => {
    const mask = new Uint8Array(WIDTH * HEIGHT);
    for (let x = 10; x < 60; x += 1) mask[30 * WIDTH + x] = 1;

    expect(labelBlobs(mask, WIDTH, HEIGHT, 4, 400)).toHaveLength(1);
    expect(labelBlobs(mask, WIDTH, HEIGHT, 4, 400, 2.5)).toHaveLength(0);
  });

  it('measures elongation as the ratio of the longer side to the shorter', () => {
    const mask = new Uint8Array(WIDTH * HEIGHT);
    for (let y = 10; y < 14; y += 1) for (let x = 10; x < 30; x += 1) mask[y * WIDTH + x] = 1;
    const blob = labelBlobs(mask, WIDTH, HEIGHT, 4, 400)[0];
    expect(blob?.elongation).toBeCloseTo(5, 1);
  });
});

describe('percentile', () => {
  it('returns the ends and the middle', () => {
    const values = [1, 2, 3, 4, 5];
    expect(percentile(values, 0)).toBe(1);
    expect(percentile(values, 1)).toBe(5);
    expect(percentile(values, 0.5)).toBe(3);
  });

  it('returns zero for nothing', () => {
    expect(percentile([], 0.5)).toBe(0);
  });
});

function mean(values: Float32Array): number {
  let sum = 0;
  for (let i = 0; i < values.length; i += 1) sum += values[i] ?? 0;
  return sum / values.length;
}

function spread(values: Float32Array): number {
  const average = mean(values);
  let acc = 0;
  for (let i = 0; i < values.length; i += 1) acc += ((values[i] ?? 0) - average) ** 2;
  return Math.sqrt(acc / values.length);
}
