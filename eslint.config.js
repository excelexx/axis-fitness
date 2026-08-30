// @ts-check
import js from '@eslint/js';
import tseslint from 'typescript-eslint';
import react from 'eslint-plugin-react';
import reactHooks from 'eslint-plugin-react-hooks';
import reactRefresh from 'eslint-plugin-react-refresh';
import security from 'eslint-plugin-security';
import noUnsanitized from 'eslint-plugin-no-unsanitized';
import globals from 'globals';

/**
 * Lint is a security control here, not just a style gate.
 *
 * The rules below encode the three invariants the product promises:
 *   1. No code execution from data  (no eval, no innerHTML, no Trusted-Type escapes)
 *   2. No network egress            (fetch/XHR/WebSocket only inside the audited guard)
 *   3. No unaudited randomness      (crypto.getRandomValues, never Math.random)
 */
export default tseslint.config(
  { ignores: ['dist/**', 'coverage/**', 'node_modules/**', 'public/**'] },

  js.configs.recommended,
  security.configs.recommended,
  noUnsanitized.configs.recommended,

  // Type-aware linting applies to the TypeScript sources only; the config files
  // themselves are plain ESM and are not in a tsconfig project.
  ...tseslint.configs.strictTypeChecked.map((config) => ({
    ...config,
    files: ['**/*.{ts,tsx}'],
  })),
  ...tseslint.configs.stylisticTypeChecked.map((config) => ({
    ...config,
    files: ['**/*.{ts,tsx}'],
  })),

  {
    files: ['**/*.{ts,tsx}'],
    languageOptions: {
      ecmaVersion: 2023,
      globals: { ...globals.browser, ...globals.serviceworker },
      parserOptions: {
        projectService: true,
        tsconfigRootDir: import.meta.dirname,
      },
    },
    settings: { react: { version: '19.2' } },
    plugins: {
      react,
      'react-hooks': reactHooks,
      'react-refresh': reactRefresh,
    },
    rules: {
      ...react.configs.flat.recommended.rules,
      ...react.configs.flat['jsx-runtime'].rules,
      ...reactHooks.configs.recommended.rules,
      'react-refresh/only-export-components': ['warn', { allowConstantExport: true }],

      // --- code execution -------------------------------------------------
      'no-eval': 'error',
      'no-implied-eval': 'error',
      'no-new-func': 'error',
      'no-script-url': 'error',
      'react/no-danger': 'error',
      'react/jsx-no-script-url': 'error',
      'react/jsx-no-target-blank': ['error', { allowReferrer: false }],

      // --- egress ---------------------------------------------------------
      'no-restricted-globals': [
        'error',
        { name: 'fetch', message: 'Network access is forbidden. See src/security/egress.ts.' },
        {
          name: 'XMLHttpRequest',
          message: 'Network access is forbidden. See src/security/egress.ts.',
        },
        { name: 'WebSocket', message: 'Network access is forbidden. See src/security/egress.ts.' },
        {
          name: 'EventSource',
          message: 'Network access is forbidden. See src/security/egress.ts.',
        },
      ],
      'no-restricted-properties': [
        'error',
        { object: 'navigator', property: 'sendBeacon', message: 'Network access is forbidden.' },
        {
          object: 'Math',
          property: 'random',
          message: 'Use crypto.getRandomValues (src/lib/random.ts) or the seeded PRNG.',
        },
        {
          object: 'window',
          property: 'localStorage',
          message: 'Persist through the encrypted vault (src/storage) instead.',
        },
        {
          object: 'window',
          property: 'sessionStorage',
          message: 'Persist through the encrypted vault (src/storage) instead.',
        },
      ],
      'no-restricted-syntax': [
        'error',
        {
          selector: "MemberExpression[object.name='document'][property.name='cookie']",
          message: 'Cookies are never used; all state is local and encrypted.',
        },
        {
          selector: "CallExpression[callee.object.name='document'][callee.property.name='write']",
          message: 'document.write is forbidden.',
        },
      ],

      // --- type safety ----------------------------------------------------
      '@typescript-eslint/no-unnecessary-condition': 'off',
      '@typescript-eslint/restrict-template-expressions': [
        'error',
        { allowNumber: true, allowBoolean: false, allowNullish: false },
      ],
      '@typescript-eslint/consistent-type-imports': ['error', { fixStyle: 'inline-type-imports' }],
      '@typescript-eslint/no-unused-vars': [
        'error',
        { argsIgnorePattern: '^_', varsIgnorePattern: '^_' },
      ],
      '@typescript-eslint/explicit-module-boundary-types': 'off',
      'security/detect-object-injection': 'off', // too noisy on typed index access
      'security/detect-non-literal-fs-filename': 'off',
      eqeqeq: ['error', 'always', { null: 'ignore' }],
      'no-console': ['error', { allow: ['warn', 'error'] }],
    },
  },

  // The single audited place where network primitives may be named.
  {
    files: ['src/security/egress.ts', 'src/sw.ts'],
    rules: { 'no-restricted-globals': 'off', 'no-restricted-properties': 'off' },
  },

  // The seeded PRNG documents exactly why it is not crypto-grade.
  {
    files: ['src/lib/prng.ts'],
    rules: { 'no-restricted-properties': 'off' },
  },

  // Context providers necessarily export their hooks and constants alongside the
  // component. Fast refresh degrades to a full reload for these files; that is a
  // fair trade for not splitting every provider across two modules.
  {
    files: ['src/state/**/*.tsx'],
    rules: { 'react-refresh/only-export-components': 'off' },
  },

  // Pixel loops. Indexed iteration over typed arrays is the idiom in the image
  // code and avoids an iterator allocation per pixel in the hottest paths. The
  // face pipeline and the model's matrix code are the same idiom over the same
  // kind of buffer.
  {
    files: ['src/analysis/**/*.ts', 'src/face/**/*.ts'],
    rules: { '@typescript-eslint/prefer-for-of': 'off' },
  },

  // Tests get a little more latitude.
  {
    files: ['**/*.test.{ts,tsx}', 'src/test/**/*.{ts,tsx}'],
    languageOptions: { globals: { ...globals.browser, ...globals.node } },
    rules: {
      '@typescript-eslint/no-non-null-assertion': 'off',
      '@typescript-eslint/no-unsafe-assignment': 'off',
      '@typescript-eslint/no-unsafe-member-access': 'off',
      '@typescript-eslint/no-unsafe-call': 'off',
      'no-restricted-globals': 'off',
      'no-restricted-properties': 'off',
    },
  },

  // Build tooling runs in Node.
  {
    files: ['vite.config.ts', 'vitest.config.ts', 'tools/**/*.{ts,mjs}', 'eslint.config.js'],
    languageOptions: { globals: globals.node },
    rules: {
      'no-restricted-globals': 'off',
      'no-restricted-properties': 'off',
      'no-console': 'off',
      '@typescript-eslint/no-unsafe-assignment': 'off',
      // Build tooling walks its own output directory by design.
      'security/detect-non-literal-fs-filename': 'off',
    },
  },
);
