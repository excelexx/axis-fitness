/**
 * The readout — the paragraph on the Today screen and under a scan.
 *
 * The design shows this as something an AI wrote. It is composed here from the
 * numbers themselves: a sentence per observation, assembled from templates that
 * can only say things the data supports. That constraint is the point. A model
 * asked to summarise a trend will happily produce an encouraging sentence when
 * the trend is noise; this cannot, because there is no template for a claim
 * without a computed slope behind it.
 */

import { METRICS, formatMetric } from './metrics';
import { seriesFor, slopePerWeek, changeOverWindow, latest } from './series';
import type { Goal, MetricId, ModuleId, Scan } from './types';

/** Below this many scans the app declines to estimate anything. */
export const MINIMUM_SCANS_FOR_TREND = 3;

export interface Readout {
  readonly headline: string;
  readonly detail: string | null;
}

export function readoutFor(
  module: ModuleId,
  scans: readonly Scan[],
  goals: readonly Goal[],
  now = Date.now(),
): Readout {
  const moduleScans = scans.filter((scan) => scan.module === module);
  if (moduleScans.length < MINIMUM_SCANS_FOR_TREND) {
    const remaining = MINIMUM_SCANS_FOR_TREND - moduleScans.length;
    return {
      headline: `${remaining} more ${remaining === 1 ? 'day' : 'days'} of frames and the trend starts.`,
      detail: 'Nothing is estimated before there are three days to estimate from.',
    };
  }

  const goal = goals.find((candidate) => candidate.module === module && !candidate.archived);
  const headlineMetric = goal ? headlineOf(goal) : defaultHeadline(module);
  const points = seriesFor(moduleScans, headlineMetric);
  const slope = slopePerWeek(points, 21, now);
  const current = latest(points)?.value;

  if (current === undefined || slope === undefined) {
    return {
      headline: 'Not enough clean frames yet to read a trend.',
      detail: 'Keep the distance and the light the same and it will settle.',
    };
  }

  const definition = METRICS[headlineMetric];
  const improving = isImproving(headlineMetric, slope, goal);
  const sentences: string[] = [];

  if (module === 'body' && definition.unit === 'ratio') {
    sentences.push(ratioSentence(moduleScans, headlineMetric, now));
  } else {
    const direction = slope > 0 ? 'up' : 'down';
    sentences.push(
      `${definition.label} is ${direction} ${formatMetric(headlineMetric, Math.abs(slope))} a week over the last three weeks.`,
    );
  }

  const target = goal?.targets.find(
    (entry) => entry.value !== undefined && entry.metric === headlineMetric,
  );
  if (target?.value !== undefined && Math.abs(slope) > 1e-6) {
    const weeks = (target.value - current) / slope;
    if (weeks > 0 && weeks < 260) {
      sentences.push(
        `On this slope you reach ${formatMetric(headlineMetric, target.value)} in about ${Math.round(weeks)} ${Math.round(weeks) === 1 ? 'week' : 'weeks'}.`,
      );
    }
  } else if (!improving) {
    sentences.push('That is the wrong way for this goal — worth a look at the last few frames.');
  }

  return { headline: sentences[0] ?? '', detail: sentences[1] ?? null };
}

/** The calf-versus-waist sentence, which only a ratio metric can support. */
function ratioSentence(scans: readonly Scan[], metric: MetricId, now: number): string {
  const sources = METRICS[metric].derivedFrom ?? [];
  const numerator = sources[0];
  const denominator = sources.at(-1);
  if (!numerator || !denominator) return 'The ratio is moving.';

  const numeratorChange = changeOverWindow(seriesFor(scans, numerator), 21, now) ?? 0;
  const denominatorChange = changeOverWindow(seriesFor(scans, denominator), 21, now) ?? 0;
  const numeratorName = METRICS[numerator].label.split(' · ')[0]?.toLowerCase() ?? 'the numerator';
  const denominatorName = METRICS[denominator].label.toLowerCase();

  if (Math.abs(numeratorChange) < 0.05 && Math.abs(denominatorChange) < 0.05) {
    return `Both ${numeratorName} and ${denominatorName} are flat over three weeks.`;
  }
  if (numeratorChange > 0 && Math.abs(denominatorChange) < Math.abs(numeratorChange)) {
    return `${capitalise(numeratorName)} growth is outpacing ${denominatorName} change, which is the shape this goal needs.`;
  }
  if (denominatorChange > numeratorChange) {
    return `${capitalise(denominatorName)} is moving faster than ${numeratorName} — the ratio is going the wrong way.`;
  }
  return `${capitalise(numeratorName)} and ${denominatorName} are moving together, so the ratio is holding.`;
}

function headlineOf(goal: Goal): MetricId {
  const derived = goal.metrics.find((metric) => METRICS[metric].derivedFrom !== undefined);
  return derived ?? goal.metrics[0] ?? defaultHeadline(goal.module);
}

export function defaultHeadline(module: ModuleId): MetricId {
  return module === 'body' ? 'calfWaistIndex' : 'inflammationIndex';
}

function isImproving(metric: MetricId, slope: number, goal: Goal | undefined): boolean {
  const target = goal?.targets.find((entry) => entry.metric === metric);
  if (target) {
    if (target.direction === 'increase') return slope > 0;
    if (target.direction === 'decrease') return slope < 0;
    return Math.abs(slope) < 1e-3;
  }
  // Without a stated goal, the catalogue says which way is an improvement.
  return METRICS[metric].better === 'higher' ? slope > 0 : slope < 0;
}

function capitalise(value: string): string {
  return value.charAt(0).toUpperCase() + value.slice(1);
}
