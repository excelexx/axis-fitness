import { describe, expect, it } from 'vitest';
import { mulberry32 } from '../../lib/prng';
import { FEATURE_IDS } from '../featureSchema';
import {
  DEFAULT_ABSTAIN_ENTROPY,
  HEAD_CLASSES,
  HEAD_IDS,
  accumulateGradients,
  applyStep,
  attribute,
  cloneNetwork,
  createModel,
  createNetwork,
  createOptimisers,
  deserialiseModel,
  deserialiseNetwork,
  forward,
  l2Penalty,
  predict,
  predictAll,
  serialiseNetwork,
  withAbstention,
  withTemperature,
  zeroGradients,
} from './classifier';
import { SEED_WEIGHTS, WEIGHTS_INPUT_SIZE } from './weights';

const random = mulberry32(5);

describe('network construction', () => {
  it('builds a linear head with no hidden layer', () => {
    const network = createNetwork({ inputs: 4, hidden: 0, outputs: 2 }, random);
    expect(network.hiddenWeights).toBeNull();
    expect(network.outputWeights.cols).toBe(4);
  });

  it('builds a hidden layer when one is asked for', () => {
    const network = createNetwork({ inputs: 4, hidden: 3, outputs: 2 }, random);
    expect(network.hiddenWeights?.rows).toBe(3);
    expect(network.outputWeights.cols).toBe(3);
  });

  it('starts with logits small enough not to saturate the softmax', () => {
    const network = createNetwork({ inputs: 40, hidden: 0, outputs: 4 }, mulberry32(1));
    const { probabilities } = forward(network, new Array<number>(40).fill(0.5));
    expect(Math.max(...probabilities)).toBeLessThan(0.75);
  });

  it('clones without aliasing', () => {
    const network = createNetwork({ inputs: 3, hidden: 2, outputs: 2 }, random);
    const copy = cloneNetwork(network);
    copy.outputWeights.data[0] = 42;
    expect(network.outputWeights.data[0]).not.toBe(42);
  });
});

describe('learning', () => {
  /**
   * The check that the gradients are actually right: a network that cannot
   * learn a linearly separable problem has a sign error somewhere.
   */
  it('learns a linearly separable rule', () => {
    const network = createNetwork({ inputs: 2, hidden: 0, outputs: 2 }, mulberry32(2));
    const optimisers = createOptimisers(network, 0.1);
    const samples = [
      { x: [0.9, 0.1], y: 0 },
      { x: [0.8, 0.2], y: 0 },
      { x: [0.1, 0.9], y: 1 },
      { x: [0.2, 0.8], y: 1 },
    ];

    for (let epoch = 0; epoch < 300; epoch += 1) {
      const gradients = zeroGradients(network);
      for (const sample of samples) {
        accumulateGradients(network, sample.x, sample.y, 1, gradients);
      }
      applyStep(network, gradients, optimisers, samples.length, 0);
    }

    expect(forward(network, [0.95, 0.05]).probabilities[0] ?? 0).toBeGreaterThan(0.9);
    expect(forward(network, [0.05, 0.95]).probabilities[1] ?? 0).toBeGreaterThan(0.9);
  });

  /**
   * XOR is the reason the type head has a hidden layer at all: combination skin
   * is high T-zone shine *and* U-zone dryness at once, which no linear function
   * of those two features can express.
   */
  it('learns a rule no linear model can express, given a hidden layer', () => {
    const samples = [
      { x: [0, 0], y: 0 },
      { x: [1, 1], y: 0 },
      { x: [1, 0], y: 1 },
      { x: [0, 1], y: 1 },
    ];

    const train = (hidden: number): number => {
      const network = createNetwork({ inputs: 2, hidden, outputs: 2 }, mulberry32(7));
      const optimisers = createOptimisers(network, 0.08);
      for (let epoch = 0; epoch < 3000; epoch += 1) {
        const gradients = zeroGradients(network);
        for (const sample of samples)
          accumulateGradients(network, sample.x, sample.y, 1, gradients);
        applyStep(network, gradients, optimisers, samples.length, 0);
      }
      let correct = 0;
      for (const sample of samples) {
        const p = forward(network, sample.x).probabilities;
        if ((p[sample.y] ?? 0) > 0.5) correct += 1;
      }
      return correct;
    };

    expect(train(6)).toBe(4);
    expect(train(0)).toBeLessThan(4);
  });

  it('weights a class more heavily when told to', () => {
    const network = createNetwork({ inputs: 1, hidden: 0, outputs: 2 }, mulberry32(3));
    const plain = zeroGradients(network);
    const weighted = zeroGradients(network);
    const lossPlain = accumulateGradients(network, [1], 0, 1, plain);
    const lossWeighted = accumulateGradients(network, [1], 0, 4, weighted);
    expect(lossWeighted).toBeCloseTo(lossPlain * 4, 6);
  });

  it('penalises weights but not biases', () => {
    const network = createNetwork({ inputs: 3, hidden: 0, outputs: 2 }, mulberry32(4));
    network.outputBias[0] = 100;
    const before = l2Penalty(network, 0.1);
    network.outputWeights.data[0] = (network.outputWeights.data[0] ?? 0) + 10;
    expect(l2Penalty(network, 0.1)).toBeGreaterThan(before);
    expect(l2Penalty(network, 0)).toBe(0);
  });
});

describe('calibration and abstention', () => {
  it('cannot change which class wins', () => {
    const network = createNetwork({ inputs: 3, hidden: 0, outputs: 3 }, mulberry32(8));
    const input = [0.2, 0.9, 0.4];
    const before = predict(network, ['a', 'b', 'c'], input);
    const after = predict(withTemperature(network, 2.5), ['a', 'b', 'c'], input);
    expect(after.index).toBe(before.index);
  });

  it('flattens the distribution as temperature rises', () => {
    const network = createNetwork({ inputs: 3, hidden: 0, outputs: 3 }, mulberry32(8));
    const input = [0.2, 0.9, 0.4];
    const sharp = predict(withTemperature(network, 0.5), ['a', 'b', 'c'], input);
    const soft = predict(withTemperature(network, 4), ['a', 'b', 'c'], input);
    expect(soft.confidence).toBeLessThan(sharp.confidence);
  });

  it('abstains above its own entropy threshold and not below', () => {
    const network = createNetwork({ inputs: 3, hidden: 0, outputs: 3 }, mulberry32(8));
    expect(predict(withAbstention(network, 0), ['a', 'b', 'c'], [0.5, 0.5, 0.5]).abstained).toBe(
      true,
    );
    expect(predict(withAbstention(network, 1), ['a', 'b', 'c'], [0.5, 0.5, 0.5]).abstained).toBe(
      false,
    );
  });

  it('defaults to the documented threshold', () => {
    const network = createNetwork({ inputs: 2, hidden: 0, outputs: 2 }, random);
    expect(network.abstainEntropy).toBe(DEFAULT_ABSTAIN_ENTROPY);
  });
});

describe('serialisation', () => {
  it('round-trips a network', () => {
    const network = createNetwork({ inputs: 5, hidden: 3, outputs: 2 }, mulberry32(11));
    const restored = deserialiseNetwork(serialiseNetwork(network));
    const input = [0.1, 0.2, 0.3, 0.4, 0.5];
    const before = forward(network, input).probabilities;
    const after = forward(restored, input).probabilities;
    for (const [index, value] of before.entries()) expect(after[index] ?? 0).toBeCloseTo(value, 4);
  });

  it('round-trips a linear network with no hidden layer', () => {
    const network = createNetwork({ inputs: 4, hidden: 0, outputs: 3 }, mulberry32(12));
    const restored = deserialiseNetwork(serialiseNetwork(network));
    expect(restored.hiddenWeights).toBeNull();
    expect(restored.outputWeights.cols).toBe(4);
  });
});

describe('the shipped weights', () => {
  it('match the feature count the extractor produces', () => {
    expect(WEIGHTS_INPUT_SIZE).toBe(FEATURE_IDS.length);
  });

  it('load and predict for every head', () => {
    const model = deserialiseModel(SEED_WEIGHTS);
    const input = new Array<number>(FEATURE_IDS.length).fill(0.5);
    const prediction = predictAll(model, input);
    for (const head of HEAD_IDS) {
      expect(prediction[head].probabilities).toHaveLength(HEAD_CLASSES[head].length);
      expect(HEAD_CLASSES[head]).toContain(prediction[head].label);
    }
  });

  it('carries a fitted temperature and abstention threshold per head', () => {
    const model = deserialiseModel(SEED_WEIGHTS);
    for (const head of HEAD_IDS) {
      expect(model[head].temperature).toBeGreaterThan(0);
      expect(model[head].abstainEntropy).toBeGreaterThan(0);
      expect(model[head].abstainEntropy).toBeLessThanOrEqual(1);
    }
  });

  it('gives the type head a hidden layer and the binary heads none', () => {
    const model = deserialiseModel(SEED_WEIGHTS);
    expect(model.type.hiddenWeights).not.toBeNull();
    expect(model.sensitivity.hiddenWeights).toBeNull();
  });

  /**
   * A recommendation nobody can interrogate is indistinguishable from a guess,
   * so every reading has to be able to say which features moved it.
   */
  it('attributes a decision to the features that drove it', () => {
    const model = deserialiseModel(SEED_WEIGHTS);
    const input = new Array<number>(FEATURE_IDS.length).fill(0.3);
    const oily = [...input];
    const shine = FEATURE_IDS.indexOf('shineTZone');
    oily[shine] = 1;

    const prediction = predictAll(model, oily);
    const contributions = attribute(model.type, oily, prediction.type.index);
    expect(contributions).toHaveLength(FEATURE_IDS.length);
    expect(contributions.some((value) => value !== 0)).toBe(true);
  });

  it('attributes through a linear head exactly', () => {
    const model = deserialiseModel(SEED_WEIGHTS);
    const input = new Array<number>(FEATURE_IDS.length).fill(0.5);
    const contributions = attribute(model.sensitivity, input, 0);
    let sum = 0;
    for (const value of contributions) sum += value;
    // For a linear head the contributions plus the bias are the logit itself.
    const logit = forward(model.sensitivity, input).logits[0] ?? 0;
    expect(sum + (model.sensitivity.outputBias[0] ?? 0)).toBeCloseTo(logit, 6);
  });
});

describe('the model as a whole', () => {
  it('creates one network per head at the right shape', () => {
    const model = createModel(FEATURE_IDS.length, mulberry32(13));
    expect(model.type.shape.outputs).toBe(4);
    expect(model.sensitivity.shape.outputs).toBe(2);
    for (const head of HEAD_IDS) expect(model[head].shape.inputs).toBe(FEATURE_IDS.length);
  });
});
