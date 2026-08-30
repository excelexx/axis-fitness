/**
 * Training, evaluation and calibration.
 *
 * This is a real training loop, not a fitting of constants: mini-batch Adam,
 * L2, class weights, early stopping on a held-out split, k-fold cross
 * validation for the numbers that get reported, and a temperature fitted after
 * the fact so the probabilities the app shows a person are calibrated rather
 * than merely ordered.
 *
 * It runs in the browser as well as in the CLI trainer, because the same code
 * fine-tunes on the user's own corrections. That is the whole reason it is in
 * `src/` and written against no Node API.
 */

import { mulberry32 } from '../../lib/prng';
import { FEATURE_IDS } from '../featureSchema';
import {
  HEAD_CLASSES,
  HEAD_IDS,
  accumulateGradients,
  applyStep,
  cloneNetwork,
  createModel,
  createOptimisers,
  forward,
  l2Penalty,
  withAbstention,
  withTemperature,
  zeroGradients,
  type HeadId,
  type ModelWeights,
  type Network,
} from './classifier';
import { argmax } from './matrix';
import { classWeights, type Sample } from './corpus';

export interface TrainOptions {
  readonly epochs: number;
  readonly batchSize: number;
  readonly learningRate: number;
  readonly l2: number;
  readonly seed: number;
  /** Share of the training set held out for early stopping and calibration. */
  readonly validationSplit: number;
  /** Stop when validation loss has not improved for this many epochs. */
  readonly patience: number;
  readonly useClassWeights: boolean;
  /**
   * Accuracy the head must reach on the frames it answers. The abstention
   * threshold is the loosest one that still meets it, so the model answers as
   * often as it can while keeping the promise the readout makes.
   */
  readonly targetAccuracy: number;
}

export const DEFAULT_TRAIN_OPTIONS: TrainOptions = {
  epochs: 220,
  batchSize: 32,
  learningRate: 0.045,
  l2: 6e-4,
  seed: 20260830,
  validationSplit: 0.2,
  patience: 25,
  useClassWeights: true,
  targetAccuracy: 0.9,
};

export interface HeadMetrics {
  readonly accuracy: number;
  readonly macroF1: number;
  readonly perClassF1: number[];
  /** confusion[actual][predicted]. */
  readonly confusion: number[][];
  readonly meanLogLoss: number;
  /** Expected calibration error over ten bins. */
  readonly calibrationError: number;
  readonly abstentionRate: number;
  /** Accuracy over the frames the head was willing to answer. */
  readonly selectiveAccuracy: number;
  /** Share of frames it was willing to answer. */
  readonly coverage: number;
}

export interface TrainingReport {
  readonly metrics: Record<HeadId, HeadMetrics>;
  readonly epochsRun: Record<HeadId, number>;
  readonly finalLoss: Record<HeadId, number>;
  readonly temperature: Record<HeadId, number>;
  readonly abstainEntropy: Record<HeadId, number>;
  readonly trainSize: number;
  readonly validationSize: number;
}

export interface TrainResult {
  readonly model: ModelWeights;
  readonly report: TrainingReport;
}

/** Deterministic Fisher-Yates using the seeded PRNG, so a run is repeatable. */
export function shuffled<T>(items: readonly T[], random: () => number): T[] {
  const out = [...items];
  for (let i = out.length - 1; i > 0; i -= 1) {
    const j = Math.floor(random() * (i + 1));
    const a = out[i];
    const b = out[j];
    if (a !== undefined && b !== undefined) {
      out[i] = b;
      out[j] = a;
    }
  }
  return out;
}

export function trainModel(
  samples: readonly Sample[],
  options: TrainOptions = DEFAULT_TRAIN_OPTIONS,
): TrainResult {
  const random = mulberry32(options.seed);
  const ordered = shuffled(samples, random);
  const cut = Math.max(1, Math.floor(ordered.length * (1 - options.validationSplit)));
  const training = ordered.slice(0, cut);
  const validation = ordered.slice(cut);

  const model = createModel(FEATURE_IDS.length, random);
  const metrics = {} as Record<HeadId, HeadMetrics>;
  const epochsRun = {} as Record<HeadId, number>;
  const finalLoss = {} as Record<HeadId, number>;
  const temperature = {} as Record<HeadId, number>;
  const abstainEntropy = {} as Record<HeadId, number>;

  for (const head of HEAD_IDS) {
    const weights = options.useClassWeights
      ? classWeights(training, head)
      : HEAD_CLASSES[head].map(() => 1);

    const trained = trainHead(model[head], head, training, validation, options, weights, random);
    const calibrated = withTemperature(
      trained.network,
      fitTemperature(trained.network, head, validation),
    );
    const gated = withAbstention(
      calibrated,
      fitAbstention(calibrated, head, validation, options.targetAccuracy),
    );
    model[head] = gated;

    epochsRun[head] = trained.epochs;
    finalLoss[head] = trained.loss;
    temperature[head] = gated.temperature;
    abstainEntropy[head] = gated.abstainEntropy;
    metrics[head] = evaluateHead(gated, head, validation);
  }

  return {
    model,
    report: {
      metrics,
      epochsRun,
      finalLoss,
      temperature,
      abstainEntropy,
      trainSize: training.length,
      validationSize: validation.length,
    },
  };
}

interface HeadResult {
  readonly network: Network;
  readonly epochs: number;
  readonly loss: number;
}

function trainHead(
  initial: Network,
  head: HeadId,
  training: readonly Sample[],
  validation: readonly Sample[],
  options: TrainOptions,
  weights: readonly number[],
  random: () => number,
): HeadResult {
  const network = cloneNetwork(initial);
  const optimisers = createOptimisers(network, options.learningRate);

  let best = cloneNetwork(network);
  let bestLoss = Infinity;
  let sinceImprovement = 0;
  let epoch = 0;

  for (; epoch < options.epochs; epoch += 1) {
    const order = shuffled(training, random);

    for (let start = 0; start < order.length; start += options.batchSize) {
      const batch = order.slice(start, start + options.batchSize);
      const gradients = zeroGradients(network);
      for (const sample of batch) {
        const target = sample.labels[head];
        accumulateGradients(network, sample.features, target, weights[target] ?? 1, gradients);
      }
      applyStep(network, gradients, optimisers, batch.length, options.l2);
    }

    const loss = meanLoss(network, head, validation) + l2Penalty(network, options.l2);
    if (loss < bestLoss - 1e-5) {
      bestLoss = loss;
      best = cloneNetwork(network);
      sinceImprovement = 0;
    } else {
      sinceImprovement += 1;
      // Early stopping restores the best weights rather than keeping the last
      // ones, which is the difference between it helping and it doing nothing.
      if (sinceImprovement >= options.patience) break;
    }
  }

  return { network: best, epochs: epoch + 1, loss: bestLoss };
}

/** Mean cross-entropy on the raw logits — temperature is fitted separately. */
export function meanLoss(network: Network, head: HeadId, samples: readonly Sample[]): number {
  if (samples.length === 0) return 0;
  let total = 0;
  for (const sample of samples) {
    const probabilities = softmaxOf(forward(network, sample.features).logits);
    total += -Math.log(Math.max(1e-12, probabilities[sample.labels[head]] ?? 0));
  }
  return total / samples.length;
}

function softmaxOf(logits: Float64Array): number[] {
  let max = -Infinity;
  for (let i = 0; i < logits.length; i += 1) {
    const value = logits[i] ?? 0;
    if (value > max) max = value;
  }
  let total = 0;
  const out: number[] = [];
  for (let i = 0; i < logits.length; i += 1) {
    const value = Math.exp((logits[i] ?? 0) - max);
    out.push(value);
    total += value;
  }
  return total === 0 ? out.map(() => 1 / out.length) : out.map((value) => value / total);
}

/**
 * Temperature scaling (Guo et al.).
 *
 * A single scalar dividing the logits, chosen to minimise held-out negative log
 * likelihood. It cannot change any prediction — dividing by a positive constant
 * preserves the ordering — so it costs nothing in accuracy and buys
 * probabilities that mean what they say. That matters more here than usual: the
 * app shows the number to a person and abstains on it.
 *
 * Searched by golden section over [0.4, 6], which is ample and needs no
 * gradient.
 */
export function fitTemperature(network: Network, head: HeadId, samples: readonly Sample[]): number {
  if (samples.length < 8) return 1;

  const objective = (temperature: number): number => {
    let total = 0;
    for (const sample of samples) {
      const logits = forward(network, sample.features).logits;
      const scaled = new Float64Array(logits.length);
      for (let i = 0; i < logits.length; i += 1) scaled[i] = (logits[i] ?? 0) / temperature;
      const probabilities = softmaxOf(scaled);
      total += -Math.log(Math.max(1e-12, probabilities[sample.labels[head]] ?? 0));
    }
    return total / samples.length;
  };

  const phi = (Math.sqrt(5) - 1) / 2;
  let low = 0.4;
  let high = 6;
  let c = high - phi * (high - low);
  let d = low + phi * (high - low);
  let fc = objective(c);
  let fd = objective(d);

  for (let i = 0; i < 40 && high - low > 1e-3; i += 1) {
    if (fc < fd) {
      high = d;
      d = c;
      fd = fc;
      c = high - phi * (high - low);
      fc = objective(c);
    } else {
      low = c;
      c = d;
      fc = fd;
      d = low + phi * (high - low);
      fd = objective(d);
    }
  }
  return Number(((low + high) / 2).toFixed(4));
}

/**
 * Fit the abstention threshold: selective prediction, done by search.
 *
 * Sort the held-out frames by how uncertain the model was, then walk down the
 * list and take the largest entropy at which accuracy over everything more
 * confident still clears the target. That is the loosest gate that keeps the
 * promise, which matters because every abstention is a frame the user
 * photographed for nothing.
 *
 * If even the most confident decile misses the target, the head is not good
 * enough to answer at all and the threshold collapses to zero — the readout
 * then reports the axis as unmeasured, which is the honest outcome.
 */
export function fitAbstention(
  network: Network,
  head: HeadId,
  samples: readonly Sample[],
  targetAccuracy: number,
): number {
  if (samples.length < 20) return network.abstainEntropy;

  const scored = samples
    .map((sample) => {
      const { probabilities } = forward(network, sample.features);
      const predicted = argmax(probabilities);
      return { entropy: entropyOf(probabilities), correct: predicted === sample.labels[head] };
    })
    .sort((a, b) => a.entropy - b.entropy);

  // A floor on coverage: below this the head is answering so rarely that a high
  // selective accuracy is meaningless.
  const minimumAnswered = Math.max(10, Math.floor(scored.length * 0.15));

  let correct = 0;
  let best = 0;
  for (const [index, entry] of scored.entries()) {
    if (entry.correct) correct += 1;
    const answered = index + 1;
    if (answered < minimumAnswered) continue;
    if (correct / answered >= targetAccuracy) best = entry.entropy;
  }

  // Never gate tighter than the point where nothing gets through, and never
  // looser than "the distribution is uniform", which carries no information.
  return Number(Math.min(1, Math.max(0, best)).toFixed(4));
}

export function evaluateHead(
  network: Network,
  head: HeadId,
  samples: readonly Sample[],
): HeadMetrics {
  const classes = HEAD_CLASSES[head].length;
  const confusion = Array.from({ length: classes }, () => new Array<number>(classes).fill(0));
  let correct = 0;
  let logLoss = 0;
  let abstained = 0;
  let answered = 0;
  let answeredCorrect = 0;

  const bins = 10;
  const binHits = new Array<number>(bins).fill(0);
  const binCounts = new Array<number>(bins).fill(0);
  const binConfidence = new Array<number>(bins).fill(0);

  for (const sample of samples) {
    const { probabilities } = forward(network, sample.features);
    const predicted = argmax(probabilities);
    const actual = sample.labels[head];
    const row = confusion[actual];
    if (row) row[predicted] = (row[predicted] ?? 0) + 1;
    if (predicted === actual) correct += 1;
    logLoss += -Math.log(Math.max(1e-12, probabilities[actual] ?? 0));

    const confidence = probabilities[predicted] ?? 0;
    const entropy = entropyOf(probabilities);
    if (entropy > network.abstainEntropy) abstained += 1;
    else {
      answered += 1;
      if (predicted === actual) answeredCorrect += 1;
    }

    const bin = Math.min(bins - 1, Math.floor(confidence * bins));
    binCounts[bin] = (binCounts[bin] ?? 0) + 1;
    binConfidence[bin] = (binConfidence[bin] ?? 0) + confidence;
    if (predicted === actual) binHits[bin] = (binHits[bin] ?? 0) + 1;
  }

  const total = Math.max(1, samples.length);
  let calibrationError = 0;
  for (let bin = 0; bin < bins; bin += 1) {
    const count = binCounts[bin] ?? 0;
    if (count === 0) continue;
    const accuracy = (binHits[bin] ?? 0) / count;
    const confidence = (binConfidence[bin] ?? 0) / count;
    calibrationError += (count / total) * Math.abs(accuracy - confidence);
  }

  const perClassF1 = computeF1(confusion);
  return {
    accuracy: correct / total,
    macroF1: perClassF1.reduce((sum, value) => sum + value, 0) / Math.max(1, perClassF1.length),
    perClassF1,
    confusion,
    meanLogLoss: logLoss / total,
    calibrationError,
    abstentionRate: abstained / total,
    selectiveAccuracy: answered === 0 ? 0 : answeredCorrect / answered,
    coverage: answered / total,
  };
}

function computeF1(confusion: readonly number[][]): number[] {
  const classes = confusion.length;
  const f1: number[] = [];
  for (let k = 0; k < classes; k += 1) {
    const truePositive = confusion[k]?.[k] ?? 0;
    let predicted = 0;
    let actual = 0;
    for (let i = 0; i < classes; i += 1) {
      predicted += confusion[i]?.[k] ?? 0;
      actual += confusion[k]?.[i] ?? 0;
    }
    const precision = predicted === 0 ? 0 : truePositive / predicted;
    const recall = actual === 0 ? 0 : truePositive / actual;
    f1.push(precision + recall === 0 ? 0 : (2 * precision * recall) / (precision + recall));
  }
  return f1;
}

function entropyOf(probabilities: readonly number[]): number {
  if (probabilities.length <= 1) return 0;
  let entropy = 0;
  for (const p of probabilities) {
    if (p > 0) entropy -= p * Math.log(p);
  }
  return entropy / Math.log(probabilities.length);
}

export interface CrossValidationReport {
  readonly folds: number;
  readonly perHead: Record<HeadId, { accuracy: number; macroF1: number; spread: number }>;
}

/**
 * K-fold cross validation.
 *
 * The single held-out split inside `trainModel` is used for early stopping, so
 * its metrics are optimistic by construction. These are the numbers worth
 * quoting, and the spread across folds is quoted with them — a mean accuracy
 * without a spread hides whether the model is stable or lucky.
 */
export function crossValidate(
  samples: readonly Sample[],
  options: TrainOptions = DEFAULT_TRAIN_OPTIONS,
  folds = 5,
): CrossValidationReport {
  const random = mulberry32(options.seed ^ 0x5f3759df);
  const ordered = shuffled(samples, random);
  const foldSize = Math.floor(ordered.length / folds);

  const accuracies = {} as Record<HeadId, number[]>;
  const f1s = {} as Record<HeadId, number[]>;
  for (const head of HEAD_IDS) {
    accuracies[head] = [];
    f1s[head] = [];
  }

  for (let fold = 0; fold < folds; fold += 1) {
    const start = fold * foldSize;
    const end = fold === folds - 1 ? ordered.length : start + foldSize;
    const test = ordered.slice(start, end);
    const train = [...ordered.slice(0, start), ...ordered.slice(end)];
    if (test.length === 0 || train.length === 0) continue;

    const { model } = trainModel(train, { ...options, seed: options.seed + fold });
    for (const head of HEAD_IDS) {
      const metrics = evaluateHead(model[head], head, test);
      accuracies[head].push(metrics.accuracy);
      f1s[head].push(metrics.macroF1);
    }
  }

  const perHead = {} as Record<HeadId, { accuracy: number; macroF1: number; spread: number }>;
  for (const head of HEAD_IDS) {
    const values = accuracies[head];
    const mean = average(values);
    perHead[head] = {
      accuracy: mean,
      macroF1: average(f1s[head]),
      spread: values.length < 2 ? 0 : Math.sqrt(average(values.map((v) => (v - mean) ** 2))),
    };
  }

  return { folds, perHead };
}

function average(values: readonly number[]): number {
  if (values.length === 0) return 0;
  let sum = 0;
  for (const value of values) sum += value;
  return sum / values.length;
}
