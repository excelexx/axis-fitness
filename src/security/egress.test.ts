import { beforeEach, describe, expect, it, vi } from 'vitest';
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
