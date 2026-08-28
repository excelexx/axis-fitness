/**
 * A tiny validator combinator library.
 *
 * Everything that comes out of the vault, off the clipboard or out of an
 * imported file is `unknown` until it has been through one of these. Decrypting
 * a record proves it was written by this app with this key; it does not prove
 * the shape is still what today's code expects (an older version, a corrupted
 * write, a tampered import). Parsing rather than trusting is what keeps a bad
 * record from becoming a NaN that quietly poisons a chart.
 */

export class ValidationError extends Error {
  constructor(
    public readonly path: string,
    message: string,
  ) {
    super(`${path}: ${message}`);
    this.name = 'ValidationError';
  }
}

export type Validator<T> = (value: unknown, path?: string) => T;

/**
 * Control characters have no business in stored text and are the usual vehicle
 * for CSV and terminal injection tricks, so they are refused at the door.
 */
// eslint-disable-next-line no-control-regex -- matching control characters is the point
const CONTROL_CHARS = /[\u0000-\u001F\u007F]/u;

// eslint-disable-next-line no-control-regex -- matching control characters is the point
const CONTROL_CHARS_GLOBAL = /[\u0000-\u001F\u007F]/gu;

/** Replaces control characters with spaces — used when sanitising typed input. */
export function stripControlCharacters(value: string): string {
  return value.replace(CONTROL_CHARS_GLOBAL, ' ');
}

export function string(
  options: { min?: number; max?: number; pattern?: RegExp } = {},
): Validator<string> {
  return (value, path = '$') => {
    if (typeof value !== 'string') throw new ValidationError(path, 'expected a string');
    if (CONTROL_CHARS.test(value)) throw new ValidationError(path, 'contains control characters');
    if (options.min !== undefined && value.length < options.min) {
      throw new ValidationError(path, `must be at least ${options.min} characters`);
    }
    if (options.max !== undefined && value.length > options.max) {
      throw new ValidationError(path, `must be at most ${options.max} characters`);
    }
    if (options.pattern && !options.pattern.test(value)) {
      throw new ValidationError(path, 'has an unexpected format');
    }
    return value;
  };
}

/** Same as `string`, but tolerates newlines — for the one multi-line field. */
export function text(options: { max?: number } = {}): Validator<string> {
  return (value, path = '$') => {
    if (typeof value !== 'string') throw new ValidationError(path, 'expected a string');
    if (CONTROL_CHARS.test(value.replace(/\n/gu, ' '))) {
      throw new ValidationError(path, 'contains control characters');
    }
    if (options.max !== undefined && value.length > options.max) {
      throw new ValidationError(path, `must be at most ${options.max} characters`);
    }
    return value;
  };
}

export function number(
  options: { min?: number; max?: number; int?: boolean } = {},
): Validator<number> {
  return (value, path = '$') => {
    if (typeof value !== 'number' || !Number.isFinite(value)) {
      throw new ValidationError(path, 'expected a finite number');
    }
    if (options.int && !Number.isInteger(value)) {
      throw new ValidationError(path, 'expected an integer');
    }
    if (options.min !== undefined && value < options.min) {
      throw new ValidationError(path, `must be >= ${options.min}`);
    }
    if (options.max !== undefined && value > options.max) {
      throw new ValidationError(path, `must be <= ${options.max}`);
    }
    return value;
  };
}

export function boolean(): Validator<boolean> {
  return (value, path = '$') => {
    if (typeof value !== 'boolean') throw new ValidationError(path, 'expected a boolean');
    return value;
  };
}

export function literalUnion<const T extends readonly string[]>(allowed: T): Validator<T[number]> {
  return (value, path = '$') => {
    if (typeof value !== 'string' || !allowed.includes(value)) {
      throw new ValidationError(path, `expected one of ${allowed.join(', ')}`);
    }
    return value as T[number];
  };
}

export function array<T>(item: Validator<T>, options: { max?: number } = {}): Validator<T[]> {
  return (value, path = '$') => {
    if (!Array.isArray(value)) throw new ValidationError(path, 'expected an array');
    const max = options.max ?? 100_000;
    if (value.length > max) throw new ValidationError(path, `must hold at most ${max} items`);
    return value.map((entry, index) => item(entry, `${path}[${index}]`));
  };
}

export function optional<T>(inner: Validator<T>): Validator<T | undefined> {
  return (value, path = '$') =>
    value === undefined || value === null ? undefined : inner(value, path);
}

export function withDefault<T>(inner: Validator<T>, fallback: T): Validator<T> {
  return (value, path = '$') =>
    value === undefined || value === null ? fallback : inner(value, path);
}

export type ShapeOf<S> = { [K in keyof S]: S[K] extends Validator<infer T> ? T : never };

export function object<S extends Record<string, Validator<unknown>>>(
  shape: S,
): Validator<ShapeOf<S>> {
  return (value, path = '$') => {
    if (typeof value !== 'object' || value === null || Array.isArray(value)) {
      throw new ValidationError(path, 'expected an object');
    }
    const source = value as Record<string, unknown>;
    const out: Record<string, unknown> = {};
    for (const [key, validator] of Object.entries(shape)) {
      out[key] = validator(source[key], `${path}.${key}`);
    }
    return out as ShapeOf<S>;
  };
}

/** A map keyed by a known set of ids, every value optional. */
export function partialRecord<K extends string, T>(
  keys: readonly K[],
  item: Validator<T>,
): Validator<Partial<Record<K, T>>> {
  return (value, path = '$') => {
    if (typeof value !== 'object' || value === null || Array.isArray(value)) {
      throw new ValidationError(path, 'expected an object');
    }
    const source = value as Record<string, unknown>;
    const out: Partial<Record<K, T>> = {};
    for (const key of keys) {
      const entry = source[key];
      if (entry !== undefined && entry !== null) out[key] = item(entry, `${path}.${key}`);
    }
    return out;
  };
}

/** Validates without throwing — for places that should skip a bad row, not die. */
export function safeParse<T>(validator: Validator<T>, value: unknown): T | undefined {
  try {
    return validator(value);
  } catch (error) {
    if (error instanceof ValidationError) {
      console.warn('[axis] discarded a malformed record:', error.message);
      return undefined;
    }
    throw error;
  }
}
