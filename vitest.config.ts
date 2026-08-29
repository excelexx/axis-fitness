import { defineConfig } from 'vitest/config';
import react from '@vitejs/plugin-react';

export default defineConfig({
  plugins: [react()],
  test: {
    globals: true,
    environment: 'jsdom',
    // tools/ ships real behaviour (the CSP the server sends), so its tests
    // belong in the same run as src.
    include: ['src/**/*.test.{ts,tsx}', 'tools/**/*.test.ts'],
    setupFiles: ['./src/test/setup.ts'],
    css: true,
    restoreMocks: true,
    // The image-analysis suites walk real pixel buffers, and v8 coverage
    // instrumentation slows those loops by an order of magnitude.
    testTimeout: 30_000,
    hookTimeout: 30_000,
    coverage: {
      provider: 'v8',
      reporter: ['text', 'lcov'],
      include: ['src/**/*.{ts,tsx}'],
      exclude: ['src/**/*.test.{ts,tsx}', 'src/test/**', 'src/main.tsx', 'src/**/*.d.ts'],
      thresholds: { statements: 70, branches: 75, functions: 70, lines: 70 },
    },
  },
});
