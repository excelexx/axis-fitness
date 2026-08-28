import type { MetricId, ModuleId } from '../domain/types';

/**
 * The vocabulary the goal parser understands.
 *
 * The handoff describes an AI that turns a sentence into a measurement plan.
 * There is no model here and no API call — this is a lexicon and a set of
 * rules. It is worse than a language model at unusual phrasings and better at
 * everything that matters for this app: it is deterministic, it runs offline in
 * under a millisecond, it cannot hallucinate a metric the app cannot measure,
 * and its whole behaviour is visible in one file and pinned by tests.
 */

export interface BodyPartTerm {
  /** Matched as a whole word, longest phrase first. */
  readonly phrases: readonly string[];
  readonly metrics: readonly MetricId[];
  readonly module: ModuleId;
  /** How the part is named in a generated goal title. */
  readonly noun: string;
  /** Ratios only make sense against a denominator; this marks the candidates. */
  readonly role: 'numerator' | 'denominator' | 'plain';
}

export const BODY_PARTS: readonly BodyPartTerm[] = [
  {
    phrases: ['calves', 'calf', 'lower legs', 'lower leg', 'gastrocnemius'],
    metrics: ['calfLeft', 'calfRight'],
    module: 'body',
    noun: 'Calves',
    role: 'numerator',
  },
  {
    phrases: ['shoulders', 'shoulder', 'delts', 'deltoids', 'upper back'],
    metrics: ['shoulder'],
    module: 'body',
    noun: 'Shoulders',
    role: 'numerator',
  },
  {
    phrases: ['thighs', 'thigh', 'quads', 'quadriceps', 'hamstrings'],
    metrics: ['thigh'],
    module: 'body',
    noun: 'Thighs',
    role: 'numerator',
  },
  {
    phrases: [
      'waist',
      'waistline',
      'midsection',
      'belly',
      'stomach',
      'tummy',
      'gut',
      'love handles',
    ],
    metrics: ['waist'],
    module: 'body',
    noun: 'Waist',
    role: 'denominator',
  },
  {
    phrases: [
      'acne',
      'pimples',
      'spots',
      'breakouts',
      'zits',
      'blemishes',
      'whiteheads',
      'blackheads',
    ],
    metrics: ['lesionCount', 'rednessIndex', 'pihCoverage'],
    module: 'face',
    noun: 'Acne',
    role: 'plain',
  },
  {
    phrases: ['redness', 'rosacea', 'irritation', 'inflammation', 'flushing'],
    metrics: ['rednessIndex'],
    module: 'face',
    noun: 'Redness',
    role: 'plain',
  },
  {
    phrases: [
      'hyperpigmentation',
      'dark spots',
      'dark marks',
      'acne scars',
      'scarring',
      'scars',
      'pih',
      'discolouration',
      'discoloration',
    ],
    metrics: ['pihCoverage'],
    module: 'face',
    noun: 'Marks',
    role: 'plain',
  },
  {
    phrases: ['texture', 'pores', 'smoothness', 'skin texture', 'bumpy skin'],
    metrics: ['textureUniformity'],
    module: 'face',
    noun: 'Texture',
    role: 'plain',
  },
  {
    phrases: ['skin', 'complexion', 'face'],
    metrics: ['lesionCount', 'rednessIndex', 'pihCoverage'],
    module: 'face',
    noun: 'Skin',
    role: 'plain',
  },
];

/** Words that say which way a metric should move. */
export const INCREASE_WORDS = [
  'bigger',
  'larger',
  'grow',
  'growing',
  'gain',
  'gaining',
  'build',
  'building',
  'increase',
  'increasing',
  'more',
  'thicker',
  'wider',
  'broader',
  'bulk',
  'up',
  'add',
  // Comparatives that state a floor: "calves over 40 cm".
  'over',
  'above',
  'beyond',
] as const;

export const DECREASE_WORDS = [
  'smaller',
  'slimmer',
  'slim',
  'shrink',
  'lose',
  'losing',
  'reduce',
  'reducing',
  'less',
  'fewer',
  'trim',
  'leaner',
  'lean',
  'narrower',
  'tighter',
  'down',
  'clear',
  'clearing',
  'clean',
  'fix',
  'heal',
  'calm',
  'flatter',
  'drop',
  'cut',
  // Comparatives that state a ceiling: "waist under 32 inches".
  'under',
  'below',
  'beneath',
] as const;

export const HOLD_WORDS = [
  'keep',
  'keeping',
  'maintain',
  'maintaining',
  'hold',
  'holding',
  'same',
  'stable',
  'flat',
  'steady',
  'unchanged',
] as const;

/**
 * Negations and clause separators are expressed as one regular expression in
 * parser.ts (CLAUSE_BOUNDARY) — they have to be applied in a single left-to-right
 * pass, so listing them here as arrays would be a second source of truth.
 */
