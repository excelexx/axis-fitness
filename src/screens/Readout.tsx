/**
 * Post-scan readout: what was just measured, how much to trust it, and what it
 * means in the context of the goal.
 *
 * The confidence figure is the frame-quality score from the analysis, not a
 * flourish, and the interpretation paragraph can only make claims the series
 * maths supports.
 */

import { METRICS, formatMetric } from '../domain/metrics';
import { readoutFor } from '../domain/readout';
import { adherence, seriesFor, slopePerWeek } from '../domain/series';
import { formatClock } from '../domain/time';
import type { MetricId } from '../domain/types';
import { useNavigation } from '../state/navigation';
import { useAppState } from '../state/store';
import { PrimaryButton, QuietButton } from '../ui/components';
import { Screen } from '../ui/Shell';
import { desiredDirection, metricView } from './derive';
import styles from './Readout.module.css';
import { cx, moduleClass } from '../ui/cx';

export function ReadoutScreen() {
  const { data, lastScan, lastWarnings } = useAppState();
  const { go } = useNavigation();

  if (!lastScan) {
    return (
      <Screen className={styles.readout} label="Readout">
        <p className={styles.empty}>
          No scan has been recorded in this session yet. Capture one and its measurements appear
          here.
        </p>
        <div className={styles.actions}>
          <div className={styles.actionsGrow}>
            <QuietButton
              onClick={() => {
                go('today');
              }}
            >
              Back to today
            </QuietButton>
          </div>
        </div>
      </Screen>
    );
  }

  const module = lastScan.module;
  const moduleScans = data.scans.filter((scan) => scan.module === module);
  const startedAt = data.modules[module].startedAt;
  const dayNumber = adherence(moduleScans, lastScan.capturedAt, startedAt).dayNumber;

  const measured = (Object.keys(lastScan.values) as MetricId[])
    .filter((metric) => METRICS[metric].module === module)
    .sort((a, b) => rank(a) - rank(b));

  const interpretation = readoutFor(module, data.scans, data.goals, lastScan.capturedAt);
  const headline = measured.find((metric) => METRICS[metric].derivedFrom !== undefined);
  const slope = headline
    ? slopePerWeek(seriesFor(moduleScans, headline), 7, lastScan.capturedAt)
    : undefined;

  return (
    <Screen className={cx(styles.readout, moduleClass(module))} label="Scan readout">
      <div className={styles.overline}>Scan complete · {formatClock(lastScan.capturedAt)}</div>

      <div className={styles.head}>
        <h1 className={styles.title}>
          Day {dayNumber}
          <br />
          measurements
        </h1>
        <div className={styles.confidence}>
          <div className={styles.confidenceValue}>{Math.round(lastScan.confidence * 100)}%</div>
          <div className={styles.confidenceLabel}>confidence</div>
        </div>
      </div>

      <div className={styles.rows}>
        {measured.map((metric) => {
          const view = metricView(metric, moduleScans, data.goals, 30, lastScan.capturedAt);
          const derived = METRICS[metric].derivedFrom !== undefined;
          const wanted = desiredDirection(metric, data.goals);
          const rowClass = derived
            ? cx(styles.row, styles.rowInk)
            : wanted === 'increase'
              ? cx(styles.row, styles.rowTint)
              : styles.row;

          return (
            <div key={metric} className={rowClass}>
              <span className={styles.rowLabel}>{METRICS[metric].label}</span>
              <span className={styles.rowRight}>
                <span
                  className={derived ? cx(styles.rowValue, styles.rowValueAccent) : styles.rowValue}
                >
                  {formatMetric(metric, view.value)}
                </span>
                <span
                  className={styles.rowDelta}
                  style={{ color: derived ? 'var(--accent-light)' : view.colour }}
                >
                  {view.deltaFormatted}
                </span>
              </span>
            </div>
          );
        })}
      </div>

      <p className={styles.interpretation}>
        {interpretation.headline}
        {interpretation.detail ? ` ${interpretation.detail}` : ''}
        {slope !== undefined && headline
          ? ` The seven-day slope is ${formatMetric(headline, slope)} a week.`
          : ''}
      </p>

      {lastWarnings.length > 0 ? (
        <div className={styles.warnings}>
          {lastWarnings.map((warning) => (
            <div key={warning} className={styles.warning}>
              {warning}
            </div>
          ))}
        </div>
      ) : null}

      <div className={styles.actions}>
        <div className={styles.actionsGrow}>
          <PrimaryButton
            onClick={() => {
              go(module === 'body' ? 'bodyDash' : 'faceDash');
            }}
          >
            See the trend
          </PrimaryButton>
        </div>
        <QuietButton
          onClick={() => {
            go('today');
          }}
        >
          Done
        </QuietButton>
      </div>
    </Screen>
  );
}

/** Measured values first, the derived index last — as the design orders them. */
function rank(metric: MetricId): number {
  return METRICS[metric].derivedFrom === undefined ? 0 : 1;
}
