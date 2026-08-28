/**
 * The cryptographic core: a passphrase becomes an AES-GCM key, and every record
 * the app persists is sealed with it before it touches IndexedDB.
 *
 * Choices, and why:
 *   - PBKDF2-HMAC-SHA-256 at 600 000 iterations. Argon2id would be stronger but
 *     needs WebAssembly the CSP would have to allow; 600 000 is the OWASP 2023
 *     figure for PBKDF2-SHA-256 and costs ~0.4 s on a phone, which is the right
 *     trade for an app that unlocks once per session.
 *   - AES-256-GCM with a fresh 96-bit IV per seal. Never a static IV: GCM
 *     catastrophically leaks the key stream if an IV repeats under one key.
 *   - Additional authenticated data binds each ciphertext to the store and id it
 *     lives under, so an attacker with write access to IndexedDB cannot move a
 *     valid ciphertext from one record to another and have it decrypt.
 *   - The derived key is non-extractable, so even same-origin script cannot read
 *     the raw bytes back out of the CryptoKey.
 */

export const KDF_ITERATIONS = 600_000;
export const SALT_BYTES = 16;
export const IV_BYTES = 12;
const ENVELOPE_VERSION = 1;

export interface KdfParams {
  readonly version: 1;
  readonly algorithm: 'PBKDF2-SHA-256';
  readonly iterations: number;
  readonly salt: Uint8Array;
}

export interface Envelope {
  readonly version: 1;
  readonly iv: Uint8Array;
  readonly ciphertext: Uint8Array;
}

const encoder = new TextEncoder();
const decoder = new TextDecoder();

function subtle(): SubtleCrypto {
  const s = globalThis.crypto?.subtle;
  if (!s) {
    throw new Error(
      'Web Crypto is unavailable. Axis must be served over HTTPS (or localhost) to run.',
    );
  }
  return s;
}

export function newKdfParams(salt: Uint8Array, iterations = KDF_ITERATIONS): KdfParams {
  if (salt.length < SALT_BYTES) throw new Error('KDF salt too short');
  if (!Number.isInteger(iterations) || iterations < 100_000) {
    throw new Error('KDF iteration count too low');
  }
  return { version: 1, algorithm: 'PBKDF2-SHA-256', iterations, salt };
}

/** Stretches a passphrase into a non-extractable AES-256-GCM key. */
export async function deriveKey(passphrase: string, params: KdfParams): Promise<CryptoKey> {
  if (params.algorithm !== 'PBKDF2-SHA-256') {
    throw new Error(`Unsupported KDF: ${String(params.algorithm)}`);
  }
  const material = await subtle().importKey(
    'raw',
    encoder.encode(passphrase.normalize('NFKC')),
    'PBKDF2',
    false,
    ['deriveKey'],
  );
  return subtle().deriveKey(
    {
      name: 'PBKDF2',
      salt: params.salt as unknown as BufferSource,
      iterations: params.iterations,
      hash: 'SHA-256',
    },
    material,
    { name: 'AES-GCM', length: 256 },
    false, // non-extractable
    ['encrypt', 'decrypt'],
  );
}

export async function seal(key: CryptoKey, plaintext: Uint8Array, aad: string): Promise<Envelope> {
  const iv = globalThis.crypto.getRandomValues(new Uint8Array(IV_BYTES));
  const ciphertext = await subtle().encrypt(
    {
      name: 'AES-GCM',
      iv: iv as unknown as BufferSource,
      additionalData: encoder.encode(aad) as unknown as BufferSource,
      tagLength: 128,
    },
    key,
    plaintext as unknown as BufferSource,
  );
  return { version: ENVELOPE_VERSION, iv, ciphertext: new Uint8Array(ciphertext) };
}

/** Throws if the ciphertext was tampered with, or the AAD/key does not match. */
export async function unseal(key: CryptoKey, envelope: Envelope, aad: string): Promise<Uint8Array> {
  if (envelope.version !== ENVELOPE_VERSION) {
    throw new Error(`Unsupported envelope version: ${String(envelope.version)}`);
  }
  if (envelope.iv.length !== IV_BYTES) throw new Error('Malformed envelope: bad IV length');
  const plaintext = await subtle().decrypt(
    {
      name: 'AES-GCM',
      iv: envelope.iv as unknown as BufferSource,
      additionalData: encoder.encode(aad) as unknown as BufferSource,
      tagLength: 128,
    },
    key,
    envelope.ciphertext as unknown as BufferSource,
  );
  return new Uint8Array(plaintext);
}

export async function sealJson(key: CryptoKey, value: unknown, aad: string): Promise<Envelope> {
  return seal(key, encoder.encode(JSON.stringify(value)), aad);
}

export async function unsealJson(
  key: CryptoKey,
  envelope: Envelope,
  aad: string,
): Promise<unknown> {
  const bytes = await unseal(key, envelope, aad);
  return JSON.parse(decoder.decode(bytes)) as unknown;
}

/** Length-independent-ish equality for short secrets; avoids early-exit timing. */
export function timingSafeEqual(a: Uint8Array, b: Uint8Array): boolean {
  let diff = a.length ^ b.length;
  const max = Math.max(a.length, b.length);
  for (let i = 0; i < max; i += 1) {
    diff |= (a[i] ?? 0) ^ (b[i] ?? 0);
  }
  return diff === 0;
}
