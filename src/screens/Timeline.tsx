/**
 * Photo timeline — the first frame against the latest one, and every frame
 * since.
 *
 * Photographs live encrypted in the vault; each tile decrypts on demand and its
 * object URL is revoked when the tile goes away. Scans recorded without a
 * photograph (the sample history, or a session with photo storage turned off)
 * show a placeholder rather than a broken image, because the measurement is
 * still real even when the frame was not kept.
 */

import { useEffect, useState } from 'react';
import { formatMetric } from '../domain/metrics';
import { changeOverWindow, seriesFor } from '../domain/series';
import { daysBetween, formatShortDate } from '../domain/time';
import type { FrameRef, Scan } from '../domain/types';
import { useAppState } from '../state/store';
import { usePhoto } from '../state/usePhoto';
import { Overline } from '../ui/components';
import { Play } from '../ui/icons';
import { Screen } from '../ui/Shell';
import styles from './Timeline.module.css';
import { cx, moduleClass } from '../ui/cx';

export function TimelineScreen() {
  const { data } = useAppState();
  const scans = data.scans.filter((scan) => scan.module === 'body');
  const [playhead, setPlayhead] = useState<number | null>(null);

  const first = scans[0];
  const latest = scans.at(-1);
  const frames = scans.flatMap((scan) => scan.frames.map((frame) => ({ scan, frame })));
  const pose = first?.frames[0]?.pose ?? 'rear';

  useEffect(() => {
    if (playhead === null) return;
    if (playhead >= frames.length - 1) {
      const stop = window.setTimeout(() => {
        setPlayhead(null);
      }, 600);
      return () => {
        window.clearTimeout(stop);
      };
    }
    const timer = window.setTimeout(() => {
      setPlayhead(playhead + 1);
    }, 160);
    return () => {
      window.clearTimeout(timer);
    };
  }, [playhead, frames.length]);

  if (!first || !latest || scans.length < 2) {
    return (
      <Screen className={cx(styles.timeline, moduleClass('body'))} label="Photo timeline">
        <header className={styles.header}>
          <h1 className={styles.title}>Compare</h1>
        </header>
        <p className={styles.blank}>
          Two scans are needed before there is anything to compare. The first one sets the baseline.
        </p>
      </Screen>
    );
  }

  const calfChange = changeOverWindow(seriesFor(scans, 'calfLeft'), 3650) ?? 0;
  const waistChange = changeOverWindow(seriesFor(scans, 'waist'), 3650) ?? 0;
  const days = daysBetween(first.capturedAt, latest.capturedAt) + 1;
  const playing = playhead !== null;
  const displayed = playing ? frames[playhead] : undefined;

  return (
    <Screen className={cx(styles.timeline, moduleClass('body'))} label="Photo timeline">
      <header className={styles.header}>
        <h1 className={styles.title}>Compare</h1>
        <span className={styles.pill}>{titleCase(pose)} view</span>
      </header>

      <div className={styles.pair}>
        <FramePane
          scan={first}
          frame={first.frames[0]}
          metricValue={formatMetric('calfLeft', seriesFor(scans, 'calfLeft')[0]?.value)}
        />
        <FramePane
          scan={displayed?.scan ?? latest}
          frame={displayed?.frame ?? latest.frames[0]}
          metricValue={formatMetric('calfLeft', (displayed?.scan ?? latest).values.calfLeft)}
          latest
        />
      </div>

      <button
        type="button"
        className={styles.summary}
        onClick={() => {
          setPlayhead(playing ? null : 0);
        }}
        disabled={frames.length < 2}
      >
        <span>
          <span className={styles.summaryTitle}>
            {formatMetric('calfLeft', Math.abs(calfChange))} cm calf ·{' '}
            {waistChange <= 0 ? '−' : '+'}
            {formatMetric('waist', Math.abs(waistChange))} waist
          </span>
          <span className={styles.summarySub}>
            across {days} days
            {frames.length < 2 ? ' · no frames stored' : playing ? ' · playing' : ''}
          </span>
        </span>
        <span className={styles.play}>
          <Play size={14} />
        </span>
      </button>

      <div>
        <Overline muted>All frames</Overline>
        <div className={styles.grid}>
          {frames.length > 0
            ? frames.map((entry, index) => (
                <Thumb
                  key={entry.frame.id}
                  frame={entry.frame}
                  active={playing && index === playhead}
                />
              ))
            : scans.map((scan) => <Thumb key={scan.id} frame={undefined} active={false} />)}
        </div>
      </div>
    </Screen>
  );
}

function FramePane({
  scan,
  frame,
  metricValue,
  latest = false,
}: {
  scan: Scan;
  frame: FrameRef | undefined;
  metricValue: string;
  latest?: boolean;
}) {
  const url = usePhoto(frame?.blobId);
  return (
    <div>
      <div className={latest ? cx(styles.frame, styles.frameLatest) : styles.frame}>
        {url ? (
          <img className={styles.photo} src={url} alt={`Frame from ${scan.day}`} />
        ) : (
          <div className={styles.placeholder}>no photograph stored</div>
        )}
      </div>
      <div className={latest ? cx(styles.caption, styles.captionLatest) : styles.caption}>
        <span>{formatShortDate(scan.capturedAt)}</span>
        <span>{metricValue}</span>
      </div>
    </div>
  );
}

function Thumb({ frame, active }: { frame: FrameRef | undefined; active: boolean }) {
  const url = usePhoto(frame?.blobId);
  return (
    <div className={active ? cx(styles.thumb, styles.thumbActive) : styles.thumb}>
      {url ? <img className={styles.photo} src={url} alt="" /> : null}
    </div>
  );
}

function titleCase(value: string): string {
  return value.charAt(0).toUpperCase() + value.slice(1);
}
