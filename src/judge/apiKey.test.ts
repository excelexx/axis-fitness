import { beforeEach, describe, expect, it } from 'vitest';
import { IDBFactory } from 'fake-indexeddb';
import { __resetDatabaseHandleForTests, createVault, unlockVault } from '../storage/vault';
import { clearApiKey, loadApiKey, looksLikeApiKey, saveApiKey } from './apiKey';
import { maskKey } from './index';

const PASSPHRASE = 'nine violet kettles orbit';
const KEY = 'AIzaSyD-ExampleKeyForTestsOnly-1234567';

beforeEach(() => {
  globalThis.indexedDB = new IDBFactory();
  __resetDatabaseHandleForTests();
});

describe('storing the key', () => {
  it('round-trips through the vault', async () => {
    const vault = await createVault(PASSPHRASE);
    await saveApiKey(vault, KEY);
    await expect(loadApiKey(vault)).resolves.toBe(KEY);
  });

  it('is unreadable until the vault is unlocked', async () => {
    // The whole point of keeping it here rather than in the bundle: locking
    // the app takes the key with it.
    const vault = await createVault(PASSPHRASE);
    await saveApiKey(vault, KEY);
    vault.close();
    await expect(loadApiKey(vault)).resolves.toBe('');

    const reopened = await unlockVault(PASSPHRASE);
    await expect(loadApiKey(reopened)).resolves.toBe(KEY);
  });

  it('trims stray whitespace from a paste', async () => {
    const vault = await createVault(PASSPHRASE);
    await saveApiKey(vault, `  ${KEY}\n`);
    await expect(loadApiKey(vault)).resolves.toBe(KEY);
  });

  it('treats saving an empty value as removal', async () => {
    const vault = await createVault(PASSPHRASE);
    await saveApiKey(vault, KEY);
    await saveApiKey(vault, '   ');
    await expect(loadApiKey(vault)).resolves.toBe('');
  });

  it('removes cleanly and stays removed', async () => {
    const vault = await createVault(PASSPHRASE);
    await saveApiKey(vault, KEY);
    await clearApiKey(vault);
    await expect(loadApiKey(vault)).resolves.toBe('');
    // Clearing a key that is not there must not throw.
    await expect(clearApiKey(vault)).resolves.toBeUndefined();
  });

  it('returns empty rather than throwing on a missing key', async () => {
    const vault = await createVault(PASSPHRASE);
    await expect(loadApiKey(vault)).resolves.toBe('');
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
