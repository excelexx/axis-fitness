import { describe, expect, it } from 'vitest';
import { analyseScan } from './scan';
import { LESION, SKIN, blurRaster, fillDisc, silhouette, solid } from '../test/raster';

function bodyProfile(t: number): number {
  if (t < 0.13) return 50;
  if (t < 0.26) return 100;
  if (t < 0.38) return 80;
  if (t < 0.52) return 70;
  if (t < 0.75) return 55;
  if (t < 0.92) return 45;
  return 30;
}

const rear = {
  pose: 'rear',
  raster: silhouette({ width: 300, height: 600, top: 40, bottom: 560, profile: bodyProfile }),
};
const front = {
  pose: 'front',
  raster: silhouette({ width: 300, height: 600, top: 40, bottom: 560, profile: bodyProfile }),
};

describe('body scan', () => {
  it('measures in centimetres once calibrated', () => {
    const result = analyseScan({
      module: 'body',
      frames: [rear, front],
      calibration: { pixelsPerCm: 0.5, setAt: 0 },
    });
    expect(result.measured).toBe(true);
    expect(result.values.calfLeft).toBeGreaterThan(20);
    expect(result.values.waist).toBeGreaterThan(result.values.calfLeft ?? 0);
    expect(result.values.calfWaistIndex).toBeGreaterThan(0);
  });

  it('withholds centimetres and says so when there is no calibration', () => {
    const result = analyseScan({ module: 'body', frames: [rear, front] });
    expect(result.measured).toBe(true);
    expect(result.warnings.join(' ')).toContain('Not calibrated');
    // The ratio is still real, because pixel units cancel.
    expect(result.values.calfWaistIndex).toBeCloseTo(45 / 70, 1);
  });

  it('records no measurement when there is no subject', () => {
    const empty = { pose: 'rear', raster: solid(300, 600, { r: 240, g: 240, b: 240 }) };
    const result = analyseScan({ module: 'body', frames: [empty] });
    expect(result.measured).toBe(false);
    expect(result.values.calfLeft).toBeUndefined();
    expect(result.confidence).toBeLessThanOrEqual(0.25);
    expect(result.warnings.join(' ')).toContain('No subject found');
  });

  it('warns about a soft frame', () => {
    const soft = { pose: 'rear', raster: blurRaster(rear.raster, 5) };
    const result = analyseScan({ module: 'body', frames: [soft, front] });
    expect(result.warnings.join(' ')).toMatch(/soft/u);
  });

  it('reports the lighting change against yesterday', () => {
    const dim = {
      pose: 'rear',
      raster: silhouette({
        width: 300,
        height: 600,
        top: 40,
        bottom: 560,
        profile: bodyProfile,
        background: { r: 148, g: 148, b: 152 },
      }),
    };
    const result = analyseScan({ module: 'body', frames: [dim], reference: [rear.raster] });
    expect(result.lightDelta).toBeLessThan(0);
    expect(result.warnings.join(' ')).toMatch(/Light is down/u);
  });
});

describe('face scan', () => {
  function faceFrame(pose: string, lesions: number) {
    const raster = solid(300, 300, SKIN);
    for (let i = 0; i < lesions; i += 1) {
      fillDisc(raster, 50 + (i % 5) * 45, 60 + Math.floor(i / 5) * 45, 3.2, LESION);
    }
    return { pose, raster };
  }

  it('measures the four skin metrics and the inflammation index', () => {
    const result = analyseScan({
      module: 'face',
      frames: [faceFrame('front', 7), faceFrame('left 45°', 6), faceFrame('right 45°', 6)],
    });
    expect(result.measured).toBe(true);
    expect(result.values.lesionCount).toBeGreaterThan(0);
    expect(result.values.inflammationIndex).toBeGreaterThan(0);
    expect(result.values.inflammationIndex).toBeLessThanOrEqual(100);
    expect(result.zones).toBeDefined();
  });

  it('does not triple-count the same lesion across three angles', () => {
    const single = analyseScan({ module: 'face', frames: [faceFrame('front', 9)] });
    const triple = analyseScan({
      module: 'face',
      frames: [faceFrame('front', 9), faceFrame('left 45°', 9), faceFrame('right 45°', 9)],
    });
    expect(triple.values.lesionCount).toBe(single.values.lesionCount);
  });

  it('records no measurement when there is no face', () => {
    const result = analyseScan({
      module: 'face',
      frames: [{ pose: 'front', raster: solid(300, 300, { r: 20, g: 60, b: 180 }) }],
    });
    expect(result.measured).toBe(false);
    expect(result.warnings.join(' ')).toContain('No skin found');
  });
});

describe('empty capture', () => {
  it('is refused outright', () => {
    const result = analyseScan({ module: 'body', frames: [] });
    expect(result.measured).toBe(false);
    expect(result.confidence).toBe(0);
  });
});
