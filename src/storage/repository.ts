/**
 * The application's view of the vault: typed collections in, validated domain
 * objects out. Nothing above this layer ever sees an `unknown`, and nothing
 * below it ever sees a plaintext record.
 */

import {
  correctionValidator,
  goalValidator,
  moduleStateValidator,
  profileValidator,
  scanValidator,
  settingsValidator,
} from '../domain/models';
import { safeParse } from '../domain/schema';
import {
  DEFAULT_SETTINGS,
  MODULE_IDS,
  type Goal,
  type ModuleId,
  type ModuleState,
  type Profile,
  type Scan,
  type Settings,
  type SkinCorrection,
} from '../domain/types';
import type { Vault } from './vault';

const COLLECTIONS = {
  goals: 'goals',
  scans: 'scans',
  modules: 'modules',
  corrections: 'corrections',
  app: 'app',
} as const;

export const DEFAULT_POSES: Record<ModuleId, readonly string[]> = {
  body: ['rear', 'front'],
  face: ['front', 'left 45°', 'right 45°'],
};

export function defaultModuleState(id: ModuleId): ModuleState {
  return { id, started: false, startedAt: null, poses: [...DEFAULT_POSES[id]] };
}

export interface AppData {
  readonly goals: Goal[];
  readonly scans: Scan[];
  readonly modules: Record<ModuleId, ModuleState>;
  readonly settings: Settings;
  readonly profile: Profile;
  /** Skin-type corrections, which fine-tune the model on this device only. */
  readonly corrections: SkinCorrection[];
}

/**
 * Loads everything. Individual malformed records are dropped with a warning
 * rather than taking the whole app down — one corrupt scan should not make a
 * year of history unreadable.
 */
export async function loadAll(vault: Vault): Promise<AppData> {
  const [rawGoals, rawScans, rawModules, rawCorrections, rawSettings, rawProfile] =
    await Promise.all([
      vault.list(COLLECTIONS.goals),
      vault.list(COLLECTIONS.scans),
      vault.list(COLLECTIONS.modules),
      vault.list(COLLECTIONS.corrections),
      vault.get(COLLECTIONS.app, 'settings'),
      vault.get(COLLECTIONS.app, 'profile'),
    ]);

  const goals = rawGoals.map((row) => safeParse(goalValidator, row)).filter(isPresent);
  const scans = rawScans
    .map((row) => safeParse(scanValidator, row))
    .filter(isPresent)
    .sort((a, b) => a.capturedAt - b.capturedAt);

  const modules = Object.fromEntries(
    MODULE_IDS.map((id) => [id, defaultModuleState(id)]),
  ) as Record<ModuleId, ModuleState>;
  for (const row of rawModules) {
    const parsed = safeParse(moduleStateValidator, row);
    if (parsed) modules[parsed.id] = parsed;
  }

  const corrections = rawCorrections
    .map((row) => safeParse(correctionValidator, row))
    .filter(isPresent)
    .sort((a, b) => a.createdAt - b.createdAt);

  return {
    goals,
    scans,
    modules,
    corrections,
    settings: safeParse(settingsValidator, rawSettings) ?? DEFAULT_SETTINGS,
    profile: safeParse(profileValidator, rawProfile) ?? { name: 'You', startedAt: Date.now() },
  };
}

export async function saveCorrection(vault: Vault, correction: SkinCorrection): Promise<void> {
  await vault.put(COLLECTIONS.corrections, correction.id, correctionValidator(correction));
}

export async function deleteCorrection(vault: Vault, id: string): Promise<void> {
  await vault.delete(COLLECTIONS.corrections, id);
}

/** Used by "reset personalisation": drops every correction, model and all. */
export async function clearCorrections(vault: Vault): Promise<void> {
  const rows = await vault.list(COLLECTIONS.corrections);
  for (const row of rows) {
    const parsed = safeParse(correctionValidator, row);
    if (parsed) await vault.delete(COLLECTIONS.corrections, parsed.id);
  }
}

export async function saveGoal(vault: Vault, goal: Goal): Promise<void> {
  await vault.put(COLLECTIONS.goals, goal.id, goalValidator(goal));
}

export async function deleteGoal(vault: Vault, id: string): Promise<void> {
  await vault.delete(COLLECTIONS.goals, id);
}

export async function saveScan(vault: Vault, scan: Scan): Promise<void> {
  await vault.put(COLLECTIONS.scans, scan.id, scanValidator(scan));
}

/** Removes a scan and the photographs it owns. */
export async function deleteScan(vault: Vault, scan: Scan): Promise<void> {
  for (const frame of scan.frames) {
    await vault.deleteBlob(frame.blobId);
  }
  await vault.delete(COLLECTIONS.scans, scan.id);
}

export async function saveModule(vault: Vault, module: ModuleState): Promise<void> {
  await vault.put(COLLECTIONS.modules, module.id, moduleStateValidator(module));
}

export async function saveSettings(vault: Vault, settings: Settings): Promise<void> {
  await vault.put(COLLECTIONS.app, 'settings', settingsValidator(settings));
}

export async function saveProfile(vault: Vault, profile: Profile): Promise<void> {
  await vault.put(COLLECTIONS.app, 'profile', profileValidator(profile));
}

function isPresent<T>(value: T | undefined): value is T {
  return value !== undefined;
}
