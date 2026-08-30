import { beforeEach, describe, expect, it } from 'vitest';
import { IDBFactory } from 'fake-indexeddb';
import { openAccountStore } from '../storage/accountStore';
import { clearApiKey, loadApiKey, looksLikeApiKey, saveApiKey } from './apiKey';
import { maskKey } from './index';

const KEY = 'AIzaSyD-ExampleKeyForTestsOnly-1234567';

beforeEach(() => {
  globalThis.indexedDB = new IDBFactory();
});

describe('storing the key', () => {
  it('round-trips through the signed-in account store', async () => {
    const store = openAccountStore('key-round-trip');
    await saveApiKey(store, KEY);
    await expect(loadApiKey(store)).resolves.toBe(KEY);
  });

  it('is unavailable after sign-out and returns for the same restored account', async () => {
    const store = openAccountStore('key-restoration');
    await saveApiKey(store, KEY);
    store.close();
    await store.whenClosed();
    await expect(loadApiKey(store)).resolves.toBe('');

    const reopened = openAccountStore('key-restoration');
    await expect(loadApiKey(reopened)).resolves.toBe(KEY);
  });

  it('trims stray whitespace from a paste', async () => {
    const store = openAccountStore('key-whitespace');
    await saveApiKey(store, `  ${KEY}\n`);
    await expect(loadApiKey(store)).resolves.toBe(KEY);
  });

  it('treats saving an empty value as removal', async () => {
    const store = openAccountStore('key-empty');
    await saveApiKey(store, KEY);
    await saveApiKey(store, '   ');
    await expect(loadApiKey(store)).resolves.toBe('');
  });

  it('removes cleanly and stays removed', async () => {
    const store = openAccountStore('key-clear');
    await saveApiKey(store, KEY);
    await clearApiKey(store);
    await expect(loadApiKey(store)).resolves.toBe('');
    // Clearing a key that is not there must not throw.
    await expect(clearApiKey(store)).resolves.toBeUndefined();
  });

  it('returns empty rather than throwing on a missing key', async () => {
    const store = openAccountStore('key-missing');
    await expect(loadApiKey(store)).resolves.toBe('');
  });
});

describe('looksLikeApiKey', () => {
  it('accepts a plausible key', () => {
    expect(looksLikeApiKey(KEY)).toBe(true);
  });

  it('catches the obvious paste mistakes', () => {
    expect(looksLikeApiKey('')).toBe(false);
    expect(looksLikeApiKey('too-short')).toBe(false);
    expect(looksLikeApiKey('has spaces in the middle of it somewhere')).toBe(false);
  });

  it('does not reject on prefix, which would age badly', () => {
    // A shape check that hard-codes today's prefix would refuse valid keys the
    // day the provider changes it. Wrong keys are caught by the first call.
    expect(looksLikeApiKey('sk-some-other-provider-key-000000000')).toBe(true);
  });
});

describe('maskKey', () => {
  it('shows enough to recognise and not enough to use', () => {
    const masked = maskKey(KEY);
    expect(masked).toContain(KEY.slice(0, 4));
    expect(masked).toContain(KEY.slice(-4));
    expect(masked).not.toContain(KEY.slice(4, -4));
  });

  it('reveals nothing at all for a short value', () => {
    expect(maskKey('abc')).toBe('••••');
  });
});
