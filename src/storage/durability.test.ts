import { afterEach, describe, expect, it, vi } from 'vitest';
import { describePersistence, formatBytes, requestPersistence, storageStatus } from './durability';

const real = navigator.storage as StorageManager | undefined;

function fakeStorage(impl: Partial<StorageManager> | undefined): void {
  Object.defineProperty(navigator, 'storage', {
    configurable: true,
    value: impl,
  });
}

afterEach(() => {
  Object.defineProperty(navigator, 'storage', { configurable: true, value: real });
  vi.restoreAllMocks();
});

describe('requestPersistence', () => {
  it('reports a granted request', async () => {
    fakeStorage({
      persisted: () => Promise.resolve(false),
      persist: () => Promise.resolve(true),
    } as Partial<StorageManager>);
    await expect(requestPersistence()).resolves.toBe('persisted');
  });

  it('reports a refusal as best-effort rather than failing', async () => {
    fakeStorage({
      persisted: () => Promise.resolve(false),
      persist: () => Promise.resolve(false),
    } as Partial<StorageManager>);
    await expect(requestPersistence()).resolves.toBe('best-effort');
  });

  it('does not re-ask when the grant already exists', async () => {
    // persist() can show browser UI, so an app that calls this on every account open
    // must not prompt someone who already said yes.
    const persist = vi.fn().mockResolvedValue(true);
    fakeStorage({
      persisted: () => Promise.resolve(true),
      persist,
    } as Partial<StorageManager>);
    await expect(requestPersistence()).resolves.toBe('persisted');
    expect(persist).not.toHaveBeenCalled();
  });

  it('survives a browser that throws', async () => {
    fakeStorage({
      persisted: () => Promise.reject(new Error('nope')),
      persist: () => Promise.reject(new Error('nope')),
    } as Partial<StorageManager>);
    await expect(requestPersistence()).resolves.toBe('best-effort');
  });

  it('reports an absent Storage API rather than assuming safety', async () => {
    fakeStorage(undefined);
    await expect(requestPersistence()).resolves.toBe('unsupported');
  });
});

describe('storageStatus', () => {
  it('returns usage when the browser will say', async () => {
    fakeStorage({
      persisted: () => Promise.resolve(true),
      persist: () => Promise.resolve(true),
      estimate: () => Promise.resolve({ usage: 5_000_000, quota: 500_000_000 }),
    } as Partial<StorageManager>);
    await expect(storageStatus()).resolves.toMatchObject({
      persistence: 'persisted',
      usage: 5_000_000,
    });
  });

  it('still reports persistence when estimate is unavailable', async () => {
    fakeStorage({
      persisted: () => Promise.resolve(true),
      persist: () => Promise.resolve(true),
    } as Partial<StorageManager>);
    await expect(storageStatus()).resolves.toEqual({
      persistence: 'persisted',
      usage: null,
      quota: null,
    });
  });
});

describe('formatBytes', () => {
  it('reads naturally across scales', () => {
    expect(formatBytes(512)).toBe('512 B');
    expect(formatBytes(1536)).toBe('1.5 KB');
    expect(formatBytes(5_000_000)).toBe('4.8 MB');
    expect(formatBytes(2_000_000_000)).toBe('1.9 GB');
  });
});

describe('describePersistence', () => {
  it('never tells the user their data is safe when it is not', () => {
    expect(describePersistence('persisted')).toMatch(/protected/i);
    expect(describePersistence('best-effort')).toMatch(/may clear/i);
    expect(describePersistence('unsupported')).toMatch(/export/i);
  });
});
