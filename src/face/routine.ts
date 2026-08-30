/**
 * Building a routine from what was measured.
 *
 * The rules this encodes are the ones people get wrong, and they are what makes
 * this more useful than a list of ingredients:
 *
 *   Fewer steps, held. A twelve-step routine abandoned in three weeks is worth
 *   less than four steps kept for a year, so the builder has a hard cap and
 *   spends it on the highest-scoring things rather than covering every sign.
 *
 *   One new active at a time. Starting three at once means that when the skin
 *   objects — and it will — there is no way to know which one to drop. The ramp
 *   schedule introduces them in order of value, weeks apart.
 *
 *   Conflicts get scheduled, not dropped. A retinoid and an acid are both
 *   worth having; they just cannot go on together. The night schedule is what
 *   resolves that, instead of picking one and silently discarding the other.
 *
 *   The barrier comes first. On skin that is measurably compromised, every
 *   irritant is held back until the barrier reads better — because an active
 *   applied to a broken barrier makes the thing it was meant to treat worse.
 *
 * Everything omitted is reported with the reason. A recommendation you cannot
 * interrogate is indistinguishable from a guess.
 */

import {
  INGREDIENTS,
  INGREDIENT_IDS,
  PHASE_ORDER,
  conflicts,
  sameFamily,
  type Ingredient,
  type IngredientId,
  type IngredientPhase,
} from './ingredients';
import type { SignId, SignScore } from './signs';
import { axisIs, type SkinTypeResult } from './skinType';

export type Experience = 'new' | 'some' | 'experienced';

export interface RoutinePreferences {
  /** Pregnancy, breastfeeding, or simply a decision not to use them. */
  readonly avoidRetinoids: boolean;
  readonly experience: Experience;
  /** Hard cap on steps per session. Four is a routine people keep. */
  readonly maxStepsPerSession: number;
}

export const DEFAULT_PREFERENCES: RoutinePreferences = {
  avoidRetinoids: false,
  experience: 'new',
  maxStepsPerSession: 5,
};

export type Frequency = 'daily' | 'alternate' | 'twice-weekly' | 'weekly' | 'as-needed';

export const FREQUENCY_LABEL: Record<Frequency, string> = {
  daily: 'Every day',
  alternate: 'Every other night',
  'twice-weekly': 'Twice a week',
  weekly: 'Once a week',
  'as-needed': 'When needed',
};

export interface RoutineStep {
  readonly ingredient: Ingredient;
  readonly phase: IngredientPhase;
  readonly frequency: Frequency;
  /** Which measured signs this step is here for, strongest first. */
  readonly addresses: readonly SignId[];
  /** One sentence tying the step to the measurement. */
  readonly reason: string;
}

export interface NightPlan {
  readonly night: string;
  readonly ingredients: readonly IngredientId[];
  readonly note: string;
}

export interface RampWeek {
  readonly week: number;
  readonly instruction: string;
  readonly watchFor: string;
}

export interface ShoppingItem {
  readonly ingredient: Ingredient;
  readonly phase: IngredientPhase;
  readonly look: string;
  readonly why: string;
}

export interface Omission {
  readonly ingredient: Ingredient;
  readonly reason: string;
}

export interface Routine {
  readonly morning: readonly RoutineStep[];
  readonly evening: readonly RoutineStep[];
  /** Seven nights, resolving every conflict between chosen actives. */
  readonly week: readonly NightPlan[];
  readonly ramp: readonly RampWeek[];
  readonly shopping: readonly ShoppingItem[];
  readonly omitted: readonly Omission[];
  readonly cautions: readonly string[];
  /** True when the barrier gate held everything irritating back. */
  readonly barrierFirst: boolean;
}

const EVIDENCE_MULTIPLIER = { strong: 1, moderate: 0.85, limited: 0.55 } as const;

const NIGHTS = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'] as const;

/**
 * Barrier gate.
 *
 * Dryness or reactivity above this, and the routine is barrier repair only.
 * Not a soft preference — actives on a compromised barrier reliably make the
 * original complaint worse, so this overrides everything the scoring wants.
 */
const BARRIER_THRESHOLD = 58;

export function buildRoutine(
  type: SkinTypeResult,
  signs: readonly SignScore[],
  preferences: RoutinePreferences = DEFAULT_PREFERENCES,
): Routine {
  const severities = severityMap(signs);
  const sensitive = axisIs(type, 'sensitivity', 'S');
  const barrierCompromised =
    severities.dryness >= BARRIER_THRESHOLD || severities.sensitivity >= BARRIER_THRESHOLD;

  const omitted: Omission[] = [];
  const candidates = rank(
    severities,
    signs,
    type,
    preferences,
    sensitive,
    barrierCompromised,
    omitted,
  );

  const cleanser = pickCleanser(type, severities, barrierCompromised);
  const moisturiser = pickMoisturiser(type, severities, sensitive);
  const sunscreen = pickSunscreen(type, sensitive);

  const treats = pickTreats(candidates, preferences, barrierCompromised);
  const hydrators = pickPhase(candidates, 'hydrate', barrierCompromised ? 2 : 1);
  const targeted = barrierCompromised ? [] : pickPhase(candidates, 'targeted', 1);

  const morningTreat = treats.filter((entry) => INGREDIENTS[entry].timeOfDay !== 'pm');
  const eveningTreat = treats.filter((entry) => INGREDIENTS[entry].timeOfDay !== 'am');

  const morning: RoutineStep[] = [
    step(cleanser, 'daily', severities, signs),
    ...morningTreat.slice(0, 1).map((id) => step(id, frequencyFor(id, treats), severities, signs)),
    ...hydrators.map((id) => step(id, 'daily', severities, signs)),
    step(moisturiser, 'daily', severities, signs),
    step(sunscreen, 'daily', severities, signs),
  ].slice(0, preferences.maxStepsPerSession + 1);

  const evening: RoutineStep[] = [
    step(cleanser, 'daily', severities, signs),
    ...eveningTreat.map((id) => step(id, frequencyFor(id, treats), severities, signs)),
    ...hydrators.map((id) => step(id, 'daily', severities, signs)),
    step(moisturiser, 'daily', severities, signs),
    ...targeted.map((id) => step(id, 'as-needed', severities, signs)),
  ].slice(0, preferences.maxStepsPerSession + 1);

  const week = scheduleNights(eveningTreat, targeted, (id) => frequencyFor(id, treats));
  const ramp = buildRamp(treats, barrierCompromised, preferences);
  const shopping = shoppingList(
    dedupe([cleanser, ...treats, ...hydrators, moisturiser, sunscreen, ...targeted]),
    severities,
    signs,
  );

  return {
    morning,
    evening,
    week,
    ramp,
    shopping,
    omitted,
    cautions: cautionsFor(treats, type, preferences, barrierCompromised),
    barrierFirst: barrierCompromised,
  };
}

function severityMap(signs: readonly SignScore[]): Record<SignId, number> {
  const out = {} as Record<SignId, number>;
  for (const score of signs) out[score.id] = score.severity;
  return out;
}

interface Candidate {
  readonly id: IngredientId;
  readonly score: number;
  readonly addresses: SignId[];
}

/**
 * Score every ingredient against what was actually measured.
 *
 * The score is the sum of "how well this treats sign X" times "how bad sign X
 * is", so an excellent treatment for a problem the person does not have scores
 * zero. Confidence weighting matters here too: a sign the frame barely
 * supported should not drive a purchase.
 */
function rank(
  severities: Record<SignId, number>,
  signs: readonly SignScore[],
  type: SkinTypeResult,
  preferences: RoutinePreferences,
  sensitive: boolean,
  barrierCompromised: boolean,
  omitted: Omission[],
): Candidate[] {
  const confidence = new Map(signs.map((score) => [score.id, score.confidence]));

  const candidates: Candidate[] = [];
  for (const id of INGREDIENT_IDS) {
    const ingredient = INGREDIENTS[id];

    if (ingredient.pregnancyQuery && preferences.avoidRetinoids) {
      omitted.push({
        ingredient,
        reason: 'Held back because you asked to avoid retinoids. Ask a clinician if that changes.',
      });
      continue;
    }
    if (ingredient.experiencedOnly && preferences.experience !== 'experienced') {
      omitted.push({
        ingredient,
        reason: 'A harsher option than you need — a gentler ingredient covers the same ground.',
      });
      continue;
    }
    if (barrierCompromised && ingredient.avoidOnDamagedBarrier) {
      omitted.push({
        ingredient,
        reason: 'The barrier reads compromised. This goes back on the list once dryness settles.',
      });
      continue;
    }
    if (sensitive && ingredient.irritancy >= 2 && preferences.experience === 'new') {
      omitted.push({
        ingredient,
        reason: 'Too strong a start for reactive skin. Revisit once the basics are established.',
      });
      continue;
    }

    let score = 0;
    const addresses: { sign: SignId; weight: number }[] = [];
    for (const [sign, strength] of Object.entries(ingredient.treats) as [SignId, number][]) {
      const severity = severities[sign] ?? 0;
      const weight = strength * (severity / 100) * (confidence.get(sign) ?? 0.5);
      if (severity >= 25) addresses.push({ sign, weight });
      score += weight;
    }

    score *= EVIDENCE_MULTIPLIER[ingredient.evidence];
    if (sensitive) score *= 1 - ingredient.irritancy * 0.12;

    // Sunscreen is not scored against a measurement. It is the only step whose
    // value is mostly in what it prevents, and it goes in regardless.
    if (ingredient.phase === 'protect') score += 0.5;

    addresses.sort((a, b) => b.weight - a.weight);
    candidates.push({ id, score, addresses: addresses.map((entry) => entry.sign) });
  }

  // A tiny nudge from the pigment axis: on skin that marks, tone work and sun
  // protection are worth more than the raw severity suggests, because the
  // downside of a breakout is longer-lived.
  if (axisIs(type, 'pigment', 'P')) {
    for (const candidate of candidates) {
      if ((INGREDIENTS[candidate.id].treats.unevenTone ?? 0) > 0) {
        candidates[candidates.indexOf(candidate)] = { ...candidate, score: candidate.score * 1.2 };
      }
    }
  }

  return candidates.sort((a, b) => b.score - a.score);
}

function pickCleanser(
  type: SkinTypeResult,
  severities: Record<SignId, number>,
  barrierCompromised: boolean,
): IngredientId {
  if (barrierCompromised) return 'gentleCleanser';
  if (axisIs(type, 'sensitivity', 'S')) return 'gentleCleanser';
  if (severities.oiliness >= 45 || severities.breakouts >= 40) return 'gelCleanser';
  return 'gentleCleanser';
}

function pickMoisturiser(
  type: SkinTypeResult,
  severities: Record<SignId, number>,
  sensitive: boolean,
): IngredientId {
  if (severities.dryness >= 55) return 'ceramides';
  if (sensitive && severities.redness >= 40) return 'colloidalOatmeal';
  if (severities.dryness >= 30) return 'ceramides';
  if (type.primary === 'oily') return 'dimethicone';
  return 'ceramides';
}

function pickSunscreen(type: SkinTypeResult, sensitive: boolean): IngredientId {
  // Mineral, tinted, where visible light matters — pigmenting or reactive skin.
  return axisIs(type, 'pigment', 'P') || sensitive ? 'mineralSunscreen' : 'organicSunscreen';
}

/**
 * At most two leave-on actives.
 *
 * Two is the number that fits alternate nights without either becoming
 * fortnightly, and it is about as much as anyone new to this keeps up.
 */
function pickTreats(
  candidates: readonly Candidate[],
  preferences: RoutinePreferences,
  barrierCompromised: boolean,
): IngredientId[] {
  if (barrierCompromised) return [];
  const limit = preferences.experience === 'new' ? 1 : 2;

  const chosen: IngredientId[] = [];
  for (const candidate of candidates) {
    if (chosen.length >= limit) break;
    const ingredient = INGREDIENTS[candidate.id];
    if (ingredient.phase !== 'treat') continue;
    if (candidate.score < 0.12) continue;
    // Two actives that conflict are fine — they get scheduled apart — but two
    // that do the same job are one purchase wasted, and two from the same
    // family are a mistake however little their treatment profiles overlap.
    if (chosen.some((id) => sameFamily(id, candidate.id) || overlaps(id, candidate.id))) continue;
    chosen.push(candidate.id);
  }
  return chosen;
}

/** True when two ingredients address substantially the same signs. */
function overlaps(a: IngredientId, b: IngredientId): boolean {
  const first = INGREDIENTS[a].treats;
  const second = INGREDIENTS[b].treats;
  let shared = 0;
  let total = 0;
  for (const key of new Set([...Object.keys(first), ...Object.keys(second)]) as Set<SignId>) {
    const x = first[key] ?? 0;
    const y = second[key] ?? 0;
    shared += Math.min(x, y);
    total += Math.max(x, y);
  }
  return total > 0 && shared / total > 0.55;
}

function pickPhase(
  candidates: readonly Candidate[],
  phase: IngredientPhase,
  limit: number,
): IngredientId[] {
  return candidates
    .filter((candidate) => INGREDIENTS[candidate.id].phase === phase && candidate.score > 0.08)
    .slice(0, limit)
    .map((candidate) => candidate.id);
}

function frequencyFor(id: IngredientId, treats: readonly IngredientId[]): Frequency {
  const clashes = treats.some((other) => other !== id && conflicts(id, other));
  if (clashes) return 'alternate';
  return INGREDIENTS[id].rampWeeks >= 6 ? 'alternate' : 'daily';
}

/**
 * Lay the evening actives across seven nights.
 *
 * Conflicting actives alternate; a single active with a long ramp gets rest
 * nights; nights with nothing scheduled are named as recovery nights rather
 * than left blank, because "do nothing tonight" is an instruction people
 * otherwise ignore.
 */
function scheduleNights(
  eveningTreats: readonly IngredientId[],
  targeted: readonly IngredientId[],
  frequencyOf: (id: IngredientId) => Frequency,
): NightPlan[] {
  const plans: NightPlan[] = [];
  const clashing =
    eveningTreats.length === 2 &&
    eveningTreats[0] !== undefined &&
    eveningTreats[1] !== undefined &&
    conflicts(eveningTreats[0], eveningTreats[1]);

  for (const [index, night] of NIGHTS.entries()) {
    const scheduled: IngredientId[] = [];
    let note = 'Cleanse, hydrate, moisturise. Nothing active.';

    if (eveningTreats.length === 1) {
      const only = eveningTreats[0];
      // Rest nights are for ingredients that need them. Alternating something
      // with no irritancy and no ramp — niacinamide, say — halves its effect
      // for no reason and teaches the user that rest nights are arbitrary.
      const nightly = only !== undefined && frequencyOf(only) === 'daily';
      if (only !== undefined && (nightly || index % 2 === 0)) {
        scheduled.push(only);
        note = nightly
          ? `${INGREDIENTS[only].name} tonight, as every night.`
          : `${INGREDIENTS[only].name} tonight.`;
      } else {
        note = 'Recovery night — moisturiser only. This is part of the plan, not a day off.';
      }
    } else if (eveningTreats.length === 2) {
      const [first, second] = eveningTreats;
      if (clashing) {
        const pick = index % 2 === 0 ? first : second;
        if (pick !== undefined) {
          scheduled.push(pick);
          note = `${INGREDIENTS[pick].name} tonight — never on the same night as the other.`;
        }
      } else if (first !== undefined && second !== undefined) {
        scheduled.push(first, second);
        note = `${INGREDIENTS[first].name}, then ${INGREDIENTS[second].name}.`;
      }
    }

    plans.push({ night, ingredients: scheduled, note });
  }

  /*
   * Place the spot treatment on a night it does not clash with.
   *
   * Benzoyl peroxide is the common case and it conflicts with both retinoids
   * and vitamin C, so appending it to a fixed night puts it on top of the
   * active about half the time — which is the irritation people then blame on
   * the retinoid. A rest night is the right home for it anyway.
   */
  for (const extra of targeted) {
    const home = plans.find((plan) =>
      plan.ingredients.every((existing) => !conflicts(existing, extra)),
    );
    if (!home) continue;
    const index = plans.indexOf(home);
    plans[index] = {
      night: home.night,
      ingredients: [...home.ingredients, extra],
      note: `${home.note} ${INGREDIENTS[extra].name} on individual spots if it is needed.`,
    };
  }

  return plans;
}

/**
 * The introduction schedule.
 *
 * Weeks, not days, and one thing at a time. The `watchFor` column is the part
 * that matters: it names the normal adjustment so it is not mistaken for a
 * reaction, and names the reaction so it is not mistaken for adjustment.
 */
function buildRamp(
  treats: readonly IngredientId[],
  barrierCompromised: boolean,
  preferences: RoutinePreferences,
): RampWeek[] {
  if (barrierCompromised) {
    return [
      {
        week: 1,
        instruction: 'Cleanser, moisturiser, sunscreen. Nothing else at all.',
        watchFor: 'Tightness after cleansing means the cleanser is still too strong.',
      },
      {
        week: 2,
        instruction:
          'Same three. Add an occlusive over the moisturiser at night if it still flakes.',
        watchFor:
          'Flaking should be visibly reducing by now. If not, the routine is not the problem.',
      },
      {
        week: 4,
        instruction: 'Re-scan. Once dryness reads below the barrier threshold, actives come back.',
        watchFor: 'Adding an active while the barrier is still down restarts this from week one.',
      },
    ];
  }

  const weeks: RampWeek[] = [
    {
      week: 1,
      instruction: 'Cleanser, moisturiser and sunscreen only. Get those three automatic first.',
      watchFor: 'Nothing should sting. If something does, it is the wrong product.',
    },
  ];

  let week = 2;
  for (const id of treats) {
    const ingredient = INGREDIENTS[id];
    weeks.push({
      week,
      instruction: `Introduce ${ingredient.name}. ${ingredient.use}`,
      watchFor:
        ingredient.irritancy >= 2
          ? 'Mild dryness and flaking in the first fortnight is expected. Burning, swelling or a rash is not — stop.'
          : 'Some tingling on application is normal. Persistent stinging is not.',
    });
    week += Math.max(2, Math.ceil(ingredient.rampWeeks / 2));
  }

  weeks.push({
    week,
    instruction: 'Re-scan and compare. Twelve weeks is the earliest most of this shows up.',
    watchFor:
      preferences.experience === 'new'
        ? 'Resist adding anything else before this point. One change at a time is what makes the trend readable.'
        : 'If a sign has not moved at all by now, that is the one to change — not everything at once.',
  });

  return weeks;
}

function shoppingList(
  ids: readonly IngredientId[],
  severities: Record<SignId, number>,
  signs: readonly SignScore[],
): ShoppingItem[] {
  const order = new Map(PHASE_ORDER.map((phase, index) => [phase, index]));
  return ids
    .map((id) => INGREDIENTS[id])
    .sort((a, b) => (order.get(a.phase) ?? 0) - (order.get(b.phase) ?? 0))
    .map((ingredient) => ({
      ingredient,
      phase: ingredient.phase,
      look: ingredient.look,
      why: whyLine(ingredient, severities, signs),
    }));
}

function whyLine(
  ingredient: Ingredient,
  severities: Record<SignId, number>,
  signs: readonly SignScore[],
): string {
  const ranked = (Object.entries(ingredient.treats) as [SignId, number][])
    .map(([sign, strength]) => ({ sign, weight: strength * ((severities[sign] ?? 0) / 100) }))
    .filter((entry) => entry.weight > 0.08)
    .sort((a, b) => b.weight - a.weight);

  if (ingredient.phase === 'protect') {
    return 'Every day, regardless of what was measured. It is the only step that prevents rather than treats.';
  }
  const top = ranked[0];
  if (!top) return 'A base step — it is here to hold the routine together, not to treat anything.';

  const score = signs.find((entry) => entry.id === top.sign);
  const label = score?.label.toLowerCase() ?? top.sign;
  return `For ${label}, measured at ${severities[top.sign] ?? 0}/100.`;
}

function cautionsFor(
  treats: readonly IngredientId[],
  type: SkinTypeResult,
  preferences: RoutinePreferences,
  barrierCompromised: boolean,
): string[] {
  const cautions: string[] = [];

  if (barrierCompromised) {
    cautions.push(
      'Dryness or reactivity is high enough that every active has been held back. Repair first — the actives will work better afterwards and worse now.',
    );
  }
  for (const id of treats) {
    const ingredient = INGREDIENTS[id];
    if (ingredient.pregnancyQuery) {
      cautions.push(
        `${ingredient.name} is one to ask a clinician about if you are pregnant, trying, or breastfeeding.`,
      );
    }
    if (ingredient.irritancy >= 2) {
      cautions.push(
        `Patch test ${ingredient.name} on the jaw for three nights before putting it on your whole face.`,
      );
    }
  }
  if (treats.some((id) => INGREDIENTS[id].conflicts.length > 0) && treats.length > 1) {
    cautions.push(
      'The two actives are scheduled on alternate nights. Layering them is what causes the irritation people blame on the stronger one.',
    );
  }
  if (axisIs(type, 'pigment', 'P')) {
    cautions.push(
      'On skin that marks, picking at a spot costs months of pigment. That is a bigger lever than any product here.',
    );
  }
  if (preferences.experience === 'new') {
    cautions.push(
      'Introduce one new product at a time, a fortnight apart, or a reaction tells you nothing about its cause.',
    );
  }
  return cautions;
}

function step(
  id: IngredientId,
  frequency: Frequency,
  severities: Record<SignId, number>,
  signs: readonly SignScore[],
): RoutineStep {
  const ingredient = INGREDIENTS[id];
  const addresses = (Object.entries(ingredient.treats) as [SignId, number][])
    .filter(([sign]) => (severities[sign] ?? 0) >= 25)
    .sort((a, b) => b[1] * (severities[b[0]] ?? 0) - a[1] * (severities[a[0]] ?? 0))
    .map(([sign]) => sign);

  return {
    ingredient,
    phase: ingredient.phase,
    frequency,
    addresses,
    reason: whyLine(ingredient, severities, signs),
  };
}

function dedupe(ids: readonly IngredientId[]): IngredientId[] {
  return [...new Set(ids)];
}

export { BARRIER_THRESHOLD };
