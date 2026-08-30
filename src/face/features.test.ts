import { describe, expect, it } from 'vitest';
import { notAFace, syntheticFace, type FaceOptions } from '../test/face';
import { FEATURE_IDS, FEATURE_META, emptyVector, fromArray, toArray } from './featureSchema';
import { extractFeatures } from './features';
import { locateFace } from './geometry';
import { buildRegions } from './regions';

/** Extraction is the expensive step, so each variant is computed once. */
function featuresOf(options: FaceOptions = {}) {
  const geometry = locateFace(syntheticFace(options));
  return extractFeatures(geometry, buildRegions(geometry));
}

const base = featuresOf();
const shiny = featuresOf({ shineT: 0.9 });
const lined = featuresOf({ foreheadLines: 0.9, crowsFeet: 0.9 });
const shadowed = featuresOf({ underEyeShadow: 0.9 });
const porous = featuresOf({ pores: 0.9 });
const spotted = featuresOf({ spots: 26 });
const inflamed = featuresOf({ lesions: 16 });
const flaky = featuresOf({ flaking: 0.9 });

describe('the feature contract', () => {
  it('describes every feature it produces', () => {
    for (const id of FEATURE_IDS) {
      expect(FEATURE_META[id].label.length).toBeGreaterThan(0);
      expect(FEATURE_META[id].high.length).toBeGreaterThan(0);
    }
  });

  it('round-trips through the array form the model consumes', () => {
    const vector = emptyVector();
    vector.shineTZone = 0.75;
    vector.evenness = 0.25;
    const restored = fromArray(toArray(vector));
    expect(restored.shineTZone).toBe(0.75);
    expect(restored.evenness).toBe(0.25);
  });

  it('keeps every value inside 0..1', () => {
    for (const id of FEATURE_IDS) {
      expect(base.vector[id]).toBeGreaterThanOrEqual(0);
      expect(base.vector[id]).toBeLessThanOrEqual(1);
    }
  });
});

describe('when there is no face', () => {
  it('marks everything missing rather than reporting zeros as measurements', () => {
    const geometry = locateFace(notAFace());
    const extraction = extractFeatures(geometry, buildRegions(geometry));
    expect(extraction.missing).toHaveLength(FEATURE_IDS.length);
    expect(extraction.regionsUsed).toHaveLength(0);
  });
});

describe('shine', () => {
  it('is near nothing on a matte face', () => {
    expect(base.vector.shineTZone).toBeLessThan(0.12);
  });

  it('rises where the sebum actually is', () => {
    expect(shiny.vector.shineTZone).toBeGreaterThan(base.vector.shineTZone + 0.2);
    expect(shiny.vector.shineForehead).toBeGreaterThan(0.2);
    expect(shiny.vector.shineNose).toBeGreaterThan(0.2);
  });

  /**
   * The T:U ratio is the feature that survives a change of lighting, because
   * both zones move together under a brighter bulb. It is what separates
   * combination skin from uniformly oily skin.
   */
  it('separates a shiny T-zone from a uniformly shiny face', () => {
    const uniform = featuresOf({ shineT: 0.9, shineU: 0.9 });
    expect(shiny.vector.shineRatio).toBeGreaterThan(uniform.vector.shineRatio);
  });
});

describe('lines', () => {
  it('finds nothing on a smooth forehead', () => {
    expect(base.vector.lineForeheadDensity).toBeLessThan(0.06);
  });

  it('finds horizontal creases and reports them as horizontal', () => {
    expect(lined.vector.lineForeheadDensity).toBeGreaterThan(0.15);
    expect(lined.vector.lineForeheadAlignment).toBeGreaterThan(0.5);
    expect(lined.vector.lineForeheadLongest).toBeGreaterThan(0.4);
  });

  it('finds radiating lines at the eye corners', () => {
    expect(lined.vector.lineCrowsFeet).toBeGreaterThan(base.vector.lineCrowsFeet);
    expect(lined.vector.lineCrowsFeetLongest).toBeGreaterThan(0.15);
  });
});

describe('the periorbital split', () => {
  it('reports no shadow when there is none', () => {
    expect(base.vector.underEyeDarkness).toBeLessThan(0.1);
  });

  /**
   * Dark circles are three different things wearing one name. The routine for
   * pigment is not the routine for congestion, and nothing shifts a shadow cast
   * by a bag, so the split is the point rather than a detail.
   */
  it('measures darkness, vascular tone and pigment separately', () => {
    expect(shadowed.vector.underEyeDarkness).toBeGreaterThan(0.3);
    expect(shadowed.vector.underEyeVascular).toBeGreaterThan(0.2);
    expect(shadowed.vector.eyebagShadow).toBeGreaterThan(base.vector.eyebagShadow);
  });

  it('finds the two sides equally dark on a symmetric face', () => {
    expect(shadowed.vector.underEyeAsymmetry).toBeLessThan(0.25);
  });
});

describe('pores, marks and breakouts', () => {
  it('counts pores only where there are pores', () => {
    expect(base.vector.poreDensityNose).toBeLessThan(0.1);
    expect(porous.vector.poreCoverageTZone).toBeGreaterThan(base.vector.poreCoverageTZone);
  });

  it('counts flat marks as pigment', () => {
    expect(spotted.vector.spotDensity).toBeGreaterThan(base.vector.spotDensity);
    expect(spotted.vector.evenness).toBeLessThanOrEqual(base.vector.evenness);
  });

  it('counts inflamed spots as lesions rather than as marks', () => {
    expect(inflamed.vector.lesionDensityTZone).toBeGreaterThan(
      base.vector.lesionDensityTZone + 0.1,
    );
  });

  /**
   * A crease is long and thin and a mark is round. Without the shape gate a
   * lined forehead is reported as a field of hyperpigmentation, which would
   * then be treated with the wrong ingredient entirely.
   */
  it('does not count a wrinkle as a pigmented mark', () => {
    expect(lined.vector.spotDensity).toBeLessThan(0.25);
  });
});

describe('dryness', () => {
  it('reads flaking as scale rather than as inflammation', () => {
    expect(flaky.vector.flakeUZone).toBeGreaterThanOrEqual(base.vector.flakeUZone);
    expect(flaky.vector.roughnessCheek).toBeGreaterThan(base.vector.roughnessCheek);
    // Achromatic scale must not be mistaken for a red papule.
    expect(flaky.vector.lesionDensityUZone).toBeLessThan(0.25);
  });
});

describe('capture quality features', () => {
  it('reports a clean frame as clean', () => {
    expect(base.vector.colourCast).toBeLessThan(0.4);
    expect(base.vector.landmarkConfidence).toBeGreaterThan(0.6);
  });

  /**
   * Skin is not grey, so a grey-world cast estimate reports a heavy cast on
   * every correctly exposed photograph of a face. Measuring against the skin
   * locus instead is what makes this feature mean anything.
   */
  it('does not call a dark complexion a colour cast', () => {
    const deep = featuresOf({ toneScale: 0.5 });
    expect(deep.vector.colourCast).toBeLessThan(0.5);
  });
});

describe('region readings', () => {
  it('reports every region it measured, for the face map', () => {
    expect(base.regionsUsed.length).toBeGreaterThan(12);
    expect(Object.keys(base.regionReadings).length).toBe(base.regionsUsed.length);
  });

  it('puts the shine where it was painted', () => {
    const forehead = shiny.regionReadings.forehead;
    const chin = shiny.regionReadings.chin;
    expect(forehead?.shine ?? 0).toBeGreaterThan(chin?.shine ?? 1);
  });
});
