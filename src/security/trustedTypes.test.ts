import { afterEach, describe, expect, it, vi } from 'vitest';
import { installFirebaseTrustedTypesPolicy } from './trustedTypes';

describe('Firebase Trusted Types policy', () => {
  afterEach(() => {
    vi.unstubAllEnvs();
  });

  it('is not installed when Firebase is unconfigured', () => {
    vi.stubEnv('VITE_FIREBASE_API_KEY', '');
    vi.stubEnv('VITE_FIREBASE_AUTH_DOMAIN', '');
    vi.stubEnv('VITE_FIREBASE_PROJECT_ID', '');
    vi.stubEnv('VITE_FIREBASE_APP_ID', '');
    const createPolicy = vi.fn();
    const scope = {
      location: { href: 'https://axis.local/' },
      trustedTypes: { createPolicy },
    } as unknown as Window;
    installFirebaseTrustedTypesPolicy(scope);
    expect(createPolicy).not.toHaveBeenCalled();
  });

  it('allows only the gapi script origin when Firebase is configured', () => {
    vi.stubEnv('VITE_FIREBASE_API_KEY', 'public-key');
    vi.stubEnv('VITE_FIREBASE_AUTH_DOMAIN', 'axis-example.firebaseapp.com');
    vi.stubEnv('VITE_FIREBASE_PROJECT_ID', 'axis-example');
    vi.stubEnv('VITE_FIREBASE_APP_ID', '1:123:web:abc');
    const createPolicy = vi.fn(
      (_name: string, rules: { createScriptURL(value: string): string }) => ({
        createScriptURL: (value: string) => rules.createScriptURL(value),
      }),
    );
    const scope = {
      location: { href: 'https://axis.local/' },
      trustedTypes: { createPolicy },
    } as unknown as Window;

    installFirebaseTrustedTypesPolicy(scope);

    expect(createPolicy).toHaveBeenCalledOnce();
    const rules = createPolicy.mock.calls[0]?.[1];
    expect(rules?.createScriptURL('https://apis.google.com/js/api.js')).toBe(
      'https://apis.google.com/js/api.js',
    );
    expect(() => rules?.createScriptURL('https://evil.example/script.js')).toThrow();
  });
});
