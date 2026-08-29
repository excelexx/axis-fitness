/**
 * You — identity, goal progress, and the settings that actually do something:
 * the capture window, the auto-lock timeout, whether photographs are kept at
 * all, and the two irreversible buttons.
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

export function ProfileScreen() {
  const { data } = useAppState();
  const actions = useAppActions();
  const [confirmWipe, setConfirmWipe] = useState(false);
  const [storage, setStorage] = useState<StorageStatus | null>(null);
  const [backupNote, setBackupNote] = useState<string | null>(null);
  const [storedKey, setStoredKey] = useState<string>('');
  const [keyDraft, setKeyDraft] = useState('');
  const [keyNote, setKeyNote] = useState<string | null>(null);

  useEffect(() => {
    void (async () => {
      const vault = actions.vault();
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
    const vault = actions.vault();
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
    const vault = actions.vault();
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
    const vault = actions.vault();
    if (!vault?.isOpen) return;
    if (!looksLikeApiKey(keyDraft)) {
      setKeyNote('That does not look like a key. Paste the whole thing, with no spaces.');
      return;
    }
    await saveApiKey(vault, keyDraft);
    setStoredKey(keyDraft.trim());
    // Never keep the plaintext in component state longer than the save needs.
    setKeyDraft('');
    setKeyNote('Key saved. It is encrypted on this device with your passphrase.');
  };

  const removeKey = async () => {
    const vault = actions.vault();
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
          <p className={styles.blank}>No goals yet. The + tab is where you state one.</p>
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
            {data.settings.keepPhotos ? 'On device, encrypted' : 'Measurements only'}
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

        {/* The key is the user's, held in the vault. Baking one into the bundle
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
              aistudio.google.com — it is stored encrypted here and sent only to Google.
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
          <Overline muted>Security</Overline>
        </div>
        <div className={styles.rows}>
          <button
            type="button"
            className={styles.row}
            onClick={() => {
              const next =
                data.settings.autoLockMinutes >= 30 ? 1 : data.settings.autoLockMinutes * 2;
              void actions.updateSettings({ autoLockMinutes: Math.max(1, next) });
            }}
          >
            <span className={styles.rowLabel}>Auto-lock</span>
            <span className={styles.rowValue}>After {data.settings.autoLockMinutes} min idle</span>
          </button>

          <button
            type="button"
            className={styles.row}
            onClick={() => {
              void actions.updateSettings({ lockOnHide: !data.settings.lockOnHide });
            }}
          >
            <span className={styles.rowLabel}>Lock when hidden</span>
            <span className={styles.rowValue}>{data.settings.lockOnHide ? 'On' : 'Off'}</span>
          </button>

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
            className={styles.row}
            onClick={() => {
              actions.lock();
            }}
          >
            <span className={styles.rowLabel}>Lock now</span>
            <span className={styles.rowValue}>Drops the key</span>
          </button>

          <button
            type="button"
            className={cx(styles.row, styles.rowDanger)}
            onClick={() => {
              if (confirmWipe) void actions.wipe();
              else setConfirmWipe(true);
            }}
          >
            <span className={styles.rowLabel}>
              {confirmWipe ? 'Tap again to erase everything' : 'Erase this device'}
            </span>
            <span className={styles.rowValue}>{confirmWipe ? 'Cannot be undone' : ''}</span>
          </button>
        </div>
      </div>

      <p className={styles.note}>
        Measurements and photographs are encrypted with your passphrase and stored only in this
        browser. Axis has no account, no server and no analytics — the network guard above counts
        anything that tried to leave.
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
