/**
 * You — identity, goal progress, local storage controls, and the signed-in
 * account boundary.
 */

import { useEffect, useRef, useState } from 'react';
import { goalsToCsv, scansToCsv } from '../domain/csv';
import { clearApiKey, devApiKey, loadApiKey, looksLikeApiKey, maskKey, saveApiKey } from '../judge';
import {
  backupFilename,
  buildBackup,
  importBackup,
  parseBackup,
  BackupFormatError,
} from '../face/backup';
import { initialsOf } from '../domain/models';
import { goalProgress } from '../domain/progress';
import { adherence } from '../domain/series';
import { parseClock } from '../domain/time';
import { blockedRequestCount } from '../security/egress';
import {
  describePersistence,
  formatBytes,
  storageStatus,
  type StorageStatus,
} from '../storage/durability';
import { useAppActions, useAppState } from '../state/store';
import { Overline, ProgressBar, TextButton } from '../ui/components';
import { Screen } from '../ui/Shell';
import styles from './Profile.module.css';
import { cx, moduleClass } from '../ui/cx';
import { useAuthActions, useAuthState } from '../auth/AuthContext';
import { destroyAccountData } from '../storage/accountStore';

export function ProfileScreen() {
  const { data } = useAppState();
  const actions = useAppActions();
  const auth = useAuthState();
  const authActions = useAuthActions();
  const [confirmWipe, setConfirmWipe] = useState(false);
  const [confirmDeleteAccount, setConfirmDeleteAccount] = useState(false);
  const [storage, setStorage] = useState<StorageStatus | null>(null);
  const [backupNote, setBackupNote] = useState<string | null>(null);
  const [storedKey, setStoredKey] = useState<string>('');
  const [keyDraft, setKeyDraft] = useState('');
  const [keyNote, setKeyNote] = useState<string | null>(null);

  useEffect(() => {
    void (async () => {
      const vault = actions.store();
      if (!vault?.isOpen) return;
      setStoredKey(await loadApiKey(vault));
    })();
  }, [actions]);
  const restoreInputRef = useRef<HTMLInputElement>(null);

  useEffect(() => {
    void storageStatus().then(setStorage);
  }, []);
  const now = Date.now();

  const startedAt = (['body', 'face'] as const)
    .map((module) => data.modules[module].startedAt)
    .filter((value): value is number => value !== null)
    .sort((a, b) => a - b)[0];
  const stats = adherence(data.scans, now, startedAt ?? null);
  const active = data.goals.filter((goal) => !goal.archived);

  const exportBackup = async () => {
    const vault = actions.store();
    if (!vault?.isOpen) return;
    setBackupNote(null);
    try {
      const backup = await buildBackup(vault);
      download(backupFilename(), JSON.stringify(backup), 'application/json');
      setBackupNote(
        `Saved ${String(backup.checkIns.length)} check-ins and ${String(backup.photos.length)} photos. The file is not encrypted — keep it somewhere you trust.`,
      );
    } catch {
      setBackupNote('The backup could not be created.');
    }
  };

  const restoreBackup = async (file: File | undefined) => {
    const vault = actions.store();
    if (!file || !vault?.isOpen) return;
    setBackupNote(null);
    try {
      const result = await importBackup(vault, parseBackup(await file.text()));
      setBackupNote(
        result.checkIns === 0 && result.targets === 0
          ? 'Everything in that backup was already here. Nothing changed.'
          : `Restored ${String(result.targets)} trackers and ${String(result.checkIns)} check-ins.`,
      );
    } catch (error) {
      setBackupNote(
        error instanceof BackupFormatError ? error.message : 'That backup could not be read.',
      );
    }
  };

  const commitKey = async () => {
    const vault = actions.store();
    if (!vault?.isOpen) return;
    if (!looksLikeApiKey(keyDraft)) {
      setKeyNote('That does not look like a key. Paste the whole thing, with no spaces.');
      return;
    }
    await saveApiKey(vault, keyDraft);
    setStoredKey(keyDraft.trim());
    // Never keep the plaintext in component state longer than the save needs.
    setKeyDraft('');
    setKeyNote('Key saved on this device for this Axis account.');
  };

  const removeKey = async () => {
    const vault = actions.store();
    if (!vault?.isOpen) return;
    await clearApiKey(vault);
    setStoredKey('');
    setKeyNote('Key removed. Check-ins will be saved but not compared.');
  };

  const download = (filename: string, contents: string, type = 'text/csv;charset=utf-8') => {
    const blob = new Blob([contents], { type });
    const url = URL.createObjectURL(blob);
    const link = document.createElement('a');
    link.href = url;
    link.download = filename;
    link.click();
    URL.revokeObjectURL(url);
  };

  const storageLine =
    storage === null
      ? null
      : storage.usage === null
        ? describePersistence(storage.persistence)
        : `${formatBytes(storage.usage)} stored. ${describePersistence(storage.persistence)}`;

  const providers =
    auth.user?.providers.map((provider) => (provider === 'apple' ? 'Apple' : 'Google')) ?? [];
  const providerLabel = providers.length > 0 ? providers.join(' + ') : null;

  const deleteAccount = () => {
    const accountId = auth.user?.id;
    if (!accountId) return;
    void authActions.deleteAccount(() => destroyAccountData(accountId));
  };

  const accountMutationInProgress =
    auth.status === 'signingOut' || auth.status === 'deletingAccount';

  return (
    <Screen className={styles.profile} label="You">
      <div className={styles.identity}>
        <div className={styles.avatar}>{initialsOf(data.profile.name)}</div>
        <div>
          <input
            className={styles.nameInput}
            value={data.profile.name}
            onChange={(event) => {
              void actions.updateProfile({ name: event.target.value.slice(0, 60) });
            }}
            aria-label="Your name"
            maxLength={60}
          />
          <div className={styles.meta}>
            Day {stats.dayNumber} · {stats.logged} of {stats.dayNumber} logged
          </div>
        </div>
      </div>

      <div>
        <div className={styles.sectionGap}>
          <Overline muted>Active goals</Overline>
        </div>
        {active.length === 0 ? (
          <p className={styles.blank}>No goals yet. Start one from the Body tab.</p>
        ) : (
          <div className={styles.goals}>
            {active.map((goal) => {
              const percent = Math.round(goalProgress(goal, data.scans) * 100);
              return (
                <div key={goal.id} className={cx(styles.goalCard, moduleClass(goal.module))}>
                  <div className={styles.goalHead}>
                    <span className={styles.goalTitle}>{goal.title}</span>
                    <span className={styles.goalPercent}>{percent}%</span>
                  </div>
                  <div className={styles.goalText}>“{goal.text}”</div>
                  <ProgressBar percent={percent} label={`${goal.title} progress`} />
                </div>
              );
            })}
          </div>
        )}
      </div>

      <div className={styles.rows}>
        <label className={styles.row}>
          <span className={styles.rowLabel}>Capture window</span>
          <span className={styles.rowValue}>
            <ClockInput
              value={data.settings.captureWindowStart}
              onCommit={(value) => {
                void actions.updateSettings({ captureWindowStart: value });
              }}
            />
            {' – '}
            <ClockInput
              value={data.settings.captureWindowEnd}
              onCommit={(value) => {
                void actions.updateSettings({ captureWindowEnd: value });
              }}
            />
          </span>
        </label>

        <label className={styles.row}>
          <span className={styles.rowLabel}>Reminder</span>
          <span className={styles.rowValue}>
            <ClockInput
              value={data.settings.reminderAt}
              onCommit={(value) => {
                void actions.updateSettings({ reminderAt: value });
              }}
            />
            {' daily'}
          </span>
        </label>

        <button
          type="button"
          className={styles.row}
          onClick={() => {
            void actions.updateSettings({ keepPhotos: !data.settings.keepPhotos });
          }}
        >
          <span className={styles.rowLabel}>Photo storage</span>
          <span className={styles.rowValue}>
            {data.settings.keepPhotos ? 'On this device' : 'Measurements only'}
          </span>
        </button>

        <button
          type="button"
          className={styles.row}
          onClick={() => {
            download('axis-measurements.csv', scansToCsv(data.scans));
            download('axis-goals.csv', goalsToCsv(data.goals));
          }}
        >
          <span className={styles.rowLabel}>Export data</span>
          <span className={styles.rowValue}>CSV</span>
        </button>

        {/* The real backup: photographs included, so it can actually restore.
            The CSV above is numbers only and would not bring a history back. */}
        <button
          type="button"
          className={styles.row}
          onClick={() => {
            void exportBackup();
          }}
        >
          <span className={styles.rowLabel}>Back up everything</span>
          <span className={styles.rowValue}>JSON + photos</span>
        </button>

        <input
          ref={restoreInputRef}
          className={styles.hiddenInput}
          type="file"
          accept="application/json,.json"
          aria-label="Restore from a backup file"
          onChange={(event) => {
            void restoreBackup(event.target.files?.[0]);
            event.target.value = '';
          }}
        />
        <button
          type="button"
          className={styles.row}
          onClick={() => {
            restoreInputRef.current?.click();
          }}
        >
          <span className={styles.rowLabel}>Restore from a backup</span>
          <span className={styles.rowValue}>Adds, never replaces</span>
        </button>

        {backupNote !== null && <p className={styles.storage}>{backupNote}</p>}
      </div>

      <div>
        <div className={styles.sectionGap}>
          <Overline muted>Comparing</Overline>
        </div>

        {/* The key is the user's, held in their local account store. Baking one into the bundle
            would put a shared secret in every copy of the app, readable by
            anyone who opens the JavaScript. */}
        {storedKey.length > 0 ? (
          <>
            <div className={styles.row}>
              <span className={styles.rowLabel}>Model key</span>
              <span className={styles.rowValue}>{maskKey(storedKey)}</span>
            </div>
            <TextButton
              onClick={() => {
                void removeKey();
              }}
            >
              Remove key
            </TextButton>
          </>
        ) : (
          <>
            <p className={styles.storage}>
              Axis compares your photos with Google&rsquo;s Gemini. Bring your own key from
              aistudio.google.com — it is stored on this device for your account and sent only to
              Google.
            </p>
            <input
              className={styles.keyInput}
              type="password"
              value={keyDraft}
              onChange={(event) => {
                setKeyDraft(event.target.value);
              }}
              placeholder="Paste your key"
              aria-label="Gemini API key"
              autoComplete="off"
              spellCheck={false}
            />
            <TextButton
              onClick={() => {
                void commitKey();
              }}
            >
              Save key
            </TextButton>
          </>
        )}
        {keyNote !== null && <p className={styles.storage}>{keyNote}</p>}
        {storedKey.length === 0 && devApiKey().length > 0 && (
          <p className={styles.storage}>
            A development key is set in <code>.env.local</code> and will be used until you save one
            here. That key ships inside the bundle, so it is for local use only.
          </p>
        )}
      </div>

      <div>
        <div className={styles.sectionGap}>
          <Overline muted>Account</Overline>
        </div>
        <div className={styles.rows}>
          <div className={styles.row}>
            <span className={styles.rowLabel}>Signed in</span>
            <span className={styles.rowValue}>
              {auth.user?.email ?? providerLabel ?? 'Account'}
            </span>
          </div>

          {providerLabel ? (
            <div className={styles.row}>
              <span className={styles.rowLabel}>Sign-in method</span>
              <span className={styles.rowValue}>{providerLabel}</span>
            </div>
          ) : null}

          <button
            type="button"
            className={styles.row}
            onClick={() => {
              void authActions.signOut();
            }}
            disabled={accountMutationInProgress}
          >
            <span className={styles.rowLabel}>Sign out</span>
            <span className={styles.rowValue}>Keeps local history</span>
          </button>

          {auth.error ? <p className={styles.accountError}>{auth.error}</p> : null}

          <div className={styles.sectionGap}>
            <Overline muted>Privacy &amp; local data</Overline>
          </div>

          <div className={styles.row}>
            <span className={styles.rowLabel}>Blocked network attempts</span>
            <span className={styles.rowValue}>{blockedRequestCount()}</span>
          </div>

          {storageLine !== null && (
            /* Stated plainly rather than buried: whether the browser has
               agreed to keep this history is a fact about the user's data,
               and there is no server copy to fall back on. */
            <p className={styles.storage}>{storageLine}</p>
          )}

          <button
            type="button"
            className={cx(styles.row, styles.rowDanger)}
            onClick={() => {
              if (confirmWipe) void actions.wipe();
              else setConfirmWipe(true);
            }}
            disabled={accountMutationInProgress}
          >
            <span className={styles.rowLabel}>
              {confirmWipe ? 'Tap again to erase local history' : 'Erase local history'}
            </span>
            <span className={styles.rowValue}>
              {confirmWipe ? 'Cannot be undone' : 'This account only'}
            </span>
          </button>

          <button
            type="button"
            className={cx(styles.row, styles.rowDanger)}
            onClick={() => {
              if (confirmDeleteAccount) deleteAccount();
              else setConfirmDeleteAccount(true);
            }}
            disabled={accountMutationInProgress}
          >
            <span className={styles.rowLabel}>
              {auth.status === 'deletingAccount'
                ? 'Deleting your account…'
                : confirmDeleteAccount
                  ? 'Tap again to delete your account'
                  : 'Delete Axis account'}
            </span>
            <span className={styles.rowValue}>
              {confirmDeleteAccount ? 'Account + local data' : ''}
            </span>
          </button>
        </div>
      </div>

      <p className={styles.note}>
        Measurements and photographs stay in this browser, separated by your signed-in account.
        Firebase handles identity; your scan history is not uploaded with it.
      </p>

      {confirmWipe ? (
        <TextButton
          onClick={() => {
            setConfirmWipe(false);
          }}
        >
          Cancel
        </TextButton>
      ) : null}

      {confirmDeleteAccount ? (
        <TextButton
          onClick={() => {
            setConfirmDeleteAccount(false);
            authActions.clearError();
          }}
        >
          Keep my account
        </TextButton>
      ) : null}
    </Screen>
  );
}

/** A clock field that only commits when what was typed is a real time. */
function ClockInput({ value, onCommit }: { value: string; onCommit: (next: string) => void }) {
  const [draft, setDraft] = useState(value);
  return (
    <input
      className={styles.rowInput}
      value={draft}
      onChange={(event) => {
        setDraft(event.target.value.slice(0, 5));
      }}
      onBlur={() => {
        if (parseClock(draft) !== undefined) onCommit(draft);
        else setDraft(value);
      }}
      inputMode="numeric"
      aria-label="Time"
      size={5}
    />
  );
}
