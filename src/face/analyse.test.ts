import { describe, expect, it } from 'vitest';
import type { StoredFaceProfile } from '../domain/types';
import { notAFace, syntheticFace, type FaceOptions } from '../test/face';
import { blurRaster } from '../test/raster';
import { REGION_MAP_ORDER, analyseFace, rebuildAnalysis, seedWeights } from './analyse';
import { FEATURE_IDS, toArray } from './featureSchema';
import { REGION_IDS } from './regions';

function analyse(options: FaceOptions = {}, poses = ['front']) {
  return analyseFace({
    frames: poses.map((pose) => ({ pose, raster: syntheticFace(options) })),
  });
}

const baseline = analyse();
const oily = analyse({ shineT: 0.95 });
const lined = analyse({ foreheadLines: 0.95, crowsFeet: 0.95 });
const shadowed = analyse({ underEyeShadow: 0.95 });

describe('a scan that cannot be measured', () => {
  it('reports no reading with no frames', () => {
    const result = analyseFace({ frames: [] });
    expect(result.measured).toBe(false);
    expect(result.summary).toContain('No frames');
  });

  it('reports no face rather than a confident wrong answer', () => {
    const result = analyseFace({ frames: [{ pose: 'front', raster: notAFace() }] });
    expect(result.measured).toBe(false);
    expect(result.skinType).toBeNull();
    expect(result.routine).toBeNull();
  });

  /**
   * A warning alongside a skin type and a shopping list still puts a skin type
   * and a shopping list on the screen, and that is what people read. So the
   * gate returns first, with nothing else.
   */
  it('refuses a filtered frame outright rather than warning and continuing', () => {
    const result = analyseFace({
      frames: [{ pose: 'front', raster: syntheticFace({ grain: 0 }) }],
    });
    expect(result.blocked).toBe(true);
    expect(result.measured).toBe(false);
    expect(result.skinType).toBeNull();
    expect(result.routine).toBeNull();
    expect(result.reliability.some((finding) => finding.blocking)).toBe(true);
  });

  it('refuses a soft frame', () => {
    const soft = blurRaster(syntheticFace(), 5);
    const result = analyseFace({ frames: [{ pose: 'front', raster: soft }] });
    expect(result.blocked).toBe(true);
  });
});

describe('a scan that works', () => {
  it('produces a type, signs, a routine and a summary', () => {
    expect(baseline.measured).toBe(true);
    expect(baseline.skinType).not.toBeNull();
    expect(baseline.signs).toHaveLength(14);
    expect(baseline.routine).not.toBeNull();
    expect(baseline.headline.length).toBeGreaterThan(0);
    expect(baseline.summary.length).toBeGreaterThan(40);
  });

  it('reports the confidence the frames supported', () => {
    expect(baseline.confidence).toBeGreaterThan(0.4);
    expect(baseline.confidence).toBeLessThanOrEqual(1);
  });

  it('reports what each frame contributed', () => {
    const three = analyse({}, ['front', 'left 45°', 'right 45°']);
    expect(three.frames).toHaveLength(3);
    for (const frame of three.frames) {
      expect(frame.found).toBe(true);
      expect(frame.regionsUsed).toBeGreaterThan(8);
    }
  });

  it('maps the regions it measured', () => {
    expect(baseline.regionsUsed.length).toBeGreaterThan(10);
    for (const id of baseline.regionsUsed) expect(REGION_IDS).toContain(id);
    expect(REGION_MAP_ORDER).toHaveLength(REGION_IDS.length);
  });

  it('carries the feature vector the model actually saw', () => {
    expect(Object.keys(baseline.vector)).toHaveLength(FEATURE_IDS.length);
    expect(toArray(baseline.vector)).toHaveLength(FEATURE_IDS.length);
  });
});

describe('what the pipeline detects end to end', () => {
  it('sees the shine', () => {
    expect(severity(oily, 'oiliness')).toBeGreaterThan(severity(baseline, 'oiliness') + 15);
  });

  it('sees the lines', () => {
    expect(severity(lined, 'foreheadLines')).toBeGreaterThan(
      severity(baseline, 'foreheadLines') + 20,
    );
    expect(severity(lined, 'crowsFeet')).toBeGreaterThan(severity(baseline, 'crowsFeet'));
  });

  it('sees the under-eye shadow, and separates the circle from the bag', () => {
    expect(severity(shadowed, 'darkCircles')).toBeGreaterThan(
      severity(baseline, 'darkCircles') + 20,
    );
    expect(severity(shadowed, 'eyeBags')).toBeGreaterThan(severity(baseline, 'eyeBags'));
  });

  it('sees the breakouts', () => {
    expect(severity(analyse({ lesions: 18 }), 'breakouts')).toBeGreaterThan(
      severity(baseline, 'breakouts') + 8,
    );
  });

  it('sees the pores', () => {
    expect(severity(analyse({ pores: 0.9 }), 'pores')).toBeGreaterThan(
      severity(baseline, 'pores') + 20,
    );
  });

  it('offers the worst readings first', () => {
    for (const priority of lined.priorities) expect(priority.band).not.toBe('clear');
    const first = lined.priorities[0];
    expect(first?.severity ?? 0).toBeGreaterThanOrEqual(lined.priorities.at(-1)?.severity ?? 0);
  });

  it('recommends something aimed at what it found', () => {
    const routine = oily.routine;
    expect(routine).not.toBeNull();
    expect(routine?.shopping.length).toBeGreaterThan(2);
    expect(routine?.morning.some((step) => step.phase === 'protect')).toBe(true);
  });
});

describe('merging frames', () => {
  /**
   * Three angles should improve a measurement, not dilute it: a frame that
   * could not see a region has to contribute nothing rather than contribute a
   * neutral value.
   */
  it('agrees with a single frame when the frames are identical', () => {
    const one = analyse({ shineT: 0.9 });
    const three = analyse({ shineT: 0.9 }, ['front', 'left 45°', 'right 45°']);
    expect(Math.abs(severity(three, 'oiliness') - severity(one, 'oiliness'))).toBeLessThan(5);
  });

  it('ignores a frame with no face in it', () => {
    const mixed = analyseFace({
      frames: [
        { pose: 'front', raster: syntheticFace({ shineT: 0.9 }) },
        { pose: 'left 45°', raster: notAFace() },
      ],
    });
    expect(mixed.measured).toBe(true);
    expect(mixed.frames[1]?.found).toBe(false);
    const alone = analyse({ shineT: 0.9 });
    expect(Math.abs(severity(mixed, 'oiliness') - severity(alone, 'oiliness'))).toBeLessThan(5);
  });
});

describe('rebuilding from a stored profile', () => {
  function profileOf(): StoredFaceProfile {
    return {
      code: oily.skinType?.code ?? '????',
      primary: oily.skinType?.primary ?? 'normal',
      confidence: oily.skinType?.primaryConfidence ?? 0.5,
      severities: {},
      features: toArray(oily.vector),
    };
  }

  it('recovers the same type and the same readings', () => {
    const rebuilt = rebuildAnalysis(profileOf());
    expect(rebuilt.measured).toBe(true);
    expect(rebuilt.skinType?.code).toBe(oily.skinType?.code);
    expect(severity(rebuilt, 'oiliness')).toBe(severity(oily, 'oiliness'));
  });

  it('rebuilds the routine rather than storing a stale one', () => {
    expect(rebuildAnalysis(profileOf()).routine?.shopping.length).toBeGreaterThan(0);
  });

  /** The photographs may be gone, so the region map cannot come back. */
  it('reports the regions as unmeasured rather than inventing them', () => {
    expect(rebuildAnalysis(profileOf()).regionsUsed).toHaveLength(0);
  });

  it('refuses a profile from an older feature layout', () => {
    const stale = rebuildAnalysis({ ...profileOf(), features: [0.5, 0.5, 0.5] });
    expect(stale.measured).toBe(false);
    expect(stale.summary).toContain('older version');
  });
});

describe('the shipped model', () => {
  it('loads once and matches the extractor width', () => {
    expect(seedWeights().type.shape.inputs).toBe(FEATURE_IDS.length);
    expect(seedWeights()).toBe(seedWeights());
  });
});

function severity(analysis: ReturnType<typeof analyse>, id: string): number {
  return analysis.signs.find((sign) => sign.id === id)?.severity ?? 0;
}
