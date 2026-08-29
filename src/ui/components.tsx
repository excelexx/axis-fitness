/**
 * The shared vocabulary the ten screens are built from. Values come straight
 * from the handoff's token table — no borders and no shadows anywhere, with
 * separation done by fill colour alone.
 */

import type { CSSProperties, ReactNode } from 'react';
import styles from './components.module.css';
import { cx } from './cx';

export function Card({
  children,
  variant = 'surface',
  className,
  onClick,
  label,
}: {
  children: ReactNode;
  variant?: 'surface' | 'accent' | 'tint' | 'ink' | undefined;
  className?: string | undefined;
  onClick?: () => void;
  label?: string | undefined;
}) {
  const variantClass = {
    surface: '',
    accent: styles.cardAccent,
    tint: styles.cardTint,
    ink: styles.cardInk,
  }[variant];
  const classes = [styles.card, variantClass, className].filter(Boolean).join(' ');

  if (onClick) {
    return (
      <button type="button" className={classes} onClick={onClick} aria-label={label}>
        {children}
      </button>
    );
  }
  return <div className={classes}>{children}</div>;
}

export function SectionLabel({ children }: { children: ReactNode }) {
  return <div className={styles.sectionLabel}>{children}</div>;
}

export function Overline({ children, muted = false }: { children: ReactNode; muted?: boolean }) {
  return <div className={muted ? styles.overlineMuted : styles.overline}>{children}</div>;
}

export function ScreenTitle({ children }: { children: ReactNode }) {
  return <h1 className={styles.title}>{children}</h1>;
}

export function Paragraph({ children }: { children: ReactNode }) {
  return <p className={styles.paragraph}>{children}</p>;
}

export function Chip({ children }: { children: ReactNode }) {
  return <span className={styles.chip}>{children}</span>;
}

export function ChipRow({ children }: { children: ReactNode }) {
  return <div className={styles.chipRow}>{children}</div>;
}

export function PrimaryButton({
  children,
  onClick,
  disabled,
  type = 'button',
}: {
  children: ReactNode;
  onClick?: () => void;
  disabled?: boolean | undefined;
  type?: 'button' | 'submit' | undefined;
}) {
  return (
    <button
      type={type === 'submit' ? 'submit' : 'button'}
      className={styles.primaryButton}
      onClick={onClick}
      disabled={disabled}
    >
      {children}
    </button>
  );
}

export function DarkButton({ children, onClick }: { children: ReactNode; onClick?: () => void }) {
  return (
    <button type="button" className={styles.darkButton} onClick={onClick}>
      {children}
    </button>
  );
}

export function QuietButton({
  children,
  onClick,
  disabled,
}: {
  children: ReactNode;
  onClick?: () => void;
  disabled?: boolean | undefined;
}) {
  return (
    <button type="button" className={styles.quietButton} onClick={onClick} disabled={disabled}>
      {children}
    </button>
  );
}

export function TextButton({ children, onClick }: { children: ReactNode; onClick?: () => void }) {
  return (
    <button type="button" className={styles.textButton} onClick={onClick}>
      {children}
    </button>
  );
}

export function Segmented<T extends string>({
  options,
  value,
  onChange,
  label,
}: {
  options: readonly T[];
  value: T;
  onChange: (next: T) => void;
  label: string;
}) {
  return (
    <div className={styles.segmented} role="group" aria-label={label}>
      {options.map((option) => (
        <button
          key={option}
          type="button"
          aria-pressed={option === value}
          className={option === value ? cx(styles.segment, styles.segmentActive) : styles.segment}
          onClick={() => {
            onChange(option);
          }}
        >
          {option}
        </button>
      ))}
    </div>
  );
}

export function ProgressBar({ percent, label }: { percent: number; label: string }) {
  const clamped = Math.min(100, Math.max(0, percent));
  return (
    <div
      className={styles.progressTrack}
      role="progressbar"
      aria-valuenow={Math.round(clamped)}
      aria-valuemin={0}
      aria-valuemax={100}
      aria-label={label}
    >
      <div className={styles.progressFill} style={{ width: `${clamped}%` }} />
    </div>
  );
}

/**
 * The hero bar chart. Opacity ramps with recency exactly as the design
 * specifies — the oldest bars sit back, today's is solid white.
 */
export function Bars({ values, label }: { values: readonly number[]; label: string }) {
  const count = values.length;
  return (
    <div className={styles.bars} role="img" aria-label={label}>
      {values.map((value, index) => {
        const recency = count <= 1 ? 1 : index / (count - 1);
        const opacity = 0.35 + recency ** 2 * 0.65;
        const style: CSSProperties = {
          height: `${Math.max(6, Math.min(100, value * 100))}%`,
          background: `rgb(255 255 255 / ${Math.round(opacity * 100)}%)`,
        };
        return <div key={index} className={styles.bar} style={style} />;
      })}
    </div>
  );
}

export function Axis({ children }: { children: ReactNode }) {
  return <div className={styles.axis}>{children}</div>;
}

export function StatTile({
  label,
  value,
  delta,
  deltaColor,
  tinted = false,
  valueColor,
}: {
  label: string;
  value: string;
  delta?: string | undefined;
  deltaColor?: string | undefined;
  tinted?: boolean | undefined;
  valueColor?: string | undefined;
}) {
  return (
    <div
      className={styles.statTile}
      style={tinted ? { background: 'var(--accent-tint)' } : undefined}
    >
      <div className={styles.statLabel} style={tinted ? { color: 'var(--face-mid)' } : undefined}>
        {label}
      </div>
      <div className={styles.statValue} style={valueColor ? { color: valueColor } : undefined}>
        {value}
      </div>
      {delta ? (
        <div className={styles.statDelta} style={deltaColor ? { color: deltaColor } : undefined}>
          {delta}
        </div>
      ) : null}
    </div>
  );
}

export function MetricTile({
  label,
  value,
  unit,
  delta,
  deltaColor,
}: {
  label: string;
  value: string;
  unit?: string | undefined;
  delta?: string | undefined;
  deltaColor?: string | undefined;
}) {
  return (
    <div className={styles.metricTile}>
      <div className={styles.metricLabel}>{label}</div>
      <div className={styles.metricValue}>
        {value}
        {unit ? <span className={styles.metricUnit}>{unit}</span> : null}
      </div>
      {delta ? (
        <div className={styles.metricDelta} style={deltaColor ? { color: deltaColor } : undefined}>
          {delta}
        </div>
      ) : null}
    </div>
  );
}

export function StepRow({
  index,
  title,
  children,
}: {
  index: number;
  title: string;
  children: ReactNode;
}) {
  return (
    <div className={styles.stepRow}>
      <span className={styles.stepNumber}>{index}</span>
      <div>
        <div className={styles.stepTitle}>{title}</div>
        <div className={styles.stepText}>{children}</div>
      </div>
    </div>
  );
}

export function Stack({ children, className }: { children: ReactNode; className?: string }) {
  return (
    <div className={className ? cx(styles.rowStack, className) : styles.rowStack}>{children}</div>
  );
}

export function Grid2({ children }: { children: ReactNode }) {
  return <div className={styles.grid2}>{children}</div>;
}

export function Notice({ children }: { children: ReactNode }) {
  return <div className={styles.notice}>{children}</div>;
}
