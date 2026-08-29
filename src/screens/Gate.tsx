/**
 * Setup and unlock — the two screens that stand in front of everything else.
 *
 * Not in the handoff, because the handoff's prototype had nothing to protect.
 * A real build of this app holds daily photographs of someone's body, so it
 * gets a passphrase, and the screens are written in the same visual language as
 * the rest rather than looking like a bolted-on security dialog.
 */

import { useEffect, useState, type FormEvent } from 'react';
import { MIN_PASSPHRASE_LENGTH, SCORE_LABEL, assessPassphrase } from '../security/passphrase';
import { useAppActions, useAppState } from '../state/store';
import { PrimaryButton, TextButton } from '../ui/components';
import styles from './Gate.module.css';
import { cx } from '../ui/cx';

export function SetupScreen() {
  const { busy, error } = useAppState();
  const actions = useAppActions();
  const [name, setName] = useState('');
  const [passphrase, setPassphrase] = useState('');
  const [confirmation, setConfirmation] = useState('');
  const [withSample, setWithSample] = useState(true);
  const [touched, setTouched] = useState(false);

  const assessment = assessPassphrase(passphrase);
  const matches = confirmation.length === 0 || confirmation === passphrase;
  const canSubmit = assessment.acceptable && confirmation === passphrase && !busy;

  const submit = (event: FormEvent) => {
    event.preventDefault();
    setTouched(true);
    if (!canSubmit) return;
    void actions.create(passphrase, { name, withSampleHistory: withSample });
  };

  return (
    <form className={styles.gate} onSubmit={submit}>
      <div className={styles.brand}>Axis</div>
      <h1 className={styles.headline}>Set a passphrase</h1>
      <p className={styles.blurb}>
        Everything Axis records — every measurement and every photograph — is encrypted on this
        device with this passphrase. It is never sent anywhere, and it cannot be reset: if you
        forget it, the record is gone.
      </p>

      <div className={styles.fields}>
        <label className={styles.field}>
          <span className={styles.fieldLabel}>Your name</span>
          <input
            className={styles.input}
            value={name}
            onChange={(event) => {
              setName(event.target.value.slice(0, 60));
            }}
            placeholder="Sam Reyes"
            autoComplete="off"
            spellCheck={false}
            maxLength={60}
            aria-label="Your name"
          />
        </label>

        <label className={styles.field}>
          <span className={styles.fieldLabel}>Passphrase</span>
          <input
            className={styles.input}
            type="password"
            value={passphrase}
            onChange={(event) => {
              setPassphrase(event.target.value);
            }}
            placeholder={`At least ${MIN_PASSPHRASE_LENGTH} characters`}
            autoComplete="new-password"
            spellCheck={false}
            aria-label="Passphrase"
          />
          <div className={styles.meter} aria-hidden="true">
            {[0, 1, 2, 3].map((index) => (
              <div
                key={index}
                className={
                  index < assessment.score
                    ? cx(styles.meterSegment, styles.meterOn)
                    : styles.meterSegment
                }
              />
            ))}
          </div>
          <div className={styles.meterLabel}>
            <span>
              {passphrase.length > 0
                ? SCORE_LABEL[assessment.score]
                : 'Four unrelated words works well'}
            </span>
            <span>{passphrase.length > 0 ? `~${assessment.bits} bits` : ''}</span>
          </div>
        </label>

        <label className={styles.field}>
          <span className={styles.fieldLabel}>Again</span>
          <input
            className={styles.input}
            type="password"
            value={confirmation}
            onChange={(event) => {
              setConfirmation(event.target.value);
            }}
            placeholder="Repeat it"
            autoComplete="new-password"
            spellCheck={false}
            aria-label="Repeat the passphrase"
          />
        </label>

        <button
          type="button"
          className={styles.toggleRow}
          onClick={() => {
            setWithSample((current) => !current);
          }}
          aria-pressed={withSample}
        >
          <span>
            <span className={styles.toggleTitle}>Start with sample history</span>
            <span className={styles.toggleText}>
              34 days of generated measurements, so there is something to read. No photographs.
            </span>
          </span>
          <span className={withSample ? cx(styles.switch, styles.switchOn) : styles.switch}>
            <span className={withSample ? cx(styles.knob, styles.knobOn) : styles.knob} />
          </span>
        </button>
      </div>

      {touched && assessment.problems.length > 0 ? (
        <div className={styles.problems}>{assessment.problems.join(' ')}</div>
      ) : null}
      {!matches ? <div className={styles.problems}>The two entries do not match.</div> : null}

      <div className={styles.actions}>
        {error ? <div className={styles.error}>{error}</div> : null}
        <PrimaryButton type="submit" disabled={!canSubmit}>
          {busy ? 'Encrypting…' : 'Create my vault'}
        </PrimaryButton>
        <p className={styles.footnote}>
          Photos are stored encrypted on this device. To judge whether something has changed, a
          check-in photo is sent to Google’s Gemini model and not kept there.
        </p>
      </div>
    </form>
  );
}

export function LockScreen() {
  const { busy, error, throttledFor } = useAppState();
  const actions = useAppActions();
  const [passphrase, setPassphrase] = useState('');
  const [remaining, setRemaining] = useState(throttledFor);
  const [confirmWipe, setConfirmWipe] = useState(false);

  useEffect(() => {
    setRemaining(throttledFor);
    if (throttledFor <= 0) return;
    const timer = window.setInterval(() => {
      setRemaining((value) => Math.max(0, value - 1000));
    }, 1000);
    return () => {
      window.clearInterval(timer);
    };
  }, [throttledFor]);

  const submit = (event: FormEvent) => {
    event.preventDefault();
    if (busy || remaining > 0 || passphrase.length === 0) return;
    void actions.unlock(passphrase).then(() => {
      setPassphrase('');
    });
  };

  return (
    <form className={styles.gate} onSubmit={submit}>
      <div className={styles.brand}>Axis</div>
      <h1 className={styles.headline}>Locked</h1>
      <p className={styles.blurb}>
        Your record is encrypted on this device. Enter the passphrase to open it.
      </p>

      <div className={styles.fields}>
        <label className={styles.field}>
          <span className={styles.fieldLabel}>Passphrase</span>
          <input
            className={styles.input}
            type="password"
            value={passphrase}
            onChange={(event) => {
              setPassphrase(event.target.value);
            }}
            placeholder="••••••••••"
            autoComplete="current-password"
            spellCheck={false}
            aria-label="Passphrase"
            autoFocus
          />
        </label>
      </div>

      <div className={styles.actions}>
        {remaining > 0 ? (
          <div className={styles.error}>
            Too many attempts. Try again in {Math.ceil(remaining / 1000)}s.
          </div>
        ) : error ? (
          <div className={styles.error}>{error}</div>
        ) : null}

        <PrimaryButton type="submit" disabled={busy || remaining > 0 || passphrase.length === 0}>
          {busy ? 'Opening…' : 'Unlock'}
        </PrimaryButton>

        {confirmWipe ? (
          <>
            <div className={styles.error}>
              This erases every measurement and photograph on this device. It cannot be undone.
            </div>
            <TextButton
              onClick={() => {
                void actions.wipe();
              }}
            >
              Yes, erase everything
            </TextButton>
            <TextButton
              onClick={() => {
                setConfirmWipe(false);
              }}
            >
              Keep my record
            </TextButton>
          </>
        ) : (
          <TextButton
            onClick={() => {
              setConfirmWipe(true);
            }}
          >
            Forgotten it? Start over
          </TextButton>
        )}
      </div>
    </form>
  );
}
