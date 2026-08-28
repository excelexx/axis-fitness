import { beforeEach, describe, expect, it } from 'vitest';
import { IDBFactory } from 'fake-indexeddb';
import {
  BadPassphraseError,
  VaultLockedError,
  VaultThrottledError,
  __resetDatabaseHandleForTests,
  createVault,
  destroyVault,
  unlockVault,
  vaultExists,
} from './vault';

const PASSPHRASE = 'nine violet kettles orbit';

beforeEach(() => {
  // Each test gets a pristine device.
  globalThis.indexedDB = new IDBFactory();
  __resetDatabaseHandleForTests();
});

describe('vault lifecycle', () => {
  it('creates, stores and reads back a record', async () => {
    const vault = await createVault(PASSPHRASE);
    await vault.put('scans', 'scan-1', { calfLeft: 38.4, waist: 79.1 });
    expect(await vault.get('scans', 'scan-1')).toEqual({ calfLeft: 38.4, waist: 79.1 });
  });

  it('reports whether a vault exists', async () => {
    expect(await vaultExists()).toBe(false);
    await createVault(PASSPHRASE);
    expect(await vaultExists()).toBe(true);
  });

  it('will not create a second vault over the first', async () => {
    await createVault(PASSPHRASE);
    await expect(createVault('another good passphrase here')).rejects.toThrow(/already exists/);
  });

  it('unlocks with the right passphrase and refuses the wrong one', async () => {
    const vault = await createVault(PASSPHRASE);
    await vault.put('scans', 'scan-1', { calfLeft: 38.4 });
    vault.close();

    await expect(unlockVault('not the passphrase')).rejects.toBeInstanceOf(BadPassphraseError);

    const reopened = await unlockVault(PASSPHRASE);
    expect(await reopened.get('scans', 'scan-1')).toEqual({ calfLeft: 38.4 });
  });

  it('throttles repeated wrong guesses', async () => {
    await createVault(PASSPHRASE);
    for (let i = 0; i < 3; i += 1) {
      await expect(unlockVault('wrong guess number one')).rejects.toBeInstanceOf(
        BadPassphraseError,
      );
    }
    // Three misses arm the backoff, so the fourth attempt is refused before the
    // key is even derived — a correct passphrase is turned away too.
    await expect(unlockVault(PASSPHRASE)).rejects.toBeInstanceOf(VaultThrottledError);
    // Once the delay has elapsed, the right passphrase works again.
    const vault = await unlockVault(PASSPHRASE, Date.now() + 60_000);
    expect(vault.isOpen).toBe(true);
  });

  it('clears the throttle after a successful unlock', async () => {
    await createVault(PASSPHRASE);
    await expect(unlockVault('wrong guess number one')).rejects.toBeInstanceOf(BadPassphraseError);
    const vault = await unlockVault(PASSPHRASE);
    expect(vault.isOpen).toBe(true);
    await expect(unlockVault('wrong guess number one')).rejects.toBeInstanceOf(BadPassphraseError);
  });

  it('refuses every operation once closed', async () => {
    const vault = await createVault(PASSPHRASE);
    vault.close();
    expect(vault.isOpen).toBe(false);
    await expect(vault.put('scans', 'x', {})).rejects.toBeInstanceOf(VaultLockedError);
  });

  it('keeps collections separate', async () => {
    const vault = await createVault(PASSPHRASE);
    await vault.put('scans', 'a', { kind: 'scan' });
    await vault.put('goals', 'b', { kind: 'goal' });
    expect(await vault.list('scans')).toEqual([{ kind: 'scan' }]);
    expect(await vault.get('goals', 'a')).toBeUndefined();
  });

  it('stores photographs as sealed blobs', async () => {
    const vault = await createVault(PASSPHRASE);
    const bytes = new Uint8Array([137, 80, 78, 71, 13, 10, 26, 10]);
    await vault.putBlob('frame-1', bytes, 'image/webp');
    const read = await vault.getBlob('frame-1');
    expect(read?.mimeType).toBe('image/webp');
    expect(Array.from(read?.bytes ?? [])).toEqual(Array.from(bytes));
    expect(await vault.countBlobs()).toBe(1);
  });

  it('never writes plaintext into IndexedDB', async () => {
    const vault = await createVault(PASSPHRASE);
    await vault.put('scans', 'scan-1', { secretMarker: 'CALF_38_POINT_4' });
    const raw = await new Promise<unknown[]>((resolve, reject) => {
      const open = indexedDB.open('axis');
      open.onsuccess = () => {
        const request = open.result
          .transaction('records', 'readonly')
          .objectStore('records')
          .getAll();
        request.onsuccess = () => {
          resolve(request.result as unknown[]);
        };
        request.onerror = () => {
          reject(request.error ?? new Error('read failed'));
        };
      };
      open.onerror = () => {
        reject(open.error ?? new Error('open failed'));
      };
    });
    expect(JSON.stringify(raw)).not.toContain('CALF_38_POINT_4');
    expect(JSON.stringify(raw)).not.toContain('secretMarker');
  });

  it('destroys everything on request', async () => {
    const vault = await createVault(PASSPHRASE);
    await vault.put('scans', 'scan-1', { calfLeft: 38.4 });
    await destroyVault();
    expect(await vaultExists()).toBe(false);
  });
});
