import { useEffect, useRef } from 'react';

/**
 * Re-locks the vault after a period of inactivity, and immediately when the app
 * is hidden if the user asked for that.
 *
 * This is the control that makes the passphrase mean something in practice: a
 * phone handed to someone else, or left on a desk, should not still be showing
 * a year of body photographs. The timer is reset by real interaction only —
 * pointer, key, touch, scroll — so a page that merely sits open still locks.
 */
export function useAutoLock(options: {
  readonly enabled: boolean;
  readonly minutes: number;
  readonly lockOnHide: boolean;
  readonly onLock: () => void;
}): void {
  const { enabled, minutes, lockOnHide, onLock } = options;
  const onLockRef = useRef(onLock);
  onLockRef.current = onLock;

  useEffect(() => {
    if (!enabled) return;

    let timer = 0;
    const timeout = Math.max(60_000, minutes * 60_000);

    const arm = () => {
      window.clearTimeout(timer);
      timer = window.setTimeout(() => {
        onLockRef.current();
      }, timeout);
    };

    const onVisibility = () => {
      if (document.visibilityState === 'hidden' && lockOnHide) {
        onLockRef.current();
      } else if (document.visibilityState === 'visible') {
        arm();
      }
    };

    const events = ['pointerdown', 'keydown', 'touchstart', 'wheel'] as const;
    for (const event of events) window.addEventListener(event, arm, { passive: true });
    document.addEventListener('visibilitychange', onVisibility);
    arm();

    return () => {
      window.clearTimeout(timer);
      for (const event of events) window.removeEventListener(event, arm);
      document.removeEventListener('visibilitychange', onVisibility);
    };
  }, [enabled, minutes, lockOnHide]);
}
