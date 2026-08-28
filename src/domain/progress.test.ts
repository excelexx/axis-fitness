import { describe, expect, it } from 'vitest';
import { goalProgress } from './progress';
import type { Goal, MetricId, Scan } from './types';

function history(values: readonly Partial<Record<MetricId, number>>[]): Scan[] {
  return values.map((entry, index) => ({
    id: `scan${index}`,
    module: 'body' as const,
    capturedAt: index * 86_400_000,
    day: `2026-08-${`${index + 1}`.padStart(2, '0')}`,
    frames: [],
    values: entry,
    confidence: 0.9,
    lightDelta: 0,
  }));
}

const goal = (targets: Goal['targets']): Goal => ({
  id: 'goal1',
  text: 'test',
  title: 'Test',
  module: 'body',
  metrics: targets.map((target) => target.metric),
  targets,
  createdAt: 0,
  archived: false,
});

describe('goal progress', () => {
  it('is zero with no history to compare against', () => {
    expect(goalProgress(goal([{ metric: 'calfLeft', direction: 'increase' }]), [])).toBe(0);
    expect(
      goalProgress(
        goal([{ metric: 'calfLeft', direction: 'increase' }]),
        history([{ calfLeft: 37 }]),
      ),
    ).toBe(0);
  });

  it('measures an increase against the stated number', () => {
    const scans = history([{ calfLeft: 37 }, { calfLeft: 38.5 }]);
    const progress = goalProgress(
      goal([{ metric: 'calfLeft', direction: 'increase', value: 40 }]),
      scans,
    );
    expect(progress).toBeCloseTo(0.5, 2);
  });

  it('uses a horizon when no number was named', () => {
    const scans = history([{ calfLeft: 37 }, { calfLeft: 38.5 }]);
    expect(goalProgress(goal([{ metric: 'calfLeft', direction: 'increase' }]), scans)).toBeCloseTo(
      0.5,
      2,
    );
  });

  it('treats "less of this" as all the way to none for a count', () => {
    const scans = [
      { ...history([{}])[0]!, module: 'face' as const, values: { lesionCount: 18 } },
      { ...history([{}, {}])[1]!, module: 'face' as const, values: { lesionCount: 9 } },
    ];
    const faceGoal: Goal = {
      ...goal([{ metric: 'lesionCount', direction: 'decrease' }]),
      module: 'face',
    };
    expect(goalProgress(faceGoal, scans)).toBeCloseTo(0.5, 2);
  });

  it('scores a held metric by how little it moved', () => {
    const held = history([{ waist: 80 }, { waist: 80 }]);
    const drifted = history([{ waist: 80 }, { waist: 82.4 }]);
    expect(goalProgress(goal([{ metric: 'waist', direction: 'hold' }]), held)).toBe(1);
    expect(goalProgress(goal([{ metric: 'waist', direction: 'hold' }]), drifted)).toBe(0);
  });

  it('averages across the goal targets', () => {
    const scans = history([
      { calfLeft: 37, waist: 80 },
      { calfLeft: 40, waist: 80 },
    ]);
    const progress = goalProgress(
      goal([
        { metric: 'calfLeft', direction: 'increase' },
        { metric: 'waist', direction: 'hold' },
      ]),
      scans,
    );
    expect(progress).toBe(1);
  });

  it('never exceeds 1 or drops below 0', () => {
    const overshoot = history([{ calfLeft: 37 }, { calfLeft: 90 }]);
    const backwards = history([{ calfLeft: 37 }, { calfLeft: 30 }]);
    expect(goalProgress(goal([{ metric: 'calfLeft', direction: 'increase' }]), overshoot)).toBe(1);
    expect(goalProgress(goal([{ metric: 'calfLeft', direction: 'increase' }]), backwards)).toBe(0);
  });
});
