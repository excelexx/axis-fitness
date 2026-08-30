import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { describe, expect, it } from 'vitest';

const workerPath = resolve(process.cwd(), 'public/sw.js');

describe('service-worker authentication boundary', () => {
  it('routes same-origin Firebase auth helpers to the network before shell caching', () => {
    const source = readFileSync(workerPath, 'utf8');
    const authBypass = source.indexOf("url.pathname.startsWith('/__/auth/')");
    const shellLookup = source.indexOf('caches.match(request)');

    expect(authBypass).toBeGreaterThan(-1);
    expect(shellLookup).toBeGreaterThan(authBypass);
    expect(source.slice(authBypass, shellLookup)).toContain('event.respondWith(fetch(request))');
  });

  it('prepares a build-time shell list and limits HTML fallback to navigations', () => {
    const source = readFileSync(workerPath, 'utf8');
    expect(source).toContain('/* __AXIS_SHELL_ASSETS__ */ []');
    expect(source).toContain("request.mode !== 'navigate'");
    expect(source.indexOf("request.mode !== 'navigate'")).toBeLessThan(
      source.indexOf("'/index.html'"),
    );
  });
});
