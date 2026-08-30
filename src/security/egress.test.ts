import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import {
  EgressBlockedError,
  blockedRequestCount,
  installEgressGuard,
  resetBlockedCount,
} from './egress';

describe('egress guard', () => {
  beforeEach(() => {
    resetBlockedCount();
    vi.spyOn(console, 'error').mockImplementation(() => undefined);
  });

  afterEach(() => {
    vi.unstubAllEnvs();
  });

  it('refuses cross-origin fetch', () => {
    const scope = {
      location: { href: 'https://axis.local/app' },
      fetch: vi.fn(),
    } as unknown as typeof globalThis;
    // Installation is tracked per scope, so each test gets its own guarded scope.
    installEgressGuard(scope);
    expect(() => scope.fetch('https://telemetry.example.com/collect')).toThrow(EgressBlockedError);
    expect(blockedRequestCount()).toBe(1);
  });

  it('allows same-origin fetch through to the real implementation', async () => {
    const realFetch = vi.fn().mockResolvedValue(new Response('ok'));
    const scope = {
      location: { href: 'https://axis.local/app' },
      fetch: realFetch,
    } as unknown as typeof globalThis;
    installEgressGuard(scope);
    await scope.fetch('/manifest.webmanifest');
    expect(realFetch).toHaveBeenCalledOnce();
    expect(blockedRequestCount()).toBe(0);
  });

  it('allows fetch to the one model provider, and nothing else cross-origin', async () => {
    const realFetch = vi.fn().mockResolvedValue(new Response('ok'));
    const scope = {
      location: { href: 'https://axis.local/app' },
      fetch: realFetch,
    } as unknown as typeof globalThis;
    installEgressGuard(scope);

    await scope.fetch('https://generativelanguage.googleapis.com/v1beta/models/x:generateContent');
    expect(realFetch).toHaveBeenCalledOnce();
    expect(blockedRequestCount()).toBe(0);

    // A lookalike host must not inherit the exception.
    expect(() => scope.fetch('https://generativelanguage.googleapis.com.evil.test/x')).toThrow(
      EgressBlockedError,
    );
    expect(() => scope.fetch('https://storage.googleapis.com/x')).toThrow(EgressBlockedError);
    expect(blockedRequestCount()).toBe(2);
  });

  it('allows only Firebase Auth transport when the exact project is configured', async () => {
    vi.stubEnv('VITE_FIREBASE_AUTH_DOMAIN', 'axis-example.firebaseapp.com');
    const realFetch = vi.fn().mockResolvedValue(new Response('ok'));
    const scope = {
      location: { href: 'https://axis.local/app' },
      fetch: realFetch,
    } as unknown as typeof globalThis;
    installEgressGuard(scope);

    await scope.fetch('https://identitytoolkit.googleapis.com/v1/accounts:lookup');
    await scope.fetch('https://securetoken.googleapis.com/v1/token');
    await scope.fetch('https://axis-example.firebaseapp.com/__/auth/iframe');
    expect(realFetch).toHaveBeenCalledTimes(3);

    expect(() => scope.fetch('https://other-project.firebaseapp.com/__/auth/iframe')).toThrow(
      EgressBlockedError,
    );
  });

  it('keeps the model provider blocked in XHR', () => {
    const scope = {
      location: { href: 'https://axis.local/app' },
      XMLHttpRequest: class {
        open(): void {
          /* replaced by the guard */
        }
      },
    } as unknown as typeof globalThis;
    installEgressGuard(scope);
    const request = new scope.XMLHttpRequest();
    expect(() => {
      request.open('POST', 'https://generativelanguage.googleapis.com/v1beta/models/x');
    }).toThrow(EgressBlockedError);
  });

  it('allows Firebase Auth transport through XHR when configured', () => {
    vi.stubEnv('VITE_FIREBASE_AUTH_DOMAIN', 'axis-example.firebaseapp.com');
    const open = vi.fn();
    const scope = {
      location: { href: 'https://axis.local/app' },
      XMLHttpRequest: class {
        open(...args: unknown[]): void {
          open(...args);
        }
      },
    } as unknown as typeof globalThis;
    installEgressGuard(scope);
    const request = new scope.XMLHttpRequest();
    request.open('POST', 'https://identitytoolkit.googleapis.com/v1/accounts:lookup');
    expect(open).toHaveBeenCalledOnce();
  });

  it('neutralises sendBeacon', () => {
    const scope = {
      location: { href: 'https://axis.local/app' },
      navigator: { sendBeacon: () => true },
    } as unknown as typeof globalThis;
    installEgressGuard(scope);
    expect(scope.navigator.sendBeacon('https://ads.example.com/px')).toBe(false);
    expect(blockedRequestCount()).toBe(1);
  });
});

describe('failing closed', () => {
  it('refuses everything when there is no location to compare against', () => {
    const scope = { fetch: vi.fn() } as unknown as typeof globalThis;
    installEgressGuard(scope);
    expect(() => scope.fetch('/manifest.webmanifest')).toThrow(EgressBlockedError);
  });
});
