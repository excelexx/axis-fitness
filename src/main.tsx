import { StrictMode } from 'react';
import { installEgressGuard } from './security/egress';
import { createRoot } from 'react-dom/client';
import { App } from './App';
import './styles/global.css';

// Before anything else: neutralise every network primitive. Installing this
// first means no later import — however it arrives — gets an unguarded fetch.
installEgressGuard();

const container = document.getElementById('root');
if (!container) throw new Error('Root container missing');

createRoot(container).render(
  <StrictMode>
    <App />
  </StrictMode>,
);

// Offline is the normal case for this app: there is no API to be offline from.
if (import.meta.env.PROD && 'serviceWorker' in navigator) {
  window.addEventListener('load', () => {
    void navigator.serviceWorker.register('/sw.js', { scope: '/' }).catch(() => {
      // A registration failure costs offline support and nothing else.
    });
  });
}
