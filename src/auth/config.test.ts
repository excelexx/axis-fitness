import { describe, expect, it } from 'vitest';
import { firebaseAuthOrigin, readFirebaseConfig } from './config';

const configured = {
  VITE_FIREBASE_API_KEY: 'public-firebase-key',
  VITE_FIREBASE_AUTH_DOMAIN: 'axis-example.firebaseapp.com',
  VITE_FIREBASE_PROJECT_ID: 'axis-example',
  VITE_FIREBASE_APP_ID: '1:123:web:abc',
};

describe('Firebase configuration', () => {
  it('returns the public browser configuration when every field is present', () => {
    expect(readFirebaseConfig(configured)).toEqual({
      config: {
        apiKey: 'public-firebase-key',
        authDomain: 'axis-example.firebaseapp.com',
        projectId: 'axis-example',
        appId: '1:123:web:abc',
      },
      error: null,
    });
  });

  it('names missing configuration instead of attempting auth', () => {
    const result = readFirebaseConfig({});
    expect(result.config).toBeNull();
    expect(result.error).toContain('VITE_FIREBASE_API_KEY');
    expect(result.error).toContain('VITE_FIREBASE_AUTH_DOMAIN');
  });

  it('accepts only a bare HTTPS hostname for the auth redirect origin', () => {
    expect(firebaseAuthOrigin('axis-example.firebaseapp.com')).toBe(
      'https://axis-example.firebaseapp.com',
    );
    expect(() => firebaseAuthOrigin('http://axis-example.firebaseapp.com')).toThrow();
    expect(() => firebaseAuthOrigin('axis-example.firebaseapp.com/path')).toThrow();
  });
});
