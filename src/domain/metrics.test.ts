import { describe, expect, it } from 'vitest';
import {
  METRICS,
  deriveValues,
  formatDelta,
  formatMetric,
  formatPercent,
  metricsForModule,
} from './metrics';

describe('derived metrics', () => {
  it('computes calf:waist from the mean of both calves', () => {
    const derived = deriveValues({ calfLeft: 38.4, calfRight: 38.1, waist: 79.1 });
    expect(derived.calfWaistIndex).toBeCloseTo(38.25 / 79.1, 6);
  });

  it('falls back to one calf when only one was measured', () => {
    expect(deriveValues({ calfLeft: 38.4, waist: 79.1 }).calfWaistIndex).toBeCloseTo(
      38.4 / 79.1,
      6,
    );
  });

  it('does not divide by a missing or zero waist', () => {
    expect(deriveValues({ calfLeft: 38.4 }).calfWaistIndex).toBeUndefined();
    expect(deriveValues({ calfLeft: 38.4, waist: 0 }).calfWaistIndex).toBeUndefined();
  });

  it('scores inflammation 0..100, weighted towards active lesions', () => {
    expect(
      deriveValues({ lesionCount: 0, rednessIndex: 0, pihCoverage: 0 }).inflammationIndex,
    ).toBe(0);
    const worst = deriveValues({
      lesionCount: 40,
      rednessIndex: 100,
      pihCoverage: 20,
    }).inflammationIndex;
    expect(worst).toBe(100);
    const lesionsOnly = deriveValues({ lesionCount: 40 }).inflammationIndex ?? 0;
    const rednessOnly = deriveValues({ rednessIndex: 100 }).inflammationIndex ?? 0;
    expect(lesionsOnly).toBeGreaterThan(rednessOnly);
  });

  it('clamps out-of-range inputs instead of producing a score above 100', () => {
    expect(
      deriveValues({ lesionCount: 500, rednessIndex: 900, pihCoverage: 90 }).inflammationIndex,
    ).toBe(100);
  });
});

describe('formatting', () => {
  it('writes ratios without the leading zero, as the design does', () => {
    expect(formatMetric('calfWaistIndex', 0.4861)).toBe('.486');
    expect(formatMetric('calfLeft', 38.44)).toBe('38.4');
    expect(formatMetric('lesionCount', 7)).toBe('7');
    expect(formatMetric('calfLeft', undefined)).toBe('—');
  });

  it('writes deltas with a true minus sign', () => {
    expect(formatDelta('calfLeft', 0.3)).toBe('+0.3');
    expect(formatDelta('waist', -0.2)).toBe('−0.2');
    expect(formatDelta('calfWaistIndex', 0.004)).toBe('+.004');
    expect(formatDelta('waist', 0)).toBe('±0.0');
  });

  it('writes percentages with a direction arrow', () => {
    expect(formatPercent(2.1)).toBe('↑ 2.1%');
    expect(formatPercent(-38)).toBe('↓ 38.0%');
  });
});

describe('catalogue', () => {
  it('splits metrics by module', () => {
    expect(metricsForModule('body').every((m) => m.module === 'body')).toBe(true);
    expect(metricsForModule('face').map((m) => m.id)).toContain('inflammationIndex');
  });
});

describe('improvement direction', () => {
  it('knows that texture uniformity improves upwards and the rest of the skin metrics downwards', () => {
    expect(METRICS.textureUniformity.better).toBe('higher');
    expect(METRICS.lesionCount.better).toBe('lower');
    expect(METRICS.rednessIndex.better).toBe('lower');
    expect(METRICS.pihCoverage.better).toBe('lower');
    expect(METRICS.inflammationIndex.better).toBe('lower');
  });

  it('knows that a waist improves downwards while the limbs improve upwards', () => {
    expect(METRICS.waist.better).toBe('lower');
    expect(METRICS.calfLeft.better).toBe('higher');
    expect(METRICS.calfWaistIndex.better).toBe('higher');
  });
});
