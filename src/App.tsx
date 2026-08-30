import { useEffect } from 'react';
import { AuthProvider, useAuthState } from './auth/AuthContext';
import { getDefaultAuthClient } from './auth/firebaseClient';
import type { AuthClient, AuthUser } from './auth/types';
import { DashboardScreen } from './screens/Dashboard';
import { FaceCheckScreen } from './screens/FaceCheck';
import { RestoringScreen, StorageFailureScreen, WelcomeScreen } from './screens/Gate';
import { ModuleEmptyScreen } from './screens/ModuleEmpty';
import { ProfileScreen } from './screens/Profile';
import { ReadoutScreen } from './screens/Readout';
import { TimelineScreen } from './screens/Timeline';
import { TodayScreen } from './screens/Today';
import { CaptureScreen } from './screens/Capture';
import { ChatScreen } from './screens/Chat';
import { NavigationProvider, useNavigation } from './state/navigation';
import { AppProvider, useAppState } from './state/store';
import { requestPersistence } from './storage/durability';
import { Shell } from './ui/Shell';

export function App({ authClient = getDefaultAuthClient() }: { authClient?: AuthClient }) {
  return (
    <AuthProvider client={authClient}>
      <AccountEntrance />
    </AuthProvider>
  );
}

function AccountEntrance() {
  const auth = useAuthState();

  if (auth.status === 'restoring') {
    return (
      <Shell tabs={false}>
        <RestoringScreen />
      </Shell>
    );
  }

  if (!auth.user) {
    return (
      <Shell tabs={false}>
        <WelcomeScreen />
      </Shell>
    );
  }

  // Firebase can publish account A -> account B directly (for example after
  // another tab changes the persisted session). The key makes the account
  // boundary synchronous: no reducer state, navigation, or open store from A
  // survives even one render under B's identity.
  return <SignedInApp key={auth.user.id} account={auth.user} />;
}

function SignedInApp({ account }: { account: AuthUser }) {
  return (
    <AppProvider account={account}>
      <NavigationProvider>
        <SignedInRoot />
      </NavigationProvider>
    </AppProvider>
  );
}

function SignedInRoot() {
  const { phase, error } = useAppState();
  const { screen } = useNavigation();

  // Ask the browser to retain this origin's storage. The current account owns
  // one local partition and there is no server copy of scans or photographs.
  useEffect(() => {
    if (phase !== 'ready') return;
    void requestPersistence();
  }, [phase]);

  if (phase === 'loading') {
    return (
      <Shell tabs={false}>
        <RestoringScreen message="Opening your local history…" />
      </Shell>
    );
  }

  if (phase === 'failed') {
    return (
      <Shell tabs={false}>
        <StorageFailureScreen message={error} />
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
    case 'faceCheck':
      return <FaceCheckScreen />;
    case 'timeline':
      return <TimelineScreen />;
    case 'profile':
      return <ProfileScreen />;
  }
}
