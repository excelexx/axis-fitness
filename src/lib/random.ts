/**
 * All randomness in the app comes from here. Math.random is banned by lint;
 * anything that ends up in an id, salt or nonce has to be CSPRNG output.
 */

function getCrypto(): Crypto {
  const c = globalThis.crypto;
  if (!c?.getRandomValues) {
    throw new Error('This browser has no Web Crypto. Axis cannot run safely without it.');
  }
  return c;
}

export function randomBytes(length: number): Uint8Array {
  if (!Number.isInteger(length) || length <= 0 || length > 65536) {
    throw new RangeError('randomBytes: length must be an integer in 1..65536');
  }
  return getCrypto().getRandomValues(new Uint8Array(length));
}

const ALPHABET = '0123456789abcdefghjkmnpqrstvwxyz'; // Crockford-ish: no i, l, o, u

/**
 * Unbiased random string. Rejection sampling rather than `% 32` so every symbol
 * is equally likely (the modulo version is subtly biased and shows up in
 * collision analysis).
 */
export function randomId(length = 22): string {
  if (!Number.isInteger(length) || length <= 0 || length > 128) {
    throw new RangeError('randomId: length must be an integer in 1..128');
  }
  let out = '';
  while (out.length < length) {
    for (const byte of randomBytes(Math.ceil((length - out.length) * 1.3) + 8)) {
      if (byte < 256 - (256 % ALPHABET.length)) {
        out += ALPHABET.charAt(byte % ALPHABET.length);
        if (out.length === length) break;
      }
    }
  }
  return out;
}

/** Uniform integer in [0, maxExclusive), rejection-sampled. */
export function randomInt(maxExclusive: number): number {
  if (!Number.isInteger(maxExclusive) || maxExclusive <= 0 || maxExclusive > 2 ** 32) {
    throw new RangeError('randomInt: maxExclusive must be an integer in 1..2^32');
  }
  const limit = 2 ** 32 - (2 ** 32 % maxExclusive);
  const buf = new Uint32Array(1);
  let value: number;
  do {
    getCrypto().getRandomValues(buf);
    value = buf[0] ?? 0;
  } while (value >= limit);
  return value % maxExclusive;
}

/**
 * Overwrite key-adjacent bytes before dropping the reference. JavaScript gives
 * no guarantee the engine will not have copied the buffer, so this reduces the
 * window rather than closing it — noted honestly in docs/THREAT_MODEL.md.
 */
export function wipe(bytes: Uint8Array | ArrayBuffer): void {
  const view = bytes instanceof Uint8Array ? bytes : new Uint8Array(bytes);
  getCrypto().getRandomValues(view);
  view.fill(0);
}
