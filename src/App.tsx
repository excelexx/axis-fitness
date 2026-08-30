import { useAppActions, useAppState, AppProvider } from './state/store';
import { NavigationProvider, useNavigation } from './state/navigation';
import { useAutoLock } from './state/useAutoLock';
import { seedSampleHistory } from './sample/history';
import { Shell } from './ui/Shell';
import { LockScreen, SetupScreen } from './screens/Gate';
import { TodayScreen } from './screens/Today';
import { ChatScreen } from './screens/Chat';
import { ModuleEmptyScreen } from './screens/ModuleEmpty';
import { CaptureScreen } from './screens/Capture';
import { ReadoutScreen } from './screens/Readout';
import { DashboardScreen } from './screens/Dashboard';
import { TimelineScreen } from './screens/Timeline';
import { SkinScreen } from './screens/Skin';
import { ProfileScreen } from './screens/Profile';

export function App() {
  return (
    <AppProvider seedSampleHistory={seedSampleHistory}>
      <NavigationProvider>
        <Root />
      </NavigationProvider>
    </AppProvider>
  );
}

function Root() {
  const { phase, data } = useAppState();
  const actions = useAppActions();
  const { screen } = useNavigation();

  useAutoLock({
    enabled: phase === 'ready',
    minutes: data.settings.autoLockMinutes,
    lockOnHide: data.settings.lockOnHide,
    onLock: actions.lock,
  });

  if (phase === 'loading') {
    return <Shell tabs={false}>{null}</Shell>;
  }
  if (phase === 'setup') {
    return (
      <Shell tabs={false}>
        <SetupScreen />
      </Shell>
    );
  }
  if (phase === 'locked') {
    return (
      <Shell tabs={false}>
        <LockScreen />
      </Shell>
    );
  }

  return <Shell dark={screen === 'capture'}>{renderScreen(screen)}</Shell>;
}

function renderScreen(screen: ReturnType<typeof useNavigation>['screen']) {
  switch (screen) {
    case 'today':
      return <TodayScreen />;
    case 'chat':
      return <ChatScreen />;
    case 'bodyEmpty':
      return <ModuleEmptyScreen module="body" />;
    case 'faceEmpty':
      return <ModuleEmptyScreen module="face" />;
    case 'capture':
      return <CaptureScreen />;
    case 'readout':
      return <ReadoutScreen />;
    case 'bodyDash':
      return <DashboardScreen module="body" />;
    case 'faceDash':
      return <DashboardScreen module="face" />;
    case 'skin':
      return <SkinScreen />;
    case 'timeline':
      return <TimelineScreen />;
    case 'profile':
      return <ProfileScreen />;
  }
}
