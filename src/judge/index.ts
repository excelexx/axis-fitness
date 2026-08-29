/**
 * Where the app gets its judge. One place, so swapping providers is one edit.
 *
 * The key is supplied by the user and lives in the encrypted vault, not in the
 * bundle. `VITE_GEMINI_API_KEY` is still honoured as a development
 * convenience, but Vite inlines that into the client bundle where anyone who
 * loads the app can read it — so it must never be how a real deployment gets
 * its key.
 *
 * Keeping the key as user data rather than a build-time secret is what makes
 * this shippable as a static site with no backend: each person brings their
 * own key, it is sealed with their passphrase like everything else, and there
 * is no shared secret to leak.
 */

import { createGeminiJudge } from './gemini';
import type { VisualJudge } from './types';

export * from './types';
export { createGeminiJudge, DEFAULT_GEMINI_MODEL } from './gemini';
export * from './apiKey';

let cached: VisualJudge | null = null;
let cachedFor: string | null = null;

/**
 * A key baked in at build time, for development only.
 *
 * Gated on `import.meta.env.DEV` so the branch is dead code in a production
 * build and the value is never inlined into the shipped bundle. Documenting
 * "dev only" would not have stopped someone building with a populated
 * `.env.local` and publishing their own key inside the JavaScript; this does.
 * `npm run check:no-key` fails the build if it ever reappears.
 */
export function devApiKey(): string {
  if (!import.meta.env.DEV) return '';
  return (import.meta.env.VITE_GEMINI_API_KEY as string | undefined)?.trim() ?? '';
}

/**
 * Builds a judge for a key, reusing the last one when the key has not changed.
 *
 * Returns null for an empty key so the UI can explain the situation rather
 * than the app throwing somewhere further down.
 */
export function getJudge(apiKey: string): VisualJudge | null {
  const key = apiKey.trim();
  if (key.length === 0) return null;
  if (cachedFor !== key) {
    cached = createGeminiJudge({ apiKey: key });
    cachedFor = key;
  }
  return cached;
}

/**
 * Enough of a key to recognise, never enough to use.
 *
 * Shown so someone can confirm which key is stored without the full secret
 * sitting on screen, in a screenshot, or in a support conversation.
 */
export function maskKey(apiKey: string): string {
  const key = apiKey.trim();
  if (key.length <= 8) return '••••';
  return `${key.slice(0, 4)}…${key.slice(-4)}`;
}

/** Bytes from the vault to the base64 data URL the provider wants. */
export function toDataUrl(bytes: Uint8Array, mimeType: string): string {
  let binary = '';
  // Chunked: a spread over a multi-megabyte array blows the call stack.
  const chunk = 0x8000;
  for (let i = 0; i < bytes.length; i += chunk) {
    binary += String.fromCharCode(...bytes.subarray(i, i + chunk));
  }
  return `data:${mimeType};base64,${btoa(binary)}`;
}
