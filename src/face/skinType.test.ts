import { describe, expect, it } from 'vitest';
import { emptyVector, type FeatureVector } from './featureSchema';
import {
  DEFAULT_ABSTAIN_ENTROPY,
  HEAD_CLASSES,
  type ModelPrediction,
  type Prediction,
} from './model/classifier';
import { scoreSigns } from './signs';
import {
  BAUMANN_TYPES,
  axisIs,
  axisLetter,
  resolveSkinType,
  settledAxes,
  type PrimaryType,
} from './skinType';

function prediction(index: number, classes: number, confidence = 0.85): Prediction {
  const probabilities = new Array<number>(classes).fill((1 - confidence) / (classes - 1));
  probabilities[index] = confidence;
  const entropy =
    -probabilities.reduce((sum, p) => sum + (p > 0 ? p * Math.log(p) : 0), 0) / Math.log(classes);
  return {
    label: HEAD_CLASSES.type[index] ?? 'x',
    index,
    probabilities,
    confidence,
    abstained: entropy > DEFAULT_ABSTAIN_ENTROPY,
    entropy,
  };
}

function model(overrides: Partial<ModelPrediction> = {}): ModelPrediction {
  return {
    type: prediction(0, 4),
    sensitivity: prediction(1, 2),
    pigment: prediction(1, 2),
    ageing: prediction(1, 2),
    ...overrides,
  };
}

function signsOf(patch: Partial<FeatureVector> = {}) {
  return scoreSigns({ vector: { ...emptyVector(), ...patch }, missing: [], frameQuality: 0.9 });
}

describe('the sixteen types', () => {
  it('names every combination of the four letters', () => {
    for (const oil of ['O', 'D']) {
      for (const sensitivity of ['S', 'R']) {
        for (const pigment of ['P', 'N']) {
          for (const ageing of ['W', 'T']) {
            const entry = BAUMANN_TYPES[`${oil}${sensitivity}${pigment}${ageing}`];
            expect(entry?.name.length).toBeGreaterThan(0);
            expect(entry?.description.length).toBeGreaterThan(40);
          }
        }
      }
    }
  });
});

describe('resolving a type', () => {
  it('builds a four-letter code and names it', () => {
    const result = resolveSkinType(model(), signsOf());
    expect(result.code).toHaveLength(4);
    expect(result.name).not.toBeNull();
    expect(settledAxes(result)).toHaveLength(4);
  });

  it('maps each primary type to its letter', () => {
    const cases: [number, PrimaryType, string][] = [
      [0, 'oily', 'O'],
      [1, 'dry', 'D'],
      [2, 'combination', 'O'],
    ];
    for (const [index, primary, letter] of cases) {
      const result = resolveSkinType(model({ type: prediction(index, 4) }), signsOf());
      expect(result.primary).toBe(primary);
      expect(axisLetter(result, 'hydration')).toBe(letter);
    }
  });

  /**
   * Combination is reported as its own primary type rather than folded into O,
   * because the routine that follows is genuinely different — different
   * products on different parts of the same face.
   */
  it('keeps combination distinct from oily while still coding it as O', () => {
    const combination = resolveSkinType(model({ type: prediction(2, 4) }), signsOf());
    expect(combination.primary).toBe('combination');
    expect(combination.code.startsWith('O')).toBe(true);
  });

  it('breaks a balanced reading towards whichever end the model leaned', () => {
    const balanced = prediction(3, 4);
    const leaningOily: Prediction = {
      ...balanced,
      probabilities: [0.1, 0.02, 0.03, 0.85],
    };
    const result = resolveSkinType(model({ type: leaningOily }), signsOf());
    expect(result.primary).toBe('normal');
    expect(axisLetter(result, 'hydration')).toBe('O');
  });

  it('reads the other three axes off the model', () => {
    const result = resolveSkinType(
      model({
        sensitivity: prediction(0, 2),
        pigment: prediction(0, 2),
        ageing: prediction(0, 2),
      }),
      signsOf(),
    );
    expect(result.code).toBe('OSPW');
    expect(axisIs(result, 'sensitivity', 'S')).toBe(true);
    expect(axisIs(result, 'pigment', 'P')).toBe(true);
  });
});

describe('abstention', () => {
  /**
   * A four-letter code with a question mark in it is more useful than a
   * confident wrong letter, because the routine builder can then avoid
   * recommending anything that hinges on that axis.
   */
  it('shows a question mark rather than guessing', () => {
    const unsure = prediction(0, 2, 0.5);
    const result = resolveSkinType(model({ pigment: unsure }), signsOf());
    expect(unsure.abstained).toBe(true);
    expect(result.code).toContain('?');
    expect(result.name).toBeNull();
    expect(settledAxes(result)).toHaveLength(3);
  });

  it('says which axis it could not settle', () => {
    const result = resolveSkinType(model({ ageing: prediction(0, 2, 0.5) }), signsOf());
    expect(result.description.toLowerCase()).toContain('line structure');
  });

  it('does not claim a type when the primary axis abstained', () => {
    const result = resolveSkinType(model({ type: prediction(0, 4, 0.3) }), signsOf());
    expect(result.primaryAbstained).toBe(true);
    expect(result.axes[0]?.value).toContain('Not clear');
  });
});

describe('the rationale', () => {
  it('quotes what was measured rather than restating the label', () => {
    const signs = signsOf({ shineTZone: 0.9, shineNose: 0.9, shineForehead: 0.9 });
    const result = resolveSkinType(model({ type: prediction(0, 4) }), signs);
    expect(result.axes[0]?.rationale).toMatch(/\d+\/100/u);
  });

  it('describes combination skin as the two things it actually is', () => {
    const signs = signsOf({ shineTZone: 0.9, shineNose: 0.8, flakeUZone: 0.7, flakeCheek: 0.7 });
    const result = resolveSkinType(model({ type: prediction(2, 4) }), signs);
    expect(result.axes[0]?.rationale).toContain('T-zone');
    expect(result.axes[0]?.rationale).toContain('outer face');
  });

  it('explains a reactive reading from patchiness rather than from redness', () => {
    const signs = signsOf({ erythemaPatchiness: 0.9, vesselDensity: 0.8 });
    const result = resolveSkinType(model({ sensitivity: prediction(0, 2) }), signs);
    expect(result.axes[1]?.rationale.toLowerCase()).toContain('vessel');
  });

  it('gives every axis a label, a value and a reason', () => {
    for (const axis of resolveSkinType(model(), signsOf()).axes) {
      expect(axis.label.length).toBeGreaterThan(0);
      expect(axis.value.length).toBeGreaterThan(0);
      expect(axis.rationale.length).toBeGreaterThan(10);
    }
  });
});
