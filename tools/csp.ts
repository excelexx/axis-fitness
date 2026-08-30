/**
 * The Content-Security-Policy for Axis, defined once and used in three places:
 *   - injected as a <meta http-equiv> into index.html (works even on dumb static hosts)
 *   - sent as a real header by the dev/preview server
 *   - emitted into dist/_headers + deploy/ configs for the CDN or reverse proxy
 *
 * The production policy is deliberately close to "nothing is allowed":
 * `default-src 'none'` means every destination must be opted in explicitly.
 * Configured builds add only the exact Firebase auth origins, while the model
 * endpoint remains the app's sole scan-related remote destination.
 */

export interface CspOptions {
  /** Dev needs the concessions Vite's HMR client requires. Never used for a build. */
  readonly dev: boolean;
  /** Exact Firebase redirect/helper origin, present only in configured builds. */
  readonly firebaseAuthOrigin?: string;
}

const MODEL_ORIGIN = 'https://generativelanguage.googleapis.com';
const FIREBASE_AUTH_API_ORIGINS = [
  'https://identitytoolkit.googleapis.com',
  'https://securetoken.googleapis.com',
] as const;
const FIREBASE_SCRIPT_ORIGIN = 'https://apis.google.com';

export function cspDirectives({ dev, firebaseAuthOrigin }: CspOptions): Record<string, string[]> {
  const authConnect = firebaseAuthOrigin ? [...FIREBASE_AUTH_API_ORIGINS, firebaseAuthOrigin] : [];
  const directives: Record<string, string[]> = {
    'default-src': ["'none'"],
    // Firebase's popup resolver injects one gapi bootstrap script. The narrow
    // Trusted Types policy in src/security/trustedTypes.ts checks this same
    // exact origin before a script URL can reach the sink.
    'script-src': ["'self'", ...(firebaseAuthOrigin ? [FIREBASE_SCRIPT_ORIGIN] : [])],
    'style-src': ["'self'"],
    'img-src': ["'self'", 'blob:', 'data:'],
    'font-src': ["'self'"],
    // Firebase is identity transport only. Scan data goes to neither Firebase
    // API origin; Face comparison is the sole use of the model origin.
    'connect-src': ["'self'", MODEL_ORIGIN, ...authConnect],
    'media-src': ["'self'", 'blob:'],
    'worker-src': ["'self'"],
    'manifest-src': ["'self'"],
    'object-src': ["'none'"],
    'base-uri': ["'none'"],
    'form-action': ["'none'"],
    'frame-ancestors': ["'none'"],
    // The popup resolver uses a hidden helper iframe on the configured
    // Firebase auth domain. Provider pages themselves open in a new window and
    // are not child frames of Axis.
    'frame-src': firebaseAuthOrigin ? [firebaseAuthOrigin] : ["'none'"],
    'child-src': firebaseAuthOrigin ? [firebaseAuthOrigin] : ["'none'"],
  };

  if (dev) {
    // Vite injects the react-refresh preamble inline and opens a websocket for HMR.
    directives['script-src'] = [
      "'self'",
      "'unsafe-inline'",
      ...(firebaseAuthOrigin ? [FIREBASE_SCRIPT_ORIGIN] : []),
    ];
    directives['style-src'] = ["'self'", "'unsafe-inline'"];
    // Append, never replace: overwriting this dropped the model provider in
    // development, so the judge could not be reached however the app was
    // configured — while production, built from the same file, worked.
    directives['connect-src'] = [...(directives['connect-src'] ?? []), 'ws:', 'wss:'];
  } else {
    directives['require-trusted-types-for'] = ["'script'"];
    // One named policy, used for exactly one URL (the service worker). Any
    // other script-URL sink in the app throws instead of silently working.
    directives['trusted-types'] = [
      'axis-sw',
      // Firebase assigns the gapi URL to a script sink. The default policy is
      // installed only in configured builds and admits only apis.google.com.
      ...(firebaseAuthOrigin ? ['default'] : []),
    ];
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
 * static bundle, but a misconfigured host could widen its documented identity
 * and comparison boundary, so we ship the config rather than only describing it.
 */
export function securityHeaders(options: CspOptions): Record<string, string> {
  return {
    'Content-Security-Policy': cspHeaderValue(options),
    'X-Content-Type-Options': 'nosniff',
    'X-Frame-Options': 'DENY',
    'Referrer-Policy': 'no-referrer',
    // Firebase completes federated auth in a popup and polls that window.
    // same-origin-allow-popups preserves opener access without allowing Axis
    // itself to be embedded. COEP is intentionally omitted: Axis does not need
    // cross-origin isolation and require-corp blocks Firebase's helper frame.
    'Cross-Origin-Opener-Policy': options.firebaseAuthOrigin
      ? 'same-origin-allow-popups'
      : 'same-origin',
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
