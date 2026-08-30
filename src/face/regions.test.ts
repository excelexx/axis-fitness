import { describe, expect, it } from 'vitest';
import { syntheticFace, notAFace } from '../test/face';
import { locateFace } from './geometry';
import {
  REGION_IDS,
  REGION_LABEL,
  REGION_SHAPES,
  T_ZONE,
  U_ZONE,
  areaOf,
  buildRegions,
  faceFrame,
  regionUsable,
  unionOf,
  usableRegions,
} from './regions';

const geometry = locateFace(syntheticFace());
const regions = buildRegions(geometry);

describe('the face-local frame', () => {
  it('puts the origin between the eyes with the eyes one unit apart', () => {
    const frame = faceFrame(geometry);
    const left = frame.toLocal(geometry.leftEye.x, geometry.leftEye.y);
    const right = frame.toLocal(geometry.rightEye.x, geometry.rightEye.y);
    expect(left.u).toBeCloseTo(-0.5, 1);
    expect(right.u).toBeCloseTo(0.5, 1);
    expect(Math.abs(left.v)).toBeLessThan(0.05);
  });

  it('round-trips a point through both directions', () => {
    const frame = faceFrame(geometry);
    const image = frame.toImage(0.3, -0.7);
    const local = frame.toLocal(image.x, image.y);
    expect(local.u).toBeCloseTo(0.3, 5);
    expect(local.v).toBeCloseTo(-0.7, 5);
  });

  it('scales the lower face by where the mouth actually is', () => {
    const frame = faceFrame(geometry);
    expect(frame.vScale).toBeGreaterThan(0.7);
    expect(frame.vScale).toBeLessThanOrEqual(1.5);
    expect(frame.vScaleUp).toBeGreaterThan(0.5);
  });
});

describe('region masks', () => {
  it('produces every region on a clean frontal frame', () => {
    expect(usableRegions(regions)).toHaveLength(REGION_IDS.length);
  });

  it('gives the left and right halves the same area', () => {
    const pairs = [
      ['cheekLeft', 'cheekRight'],
      ['periorbitalLeft', 'periorbitalRight'],
      ['jawLeft', 'jawRight'],
    ] as const;
    for (const [left, right] of pairs) {
      const difference = Math.abs(regions.areas[left] - regions.areas[right]);
      expect(difference).toBeLessThan(regions.areas[left] * 0.1);
    }
  });

  it('never puts one pixel in two regions that should not overlap', () => {
    const forehead = regions.masks.forehead;
    const chin = regions.masks.chin;
    for (let i = 0; i < forehead.length; i += 1) {
      expect(forehead[i] === 1 && chin[i] === 1).toBe(false);
    }
  });

  it('places the forehead above the eyes and the chin below the mouth', () => {
    const frame = regions.frame;
    const foreheadCentre = centroid(regions.masks.forehead, geometry.width);
    const chinCentre = centroid(regions.masks.chin, geometry.width);
    expect(frame.toLocal(foreheadCentre.x, foreheadCentre.y).v).toBeLessThan(0);
    expect(frame.toLocal(chinCentre.x, chinCentre.y).v).toBeGreaterThan(1);
  });

  it('keeps every region inside the face', () => {
    for (const id of REGION_IDS) {
      const mask = regions.masks[id];
      for (let i = 0; i < mask.length; i += 1) {
        if (mask[i] === 1) expect(geometry.skinOnly[i]).toBe(1);
      }
    }
  });

  /**
   * Lips pass a chrominance skin gate, so without an explicit cut-out the
   * perioral region straddles a hard red edge and reports a deep line on every
   * face. This is the check that the cut-out is actually happening.
   */
  it('excludes the mouth and the eyes by position', () => {
    const mouthIndex = Math.round(geometry.mouth.y) * geometry.width + Math.round(geometry.mouth.x);
    for (const id of REGION_IDS) expect(regions.masks[id][mouthIndex]).toBe(0);

    const eyeIndex =
      Math.round(geometry.leftEye.y) * geometry.width + Math.round(geometry.leftEye.x);
    for (const id of REGION_IDS) expect(regions.masks[id][eyeIndex]).toBe(0);
  });

  it('stays clear of the silhouette', () => {
    // Every region pixel should be inside the skin by at least the inset, so
    // no measurement sits on the boundary step to the background.
    const inset = Math.max(2, Math.round(regions.frame.unit / 25));
    const mask = regions.all;
    for (let i = 0; i < mask.length; i += 1) {
      if (mask[i] !== 1) continue;
      const x = i % geometry.width;
      expect(geometry.skinOnly[i - Math.min(x, inset)]).toBe(1);
    }
  });
});

describe('zones', () => {
  it('unions the T-zone and the U-zone without overlap', () => {
    const t = unionOf(regions, T_ZONE);
    const u = unionOf(regions, U_ZONE);
    expect(areaOf(t)).toBeGreaterThan(0);
    expect(areaOf(u)).toBeGreaterThan(0);
    for (let i = 0; i < t.length; i += 1) expect(t[i] === 1 && u[i] === 1).toBe(false);
  });

  it('has a label for every region', () => {
    for (const id of REGION_IDS) expect(REGION_LABEL[id].length).toBeGreaterThan(0);
  });

  it('defines a shape for every region', () => {
    for (const id of REGION_IDS) {
      const shape = REGION_SHAPES[id];
      expect(shape.ru).toBeGreaterThan(0);
      expect(shape.rv).toBeGreaterThan(0);
    }
  });
});

describe('when there is no face', () => {
  it('produces no usable regions', () => {
    const empty = buildRegions(locateFace(notAFace()));
    expect(usableRegions(empty)).toHaveLength(0);
    expect(empty.allArea).toBe(0);
    expect(regionUsable(empty, 'forehead')).toBe(false);
  });
});

function centroid(mask: Uint8Array, width: number): { x: number; y: number } {
  let sumX = 0;
  let sumY = 0;
  let count = 0;
  for (let i = 0; i < mask.length; i += 1) {
    if (mask[i] !== 1) continue;
    const x = i % width;
    sumX += x;
    sumY += (i - x) / width;
    count += 1;
  }
  return { x: sumX / Math.max(1, count), y: sumY / Math.max(1, count) };
}
