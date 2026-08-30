import { describe, expect, it } from 'vitest';
import { solid } from '../test/raster';
import { FACE_WIDTH, TRUTH, notAFace, syntheticFace } from '../test/face';
import {
  boundsOf,
  close,
  dilate,
  distance,
  erode,
  largestBlob,
  locateFace,
  secondMoments,
  skinMaskAdaptive,
} from './geometry';

/** Scale from fixture pixels to the working resolution the finder reports in. */
function scaleOf(width: number): number {
  return width / FACE_WIDTH;
}

describe('skin gate', () => {
  it('accepts skin and rejects a wall', () => {
    expect(skinMaskAdaptive(solid(20, 20, { r: 224, g: 172, b: 140 })).coverage).toBe(1);
    expect(skinMaskAdaptive(solid(20, 20, { r: 40, g: 90, b: 200 })).coverage).toBe(0);
  });

  /**
   * The fixed gate loses deeply pigmented skin at the luma floor. The fallback
   * is the whole reason the adaptive version exists, and this is the case that
   * would otherwise report "no face found" to a whole group of people.
   */
  it('falls back to the wide rule for a deeply pigmented subject', () => {
    const deep = solid(20, 20, { r: 74, g: 52, b: 42 });
    expect(skinMaskAdaptive(deep).coverage).toBeGreaterThan(0.9);
  });
});

describe('morphology', () => {
  const width = 9;
  const height = 9;

  function withCentre(): Uint8Array {
    const mask = new Uint8Array(width * height);
    mask[4 * width + 4] = 1;
    return mask;
  }

  it('grows and shrinks by the same amount', () => {
    const grown = dilate(withCentre(), width, height, 1);
    expect(count(grown)).toBe(5);
    expect(count(erode(grown, width, height, 1))).toBe(1);
  });

  it('closes a hole without changing the outline', () => {
    const mask = new Uint8Array(width * height).fill(1);
    mask[4 * width + 4] = 0;
    const closed = close(mask, width, height, 1);
    expect(closed[4 * width + 4]).toBe(1);
    expect(count(closed)).toBe(width * height);
  });

  function count(mask: Uint8Array): number {
    let total = 0;
    for (const value of mask) total += value;
    return total;
  }
});

describe('largest blob', () => {
  it('keeps the big region and drops the speck', () => {
    const width = 10;
    const mask = new Uint8Array(100);
    for (let y = 1; y < 6; y += 1) for (let x = 1; x < 6; x += 1) mask[y * width + x] = 1;
    mask[9 * width + 9] = 1;

    const blob = largestBlob(mask, width, 10);
    expect(blob.area).toBe(25);
    expect(blob.mask[9 * width + 9]).toBe(0);
  });

  it('returns nothing for an empty mask', () => {
    expect(largestBlob(new Uint8Array(100), 10, 10).area).toBe(0);
    expect(boundsOf(new Uint8Array(100), 10, 10).width).toBe(0);
  });
});

describe('second moments', () => {
  it('finds the centre and the long axis of a tall blob', () => {
    const width = 21;
    const height = 41;
    const mask = new Uint8Array(width * height);
    for (let y = 10; y < 30; y += 1) for (let x = 8; x < 13; x += 1) mask[y * width + x] = 1;

    const moments = secondMoments(mask, width);
    expect(moments.centre.x).toBeCloseTo(10, 0);
    expect(moments.centre.y).toBeCloseTo(19.5, 0);
    expect(moments.semiMajor).toBeGreaterThan(moments.semiMinor);
  });
});

describe('locating a face', () => {
  it('reports nothing when there is no face', () => {
    const geometry = locateFace(notAFace());
    expect(geometry.found).toBe(false);
    expect(geometry.confidence).toBe(0);
  });

  it('finds the face and recovers the interocular distance', () => {
    const geometry = locateFace(syntheticFace());
    expect(geometry.found).toBe(true);
    expect(geometry.estimated).toBe(false);

    const scale = scaleOf(geometry.width);
    const expected = 2 * TRUTH.eyeOffset * scale;
    // Within 5% of where the eyes were actually drawn.
    expect(Math.abs(geometry.interocular - expected) / expected).toBeLessThan(0.05);
  });

  it('recovers the mouth position', () => {
    const geometry = locateFace(syntheticFace());
    const scale = scaleOf(geometry.width);
    expect(Math.abs(geometry.mouth.y - TRUTH.mouthY * scale)).toBeLessThan(
      geometry.interocular * 0.12,
    );
  });

  it('puts the eyes either side of the centre line, level with each other', () => {
    const geometry = locateFace(syntheticFace());
    expect(geometry.leftEye.x).toBeLessThan(geometry.rightEye.x);
    expect(Math.abs(geometry.roll)).toBeLessThan(4);
  });

  it('puts the mouth below the eyes and the chin below the mouth', () => {
    const geometry = locateFace(syntheticFace());
    const eyeY = (geometry.leftEye.y + geometry.rightEye.y) / 2;
    expect(geometry.mouth.y).toBeGreaterThan(eyeY);
    expect(geometry.chin.y).toBeGreaterThan(geometry.mouth.y);
    expect(geometry.noseTip.y).toBeGreaterThan(eyeY);
    expect(geometry.noseTip.y).toBeLessThan(geometry.mouth.y);
  });

  it('is confident about a clean frontal frame', () => {
    expect(locateFace(syntheticFace()).confidence).toBeGreaterThan(0.7);
  });

  /**
   * The skin-only mask is what every colour and texture measurement runs on, so
   * the eyes and mouth being holes in it is load-bearing rather than cosmetic.
   */
  it('leaves the eyes as holes in the skin-only mask', () => {
    const geometry = locateFace(syntheticFace());
    const index = Math.round(geometry.leftEye.y) * geometry.width + Math.round(geometry.leftEye.x);
    expect(geometry.mask[index]).toBe(1);
    expect(geometry.skinOnly[index]).toBe(0);
  });

  it('carries the raster its own masks belong to', () => {
    const geometry = locateFace(syntheticFace());
    expect(geometry.working.width).toBe(geometry.width);
    expect(geometry.working.height).toBe(geometry.height);
    expect(geometry.mask.length).toBe(geometry.width * geometry.height);
  });

  it('finds a deeply pigmented face as readily as a pale one', () => {
    const deep = locateFace(syntheticFace({ toneScale: 0.45 }));
    expect(deep.found).toBe(true);
    const pale = locateFace(syntheticFace());
    expect(Math.abs(deep.interocular - pale.interocular)).toBeLessThan(pale.interocular * 0.12);
  });

  it('measures distance between two points', () => {
    expect(distance({ x: 0, y: 0 }, { x: 3, y: 4 })).toBe(5);
  });
});
