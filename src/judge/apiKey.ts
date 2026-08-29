/**
 * The user's own model key, sealed with everything else.
 *
 * A build-time key gets inlined into the JavaScript bundle, where anyone who
 * loads the page can read it. That is fine on a laptop and disqualifying for a
 * deployment, and it was the largest thing standing between this build and one
 * that could be hosted.
 *
 * Treating the key as user data removes the problem rather than mitigating it:
 * there is no shared secret in the artefact to leak, each person brings their
 * own, and it is encrypted at rest under their passphrase like every
 * photograph. Locking the app makes the key unreadable along with the rest of
 * the record.
 *
 * The trade is that someone has to go and get a key before the app can judge
 * anything, so the UI has to explain that well rather than failing quietly.
 */

import type { Vault } from '../storage/vault';

export const KEY_COLLECTION = 'settings';
const KEY_ID = 'geminiApiKey';

interface StoredKey {
  readonly apiKey: string;
}

export async function loadApiKey(vault: Vault): Promise<string> {
  const raw = await vault.get(KEY_COLLECTION, KEY_ID).catch(() => undefined);
  if (typeof raw !== 'object' || raw === null) return '';
  const value = (raw as Partial<StoredKey>).apiKey;
  return typeof value === 'string' ? value.trim() : '';
}

export async function saveApiKey(vault: Vault, apiKey: string): Promise<void> {
  const trimmed = apiKey.trim();
  if (trimmed.length === 0) {
    await clearApiKey(vault);
    return;
  }
  await vault.put(KEY_COLLECTION, KEY_ID, { apiKey: trimmed } satisfies StoredKey);
}

export async function clearApiKey(vault: Vault): Promise<void> {
  await vault.delete(KEY_COLLECTION, KEY_ID).catch(() => undefined);
}

/**
 * Does this look like a Gemini key?
 *
 * A cheap shape check so an obvious paste error is caught at the point of
 * entry rather than surfacing later as a failed check-in. Deliberately loose:
 * refusing a valid key because a prefix changed would be far worse than
 * accepting a wrong one, which the first real call reports anyway.
 */
export function looksLikeApiKey(value: string): boolean {
  const key = value.trim();
  return key.length >= 20 && !/\s/.test(key);
}
