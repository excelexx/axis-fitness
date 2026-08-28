/**
 * How far a goal has come. The profile screen shows this as a percentage, so
 * it needs a defensible definition rather than a decorative one.
 *
 * Progress is measured from the first scan (the baseline), not from zero, and
 * each target contributes equally. Where the user named a number, that number
 * is the finish line. Where they did not, the app uses an explicit horizon per
 * unit — 3 cm on a limb, 0.05 on a ratio, "all the way to none" on a count —
 * so a goal reads as partly done rather than mysteriously complete.
 */

import { METRICS } from './metrics';
import { seriesFor } from './series';
import type { Goal, GoalTarget, MetricId, Scan } from './types';

/** How much change counts as "goal achieved" when the user named no number. */
const HORIZON: Record<string, number> = {
  cm: 3,
  ratio: 0.05,
};

/** Fraction of the baseline a "hold" may drift before it stops counting as held. */
const HOLD_TOLERANCE = 0.03;

export function goalProgress(goal: Goal, scans: readonly Scan[]): number {
  const relevant = scans.filter((scan) => scan.module === goal.module);
  const contributions = goal.targets
    .map((target) => targetProgress(target, relevant))
    .filter((value): value is number => value !== undefined);
  if (contributions.length === 0) return 0;
  return contributions.reduce((sum, value) => sum + value, 0) / contributions.length;
}

export function targetProgress(target: GoalTarget, scans: readonly Scan[]): number | undefined {
  const points = seriesFor(scans, target.metric);
  const baseline = points[0]?.value;
  const current = points.at(-1)?.value;
  if (baseline === undefined || current === undefined || points.length < 2) return undefined;

  const unit = METRICS[target.metric].unit;

  switch (target.direction) {
    case 'increase': {
      const finish = target.value ?? baseline + (HORIZON[unit] ?? Math.abs(baseline) * 0.1);
      return clamp01((current - baseline) / (finish - baseline || 1));
    }
    case 'decrease': {
      // With no stated number, "less of this" means all the way to none for a
      // count or an index, and a fixed horizon for a physical measurement.
      const finish = target.value ?? (HORIZON[unit] === undefined ? 0 : baseline - HORIZON[unit]);
      return clamp01((baseline - current) / (baseline - finish || 1));
    }
    case 'hold': {
      const tolerance = Math.abs(baseline) * HOLD_TOLERANCE || 1;
      return clamp01(1 - Math.abs(current - baseline) / tolerance);
    }
  }
}

/** The metrics a goal is judged on, in display order. */
export function goalMetrics(goal: Goal): MetricId[] {
  return goal.targets.map((target) => target.metric);
}

function clamp01(value: number): number {
  return Math.min(1, Math.max(0, value));
}
