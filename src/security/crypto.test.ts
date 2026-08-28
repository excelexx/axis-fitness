import { describe, expect, it } from 'vitest';
import { randomBytes } from '../lib/random';
import {
  deriveKey,
  newKdfParams,
  seal,
  sealJson,
  timingSafeEqual,
  unseal,
  unsealJson,
} from './crypto';
import { assessPassphrase } from './passphrase';

// Lower iterations keep the suite fast; production uses KDF_ITERATIONS.
const params = newKdfParams(randomBytes(16), 100_000);
const passphrase = 'nine violet kettles orbit';

describe('vault crypto', () => {
  it('round-trips a sealed record', async () => {
    const key = await deriveKey(passphrase, params);
    const envelope = await seal(key, new TextEncoder().encode('38.4 cm'), 'measurements:m1');
    const plaintext = await unseal(key, envelope, 'measurements:m1');
    expect(new TextDecoder().decode(plaintext)).toBe('38.4 cm');
  });

  it('produces a distinct IV for every seal', async () => {
    const key = await deriveKey(passphrase, params);
    const ivs = new Set<string>();
    for (let i = 0; i < 25; i += 1) {
      const envelope = await seal(key, new Uint8Array([1, 2, 3]), 'x:1');
      ivs.add([...envelope.iv].join(','));
    }
    expect(ivs.size).toBe(25);
  });

  it('refuses a record resealed under a different id (AAD binding)', async () => {
    const key = await deriveKey(passphrase, params);
    const envelope = await sealJson(key, { calf: 38.4 }, 'scans:scan-a');
    await expect(unsealJson(key, envelope, 'scans:scan-b')).rejects.toThrow();
  });

  it('refuses a tampered ciphertext', async () => {
    const key = await deriveKey(passphrase, params);
    const envelope = await sealJson(key, { calf: 38.4 }, 'scans:scan-a');
    const tampered = { ...envelope, ciphertext: new Uint8Array(envelope.ciphertext) };
    tampered.ciphertext[0] = (tampered.ciphertext[0] ?? 0) ^ 0xff;
    await expect(unsealJson(key, tampered, 'scans:scan-a')).rejects.toThrow();
  });

  it('refuses the wrong passphrase', async () => {
    const key = await deriveKey(passphrase, params);
    const envelope = await sealJson(key, { calf: 38.4 }, 'scans:scan-a');
    const wrong = await deriveKey('nine violet kettles orbi', params);
    await expect(unsealJson(wrong, envelope, 'scans:scan-a')).rejects.toThrow();
  });

  it('derives different keys from different salts', async () => {
    const a = await deriveKey(passphrase, newKdfParams(randomBytes(16), 100_000));
    const b = await deriveKey(passphrase, newKdfParams(randomBytes(16), 100_000));
    const envelope = await sealJson(a, { v: 1 }, 'x:1');
    await expect(unsealJson(b, envelope, 'x:1')).rejects.toThrow();
  });

  it('rejects absurdly weak KDF parameters', () => {
    expect(() => newKdfParams(randomBytes(16), 1000)).toThrow();
    expect(() => newKdfParams(randomBytes(4))).toThrow();
  });

  it('compares bytes without an early exit', () => {
    expect(timingSafeEqual(new Uint8Array([1, 2, 3]), new Uint8Array([1, 2, 3]))).toBe(true);
    expect(timingSafeEqual(new Uint8Array([1, 2, 3]), new Uint8Array([1, 2, 4]))).toBe(false);
    expect(timingSafeEqual(new Uint8Array([1]), new Uint8Array([1, 2]))).toBe(false);
  });
});

describe('passphrase assessment', () => {
  it('rejects short and common passphrases', () => {
    expect(assessPassphrase('abc').acceptable).toBe(false);
    expect(assessPassphrase('password').acceptable).toBe(false);
    expect(assessPassphrase('12345678').acceptable).toBe(false);
    expect(assessPassphrase('aaaaaaaaaaaa').acceptable).toBe(false);
  });

  it('accepts a real multi-word passphrase', () => {
    const result = assessPassphrase('nine violet kettles orbit');
    expect(result.acceptable).toBe(true);
    expect(result.score).toBeGreaterThanOrEqual(3);
  });
});
