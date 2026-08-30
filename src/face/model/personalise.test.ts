import { describe, expect, it } from 'vitest';
import type { SkinCorrection } from '../../domain/types';
import { FEATURE_IDS, toArray } from '../featureSchema';
import { HEAD_IDS, deserialiseModel, forward, predictAll } from './classifier';
import { featuresFor, type Latents } from './corpus';
import { mulberry32 } from '../../lib/prng';
import {
  DEFAULT_PERSONALISE_OPTIONS,
  MIN_CORRECTIONS,
  isValidCorrection,
  personalise,
  personalisationSummary,
} from './personalise';
import { SEED_WEIGHTS } from './weights';

const seed = deserialiseModel(SEED_WEIGHTS);

const BASE: Latents = {
  sebumT: 0.45,
  sebumU: 0.42,
  dryness: 0.32,
  reactivity: 0.4,
  pigmentBurden: 0.4,
  ageing: 0.35,
  tone: 0.5,
  lesions: 0.25,
  fatigue: 0.4,
  lighting: 0.5,
  softness: 0.2,
  cast: 0.12,
  landmarkQuality: 0.85,
};

function correction(index: number, head: (typeof HEAD_IDS)[number], label: number): SkinCorrection {
  const vector = featuresFor(BASE, mulberry32(100 + index));
  return {
    id: `correction${`${index}`.padStart(10, '0')}`,
    head,
    label,
    features: toArray(vector),
    createdAt: 1_700_000_000_000 + index,
  };
}

describe('validation', () => {
  it('accepts a well-formed correction', () => {
    expect(isValidCorrection(correction(1, 'type', 2))).toBe(true);
  });

  /**
   * These values are fed straight to a training loop and then to a
   * recommendation. A label past the end of the output layer would index off
   * it; a feature outside 0..1 would dominate every gradient.
   */
  it('rejects a label outside the head class range', () => {
    expect(isValidCorrection({ ...correction(2, 'sensitivity', 5) })).toBe(false);
    expect(isValidCorrection({ ...correction(3, 'type', -1) })).toBe(false);
  });

  it('rejects the wrong number of features', () => {
    expect(isValidCorrection({ ...correction(4, 'type', 0), features: [0.5, 0.5] })).toBe(false);
  });

  it('rejects a feature outside the extractor range', () => {
    const bad = correction(5, 'type', 0);
    expect(isValidCorrection({ ...bad, features: bad.features.map(() => 4) })).toBe(false);
  });

  it('rejects an unknown head', () => {
    expect(isValidCorrection({ ...correction(6, 'type', 0), head: 'nose' as never })).toBe(false);
  });
});

describe('fine-tuning', () => {
  it('leaves the model alone below the correction threshold', () => {
    const result = personalise(seed, [correction(1, 'type', 1), correction(2, 'type', 1)]);
    expect(result.adjusted).toHaveLength(0);
    expect(result.model.type.outputWeights.data[0]).toBe(seed.type.outputWeights.data[0]);
  });

  it('moves towards the user once there are enough corrections', () => {
    const corrections = Array.from({ length: 8 }, (_, index) => correction(index, 'type', 1));
    const result = personalise(seed, corrections);
    expect(result.adjusted).toContain('type');
    expect(result.agreementAfter.type).toBeGreaterThanOrEqual(result.agreementBefore.type);
  });

  it('never mutates the seed model', () => {
    const before = seed.type.outputWeights.data[0];
    personalise(
      seed,
      Array.from({ length: 8 }, (_, index) => correction(index, 'type', 0)),
    );
    expect(seed.type.outputWeights.data[0]).toBe(before);
  });

  it('only touches the head that was corrected', () => {
    const corrections = Array.from({ length: 8 }, (_, index) => correction(index, 'pigment', 0));
    const result = personalise(seed, corrections);
    expect(result.adjusted).toEqual(['pigment']);
    expect(result.model.type.outputWeights.data[0]).toBe(seed.type.outputWeights.data[0]);
  });

  /**
   * The hidden layer composed its features from thousands of samples. Five
   * corrections adjust how those compositions are weighed; they have no
   * business rewriting what they are.
   */
  it('freezes the hidden layer', () => {
    const corrections = Array.from({ length: 10 }, (_, index) => correction(index, 'type', 1));
    const result = personalise(seed, corrections);
    expect(Array.from(result.model.type.hiddenWeights?.data ?? [])).toEqual(
      Array.from(seed.type.hiddenWeights?.data ?? []),
    );
  });

  /**
   * Anchoring is what stops a handful of corrections from relocating the
   * decision boundary rather than nudging it.
   */
  it('moves further when the anchor is loosened', () => {
    const corrections = Array.from({ length: 10 }, (_, index) => correction(index, 'ageing', 0));
    const distance = (anchorStrength: number): number => {
      const tuned = personalise(seed, corrections, {
        ...DEFAULT_PERSONALISE_OPTIONS,
        anchorStrength,
      });
      let sum = 0;
      for (let i = 0; i < seed.ageing.outputWeights.data.length; i += 1) {
        sum +=
          ((tuned.model.ageing.outputWeights.data[i] ?? 0) -
            (seed.ageing.outputWeights.data[i] ?? 0)) **
          2;
      }
      return Math.sqrt(sum);
    };
    expect(distance(0.001)).toBeGreaterThan(distance(0.5));
  });

  /**
   * Replay is what keeps the model working for everything the user has never
   * corrected. Without it, ten corrections turn the head into a constant.
   */
  it('still predicts both classes after being corrected towards one', () => {
    const corrections = Array.from({ length: 10 }, (_, index) => correction(index, 'pigment', 0));
    const tuned = personalise(seed, corrections).model;

    const evenSkin = featuresFor({ ...BASE, pigmentBurden: 0.02 }, mulberry32(9));
    const markedSkin = featuresFor({ ...BASE, pigmentBurden: 0.98 }, mulberry32(9));
    const evenLogits = forward(tuned.pigment, toArray(evenSkin)).probabilities;
    const markedLogits = forward(tuned.pigment, toArray(markedSkin)).probabilities;
    expect(markedLogits[0] ?? 0).toBeGreaterThan(evenLogits[0] ?? 0);
  });

  it('is deterministic, so resetting personalisation is trustworthy', () => {
    const corrections = Array.from({ length: 6 }, (_, index) => correction(index, 'type', 3));
    const a = personalise(seed, corrections).model.type.outputWeights.data[0];
    const b = personalise(seed, corrections).model.type.outputWeights.data[0];
    expect(a).toBe(b);
  });

  it('leaves the calibration alone, having nothing to refit it on', () => {
    const corrections = Array.from({ length: 6 }, (_, index) => correction(index, 'type', 3));
    expect(personalise(seed, corrections).model.type.temperature).toBe(seed.type.temperature);
  });

  it('produces a model that still predicts every head', () => {
    const corrections = Array.from({ length: 6 }, (_, index) => correction(index, 'type', 0));
    const prediction = predictAll(
      personalise(seed, corrections).model,
      new Array<number>(FEATURE_IDS.length).fill(0.5),
    );
    for (const head of HEAD_IDS) expect(prediction[head].probabilities.length).toBeGreaterThan(1);
  });
});

describe('summary', () => {
  it('reports per head rather than as one flag', () => {
    const corrections = [
      ...Array.from({ length: 4 }, (_, index) => correction(index, 'type', 1)),
      correction(90, 'pigment', 0),
    ];
    const summary = personalisationSummary(corrections);
    expect(summary.type.count).toBe(4);
    expect(summary.type.active).toBe(true);
    expect(summary.pigment.count).toBe(1);
    expect(summary.pigment.active).toBe(false);
    expect(summary.ageing.count).toBe(0);
  });

  it('uses the same threshold the tuner does', () => {
    const corrections = Array.from({ length: MIN_CORRECTIONS }, (_, index) =>
      correction(index, 'ageing', 0),
    );
    expect(personalisationSummary(corrections).ageing.active).toBe(true);
    expect(personalise(seed, corrections).adjusted).toContain('ageing');
  });
});
