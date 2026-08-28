/**
 * The encrypted vault: the only way application data reaches disk.
 *
 * Layout in IndexedDB:
 *   meta    — unencrypted, and only ever holds public KDF parameters plus the
 *             unlock verifier and the failed-attempt counter. No user data.
 *   records — { id, collection, envelope } where envelope is AES-GCM ciphertext
 *   blobs   — same shape, for photographs
 *
 * What an attacker with the raw database gets: the number of records, their
 * collection names, and their sizes. Not the contents. That residual metadata
 * leak is written down in docs/THREAT_MODEL.md rather than hidden.
 */

import {
  deriveKey,
  newKdfParams,
  seal,
  sealJson,
  unseal,
  unsealJson,
  type Envelope,
  type KdfParams,
} from '../security/crypto';
import { randomBytes } from '../lib/random';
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

export const DB_NAME = 'axis';
const DB_VERSION = 1;
const META_KEY = 'vault';
const VERIFIER_PLAINTEXT = 'axis-vault-v1';
const VERIFIER_AAD = 'meta:verifier';

/** Unlock attempts are throttled; this is the backoff schedule in milliseconds. */
const BACKOFF_MS = [0, 0, 0, 1_000, 5_000, 30_000, 120_000, 600_000];

const STORES = [
  { name: 'meta', keyPath: 'id' },
  { name: 'records', keyPath: 'id', indexes: [{ name: 'collection', keyPath: 'collection' }] },
  { name: 'blobs', keyPath: 'id', indexes: [{ name: 'collection', keyPath: 'collection' }] },
] as const;

interface VaultMeta {
  readonly id: typeof META_KEY;
  readonly createdAt: number;
  readonly kdf: KdfParams;
  readonly verifier: Envelope;
  readonly failedAttempts: number;
  readonly lockedUntil: number;
}

interface StoredRecord {
  readonly id: string;
  readonly collection: string;
  readonly envelope: Envelope;
}

export class BadPassphraseError extends Error {
  constructor(public readonly remainingBeforeDelay: number) {
    super('That passphrase does not open this vault.');
    this.name = 'BadPassphraseError';
  }
}

export class VaultThrottledError extends Error {
  constructor(public readonly retryAfterMs: number) {
    super('Too many attempts. Wait before trying again.');
    this.name = 'VaultThrottledError';
  }
}

export class VaultLockedError extends Error {
  constructor() {
    super('The vault is locked.');
    this.name = 'VaultLockedError';
  }
}

let db: IDBDatabase | null = null;

async function database(): Promise<IDBDatabase> {
  db ??= await openDatabase(DB_NAME, DB_VERSION, STORES);
  return db;
}

async function readMeta(): Promise<VaultMeta | undefined> {
  return get<VaultMeta>(await database(), 'meta', META_KEY);
}

export async function vaultExists(): Promise<boolean> {
  return (await readMeta()) !== undefined;
}

/** Creates the vault. Refuses to run twice — that would orphan existing data. */
export async function createVault(passphrase: string): Promise<Vault> {
  if (await vaultExists()) throw new Error('A vault already exists on this device.');
  const kdf = newKdfParams(randomBytes(16));
  const key = await deriveKey(passphrase, kdf);
  const verifier = await seal(key, new TextEncoder().encode(VERIFIER_PLAINTEXT), VERIFIER_AAD);
  const meta: VaultMeta = {
    id: META_KEY,
    createdAt: Date.now(),
    kdf,
    verifier,
    failedAttempts: 0,
    lockedUntil: 0,
  };
  await put(await database(), 'meta', meta);
  return new Vault(key);
}

export async function unlockVault(passphrase: string, now = Date.now()): Promise<Vault> {
  const meta = await readMeta();
  if (!meta) throw new Error('No vault on this device yet.');
  if (meta.lockedUntil > now) throw new VaultThrottledError(meta.lockedUntil - now);

  const key = await deriveKey(passphrase, meta.kdf);
  try {
    const plaintext = await unseal(key, meta.verifier, VERIFIER_AAD);
    if (new TextDecoder().decode(plaintext) !== VERIFIER_PLAINTEXT) throw new Error('bad verifier');
  } catch {
    const failedAttempts = meta.failedAttempts + 1;
    const delay = BACKOFF_MS[Math.min(failedAttempts, BACKOFF_MS.length - 1)] ?? 0;
    await put(await database(), 'meta', {
      ...meta,
      failedAttempts,
      lockedUntil: delay > 0 ? now + delay : 0,
    } satisfies VaultMeta);
    throw new BadPassphraseError(Math.max(0, 3 - failedAttempts));
  }

  if (meta.failedAttempts !== 0 || meta.lockedUntil !== 0) {
    await put(await database(), 'meta', { ...meta, failedAttempts: 0, lockedUntil: 0 });
  }
  return new Vault(key);
}

/** Irreversibly removes every trace of the vault from this device. */
export async function destroyVault(): Promise<void> {
  db?.close();
  db = null;
  await deleteDatabase(DB_NAME);
}

/**
 * A handle to an unlocked vault. Holding one means holding the key, so the app
 * drops it on lock, and `close()` makes any later use fail loudly rather than
 * silently reading stale plaintext.
 */
export class Vault {
  #key: CryptoKey | null;

  constructor(key: CryptoKey) {
    this.#key = key;
  }

  get isOpen(): boolean {
    return this.#key !== null;
  }

  close(): void {
    // The CryptoKey is non-extractable, so dropping the only reference to it is
    // the strongest thing the platform offers; there is no raw material to zero.
    this.#key = null;
  }

  #requireKey(): CryptoKey {
    if (!this.#key) throw new VaultLockedError();
    return this.#key;
  }

  static aad(collection: string, id: string): string {
    return `${collection}:${id}`;
  }

  async put(collection: string, id: string, value: unknown): Promise<void> {
    const envelope = await sealJson(this.#requireKey(), value, Vault.aad(collection, id));
    await put(await database(), 'records', { id, collection, envelope } satisfies StoredRecord);
  }

  async get(collection: string, id: string): Promise<unknown> {
    const row = await get<StoredRecord>(await database(), 'records', id);
    if (!row || row.collection !== collection) return undefined;
    return unsealJson(this.#requireKey(), row.envelope, Vault.aad(collection, id));
  }

  async list(collection: string): Promise<unknown[]> {
    const rows = await getAllByIndex<StoredRecord>(
      await database(),
      'records',
      'collection',
      collection,
    );
    const key = this.#requireKey();
    return Promise.all(
      rows.map((row) => unsealJson(key, row.envelope, Vault.aad(collection, row.id))),
    );
  }

  async delete(collection: string, id: string): Promise<void> {
    const row = await get<StoredRecord>(await database(), 'records', id);
    if (!row || row.collection !== collection) return;
    await remove(await database(), 'records', id);
  }

  /** Photographs. Same envelope, separate store so they can be purged alone. */
  async putBlob(id: string, bytes: Uint8Array, mimeType: string): Promise<void> {
    const key = this.#requireKey();
    const envelope = await seal(key, bytes, Vault.aad('blobs', id));
    const meta = await sealJson(key, { mimeType }, Vault.aad('blobmeta', id));
    await put(await database(), 'blobs', { id, collection: 'blobs', envelope, meta });
  }

  async getBlob(id: string): Promise<{ bytes: Uint8Array; mimeType: string } | undefined> {
    const row = await get<StoredRecord & { meta: Envelope }>(await database(), 'blobs', id);
    if (!row) return undefined;
    const key = this.#requireKey();
    const bytes = await unseal(key, row.envelope, Vault.aad('blobs', id));
    const meta = (await unsealJson(key, row.meta, Vault.aad('blobmeta', id))) as {
      mimeType?: unknown;
    };
    return { bytes, mimeType: typeof meta.mimeType === 'string' ? meta.mimeType : 'image/jpeg' };
  }

  async deleteBlob(id: string): Promise<void> {
    await remove(await database(), 'blobs', id);
  }

  async countBlobs(): Promise<number> {
    return (await getAll<StoredRecord>(await database(), 'blobs')).length;
  }

  /** Wipes data but keeps the vault (and its passphrase) in place. */
  async clearData(): Promise<void> {
    await clear(await database(), ['records', 'blobs']);
  }
}

/** Test seam: forget the cached connection between cases. */
export function __resetDatabaseHandleForTests(): void {
  db?.close();
  db = null;
}
