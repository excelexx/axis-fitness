/**
 * Local storage for one signed-in Axis account.
 *
 * Each Firebase uid gets a separate IndexedDB database. Signing out closes the
 * handle but keeps that account's data for the next restored session. The old
 * global `axis` database is intentionally never opened, migrated, or deleted
 * here: it remains an untouched local archive.
 */

import type { DataStore } from './dataStore';
import {
  clear,
  deleteDatabase,
  get,
  getAll,
  getAllByIndex,
  openDatabase,
  put,
  remove,
} from './idb';

const DB_VERSION = 1;
const RECORDS = 'records';
const BLOBS = 'blobs';

const STORES = [
  { name: RECORDS, keyPath: 'key', indexes: [{ name: 'collection', keyPath: 'collection' }] },
  { name: BLOBS, keyPath: 'id' },
] as const;

interface StoredRecord {
  readonly key: string;
  readonly collection: string;
  readonly id: string;
  readonly value: unknown;
}

interface StoredBlob {
  readonly id: string;
  readonly bytes: ArrayBuffer;
  readonly mimeType: string;
}

const activeStores = new Map<string, Set<AccountStore>>();

function recordKey(collection: string, id: string): string {
  return `${collection}\u001f${id}`;
}

export function accountDatabaseName(accountId: string): string {
  const id = accountId.trim();
  if (id.length === 0) throw new Error('A signed-in account is required for local storage.');
  return `axis-account:${id}`;
}

export class AccountStore implements DataStore {
  readonly #databasePromise: Promise<IDBDatabase>;
  #open = true;

  constructor(readonly accountId: string) {
    this.#databasePromise = openDatabase(accountDatabaseName(accountId), DB_VERSION, STORES);
    const stores = activeStores.get(accountId) ?? new Set<AccountStore>();
    stores.add(this);
    activeStores.set(accountId, stores);
  }

  get isOpen(): boolean {
    return this.#open;
  }

  close(): void {
    if (!this.#open) return;
    this.#open = false;
    void this.whenClosed().catch(() => undefined);
  }

  async whenClosed(): Promise<void> {
    try {
      const database = await this.#databasePromise;
      database.close();
    } finally {
      const stores = activeStores.get(this.accountId);
      stores?.delete(this);
      if (stores?.size === 0) activeStores.delete(this.accountId);
    }
  }

  async #database(): Promise<IDBDatabase> {
    if (!this.#open) throw new Error('The local account store is closed.');
    return this.#databasePromise;
  }

  async put(collection: string, id: string, value: unknown): Promise<void> {
    await put(await this.#database(), RECORDS, {
      key: recordKey(collection, id),
      collection,
      id,
      value,
    } satisfies StoredRecord);
  }

  async get(collection: string, id: string): Promise<unknown> {
    const row = await get<StoredRecord>(await this.#database(), RECORDS, recordKey(collection, id));
    return row?.collection === collection && row.id === id ? row.value : undefined;
  }

  async list(collection: string): Promise<unknown[]> {
    const rows = await getAllByIndex<StoredRecord>(
      await this.#database(),
      RECORDS,
      'collection',
      collection,
    );
    return rows.map((row) => row.value);
  }

  async delete(collection: string, id: string): Promise<void> {
    await remove(await this.#database(), RECORDS, recordKey(collection, id));
  }

  async putBlob(id: string, bytes: Uint8Array, mimeType: string): Promise<void> {
    const copy = new Uint8Array(bytes).buffer;
    await put(await this.#database(), BLOBS, { id, bytes: copy, mimeType } satisfies StoredBlob);
  }

  async getBlob(id: string): Promise<{ bytes: Uint8Array; mimeType: string } | undefined> {
    const row = await get<StoredBlob>(await this.#database(), BLOBS, id);
    if (!row) return undefined;
    return { bytes: new Uint8Array(row.bytes), mimeType: row.mimeType };
  }

  async deleteBlob(id: string): Promise<void> {
    await remove(await this.#database(), BLOBS, id);
  }

  async countBlobs(): Promise<number> {
    return (await getAll<StoredBlob>(await this.#database(), BLOBS)).length;
  }

  async clearData(): Promise<void> {
    await clear(await this.#database(), [RECORDS, BLOBS]);
  }
}

export function openAccountStore(accountId: string): AccountStore {
  return new AccountStore(accountId);
}

/** Permanently removes only one uid's local partition. */
export async function destroyAccountData(accountId: string): Promise<void> {
  const stores = [...(activeStores.get(accountId) ?? [])];
  for (const store of stores) store.close();
  await Promise.all(stores.map((store) => store.whenClosed().catch(() => undefined)));
  await deleteDatabase(accountDatabaseName(accountId));
}
