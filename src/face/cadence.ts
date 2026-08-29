/**
 * When to come back.
 *
 * The cadence is a signal-to-noise decision dressed up as a UX one. Check in
 * too often and almost every verdict is honestly "no change" — inflammatory
 * acne moves over days and weeks, not hours — and a run of "no change" reads
 * as a broken app rather than as an accurate one. Check in too rarely and
 * there are never enough judged comparisons to call a trend, which needs at
 * least two.
 *
 * Three days is the default because it is the shortest interval over which a
 * change in lesion count is plausible, while still landing roughly ten
 * comparisons in a month — enough for the trend logic to say something.
 *
 * Deliberately not enforced. Someone who wants to photograph daily should be
 * allowed to; the readout is what stays honest about whether the interval
 * supports a conclusion, not the shutter.
 */

import { daysBetween, type FaceCheckIn, type FaceTarget } from './store';

export const DEFAULT_CADENCE_DAYS = 3;

/** Below this an "improvement" is more likely to be capture noise than skin. */
export const TOO_SOON_DAYS = 1;

export type DueState = 'no-baseline' | 'due' | 'waiting';

export interface Cadence {
  readonly state: DueState;
  /** Whole days until the next check-in; 0 when due now. */
  readonly daysUntilDue: number;
  /** What to show on a list row. */
  readonly label: string;
}

function cadenceDaysOf(target: FaceTarget): number {
  // Targets created before cadence existed have no field; treat as default
  // rather than as zero, which would mark everything permanently due.
  const value = target.cadenceDays;
  return typeof value === 'number' && value > 0 ? value : DEFAULT_CADENCE_DAYS;
}

export function cadenceFor(
  target: FaceTarget,
  checkIns: readonly FaceCheckIn[],
  now: number,
): Cadence {
  const last = checkIns[checkIns.length - 1];
  if (!last) {
    return { state: 'no-baseline', daysUntilDue: 0, label: 'Take your first photo' };
  }

  const every = cadenceDaysOf(target);
  const elapsed = daysBetween(last.at, now);
  const remaining = Math.max(0, every - elapsed);

  if (remaining === 0) {
    return { state: 'due', daysUntilDue: 0, label: 'Ready for a check-in' };
  }
  return {
    state: 'waiting',
    daysUntilDue: remaining,
    label:
      remaining === 1 ? 'Next check-in tomorrow' : `Next check-in in ${String(remaining)} days`,
  };
}

/**
 * Is this comparison too closely spaced to mean anything?
 *
 * Used to qualify a verdict rather than to suppress it. Someone checking in
 * twice in a day should still see what the judge said — they just should not
 * be told it is progress.
 */
export function tooSoonToTell(baselineAt: number, currentAt: number): boolean {
  return daysBetween(baselineAt, currentAt) < TOO_SOON_DAYS;
}

/** Sorts the trackers that want attention to the top of a list. */
export function byUrgency(a: Cadence, b: Cadence): number {
  const rank = (c: Cadence): number => (c.state === 'no-baseline' ? 0 : c.state === 'due' ? 1 : 2);
  return rank(a) - rank(b) || a.daysUntilDue - b.daysUntilDue;
}

/**
 * The cadences offered at setup.
 *
 * Three, not a number picker. The choice is really "how patient am I", and a
 * free-text interval invites someone to pick 1 day for a thing that moves over
 * weeks and then read the resulting run of honest "no change" as failure.
 */
export const CADENCE_CHOICES = ['Daily', 'Every 3 days', 'Weekly'] as const;
export type CadenceChoice = (typeof CADENCE_CHOICES)[number];

export const DEFAULT_CADENCE_CHOICE: CadenceChoice = 'Every 3 days';

/**
 * The nearest offered choice for a stored interval.
 *
 * Needed because the stored value is days, not a label — and a target created
 * before cadence existed has no value at all. Rounding to the nearest offered
 * option keeps the control from rendering blank on legacy data.
 */
export function choiceForDays(days: number | undefined): CadenceChoice {
  if (typeof days !== 'number' || days <= 0) return DEFAULT_CADENCE_CHOICE;
  let best: CadenceChoice = DEFAULT_CADENCE_CHOICE;
  let bestGap = Number.POSITIVE_INFINITY;
  for (const choice of CADENCE_CHOICES) {
    const gap = Math.abs(daysForChoice(choice) - days);
    // `<=` so a tie goes to the LATER choice, and CADENCE_CHOICES runs from
    // shortest to longest. Two days is equidistant from Daily and Every 3
    // days; snapping to Daily would quietly check in more often than the
    // stored setting asked for, which is the direction that manufactures
    // meaningless "no change" runs.
    if (gap <= bestGap) {
      bestGap = gap;
      best = choice;
    }
  }
  return best;
}

export function daysForChoice(choice: CadenceChoice): number {
  if (choice === 'Daily') return 1;
  if (choice === 'Weekly') return 7;
  return DEFAULT_CADENCE_DAYS;
}
