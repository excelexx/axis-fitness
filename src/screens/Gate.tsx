/** The account entrance shown before any local scan data is opened. */

import { useAuthActions, useAuthState } from '../auth/AuthContext';
import type { SignInProvider } from '../auth/types';
import styles from './Gate.module.css';

export function RestoringScreen({ message = 'Restoring your session…' }: { message?: string }) {
  return (
    <main className={styles.restoring} aria-live="polite" aria-busy="true">
      <div className={styles.brand}>Axis</div>
      <div className={styles.pulse} aria-hidden="true" />
      <p className={styles.restoringText}>{message}</p>
    </main>
  );
}

export function StorageFailureScreen({ message }: { message: string | null }) {
  const { status, error } = useAuthState();
  const actions = useAuthActions();
  const busy = status === 'signingOut';

  return (
    <main className={styles.restoring}>
      <div className={styles.brand}>Axis</div>
      <div className={styles.configuration} role="alert">
        <strong>Your local history could not be opened</strong>
        <span>{message ?? 'Storage is unavailable in this browser.'}</span>
      </div>
      {error ? (
        <div className={styles.error} role="alert">
          {error}
        </div>
      ) : null}
      <button
        type="button"
        className={styles.recoveryButton}
        disabled={busy}
        onClick={() => void actions.signOut()}
      >
        {busy ? 'Signing out…' : 'Sign out and switch account'}
      </button>
    </main>
  );
}

export function WelcomeScreen() {
  const { status, error, configurationError, activeProvider } = useAuthState();
  const actions = useAuthActions();
  const busy = status === 'signingIn';
  const unavailable = configurationError !== null;

  const signIn = (provider: SignInProvider) => {
    if (busy || unavailable) return;
    void actions.signIn(provider);
  };

  return (
    <main className={styles.gate}>
      <div className={styles.brand}>Axis</div>

      <div className={styles.hero} aria-hidden="true">
        <div className={styles.orbitOuter} />
        <div className={styles.orbitInner} />
        <div className={styles.axisMark}>
          <span />
          <span />
        </div>
      </div>

      <div className={styles.intro}>
        <p className={styles.eyebrow}>Your progress, made visible</p>
        <h1 className={styles.headline}>See what changes.</h1>
        <p className={styles.blurb}>
          Track your body and face over time with consistent scans built for comparison.
        </p>
      </div>

      <div className={styles.actions}>
        {configurationError ? (
          <div className={styles.configuration} role="alert">
            <strong>Sign-in needs configuration</strong>
            <span>{configurationError}</span>
          </div>
        ) : null}
        {error ? (
          <div className={styles.error} role="alert">
            {error}
          </div>
        ) : null}

        <button
          type="button"
          className={styles.appleButton}
          onClick={() => {
            signIn('apple');
          }}
          disabled={busy || unavailable}
        >
          <AppleMark />
          <span>{activeProvider === 'apple' ? 'Opening Apple…' : 'Continue with Apple'}</span>
        </button>
        <button
          type="button"
          className={styles.googleButton}
          onClick={() => {
            signIn('google');
          }}
          disabled={busy || unavailable}
        >
          <GoogleMark />
          <span>{activeProvider === 'google' ? 'Opening Google…' : 'Continue with Google'}</span>
        </button>

        <p className={styles.footnote}>
          Your Axis history stays on this device and is kept separate for each signed-in account.
        </p>
        <nav className={styles.legalLinks} aria-label="Legal">
          <a href="/terms.html" target="_blank" rel="noreferrer">
            Terms
          </a>
          <span aria-hidden="true">·</span>
          <a href="/privacy.html" target="_blank" rel="noreferrer">
            Privacy
          </a>
        </nav>
      </div>
    </main>
  );
}

function AppleMark() {
  return (
    <svg className={styles.providerIcon} viewBox="0 0 24 24" aria-hidden="true">
      <path
        fill="currentColor"
        d="M16.7 12.8c0-2.5 2.1-3.7 2.2-3.8a4.8 4.8 0 0 0-3.8-2.1c-1.6-.2-3.2 1-4 1-1 0-2.3-1-3.7-1-1.9 0-3.7 1.1-4.7 2.8-2 3.4-.5 8.5 1.4 11.3.9 1.4 2 2.9 3.5 2.8 1.4 0 2-1 3.8-1s2.3 1 3.8 1c1.6 0 2.6-1.4 3.5-2.8a12 12 0 0 0 1.6-3.2 4.8 4.8 0 0 1-3.6-5Zm-2.6-7.6A4.8 4.8 0 0 0 15.2 1a4.9 4.9 0 0 0-3.3 1.6 4.6 4.6 0 0 0-1.1 4.1 4 4 0 0 0 3.3-1.5Z"
      />
    </svg>
  );
}

function GoogleMark() {
  return (
    <svg className={styles.providerIcon} viewBox="0 0 24 24" aria-hidden="true">
      <path
        fill="#4285f4"
        d="M22.6 12.2c0-.7-.1-1.5-.2-2.2H12v4.3h6a5.1 5.1 0 0 1-2.2 3.3v2.8h3.6c2.1-2 3.2-4.8 3.2-8.2Z"
      />
      <path
        fill="#34a853"
        d="M12 23c3 0 5.5-1 7.4-2.6l-3.6-2.8c-1 .7-2.3 1.1-3.8 1.1-2.9 0-5.4-2-6.3-4.6H2v2.9A11.2 11.2 0 0 0 12 23Z"
      />
      <path fill="#fbbc05" d="M5.7 14.1a6.8 6.8 0 0 1 0-4.2V7H2a11.2 11.2 0 0 0 0 10l3.7-2.9Z" />
      <path
        fill="#ea4335"
        d="M12 5.3c1.6 0 3.1.6 4.3 1.7l3.2-3.2A10.7 10.7 0 0 0 12 1 11.2 11.2 0 0 0 2 7l3.7 2.9C6.6 7.2 9.1 5.3 12 5.3Z"
      />
    </svg>
  );
}
