import { beforeEach, describe, expect, it } from 'vitest';
import { IDBFactory } from 'fake-indexeddb';
import { __resetDatabaseHandleForTests, createVault } from '../storage/vault';
import {
  createTarget,
  deleteTarget,
  describe as describeVerdict,
  listCheckIns,
  listTargets,
  recordCheckIn,
  saveTarget,
  setCadence,
} from './store';
import type { Verdict } from '../judge';

const PASSPHRASE = 'nine violet kettles orbit';
const PIXELS = new Uint8Array([1, 2, 3, 4]);

const improved: Verdict = {
  direction: 'improved',
  magnitude: 'noticeable',
  confidence: 0.8,
  evidence: ['fewer spots'],
  confounds: [],
};

beforeEach(() => {
  globalThis.indexedDB = new IDBFactory();
  __resetDatabaseHandleForTests();
});

describe('face store', () => {
  it('round-trips a target and its check-ins through the encrypted vault', async () => {
    const vault = await createVault(PASSPHRASE);
    const target = createTarget('  my acne  ', 'decrease');
    await saveTarget(vault, target);

    expect((await listTargets(vault))[0]?.label).toBe('my acne');

    const baseline = await recordCheckIn(vault, {
      targetId: target.id,
      bytes: PIXELS,
      mimeType: 'image/jpeg',
      verdict: null,
      judgeId: null,
      error: null,
      seq: 0,
    });

    const second = await recordCheckIn(vault, {
      targetId: target.id,
      bytes: PIXELS,
      mimeType: 'image/jpeg',
      verdict: improved,
      judgeId: 'gemini:test',
      error: null,
      seq: 1,
    });

    const stored = await listCheckIns(vault, target.id);
    expect(stored.map((row) => row.id)).toEqual([baseline.id, second.id]);
    expect(stored[0]?.verdict).toBeNull();
    expect(stored[1]?.verdict?.direction).toBe('improved');
    expect(stored[1]?.judgeId).toBe('gemini:test');
    expect(await vault.getBlob(baseline.blobId)).toBeDefined();
  });

  it('keeps the baseline first even when timestamps tie', async () => {
    // Regression. Two check-ins recorded in the same millisecond tie on `at`,
    // and a tie sorts arbitrarily — which can promote a later photo to index 0
    // and silently compare everything against the wrong baseline. Caught as an
    // intermittent failure that only appeared under full-suite load.
    const vault = await createVault(PASSPHRASE);
    const target = createTarget('my acne', 'decrease');
    await saveTarget(vault, target);

    const rows = [];
    for (let seq = 0; seq < 4; seq += 1) {
      rows.push(
        await recordCheckIn(vault, {
          targetId: target.id,
          bytes: PIXELS,
          mimeType: 'image/jpeg',
          verdict: null,
          judgeId: null,
          error: null,
          seq,
        }),
      );
    }

    const stored = await listCheckIns(vault, target.id);
    expect(stored.map((r) => r.seq)).toEqual([0, 1, 2, 3]);
    expect(stored[0]?.id).toBe(rows[0]?.id);
    // The timestamps really can be identical; ordering must not depend on them.
    expect(new Set(stored.map((r) => r.at)).size).toBeLessThanOrEqual(stored.length);
  });

  it('keeps one target’s check-ins out of another’s history', async () => {
    const vault = await createVault(PASSPHRASE);
    const acne = createTarget('my acne', 'decrease');
    const eyes = createTarget('under-eye puffiness', 'decrease');
    await saveTarget(vault, acne);
    await saveTarget(vault, eyes);

    await recordCheckIn(vault, {
      targetId: acne.id,
      bytes: PIXELS,
      mimeType: 'image/jpeg',
      verdict: null,
      judgeId: null,
      error: null,
      seq: 0,
    });

    expect(await listCheckIns(vault, acne.id)).toHaveLength(1);
    expect(await listCheckIns(vault, eyes.id)).toHaveLength(0);
  });

  it('deleting a target takes its photographs with it', async () => {
    const vault = await createVault(PASSPHRASE);
    const target = createTarget('my acne', 'decrease');
    await saveTarget(vault, target);
    const checkIn = await recordCheckIn(vault, {
      targetId: target.id,
      bytes: PIXELS,
      mimeType: 'image/jpeg',
      verdict: null,
      judgeId: null,
      error: null,
      seq: 0,
    });

    await deleteTarget(vault, target.id);

    // Leaving decrypted body photographs behind after the user asked for them
    // to go would be the worst possible bug in this app.
    expect(await listTargets(vault)).toHaveLength(0);
    expect(await listCheckIns(vault, target.id)).toHaveLength(0);
    expect(await vault.getBlob(checkIn.blobId)).toBeUndefined();
  });
});

describe('setCadence', () => {
  it('changes the interval without disturbing anything else', async () => {
    const vault = await createVault(PASSPHRASE);
    const target = createTarget('my acne', 'decrease', 1);
    await saveTarget(vault, target);

    const updated = await setCadence(vault, target, 7);
    expect(updated.cadenceDays).toBe(7);
    // The label, goal and identity must survive an edit to one field.
    expect(updated.id).toBe(target.id);
    expect(updated.label).toBe('my acne');
    expect(updated.goal).toBe('decrease');
    expect(updated.createdAt).toBe(target.createdAt);

    const [stored] = await listTargets(vault);
    expect(stored?.cadenceDays).toBe(7);
    expect(stored?.label).toBe('my acne');
  });

  it('does not create a second target', async () => {
    const vault = await createVault(PASSPHRASE);
    const target = createTarget('my acne', 'decrease', 1);
    await saveTarget(vault, target);
    await setCadence(vault, target, 3);
    expect(await listTargets(vault)).toHaveLength(1);
  });
});

describe('describe', () => {
  it('never claims a change when the judge could not tell', () => {
    expect(describeVerdict({ ...improved, direction: 'unclear' }, 'my acne')).toContain(
      'Not enough to go on',
    );
    expect(describeVerdict({ ...improved, direction: 'unchanged' }, 'my acne')).toContain(
      'No clear change',
    );
  });

  it('reads back the user’s own words', () => {
    expect(describeVerdict(improved, 'my acne')).toBe(
      'my acne looks noticeably better than your baseline.',
    );
  });
});
