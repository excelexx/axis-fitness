/**
 * Deterministic PRNG — used ONLY to generate the reproducible sample history
 * that the demo mode loads, and to jitter non-security UI values. It is not
 * cryptographic and must never be used for ids, salts, nonces or keys; those
 * come from src/lib/random.ts.
 *
 * mulberry32: small, well-distributed, and identical across runs for a seed,
 * which is what makes the sample data reproducible in tests.
 */
export function mulberry32(seed: number): () => number {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

/** Stable 32-bit hash of a string, for turning a label into a seed. */
export function hashSeed(input: string): number {
  let h = 2166136261 >>> 0;
  for (let i = 0; i < input.length; i += 1) {
    h ^= input.charCodeAt(i);
    h = Math.imul(h, 16777619) >>> 0;
  }
  return h >>> 0;
}
