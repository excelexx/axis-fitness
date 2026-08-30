import { describe, expect, it } from 'vitest';
import { ValidationError, safeParse } from './schema';
import { goalValidator, initialsOf, scanValidator, settingsValidator } from './models';
import { DEFAULT_SETTINGS } from './types';

const validScan = {
  id: 'abcdef0123456789',
  module: 'body',
  capturedAt: 1_756_400_000_000,
  day: '2026-08-28',
  frames: [],
  values: { calfLeft: 38.4, waist: 79.1 },
  confidence: 0.94,
  lightDelta: -12,
};

describe('scan validation', () => {
  it('accepts a well-formed scan', () => {
    expect(scanValidator(validScan).values.calfLeft).toBe(38.4);
  });

  it('drops metric keys it does not know', () => {
    const parsed = scanValidator({ ...validScan, values: { calfLeft: 38.4, nonsense: 1 } });
    expect(Object.keys(parsed.values)).toEqual(['calfLeft']);
  });

  it('rejects a NaN measurement', () => {
    expect(() => scanValidator({ ...validScan, values: { calfLeft: Number.NaN } })).toThrow(
      ValidationError,
    );
  });

  it('rejects an implausible measurement', () => {
    expect(() => scanValidator({ ...validScan, values: { calfLeft: 999_999 } })).toThrow(
      ValidationError,
    );
  });

  it('rejects a malformed day key', () => {
    expect(() => scanValidator({ ...validScan, day: '28/08/2026' })).toThrow(ValidationError);
  });

  it('rejects confidence outside 0..1', () => {
    expect(() => scanValidator({ ...validScan, confidence: 4 })).toThrow(ValidationError);
  });

  it('skips a bad record without throwing when asked to', () => {
    expect(safeParse(scanValidator, { nope: true })).toBeUndefined();
  });
});

describe('goal validation', () => {
  const goal = {
    id: 'abcdef0123456789',
    text: 'I want bigger calves without increasing my waist',
    title: 'Calves up, waist flat',
    module: 'body',
    metrics: ['calfLeft', 'calfRight', 'waist'],
    targets: [{ metric: 'calfWaistIndex', direction: 'increase', value: 0.5 }],
    createdAt: 1_756_400_000_000,
    archived: false,
  };

  it('accepts a parsed goal', () => {
    expect(goalValidator(goal).targets[0]?.metric).toBe('calfWaistIndex');
  });

  it('refuses control characters smuggled into goal text', () => {
    expect(() => goalValidator({ ...goal, text: 'bigger\u0007calves' })).toThrow(ValidationError);
  });

  it('refuses an over-long goal', () => {
    expect(() => goalValidator({ ...goal, text: 'a'.repeat(5000) })).toThrow(ValidationError);
  });

  it('refuses an unknown direction', () => {
    expect(() =>
      goalValidator({ ...goal, targets: [{ metric: 'waist', direction: 'sideways' }] }),
    ).toThrow(ValidationError);
  });
});

describe('settings validation', () => {
  it('accepts the defaults', () => {
    expect(settingsValidator(DEFAULT_SETTINGS)).toEqual(DEFAULT_SETTINGS);
  });

  it('rejects a malformed clock value', () => {
    expect(() => settingsValidator({ ...DEFAULT_SETTINGS, reminderAt: '25:00' })).toThrow(
      ValidationError,
    );
  });

  it('fills optional settings from older records with current defaults', () => {
    const olderRecord = {
      captureWindowStart: DEFAULT_SETTINGS.captureWindowStart,
      captureWindowEnd: DEFAULT_SETTINGS.captureWindowEnd,
      reminderAt: DEFAULT_SETTINGS.reminderAt,
    };
    expect(settingsValidator(olderRecord)).toEqual(DEFAULT_SETTINGS);
  });
});

describe('initials', () => {
  it('takes first and last initials', () => {
    expect(initialsOf('Sam Reyes')).toBe('SR');
    expect(initialsOf('sam')).toBe('S');
    expect(initialsOf('  ')).toBe('—');
    expect(initialsOf('Ada Byron King Lovelace')).toBe('AL');
  });
});
