/**
 * The training corpus, and an honest account of where it comes from.
 *
 * There is no labelled dermatology dataset in this repository and there is not
 * going to be one: the app ships no network access, and a corpus of real faces
 * is neither mine to distribute nor something a user should have to trust. So
 * the seed weights are trained on a *simulator of the feature extractor*, not
 * on photographs.
 *
 * What that means precisely:
 *
 *   - Each sample starts from latent skin state — how much sebum, how dry, how
 *     reactive, how pigmented, how lined — drawn from a plausible population.
 *   - The fifty-seven features are then generated from those latents using the
 *     same relationships the extractor is built on, plus noise, plus the
 *     confounds that actually bite: lighting lifts every shine feature at once,
 *     deep pigment suppresses measured erythema, a soft frame flattens texture.
 *   - The labels come from the latents by explicit rule, not from the features.
 *
 * That last point is what makes the exercise worth anything. The model does not
 * get to see the rule; it has to recover it from a noisy, confounded view, and
 * it fails on the samples where the view genuinely does not contain the answer.
 * Those failures are the point — they are what the abstention threshold and the
 * temperature calibration are fitted against.
 *
 * One further thing the simulator models on purpose, because leaving it out
 * would produce a flattering and dishonest number: the label is the person's
 * underlying skin type, but the photograph shows one particular Tuesday. Sebum
 * output swings with the hour and the season, a cold week dries everyone out,
 * a moisturiser applied twenty minutes ago hides dryness, a mattifying primer
 * hides oil. `observe()` inserts that gap, and it is why the type head lands in
 * the eighties rather than the high nineties. A model that scored 98% here
 * would only mean the simulator had been made too easy.
 *
 * What this corpus is: a prior good enough to be useful on day one, and honest
 * about being a prior. What it is not: evidence about real skin. The real
 * signal enters through `personalise.ts`, where the user's own corrections
 * fine-tune the model on the only labels that are actually ground truth for
 * them.
 */

import { mulberry32 } from '../../lib/prng';
import {
  FEATURE_IDS,
  emptyVector,
  toArray,
  type FeatureId,
  type FeatureVector,
} from '../featureSchema';
import { HEAD_IDS, type HeadId } from './classifier';

export interface Sample {
  readonly features: number[];
  /** Class index per head. */
  readonly labels: Record<HeadId, number>;
  /** The latents that produced it, kept for diagnostics and for tests. */
  readonly latents: Latents;
}

export interface Latents {
  /** Sebum output in the T-zone, 0..1. */
  readonly sebumT: number;
  /** Sebum output in the U-zone, 0..1. Much lower than T on combination skin. */
  readonly sebumU: number;
  /** Barrier dryness — flaking, tightness, fine dehydration texture. */
  readonly dryness: number;
  /** Reactivity: how readily the skin flushes and stays flushed. */
  readonly reactivity: number;
  /** Melanin load available to deposit as marks. */
  readonly pigmentBurden: number;
  /** Accumulated structural change: lines, laxity. */
  readonly ageing: number;
  /** Constitutive tone, 0 = deeply pigmented, 1 = very light. */
  readonly tone: number;
  /** Active inflammatory lesion load. */
  readonly lesions: number;
  /** Fatigue: the thing that moves under-eye shadow week to week. */
  readonly fatigue: number;
  // --- capture nuisance, not skin -----------------------------------------
  readonly lighting: number;
  readonly softness: number;
  readonly cast: number;
  readonly landmarkQuality: number;
}

/** Class-defining thresholds. Written once, here, and never inferred. */
export const LABEL_RULES = {
  /** Above this, a zone counts as oily. */
  oilyZone: 0.55,
  /** Below this, a zone counts as not oily. */
  dryZone: 0.35,
  /** Above this dryness the skin is dry rather than merely not oily. */
  dryBarrier: 0.5,
  sensitive: 0.5,
  pigmented: 0.5,
  lined: 0.5,
} as const;

/**
 * The label rule.
 *
 * Deliberately written the way a clinician describes the axes rather than the
 * way the features happen to fall out, so the model is being asked to recover a
 * definition it cannot see rather than to reproduce an arithmetic identity.
 */
export function labelOf(latents: Latents): Record<HeadId, number> {
  const tOily = latents.sebumT >= LABEL_RULES.oilyZone;
  const uOily = latents.sebumU >= LABEL_RULES.oilyZone;
  const uDry = latents.sebumU < LABEL_RULES.dryZone;
  const barrierDry = latents.dryness >= LABEL_RULES.dryBarrier;

  let type: number;
  if (tOily && uOily)
    type = 0; // oily
  else if (!tOily && barrierDry)
    type = 1; // dry
  else if (tOily && (uDry || barrierDry))
    type = 2; // combination
  else if (latents.sebumT >= LABEL_RULES.dryZone && barrierDry)
    type = 2; // combination
  else type = 3; // normal

  return {
    type,
    sensitivity: latents.reactivity >= LABEL_RULES.sensitive ? 0 : 1,
    pigment: latents.pigmentBurden >= LABEL_RULES.pigmented ? 0 : 1,
    ageing: latents.ageing >= LABEL_RULES.lined ? 0 : 1,
  };
}

type Random = () => number;

/** Uniform on [min, max). */
function uniform(random: Random, min: number, max: number): number {
  return min + random() * (max - min);
}

/** Sum of three uniforms — a cheap, bounded stand-in for a normal. */
function bump(random: Random, centre: number, spread: number): number {
  const noise = (random() + random() + random() - 1.5) / 1.5;
  return clamp01(centre + noise * spread);
}

function gaussian(random: Random, sigma: number): number {
  const u = Math.max(1e-9, random());
  const v = random();
  return Math.sqrt(-2 * Math.log(u)) * Math.cos(2 * Math.PI * v) * sigma;
}

/**
 * Draw a latent state.
 *
 * The marginals are chosen so all four type classes are well represented — an
 * unweighted draw from a realistic population would leave "normal" at a few per
 * cent, and no amount of class weighting rescues a class the model has seen
 * fifty times. The class prior is restored later by the temperature fit and by
 * the fact that the app never reports a bare class without its probability.
 */
export function drawLatents(random: Random): Latents {
  // Four broad archetypes drawn evenly, then blurred so the boundaries between
  // them are genuinely fuzzy rather than four separated clusters.
  const archetype = Math.floor(random() * 4);
  let sebumT: number;
  let sebumU: number;
  let dryness: number;

  if (archetype === 0) {
    sebumT = bump(random, 0.78, 0.16);
    sebumU = bump(random, 0.68, 0.18);
    dryness = bump(random, 0.2, 0.16);
  } else if (archetype === 1) {
    sebumT = bump(random, 0.22, 0.14);
    sebumU = bump(random, 0.16, 0.12);
    dryness = bump(random, 0.68, 0.2);
  } else if (archetype === 2) {
    sebumT = bump(random, 0.7, 0.18);
    sebumU = bump(random, 0.24, 0.16);
    dryness = bump(random, 0.45, 0.24);
  } else {
    sebumT = bump(random, 0.44, 0.16);
    sebumU = bump(random, 0.4, 0.16);
    dryness = bump(random, 0.3, 0.16);
  }

  // Reactivity correlates with dryness — a compromised barrier is a reactive
  // one — but not perfectly, which is exactly why it is a separate axis.
  const reactivity = clamp01(0.35 * dryness + 0.65 * bump(random, 0.45, 0.28));
  const tone = uniform(random, 0.05, 0.98);
  // Post-inflammatory marks are both more likely and more persistent on richer
  // tones; the corpus has to carry that or the pigment head learns tone instead.
  const pigmentBurden = clamp01(
    bump(random, 0.42, 0.26) + (1 - tone) * 0.18 + bump(random, 0.0, 0.1),
  );
  const ageing = clamp01(bump(random, 0.45, 0.3));
  const lesions = clamp01(0.45 * sebumT + 0.3 * reactivity + bump(random, 0.15, 0.2) - 0.15);
  const fatigue = bump(random, 0.45, 0.3);

  return {
    sebumT,
    sebumU,
    dryness,
    reactivity,
    pigmentBurden,
    ageing,
    tone,
    lesions,
    fatigue,
    lighting: bump(random, 0.5, 0.22),
    softness: bump(random, 0.3, 0.22),
    cast: bump(random, 0.2, 0.16),
    landmarkQuality: bump(random, 0.72, 0.2),
  };
}

/**
 * The day's state, given the underlying one.
 *
 * Three effects, all of them things that genuinely happen between a person's
 * skin type and the photograph they take of it:
 *
 *   diurnal    sebum output rises through the day and swings with the season,
 *              so a single frame is a noisy read on the underlying rate
 *   weather    a cold, dry week moves everyone towards the dry end at once
 *   products   the confound with teeth. A mattifying primer suppresses shine on
 *              genuinely oily skin; an occlusive moisturiser hides flaking on
 *              genuinely dry skin. Both push the measurement towards the middle,
 *              which is exactly the direction that turns a correct answer into
 *              "normal".
 *
 * The label is not recomputed afterwards. That is the whole point: the model is
 * asked for the underlying type from a frame that only shows today.
 */
export function observe(latents: Latents, random: Random): Latents {
  const diurnal = gaussian(random, 0.11);
  const weather = gaussian(random, 0.1);
  // A quarter of frames are taken over product that masks the thing being
  // measured — a rate chosen to be a real problem without dominating the corpus.
  const masked = random() < 0.25;
  const mattify = masked && latents.sebumT > 0.5 ? uniform(random, 0.15, 0.35) : 0;
  const occlude = masked && latents.dryness > 0.45 ? uniform(random, 0.15, 0.4) : 0;

  return {
    ...latents,
    sebumT: clamp01(latents.sebumT + diurnal - mattify),
    sebumU: clamp01(latents.sebumU + diurnal * 0.8 - mattify * 0.7),
    dryness: clamp01(latents.dryness + weather - occlude),
    reactivity: clamp01(latents.reactivity + gaussian(random, 0.09)),
    fatigue: clamp01(latents.fatigue + gaussian(random, 0.14)),
    lesions: clamp01(latents.lesions + gaussian(random, 0.1)),
    // Pigment and structure move over months, not days, so they barely drift.
    pigmentBurden: clamp01(latents.pigmentBurden + gaussian(random, 0.04)),
    ageing: clamp01(latents.ageing + gaussian(random, 0.03)),
  };
}

/**
 * Generate the feature vector a latent state would produce.
 *
 * Every line here is the extractor's own reasoning run backwards, and the
 * confounds are deliberate:
 *
 *   `lighting` scales every specular feature together, because a brighter room
 *     genuinely does raise measured shine everywhere — the T:U ratio is the
 *     feature that survives it, and the model has to discover that.
 *   `tone` suppresses the erythema index and lifts the melanin index, because
 *     that is what the optics do. A model trained without it would learn
 *     "darker skin is calmer skin", which is the exact failure this app must not
 *     have.
 *   `softness` flattens every texture feature, so a soft frame looks like
 *     smooth skin — which is why capture quality is a feature the model can see
 *     rather than something hidden from it.
 */
export function featuresFor(latents: Latents, random: Random): FeatureVector {
  const vector = emptyVector();
  const noise = (sigma: number): number => gaussian(random, sigma);
  const light = 0.7 + latents.lighting * 0.6;
  const sharp = 1 - latents.softness * 0.65;

  const set = (id: FeatureId, value: number): void => {
    vector[id] = clamp01(value);
  };

  // --- tone and global colour ---------------------------------------------
  set('toneIta', latents.tone + noise(0.03));
  set('melaninGlobal', 0.9 - latents.tone * 0.7 + latents.pigmentBurden * 0.08 + noise(0.05));
  set(
    'erythemaGlobal',
    // Measured redness is real reactivity attenuated by pigment.
    (0.18 + latents.reactivity * 0.5 + latents.lesions * 0.25) * (0.45 + latents.tone * 0.55) +
      noise(0.06),
  );
  set('lightnessSpread', 0.2 + latents.pigmentBurden * 0.45 + latents.lesions * 0.18 + noise(0.06));
  set('erythemaSpread', 0.15 + latents.reactivity * 0.4 + latents.lesions * 0.3 + noise(0.07));

  // --- shine ---------------------------------------------------------------
  const shineT = latents.sebumT * light;
  const shineU = latents.sebumU * light;
  set('shineTZone', shineT + noise(0.06));
  set('shineUZone', shineU + noise(0.06));
  // The ratio feature is log-scaled in the extractor, so it is here too.
  set('shineRatio', clamp01(Math.log2((shineT + 0.05) / (shineU + 0.05)) / 3 + 0.5) + noise(0.04));
  set('shineIntensity', shineT * 0.85 + noise(0.07));
  // Diffuse when it is sebum, tight when it is a lamp — and a bright room makes
  // a point source more likely, which is the confound worth simulating.
  set('shineDiffuseness', 0.75 - latents.lighting * 0.25 + noise(0.1));
  set('shineForehead', shineT * uniform(random, 0.9, 1.1) + noise(0.06));
  set('shineNose', Math.min(1, shineT * uniform(random, 1.0, 1.25)) + noise(0.07));
  set('shineCheek', shineU * uniform(random, 0.85, 1.1) + noise(0.06));
  set('shineChin', shineT * 0.4 + shineU * 0.6 + noise(0.07));

  // --- pores ---------------------------------------------------------------
  // Pore visibility tracks sebum and, separately, structural ageing.
  const pore = 0.15 + latents.sebumT * 0.55 + latents.ageing * 0.25;
  set('poreDensityNose', pore * sharp * uniform(random, 0.9, 1.15) + noise(0.07));
  set('poreDensityCheek', pore * 0.6 * sharp + noise(0.07));
  set('poreSizeNose', 0.2 + latents.sebumT * 0.4 + latents.ageing * 0.25 + noise(0.08));
  set('poreCoverageTZone', pore * 0.8 * sharp + noise(0.07));

  // --- dryness -------------------------------------------------------------
  set('flakeUZone', latents.dryness * 0.85 * sharp + noise(0.07));
  set('flakeTZone', latents.dryness * 0.45 * sharp * (1 - latents.sebumT * 0.5) + noise(0.06));
  set('flakeCheek', latents.dryness * 0.9 * sharp + noise(0.08));
  set(
    'microtextureU',
    (0.2 + latents.dryness * 0.55 + latents.ageing * 0.15) * sharp + noise(0.07),
  );
  set(
    'roughnessGlobal',
    (0.2 + latents.dryness * 0.35 + latents.lesions * 0.3 + latents.ageing * 0.15) * sharp +
      noise(0.06),
  );
  set(
    'roughnessCheek',
    (0.18 + latents.dryness * 0.45 + latents.ageing * 0.12) * sharp + noise(0.07),
  );

  // --- lines ---------------------------------------------------------------
  const line = latents.ageing * sharp;
  set('lineForeheadDensity', line * uniform(random, 0.85, 1.15) + noise(0.07));
  // Alignment is high whenever there are real lines and near chance when there
  // are none, which is what makes it informative beyond raw density.
  set('lineForeheadAlignment', 0.35 + line * 0.5 + noise(0.09));
  set('lineForeheadLongest', line * 0.9 + noise(0.09));
  set('lineGlabella', line * uniform(random, 0.6, 1.0) + noise(0.08));
  set('lineCrowsFeet', line * uniform(random, 0.9, 1.2) + noise(0.07));
  set('lineCrowsFeetLongest', line * 0.85 + noise(0.09));
  set('lineNasolabial', 0.15 + line * 0.75 + noise(0.08));
  set('linePerioral', line * 0.7 + noise(0.08));
  set('lineUnderEye', line * 0.6 + latents.dryness * 0.2 + noise(0.08));

  // --- periorbital ---------------------------------------------------------
  const shadow = latents.fatigue * 0.6 + latents.ageing * 0.3;
  set('underEyeDarkness', 0.15 + shadow * 0.65 + latents.pigmentBurden * 0.2 + noise(0.07));
  set('underEyeVascular', 0.1 + latents.fatigue * 0.55 * latents.tone + noise(0.08));
  set(
    'underEyePigment',
    0.1 + latents.pigmentBurden * 0.6 * (1 - latents.tone * 0.4) + noise(0.08),
  );
  set('underEyeAsymmetry', Math.abs(noise(0.12)) + latents.fatigue * 0.1);
  set('eyebagShadow', latents.fatigue * 0.55 + latents.ageing * 0.35 + noise(0.08));
  set('eyebagSharpness', latents.fatigue * 0.45 + latents.ageing * 0.4 + noise(0.09));
  set('underEyeLineDensity', line * 0.55 + latents.fatigue * 0.2 + noise(0.08));

  // --- pigment -------------------------------------------------------------
  set('spotDensity', latents.pigmentBurden * 0.75 * sharp + noise(0.07));
  set('spotContrast', 0.15 + latents.pigmentBurden * 0.55 + noise(0.08));
  set('spotSizeMean', 0.25 + latents.pigmentBurden * 0.3 + latents.ageing * 0.2 + noise(0.09));
  set('melaninSpreadCheek', 0.15 + latents.pigmentBurden * 0.55 + noise(0.07));
  set('evenness', 1 - (0.2 + latents.pigmentBurden * 0.5 + latents.lesions * 0.2) + noise(0.06));

  // --- vascular ------------------------------------------------------------
  const measuredRed = (0.15 + latents.reactivity * 0.55) * (0.45 + latents.tone * 0.55);
  set('erythemaCheek', measuredRed + latents.lesions * 0.15 + noise(0.07));
  set('erythemaNose', measuredRed * 1.1 + noise(0.08));
  set('erythemaCentralBias', 0.35 + latents.reactivity * 0.4 + noise(0.09));
  set('erythemaPatchiness', 0.15 + latents.reactivity * 0.45 + latents.lesions * 0.2 + noise(0.08));
  set('vesselDensity', latents.reactivity * 0.5 * latents.tone * sharp + noise(0.07));

  // --- lesions -------------------------------------------------------------
  set('lesionDensityTZone', latents.lesions * 0.9 * sharp + noise(0.07));
  set('lesionDensityUZone', latents.lesions * 0.55 * sharp + noise(0.07));
  set('lesionSizeMean', 0.2 + latents.lesions * 0.45 + noise(0.08));

  // --- structure -----------------------------------------------------------
  set('jawlineDefinition', 0.8 - latents.ageing * 0.5 + noise(0.08));
  set('nasolabialDepth', 0.15 + latents.ageing * 0.7 + noise(0.08));

  // --- capture quality -----------------------------------------------------
  set('colourCast', latents.cast + noise(0.04));
  set('landmarkConfidence', latents.landmarkQuality + noise(0.05));

  return vector;
}

export interface CorpusOptions {
  readonly size: number;
  readonly seed: number;
  /**
   * Probability that any one feature is dropped to 0.5, standing in for a
   * region the frame did not cover. Without this the model leans on features it
   * will not always have.
   */
  readonly dropout?: number;
}

export function generateCorpus(options: CorpusOptions): Sample[] {
  const random = mulberry32(options.seed);
  const dropout = options.dropout ?? 0.04;
  const samples: Sample[] = [];

  for (let i = 0; i < options.size; i += 1) {
    const latents = drawLatents(random);
    // Labels from the underlying state, features from the day's state.
    const vector = featuresFor(observe(latents, random), random);
    if (dropout > 0) {
      for (const id of FEATURE_IDS) {
        if (random() < dropout) vector[id] = 0.5;
      }
    }
    samples.push({ features: toArray(vector), labels: labelOf(latents), latents });
  }
  return samples;
}

/** Class counts per head, for the class weights and for the report. */
export function classCounts(samples: readonly Sample[]): Record<HeadId, number[]> {
  const counts = {} as Record<HeadId, number[]>;
  for (const head of HEAD_IDS) counts[head] = [];
  for (const sample of samples) {
    for (const head of HEAD_IDS) {
      const index = sample.labels[head];
      const list = counts[head];
      while (list.length <= index) list.push(0);
      list[index] = (list[index] ?? 0) + 1;
    }
  }
  return counts;
}

/**
 * Inverse-frequency class weights, normalised to mean 1.
 *
 * Without them the type head learns the corpus prior and stops predicting
 * whichever class is rarest, which is a real failure mode even on an evenly
 * drawn corpus once the label rule collapses several archetypes into "normal".
 */
export function classWeights(samples: readonly Sample[], head: HeadId): number[] {
  const counts = classCounts(samples)[head];
  const total = counts.reduce((sum, value) => sum + value, 0);
  if (total === 0) return counts.map(() => 1);
  const raw = counts.map((count) => (count === 0 ? 0 : total / (counts.length * count)));
  const mean = raw.reduce((sum, value) => sum + value, 0) / Math.max(1, raw.length);
  return mean === 0 ? raw.map(() => 1) : raw.map((value) => value / mean);
}

function clamp01(value: number): number {
  return Math.min(1, Math.max(0, value));
}
