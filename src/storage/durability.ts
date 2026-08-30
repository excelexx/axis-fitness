/**
 * Keeping the history alive.
 *
 * Every photograph and verdict lives in IndexedDB on this device and nowhere
 * else — there is no server copy to restore from. Browsers treat that storage
 * as disposable by default: a "best-effort" origin can be cleared under disk
 * pressure, and on iOS Safari a site that is not installed to the home screen
 * has script-writable storage removed after a stretch of no interaction.
 *
 * For most sites that means losing a cache. For this one it means losing the
 * entire point: a longitudinal record is worth nothing if the baseline
 * disappears. `navigator.storage.persist()` asks the browser to exempt this
 * origin from that cleanup, and it is one call that nothing else can
 * substitute for.
 *
 * The request can be refused, and browsers differ on what earns a yes —
 * installation, engagement, a bookmark. So this reports the outcome rather
 * than assuming it: the user is told plainly when their history is not
 * protected, because that is a fact about their data and not an internal
 * detail.
 */

export type PersistenceState =
  /** The browser has promised not to evict this origin. */
  | 'persisted'
  /** Storage works, but may be cleared without warning. */
  | 'best-effort'
  /** This browser does not implement the Storage API at all. */
  | 'unsupported';

export interface StorageStatus {
  readonly persistence: PersistenceState;
  /** Bytes currently used, when the browser will say. */
  readonly usage: number | null;
  /** Bytes available, when the browser will say. */
  readonly quota: number | null;
}

/**
 * Asks for persistent storage, and reports what was granted.
 *
 * Safe to call repeatedly: `persist()` returns the existing grant rather than
 * re-prompting, so this can run whenever an account store opens without
 * pestering anyone.
 */
export async function requestPersistence(): Promise<PersistenceState> {
  const storage = navigator.storage as StorageManager | undefined;
  if (!storage || typeof storage.persist !== 'function') return 'unsupported';
  try {
    // `persisted()` first: if the grant already exists there is no reason to
    // ask again, and some browsers show UI on the request.
    if (typeof storage.persisted === 'function' && (await storage.persisted())) {
      return 'persisted';
    }
    return (await storage.persist()) ? 'persisted' : 'best-effort';
  } catch {
    // A refusal must never take the app down with it.
    return 'best-effort';
  }
}

export async function storageStatus(): Promise<StorageStatus> {
  const persistence = await requestPersistence();
  const storage = navigator.storage as StorageManager | undefined;
  if (!storage || typeof storage.estimate !== 'function') {
    return { persistence, usage: null, quota: null };
  }
  try {
    const estimate = await storage.estimate();
    return { persistence, usage: estimate.usage ?? null, quota: estimate.quota ?? null };
  } catch {
    return { persistence, usage: null, quota: null };
  }
}

/** Bytes as something a person can read. */
export function formatBytes(bytes: number): string {
  if (bytes < 1024) return `${String(bytes)} B`;
  const units = ['KB', 'MB', 'GB'];
  let value = bytes / 1024;
  let unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit += 1;
  }
  // One decimal below 10 so "1.4 MB" does not round to a flat "1 MB".
  return `${value < 10 ? value.toFixed(1) : String(Math.round(value))} ${units[unit] ?? 'GB'}`;
}

/** What to tell the user about the safety of their history. */
export function describePersistence(state: PersistenceState): string {
  if (state === 'persisted') {
    return 'Your history is protected from automatic cleanup on this device.';
  }
  if (state === 'unsupported') {
    return 'This browser will not say whether it might clear your history. Export regularly.';
  }
  return 'This browser may clear your history if it runs short of space. Adding Axis to your home screen makes that much less likely.';
}
