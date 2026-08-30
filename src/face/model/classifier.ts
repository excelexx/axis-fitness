/**
 * The classifier.
 *
 * One small network per question, all reading the same 57-feature vector:
 *
 *   type          oily / dry / combination / normal   — one hidden layer
 *   sensitivity   sensitive / resistant               — linear
 *   pigment       pigmented / even                    — linear
 *   ageing        lined / firm                        — linear
 *
 * The four questions are the axes of the Baumann skin-type framework, which is
 * the reason for splitting them rather than predicting sixteen classes
 * directly: the axes are close to independent, so four small models need far
 * less data than one sixteen-way model and degrade sensibly when one axis is
 * unmeasurable in a given frame.
 *
 * Only the type head is nonlinear, and for a specific reason. Combination skin
 * is not "medium oiliness" — it is high shine in the T-zone *and* dryness in
 * the U-zone at the same time, which no linear function of those two features
 * can express. The other three axes are monotone in their features, so a linear
 * model is both sufficient and readable: its weights are the explanation.
 *
 * Every prediction carries a calibrated probability and can abstain. An honest
 * "not sure from this photograph" is the correct output more often than this
 * kind of app admits, and the readout is built to show it.
 */

import { FACE_MODEL_HEADS, type FaceModelHead } from '../../domain/types';
import {
  AdamState,
  affine,
  argmax,
  cloneMatrix,
  frobeniusSquared,
  matrixFrom,
  normalisedEntropy,
  softmax,
  tanh,
  tanhGradient,
  type Matrix,
} from './matrix';

export const SKIN_TYPES = ['oily', 'dry', 'combination', 'normal'] as const;
export type SkinTypeClass = (typeof SKIN_TYPES)[number];

export const SENSITIVITY_CLASSES = ['sensitive', 'resistant'] as const;
export const PIGMENT_CLASSES = ['pigmented', 'even'] as const;
export const AGEING_CLASSES = ['lined', 'firm'] as const;

/** Defined in the domain because corrections carrying these ids are persisted. */
export const HEAD_IDS = FACE_MODEL_HEADS;
export type HeadId = FaceModelHead;

export const HEAD_CLASSES: Record<HeadId, readonly string[]> = {
  type: SKIN_TYPES,
  sensitivity: SENSITIVITY_CLASSES,
  pigment: PIGMENT_CLASSES,
  ageing: AGEING_CLASSES,
};

export interface NetworkShape {
  readonly inputs: number;
  /** 0 means multinomial logistic regression with no hidden layer. */
  readonly hidden: number;
  readonly outputs: number;
}

export interface Network {
  readonly shape: NetworkShape;
  /** (hidden x inputs), absent when the network is linear. */
  readonly hiddenWeights: Matrix | null;
  readonly hiddenBias: Float64Array | null;
  /** (outputs x hidden) or (outputs x inputs) when linear. */
  readonly outputWeights: Matrix;
  readonly outputBias: Float64Array;
  /**
   * Divides the logits before the softmax. Fitted after training on held-out
   * data: a network trained to convergence is famously over-confident, and a
   * probability this app shows to a person should mean what it says.
   */
  readonly temperature: number;
  /**
   * Normalised entropy above which this head declines to answer, fitted on
   * held-out data rather than fixed.
   *
   * A single constant cannot serve both a four-class head and a two-class one:
   * the same entropy that means "genuinely torn" across four options means
   * "85/15, and right nearly every time" across two. Fitting it per head against
   * a target accuracy is what keeps the binary axes from abstaining on a third
   * of the frames they would have got right.
   */
  readonly abstainEntropy: number;
}

export const HEAD_SHAPES: Record<HeadId, { hidden: number }> = {
  type: { hidden: 6 },
  sensitivity: { hidden: 0 },
  pigment: { hidden: 0 },
  ageing: { hidden: 0 },
};

export type ModelWeights = Record<HeadId, Network>;

export function createNetwork(shape: NetworkShape, seed: () => number): Network {
  const fanIn = shape.hidden > 0 ? shape.inputs : shape.inputs;
  // Xavier: variance 1/fanIn keeps the initial logits inside the range where
  // the softmax gradient is not already vanishing.
  const scale = Math.sqrt(1 / Math.max(1, fanIn));

  if (shape.hidden > 0) {
    return {
      shape,
      hiddenWeights: randomMatrix(shape.hidden, shape.inputs, scale, seed),
      hiddenBias: new Float64Array(shape.hidden),
      outputWeights: randomMatrix(
        shape.outputs,
        shape.hidden,
        Math.sqrt(1 / Math.max(1, shape.hidden)),
        seed,
      ),
      outputBias: new Float64Array(shape.outputs),
      temperature: 1,
      abstainEntropy: DEFAULT_ABSTAIN_ENTROPY,
    };
  }

  return {
    shape,
    hiddenWeights: null,
    hiddenBias: null,
    outputWeights: randomMatrix(shape.outputs, shape.inputs, scale, seed),
    outputBias: new Float64Array(shape.outputs),
    temperature: 1,
    abstainEntropy: DEFAULT_ABSTAIN_ENTROPY,
  };
}

function randomMatrix(rows: number, cols: number, scale: number, seed: () => number): Matrix {
  const values: number[] = [];
  for (let i = 0; i < rows * cols; i += 1) {
    // Box-Muller from the injected uniform source, so a run is reproducible.
    const u = Math.max(1e-9, seed());
    const v = seed();
    values.push(Math.sqrt(-2 * Math.log(u)) * Math.cos(2 * Math.PI * v) * scale);
  }
  return matrixFrom(rows, cols, values);
}

export interface Forward {
  readonly hidden: Float64Array | null;
  readonly logits: Float64Array;
  readonly probabilities: number[];
}

export function forward(network: Network, input: readonly number[]): Forward {
  if (network.hiddenWeights && network.hiddenBias) {
    const pre = affine(network.hiddenWeights, network.hiddenBias, input);
    const hidden = tanh(pre);
    const logits = affine(network.outputWeights, network.outputBias, Array.from(hidden));
    return { hidden, logits, probabilities: softmaxWithTemperature(logits, network.temperature) };
  }
  const logits = affine(network.outputWeights, network.outputBias, input);
  return {
    hidden: null,
    logits,
    probabilities: softmaxWithTemperature(logits, network.temperature),
  };
}

function softmaxWithTemperature(logits: Float64Array, temperature: number): number[] {
  const t = Math.max(0.05, temperature);
  const scaled = new Float64Array(logits.length);
  for (let i = 0; i < logits.length; i += 1) scaled[i] = (logits[i] ?? 0) / t;
  return softmax(scaled);
}

export interface Gradients {
  readonly hiddenWeights: Float64Array | null;
  readonly hiddenBias: Float64Array | null;
  readonly outputWeights: Float64Array;
  readonly outputBias: Float64Array;
}

export function zeroGradients(network: Network): Gradients {
  return {
    hiddenWeights: network.hiddenWeights
      ? new Float64Array(network.hiddenWeights.data.length)
      : null,
    hiddenBias: network.hiddenBias ? new Float64Array(network.hiddenBias.length) : null,
    outputWeights: new Float64Array(network.outputWeights.data.length),
    outputBias: new Float64Array(network.outputBias.length),
  };
}

/**
 * Cross-entropy gradient for one example, accumulated into `into`.
 *
 * Returns the example's loss so the caller can track it. `weight` lets the
 * trainer up-weight rare classes, which matters here: "normal" skin is the
 * minority class in any realistic corpus and an unweighted model learns to
 * never predict it.
 */
export function accumulateGradients(
  network: Network,
  input: readonly number[],
  target: number,
  weight: number,
  into: Gradients,
): number {
  // Gradients are taken on the raw logits; temperature is a post-hoc fit and
  // must not participate in training, or it would simply rescale the weights.
  const pass = forward(network, input);
  const probabilities = softmax(pass.logits);
  const loss = -Math.log(Math.max(1e-12, probabilities[target] ?? 0)) * weight;

  const dLogits = new Float64Array(probabilities.length);
  for (let k = 0; k < probabilities.length; k += 1) {
    dLogits[k] = ((probabilities[k] ?? 0) - (k === target ? 1 : 0)) * weight;
  }

  const outputInput = pass.hidden ? Array.from(pass.hidden) : input;
  const cols = network.outputWeights.cols;
  for (let row = 0; row < network.outputWeights.rows; row += 1) {
    const g = dLogits[row] ?? 0;
    into.outputBias[row] = (into.outputBias[row] ?? 0) + g;
    const offset = row * cols;
    for (let col = 0; col < cols; col += 1) {
      into.outputWeights[offset + col] =
        (into.outputWeights[offset + col] ?? 0) + g * (outputInput[col] ?? 0);
    }
  }

  if (pass.hidden && network.hiddenWeights && into.hiddenWeights && into.hiddenBias) {
    const dHidden = new Float64Array(pass.hidden.length);
    for (let h = 0; h < dHidden.length; h += 1) {
      let sum = 0;
      for (let row = 0; row < network.outputWeights.rows; row += 1) {
        sum += (dLogits[row] ?? 0) * (network.outputWeights.data[row * cols + h] ?? 0);
      }
      dHidden[h] = sum;
    }
    const slope = tanhGradient(pass.hidden);
    const inputCols = network.hiddenWeights.cols;
    for (let h = 0; h < dHidden.length; h += 1) {
      const g = (dHidden[h] ?? 0) * (slope[h] ?? 0);
      into.hiddenBias[h] = (into.hiddenBias[h] ?? 0) + g;
      const offset = h * inputCols;
      for (let col = 0; col < inputCols; col += 1) {
        into.hiddenWeights[offset + col] =
          (into.hiddenWeights[offset + col] ?? 0) + g * (input[col] ?? 0);
      }
    }
  }

  return loss;
}

export interface Optimisers {
  readonly hiddenWeights: AdamState | null;
  readonly hiddenBias: AdamState | null;
  readonly outputWeights: AdamState;
  readonly outputBias: AdamState;
}

export function createOptimisers(network: Network, learningRate: number): Optimisers {
  return {
    hiddenWeights: network.hiddenWeights
      ? new AdamState(network.hiddenWeights.data.length, learningRate)
      : null,
    hiddenBias: network.hiddenBias ? new AdamState(network.hiddenBias.length, learningRate) : null,
    outputWeights: new AdamState(network.outputWeights.data.length, learningRate),
    outputBias: new AdamState(network.outputBias.length, learningRate),
  };
}

/**
 * One optimiser step. L2 is applied to weights and not to biases — penalising a
 * bias just fights the class prior, which is information worth keeping.
 */
export function applyStep(
  network: Network,
  gradients: Gradients,
  optimisers: Optimisers,
  batchSize: number,
  l2: number,
): void {
  const scale = 1 / Math.max(1, batchSize);

  scaleInPlace(gradients.outputWeights, scale);
  addL2(gradients.outputWeights, network.outputWeights.data, l2);
  optimisers.outputWeights.apply(network.outputWeights.data, gradients.outputWeights);

  scaleInPlace(gradients.outputBias, scale);
  optimisers.outputBias.apply(network.outputBias, gradients.outputBias);

  if (
    gradients.hiddenWeights &&
    gradients.hiddenBias &&
    network.hiddenWeights &&
    network.hiddenBias &&
    optimisers.hiddenWeights &&
    optimisers.hiddenBias
  ) {
    scaleInPlace(gradients.hiddenWeights, scale);
    addL2(gradients.hiddenWeights, network.hiddenWeights.data, l2);
    optimisers.hiddenWeights.apply(network.hiddenWeights.data, gradients.hiddenWeights);

    scaleInPlace(gradients.hiddenBias, scale);
    optimisers.hiddenBias.apply(network.hiddenBias, gradients.hiddenBias);
  }
}

function scaleInPlace(values: Float64Array, scale: number): void {
  for (let i = 0; i < values.length; i += 1) values[i] = (values[i] ?? 0) * scale;
}

function addL2(gradients: Float64Array, parameters: Float64Array, l2: number): void {
  if (l2 <= 0) return;
  for (let i = 0; i < gradients.length; i += 1) {
    gradients[i] = (gradients[i] ?? 0) + l2 * (parameters[i] ?? 0);
  }
}

export function l2Penalty(network: Network, l2: number): number {
  if (l2 <= 0) return 0;
  const hidden = network.hiddenWeights ? frobeniusSquared(network.hiddenWeights) : 0;
  return (l2 / 2) * (hidden + frobeniusSquared(network.outputWeights));
}

export function cloneNetwork(network: Network): Network {
  return {
    shape: network.shape,
    hiddenWeights: network.hiddenWeights ? cloneMatrix(network.hiddenWeights) : null,
    hiddenBias: network.hiddenBias ? Float64Array.from(network.hiddenBias) : null,
    outputWeights: cloneMatrix(network.outputWeights),
    outputBias: Float64Array.from(network.outputBias),
    temperature: network.temperature,
    abstainEntropy: network.abstainEntropy,
  };
}

export function withTemperature(network: Network, temperature: number): Network {
  return { ...cloneNetwork(network), temperature };
}

export function withAbstention(network: Network, abstainEntropy: number): Network {
  return { ...cloneNetwork(network), abstainEntropy };
}

export interface Prediction {
  readonly label: string;
  readonly index: number;
  readonly probabilities: readonly number[];
  readonly confidence: number;
  /** True when the distribution is too flat to name a winner. */
  readonly abstained: boolean;
  /** Normalised entropy, 0 = certain, 1 = uniform. */
  readonly entropy: number;
}

/**
 * Starting point for the fitted abstention threshold, and the value used by a
 * network that has not been through the fit. Two-thirds of maximum entropy: for
 * four classes that is roughly a 0.45 top probability, which is a coin toss.
 */
export const DEFAULT_ABSTAIN_ENTROPY = 0.67;

export function predict(
  network: Network,
  classes: readonly string[],
  input: readonly number[],
): Prediction {
  const { probabilities } = forward(network, input);
  const index = argmax(probabilities);
  const entropy = normalisedEntropy(probabilities);
  return {
    label: classes[index] ?? classes[0] ?? 'unknown',
    index,
    probabilities,
    confidence: probabilities[index] ?? 0,
    abstained: entropy > network.abstainEntropy,
    entropy,
  };
}

export type ModelPrediction = Record<HeadId, Prediction>;

export function predictAll(weights: ModelWeights, input: readonly number[]): ModelPrediction {
  const out = {} as ModelPrediction;
  for (const head of HEAD_IDS) {
    out[head] = predict(weights[head], HEAD_CLASSES[head], input);
  }
  return out;
}

/** A blank model of the right shape, for a fresh training run. */
export function createModel(inputs: number, seed: () => number): ModelWeights {
  const model = {} as ModelWeights;
  for (const head of HEAD_IDS) {
    model[head] = createNetwork(
      { inputs, hidden: HEAD_SHAPES[head].hidden, outputs: HEAD_CLASSES[head].length },
      seed,
    );
  }
  return model;
}

/** Serialisable form — what the trainer writes and `weights.ts` holds. */
export interface SerialisedNetwork {
  readonly inputs: number;
  readonly hidden: number;
  readonly outputs: number;
  readonly hiddenWeights: readonly number[];
  readonly hiddenBias: readonly number[];
  readonly outputWeights: readonly number[];
  readonly outputBias: readonly number[];
  readonly temperature: number;
  readonly abstainEntropy: number;
}

export type SerialisedModel = Record<HeadId, SerialisedNetwork>;

export function serialiseNetwork(network: Network, decimals = 5): SerialisedNetwork {
  const round = (value: number): number => Number(value.toFixed(decimals));
  return {
    inputs: network.shape.inputs,
    hidden: network.shape.hidden,
    outputs: network.shape.outputs,
    hiddenWeights: network.hiddenWeights ? Array.from(network.hiddenWeights.data).map(round) : [],
    hiddenBias: network.hiddenBias ? Array.from(network.hiddenBias).map(round) : [],
    outputWeights: Array.from(network.outputWeights.data).map(round),
    outputBias: Array.from(network.outputBias).map(round),
    temperature: round(network.temperature),
    abstainEntropy: round(network.abstainEntropy),
  };
}

export function deserialiseNetwork(serialised: SerialisedNetwork): Network {
  const shape: NetworkShape = {
    inputs: serialised.inputs,
    hidden: serialised.hidden,
    outputs: serialised.outputs,
  };
  return {
    shape,
    hiddenWeights:
      serialised.hidden > 0
        ? matrixFrom(serialised.hidden, serialised.inputs, serialised.hiddenWeights)
        : null,
    hiddenBias: serialised.hidden > 0 ? Float64Array.from(serialised.hiddenBias) : null,
    outputWeights: matrixFrom(
      serialised.outputs,
      serialised.hidden > 0 ? serialised.hidden : serialised.inputs,
      serialised.outputWeights,
    ),
    outputBias: Float64Array.from(serialised.outputBias),
    temperature: serialised.temperature,
    abstainEntropy: serialised.abstainEntropy,
  };
}

export function serialiseModel(model: ModelWeights): SerialisedModel {
  const out = {} as SerialisedModel;
  for (const head of HEAD_IDS) out[head] = serialiseNetwork(model[head]);
  return out;
}

export function deserialiseModel(serialised: SerialisedModel): ModelWeights {
  const out = {} as ModelWeights;
  for (const head of HEAD_IDS) out[head] = deserialiseNetwork(serialised[head]);
  return out;
}

/**
 * Which features moved this decision, most first.
 *
 * For a linear head this is exact: the contribution is weight times feature.
 * For the hidden-layer head it is the gradient of the winning logit with
 * respect to each input, times the input — a first-order attribution, which is
 * what "this reading is mostly about your T-zone shine" should rest on.
 */
export function attribute(
  network: Network,
  input: readonly number[],
  classIndex: number,
): number[] {
  const contributions = new Array<number>(network.shape.inputs).fill(0);

  if (!network.hiddenWeights || !network.hiddenBias) {
    const offset = classIndex * network.outputWeights.cols;
    for (let i = 0; i < network.shape.inputs; i += 1) {
      contributions[i] = (network.outputWeights.data[offset + i] ?? 0) * (input[i] ?? 0);
    }
    return contributions;
  }

  const pass = forward(network, input);
  if (!pass.hidden) return contributions;
  const slope = tanhGradient(pass.hidden);
  const cols = network.outputWeights.cols;

  for (let i = 0; i < network.shape.inputs; i += 1) {
    let sum = 0;
    for (let h = 0; h < pass.hidden.length; h += 1) {
      const outWeight = network.outputWeights.data[classIndex * cols + h] ?? 0;
      const inWeight = network.hiddenWeights.data[h * network.hiddenWeights.cols + i] ?? 0;
      sum += outWeight * (slope[h] ?? 0) * inWeight;
    }
    contributions[i] = sum * (input[i] ?? 0);
  }
  return contributions;
}
