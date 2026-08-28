import '@testing-library/jest-dom/vitest';
import { webcrypto } from 'node:crypto';
import 'fake-indexeddb/auto';

// jsdom ships getRandomValues but not SubtleCrypto; the vault needs the real thing.
if (!globalThis.crypto?.subtle) {
  Object.defineProperty(globalThis, 'crypto', {
    configurable: true,
    value: webcrypto,
  });
}
