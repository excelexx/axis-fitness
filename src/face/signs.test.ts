import { describe, expect, it } from 'vitest';
import { emptyVector, type FeatureVector } from './featureSchema';
import {
  BAND_LABEL,
  SIGN_IDS,
  bandFor,
  describeDrivers,
  describeRegions,
  rankSigns,
  scoreSigns,
  severityOf,
  signById,
} from './signs';

function score(patch: Partial<FeatureVector> = {}, frameQuality = 0.9) {
  const vector = { ...emptyVector(), ...patch };
  return scoreSigns({ vector, missing: [], frameQuality });
}

describe('bands', () => {
  it('maps severity onto the four bands in order', () => {
    expect(bandFor(0)).toBe('clear');
    expect(bandFor(25)).toBe('mild');
    expect(bandFor(50)).toBe('moderate');
    expect(bandFor(95)).toBe('marked');
  });

  it('has a label for every band', () => {
    for (const band of ['clear', 'mild', 'moderate', 'marked'] as const) {
      expect(BAND_LABEL[band].length).toBeGreaterThan(0);
    }
  });
});

describe('scoring', () => {
  it('scores every sign, in range', () => {
    const scores = score();
    expect(scores).toHaveLength(SIGN_IDS.length);
    for (const entry of scores) {
      expect(entry.severity).toBeGreaterThanOrEqual(0);
      expect(entry.severity).toBeLessThanOrEqual(100);
      expect(entry.detail.length).toBeGreaterThan(0);
    }
  });

  /**
   * "Nothing wrong" is not an all-zero vector: a crisp jawline reads high, and
   * even tone reads high. This is what clear skin actually measures as.
   */
  it('reports nothing on skin with nothing wrong with it', () => {
    for (const entry of score({ jawlineDefinition: 0.9, evenness: 0.9 })) {
      expect(entry.band).toBe('clear');
    }
  });

  it('raises oiliness with T-zone shine', () => {
    const scores = score({
      shineTZone: 0.9,
      shineNose: 0.9,
      shineForehead: 0.9,
      shineIntensity: 0.8,
    });
    expect(severityOf(scores, 'oiliness')).toBeGreaterThan(50);
  });

  it('raises dryness with flaking, and measured oil argues against it', () => {
    const flaking = { flakeUZone: 0.9, flakeCheek: 0.9, roughnessCheek: 0.6 };
    const dry = severityOf(score(flaking), 'dryness');
    const oilyToo = severityOf(score({ ...flaking, shineUZone: 1 }), 'dryness');
    expect(dry).toBeGreaterThan(45);
    expect(oilyToo).toBeLessThan(dry);
  });

  /**
   * Dryness is missing lipid and dehydration is missing water. They take
   * opposite products and oily skin gets dehydrated all the time, so a score
   * that conflated them would send the wrong half of the shop.
   */
  it('separates dehydration from dryness', () => {
    const dehydrated = score({ microtextureU: 0.9, roughnessGlobal: 0.8, lineUnderEye: 0.5 });
    expect(severityOf(dehydrated, 'dehydration')).toBeGreaterThan(45);
    expect(severityOf(dehydrated, 'dryness')).toBeLessThan(30);

    const flaking = score({ flakeUZone: 0.9, flakeCheek: 0.9 });
    expect(severityOf(flaking, 'dryness')).toBeGreaterThan(severityOf(flaking, 'dehydration'));
  });

  /**
   * A permanently flushed face is not a reactive one. Reactivity is scored from
   * patchiness and vessels, never from how red the skin is.
   */
  it('separates reactivity from redness', () => {
    const evenlyRed = score({ erythemaGlobal: 0.9, erythemaCheek: 0.9, erythemaNose: 0.8 });
    expect(severityOf(evenlyRed, 'redness')).toBeGreaterThan(50);
    expect(severityOf(evenlyRed, 'sensitivity')).toBeLessThan(30);

    const patchy = score({ erythemaPatchiness: 0.9, vesselDensity: 0.8, erythemaSpread: 0.8 });
    expect(severityOf(patchy, 'sensitivity')).toBeGreaterThan(50);
  });

  it('separates the colour of a dark circle from the shape of a bag', () => {
    const colour = score({ underEyeDarkness: 0.9, underEyePigment: 0.8 });
    expect(severityOf(colour, 'darkCircles')).toBeGreaterThan(50);
    expect(severityOf(colour, 'eyeBags')).toBeLessThan(40);

    const shape = score({ eyebagShadow: 0.9, eyebagSharpness: 0.9 });
    expect(severityOf(shape, 'eyeBags')).toBeGreaterThan(50);
  });

  it('says which of the three causes an under-eye reading is', () => {
    expect(
      signById(score({ underEyePigment: 0.9, underEyeDarkness: 0.6 }), 'darkCircles')?.detail,
    ).toContain('pigment');
    expect(
      signById(score({ underEyeVascular: 0.9, underEyeDarkness: 0.6 }), 'darkCircles')?.detail,
    ).toContain('vascular');
  });

  it('reads a crisp jawline as no loss of definition', () => {
    expect(severityOf(score({ jawlineDefinition: 1 }), 'firmness')).toBeLessThan(20);
    expect(
      severityOf(score({ jawlineDefinition: 0, nasolabialDepth: 0.8 }), 'firmness'),
    ).toBeGreaterThan(50);
  });

  it('checks that forehead lines run the way forehead lines run', () => {
    const aligned = score({
      lineForeheadDensity: 0.8,
      lineForeheadAlignment: 0.9,
      lineForeheadLongest: 0.8,
    });
    const scattered = score({
      lineForeheadDensity: 0.8,
      lineForeheadAlignment: 0.1,
      lineForeheadLongest: 0.8,
    });
    expect(severityOf(aligned, 'foreheadLines')).toBeGreaterThan(
      severityOf(scattered, 'foreheadLines'),
    );
    expect(signById(scattered, 'foreheadLines')?.detail).toContain('not running the way');
  });
});

describe('confidence', () => {
  it('falls when the features a sign needs were not measurable', () => {
    const vector = { ...emptyVector(), shineTZone: 0.8 };
    const measured = scoreSigns({ vector, missing: [], frameQuality: 0.9 });
    const partial = scoreSigns({
      vector,
      missing: ['shineTZone', 'shineNose', 'shineForehead'],
      frameQuality: 0.9,
    });
    expect(severityOf(partial, 'oiliness')).toBe(severityOf(measured, 'oiliness'));
    expect(signById(partial, 'oiliness')?.confidence ?? 1).toBeLessThan(
      signById(measured, 'oiliness')?.confidence ?? 0,
    );
  });

  it('falls on a soft frame', () => {
    const sharp = signById(score({}, 0.95), 'oiliness')?.confidence ?? 0;
    const soft = signById(score({}, 0.2), 'oiliness')?.confidence ?? 1;
    expect(soft).toBeLessThan(sharp);
  });

  /**
   * Anything positioned off the eyes is only as good as the eye positions, so a
   * low landmark confidence has to reach those readings and no others.
   */
  it('falls for periorbital readings when the landmarks were uncertain', () => {
    const good = score({ landmarkConfidence: 1 });
    const poor = score({ landmarkConfidence: 0.1 });
    expect(signById(poor, 'darkCircles')?.confidence ?? 1).toBeLessThan(
      signById(good, 'darkCircles')?.confidence ?? 0,
    );
    // Oiliness does not depend on the eyes, so it is untouched.
    expect(signById(poor, 'oiliness')?.confidence).toBeCloseTo(
      signById(good, 'oiliness')?.confidence ?? 0,
      5,
    );
  });
});

describe('ranking', () => {
  it('leaves out anything in the clear band', () => {
    expect(rankSigns(score({ jawlineDefinition: 0.9, evenness: 0.9 }))).toHaveLength(0);
  });

  /**
   * Some signs invert their driver, so a frame that could not measure one
   * produces a mid-range severity out of no information. Presenting that as a
   * priority — above a real finding — is exactly the failure the confidence
   * floor exists to prevent.
   */
  it('does not offer an unsupported reading as something to act on', () => {
    const scores = scoreSigns({
      vector: emptyVector(),
      missing:
        [...SIGN_IDS].length > 0
          ? ['jawlineDefinition', 'nasolabialDepth', 'lineNasolabial', 'linePerioral']
          : [],
      frameQuality: 0.1,
    });
    expect(rankSigns(scores).some((entry) => entry.id === 'firmness')).toBe(false);
  });

  it('prefers a confident moderate reading over an unsupported marked one', () => {
    const vector = {
      ...emptyVector(),
      jawlineDefinition: 0.9,
      eyebagShadow: 1,
      eyebagSharpness: 1,
      shineTZone: 0.72,
      shineNose: 0.72,
      shineForehead: 0.7,
    };
    const scores = scoreSigns({
      vector,
      missing: ['eyebagShadow', 'eyebagSharpness', 'underEyeDarkness', 'underEyeLineDensity'],
      frameQuality: 0.9,
    });
    const ranked = rankSigns(scores, 3);
    expect(ranked[0]?.id).toBe('oiliness');
  });

  it('names the features that drove each reading', () => {
    const oiliness = signById(score({ shineTZone: 0.9, shineNose: 0.8 }), 'oiliness');
    expect(oiliness?.drivers.length).toBeGreaterThan(0);
    expect(describeDrivers(oiliness?.drivers ?? [])).toContain('shine');
    expect(describeRegions(oiliness?.regions ?? [])).toContain('Forehead');
  });
});
