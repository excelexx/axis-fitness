import { describe, expect, it } from 'vitest';
import { csvField, goalsToCsv, scansToCsv } from './csv';
import type { Goal, Scan } from './types';

const scan: Scan = {
  id: 'scan1',
  module: 'body',
  capturedAt: Date.UTC(2026, 7, 28, 21, 7),
  day: '2026-08-28',
  frames: [],
  values: { calfLeft: 38.4, waist: 79.1 },
  confidence: 0.94,
  lightDelta: -12,
};

describe('csv escaping', () => {
  it('quotes plain values', () => {
    expect(csvField('body')).toBe('"body"');
    expect(csvField(38.4)).toBe('"38.4"');
    expect(csvField(undefined)).toBe('');
  });

  it('doubles embedded quotes', () => {
    expect(csvField('say "hello"')).toBe('"say ""hello"""');
  });

  it('defuses every formula prefix a spreadsheet would execute', () => {
    for (const payload of [
      '=HYPERLINK("https://evil.example","click")',
      '+1+1',
      '-2+3',
      '@SUM(A1:A9)',
      '\tcmd',
      '\rcmd',
    ]) {
      const field = csvField(payload);
      expect(field.startsWith('"\'')).toBe(true);
    }
  });

  it('leaves a normal negative number readable once quoted', () => {
    expect(csvField(-12)).toBe(`"'-12"`);
  });
});

describe('csv export', () => {
  it('writes a header and one row per scan', () => {
    const csv = scansToCsv([scan]);
    const lines = csv.split('\r\n');
    expect(lines).toHaveLength(2);
    expect(lines[0]).toContain('"calfLeft_cm"');
    expect(lines[1]).toContain('"38.4"');
  });

  it('leaves unmeasured metrics empty rather than zero', () => {
    const row = scansToCsv([scan]).split('\r\n')[1] ?? '';
    const columns = row.split(',');
    // calfLeft is measured, calfRight is not: an absent measurement must not
    // become a zero that a chart would happily plot.
    expect(columns).toContain('"38.4"');
    expect(columns.filter((column) => column === '').length).toBeGreaterThan(5);
  });

  it('carries the user goal text through the injection guard', () => {
    const goal: Goal = {
      id: 'goal1',
      text: '=cmd|/c calc',
      title: 'Calves up',
      module: 'body',
      metrics: ['calfLeft'],
      targets: [{ metric: 'calfLeft', direction: 'increase' }],
      createdAt: 0,
      archived: false,
    };
    expect(goalsToCsv([goal])).toContain(`"'=cmd|/c calc"`);
  });
});
