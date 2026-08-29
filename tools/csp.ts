/**
 * The Content-Security-Policy for Axis, defined once and used in three places:
 *   - injected as a <meta http-equiv> into index.html (works even on dumb static hosts)
 *   - sent as a real header by the dev/preview server
 *   - emitted into dist/_headers + deploy/ configs for the CDN or reverse proxy
 *
 * The production policy is deliberately close to "nothing is allowed":
 * `default-src 'none'` means every fetch destination must be opted in explicitly,
 * and nothing here opts in a remote origin. Fonts are self-hosted for this reason.
 */

export interface CspOptions {
  /** Dev needs the concessions Vite's HMR client requires. Never used for a build. */
  readonly dev: boolean;
}

export function cspDirectives({ dev }: CspOptions): Record<string, string[]> {
  const directives: Record<string, string[]> = {
    'default-src': ["'none'"],
    'script-src': ["'self'"],
    'style-src': ["'self'"],
    'img-src': ["'self'", 'blob:', 'data:'],
    'font-src': ["'self'"],
    // 'self' plus the single model provider. The runtime guard in
    // src/security/egress.ts allows the same one origin and nothing else, so
    // the policy and the guard agree; adding a host here without adding it
    // there (or the reverse) is a bug.
    'connect-src': ["'self'", 'https://generativelanguage.googleapis.com'],
    'media-src': ["'self'", 'blob:'],
    'worker-src': ["'self'"],
    'manifest-src': ["'self'"],
    'object-src': ["'none'"],
    'base-uri': ["'none'"],
    'form-action': ["'none'"],
    'frame-ancestors': ["'none'"],
    'frame-src': ["'none'"],
    'child-src': ["'none'"],
  };

  if (dev) {
    // Vite injects the react-refresh preamble inline and opens a websocket for HMR.
    directives['script-src'] = ["'self'", "'unsafe-inline'"];
    directives['style-src'] = ["'self'", "'unsafe-inline'"];
    // Append, never replace: overwriting this dropped the model provider in
    // development, so the judge could not be reached however the app was
    // configured — while production, built from the same file, worked.
    directives['connect-src'] = [...(directives['connect-src'] ?? []), 'ws:', 'wss:'];
  } else {
    directives['require-trusted-types-for'] = ["'script'"];
    // One named policy, used for exactly one URL (the service worker). Any
    // other script-URL sink in the app throws instead of silently working.
    directives['trusted-types'] = ['axis-sw'];
    directives['upgrade-insecure-requests'] = [];
  }

  return directives;
}

export function cspHeaderValue(options: CspOptions): string {
  return Object.entries(cspDirectives(options))
    .map(([name, values]) => (values.length > 0 ? `${name} ${values.join(' ')}` : name))
    .join('; ');
}

/**
 * Headers every response should carry. These are defence-in-depth: the app is a
 * static bundle, but a misconfigured host is one of the few ways a local-only app
 * can start leaking, so we ship the config rather than describing it in a README.
 */
export function securityHeaders(options: CspOptions): Record<string, string> {
  return {
    'Content-Security-Policy': cspHeaderValue(options),
    'X-Content-Type-Options': 'nosniff',
    'X-Frame-Options': 'DENY',
    'Referrer-Policy': 'no-referrer',
    'Cross-Origin-Opener-Policy': 'same-origin',
    'Cross-Origin-Embedder-Policy': 'require-corp',
    'Cross-Origin-Resource-Policy': 'same-origin',
    'Permissions-Policy': [
      // Only features browsers actually recognise: an unknown one logs a warning
      // on every page load, which trains people to ignore the console.
      'accelerometer=()',
      'autoplay=()',
      'browsing-topics=()',
      'camera=(self)',
      'display-capture=()',
      'geolocation=()',
      'gyroscope=()',
      'interest-cohort=()',
      'magnetometer=()',
      'microphone=()',
      'midi=()',
      'payment=()',
      'usb=()',
      'xr-spatial-tracking=()',
    ].join(', '),
    ...(options.dev
      ? {}
      : { 'Strict-Transport-Security': 'max-age=63072000; includeSubDomains; preload' }),
  };
}

/**
 * `frame-ancestors` is ignored when delivered in a <meta> tag and logs a console
 * warning, so the meta copy drops it. The header copy (dev server, _headers,
 * vercel.json, nginx) keeps it, and X-Frame-Options: DENY backs it up.
 */
export function cspMetaValue(options: CspOptions): string {
  return Object.entries(cspDirectives(options))
    .filter(([name]) => name !== 'frame-ancestors')
    .map(([name, values]) => (values.length > 0 ? `${name} ${values.join(' ')}` : name))
    .join('; ');
}
