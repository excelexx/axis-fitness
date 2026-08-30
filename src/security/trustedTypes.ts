import { readFirebaseConfig } from '../auth/config';

const FIREBASE_SCRIPT_ORIGIN = 'https://apis.google.com';

/**
 * Firebase's redirect resolver loads Google's gapi bootstrap dynamically.
 * Production requires Trusted Types, so a narrow default policy admits that
 * one script origin and refuses every other string assigned to a script sink.
 */
export function installFirebaseTrustedTypesPolicy(scope: Window = window): void {
  const types = scope.trustedTypes;
  if (!types || !readFirebaseConfig().config) return;
  try {
    types.createPolicy('default', {
      createScriptURL(value: string) {
        const url = new URL(value, scope.location.href);
        if (url.origin === FIREBASE_SCRIPT_ORIGIN) return url.href;
        throw new TypeError(`Refused script URL: ${url.href}`);
      },
    });
  } catch {
    // StrictMode/HMR can evaluate startup more than once. An existing policy
    // is already enforcing the same CSP-approved sink.
  }
}
