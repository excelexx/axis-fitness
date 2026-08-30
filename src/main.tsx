import { StrictMode } from 'react';
import { installEgressGuard } from './security/egress';
import { installFirebaseTrustedTypesPolicy } from './security/trustedTypes';
import { createRoot } from 'react-dom/client';
import { App } from './App';
import './styles/global.css';

// Before anything else: neutralise every network primitive. Installing this
// first means no later import — however it arrives — gets an unguarded fetch.
installEgressGuard();
installFirebaseTrustedTypesPolicy();

const container = document.getElementById('root');
if (!container) throw new Error('Root container missing');

createRoot(container).render(
  <StrictMode>
    <App />
  </StrictMode>,
);

// Once a session has been restored, browsing history and taking/storing a photo
// continue to work offline even though authentication refresh and judging need
// the network. A check-in taken on a train is kept and simply carries no verdict
// yet.
//
// Registering a worker is a script-URL sink, and the CSP requires Trusted Types
// for those. Rather than install a permissive default policy — which would
// quietly re-open every sink in the page — this mints one named policy that
// accepts exactly one URL.
if (import.meta.env.PROD && 'serviceWorker' in navigator) {
  window.addEventListener('load', () => {
    void registerServiceWorker();
  });
}

async function registerServiceWorker(): Promise<void> {
  const SW_URL = '/sw.js';
  try {
    const types = window.trustedTypes;
    const url = types
      ? types
          .createPolicy('axis-sw', {
            createScriptURL: (value: string) => {
              if (value !== SW_URL) throw new TypeError(`Refused script URL: ${value}`);
              return value;
            },
          })
          .createScriptURL(SW_URL)
      : SW_URL;
    // The registration API accepts a TrustedScriptURL at runtime; its type
    // signature predates Trusted Types.
    await navigator.serviceWorker.register(url as unknown as string, { scope: '/' });
  } catch (error) {
    // Offline support is a nicety; the app works without it. Say so once
    // rather than failing silently, so a broken deploy is visible.
    console.warn('[axis] offline support unavailable:', error);
  }
}
