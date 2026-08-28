import { describe, expect, it } from 'vitest';
import { ACCENT, NEUTRAL, deltaColour, desiredDirection, dueModules, metricView } from './derive';
import type { Goal, Scan } from '../domain/types';

const bodyGoal: Goal = {
  id: 'goal1',
  text: 'bigger calves without increasing my waist',
  title: 'Calves up, waist flat',
  module: 'body',
  metrics: ['calfLeft', 'calfRight', 'waist', 'calfWaistIndex'],
  targets: [
    { metric: 'calfLeft', direction: 'increase' },
    { metric: 'waist', direction: 'hold' },
  ],
  createdAt: 0,
  archived: false,
};

describe('delta colour', () => {
  it('uses the accent when the change is the one the goal asked for', () => {
    expect(deltaColour('calfLeft', 0.3, [bodyGoal])).toBe(ACCENT);
    expect(deltaColour('calfLeft', -0.3, [bodyGoal])).toBe(NEUTRAL);
  });

  it('never celebrates movement in a metric the user asked to hold', () => {
    expect(deltaColour('waist', -0.4, [bodyGoal])).toBe(NEUTRAL);
    expect(deltaColour('waist', 0.4, [bodyGoal])).toBe(NEUTRAL);
  });

  it('falls back to the metric catalogue when no goal names it', () => {
    // Texture uniformity is the one skin metric where up is the improvement.
    expect(deltaColour('textureUniformity', 7, [])).toBe(ACCENT);
    expect(deltaColour('lesionCount', -9, [])).toBe(ACCENT);
    expect(deltaColour('lesionCount', 9, [])).toBe(NEUTRAL);
  });

  it('is neutral for no change at all', () => {
    expect(deltaColour('calfLeft', 0, [bodyGoal])).toBe(NEUTRAL);
    expect(deltaColour('calfLeft', undefined, [bodyGoal])).toBe(NEUTRAL);
  });

  it('reads the direction a goal stated for a metric', () => {
    expect(desiredDirection('waist', [bodyGoal])).toBe('hold');
    expect(desiredDirection('calfLeft', [bodyGoal])).toBe('increase');
    expect(desiredDirection('thigh', [bodyGoal])).toBeUndefined();
  });

  it('ignores archived goals', () => {
    expect(desiredDirection('waist', [{ ...bodyGoal, archived: true }])).toBeUndefined();
  });
});

describe('metric view', () => {
  const scans: Scan[] = [
    {
      id: 's1',
      module: 'body',
      capturedAt: Date.now() - 86_400_000,
      day: '2026-08-27',
      frames: [],
      values: { calfLeft: 38.1 },
      confidence: 0.9,
      lightDelta: 0,
    },
    {
      id: 's2',
      module: 'body',
      capturedAt: Date.now(),
      day: '2026-08-28',
      frames: [],
      values: { calfLeft: 38.4 },
      confidence: 0.94,
      lightDelta: 0,
    },
  ];

  it('formats the value, the delta and the unit the way the design writes them', () => {
    const view = metricView('calfLeft', scans, [bodyGoal]);
    expect(view.formatted).toBe('38.4');
    expect(view.deltaFormatted).toBe('+0.3');
    expect(view.unitSuffix).toBe(' cm');
    expect(view.colour).toBe(ACCENT);
  });

  it('shows an em dash rather than a zero for a metric never measured', () => {
    expect(metricView('thigh', scans, [bodyGoal]).formatted).toBe('—');
  });
});

describe('what is due', () => {
  const modules = { body: { started: true }, face: { started: false } };

  it('lists started modules with no scan logged today', () => {
    expect(dueModules([], modules, '2026-08-28')).toEqual(['body']);
  });

  it('drops a module once today is logged', () => {
    const scan = {
      id: 's',
      module: 'body' as const,
      capturedAt: 0,
      day: '2026-08-28',
      frames: [],
      values: {},
      confidence: 1,
      lightDelta: 0,
    };
    expect(dueModules([scan], modules, '2026-08-28')).toEqual([]);
  });

  it('never asks for a scan from a module that was never started', () => {
    expect(
      dueModules([], { body: { started: false }, face: { started: false } }, '2026-08-28'),
    ).toEqual([]);
  });
});
