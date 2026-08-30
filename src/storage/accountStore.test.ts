import { beforeEach, describe, expect, it } from 'vitest';
import { IDBFactory } from 'fake-indexeddb';
import { accountDatabaseName, destroyAccountData, openAccountStore } from './accountStore';

beforeEach(() => {
  globalThis.indexedDB = new IDBFactory();
});

describe('account store', () => {
  it('keeps records and photographs isolated by account', async () => {
    const sam = openAccountStore('sam');
    const alex = openAccountStore('alex');

    await sam.put('profile', 'current', { name: 'Sam' });
    await sam.putBlob('photo', new Uint8Array([1, 2, 3]), 'image/webp');
    await alex.put('profile', 'current', { name: 'Alex' });

    expect(await sam.get('profile', 'current')).toEqual({ name: 'Sam' });
    expect(await alex.get('profile', 'current')).toEqual({ name: 'Alex' });
    expect(await alex.getBlob('photo')).toBeUndefined();
    expect(await sam.getBlob('photo')).toEqual({
      bytes: new Uint8Array([1, 2, 3]),
      mimeType: 'image/webp',
    });

    sam.close();
    alex.close();
  });

  it('uses a different database from the retired global store', () => {
    expect(accountDatabaseName('firebase-uid')).toBe('axis-account:firebase-uid');
    expect(accountDatabaseName('firebase-uid')).not.toBe('axis');
  });

  it('clears only the open account', async () => {
    const first = openAccountStore('first');
    const second = openAccountStore('second');
    await first.put('goals', 'goal', { id: 'goal' });
    await second.put('goals', 'goal', { id: 'goal' });

    await first.clearData();

    expect(await first.list('goals')).toEqual([]);
    expect(await second.list('goals')).toEqual([{ id: 'goal' }]);
    first.close();
    second.close();
  });

  it('deletes only the requested account partition', async () => {
    const first = openAccountStore('first');
    const second = openAccountStore('second');
    await first.put('goals', 'goal', { owner: 'first' });
    await second.put('goals', 'goal', { owner: 'second' });

    await destroyAccountData('first');

    const reopened = openAccountStore('first');
    expect(await reopened.list('goals')).toEqual([]);
    expect(await second.list('goals')).toEqual([{ owner: 'second' }]);
    reopened.close();
    second.close();
  });
});
