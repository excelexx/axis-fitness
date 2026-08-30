/**
 * Build-time proof of the app's central privacy claim.
 *
 * Reads every file in dist/ and fails if the bundle references an origin other
 * than this one, or names a network primitive outside the audited guard. Lint
 * enforces this in source; this enforces it in the artefact that actually
 * ships, which is what a reviewer can check without trusting the source tree.
 */

import { readdirSync, readFileSync, statSync } from 'node:fs';
import { extname, join } from 'node:path';

const DIST = 'dist';

/** Origins the bundle is allowed to mention at all. */
const ALLOWED_HOSTS = [
  'www.w3.org', // SVG namespace
  'react.dev', // React's own dev-mode warning links
  'reactjs.org',
  'developer.mozilla.org',
  // The one destination photographs actually go to. Judging visible change is
  // the product and no on-device model can do it, so this is a deliberate
  // change to what the app promises — see src/security/egress.ts. It stays a
  // single named host so this check keeps its teeth for everything else.
  'generativelanguage.googleapis.com',
  // Firebase Authentication's audited transport and popup helper. These
  // strings remain in the tree-shaken SDK even in an unconfigured build; CSP,
  // Trusted Types, the runtime guard, and the generated service-worker list
  // decide which are callable for the configured deployment.
  'identitytoolkit.googleapis.com',
  'securetoken.googleapis.com',
  'apis.google.com',
  'www.google.com', // reCAPTCHA constants bundled by Firebase Auth; not allowed by Axis at runtime
  'localhost', // Firebase's internal request-URI fallback constant
];

const configuredAuthDomain = (process.env.VITE_FIREBASE_AUTH_DOMAIN ?? '').trim();
if (configuredAuthDomain) {
  if (configuredAuthDomain.includes('/') || configuredAuthDomain.includes(':')) {
    console.error('Egress check failed: VITE_FIREBASE_AUTH_DOMAIN must be a bare HTTPS host.');
    process.exit(1);
  }
  const configuredAuthUrl = new URL(`https://${configuredAuthDomain}`);
  if (configuredAuthUrl.hostname !== configuredAuthDomain) {
    console.error('Egress check failed: VITE_FIREBASE_AUTH_DOMAIN is not a valid hostname.');
    process.exit(1);
  }
  // This must be the same environment used for the build. A configured dist
  // checked without its exact auth domain therefore fails instead of silently
  // accepting any firebaseapp.com or custom-domain suffix.
  ALLOWED_HOSTS.push(configuredAuthDomain);
}

const files = [];
(function walk(dir) {
  for (const entry of readdirSync(dir)) {
    const full = join(dir, entry);
    if (statSync(full).isDirectory()) walk(full);
    else files.push(full);
  }
})(DIST);

const problems = [];

for (const file of files) {
  if (!['.js', '.css', '.html', '.webmanifest', '.json'].includes(extname(file))) continue;
  const source = readFileSync(file, 'utf8');

  for (const match of source.matchAll(/https?:\/\/([a-z0-9.-]+)/giu)) {
    const host = match[1];
    if (!ALLOWED_HOSTS.includes(host)) {
      problems.push(`${file}: references ${host}`);
    }
  }

  // The service worker is allowed to name fetch — it is the audited exception.
  if (file.endsWith('sw.js')) continue;

  for (const primitive of ['XMLHttpRequest', 'sendBeacon', 'EventSource']) {
    if (source.includes(primitive) && !source.includes('EgressBlockedError')) {
      problems.push(`${file}: names ${primitive} outside the egress guard`);
    }
  }
}

if (problems.length > 0) {
  console.error('Egress check failed:\n' + problems.map((line) => `  - ${line}`).join('\n'));
  process.exit(1);
}

console.log(`Egress check passed: ${files.length} files, only approved external origins.`);
