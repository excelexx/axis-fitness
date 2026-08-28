import { describe, expect, it } from 'vitest';
import { readoutFor } from './readout';
import { deriveValues } from './metrics';
import type { Goal, Scan } from './types';

const NOW = new Date('2026-08-28T21:00:00').getTime();
const DAY = 86_400_000;

function bodyScans(count: number, calfStep: number, waistStep: number): Scan[] {
  return Array.from({ length: count }, (_, index) => {
    const capturedAt = NOW - (count - 1 - index) * DAY;
    return {
      id: `scan${index}`,
      module: 'body' as const,
      capturedAt,
      day: new Date(capturedAt).toISOString().slice(0, 10),
      frames: [],
      values: deriveValues({
        calfLeft: 37 + index * calfStep,
        calfRight: 37 + index * calfStep,
        waist: 79.5 + index * waistStep,
      }),
      confidence: 0.94,
      lightDelta: 0,
    };
  });
}

const goal: Goal = {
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

describe('readout', () => {
  it('refuses to estimate from fewer than three scans', () => {
    const readout = readoutFor('body', bodyScans(2, 0.05, 0), [goal], NOW);
    expect(readout.headline).toContain('more');
    expect(readout.detail).toContain('Nothing is estimated');
  });

  it('says growth is outpacing the waist when it is', () => {
    const readout = readoutFor('body', bodyScans(21, 0.06, 0), [goal], NOW);
    expect(readout.headline).toMatch(/outpacing waist/u);
  });

  it('says the ratio is going the wrong way when the waist wins', () => {
    const readout = readoutFor('body', bodyScans(21, 0.01, 0.09), [goal], NOW);
    expect(readout.headline).toMatch(/wrong way/u);
  });

  it('projects a target date only when a target was stated', () => {
    const withTarget: Goal = {
      ...goal,
      targets: [{ metric: 'calfWaistIndex', direction: 'increase', value: 0.5 }],
    };
    const readout = readoutFor('body', bodyScans(21, 0.06, 0), [withTarget], NOW);
    expect(readout.detail).toMatch(/in about \d+ weeks?/u);
  });

  it('never projects a target that was not stated', () => {
    const readout = readoutFor('body', bodyScans(21, 0.06, 0), [goal], NOW);
    expect(readout.detail ?? '').not.toMatch(/in about/u);
  });

  it('reads a face module as a severity score', () => {
    const scans: Scan[] = Array.from({ length: 21 }, (_, index) => {
      const capturedAt = NOW - (20 - index) * DAY;
      return {
        id: `face${index}`,
        module: 'face' as const,
        capturedAt,
        day: new Date(capturedAt).toISOString().slice(0, 10),
        frames: [],
        values: deriveValues({ lesionCount: 18 - index * 0.5, rednessIndex: 24, pihCoverage: 4 }),
        confidence: 0.9,
        lightDelta: 0,
      };
    });
    const readout = readoutFor('face', scans, [], NOW);
    expect(readout.headline).toMatch(/Inflammation index is down/u);
  });
});
