/**
 * Skin type, on four axes.
 *
 * The single word — "oily", "dry" — is what people ask for and it is almost
 * useless on its own: two people with oily skin, one of whom flushes at
 * everything and marks for months afterwards, need entirely different routines.
 * Baumann's framework splits the question into four near-independent axes and
 * names the sixteen combinations, and that is what the model's four heads are.
 *
 *   O / D   oily or dry
 *   S / R   sensitive or resistant
 *   P / N   pigmenting or non-pigmenting
 *   W / T   wrinkle-prone or tight
 *
 * Two departures from the framework, both deliberate:
 *
 *   Combination skin is reported as its own primary type rather than folded
 *   into O, because it is the most common answer and the routine that follows
 *   from it is genuinely different — different products on different parts of
 *   the same face. The Baumann letter is still O, and the code says so.
 *
 *   An axis the model would not commit to shows as "?" rather than as a guess.
 *   A four-letter code with a question mark in it is more useful than a
 *   confident wrong letter, because the routine builder can then simply avoid
 *   recommending anything that hinges on that axis.
 */

import {
  HEAD_CLASSES,
  type HeadId,
  type ModelPrediction,
  type Prediction,
} from './model/classifier';
import { severityOf, type SignScore } from './signs';

export type AxisId = 'hydration' | 'sensitivity' | 'pigment' | 'ageing';

export interface AxisReading {
  readonly axis: AxisId;
  readonly label: string;
  /** 'O' | 'D' | 'S' | 'R' | 'P' | 'N' | 'W' | 'T', or '?' when abstained. */
  readonly letter: string;
  /** The word form the readout shows. */
  readonly value: string;
  readonly confidence: number;
  readonly abstained: boolean;
  /** Why, in one sentence, referring to what was measured. */
  readonly rationale: string;
}

export type PrimaryType = 'oily' | 'dry' | 'combination' | 'normal';

export interface SkinTypeResult {
  readonly primary: PrimaryType;
  readonly primaryConfidence: number;
  readonly primaryAbstained: boolean;
  /** Four letters, e.g. "OSPW". Contains '?' for any axis that abstained. */
  readonly code: string;
  /** The named type, when all four axes committed. */
  readonly name: string | null;
  readonly description: string;
  readonly axes: readonly AxisReading[];
  /** Probability over the four primary types, for the readout's bar. */
  readonly primaryProbabilities: readonly number[];
}

const PRIMARY_LABEL: Record<PrimaryType, string> = {
  oily: 'Oily',
  dry: 'Dry',
  combination: 'Combination',
  normal: 'Balanced',
};

const PRIMARY_BLURB: Record<PrimaryType, string> = {
  oily: 'Sebum across the whole face, not only the centre.',
  dry: 'Not enough lipid: the surface scatters light and flakes.',
  combination: 'An oily centre and a drier outer face — two problems on one face.',
  normal: 'Neither end. Sebum and barrier both sit in the middle of the range.',
};

/**
 * The sixteen types.
 *
 * Each description says what the combination means in practice and what it
 * implies for a routine, in the app's own voice — measured, and never
 * diagnostic. These are descriptions of a measurement, not of a person.
 */
export const BAUMANN_TYPES: Record<string, { name: string; description: string }> = {
  OSPW: {
    name: 'Oily, sensitive, pigmenting, wrinkle-prone',
    description:
      'The most demanding combination: everything that inflames leaves a mark, and the marks sit on skin that is also showing line structure. Ordering matters more than ingredients here — one active at a time, introduced slowly.',
  },
  OSPT: {
    name: 'Oily, sensitive, pigmenting, tight',
    description:
      'Breakouts and the marks they leave are the whole story. Structure is holding, so effort belongs on calming inflammation early rather than on anything anti-ageing.',
  },
  OSNW: {
    name: 'Oily, sensitive, non-pigmenting, wrinkle-prone',
    description:
      'Reactive and lined, but marks fade on their own. The tension is between actives that address lines and a barrier that objects to them.',
  },
  OSNT: {
    name: 'Oily, sensitive, non-pigmenting, tight',
    description:
      'Reactive but resilient. Redness and breakouts come and go without leaving much behind, so a simple routine held consistently does most of the work.',
  },
  ORPW: {
    name: 'Oily, resistant, pigmenting, wrinkle-prone',
    description:
      'Tolerates strong actives well, and needs them: pigment and line structure both respond to the same retinoid, and this skin can take one.',
  },
  ORPT: {
    name: 'Oily, resistant, pigmenting, tight',
    description:
      'Uneven tone on skin that puts up with almost anything. Pigment is the target, sun protection is the lever, and the barrier will not fight you.',
  },
  ORNW: {
    name: 'Oily, resistant, non-pigmenting, wrinkle-prone',
    description:
      'Robust skin showing line structure. Well suited to the actives that address it, with little of the irritation that usually limits them.',
  },
  ORNT: {
    name: 'Oily, resistant, non-pigmenting, tight',
    description: 'The least demanding type. Oil control and sun protection cover nearly all of it.',
  },
  DSPW: {
    name: 'Dry, sensitive, pigmenting, wrinkle-prone',
    description:
      'A compromised barrier that also marks and lines. Barrier repair comes first and everything else waits for it — actives on unrepaired skin here make all three problems worse.',
  },
  DSPT: {
    name: 'Dry, sensitive, pigmenting, tight',
    description:
      'Reactive, marking, structurally sound. Inflammation is the thing to prevent, because on this skin it is what creates the pigment.',
  },
  DSNW: {
    name: 'Dry, sensitive, non-pigmenting, wrinkle-prone',
    description:
      'Dryness reads as lines on this skin, and a good part of what looks like ageing is dehydration. Fix the barrier before drawing conclusions about the rest.',
  },
  DSNT: {
    name: 'Dry, sensitive, non-pigmenting, tight',
    description:
      'Straightforward: the barrier is the only real problem. A short routine, chosen for what it leaves out.',
  },
  DRPW: {
    name: 'Dry, resistant, pigmenting, wrinkle-prone',
    description:
      'Dry but tolerant, with pigment and lines to address. Actives are viable; they just need to be delivered in something rich enough.',
  },
  DRPT: {
    name: 'Dry, resistant, pigmenting, tight',
    description:
      'Uneven tone on dry, unreactive skin. Hydration plus a pigment active, and consistent sun protection.',
  },
  DRNW: {
    name: 'Dry, resistant, non-pigmenting, wrinkle-prone',
    description:
      'Line structure on skin that will tolerate what addresses it. Moisture first, then a retinoid at whatever pace stays comfortable.',
  },
  DRNT: {
    name: 'Dry, resistant, non-pigmenting, tight',
    description: 'Undemanding, apart from moisture. Keep it simple and keep it up.',
  },
};

const AXIS_LABEL: Record<AxisId, string> = {
  hydration: 'Oil and moisture',
  sensitivity: 'Reactivity',
  pigment: 'Pigment response',
  ageing: 'Line structure',
};

/**
 * Assemble the type from the model's four heads and the measured signs.
 *
 * The signs are used for the rationale sentences only — never to override the
 * model. Two systems disagreeing in the same readout would be worse than
 * either, so the model owns the answer and the signs explain it.
 */
export function resolveSkinType(
  prediction: ModelPrediction,
  signs: readonly SignScore[],
): SkinTypeResult {
  const type = prediction.type;
  const primary = (HEAD_CLASSES.type[type.index] ?? 'normal') as PrimaryType;

  const axes: AxisReading[] = [
    hydrationAxis(type, primary, signs),
    binaryAxis(
      'sensitivity',
      prediction.sensitivity,
      'S',
      'R',
      'Sensitive',
      'Resistant',
      reactivityRationale(prediction.sensitivity, signs),
    ),
    binaryAxis(
      'pigment',
      prediction.pigment,
      'P',
      'N',
      'Pigmenting',
      'Non-pigmenting',
      pigmentRationale(prediction.pigment, signs),
    ),
    binaryAxis(
      'ageing',
      prediction.ageing,
      'W',
      'T',
      'Wrinkle-prone',
      'Tight',
      ageingRationale(prediction.ageing, signs),
    ),
  ];

  const code = axes.map((axis) => axis.letter).join('');
  const named = BAUMANN_TYPES[code];

  return {
    primary,
    primaryConfidence: type.confidence,
    primaryAbstained: type.abstained,
    code,
    name: named ? nameFor(named.name, primary) : null,
    description: named
      ? describeCode(named.description, primary)
      : partialDescription(primary, axes),
    axes,
    primaryProbabilities: type.probabilities,
  };
}

/**
 * The framework has no letter for combination skin, so it codes as O — and a
 * card that reads "ORPT · oily, resistant..." directly above an axis saying
 * "Combination, 99%" is a contradiction on its face. The code stays O, because
 * that is what the framework says and what its published descriptions are
 * written against; the name says what was actually measured.
 */
function nameFor(baumannName: string, primary: PrimaryType): string {
  if (primary !== 'combination') return baumannName;
  return baumannName.replace(/^Oily/u, 'Combination');
}

function describeCode(description: string, primary: PrimaryType): string {
  if (primary !== 'combination') return description;
  return `${description} The code reads O because combination skin behaves as oily skin does where the oil is; the routine treats the two halves of the face differently.`;
}

function hydrationAxis(
  type: Prediction,
  primary: PrimaryType,
  signs: readonly SignScore[],
): AxisReading {
  // Combination maps to O in the code, because its centre behaves as oily
  // skin does. Balanced takes whichever of oily/dry the model leaned towards,
  // which is the honest reading of a distribution that did not pick an end.
  let letter: string;
  if (type.abstained) letter = '?';
  else if (primary === 'oily' || primary === 'combination') letter = 'O';
  else if (primary === 'dry') letter = 'D';
  else {
    const oily = type.probabilities[0] ?? 0;
    const dry = type.probabilities[1] ?? 0;
    letter = oily >= dry ? 'O' : 'D';
  }

  const oiliness = severityOf(signs, 'oiliness');
  const dryness = severityOf(signs, 'dryness');
  const rationale =
    primary === 'combination'
      ? `T-zone shine at ${oiliness}/100 with the outer face at ${dryness}/100 for dryness.`
      : primary === 'oily'
        ? `Shine across the face, ${oiliness}/100, without the flaking that would argue against it.`
        : primary === 'dry'
          ? `Flaking and roughness at ${dryness}/100, with little measurable sebum.`
          : `Neither shine (${oiliness}/100) nor flaking (${dryness}/100) is doing much.`;

  return {
    axis: 'hydration',
    label: AXIS_LABEL.hydration,
    letter,
    value: type.abstained ? 'Not clear from this photograph' : PRIMARY_LABEL[primary],
    confidence: type.confidence,
    abstained: type.abstained,
    rationale: type.abstained
      ? 'Shine and dryness both read mid-range — a frame under makeup or fresh moisturiser will do this.'
      : rationale,
  };
}

function binaryAxis(
  axis: AxisId,
  prediction: Prediction,
  positive: string,
  negative: string,
  positiveLabel: string,
  negativeLabel: string,
  rationale: string,
): AxisReading {
  const isPositive = prediction.index === 0;
  return {
    axis,
    label: AXIS_LABEL[axis],
    letter: prediction.abstained ? '?' : isPositive ? positive : negative,
    value: prediction.abstained
      ? 'Not clear from this photograph'
      : isPositive
        ? positiveLabel
        : negativeLabel,
    confidence: prediction.confidence,
    abstained: prediction.abstained,
    rationale,
  };
}

function reactivityRationale(prediction: Prediction, signs: readonly SignScore[]): string {
  if (prediction.abstained) {
    return 'Not enough separation between even colour and patchy colour to call it.';
  }
  const reactivity = severityOf(signs, 'sensitivity');
  const redness = severityOf(signs, 'redness');
  return prediction.index === 0
    ? `Patchy redness and visible fine vessels: reactivity ${reactivity}/100 against overall redness ${redness}/100.`
    : `Colour is even rather than patchy — reactivity reads ${reactivity}/100.`;
}

function pigmentRationale(prediction: Prediction, signs: readonly SignScore[]): string {
  if (prediction.abstained) return 'Marks and shadow were hard to separate in this frame.';
  const uneven = severityOf(signs, 'unevenTone');
  return prediction.index === 0
    ? `Discrete marks and lightness spread put unevenness at ${uneven}/100 — this skin holds a mark after it heals.`
    : `Tone is even at ${uneven}/100: marks are unlikely to outlast what caused them.`;
}

function ageingRationale(prediction: Prediction, signs: readonly SignScore[]): string {
  if (prediction.abstained) return 'Line structure was ambiguous — a soft frame flattens it.';
  const forehead = severityOf(signs, 'foreheadLines');
  const crows = severityOf(signs, 'crowsFeet');
  return prediction.index === 0
    ? `Established lines: forehead ${forehead}/100, eye corners ${crows}/100, running the way real lines run.`
    : `Little established line structure — forehead ${forehead}/100, eye corners ${crows}/100.`;
}

/** When one or more axes abstained, describe what is known and say what is not. */
function partialDescription(primary: PrimaryType, axes: readonly AxisReading[]): string {
  const unknown = axes.filter((axis) => axis.abstained).map((axis) => axis.label.toLowerCase());
  const known = PRIMARY_BLURB[primary];
  if (unknown.length === 0) return known;
  const list =
    unknown.length === 1
      ? (unknown[0] ?? '')
      : `${unknown.slice(0, -1).join(', ')} and ${unknown.at(-1) ?? ''}`;
  return `${known} The reading could not settle ${list} from this photograph, so nothing below depends on ${unknown.length === 1 ? 'it' : 'them'}.`;
}

/** Axes the routine builder is allowed to rely on. */
export function settledAxes(result: SkinTypeResult): AxisId[] {
  return result.axes.filter((axis) => !axis.abstained).map((axis) => axis.axis);
}

export function axisLetter(result: SkinTypeResult, axis: AxisId): string {
  return result.axes.find((entry) => entry.axis === axis)?.letter ?? '?';
}

/** True when the axis committed to its first class (O, S, P or W). */
export function axisIs(result: SkinTypeResult, axis: AxisId, letter: string): boolean {
  return axisLetter(result, axis) === letter;
}

export const HEAD_TO_AXIS: Record<HeadId, AxisId> = {
  type: 'hydration',
  sensitivity: 'sensitivity',
  pigment: 'pigment',
  ageing: 'ageing',
};

export { PRIMARY_LABEL, PRIMARY_BLURB };
