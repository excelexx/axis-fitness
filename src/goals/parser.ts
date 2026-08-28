/**
 * Turns a plainly-stated goal into a measurement plan, locally and
 * deterministically. See lexicon.ts for why there is no model behind this.
 *
 * The pipeline is: sanitise -> split into clauses (recording which ones are
 * negated) -> find body parts and direction words in each clause -> resolve the
 * direction (negation turns "increase" into "hold", which is what "without
 * increasing my waist" actually asks for) -> group by module -> promote a ratio
 * when one part should rise while another holds -> name the goal.
 */

import { METRICS } from '../domain/metrics';
import { MAX_GOAL_TEXT } from '../domain/models';
import { stripControlCharacters } from '../domain/schema';
import type { Direction, GoalTarget, MetricId, ModuleId } from '../domain/types';
import {
  BODY_PARTS,
  DECREASE_WORDS,
  HOLD_WORDS,
  INCREASE_WORDS,
  type BodyPartTerm,
} from './lexicon';

export interface ParsedGoal {
  readonly module: ModuleId;
  readonly title: string;
  readonly metrics: readonly MetricId[];
  readonly targets: readonly GoalTarget[];
  /** The headline metric — a ratio or severity score when the goal implies one. */
  readonly headline: MetricId;
  /** Which phrases in the user's sentence produced this goal. */
  readonly matched: readonly string[];
}

export interface GoalPlan {
  readonly goals: readonly ParsedGoal[];
  readonly understood: boolean;
  /** The assistant's reply, composed from what was actually found. */
  readonly reply: string;
  readonly frames: number;
  readonly seconds: number;
}

const SECONDS_PER_FRAME = 20;

/**
 * Clause boundaries and negations in one pass, left to right. Doing negations
 * and separators in separate passes loses cases like "but not a bigger waist",
 * where the two collide on the same whitespace.
 *
 * The full stop only splits when it is not a decimal point, so "38.4 cm"
 * survives intact.
 */
const CLAUSE_BOUNDARY =
  /\s*(?:,|;|\.(?!\d)|\band\b|\bbut\b|\bwhile\b|\bwhilst\b|\bplus\b|\balso\b|\bthen\b)\s*|\s*\b(without|not|no|dont|avoid|never)\b\s*/gu;

interface Clause {
  readonly text: string;
  readonly negated: boolean;
}

interface Hit {
  readonly part: BodyPartTerm;
  readonly phrase: string;
  readonly direction: Direction;
  readonly value?: number;
}

/** Trims, collapses whitespace and strips anything that is not display text. */
export function sanitiseGoalText(input: string): string {
  return stripControlCharacters(input.normalize('NFKC'))
    .replace(/\s+/gu, ' ')
    .trim()
    .slice(0, MAX_GOAL_TEXT);
}

function splitClauses(text: string): Clause[] {
  const lower = text
    .toLowerCase()
    .replace(/[\u2018\u2019]/gu, "'")
    .replace(/don't/gu, 'dont');
  const clauses: Clause[] = [];
  let index = 0;
  let negateNext = false;

  CLAUSE_BOUNDARY.lastIndex = 0;
  let match = CLAUSE_BOUNDARY.exec(lower);
  while (match !== null) {
    const chunk = lower.slice(index, match.index).trim();
    if (chunk.length > 0) clauses.push({ text: chunk, negated: negateNext });
    negateNext = match[1] !== undefined;
    index = match.index + match[0].length;
    if (match[0].length === 0) CLAUSE_BOUNDARY.lastIndex += 1;
    match = CLAUSE_BOUNDARY.exec(lower);
  }

  const tail = lower.slice(index).trim();
  if (tail.length > 0) clauses.push({ text: tail, negated: negateNext });
  return clauses;
}

function containsWord(haystack: string, needle: string): boolean {
  const index = haystack.indexOf(needle);
  if (index === -1) return false;
  const before = haystack.charAt(index - 1);
  const after = haystack.charAt(index + needle.length);
  const isBoundary = (character: string) => character === '' || !/[a-z0-9]/u.test(character);
  return isBoundary(before) && isBoundary(after);
}

/** "38 cm", "15 inches", "under 78cm" — converted to centimetres. */
function findNumericTarget(clause: string): number | undefined {
  // Every quantifier is bounded and the alternatives are disjoint, so no
  // backtracking blow-up is reachable whatever the user types into the composer.
  const match =
    /(\d{1,4}\.\d{1,2}|\d{1,4})[ ]{0,3}(cm|centimetres|centimeters|centimetre|centimeter|inches|inch|in|%)/u.exec(
      clause,
    );
  if (!match) return undefined;
  const amount = Number(match[1]);
  if (!Number.isFinite(amount)) return undefined;
  const unit = match[2] ?? '';
  if (unit.startsWith('in')) return Number((amount * 2.54).toFixed(2));
  return amount;
}

function directionIn(clause: string): Direction | undefined {
  for (const word of HOLD_WORDS) if (containsWord(clause, word)) return 'hold';
  for (const word of DECREASE_WORDS) if (containsWord(clause, word)) return 'decrease';
  for (const word of INCREASE_WORDS) if (containsWord(clause, word)) return 'increase';
  return undefined;
}

/**
 * A part named without a direction word inherits a sensible one: skin concerns
 * are always "less of that", body parts follow the sentence's first explicit verb.
 */
function defaultDirection(part: BodyPartTerm, inherited: Direction | undefined): Direction {
  if (part.module === 'face') return 'decrease';
  return inherited ?? 'increase';
}

function findHits(clauses: readonly Clause[]): Hit[] {
  const hits: Hit[] = [];
  const claimed = new Set<MetricId>();
  let inherited: Direction | undefined;

  for (const clause of clauses) {
    const explicit = directionIn(clause.text);
    inherited ??= explicit;
    const value = findNumericTarget(clause.text);

    for (const part of BODY_PARTS) {
      const phrase = part.phrases.find((candidate) => containsWord(clause.text, candidate));
      if (!phrase) continue;
      // A more specific term already claimed these metrics ("acne" before "skin").
      if (part.metrics.every((metric) => claimed.has(metric))) continue;

      // Negation collapses any direction to "hold": "without increasing my waist"
      // asks for a flat waist, not a smaller one, and promising to shrink it
      // would be inventing a goal the user did not state.
      let direction = clause.negated ? 'hold' : (explicit ?? defaultDirection(part, inherited));
      // Texture is the one face metric where better means a higher number.
      if (part.metrics.includes('textureUniformity') && direction === 'decrease') {
        direction = 'increase';
      }

      for (const metric of part.metrics) claimed.add(metric);
      hits.push({ part, phrase, direction, ...(value === undefined ? {} : { value }) });
    }
  }

  return hits;
}

function titleFor(module: ModuleId, hits: readonly Hit[]): string {
  if (module === 'face') {
    const nouns = hits.map((hit) => hit.part.noun);
    if (nouns.includes('Acne')) return 'Clear acne';
    if (nouns.includes('Redness')) return 'Calm redness';
    if (nouns.includes('Marks')) return 'Fade marks';
    if (nouns.includes('Texture')) return 'Smoother texture';
    return 'Clearer skin';
  }
  const words: Record<Direction, string> = { increase: 'up', decrease: 'down', hold: 'flat' };
  return hits
    .map((hit) => `${hit.part.noun.toLowerCase()} ${words[hit.direction]}`)
    .join(', ')
    .replace(/^./u, (character) => character.toUpperCase());
}

/**
 * Picks the number the goal is really about. Two body parts moving in opposite
 * directions is a ratio question, not two separate questions — which is the
 * product's central idea.
 */
function headlineFor(module: ModuleId, hits: readonly Hit[]): MetricId {
  if (module === 'face') return 'inflammationIndex';

  const rising = hits.find((hit) => hit.direction === 'increase');
  const held = hits.find((hit) => hit.direction !== 'increase' && hit.part.role === 'denominator');
  if (rising && held) {
    if (rising.part.metrics.includes('calfLeft')) return 'calfWaistIndex';
    if (rising.part.metrics.includes('shoulder')) return 'shoulderWaistIndex';
  }
  return hits[0]?.part.metrics[0] ?? 'waist';
}

function describeKind(goal: ParsedGoal): string {
  const unit = METRICS[goal.headline].unit;
  if (unit === 'ratio') return 'a ratio';
  if (unit === 'index') return 'a severity score';
  return 'a measurement';
}

function replyFor(goals: readonly ParsedGoal[]): string {
  if (goals.length === 0) {
    return 'I could not find anything measurable in that. Name a body part or a skin concern — for example "bigger calves without a bigger waist", or "clear up my acne".';
  }
  const count =
    goals.length === 1 ? 'One goal' : goals.length === 2 ? 'Two goals' : `${goals.length} goals`;
  const kinds = goals.map(describeKind);
  const shape =
    new Set(kinds).size === 1
      ? goals.length === 1
        ? `It's ${kinds[0] ?? ''}.`
        : `Both are ${(kinds[0] ?? '').replace(/^a /u, '')}s.`
      : 'One is a ratio, one is a severity score.';
  return `${count}. ${shape} Here's what I'll measure:`;
}

export function parseGoal(input: string): GoalPlan {
  const text = sanitiseGoalText(input);
  const hits = findHits(splitClauses(text));

  const goals: ParsedGoal[] = [];
  for (const module of ['body', 'face'] as const) {
    const moduleHits = hits.filter((hit) => hit.part.module === module);
    if (moduleHits.length === 0) continue;

    const metrics = new Set<MetricId>();
    const targets: GoalTarget[] = [];
    for (const hit of moduleHits) {
      for (const metric of hit.part.metrics) metrics.add(metric);
      targets.push({
        metric: hit.part.metrics[0] ?? 'waist',
        direction: hit.direction,
        ...(hit.value === undefined ? {} : { value: hit.value }),
      });
    }

    const headline = headlineFor(module, moduleHits);
    metrics.add(headline);
    // A ratio needs both of its inputs measured, even if only one was named.
    for (const source of METRICS[headline].derivedFrom ?? []) metrics.add(source);

    goals.push({
      module,
      title: titleFor(module, moduleHits),
      metrics: [...metrics],
      targets,
      headline,
      matched: moduleHits.map((hit) => hit.phrase),
    });
  }

  const frames = goals.reduce((total, goal) => total + (goal.module === 'body' ? 2 : 3), 0);
  return {
    goals,
    understood: goals.length > 0,
    reply: replyFor(goals),
    frames,
    seconds: frames * SECONDS_PER_FRAME,
  };
}
