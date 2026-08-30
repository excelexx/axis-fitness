/* eslint-disable react-refresh/only-export-components */

import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useRef,
  useState,
  type ReactNode,
} from 'react';
import { AuthCancelledError, type AuthClient, type AuthUser, type SignInProvider } from './types';

export type AuthStatus =
  | 'restoring'
  | 'signedOut'
  | 'signingIn'
  | 'signedIn'
  | 'signingOut'
  | 'deletingAccount';

export interface AuthState {
  readonly status: AuthStatus;
  readonly user: AuthUser | null;
  readonly error: string | null;
  readonly configurationError: string | null;
  readonly activeProvider: SignInProvider | null;
}

export interface AuthActions {
  signIn(provider: SignInProvider): Promise<void>;
  signOut(): Promise<void>;
  deleteAccount(cleanup: () => Promise<void>): Promise<boolean>;
  clearError(): void;
}

const StateContext = createContext<AuthState | null>(null);
const ActionsContext = createContext<AuthActions | null>(null);

export function AuthProvider({ children, client }: { children: ReactNode; client: AuthClient }) {
  const activeMutation = useRef<Promise<unknown> | null>(null);
  const signInInFlight = useRef(false);
  const suppressAuthEvents = useRef(false);
  const deferredAuthUser = useRef<AuthUser | null | undefined>(undefined);
  const [state, setState] = useState<AuthState>({
    status: 'restoring',
    user: null,
    error: null,
    configurationError: client.configurationError,
    activeProvider: null,
  });

  useEffect(() => {
    suppressAuthEvents.current = false;
    deferredAuthUser.current = undefined;
    setState({
      status: 'restoring',
      user: null,
      error: null,
      configurationError: client.configurationError,
      activeProvider: null,
    });
    return client.subscribe({
      next(user) {
        if (suppressAuthEvents.current) {
          deferredAuthUser.current = user;
          return;
        }
        setState((current) => ({
          ...current,
          status: user ? 'signedIn' : 'signedOut',
          user,
          error: null,
          activeProvider: null,
        }));
      },
      error(message) {
        setState((current) => ({
          ...current,
          status: 'signedOut',
          user: null,
          error: message,
          activeProvider: null,
        }));
      },
    });
  }, [client]);

  const runSerialized = useCallback(<T,>(operation: () => Promise<T>): Promise<T> => {
    const previous = activeMutation.current;
    const running = previous ? previous.then(operation, operation) : operation();
    activeMutation.current = running;
    void running.then(
      () => {
        if (activeMutation.current === running) activeMutation.current = null;
      },
      () => {
        if (activeMutation.current === running) activeMutation.current = null;
      },
    );
    return running;
  }, []);

  const signIn = useCallback(
    async (provider: SignInProvider) => {
      // Button disabling lands on the next React render. This synchronous gate
      // also drops a same-tick double click or a second programmatic request.
      if (signInInFlight.current || activeMutation.current) return;
      signInInFlight.current = true;
      setState((current) => ({
        ...current,
        status: 'signingIn',
        error: null,
        activeProvider: provider,
      }));
      try {
        await client.signIn(provider);
      } catch (error) {
        setState((current) =>
          error instanceof AuthCancelledError
            ? { ...current, status: 'signedOut', error: null, activeProvider: null }
            : {
                ...current,
                status: 'signedOut',
                error: messageOf(error),
                activeProvider: null,
              },
        );
      } finally {
        signInInFlight.current = false;
      }
    },
    [client],
  );

  const signOut = useCallback(
    () =>
      runSerialized(async () => {
        setState((current) => ({
          ...current,
          status: 'signingOut',
          error: null,
          activeProvider: null,
        }));
        try {
          await client.signOut();
        } catch (error) {
          setState((current) => ({
            ...current,
            status: current.user ? 'signedIn' : 'signedOut',
            error: messageOf(error),
          }));
        }
      }),
    [client, runSerialized],
  );

  const deleteAccount = useCallback(
    (cleanup: () => Promise<void>): Promise<boolean> =>
      runSerialized(async () => {
        setState((current) => ({
          ...current,
          // Keep the account provider mounted through cleanup. Firebase emits
          // signed-out as soon as deleteUser succeeds, but the account-scoped
          // store must remain reachable until its local partition is erased.
          status: 'deletingAccount',
          error: null,
          activeProvider: null,
        }));
        try {
          await client.prepareAccountDeletion();
        } catch (error) {
          setState((current) => ({
            ...current,
            status: current.user ? 'signedIn' : 'signedOut',
            error: error instanceof AuthCancelledError ? null : messageOf(error),
          }));
          return false;
        }

        suppressAuthEvents.current = true;
        deferredAuthUser.current = undefined;
        try {
          // Commit the remote identity deletion before touching local history.
          // If Firebase refuses the delete, the user's still-valid local data is
          // left intact. Its observer event is held until cleanup finishes.
          await client.deleteAccount();
        } catch (error) {
          suppressAuthEvents.current = false;
          const observedUser = deferredAuthUser.current;
          deferredAuthUser.current = undefined;
          setState((current) => {
            let user = current.user;
            if (observedUser !== undefined) user = observedUser;
            return {
              ...current,
              status: user ? 'signedIn' : 'signedOut',
              user,
              error: messageOf(error),
            };
          });
          return false;
        }

        let cleanupFailed = false;
        try {
          await cleanup();
        } catch {
          cleanupFailed = true;
        }

        suppressAuthEvents.current = false;
        // Firebase persistence is shared across tabs. If another tab signed in
        // as B while A's cleanup was running, resume with that newest observed
        // account instead of leaving the UI signed out while Firebase is not.
        const observedUser = deferredAuthUser.current;
        deferredAuthUser.current = undefined;
        const nextUser = observedUser ?? null;
        setState((current) => ({
          ...current,
          status: nextUser ? 'signedIn' : 'signedOut',
          user: nextUser,
          error: cleanupFailed ? LOCAL_CLEANUP_WARNING : null,
          activeProvider: null,
        }));

        if (cleanupFailed) {
          retryCleanup(cleanup, () => {
            setState((current) =>
              current.error === LOCAL_CLEANUP_WARNING ? { ...current, error: null } : current,
            );
          });
        }
        return true;
      }),
    [client, runSerialized],
  );

  const clearError = useCallback(() => {
    setState((current) => ({ ...current, error: null }));
  }, []);

  const actions = useMemo<AuthActions>(
    () => ({ signIn, signOut, deleteAccount, clearError }),
    [clearError, deleteAccount, signIn, signOut],
  );

  return (
    <StateContext.Provider value={state}>
      <ActionsContext.Provider value={actions}>{children}</ActionsContext.Provider>
    </StateContext.Provider>
  );
}

export function useAuthState(): AuthState {
  const state = useContext(StateContext);
  if (!state) throw new Error('useAuthState must be used inside <AuthProvider>');
  return state;
}

export function useAuthActions(): AuthActions {
  const actions = useContext(ActionsContext);
  if (!actions) throw new Error('useAuthActions must be used inside <AuthProvider>');
  return actions;
}

function messageOf(error: unknown): string {
  return error instanceof Error ? error.message : 'Sign-in could not be completed.';
}

const LOCAL_CLEANUP_WARNING =
  'Your account was deleted, but this browser could not finish erasing its local history. Axis will retry briefly. If this remains, close other Axis tabs; clearing Axis site data is the final option, but it also removes local history for every Axis account in this browser.';

function retryCleanup(cleanup: () => Promise<void>, onSuccess: () => void): void {
  void (async () => {
    for (const delay of [250, 1_000]) {
      await new Promise<void>((resolve) => {
        window.setTimeout(resolve, delay);
      });
      try {
        await cleanup();
        onSuccess();
        return;
      } catch {
        // A different tab can hold IndexedDB open briefly while Firebase's
        // cross-tab sign-out propagates. Two bounded retries are enough to cover
        // that hand-off without leaving an unbounded background loop.
      }
    }
  })();
}
