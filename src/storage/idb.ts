/**
 * A 100-line promise wrapper over IndexedDB. Deliberately not a dependency:
 * the storage layer is the most security-sensitive code in the app, and an
 * npm package here would be an unnecessary supply-chain entry point.
 */

export interface StoreSpec {
  readonly name: string;
  readonly keyPath: string;
  readonly indexes?: readonly { readonly name: string; readonly keyPath: string }[];
}

export function openDatabase(
  name: string,
  version: number,
  stores: readonly StoreSpec[],
): Promise<IDBDatabase> {
  return new Promise((resolve, reject) => {
    if (typeof indexedDB === 'undefined') {
      reject(new Error('IndexedDB is unavailable — Axis cannot store anything in this context.'));
      return;
    }
    const request = indexedDB.open(name, version);
    request.onupgradeneeded = () => {
      const db = request.result;
      for (const spec of stores) {
        const store = db.objectStoreNames.contains(spec.name)
          ? request.transaction?.objectStore(spec.name)
          : db.createObjectStore(spec.name, { keyPath: spec.keyPath });
        for (const index of spec.indexes ?? []) {
          if (store && !store.indexNames.contains(index.name)) {
            store.createIndex(index.name, index.keyPath);
          }
        }
      }
    };
    request.onsuccess = () => {
      const db = request.result;
      // A second tab upgrading the schema must not be blocked by this one.
      db.onversionchange = () => {
        db.close();
      };
      resolve(db);
    };
    request.onerror = () => {
      reject(request.error ?? new Error('Could not open the local database'));
    };
    request.onblocked = () => {
      reject(new Error('The local database is blocked by another open tab of Axis.'));
    };
  });
}

function promisify<T>(request: IDBRequest<T>): Promise<T> {
  return new Promise((resolve, reject) => {
    request.onsuccess = () => {
      resolve(request.result);
    };
    request.onerror = () => {
      reject(request.error ?? new Error('IndexedDB request failed'));
    };
  });
}

export async function put(db: IDBDatabase, storeName: string, value: unknown): Promise<void> {
  const tx = db.transaction(storeName, 'readwrite');
  await promisify(tx.objectStore(storeName).put(value as never));
  await done(tx);
}

export async function get<T>(
  db: IDBDatabase,
  storeName: string,
  key: IDBValidKey,
): Promise<T | undefined> {
  const tx = db.transaction(storeName, 'readonly');
  const request = tx.objectStore(storeName).get(key) as IDBRequest<T | undefined>;
  const value = await promisify(request);
  await done(tx);
  return value;
}

export async function getAllByIndex<T>(
  db: IDBDatabase,
  storeName: string,
  indexName: string,
  key: IDBValidKey,
): Promise<T[]> {
  const tx = db.transaction(storeName, 'readonly');
  const request = tx.objectStore(storeName).index(indexName).getAll(key) as IDBRequest<T[]>;
  const values = await promisify(request);
  await done(tx);
  return values;
}

export async function getAll<T>(db: IDBDatabase, storeName: string): Promise<T[]> {
  const tx = db.transaction(storeName, 'readonly');
  const request = tx.objectStore(storeName).getAll() as IDBRequest<T[]>;
  const values = await promisify(request);
  await done(tx);
  return values;
}

export async function remove(db: IDBDatabase, storeName: string, key: IDBValidKey): Promise<void> {
  const tx = db.transaction(storeName, 'readwrite');
  await promisify(tx.objectStore(storeName).delete(key));
  await done(tx);
}

export async function clear(db: IDBDatabase, storeNames: readonly string[]): Promise<void> {
  const tx = db.transaction(storeNames as string[], 'readwrite');
  for (const name of storeNames) {
    await promisify(tx.objectStore(name).clear());
  }
  await done(tx);
}

export function deleteDatabase(name: string): Promise<void> {
  return new Promise((resolve, reject) => {
    const request = indexedDB.deleteDatabase(name);
    request.onsuccess = () => {
      resolve();
    };
    request.onerror = () => {
      reject(request.error ?? new Error('Could not delete the local database'));
    };
    request.onblocked = () => {
      reject(new Error('Local history is still open in another Axis tab. Close it and try again.'));
    };
  });
}

function done(tx: IDBTransaction): Promise<void> {
  return new Promise((resolve, reject) => {
    tx.oncomplete = () => {
      resolve();
    };
    tx.onerror = () => {
      reject(tx.error ?? new Error('IndexedDB transaction failed'));
    };
    tx.onabort = () => {
      reject(tx.error ?? new Error('IndexedDB transaction aborted'));
    };
  });
}
