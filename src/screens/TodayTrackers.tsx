/**
 * The "what you're watching" block on Today.
 *
 * Each row is one thing the user asked to track, with where it stands and when
 * it was last looked at. Tapping a row goes straight to the check-in — the
 * shortest path from opening the app to taking the photo, which is the only
 * interaction that matters for the habit.
 */

import { useEffect, useState } from 'react';
import { useNavigation } from '../state/navigation';
import { useAppActions } from '../state/store';
import { DarkButton } from '../ui/components';
import { ArrowRight } from '../ui/icons';
import { listCheckIns, listTargets, type FaceTarget } from '../face/store';
import { headlineFor } from '../face/trend';
import { byUrgency, cadenceFor, type Cadence } from '../face/cadence';
import styles from './TodayTrackers.module.css';

interface Row {
  readonly target: FaceTarget;
  readonly headline: string;
  readonly lastAt: number | null;
  readonly count: number;
  readonly cadence: Cadence;
}

function sinceLabel(at: number | null, now: number): string {
  if (at === null) return 'Not started';
  const days = Math.floor((now - at) / 86_400_000);
  if (days <= 0) return 'Checked in today';
  if (days === 1) return 'Yesterday';
  return `${String(days)} days ago`;
}

export function TodayTrackers() {
  const actions = useAppActions();
  const { go, goFaceTarget } = useNavigation();
  const [rows, setRows] = useState<Row[] | null>(null);

  useEffect(() => {
    void (async () => {
      const vault = actions.vault();
      if (!vault?.isOpen) return;
      const targets = await listTargets(vault);
      const built = await Promise.all(
        targets.map(async (target): Promise<Row> => {
          const checkIns = await listCheckIns(vault, target.id);

          return {
            target,
            headline: headlineFor(checkIns, target.label),
            lastAt: checkIns[checkIns.length - 1]?.at ?? null,
            count: checkIns.length,
            cadence: cadenceFor(target, checkIns, Date.now()),
          };
        }),
      );
      // Whatever wants attention goes first: an untouched tracker, then one
      // that is due. A list ordered by creation date buries the thing the
      // user actually opened the app to do.
      setRows([...built].sort((x, y) => byUrgency(x.cadence, y.cadence)));
    })();
  }, [actions]);

  // Still loading: show nothing rather than flashing an empty state that is
  // about to be replaced.
  if (rows === null) return null;

  if (rows.length === 0) {
    return (
      <section className={styles.block} aria-label="Start tracking">
        <div className={styles.label}>Watching</div>
        <div className={styles.empty}>
          <p className={styles.emptyText}>
            Name something you want to keep an eye on — “my acne”, “under-eye puffiness”. Your first
            selfie becomes the baseline, and every later one is compared against it.
          </p>
          <DarkButton
            onClick={() => {
              go('faceCheck');
            }}
          >
            Start tracking something
          </DarkButton>
        </div>
      </section>
    );
  }

  const now = Date.now();

  return (
    <section className={styles.block} aria-label="What you are watching">
      <div className={styles.label}>Watching</div>
      {rows.map((row) => (
        <button
          key={row.target.id}
          type="button"
          className={styles.row}
          onClick={() => {
            goFaceTarget(row.target.id);
          }}
        >
          <span className={styles.text}>
            <span className={styles.name}>{row.target.label}</span>
            <span className={styles.headline}>{row.headline}</span>
            <span className={styles.meta}>
              {sinceLabel(row.lastAt, now)}
              {row.cadence.state !== 'no-baseline' && ` · ${row.cadence.label}`}
            </span>
          </span>
          <ArrowRight />
        </button>
      ))}
      <DarkButton
        onClick={() => {
          go('faceCheck');
        }}
      >
        Check in
      </DarkButton>
    </section>
  );
}
