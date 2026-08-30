/**
 * Application state.
 *
 * One provider owns the vault handle and the decrypted working set. Everything
 * below it reads plain domain objects and never touches storage or crypto
 * directly, which keeps the number of places that can leak plaintext to one.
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
import type { FaceAnalysis } from '../face/analyse';
import { seedWeights } from '../face/analyse';
import { MIN_CORRECTIONS, isValidCorrection, personalise } from '../face/model/personalise';
import type { ModelWeights } from '../face/model/classifier';
import type { Calibration } from '../analysis/body';
import { dayKey } from '../domain/time';
import { parseGoal } from '../goals/parser';
import { randomId } from '../lib/random';
import {
  DEFAULT_SETTINGS,
  type Goal,
  type ModuleId,
  type Profile,
  type FaceModelHead,
  type Scan,
  type Settings,
  type SkinCorrection,
} from '../domain/types';
import {
  clearCorrections,
  defaultModuleState,
  loadAll,
  saveCorrection,
  saveGoal,
  saveModule,
  saveProfile,
  saveScan,
  saveSettings,
  type AppData,
} from '../storage/repository';
import {
  BadPassphraseError,
  VaultThrottledError,
  createVault,
  destroyVault,
  unlockVault,
  vaultExists,
  type Vault,
} from '../storage/vault';

export type Phase = 'loading' | 'setup' | 'locked' | 'ready';

export interface AppState {
  readonly phase: Phase;
  readonly data: AppData;
  readonly busy: boolean;
  readonly error: string | null;
  /** Milliseconds to wait before another unlock attempt is accepted. */
  readonly throttledFor: number;
  readonly calibration: Record<ModuleId, Calibration | undefined>;
  /** The scan just recorded, for the readout screen. */
  readonly lastScan: Scan | null;
  readonly lastWarnings: readonly string[];
  /**
   * The full skin analysis from the last face scan.
   *
   * Deliberately not persisted: the routine inside it depends on preferences
   * that can change between one session and the next, and a stale shopping list
   * is worse than none. What is persisted is the profile on the scan itself,
   * which is enough to rebuild this.
   */
  readonly lastFace: FaceAnalysis | null;
}

const EMPTY_DATA: AppData = {
  goals: [],
  scans: [],
  modules: { body: defaultModuleState('body'), face: defaultModuleState('face') },
  corrections: [],
  settings: DEFAULT_SETTINGS,
  profile: { name: 'You', startedAt: 0 },
};

type Action =
  | { type: 'phase'; phase: Phase }
  | { type: 'busy'; busy: boolean }
  | { type: 'error'; error: string | null; throttledFor?: number }
  | { type: 'loaded'; data: AppData }
  | { type: 'goals'; goals: Goal[] }
  | { type: 'scans'; scans: Scan[] }
  | { type: 'modules'; modules: AppData['modules'] }
  | { type: 'corrections'; corrections: SkinCorrection[] }
  | { type: 'settings'; settings: Settings }
  | { type: 'profile'; profile: Profile }
  | { type: 'calibration'; module: ModuleId; calibration: Calibration }
  | {
      type: 'lastScan';
      scan: Scan | null;
      warnings: readonly string[];
      face?: FaceAnalysis | null;
    }
  | { type: 'reset' };

function reducer(state: AppState, action: Action): AppState {
  switch (action.type) {
    case 'phase':
      return { ...state, phase: action.phase };
    case 'busy':
      return { ...state, busy: action.busy };
    case 'error':
      return { ...state, error: action.error, throttledFor: action.throttledFor ?? 0 };
    case 'loaded':
      return { ...state, data: action.data, phase: 'ready', error: null };
    case 'goals':
      return { ...state, data: { ...state.data, goals: action.goals } };
    case 'scans':
      return { ...state, data: { ...state.data, scans: action.scans } };
    case 'modules':
      return { ...state, data: { ...state.data, modules: action.modules } };
    case 'corrections':
      return { ...state, data: { ...state.data, corrections: action.corrections } };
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
      return {
        ...state,
        lastScan: action.scan,
        lastWarnings: action.warnings,
        lastFace: action.face ?? null,
      };
    case 'reset':
      return { ...initialState, phase: 'setup' };
  }
}

const initialState: AppState = {
  phase: 'loading',
  data: EMPTY_DATA,
  busy: false,
  error: null,
  throttledFor: 0,
  calibration: { body: undefined, face: undefined },
  lastScan: null,
  lastWarnings: [],
  lastFace: null,
};

export interface AppActions {
  readonly create: (
    passphrase: string,
    options: { name: string; withSampleHistory: boolean },
  ) => Promise<void>;
  readonly unlock: (passphrase: string) => Promise<void>;
  readonly lock: () => void;
  readonly addGoal: (text: string) => Promise<Goal[]>;
  readonly startModule: (module: ModuleId) => Promise<void>;
  readonly recordScan: (module: ModuleId, frames: readonly CapturedFrame[]) => Promise<Scan | null>;
  readonly setCalibration: (module: ModuleId, calibration: Calibration) => void;
  /**
   * Record that a reading was wrong. This is the only ground truth the skin
   * model ever gets, and it never leaves the device.
   */
  readonly correctSkinReading: (head: FaceModelHead, label: number) => Promise<void>;
  readonly resetPersonalisation: () => Promise<void>;
  readonly updateSettings: (patch: Partial<Settings>) => Promise<void>;
  readonly updateProfile: (patch: Partial<Profile>) => Promise<void>;
  readonly wipe: () => Promise<void>;
  readonly vault: () => Vault | null;
}

const StateContext = createContext<AppState | null>(null);
const ActionsContext = createContext<AppActions | null>(null);

export function AppProvider({
  children,
  seedSampleHistory,
}: {
  children: ReactNode;
  /** Injected so the sample-data generator is not a dependency of the store. */
  seedSampleHistory?: (vault: Vault, now: number) => Promise<void>;
}) {
  const [state, dispatch] = useReducer(reducer, initialState);
  const vaultRef = useRef<Vault | null>(null);

  useEffect(() => {
    let cancelled = false;
    void (async () => {
      const exists = await vaultExists();
      if (!cancelled) dispatch({ type: 'phase', phase: exists ? 'locked' : 'setup' });
    })();
    return () => {
      cancelled = true;
    };
  }, []);

  const refresh = useCallback(async (vault: Vault) => {
    const data = await loadAll(vault);
    dispatch({ type: 'loaded', data });
  }, []);

  /**
   * The model this device actually uses.
   *
   * Below the correction threshold this is the seed model unchanged; above it,
   * the seed fine-tuned on what the user has corrected. Memoised on the
   * correction list because fine-tuning is milliseconds rather than
   * microseconds, and it must not run on every render.
   */
  const model = useMemo<ModelWeights>(() => {
    const corrections = state.data.corrections.filter(isValidCorrection);
    if (corrections.length < MIN_CORRECTIONS) return seedWeights();
    return personalise(seedWeights(), corrections).model;
  }, [state.data.corrections]);

  const actions = useMemo<AppActions>(() => {
    function requireVault(): Vault {
      const vault = vaultRef.current;
      if (!vault?.isOpen) throw new Error('The vault is locked.');
      return vault;
    }

    return {
      vault: () => vaultRef.current,

      async create(passphrase, options) {
        dispatch({ type: 'busy', busy: true });
        try {
          const vault = await createVault(passphrase);
          vaultRef.current = vault;
          const now = Date.now();
          await saveProfile(vault, { name: options.name.trim() || 'You', startedAt: now });
          await saveSettings(vault, DEFAULT_SETTINGS);
          if (options.withSampleHistory && seedSampleHistory) {
            await seedSampleHistory(vault, now);
          }
          await refresh(vault);
        } catch (error) {
          dispatch({ type: 'error', error: messageOf(error) });
        } finally {
          dispatch({ type: 'busy', busy: false });
        }
      },

      async unlock(passphrase) {
        dispatch({ type: 'busy', busy: true });
        dispatch({ type: 'error', error: null });
        try {
          const vault = await unlockVault(passphrase);
          vaultRef.current = vault;
          await refresh(vault);
        } catch (error) {
          if (error instanceof VaultThrottledError) {
            dispatch({
              type: 'error',
              error: 'Too many attempts.',
              throttledFor: error.retryAfterMs,
            });
          } else if (error instanceof BadPassphraseError) {
            dispatch({ type: 'error', error: 'That passphrase does not open this vault.' });
          } else {
            dispatch({ type: 'error', error: messageOf(error) });
          }
        } finally {
          dispatch({ type: 'busy', busy: false });
        }
      },

      lock() {
        vaultRef.current?.close();
        vaultRef.current = null;
        dispatch({ type: 'lastScan', scan: null, warnings: [] });
        dispatch({ type: 'loaded', data: EMPTY_DATA });
        dispatch({ type: 'phase', phase: 'locked' });
      },

      async addGoal(text) {
        const vault = requireVault();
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
        const vault = requireVault();
        const next = { ...state.data.modules[module], started: true, startedAt: Date.now() };
        await saveModule(vault, next);
        dispatch({ type: 'modules', modules: { ...state.data.modules, [module]: next } });
      },

      async recordScan(module, frames) {
        const vault = requireVault();
        dispatch({ type: 'busy', busy: true });
        try {
          const analysis = analyseScan({
            module,
            frames,
            calibration: state.calibration[module],
            model,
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
            ...(analysis.profile ? { face: analysis.profile } : {}),
          };

          if (!analysis.measured) {
            dispatch({ type: 'lastScan', scan: null, warnings: analysis.warnings });
            return null;
          }

          // Deliberate ordering: the photographs are sealed before the scan row
          // that references them, so a failure never leaves a scan pointing at
          // a frame that was never written.
          const stored = state.data.settings.keepPhotos ? await storeFrames(vault, frames) : [];
          const complete: Scan = { ...scan, frames: stored };
          await saveScan(vault, complete);

          dispatch({ type: 'scans', scans: [...state.data.scans, complete] });
          dispatch({
            type: 'lastScan',
            scan: complete,
            warnings: analysis.warnings,
            face: analysis.face ?? null,
          });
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

      /**
       * Record a correction against the most recent face scan.
       *
       * It is attached to that scan's stored feature vector rather than to the
       * photograph, so it survives the photograph being discarded and it stays
       * meaningful even after the extractor is improved — the vector is what the
       * model was actually shown.
       */
      async correctSkinReading(head, label) {
        const vault = requireVault();
        const latest = [...state.data.scans]
          .reverse()
          .find((scan) => scan.module === 'face' && scan.face !== undefined);
        if (!latest?.face) {
          dispatch({ type: 'error', error: 'Nothing to correct — run a face scan first.' });
          return;
        }

        const correction: SkinCorrection = {
          id: randomId(20),
          head,
          label,
          features: latest.face.features,
          createdAt: Date.now(),
        };
        if (!isValidCorrection(correction)) {
          dispatch({ type: 'error', error: 'That correction does not match the current model.' });
          return;
        }

        await saveCorrection(vault, correction);
        dispatch({ type: 'corrections', corrections: [...state.data.corrections, correction] });
      },

      async resetPersonalisation() {
        const vault = requireVault();
        await clearCorrections(vault);
        dispatch({ type: 'corrections', corrections: [] });
      },

      async updateSettings(patch) {
        const vault = requireVault();
        const settings = { ...state.data.settings, ...patch };
        await saveSettings(vault, settings);
        dispatch({ type: 'settings', settings });
      },

      async updateProfile(patch) {
        const vault = requireVault();
        const profile = { ...state.data.profile, ...patch };
        await saveProfile(vault, profile);
        dispatch({ type: 'profile', profile });
      },

      async wipe() {
        vaultRef.current?.close();
        vaultRef.current = null;
        await destroyVault();
        dispatch({ type: 'reset' });
      },
    };
  }, [model, refresh, seedSampleHistory, state.calibration, state.data]);

  return (
    <StateContext.Provider value={state}>
      <ActionsContext.Provider value={actions}>{children}</ActionsContext.Provider>
    </StateContext.Provider>
  );
}

async function storeFrames(vault: Vault, frames: readonly CapturedFrame[]) {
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
