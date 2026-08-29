/**
 * Turning a run of verdicts into something worth reading.
 *
 * Every check-in is judged against the same baseline, so the verdicts form a
 * comparable series even though each one is ordinal rather than numeric. That
 * lets us say two things a single verdict cannot:
 *
 *   - where today sits against your own history ("one of your better days");
 *   - which way the recent run is pointing, which is far more trustworthy than
 *     any single comparison because one bad photo cannot swing it.
 *
 * Deliberately no numbers reach the user. The scores below exist to order
 * check-ins against each other, and an ordinal scale is all the underlying
 * judgement supports — printing a decimal would imply precision we have not
 * earned.
 */

import { describe as describeVerdict, type FaceCheckIn } from './store';
import type { Verdict } from '../judge';

/** How many recent check-ins the trend looks at. */
export const TREND_WINDOW = 5;

/**
 * Ordinal score for a verdict, positive meaning "moved the way you want".
 * Returns null for `unclear`, which must be excluded rather than treated as
 * zero — "we could not tell" is not the same as "nothing changed".
 */
export function scoreOf(verdict: Verdict): number | null {
  if (verdict.direction === 'unclear') return null;
  if (verdict.direction === 'unchanged') return 0;
  const size = verdict.magnitude === 'major' ? 3 : verdict.magnitude === 'noticeable' ? 2 : 1;
  return verdict.direction === 'improved' ? size : -size;
}

export type TrendDirection = 'better' | 'worse' | 'flat' | 'unknown';

export interface Trend {
  readonly direction: TrendDirection;
  /** How many judged check-ins the verdict rests on. */
  readonly n: number;
  /**
   * Fraction of past judged check-ins today is at least as good as, 0–1.
   * Null until there are at least three to rank against, because a
   * "percentile" over two points is theatre.
   */
  readonly percentile: number | null;
}

function scored(checkIns: readonly FaceCheckIn[]): number[] {
  return checkIns
    .map((checkIn) => (checkIn.verdict ? scoreOf(checkIn.verdict) : null))
    .filter((score): score is number => score !== null);
}

export function summarise(checkIns: readonly FaceCheckIn[]): Trend {
  const scores = scored(checkIns);
  if (scores.length === 0) return { direction: 'unknown', n: 0, percentile: null };

  const window = scores.slice(-TREND_WINDOW);
  const mean = window.reduce((total, score) => total + score, 0) / window.length;

  // Two rules keep one flattering photo from reading as progress: a single
  // comparison is never a trend however strong it looks, and the window has to
  // average past half a step before it earns a direction.
  const direction: TrendDirection =
    window.length < 2 ? 'flat' : mean > 0.5 ? 'better' : mean < -0.5 ? 'worse' : 'flat';

  const today = scores[scores.length - 1];
  const earlier = scores.slice(0, -1);
  const percentile =
    earlier.length >= 2 && today !== undefined
      ? earlier.filter((score) => score <= today).length / earlier.length
      : null;

  return { direction, n: scores.length, percentile };
}

/** Plain-language trend line. Returns null when there is nothing honest to say. */
export function describeTrend(trend: Trend): string | null {
  if (trend.direction === 'unknown' || trend.n < 2) return null;
  if (trend.direction === 'flat') return `No clear direction across your last ${String(trend.n)}.`;
  const word = trend.direction === 'better' ? 'better' : 'worse';
  return `Trending ${word} across your last ${String(Math.min(trend.n, TREND_WINDOW))} check-ins.`;
}

/**
 * How much weight the headline is allowed to carry.
 *
 * One comparison is not evidence of a trend. The judge reports the same
 * confidence and the same magnitude whether it is reading a real four-week
 * treatment response or a photograph taken from a different distance — that
 * was measured, not assumed — so a single verdict stated as fact is the app
 * asserting something it cannot know.
 *
 * The fix is not to hide the reading. It is to say how much of it to believe.
 */
export type Weight = 'none' | 'single' | 'run';

export function weightOf(checkIns: readonly FaceCheckIn[]): Weight {
  const judged = scored(checkIns).length;
  if (judged === 0) return 'none';
  return judged === 1 ? 'single' : 'run';
}

/** Appended to a single-comparison readout so it is not read as a trend. */
export const SINGLE_READING_CAVEAT =
  'That is one comparison, not a trend — check in again to see if it holds.';

/**
 * The one line to show for a target on a list screen.
 *
 * Prefers the trend over any single verdict, because a run of check-ins is a
 * far safer thing to put in front of someone than one comparison.
 */
export function headlineFor(checkIns: readonly FaceCheckIn[], label: string): string {
  const fromTrend = describeTrend(summarise(checkIns));
  if (fromTrend !== null) return fromTrend;

  const latest = checkIns.length > 1 ? checkIns[checkIns.length - 1] : undefined;
  if (latest?.verdict) {
    const said = describeVerdict(latest.verdict, label);
    // On a list there is no room for a caveat, so soften the claim itself
    // rather than stating one reading as settled fact.
    return weightOf(checkIns) === 'single'
      ? `First read: ${said.charAt(0).toLowerCase()}${said.slice(1)}`
      : said;
  }

  // Order matters here. A check-in that failed to get a verdict still
  // happened, and reporting it as "no photos yet" contradicts the timestamp
  // shown right beside it.
  if (checkIns.length === 0) return 'No photos yet';
  if (checkIns.length === 1) return 'Baseline set — check in again to compare';
  return 'Saved, but not judged yet';
}

/** "One of your best days so far" — only when it is actually true. */
export function describeStanding(trend: Trend): string | null {
  if (trend.percentile === null) return null;
  if (trend.percentile >= 0.8) return 'One of your best check-ins so far.';
  if (trend.percentile <= 0.2) return 'One of your tougher check-ins so far.';
  return 'About average for you.';
}
