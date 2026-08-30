/**
 * Navigation. Ten screens, one stack, and the module-aware tab rule from the
 * handoff: the Body and Face tabs land on the dashboard or the empty state
 * depending on whether that module has been started, and the capture, readout
 * and timeline screens all keep the Body tab lit.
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
  'skin',
  'profile',
] as const;

export type ScreenId = (typeof SCREENS)[number];

export type TabId = 'today' | 'body' | 'face' | 'profile';

/** Which tab a screen belongs to. */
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
  skin: 'face',
  profile: 'profile',
};

export interface CaptureRequest {
  readonly module: ModuleId;
}

interface Navigation {
  readonly screen: ScreenId;
  readonly captureModule: ModuleId;
  readonly go: (screen: ScreenId) => void;
  readonly goCapture: (module: ModuleId) => void;
  readonly goModule: (module: ModuleId, started: boolean) => void;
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

  const go = useCallback((next: ScreenId) => {
    setScreen(next);
  }, []);

  const goCapture = useCallback((module: ModuleId) => {
    setCaptureModule(module);
    setScreen('capture');
  }, []);

  const goModule = useCallback((module: ModuleId, started: boolean) => {
    if (module === 'body') setScreen(started ? 'bodyDash' : 'bodyEmpty');
    else setScreen(started ? 'faceDash' : 'faceEmpty');
  }, []);

  const value = useMemo<Navigation>(
    () => ({ screen, captureModule, go, goCapture, goModule }),
    [screen, captureModule, go, goCapture, goModule],
  );

  return <NavigationContext.Provider value={value}>{children}</NavigationContext.Provider>;
}

export function useNavigation(): Navigation {
  const navigation = useContext(NavigationContext);
  if (!navigation) throw new Error('useNavigation must be used inside <NavigationProvider>');
  return navigation;
}
