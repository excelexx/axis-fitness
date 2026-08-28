import { beforeEach, describe, expect, it, vi } from 'vitest';
import { IDBFactory } from 'fake-indexeddb';
import { __resetDatabaseHandleForTests, createVault, type Vault } from './vault';
import {
  defaultModuleState,
  loadAll,
  saveGoal,
  saveModule,
  saveScan,
  saveSettings,
} from './repository';
import { DEFAULT_SETTINGS, type Goal, type Scan } from '../domain/types';

const PASSPHRASE = 'nine violet kettles orbit';
let vault: Vault;

const goal: Goal = {
  id: 'goal0000000000000001',
  text: 'bigger calves without increasing my waist',
  title: 'Calves up, waist flat',
  module: 'body',
  metrics: ['calfLeft', 'calfRight', 'waist'],
  targets: [{ metric: 'calfWaistIndex', direction: 'increase', value: 0.5 }],
  createdAt: 1_756_000_000_000,
  archived: false,
};

const scan: Scan = {
  id: 'scan0000000000000001',
  module: 'body',
  capturedAt: 1_756_400_000_000,
  day: '2026-08-28',
  frames: [],
  values: { calfLeft: 38.4, calfRight: 38.1, waist: 79.1 },
  confidence: 0.94,
  lightDelta: -12,
};

beforeEach(async () => {
  globalThis.indexedDB = new IDBFactory();
  __resetDatabaseHandleForTests();
  vault = await createVault(PASSPHRASE);
});

describe('repository', () => {
  it('starts empty with sane defaults', async () => {
    const data = await loadAll(vault);
    expect(data.goals).toEqual([]);
    expect(data.scans).toEqual([]);
    expect(data.settings).toEqual(DEFAULT_SETTINGS);
    expect(data.modules.body.started).toBe(false);
    expect(data.modules.face.poses).toHaveLength(3);
  });

  it('round-trips goals, scans, modules and settings', async () => {
    await saveGoal(vault, goal);
    await saveScan(vault, scan);
    await saveModule(vault, { ...defaultModuleState('body'), started: true, startedAt: 1 });
    await saveSettings(vault, { ...DEFAULT_SETTINGS, autoLockMinutes: 15 });

    const data = await loadAll(vault);
    expect(data.goals).toEqual([goal]);
    expect(data.scans).toEqual([scan]);
    expect(data.modules.body.started).toBe(true);
    expect(data.settings.autoLockMinutes).toBe(15);
  });

  it('returns scans in chronological order however they were written', async () => {
    await saveScan(vault, { ...scan, id: 'scan0000000000000003', capturedAt: 3_000 });
    await saveScan(vault, { ...scan, id: 'scan0000000000000001', capturedAt: 1_000 });
    await saveScan(vault, { ...scan, id: 'scan0000000000000002', capturedAt: 2_000 });
    const data = await loadAll(vault);
    expect(data.scans.map((s) => s.capturedAt)).toEqual([1_000, 2_000, 3_000]);
  });

  it('refuses to persist a record that fails validation', async () => {
    await expect(saveScan(vault, { ...scan, confidence: 12 })).rejects.toThrow();
  });

  it('drops a corrupted record but keeps the rest of the history', async () => {
    vi.spyOn(console, 'warn').mockImplementation(() => undefined);
    await saveScan(vault, scan);
    // Write a structurally invalid record straight past the typed API.
    await vault.put('scans', 'scan0000000000000002', { id: 'scan0000000000000002', broken: true });
    const data = await loadAll(vault);
    expect(data.scans).toHaveLength(1);
    expect(data.scans[0]?.id).toBe(scan.id);
  });
});
