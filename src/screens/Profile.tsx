/**
 * You — identity, goal progress, and the settings that actually do something:
 * the capture window, the auto-lock timeout, whether photographs are kept at
 * all, and the two irreversible buttons.
 */

import { useState } from 'react';
import { goalsToCsv, scansToCsv } from '../domain/csv';
import { initialsOf } from '../domain/models';
import { goalProgress } from '../domain/progress';
import { adherence } from '../domain/series';
import { parseClock } from '../domain/time';
import { blockedRequestCount } from '../security/egress';
import { useAppActions, useAppState } from '../state/store';
import { Overline, ProgressBar, TextButton } from '../ui/components';
import { Screen } from '../ui/Shell';
import styles from './Profile.module.css';
import { cx, moduleClass } from '../ui/cx';

export function ProfileScreen() {
  const { data } = useAppState();
  const actions = useAppActions();
  const [confirmWipe, setConfirmWipe] = useState(false);
  const now = Date.now();

  const startedAt = (['body', 'face'] as const)
    .map((module) => data.modules[module].startedAt)
    .filter((value): value is number => value !== null)
    .sort((a, b) => a - b)[0];
  const stats = adherence(data.scans, now, startedAt ?? null);
  const active = data.goals.filter((goal) => !goal.archived);

  const download = (filename: string, contents: string) => {
    const blob = new Blob([contents], { type: 'text/csv;charset=utf-8' });
    const url = URL.createObjectURL(blob);
    const link = document.createElement('a');
    link.href = url;
    link.download = filename;
    link.click();
    URL.revokeObjectURL(url);
  };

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
