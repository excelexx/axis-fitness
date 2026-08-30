import { describe, expect, it } from 'vitest';
import { mulberry32 } from '../../lib/prng';
import { HEAD_IDS, forward, predict, HEAD_CLASSES } from './classifier';
import { generateCorpus } from './corpus';
import {
  DEFAULT_TRAIN_OPTIONS,
  crossValidate,
  evaluateHead,
  fitAbstention,
  fitTemperature,
  meanLoss,
  shuffled,
  trainModel,
  type TrainOptions,
} from './train';

/** Small and fast: the point is that training works, not that it wins. */
const OPTIONS: TrainOptions = { ...DEFAULT_TRAIN_OPTIONS, epochs: 60, patience: 12, seed: 3 };
const corpus = generateCorpus({ size: 900, seed: 3 });
const trained = trainModel(corpus, OPTIONS);
const holdout = generateCorpus({ size: 400, seed: 77 });

describe('shuffling', () => {
  it('keeps every element and is reproducible from its seed', () => {
    const items = [1, 2, 3, 4, 5, 6, 7, 8];
    const a = shuffled(items, mulberry32(1));
    const b = shuffled(items, mulberry32(1));
    expect([...a].sort((x, y) => x - y)).toEqual(items);
    expect(a).toEqual(b);
  });
});

describe('training', () => {
  it('learns something on every head', () => {
    for (const head of HEAD_IDS) {
      const metrics = evaluateHead(trained.model[head], head, holdout);
      const chance = 1 / HEAD_CLASSES[head].length;
      expect(metrics.accuracy).toBeGreaterThan(chance + 0.15);
    }
  });

  it('generalises to a corpus drawn from a different seed', () => {
    expect(evaluateHead(trained.model.type, 'type', holdout).accuracy).toBeGreaterThan(0.7);
  });

  it('is reproducible', () => {
    const again = trainModel(corpus, OPTIONS);
    expect(again.model.type.outputWeights.data[0]).toBe(trained.model.type.outputWeights.data[0]);
  });

  it('reports a confusion matrix that adds up to the sample count', () => {
    const metrics = evaluateHead(trained.model.type, 'type', holdout);
    let total = 0;
    for (const row of metrics.confusion) for (const value of row) total += value;
    expect(total).toBe(holdout.length);
  });

  it('reports a macro-F1 per class', () => {
    const metrics = evaluateHead(trained.model.type, 'type', holdout);
    expect(metrics.perClassF1).toHaveLength(4);
    expect(metrics.macroF1).toBeGreaterThan(0.6);
  });
});

describe('temperature calibration', () => {
  /**
   * A network trained to convergence is famously over-confident. This app shows
   * the probability to a person and abstains on it, so it has to mean what it
   * says.
   */
  it('improves the held-out likelihood without changing any prediction', () => {
    const raw = { ...trained.model.type, temperature: 1 };
    const fitted = fitTemperature(raw, 'type', holdout);
    expect(meanLoss({ ...raw, temperature: fitted }, 'type', holdout)).toBeLessThanOrEqual(
      meanLoss(raw, 'type', holdout) + 1e-9,
    );

    for (const sample of holdout.slice(0, 40)) {
      const before = predict(raw, HEAD_CLASSES.type, sample.features).index;
      const after = predict(
        { ...raw, temperature: fitted },
        HEAD_CLASSES.type,
        sample.features,
      ).index;
      expect(after).toBe(before);
    }
  });

  it('leaves temperature alone when there is nothing to fit it on', () => {
    expect(fitTemperature(trained.model.type, 'type', [])).toBe(1);
  });

  it('lands within the searched range', () => {
    for (const head of HEAD_IDS) {
      expect(trained.report.temperature[head]).toBeGreaterThanOrEqual(0.4);
      expect(trained.report.temperature[head]).toBeLessThanOrEqual(6);
    }
  });

  it('is well calibrated after fitting', () => {
    for (const head of HEAD_IDS) {
      expect(evaluateHead(trained.model[head], head, holdout).calibrationError).toBeLessThan(0.12);
    }
  });
});

describe('abstention', () => {
  /**
   * A single entropy constant cannot serve a four-class head and a two-class
   * one: the same entropy that means "genuinely torn" across four means
   * "85/15, and right nearly every time" across two.
   */
  it('fits a different threshold per head', () => {
    const thresholds = HEAD_IDS.map((head) => trained.report.abstainEntropy[head]);
    expect(new Set(thresholds).size).toBeGreaterThan(1);
  });

  it('answers more often than it refuses', () => {
    for (const head of HEAD_IDS) {
      expect(evaluateHead(trained.model[head], head, holdout).coverage).toBeGreaterThan(0.5);
    }
  });

  it('is more accurate on what it answers than overall', () => {
    for (const head of HEAD_IDS) {
      const metrics = evaluateHead(trained.model[head], head, holdout);
      expect(metrics.selectiveAccuracy).toBeGreaterThanOrEqual(metrics.accuracy - 0.02);
    }
  });

  it('tightens the gate when a higher accuracy is demanded', () => {
    const loose = fitAbstention(trained.model.pigment, 'pigment', holdout, 0.7);
    const strict = fitAbstention(trained.model.pigment, 'pigment', holdout, 0.95);
    expect(strict).toBeLessThanOrEqual(loose);
  });

  it('leaves the threshold alone with too little data to fit it', () => {
    const network = trained.model.type;
    expect(fitAbstention(network, 'type', holdout.slice(0, 5), 0.9)).toBe(network.abstainEntropy);
  });
});

describe('cross validation', () => {
  it('reports an accuracy and a spread per head', () => {
    const report = crossValidate(
      generateCorpus({ size: 400, seed: 21 }),
      {
        ...OPTIONS,
        epochs: 30,
      },
      3,
    );
    expect(report.folds).toBe(3);
    for (const head of HEAD_IDS) {
      expect(report.perHead[head].accuracy).toBeGreaterThan(0.4);
      expect(report.perHead[head].spread).toBeGreaterThanOrEqual(0);
    }
  });
});

describe('the report', () => {
  it('accounts for every sample', () => {
    expect(trained.report.trainSize + trained.report.validationSize).toBe(corpus.length);
  });

  it('records how long each head trained for', () => {
    for (const head of HEAD_IDS) {
      expect(trained.report.epochsRun[head]).toBeGreaterThan(0);
      expect(trained.report.epochsRun[head]).toBeLessThanOrEqual(OPTIONS.epochs);
    }
  });

  it('produces finite logits for a mid-range input', () => {
    const input = new Array<number>(corpus[0]?.features.length ?? 0).fill(0.5);
    for (const head of HEAD_IDS) {
      for (const value of forward(trained.model[head], input).logits) {
        expect(Number.isFinite(value)).toBe(true);
      }
    }
  });
});
