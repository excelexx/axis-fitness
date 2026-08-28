/**
 * Turning stored scans into the numbers a screen shows.
 *
 * One rule from the handoff lives here and nowhere else: a delta is painted in
 * the module's accent when the change is in the direction the goal wants, and
 * in the neutral grey when it is not. That means "is this good?" is answered by
 * the user's stated goal rather than by the sign of the number, which is why
 * a shrinking waist and a growing calf can both be orange.
 */

import { formatDelta, formatMetric, formatPercent, METRICS } from '../domain/metrics';
import {
  bucketise,
  changeOverWindow,
  deltaVsPrevious,
  latest,
  percentChangeOverWindow,
  seriesFor,
} from '../domain/series';
import type { Direction, Goal, MetricId, ModuleId, Scan } from '../domain/types';

export const NEUTRAL = 'var(--text-muted-2)';
export const ACCENT = 'var(--accent)';

export function scansFor(scans: readonly Scan[], module: ModuleId): Scan[] {
  return scans.filter((scan) => scan.module === module);
}

/** What the user's goals say this metric should do. */
export function desiredDirection(metric: MetricId, goals: readonly Goal[]): Direction | undefined {
  for (const goal of goals) {
    if (goal.archived) continue;
    const target = goal.targets.find((entry) => entry.metric === metric);
    if (target) return target.direction;
  }
  // A derived metric inherits the direction of the goal that owns it.
  for (const goal of goals) {
    if (!goal.archived && goal.metrics.includes(metric)) {
      return METRICS[metric].module === 'face' ? 'decrease' : 'increase';
    }
  }
  return undefined;
}

export function deltaColour(
  metric: MetricId,
  delta: number | undefined,
  goals: readonly Goal[],
): string {
  if (delta === undefined || delta === 0) return NEUTRAL;
  const wanted = desiredDirection(metric, goals);
  if (wanted === 'increase') return delta > 0 ? ACCENT : NEUTRAL;
  if (wanted === 'decrease') return delta < 0 ? ACCENT : NEUTRAL;
  if (wanted === 'hold') return NEUTRAL;
  // No goal names this metric: fall back to the catalogue's own sense of which
  // way is better. Guessing by module would paint rising texture uniformity as
  // neutral, when it is exactly the improvement the user is after.
  const better = METRICS[metric].better;
  return (better === 'higher' && delta > 0) || (better === 'lower' && delta < 0) ? ACCENT : NEUTRAL;
}

export interface MetricView {
  readonly metric: MetricId;
  readonly label: string;
  readonly short: string;
  readonly value: number | undefined;
  readonly formatted: string;
  readonly unitSuffix: string;
  readonly delta: number | undefined;
  readonly deltaFormatted: string;
  readonly windowChange: number | undefined;
  readonly windowChangeFormatted: string;
  readonly percent: number | undefined;
  readonly percentFormatted: string;
  readonly colour: string;
  readonly windowColour: string;
}

export function metricView(
  metric: MetricId,
  scans: readonly Scan[],
  goals: readonly Goal[],
  windowDays = 30,
  now = Date.now(),
): MetricView {
  const definition = METRICS[metric];
  const points = seriesFor(scans, metric);
  const value = latest(points)?.value;
  const delta = deltaVsPrevious(points);
  const windowChange = changeOverWindow(points, windowDays, now);
  const percent = percentChangeOverWindow(points, windowDays, now);

  return {
    metric,
    label: definition.label,
    short: definition.short,
    value,
    formatted: formatMetric(metric, value),
    unitSuffix: definition.unit === 'cm' ? ' cm' : definition.unit === 'percent' ? '%' : '',
    delta,
    deltaFormatted: formatDelta(metric, delta),
    windowChange,
    windowChangeFormatted: formatDelta(metric, windowChange),
    percent,
    percentFormatted: formatPercent(percent),
    colour: deltaColour(metric, delta, goals),
    windowColour: deltaColour(metric, windowChange, goals),
  };
}

/** Bar heights for the hero chart, oldest to newest, normalised 0..1. */
export function chartBars(
  metric: MetricId,
  scans: readonly Scan[],
  windowDays: number,
  bars = 12,
  now = Date.now(),
): number[] {
  return bucketise(seriesFor(scans, metric), bars, windowDays, now).map(
    (bucket) => bucket.normalised,
  );
}

/** Modules that are started but have no scan logged today. */
export function dueModules(
  scans: readonly Scan[],
  modules: Record<ModuleId, { started: boolean }>,
  today: string,
): ModuleId[] {
  return (['body', 'face'] as const).filter(
    (module) =>
      modules[module].started &&
      !scans.some((scan) => scan.module === module && scan.day === today),
  );
}

export function loggedToday(scans: readonly Scan[], today: string): Scan[] {
  return scans.filter((scan) => scan.day === today);
}

export const MODULE_LABEL: Record<ModuleId, string> = {
  body: 'Lower body',
  face: 'Face',
};

export function captureBlurb(module: ModuleId, poses: readonly string[]): string {
  const seconds = poses.length * 20;
  return module === 'body'
    ? `calves + waist · ${poses.length} frames · ${seconds} sec`
    : `${poses.length} angles · ${seconds} sec`;
}
