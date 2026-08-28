/**
 * Today — the day's scan set: what is due, what is logged, the headline numbers.
 */

import { formatMetric } from '../domain/metrics';
import { readoutFor } from '../domain/readout';
import { defaultHeadline } from '../domain/readout';
import { adherence } from '../domain/series';
import { dayKey, formatClock, formatHeaderDate } from '../domain/time';
import type { ModuleId } from '../domain/types';
import { useNavigation } from '../state/navigation';
import { useAppState } from '../state/store';
import { DarkButton, StatTile } from '../ui/components';
import { ArrowRight, Check } from '../ui/icons';
import { Screen } from '../ui/Shell';
import { MODULE_LABEL, captureBlurb, dueModules, loggedToday, metricView } from './derive';
import styles from './Today.module.css';
import { cx, moduleClass } from '../ui/cx';

export function TodayScreen() {
  const { data } = useAppState();
  const { go, goCapture } = useNavigation();
  const now = Date.now();
  const today = dayKey(now);

  const started = (['body', 'face'] as const).filter((module) => data.modules[module].started);
  const earliestStart = started
    .map((module) => data.modules[module].startedAt)
    .filter((value): value is number => value !== null)
    .sort((a, b) => a - b)[0];
  const stats = adherence(data.scans, now, earliestStart ?? null);

  const due = dueModules(data.scans, data.modules, today);
  const done = loggedToday(data.scans, today);

  return (
    <Screen className={styles.today} label="Today">
      <header className={styles.header}>
        <div>
          <div className={styles.date}>{formatHeaderDate(now)}</div>
          <div className={styles.day}>Day {stats.dayNumber}</div>
        </div>
        <div className={styles.streak}>
          <span className={styles.streakValue}>{stats.streak}</span>
          <span className={styles.streakLabel}>day streak</span>
        </div>
      </header>

      {started.length === 0 ? (
        <div className={styles.emptyBlock}>
          <div className={styles.emptyTitle}>Nothing is being tracked yet</div>
          <p className={styles.emptyText}>
            Say what you are after in plain language and Axis will work out what to measure and how
            often to photograph it.
          </p>
          <div className={styles.emptyAction}>
            <DarkButton
              onClick={() => {
                go('chat');
              }}
            >
              State a goal
            </DarkButton>
          </div>
        </div>
      ) : null}

      <div className={styles.cards}>
        {due.map((module) => (
          <button
            key={module}
            type="button"
            className={cx(styles.dueCard, moduleClass(module))}
            onClick={() => {
              goCapture(module);
            }}
          >
            <span>
              <span className={styles.dueOverline}>Scan due now</span>
              <span className={styles.dueTitle}>{MODULE_LABEL[module]}</span>
              <span className={styles.dueSub}>
                {captureBlurb(module, data.modules[module].poses)}
              </span>
            </span>
            <span className={styles.dueArrow}>
              <ArrowRight size={22} />
            </span>
          </button>
        ))}

        {done.map((scan) => (
          <button
            key={scan.id}
            type="button"
            className={cx(styles.doneCard, moduleClass(scan.module))}
            onClick={() => {
              go(scan.module === 'body' ? 'bodyDash' : 'faceDash');
            }}
          >
            <span>
              <span className={styles.doneTitle}>
                {scan.module === 'body' ? 'Lower body' : 'Face'}
              </span>
              <span className={styles.doneSub}>
                Captured {formatClock(scan.capturedAt)}
                {scan.frames.length > 0 ? ` · ${scan.frames.length} frames` : ''} ·{' '}
                {Math.round(scan.confidence * 100)}% confidence
              </span>
            </span>
            <span className={styles.doneTick}>
              <Check size={16} />
            </span>
          </button>
        ))}
      </div>

      {started.length > 0 ? (
        <div className={styles.tiles}>
          {started.map((module) => (
            <HeadlineTile key={module} module={module} />
          ))}
        </div>
      ) : null}

      {started.length > 0 ? <ReadoutCard module={started[0] ?? 'body'} /> : null}
    </Screen>
  );
}

function HeadlineTile({ module }: { module: ModuleId }) {
  const { data } = useAppState();
  const metric = defaultHeadline(module);
  const view = metricView(
    metric,
    data.scans.filter((scan) => scan.module === module),
    data.goals,
  );

  return (
    <div className={moduleClass(module)}>
      <StatTile
        label={module === 'body' ? 'Calf : waist' : 'Inflammation'}
        value={formatMetric(metric, view.value)}
        delta={view.percent === undefined ? undefined : view.percentFormatted}
        deltaColor={view.windowColour}
        tinted={module === 'face'}
        valueColor={module === 'face' ? 'var(--face)' : undefined}
      />
    </div>
  );
}

function ReadoutCard({ module }: { module: ModuleId }) {
  const { data } = useAppState();
  const readout = readoutFor(module, data.scans, data.goals);

  return (
    <div className={styles.readout}>
      <div className={styles.readoutLabel}>Readout</div>
      <p className={styles.readoutBody}>
        {readout.headline}
        {readout.detail ? ` ${readout.detail}` : ''}
      </p>
    </div>
  );
}
