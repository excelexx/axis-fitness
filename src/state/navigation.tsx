/**
 * Navigation. Ten screens, one stack, and the module-aware tab rule from the
 * handoff: the Body and Face tabs land on the dashboard or the empty state
 * depending on whether that module has been started. Capture and readout keep
 * their owning module selected; the Body-only timeline keeps Body selected.
 */

import { createContext, useCallback, useContext, useMemo, useState, type ReactNode } from 'react';
import type { ModuleId } from '../domain/types';

export const SCREENS = [
  'today',
  'chat',
  'bodyEmpty',
  'capture',
  'readout',
  'bodyDash',
  'timeline',
  'faceEmpty',
  'faceDash',
  'faceCheck',
  'profile',
] as const;

export type ScreenId = (typeof SCREENS)[number];

export type TabId = 'today' | 'body' | 'face' | 'profile';

/** Which tab a screen belongs to. Capture/readout are refined by captureModule in the shell. */
export const SCREEN_TAB: Record<ScreenId, TabId | null> = {
  today: 'today',
  chat: null,
  bodyEmpty: 'body',
  capture: 'body',
  readout: 'body',
  bodyDash: 'body',
  timeline: 'body',
  faceEmpty: 'face',
  faceDash: 'face',
  faceCheck: 'face',
  profile: 'profile',
};

export interface CaptureRequest {
  readonly module: ModuleId;
}

interface Navigation {
  readonly screen: ScreenId;
  readonly captureModule: ModuleId;
  /**
   * Which face tracker the check-in screen should open, when the user came
   * from a specific row rather than from the tab. Null means "whichever was
   * last open", which is the right default for the tab itself.
   */
  readonly faceTargetId: string | null;
  readonly go: (screen: ScreenId) => void;
  readonly goCapture: (module: ModuleId) => void;
  readonly goModule: (module: ModuleId, started: boolean) => void;
  /** Open the check-in screen on one named tracker. */
  readonly goFaceTarget: (targetId: string) => void;
}

const NavigationContext = createContext<Navigation | null>(null);

export function NavigationProvider({
  children,
  initial = 'today',
}: {
  children: ReactNode;
  initial?: ScreenId;
}) {
  const [screen, setScreen] = useState<ScreenId>(initial);
  const [captureModule, setCaptureModule] = useState<ModuleId>('body');
  const [faceTargetId, setFaceTargetId] = useState<string | null>(null);

  const go = useCallback((next: ScreenId) => {
    // Leaving a stale target id set would silently hijack the next visit to
    // the check-in screen from the tab.
    if (next !== 'faceCheck') setFaceTargetId(null);
    setScreen(next);
  }, []);

  const goFaceTarget = useCallback((targetId: string) => {
    setFaceTargetId(targetId);
    setScreen('faceCheck');
  }, []);

  const goCapture = useCallback((module: ModuleId) => {
    setCaptureModule(module);
    setScreen('capture');
  }, []);

  const goModule = useCallback((module: ModuleId, started: boolean) => {
    if (module === 'body') setScreen(started ? 'bodyDash' : 'bodyEmpty');
    // Face is the MVP surface now: the tab goes straight to the check-in loop
    // rather than the old measured-metrics dashboard.
    else {
      // The tab means "my trackers", not any particular one.
      setFaceTargetId(null);
      setScreen('faceCheck');
    }
  }, []);

  const value = useMemo<Navigation>(
    () => ({ screen, captureModule, faceTargetId, go, goCapture, goModule, goFaceTarget }),
    [screen, captureModule, faceTargetId, go, goCapture, goModule, goFaceTarget],
  );

  return <NavigationContext.Provider value={value}>{children}</NavigationContext.Provider>;
}

export function useNavigation(): Navigation {
  const navigation = useContext(NavigationContext);
  if (!navigation) throw new Error('useNavigation must be used inside <NavigationProvider>');
  return navigation;
}
