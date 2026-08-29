import { beforeEach, describe, expect, it } from 'vitest';
import { IDBFactory } from 'fake-indexeddb';
import { __resetDatabaseHandleForTests, createVault } from '../storage/vault';
import {
  BackupFormatError,
  BACKUP_VERSION,
  backupFilename,
  buildBackup,
  fromBase64,
  importBackup,
  parseBackup,
  toBase64,
} from './backup';
import { createTarget, listCheckIns, listTargets, recordCheckIn, saveTarget } from './store';
import type { Verdict } from '../judge';

const PASSPHRASE = 'nine violet kettles orbit';
const PIXELS = new Uint8Array([9, 8, 7, 6, 255, 0, 127]);

const improved: Verdict = {
  direction: 'improved',
  magnitude: 'slight',
  confidence: 0.8,
  evidence: ['fewer spots'],
  confounds: [],
};

beforeEach(() => {
  globalThis.indexedDB = new IDBFactory();
  __resetDatabaseHandleForTests();
});

async function seed() {
  const vault = await createVault(PASSPHRASE);
  const target = createTarget('my acne', 'decrease');
  await saveTarget(vault, target);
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
  return { vault, target, baseline, second };
}

describe('base64 round trip', () => {
  it('survives bytes that are not valid text', () => {
    expect(fromBase64(toBase64(PIXELS))).toEqual(PIXELS);
  });

  it('handles a payload large enough to break naive spreading', () => {
    // String.fromCharCode(...bytes) throws on a big array; the chunked encoder
    // exists for exactly this and a photograph is comfortably this size.
    const big = new Uint8Array(200_000).map((_, i) => i % 256);
    expect(fromBase64(toBase64(big))).toEqual(big);
  });
});

describe('buildBackup', () => {
  it('captures targets, check-ins and photographs', async () => {
    const { vault, target } = await seed();
    const backup = await buildBackup(vault);
    expect(backup.targets.map((t) => t.id)).toEqual([target.id]);
    expect(backup.checkIns).toHaveLength(2);
    expect(backup.photos).toHaveLength(2);
    expect(fromBase64(backup.photos[0]?.data ?? '')).toEqual(PIXELS);
  });

  it('keeps a verdict intact through the file', async () => {
    const { vault } = await seed();
    const backup = parseBackup(JSON.stringify(await buildBackup(vault)));
    expect(backup.checkIns[1]?.verdict?.direction).toBe('improved');
    expect(backup.checkIns[1]?.judgeId).toBe('gemini:test');
  });
});

describe('parseBackup', () => {
  it('rejects a file that is not JSON', () => {
    expect(() => parseBackup('not json at all')).toThrow(BackupFormatError);
  });

  it('rejects someone else’s JSON', () => {
    expect(() => parseBackup(JSON.stringify({ hello: 'world' }))).toThrow(BackupFormatError);
  });

  it('refuses a version it does not understand rather than guessing', () => {
    // Half-reading a future format could overwrite a good history with a
    // mangled one, which is worse than declining to restore.
    const future = JSON.stringify({
      kind: 'axis-face-backup',
      version: BACKUP_VERSION + 1,
      targets: [],
      checkIns: [],
    });
    expect(() => parseBackup(future)).toThrow(/different version/i);
  });
});

describe('importBackup', () => {
  it('restores a history into an empty vault', async () => {
    const { vault, target } = await seed();
    const file = JSON.stringify(await buildBackup(vault));

    // A fresh device: new database, new vault, same passphrase.
    globalThis.indexedDB = new IDBFactory();
    __resetDatabaseHandleForTests();
    const restored = await createVault(PASSPHRASE);

    const result = await importBackup(restored, parseBackup(file));
    expect(result).toMatchObject({ targets: 1, checkIns: 2, photos: 2, skipped: 0 });

    expect((await listTargets(restored))[0]?.label).toBe('my acne');
    const checkIns = await listCheckIns(restored, target.id);
    expect(checkIns).toHaveLength(2);
    expect(checkIns[0]?.seq).toBe(0);
    // The photograph must come back too, or the history is just dates.
    expect((await restored.getBlob(checkIns[0]?.blobId ?? ''))?.bytes).toEqual(PIXELS);
  });

  it('is additive — re-importing changes nothing', async () => {
    const { vault } = await seed();
    const backup = parseBackup(JSON.stringify(await buildBackup(vault)));

    const again = await importBackup(vault, backup);
    expect(again).toMatchObject({ targets: 0, checkIns: 0 });
    expect(again.skipped).toBeGreaterThan(0);
    expect(await listTargets(vault)).toHaveLength(1);
  });

  it('never destroys history that is already there', async () => {
    // Someone restoring an old file into a live app should gain what they
    // lost, not lose what they have.
    const { vault, target } = await seed();
    const oldFile = parseBackup(JSON.stringify(await buildBackup(vault)));

    const extra = await recordCheckIn(vault, {
      targetId: target.id,
      bytes: PIXELS,
      mimeType: 'image/jpeg',
      verdict: null,
      judgeId: null,
      error: null,
      seq: 2,
    });

    await importBackup(vault, oldFile);
    const after = await listCheckIns(vault, target.id);
    expect(after).toHaveLength(3);
    expect(after.map((c) => c.id)).toContain(extra.id);
  });
});

describe('backupFilename', () => {
  it('sorts chronologically and says what it is', () => {
    const name = backupFilename(Date.UTC(2026, 7, 29));
    expect(name).toBe('axis-backup-2026-08-29.json');
  });
});
