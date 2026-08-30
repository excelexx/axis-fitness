/**
 * On-device fine-tuning from the user's own corrections.
 *
 * The seed weights come from a simulator. This is where real information enters
 * the model, and it is the only place it does: when the readout says
 * "combination" and the person says "no, I'm dry", that correction is a genuine
 * label for a genuine face — theirs — and it is worth more than any amount of
 * synthetic prior for that one person.
 *
 * Fine-tuning on a handful of examples is a good way to destroy a model, so the
 * three guards below are the substance of this file:
 *
 *   elastic anchoring   the loss includes a penalty on moving away from the
 *                       seed weights, not just on being large. Five corrections
 *                       nudge the boundary; they cannot relocate it. This is
 *                       elastic weight consolidation with a uniform importance
 *                       prior — the cheap version, and enough here.
 *   last layer only     the hidden layer is frozen. The features it composes
 *                       were learned from thousands of samples; the corrections
 *                       adjust how those compositions are weighed, not what
 *                       they are.
 *   replay              each correction is trained alongside a sample of the
 *                       original corpus, so the model keeps working for the
 *                       cases the user has never corrected.
 *
 * Everything stays on the device. The corrections live in the encrypted vault
 * with everything else, and nothing about them is ever transmitted, because
 * there is nowhere for this app to transmit to.
 */

import type { SkinCorrection } from '../../domain/types';
import { mulberry32 } from '../../lib/prng';
import { FEATURE_IDS } from '../featureSchema';
import {
  HEAD_CLASSES,
  HEAD_IDS,
  accumulateGradients,
  applyStep,
  cloneNetwork,
  createOptimisers,
  forward,
  type HeadId,
  type ModelWeights,
  type Network,
} from './classifier';
import { generateCorpus, type Sample } from './corpus';
import { argmax } from './matrix';

/**
 * One correction. Defined in the domain, because it is persisted in the vault
 * and the validator that guards decryption lives there.
 */
export type Correction = SkinCorrection;

export interface PersonaliseOptions {
  /** Steps over the correction set. Small: this is a nudge, not a retrain. */
  readonly epochs: number;
  readonly learningRate: number;
  /** Pull back towards the seed weights. Higher means more conservative. */
  readonly anchorStrength: number;
  /** Corpus samples replayed per correction, to prevent forgetting. */
  readonly replayPerCorrection: number;
  readonly seed: number;
  /** How much more a correction counts than a replayed sample. */
  readonly correctionWeight: number;
}

export const DEFAULT_PERSONALISE_OPTIONS: PersonaliseOptions = {
  epochs: 40,
  learningRate: 0.012,
  anchorStrength: 0.06,
  replayPerCorrection: 24,
  seed: 991,
  correctionWeight: 6,
};

/** Below this many corrections for a head, the seed weights are left alone. */
export const MIN_CORRECTIONS = 3;

export interface PersonaliseResult {
  readonly model: ModelWeights;
  /** Heads that were actually adjusted. */
  readonly adjusted: readonly HeadId[];
  /** Corrections the tuned model now gets right, per head. */
  readonly agreementBefore: Record<HeadId, number>;
  readonly agreementAfter: Record<HeadId, number>;
}

/**
 * Fine-tune the seed model on a set of corrections.
 *
 * Returns a new model; the seed is never mutated, so the app can always fall
 * back to it and the user can always reset personalisation.
 */
export function personalise(
  seed: ModelWeights,
  corrections: readonly Correction[],
  options: PersonaliseOptions = DEFAULT_PERSONALISE_OPTIONS,
): PersonaliseResult {
  const model = {} as ModelWeights;
  for (const head of HEAD_IDS) model[head] = cloneNetwork(seed[head]);

  const adjusted: HeadId[] = [];
  const agreementBefore = {} as Record<HeadId, number>;
  const agreementAfter = {} as Record<HeadId, number>;

  for (const head of HEAD_IDS) {
    const forHead = corrections.filter((correction) => correction.head === head);
    agreementBefore[head] = agreement(seed[head], forHead);
    agreementAfter[head] = agreementBefore[head];

    if (forHead.length < MIN_CORRECTIONS) continue;

    model[head] = tuneHead(seed[head], head, forHead, options);
    agreementAfter[head] = agreement(model[head], forHead);
    adjusted.push(head);
  }

  return { model, adjusted, agreementBefore, agreementAfter };
}

function tuneHead(
  seed: Network,
  head: HeadId,
  corrections: readonly Correction[],
  options: PersonaliseOptions,
): Network {
  const network = cloneNetwork(seed);
  const optimisers = createOptimisers(network, options.learningRate);
  const random = mulberry32(options.seed + corrections.length);

  // Replay is drawn once and reused, so the tuning run is deterministic — the
  // same corrections always produce the same model, which is what makes the
  // "reset personalisation" button trustworthy.
  const replay = generateCorpus({
    size: corrections.length * options.replayPerCorrection,
    seed: options.seed,
  });

  const batch: { features: readonly number[]; label: number; weight: number }[] = [
    ...corrections.map((correction) => ({
      features: correction.features,
      label: correction.label,
      weight: options.correctionWeight,
    })),
    ...replay.map((sample: Sample) => ({
      features: sample.features,
      label: sample.labels[head],
      weight: 1,
    })),
  ];

  for (let epoch = 0; epoch < options.epochs; epoch += 1) {
    const order = shuffle(batch, random);
    for (let start = 0; start < order.length; start += 32) {
      const slice = order.slice(start, start + 32);
      const gradients = zeroLike(network);
      for (const item of slice) {
        accumulateGradients(network, item.features, item.label, item.weight, gradients);
      }
      // The hidden layer is frozen: zero its gradients before the step rather
      // than not computing them, so the backward pass through it still reaches
      // nothing but stays a single code path.
      if (gradients.hiddenWeights) gradients.hiddenWeights.fill(0);
      if (gradients.hiddenBias) gradients.hiddenBias.fill(0);

      anchor(
        gradients.outputWeights,
        network.outputWeights.data,
        seed.outputWeights.data,
        options.anchorStrength,
      );
      anchor(gradients.outputBias, network.outputBias, seed.outputBias, options.anchorStrength);

      applyStep(network, gradients, optimisers, slice.length, 0);
    }
  }

  // Calibration is not re-fitted: there is no held-out set to fit it on, and a
  // temperature fitted on the same handful of corrections would be meaningless.
  return network;
}

/** Gradient of the anchoring penalty: pull each weight back towards the seed. */
function anchor(
  gradients: Float64Array,
  current: Float64Array,
  reference: Float64Array,
  strength: number,
): void {
  if (strength <= 0) return;
  for (let i = 0; i < gradients.length; i += 1) {
    gradients[i] = (gradients[i] ?? 0) + strength * ((current[i] ?? 0) - (reference[i] ?? 0));
  }
}

function zeroLike(network: Network): {
  hiddenWeights: Float64Array | null;
  hiddenBias: Float64Array | null;
  outputWeights: Float64Array;
  outputBias: Float64Array;
} {
  return {
    hiddenWeights: network.hiddenWeights
      ? new Float64Array(network.hiddenWeights.data.length)
      : null,
    hiddenBias: network.hiddenBias ? new Float64Array(network.hiddenBias.length) : null,
    outputWeights: new Float64Array(network.outputWeights.data.length),
    outputBias: new Float64Array(network.outputBias.length),
  };
}

function agreement(network: Network, corrections: readonly Correction[]): number {
  if (corrections.length === 0) return 1;
  let correct = 0;
  for (const correction of corrections) {
    const { probabilities } = forward(network, correction.features);
    if (argmax(probabilities) === correction.label) correct += 1;
  }
  return correct / corrections.length;
}

function shuffle<T>(items: readonly T[], random: () => number): T[] {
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

/** Validates a correction before it is allowed near the model. */
export function isValidCorrection(value: Correction): boolean {
  if (!HEAD_IDS.includes(value.head)) return false;
  if (!Number.isInteger(value.label)) return false;
  if (value.label < 0 || value.label >= HEAD_CLASSES[value.head].length) return false;
  if (value.features.length !== FEATURE_IDS.length) return false;
  return value.features.every(
    (feature) => Number.isFinite(feature) && feature >= 0 && feature <= 1,
  );
}

/**
 * How much personalisation is in effect, for the settings screen.
 *
 * Reported as a count per head rather than a single "trained" flag: a user who
 * has corrected the type axis four times and never touched pigment should see
 * exactly that, not a claim that the whole model is personal to them.
 */
export function personalisationSummary(
  corrections: readonly Correction[],
): Record<HeadId, { count: number; active: boolean }> {
  const summary = {} as Record<HeadId, { count: number; active: boolean }>;
  for (const id of HEAD_IDS) {
    const count = corrections.filter((correction) => correction.head === id).length;
    summary[id] = { count, active: count >= MIN_CORRECTIONS };
  }
  return summary;
}
