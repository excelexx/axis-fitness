/**
 * The application's view of account storage: typed collections in, validated
 * domain objects out. Nothing above this layer ever sees an `unknown`.
 */

import {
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
} from '../domain/types';
import type { DataStore } from './dataStore';

const COLLECTIONS = {
  goals: 'goals',
  scans: 'scans',
  modules: 'modules',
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
}

/**
 * Loads everything. Individual malformed records are dropped with a warning
 * rather than taking the whole app down — one corrupt scan should not make a
 * year of history unreadable.
 */
export async function loadAll(store: DataStore): Promise<AppData> {
  const [rawGoals, rawScans, rawModules, rawSettings, rawProfile] = await Promise.all([
    store.list(COLLECTIONS.goals),
    store.list(COLLECTIONS.scans),
    store.list(COLLECTIONS.modules),
    store.get(COLLECTIONS.app, 'settings'),
    store.get(COLLECTIONS.app, 'profile'),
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

  return {
    goals,
    scans,
    modules,
    settings: safeParse(settingsValidator, rawSettings) ?? DEFAULT_SETTINGS,
    profile: safeParse(profileValidator, rawProfile) ?? { name: 'You', startedAt: Date.now() },
  };
}

export async function saveGoal(store: DataStore, goal: Goal): Promise<void> {
  await store.put(COLLECTIONS.goals, goal.id, goalValidator(goal));
}

export async function deleteGoal(store: DataStore, id: string): Promise<void> {
  await store.delete(COLLECTIONS.goals, id);
}

export async function saveScan(store: DataStore, scan: Scan): Promise<void> {
  await store.put(COLLECTIONS.scans, scan.id, scanValidator(scan));
}

/** Removes a scan and the photographs it owns. */
export async function deleteScan(store: DataStore, scan: Scan): Promise<void> {
  for (const frame of scan.frames) {
    await store.deleteBlob(frame.blobId);
  }
  await store.delete(COLLECTIONS.scans, scan.id);
}

export async function saveModule(store: DataStore, module: ModuleState): Promise<void> {
  await store.put(COLLECTIONS.modules, module.id, moduleStateValidator(module));
}

export async function saveSettings(store: DataStore, settings: Settings): Promise<void> {
  await store.put(COLLECTIONS.app, 'settings', settingsValidator(settings));
}

export async function saveProfile(store: DataStore, profile: Profile): Promise<void> {
  await store.put(COLLECTIONS.app, 'profile', profileValidator(profile));
}

function isPresent<T>(value: T | undefined): value is T {
  return value !== undefined;
}
