import { useEffect, useState, type ReactNode } from 'react';
import { formatClock } from '../domain/time';
import { useAppState } from '../state/store';
import { SCREEN_TAB, useNavigation, type TabId } from '../state/navigation';
import { Plus, TabGlyph } from './icons';
import styles from './Shell.module.css';
import { cx } from './cx';

/**
 * The device canvas: status bar, the screen, and the tab bar. Every screen
 * renders into the middle and scrolls there, so the frame itself never moves.
 */
export function Shell({
  children,
  dark = false,
  tabs = true,
}: {
  children: ReactNode;
  dark?: boolean | undefined;
  /** The setup and lock screens stand outside the app's navigation. */
  tabs?: boolean | undefined;
}) {
  return (
    // A dark screen needs a dark canvas behind it, or the white status-bar text
    // is drawn on white.
    <div className={cx(styles.frame, dark && styles.frameDark)}>
      <StatusBar dark={dark} />
      <div className={styles.content}>{children}</div>
      {tabs ? <TabBar /> : null}
    </div>
  );
}

/** A real clock, not the 9:41 of the mock. */
function StatusBar({ dark }: { dark: boolean }) {
  const [now, setNow] = useState(() => new Date());

  useEffect(() => {
    const timer = window.setInterval(() => {
      setNow(new Date());
    }, 30_000);
    return () => {
      window.clearInterval(timer);
    };
  }, []);

  return (
    <div className={dark ? cx(styles.statusBar, styles.dark) : styles.statusBar}>
      <span>{formatClock(now)}</span>
      <div className={styles.statusIcons}>
        <div className={styles.signal} />
        <div className={styles.battery}>
          <div className={styles.batteryFill} style={{ width: '70%' }} />
        </div>
      </div>
    </div>
  );
}

const TABS: readonly { id: TabId; label: string }[] = [
  { id: 'today', label: 'Today' },
  { id: 'body', label: 'Body' },
  { id: 'face', label: 'Face' },
  { id: 'profile', label: 'You' },
];

function TabBar() {
  const { screen, go, goModule } = useNavigation();
  const { data } = useAppState();
  const active = SCREEN_TAB[screen];

  const openTab = (tab: TabId) => {
    if (tab === 'today') go('today');
    else if (tab === 'profile') go('profile');
    else goModule(tab, data.modules[tab].started);
  };

  const [today, body, face, profile] = TABS;

  return (
    <nav className={styles.tabBar} aria-label="Main">
      {[today, body].map((tab) => (
        <TabButton key={tab?.id} tab={tab} active={active} onOpen={openTab} />
      ))}
      <div className={styles.tabCentre}>
        <button
          type="button"
          className={styles.centreButton}
          onClick={() => {
            // The most prominent control in the app does the app's main
            // thing. It used to open the measured-metrics goal parser, which
            // is a different product reached from the Body tab.
            go('faceCheck');
          }}
          aria-label="Track something new"
        >
          <Plus size={24} />
        </button>
      </div>
      {[face, profile].map((tab) => (
        <TabButton key={tab?.id} tab={tab} active={active} onOpen={openTab} />
      ))}
    </nav>
  );
}

function TabButton({
  tab,
  active,
  onOpen,
}: {
  tab: { id: TabId; label: string } | undefined;
  active: TabId | null;
  onOpen: (tab: TabId) => void;
}) {
  if (!tab) return null;
  return (
    <button
      type="button"
      className={styles.tab}
      aria-current={active === tab.id ? 'page' : undefined}
      onClick={() => {
        onOpen(tab.id);
      }}
    >
      <TabGlyph tab={tab.id} />
      <span className={styles.tabLabel}>{tab.label}</span>
    </button>
  );
}

/** The scrolling body of a screen, with the design's 18px gutters. */
export function Screen({
  children,
  className,
  label,
}: {
  children: ReactNode;
  className?: string | undefined;
  label: string;
}) {
  return (
    <section
      className={className ? cx(styles.screen, className) : styles.screen}
      aria-label={label}
    >
      {children}
    </section>
  );
}
