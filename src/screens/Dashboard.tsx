/**
 * Body and Face dashboards. One component, two colour themes — the layouts are
 * the same skeleton in the design, and the only real differences are which
 * metric is the hero and what sits under the grid.
 *
 * The range control is not decorative: 30D / 90D / ALL re-bucket the chart and
 * re-compute every delta against that window.
 */

import { METRICS, formatMetric } from '../domain/metrics';
import { defaultHeadline } from '../domain/readout';
import { formatShortDate } from '../domain/time';
import type { MetricId, ModuleId, Scan } from '../domain/types';
import { useNavigation } from '../state/navigation';
import { useAppState } from '../state/store';
import { Axis, Bars, Grid2, MetricTile, Overline, Segmented } from '../ui/components';
import { ArrowRight } from '../ui/icons';
import { Screen } from '../ui/Shell';
import { chartBars, metricView } from './derive';
import styles from './Dashboard.module.css';
import { useState } from 'react';
import { cx, moduleClass } from '../ui/cx';

/** The subtitle under the timeline link, honest about scans without photographs. */
function frameSummary(scans: readonly Scan[]): string {
  const frames = scans.reduce((total, scan) => total + scan.frames.length, 0);
  if (frames === 0) return `${scans.length} scans · no frames stored`;
  return `${frames} frames · day 1 → today`;
}

/** The subtitle under the skin-analysis link, honest about scans without one. */
function skinSummary(scans: readonly Scan[]): string {
  const latest = [...scans].reverse().find((scan) => scan.face !== undefined);
  if (!latest?.face) return 'no reading yet — scan to build one';
  return `${latest.face.code} · type, signs and a plan`;
}

const RANGES = ['30D', '90D', 'ALL'] as const;
type Range = (typeof RANGES)[number];

const RANGE_DAYS: Record<Range, number> = { '30D': 30, '90D': 90, ALL: 3650 };

const GRID_METRICS: Record<ModuleId, readonly MetricId[]> = {
  body: ['calfLeft', 'calfRight', 'waist', 'shoulderWaistIndex'],
  face: ['lesionCount', 'rednessIndex', 'oilinessIndex', 'darkCircleIndex'],
};

export function DashboardScreen({ module }: { module: ModuleId }) {
  const { data } = useAppState();
  const { go } = useNavigation();
  const [range, setRange] = useState<Range>('30D');
  const now = Date.now();

  const scans = data.scans.filter((scan) => scan.module === module);
  const windowDays = RANGE_DAYS[range];
  const headline = defaultHeadline(module);
  const hero = metricView(headline, scans, data.goals, windowDays, now);
  const bars = chartBars(headline, scans, windowDays, 12, now);
  const first = scans[0];

  const goal = data.goals.find((entry) => entry.module === module && !entry.archived);
  const target = goal?.targets.find(
    (entry) => entry.value !== undefined && entry.metric === headline,
  );

  return (
    <Screen
      className={cx(styles.dash, moduleClass(module))}
      label={module === 'body' ? 'Body' : 'Face'}
    >
      <header className={styles.header}>
        <h1 className={styles.title}>{module === 'body' ? 'Body' : 'Face'}</h1>
        <Segmented options={RANGES} value={range} onChange={setRange} label="Range" />
      </header>

      {scans.length === 0 ? (
        <p className={styles.blank}>
          Nothing measured yet. The first scan sets the baseline; the trend starts on the third.
        </p>
      ) : (
        <>
          <div className={styles.hero}>
            <div className={styles.heroTop}>
              <div>
                <Overline>{METRICS[headline].label}</Overline>
                <div className={styles.heroValue}>
                  {formatMetric(headline, hero.value)}
                  {module === 'face' ? <span className={styles.heroUnit}>/100</span> : null}
                </div>
              </div>
              <div className={styles.heroChange}>
                <div className={styles.heroChangeValue}>{hero.percentFormatted}</div>
                <div className={styles.heroChangeLabel}>
                  {range === 'ALL' ? 'all time' : `${windowDays} days`}
                </div>
              </div>
            </div>

            <Bars values={bars} label={`${METRICS[headline].label} over ${range}`} />

            <Axis>
              <span>{first ? formatShortDate(first.capturedAt) : '—'}</span>
              {target?.value !== undefined ? (
                <span>target {formatMetric(headline, target.value)}</span>
              ) : null}
              <span>today</span>
            </Axis>
          </div>

          <Grid2>
            {GRID_METRICS[module].map((metric) => {
              const view = metricView(metric, scans, data.goals, windowDays, now);
              return (
                <MetricTile
                  key={metric}
                  label={METRICS[metric].short}
                  value={formatMetric(metric, view.value)}
                  unit={view.unitSuffix}
                  delta={view.windowChangeFormatted}
                  deltaColor={view.windowColour}
                />
              );
            })}
          </Grid2>

          {module === 'body' ? (
            <button
              type="button"
              className={styles.timelineLink}
              onClick={() => {
                go('timeline');
              }}
            >
              <span>
                <span className={styles.timelineTitle}>Photo timeline</span>
                <span className={styles.timelineSub}>{frameSummary(scans)}</span>
              </span>
              <span className={styles.timelineArrow}>
                <ArrowRight size={20} />
              </span>
            </button>
          ) : (
            <>
              <button
                type="button"
                className={styles.timelineLink}
                onClick={() => {
                  go('skin');
                }}
              >
                <span>
                  <span className={styles.timelineTitle}>Skin analysis</span>
                  <span className={styles.timelineSub}>{skinSummary(scans)}</span>
                </span>
                <span className={styles.timelineArrow}>
                  <ArrowRight size={20} />
                </span>
              </button>
              <LesionZones scans={scans} />
            </>
          )}
        </>
      )}
    </Screen>
  );
}

const ZONES = [
  { key: 'forehead', label: 'Fhd' },
  { key: 'cheeks', label: 'Chk' },
  { key: 'nose', label: 'Nos' },
  { key: 'jaw', label: 'Jaw' },
] as const;

/**
 * Lesions by zone, from the geometric split the face analysis recorded with the
 * scan. When a scan has no split — an older record, or frames the analysis
 * could not divide — the section says so rather than inventing a distribution.
 */
function LesionZones({ scans }: { scans: readonly Scan[] }) {
  const latest = scans.at(-1);
  const zones = latest?.zones;

  if (!zones) {
    return (
      <p className={styles.blank}>
        No zone split on the latest scan. It appears once a front frame has been captured.
      </p>
    );
  }

  const values = ZONES.map((zone) => zones[zone.key]);
  const max = Math.max(...values, 1);

  return (
    <div className={styles.section}>
      <div className={styles.sectionSpacer}>
        <Overline muted>Lesions by zone</Overline>
      </div>
      <div className={styles.zones}>
        {ZONES.map((zone, index) => {
          const value = values[index] ?? 0;
          const height = Math.max(10, (value / max) * 52);
          const tone =
            value === max ? styles.zoneBarHigh : value > max * 0.6 ? styles.zoneBarMid : '';
          return (
            <div key={zone.key} className={styles.zone}>
              <div className={cx(styles.zoneBar, tone)} style={{ height: `${height}px` }} />
              <span className={styles.zoneLabel}>
                {zone.label} {value}
              </span>
            </div>
          );
        })}
      </div>
    </div>
  );
}
