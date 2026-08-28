/**
 * Icons, drawn as inline SVG. The prototype typed them as characters (→ ✓ ▶),
 * which depends on whatever glyph the fallback font happens to have; these are
 * geometry, so they render identically everywhere and scale with the box they
 * sit in. Each takes its colour from `currentColor`.
 */

interface IconProps {
  readonly size?: number | undefined;
  readonly className?: string | undefined;
}

export function ArrowRight({ size = 22, className }: IconProps) {
  return (
    <svg
      className={className}
      width={size}
      height={size}
      viewBox="0 0 24 24"
      fill="none"
      stroke="currentColor"
      strokeWidth="2.6"
      strokeLinecap="round"
      strokeLinejoin="round"
      aria-hidden="true"
    >
      <path d="M4 12h15M13 6l6 6-6 6" />
    </svg>
  );
}

export function Check({ size = 16, className }: IconProps) {
  return (
    <svg
      className={className}
      width={size}
      height={size}
      viewBox="0 0 24 24"
      fill="none"
      stroke="currentColor"
      strokeWidth="3"
      strokeLinecap="round"
      strokeLinejoin="round"
      aria-hidden="true"
    >
      <path d="M4 12.5l5.5 5.5L20 6.5" />
    </svg>
  );
}

export function Play({ size = 14, className }: IconProps) {
  return (
    <svg
      className={className}
      width={size}
      height={size}
      viewBox="0 0 24 24"
      fill="currentColor"
      aria-hidden="true"
    >
      <path d="M7 4.5l13 7.5-13 7.5z" />
    </svg>
  );
}

export function Plus({ size = 24, className }: IconProps) {
  return (
    <svg
      className={className}
      width={size}
      height={size}
      viewBox="0 0 24 24"
      fill="none"
      stroke="currentColor"
      strokeWidth="3"
      strokeLinecap="round"
      aria-hidden="true"
    >
      <path d="M12 5v14M5 12h14" />
    </svg>
  );
}

export function ArrowUp({ size = 18, className }: IconProps) {
  return (
    <svg
      className={className}
      width={size}
      height={size}
      viewBox="0 0 24 24"
      fill="none"
      stroke="currentColor"
      strokeWidth="2.8"
      strokeLinecap="round"
      strokeLinejoin="round"
      aria-hidden="true"
    >
      <path d="M12 20V5M6 11l6-6 6 6" />
    </svg>
  );
}

export function Trend({ direction, size = 14 }: { direction: 'up' | 'down'; size?: number }) {
  return (
    <svg
      width={size}
      height={size}
      viewBox="0 0 24 24"
      fill="none"
      stroke="currentColor"
      strokeWidth="3"
      strokeLinecap="round"
      strokeLinejoin="round"
      aria-hidden="true"
    >
      {direction === 'up' ? <path d="M12 19V6M6 12l6-6 6 6" /> : <path d="M12 5v13M6 12l6 6 6-6" />}
    </svg>
  );
}

/** The five tab glyphs. Solid fills that take the state colour directly. */
export function TabGlyph({ tab }: { tab: 'today' | 'body' | 'face' | 'profile' }) {
  const common = { width: 20, height: 20, viewBox: '0 0 20 20', 'aria-hidden': true } as const;
  switch (tab) {
    case 'today':
      return (
        <svg {...common} fill="currentColor">
          <rect width="20" height="20" rx="6" />
        </svg>
      );
    case 'body':
      return (
        <svg {...common} fill="currentColor">
          <circle cx="10" cy="10" r="10" />
        </svg>
      );
    case 'face':
      return (
        <svg {...common} fill="currentColor">
          <path d="M0 8a8 8 0 0116 0v3a8 8 0 01-16 0z" transform="translate(2 0)" />
        </svg>
      );
    case 'profile':
      return (
        <svg {...common} fill="none" stroke="currentColor" strokeWidth="4">
          <circle cx="10" cy="10" r="8" />
        </svg>
      );
  }
}
