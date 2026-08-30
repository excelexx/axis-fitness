import { describe, expect, it } from 'vitest';
import { cspDirectives, cspHeaderValue, cspMetaValue, securityHeaders } from './csp';

const PROVIDER = 'https://generativelanguage.googleapis.com';
const AUTH_ORIGIN = 'https://axis-example.firebaseapp.com';
const AUTH_APIS = ['https://identitytoolkit.googleapis.com', 'https://securetoken.googleapis.com'];

describe('connect-src', () => {
  it('allows the model provider in production', () => {
    expect(cspDirectives({ dev: false })['connect-src']).toContain(PROVIDER);
  });

  it('allows the model provider in development too', () => {
    // Regression. The dev branch used to REPLACE connect-src with
    // ["'self'", 'ws:', 'wss:'] to make HMR work, silently dropping the
    // provider. The judge then failed with "could not reach" in dev however
    // the app was configured, while production — built from this same file —
    // worked. Only running it caught that.
    expect(cspDirectives({ dev: true })['connect-src']).toContain(PROVIDER);
  });

  it('still gives HMR its websocket in development', () => {
    const connect = cspDirectives({ dev: true })['connect-src'] ?? [];
    expect(connect).toContain('ws:');
    expect(connect).toContain('wss:');
  });

  it('does not leak the HMR websocket into production', () => {
    const connect = cspDirectives({ dev: false })['connect-src'] ?? [];
    expect(connect).not.toContain('ws:');
    expect(connect).not.toContain('wss:');
  });

  it('opts in only the model origin when authentication is unconfigured', () => {
    for (const dev of [true, false]) {
      const remote = (cspDirectives({ dev })['connect-src'] ?? []).filter((v) =>
        v.startsWith('http'),
      );
      expect(remote).toEqual([PROVIDER]);
    }
  });

  it('adds only the exact Firebase auth transports in configured builds', () => {
    const directives = cspDirectives({ dev: false, firebaseAuthOrigin: AUTH_ORIGIN });
    expect(directives['connect-src']).toEqual(["'self'", PROVIDER, ...AUTH_APIS, AUTH_ORIGIN]);
    expect(directives['script-src']).toEqual(["'self'", 'https://apis.google.com']);
    expect(directives['frame-src']).toEqual([AUTH_ORIGIN]);
    expect(directives['child-src']).toEqual([AUTH_ORIGIN]);
    expect(directives['trusted-types']).toEqual(['axis-sw', 'default']);
  });

  it('keeps the Firebase popup bootstrap available in configured development', () => {
    expect(cspDirectives({ dev: true, firebaseAuthOrigin: AUTH_ORIGIN })['script-src']).toEqual([
      "'self'",
      "'unsafe-inline'",
      'https://apis.google.com',
    ]);
  });
});

describe('policy shape', () => {
  it('denies everything by default', () => {
    expect(cspDirectives({ dev: false })['default-src']).toEqual(["'none'"]);
  });

  it('keeps Trusted Types in production only', () => {
    expect(cspDirectives({ dev: false })['require-trusted-types-for']).toEqual(["'script'"]);
    expect(cspDirectives({ dev: true })['require-trusted-types-for']).toBeUndefined();
  });

  it('drops frame-ancestors from the meta copy, which ignores it', () => {
    expect(cspHeaderValue({ dev: false })).toContain('frame-ancestors');
    expect(cspMetaValue({ dev: false })).not.toContain('frame-ancestors');
  });

  it('keeps popup opener access only for configured authentication', () => {
    expect(securityHeaders({ dev: false })['Cross-Origin-Opener-Policy']).toBe('same-origin');
    expect(
      securityHeaders({ dev: false, firebaseAuthOrigin: AUTH_ORIGIN })[
        'Cross-Origin-Opener-Policy'
      ],
    ).toBe('same-origin-allow-popups');
    expect(
      securityHeaders({ dev: false, firebaseAuthOrigin: AUTH_ORIGIN })[
        'Cross-Origin-Embedder-Policy'
      ],
    ).toBeUndefined();
  });
});
