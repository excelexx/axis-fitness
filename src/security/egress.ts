/**
 * Egress guard.
 *
 * Axis sends a check-in photograph to one model provider and nothing else
 * anywhere. A promise in a README is not a control, so this module makes it
 * structural: at startup it replaces every network primitive on the global
 * object with a wrapper that refuses every destination except the model API
 * and the small Firebase Authentication surface used for sign-in.
 *
 * Same-origin requests are allowed because the app itself is served from the
 * origin (module loading, the service worker, the dev server's HMR socket).
 * Anything else throws an EgressBlockedError, which is loud, testable and
 * impossible to silently ignore.
 *
 * This is the one module where the network globals may be named at all; ESLint
 * bans them everywhere else.
 */

export class EgressBlockedError extends Error {
  public readonly destination: string;

  constructor(destination: string) {
    super(
      `Axis blocked a request to ${destination}. That destination is not approved for this app.`,
    );
    this.name = 'EgressBlockedError';
    this.destination = destination;
  }
}

let blockedCount = 0;
const installedScopes = new WeakSet();

/** How many cross-origin attempts have been refused. Surfaced in Settings. */
export function blockedRequestCount(): number {
  return blockedCount;
}

/** Exported for tests. */
export function resetBlockedCount(): void {
  blockedCount = 0;
}

function isSameOrigin(target: string | URL, scope: typeof globalThis): boolean {
  try {
    const base = scope.location?.href;
    // No origin to compare against means no way to prove a destination is
    // local, so the guard fails closed rather than guessing.
    if (base === undefined) return false;
    const url = new URL(String(target), base);
    if (url.protocol === 'blob:' || url.protocol === 'data:') return true;
    return url.origin === new URL(base).origin;
  } catch {
    return false;
  }
}

/**
 * The destinations the app is allowed to reach.
 *
 * Axis used to promise that nothing left the device at all. It now sends the
 * photograph you are checking in to a model provider, because judging visible
 * change is the product and no on-device model can do it. That is a real
 * change to what this app is, so the exception is written down here as a
 * single named origin rather than by weakening the guard:
 *
 *   - Gemini remains fetch-only;
 *   - Firebase Auth may use fetch or XHR for its two API origins and the
 *     configured redirect origin;
 *   - WebSocket, EventSource and sendBeacon stay refused outright;
 *   - every other origin is still refused, and still counted.
 *
 * Authentication hosts are identity transport only. Scan data is never sent
 * to Firebase.
 */
export const MODEL_ORIGIN = 'https://generativelanguage.googleapis.com';
export const FIREBASE_AUTH_API_ORIGINS = [
  'https://identitytoolkit.googleapis.com',
  'https://securetoken.googleapis.com',
] as const;

function configuredFirebaseAuthOrigin(): string | null {
  const environment = import.meta.env as unknown as Record<string, unknown>;
  const raw = environment.VITE_FIREBASE_AUTH_DOMAIN;
  const domain = typeof raw === 'string' ? raw.trim() : '';
  if (!domain || domain.includes('/') || domain.includes(':')) return null;
  try {
    const url = new URL(`https://${domain}`);
    return url.hostname === domain ? url.origin : null;
  } catch {
    return null;
  }
}

function fetchOrigins(): readonly string[] {
  const authOrigin = configuredFirebaseAuthOrigin();
  return [MODEL_ORIGIN, ...(authOrigin ? [...FIREBASE_AUTH_API_ORIGINS, authOrigin] : [])];
}

function xhrOrigins(): readonly string[] {
  const authOrigin = configuredFirebaseAuthOrigin();
  return authOrigin ? [...FIREBASE_AUTH_API_ORIGINS, authOrigin] : [];
}

function isAllowedDestination(
  target: string | URL,
  scope: typeof globalThis,
  origins: readonly string[],
): boolean {
  if (isSameOrigin(target, scope)) return true;
  try {
    const base = scope.location?.href;
    const url = base === undefined ? new URL(String(target)) : new URL(String(target), base);
    return origins.includes(url.origin);
  } catch {
    return false;
  }
}

function refuse(target: string | URL): never {
  blockedCount += 1;
  const message = String(target).slice(0, 200);
  console.error('[axis] egress blocked:', message);
  throw new EgressBlockedError(message);
}

function urlOf(input: unknown): string {
  if (typeof input === 'string') return input;
  if (input instanceof URL) return input.href;
  if (typeof input === 'object' && input !== null && 'url' in input) {
    return String((input as { url: unknown }).url);
  }
  return String(input);
}

/**
 * Installs the guard. Idempotent, and safe to call before React mounts —
 * main.tsx calls it as its very first statement.
 */
export function installEgressGuard(scope: typeof globalThis = globalThis): void {
  if (installedScopes.has(scope)) return;
  installedScopes.add(scope);

  const realFetch = scope.fetch?.bind(scope);
  if (realFetch) {
    scope.fetch = ((input: RequestInfo | URL, init?: RequestInit) => {
      const target = urlOf(input);
      if (!isAllowedDestination(target, scope, fetchOrigins())) refuse(target);
      return realFetch(input, init);
    }) as typeof fetch;
  }

  const RealXhr = scope.XMLHttpRequest;
  if (RealXhr) {
    // eslint-disable-next-line @typescript-eslint/unbound-method -- re-applied with the original `this` below
    const open = RealXhr.prototype.open;
    function patchedOpen(
      this: XMLHttpRequest,
      method: string,
      url: string | URL,
      isAsync = true,
      username?: string | null,
      password?: string | null,
    ): void {
      const target = urlOf(url);
      if (!isAllowedDestination(target, scope, xhrOrigins())) refuse(target);
      open.call(this, method, url, isAsync, username, password);
    }
    RealXhr.prototype.open = patchedOpen as XMLHttpRequest['open'];
  }

  const RealWebSocket = scope.WebSocket;
  if (RealWebSocket) {
    scope.WebSocket = new Proxy(RealWebSocket, {
      construct(target, args: [string | URL, (string | string[])?]) {
        if (!isSameOrigin(args[0], scope)) refuse(args[0]);
        return Reflect.construct(target, args);
      },
    });
  }

  const RealEventSource = scope.EventSource;
  if (RealEventSource) {
    scope.EventSource = new Proxy(RealEventSource, {
      construct(target, args: [string | URL, EventSourceInit?]) {
        if (!isSameOrigin(args[0], scope)) refuse(args[0]);
        return Reflect.construct(target, args);
      },
    });
  }

  if (scope.navigator && 'sendBeacon' in scope.navigator) {
    Object.defineProperty(scope.navigator, 'sendBeacon', {
      configurable: true,
      value: (url: string | URL) => {
        blockedCount += 1;
        console.error('[axis] egress blocked (sendBeacon):', String(url).slice(0, 200));
        return false;
      },
    });
  }
}
