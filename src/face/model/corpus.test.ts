import { describe, expect, it } from 'vitest';
import { mulberry32 } from '../../lib/prng';
import { FEATURE_IDS, fromArray } from '../featureSchema';
import { HEAD_CLASSES, HEAD_IDS } from './classifier';
import {
  LABEL_RULES,
  classCounts,
  classWeights,
  drawLatents,
  featuresFor,
  generateCorpus,
  labelOf,
  observe,
  type Latents,
} from './corpus';

const corpus = generateCorpus({ size: 600, seed: 42 });

function latents(patch: Partial<Latents>): Latents {
  return {
    sebumT: 0.4,
    sebumU: 0.4,
    dryness: 0.3,
    reactivity: 0.3,
    pigmentBurden: 0.3,
    ageing: 0.3,
    tone: 0.5,
    lesions: 0.2,
    fatigue: 0.3,
    lighting: 0.5,
    softness: 0.2,
    cast: 0.1,
    landmarkQuality: 0.85,
    ...patch,
  };
}

describe('the label rule', () => {
  it('calls uniformly oily skin oily', () => {
    expect(labelOf(latents({ sebumT: 0.8, sebumU: 0.8 })).type).toBe(0);
  });

  it('calls a dry barrier with no oil dry', () => {
    expect(labelOf(latents({ sebumT: 0.2, sebumU: 0.15, dryness: 0.7 })).type).toBe(1);
  });

  it('calls an oily centre with a dry outer face combination', () => {
    expect(labelOf(latents({ sebumT: 0.75, sebumU: 0.2, dryness: 0.4 })).type).toBe(2);
  });

  it('calls the middle of the range balanced', () => {
    expect(labelOf(latents({ sebumT: 0.45, sebumU: 0.45, dryness: 0.25 })).type).toBe(3);
  });

  it('reads the other three axes straight off their thresholds', () => {
    expect(labelOf(latents({ reactivity: LABEL_RULES.sensitive + 0.1 })).sensitivity).toBe(0);
    expect(labelOf(latents({ reactivity: LABEL_RULES.sensitive - 0.1 })).sensitivity).toBe(1);
    expect(labelOf(latents({ pigmentBurden: 0.9 })).pigment).toBe(0);
    expect(labelOf(latents({ ageing: 0.1 })).ageing).toBe(1);
  });
});

describe('feature generation', () => {
  it('produces every feature, in range', () => {
    const vector = featuresFor(latents({}), mulberry32(1));
    for (const id of FEATURE_IDS) {
      expect(vector[id]).toBeGreaterThanOrEqual(0);
      expect(vector[id]).toBeLessThanOrEqual(1);
    }
  });

  it('raises the shine features with sebum', () => {
    const dry = featuresFor(latents({ sebumT: 0.05, sebumU: 0.05 }), mulberry32(2));
    const oily = featuresFor(latents({ sebumT: 0.95, sebumU: 0.95 }), mulberry32(2));
    expect(oily.shineTZone).toBeGreaterThan(dry.shineTZone);
  });

  /**
   * The confound the simulator exists to model. A brighter room raises every
   * specular reading at once, and only the T:U ratio survives it — which the
   * model has to discover rather than be told.
   */
  it('makes brighter light look like more oil, but not more T-zone bias', () => {
    const dim = featuresFor(latents({ lighting: 0.1 }), mulberry32(3));
    const bright = featuresFor(latents({ lighting: 0.95 }), mulberry32(3));
    expect(bright.shineTZone).toBeGreaterThan(dim.shineTZone);
    expect(Math.abs(bright.shineRatio - dim.shineRatio)).toBeLessThan(0.2);
  });

  /**
   * A model trained without this learns "darker skin is calmer skin", which is
   * the exact failure this app must not have.
   */
  it('suppresses measured redness on deeply pigmented skin at equal reactivity', () => {
    const deep = featuresFor(latents({ tone: 0.05, reactivity: 0.9 }), mulberry32(4));
    const pale = featuresFor(latents({ tone: 0.95, reactivity: 0.9 }), mulberry32(4));
    expect(deep.erythemaGlobal).toBeLessThan(pale.erythemaGlobal);
    expect(deep.melaninGlobal).toBeGreaterThan(pale.melaninGlobal);
  });

  it('flattens texture on a soft frame', () => {
    const sharp = featuresFor(latents({ softness: 0.02, ageing: 0.9 }), mulberry32(5));
    const soft = featuresFor(latents({ softness: 0.95, ageing: 0.9 }), mulberry32(5));
    expect(soft.lineForeheadDensity).toBeLessThan(sharp.lineForeheadDensity);
  });
});

describe('the gap between the type and the day', () => {
  /**
   * The label is the underlying type; the photograph is one Tuesday. Without
   * this gap the corpus is too easy and the model scores in the high nineties,
   * which would only mean the simulator had been made flattering.
   */
  it('moves the day state away from the underlying one', () => {
    const random = mulberry32(6);
    const underlying = latents({ sebumT: 0.7 });
    const shifts: number[] = [];
    for (let i = 0; i < 400; i += 1) {
      shifts.push(observe(underlying, random).sebumT - underlying.sebumT);
    }
    const mean = shifts.reduce((sum, value) => sum + value, 0) / shifts.length;
    const spread = Math.sqrt(
      shifts.reduce((sum, value) => sum + (value - mean) ** 2, 0) / shifts.length,
    );
    // A real spread, and not a systematic bias in one direction.
    expect(spread).toBeGreaterThan(0.05);
    expect(Math.abs(mean)).toBeLessThan(0.12);
  });

  it('lets a product mask the thing being measured', () => {
    const random = mulberry32(7);
    const oily = latents({ sebumT: 0.85, sebumU: 0.8 });
    let suppressed = 0;
    for (let i = 0; i < 400; i += 1) {
      if (observe(oily, random).sebumT < oily.sebumT - 0.12) suppressed += 1;
    }
    expect(suppressed).toBeGreaterThan(20);
  });

  it('barely moves pigment and structure, which change over months', () => {
    const random = mulberry32(8);
    const underlying = latents({ ageing: 0.5, pigmentBurden: 0.5 });
    for (let i = 0; i < 30; i += 1) {
      const day = observe(underlying, random);
      expect(Math.abs(day.ageing - underlying.ageing)).toBeLessThan(0.2);
    }
  });
});

describe('the corpus', () => {
  it('produces the requested number of samples with the right width', () => {
    expect(corpus).toHaveLength(600);
    for (const sample of corpus.slice(0, 20)) {
      expect(sample.features).toHaveLength(FEATURE_IDS.length);
    }
  });

  it('is reproducible from its seed', () => {
    const again = generateCorpus({ size: 20, seed: 42 });
    expect(again[0]?.features).toEqual(corpus[0]?.features);
  });

  it('differs with a different seed', () => {
    const other = generateCorpus({ size: 20, seed: 43 });
    expect(other[0]?.features).not.toEqual(corpus[0]?.features);
  });

  it('represents all four types well enough to learn from', () => {
    const counts = classCounts(corpus).type;
    expect(counts).toHaveLength(4);
    for (const count of counts) expect(count).toBeGreaterThan(corpus.length * 0.1);
  });

  it('labels every head', () => {
    for (const sample of corpus.slice(0, 20)) {
      for (const head of HEAD_IDS) {
        expect(sample.labels[head]).toBeGreaterThanOrEqual(0);
        expect(sample.labels[head]).toBeLessThan(HEAD_CLASSES[head].length);
      }
    }
  });

  /** A dropped feature must read as "no information", not as a low reading. */
  it('drops some features to the neutral midpoint', () => {
    const dropped = generateCorpus({ size: 400, seed: 9, dropout: 0.25 });
    const neutral = dropped
      .flatMap((sample) => sample.features)
      .filter((value) => value === 0.5).length;
    expect(neutral).toBeGreaterThan(0);
  });

  it('produces a readable vector for inspection', () => {
    const vector = fromArray(corpus[0]?.features ?? []);
    expect(vector.shineTZone).toBeGreaterThanOrEqual(0);
  });
});

describe('class weights', () => {
  it('normalises to a mean of one', () => {
    const weights = classWeights(corpus, 'type');
    const mean = weights.reduce((sum, value) => sum + value, 0) / weights.length;
    expect(mean).toBeCloseTo(1, 6);
  });

  /**
   * Without this the model learns the corpus prior and stops predicting the
   * rarest class entirely.
   */
  it('weights a rare class above a common one', () => {
    const counts = classCounts(corpus).sensitivity;
    const weights = classWeights(corpus, 'sensitivity');
    const rare = (counts[0] ?? 0) < (counts[1] ?? 0) ? 0 : 1;
    expect(weights[rare] ?? 0).toBeGreaterThan(weights[1 - rare] ?? 0);
  });

  it('handles an empty corpus without dividing by zero', () => {
    for (const weight of classWeights([], 'type')) expect(Number.isFinite(weight)).toBe(true);
  });
});

describe('latent draw', () => {
  it('stays inside the unit range on every axis', () => {
    const random = mulberry32(10);
    for (let i = 0; i < 200; i += 1) {
      const drawn = drawLatents(random);
      for (const value of Object.values(drawn)) {
        expect(value).toBeGreaterThanOrEqual(0);
        expect(value).toBeLessThanOrEqual(1);
      }
    }
  });
});
