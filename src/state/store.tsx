/**
 * Application state.
 *
 * One provider owns the current account's local store and working set.
 * Everything below it reads domain objects and never chooses an account
 * partition directly.
 */

import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useReducer,
  useRef,
  type ReactNode,
} from 'react';
import { analyseScan, type CapturedFrame } from '../analysis/scan';
import type { Calibration } from '../analysis/body';
import { dayKey } from '../domain/time';
import { parseGoal } from '../goals/parser';
import { randomId } from '../lib/random';
import {
  DEFAULT_SETTINGS,
  type Goal,
  type ModuleId,
  type Profile,
  type Scan,
  type Settings,
} from '../domain/types';
import type { AuthUser } from '../auth/types';
import { stripControlCharacters } from '../domain/schema';
import { openAccountStore } from '../storage/accountStore';
import type { DataStore } from '../storage/dataStore';
import {
  defaultModuleState,
  loadAll,
  saveGoal,
  saveModule,
  saveProfile,
  saveScan,
  saveSettings,
  type AppData,
} from '../storage/repository';

export type Phase = 'loading' | 'ready' | 'failed';

export interface AppState {
  readonly phase: Phase;
  readonly data: AppData;
  readonly busy: boolean;
  readonly error: string | null;
  readonly calibration: Record<ModuleId, Calibration | undefined>;
  /** The scan just recorded, for the readout screen. */
  readonly lastScan: Scan | null;
  readonly lastWarnings: readonly string[];
}

const EMPTY_DATA: AppData = {
  goals: [],
  scans: [],
  modules: { body: defaultModuleState('body'), face: defaultModuleState('face') },
  settings: DEFAULT_SETTINGS,
  profile: { name: 'You', startedAt: 0 },
};

type Action =
  | { type: 'phase'; phase: Phase }
  | { type: 'busy'; busy: boolean }
  | { type: 'error'; error: string | null }
  | { type: 'loaded'; data: AppData }
  | { type: 'goals'; goals: Goal[] }
  | { type: 'scans'; scans: Scan[] }
  | { type: 'modules'; modules: AppData['modules'] }
  | { type: 'settings'; settings: Settings }
  | { type: 'profile'; profile: Profile }
  | { type: 'calibration'; module: ModuleId; calibration: Calibration }
  | { type: 'lastScan'; scan: Scan | null; warnings: readonly string[] }
  | { type: 'reset' };

function reducer(state: AppState, action: Action): AppState {
  switch (action.type) {
    case 'phase':
      return { ...state, phase: action.phase };
    case 'busy':
      return { ...state, busy: action.busy };
    case 'error':
      return { ...state, error: action.error };
    case 'loaded':
      return { ...state, data: action.data, phase: 'ready', error: null };
    case 'goals':
      return { ...state, data: { ...state.data, goals: action.goals } };
    case 'scans':
      return { ...state, data: { ...state.data, scans: action.scans } };
    case 'modules':
      return { ...state, data: { ...state.data, modules: action.modules } };
    case 'settings':
      return { ...state, data: { ...state.data, settings: action.settings } };
    case 'profile':
      return { ...state, data: { ...state.data, profile: action.profile } };
    case 'calibration':
      return {
        ...state,
        calibration: { ...state.calibration, [action.module]: action.calibration },
      };
    case 'lastScan':
      return { ...state, lastScan: action.scan, lastWarnings: action.warnings };
    case 'reset':
      return initialState;
  }
}

const initialState: AppState = {
  phase: 'loading',
  data: EMPTY_DATA,
  busy: false,
  error: null,
  calibration: { body: undefined, face: undefined },
  lastScan: null,
  lastWarnings: [],
};

export interface AppActions {
  readonly addGoal: (text: string) => Promise<Goal[]>;
  readonly startModule: (module: ModuleId) => Promise<void>;
  readonly recordScan: (module: ModuleId, frames: readonly CapturedFrame[]) => Promise<Scan | null>;
  readonly setCalibration: (module: ModuleId, calibration: Calibration) => void;
  readonly updateSettings: (patch: Partial<Settings>) => Promise<void>;
  readonly updateProfile: (patch: Partial<Profile>) => Promise<void>;
  readonly wipe: () => Promise<void>;
  readonly store: () => DataStore | null;
}

const StateContext = createContext<AppState | null>(null);
const ActionsContext = createContext<AppActions | null>(null);

export function AppProvider({
  children,
  account,
}: {
  children: ReactNode;
  account: Pick<AuthUser, 'id' | 'displayName'>;
}) {
  const [state, dispatch] = useReducer(reducer, initialState);
  const storeRef = useRef<DataStore | null>(null);

  useEffect(() => {
    let cancelled = false;
    const store = openAccountStore(account.id);
    storeRef.current = store;
    void (async () => {
      try {
        const existingProfile = await store.get('app', 'profile');
        if (existingProfile === undefined) {
          const now = Date.now();
          await saveProfile(store, {
            name: profileName(account.displayName),
            startedAt: now,
          });
          await saveSettings(store, DEFAULT_SETTINGS);
        }
        const data = await loadAll(store);
        if (!cancelled) dispatch({ type: 'loaded', data });
      } catch (error) {
        if (!cancelled) {
          dispatch({ type: 'error', error: messageOf(error) });
          dispatch({ type: 'phase', phase: 'failed' });
        }
      }
    })();
    return () => {
      cancelled = true;
      if (storeRef.current === store) storeRef.current = null;
      store.close();
    };
  }, [account.displayName, account.id]);

  const refresh = useCallback(async (store: DataStore) => {
    const data = await loadAll(store);
    dispatch({ type: 'loaded', data });
  }, []);

  const actions = useMemo<AppActions>(() => {
    function requireStore(): DataStore {
      const store = storeRef.current;
      if (!store?.isOpen) throw new Error('The local account store is unavailable.');
      return store;
    }

    return {
      store: () => storeRef.current,

      async addGoal(text) {
        const vault = requireStore();
        const plan = parseGoal(text);
        const created: Goal[] = [];
        for (const parsed of plan.goals) {
          const goal: Goal = {
            id: randomId(20),
            text: text.trim().slice(0, 400),
            title: parsed.title,
            module: parsed.module,
            metrics: [...parsed.metrics],
            targets: parsed.targets.map((target) => ({ ...target })),
            createdAt: Date.now(),
            archived: false,
          };
          await saveGoal(vault, goal);
          created.push(goal);
        }
        if (created.length > 0) {
          dispatch({ type: 'goals', goals: [...state.data.goals, ...created] });
        }
        return created;
      },

      async startModule(module) {
        const vault = requireStore();
        const next = { ...state.data.modules[module], started: true, startedAt: Date.now() };
        await saveModule(vault, next);
        dispatch({ type: 'modules', modules: { ...state.data.modules, [module]: next } });
      },

      async recordScan(module, frames) {
        const vault = requireStore();
        dispatch({ type: 'busy', busy: true });
        try {
          const analysis = analyseScan({
            module,
            frames,
            calibration: state.calibration[module],
          });

          const capturedAt = Date.now();
          const scan: Scan = {
            id: randomId(20),
            module,
            capturedAt,
            day: dayKey(capturedAt),
            frames: [],
            values: analysis.values,
            confidence: analysis.confidence,
            lightDelta: analysis.lightDelta,
            ...(analysis.zones ? { zones: analysis.zones } : {}),
          };

          if (!analysis.measured) {
            dispatch({ type: 'lastScan', scan: null, warnings: analysis.warnings });
            return null;
          }

          // Deliberate ordering: the photographs are stored before the scan row
          // that references them, so a failure never leaves a scan pointing at
          // a frame that was never written.
          const stored = state.data.settings.keepPhotos ? await storeFrames(vault, frames) : [];
          const complete: Scan = { ...scan, frames: stored };
          await saveScan(vault, complete);

          dispatch({ type: 'scans', scans: [...state.data.scans, complete] });
          dispatch({ type: 'lastScan', scan: complete, warnings: analysis.warnings });
          return complete;
        } catch (error) {
          dispatch({ type: 'error', error: messageOf(error) });
          return null;
        } finally {
          dispatch({ type: 'busy', busy: false });
        }
      },

      setCalibration(module, calibration) {
        dispatch({ type: 'calibration', module, calibration });
      },

      async updateSettings(patch) {
        const vault = requireStore();
        const settings = { ...state.data.settings, ...patch };
        await saveSettings(vault, settings);
        dispatch({ type: 'settings', settings });
      },

      async updateProfile(patch) {
        const vault = requireStore();
        const profile = { ...state.data.profile, ...patch };
        await saveProfile(vault, profile);
        dispatch({ type: 'profile', profile });
      },

      async wipe() {
        const store = requireStore();
        await store.clearData();
        const now = Date.now();
        await saveProfile(store, {
          name: profileName(account.displayName),
          startedAt: now,
        });
        await saveSettings(store, DEFAULT_SETTINGS);
        await refresh(store);
      },
    };
  }, [account.displayName, refresh, state.calibration, state.data]);

  return (
    <StateContext.Provider value={state}>
      <ActionsContext.Provider value={actions}>{children}</ActionsContext.Provider>
    </StateContext.Provider>
  );
}

async function storeFrames(vault: DataStore, frames: readonly CapturedFrame[]) {
  const stored = [];
  for (const frame of frames) {
    const blobId = randomId(20);
    const encoded = frame.encoded ?? new Uint8Array();
    await vault.putBlob(blobId, encoded, frame.mimeType ?? 'image/webp');
    stored.push({
      id: randomId(20),
      pose: frame.pose,
      blobId,
      width: frame.raster.width,
      height: frame.raster.height,
    });
  }
  return stored;
}

export function useAppState(): AppState {
  const state = useContext(StateContext);
  if (!state) throw new Error('useAppState must be used inside <AppProvider>');
  return state;
}

export function useAppActions(): AppActions {
  const actions = useContext(ActionsContext);
  if (!actions) throw new Error('useAppActions must be used inside <AppProvider>');
  return actions;
}

function messageOf(error: unknown): string {
  return error instanceof Error ? error.message : 'Something went wrong.';
}

function profileName(displayName: string | null): string {
  const cleaned = stripControlCharacters(displayName ?? '')
    .replace(/\s+/gu, ' ')
    .trim();
  let capped = cleaned.slice(0, 60);
  // Do not split a supplementary Unicode character at the validator's
  // 60-code-unit boundary.
  const lastCodeUnit = capped.charCodeAt(capped.length - 1);
  if (lastCodeUnit >= 0xd800 && lastCodeUnit <= 0xdbff) capped = capped.slice(0, -1);
  return capped.trim() || 'You';
}
