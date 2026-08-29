import { describe, expect, it } from 'vitest';
import {
  byUrgency,
  cadenceFor,
  CADENCE_CHOICES,
  choiceForDays,
  daysForChoice,
  DEFAULT_CADENCE_CHOICE,
  DEFAULT_CADENCE_DAYS,
  tooSoonToTell,
} from './cadence';
import type { FaceCheckIn, FaceTarget } from './store';

const DAY = 86_400_000;
const NOW = 1_700_000_000_000;

function target(cadenceDays?: number): FaceTarget {
  return {
    id: 't',
    label: 'my acne',
    goal: 'decrease',
    createdAt: NOW - 30 * DAY,
    ...(cadenceDays === undefined ? {} : { cadenceDays }),
  };
}

function checkIn(daysAgo: number, seq = 0): FaceCheckIn {
  return {
    id: `c${String(seq)}`,
    targetId: 't',
    seq,
    at: NOW - daysAgo * DAY,
    blobId: `b${String(seq)}`,
    metrics: null,
    verdict: null,
    judgeId: null,
    error: null,
  };
}

describe('cadence', () => {
  it('asks for a first photo when there is no baseline', () => {
    const c = cadenceFor(target(), [], NOW);
    expect(c.state).toBe('no-baseline');
    expect(c.label).toMatch(/first photo/i);
  });

  it('waits out the interval, then becomes due', () => {
    expect(cadenceFor(target(3), [checkIn(1)], NOW).state).toBe('waiting');
    expect(cadenceFor(target(3), [checkIn(3)], NOW).state).toBe('due');
    expect(cadenceFor(target(3), [checkIn(9)], NOW).state).toBe('due');
  });

  it('counts from the most recent check-in, not the baseline', () => {
    // Otherwise a tracker with an old baseline would read as permanently due
    // however recently the user actually checked in.
    const c = cadenceFor(target(3), [checkIn(30, 0), checkIn(1, 1)], NOW);
    expect(c.state).toBe('waiting');
    expect(c.daysUntilDue).toBe(2);
  });

  it('treats a missing cadence as the default, never as zero', () => {
    // A target created before cadence existed has no field. Reading that as 0
    // would mark every legacy tracker permanently due.
    const legacy = cadenceFor(target(undefined), [checkIn(1)], NOW);
    expect(legacy.state).toBe('waiting');
    expect(legacy.daysUntilDue).toBe(DEFAULT_CADENCE_DAYS - 1);
  });

  it('reads naturally the day before', () => {
    expect(cadenceFor(target(3), [checkIn(2)], NOW).label).toMatch(/tomorrow/i);
    expect(cadenceFor(target(7), [checkIn(2)], NOW).label).toMatch(/in 5 days/i);
  });
});

describe('tooSoonToTell', () => {
  it('flags a comparison made within the same day', () => {
    // Two photos hours apart cannot show a real change in inflammatory acne,
    // so any direction the judge reports is capture noise.
    expect(tooSoonToTell(NOW - 3 * 3_600_000, NOW)).toBe(true);
  });

  it('accepts a comparison a day or more apart', () => {
    expect(tooSoonToTell(NOW - DAY, NOW)).toBe(false);
    expect(tooSoonToTell(NOW - 14 * DAY, NOW)).toBe(false);
  });
});

describe('byUrgency', () => {
  it('puts unstarted first, then due, then waiting', () => {
    const order = [
      cadenceFor(target(3), [checkIn(1)], NOW), // waiting
      cadenceFor(target(3), [checkIn(5)], NOW), // due
      cadenceFor(target(3), [], NOW), // no baseline
    ]
      .sort(byUrgency)
      .map((c) => c.state);
    expect(order).toEqual(['no-baseline', 'due', 'waiting']);
  });

  it('breaks ties on how soon the next one lands', () => {
    const soon = cadenceFor(target(7), [checkIn(6)], NOW);
    const later = cadenceFor(target(7), [checkIn(1)], NOW);
    expect([later, soon].sort(byUrgency)[0]?.daysUntilDue).toBe(soon.daysUntilDue);
  });
});

describe('cadence choices', () => {
  it('maps every offered choice to a real interval', () => {
    for (const choice of CADENCE_CHOICES) {
      expect(daysForChoice(choice)).toBeGreaterThan(0);
    }
    expect(daysForChoice('Daily')).toBe(1);
    expect(daysForChoice('Weekly')).toBe(7);
  });

  it('defaults to the interval the signal actually supports', () => {
    // Not daily. A run of honest "no change" verdicts reads as a broken app,
    // and inflammatory acne does not move overnight.
    expect(daysForChoice(DEFAULT_CADENCE_CHOICE)).toBe(DEFAULT_CADENCE_DAYS);
    expect(DEFAULT_CADENCE_DAYS).toBeGreaterThan(1);
  });

  it('offers the default as one of the choices', () => {
    expect(CADENCE_CHOICES).toContain(DEFAULT_CADENCE_CHOICE);
  });
});

describe('choiceForDays', () => {
  it('round-trips every offered choice', () => {
    for (const choice of CADENCE_CHOICES) {
      expect(choiceForDays(daysForChoice(choice))).toBe(choice);
    }
  });

  it('falls back to the default for a target created before cadence existed', () => {
    // Legacy targets store nothing. The control must not render blank, and it
    // must not silently claim the user chose something they did not.
    expect(choiceForDays(undefined)).toBe(DEFAULT_CADENCE_CHOICE);
    expect(choiceForDays(0)).toBe(DEFAULT_CADENCE_CHOICE);
  });

  it('snaps an unlisted interval to the nearest offered one', () => {
    expect(choiceForDays(2)).toBe('Every 3 days');
    expect(choiceForDays(6)).toBe('Weekly');
    expect(choiceForDays(30)).toBe('Weekly');
  });
});
