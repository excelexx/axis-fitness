import { getApp, getApps, initializeApp } from 'firebase/app';
import {
  GoogleAuthProvider,
  OAuthProvider,
  browserLocalPersistence,
  deleteUser,
  getAuth,
  getIdToken,
  onAuthStateChanged,
  reauthenticateWithPopup,
  reload,
  revokeAccessToken,
  setPersistence,
  signInWithPopup,
  signOut as firebaseSignOut,
  type Auth,
  type User,
} from 'firebase/auth';
import { readFirebaseConfig } from './config';
import {
  AuthCancelledError,
  type AuthClient,
  type AuthObserver,
  type AuthUser,
  type SignInProvider,
} from './types';

const APP_NAME = 'axis-web';
const FOREGROUND_REVALIDATION_INTERVAL_MS = 5 * 60 * 1_000;

class MissingConfigurationClient implements AuthClient {
  constructor(readonly configurationError: string) {}

  subscribe(observer: AuthObserver): () => void {
    queueMicrotask(() => {
      observer.next(null);
    });
    return () => undefined;
  }

  signIn(): Promise<void> {
    return Promise.reject(new Error(this.configurationError));
  }

  async signOut(): Promise<void> {
    return Promise.resolve();
  }

  prepareAccountDeletion(): Promise<void> {
    return Promise.reject(new Error(this.configurationError));
  }

  deleteAccount(): Promise<void> {
    return Promise.reject(new Error(this.configurationError));
  }
}

export class FirebaseAuthClient implements AuthClient {
  readonly configurationError = null;
  readonly #auth: Auth;
  readonly #ready: Promise<void>;
  #authorizedDeletionUid: string | null = null;

  constructor(auth: Auth) {
    this.#auth = auth;
    // Firebase restores this session after a refresh or relaunch. Waiting for
    // persistence before subscribing avoids briefly rendering Welcome for a
    // returning user while Firebase is still reading its durable session.
    this.#ready = setPersistence(auth, browserLocalPersistence);
  }

  subscribe(observer: AuthObserver): () => void {
    let active = true;
    let unsubscribe: () => void = () => undefined;
    let generation = 0;
    let deliveredInitialState = false;
    let lastValidationAttemptAt = 0;
    let foregroundValidation: Promise<void> | null = null;

    const currentUserStillMatches = (user: User): boolean => {
      return this.#auth.currentUser?.uid === user.uid;
    };

    const deliverValidatedUser = (
      validatedUser: User | null,
      user: User,
      observedGeneration: number,
    ): void => {
      if (!active || observedGeneration !== generation) return;
      if (validatedUser) {
        if (!currentUserStillMatches(user)) return;
      } else if (this.#auth.currentUser && !currentUserStillMatches(user)) {
        // `currentUser` can change just before Firebase delivers its matching
        // auth-state callback. Do not let the older account's validation flash
        // the new account through a signed-out state in that small window.
        return;
      }
      if (!validatedUser) this.#authorizedDeletionUid = null;
      observer.next(validatedUser ? mapUser(validatedUser) : null);
    };

    const revalidateForegroundSession = (): void => {
      if (!active || !deliveredInitialState || foregroundValidation) return;
      if (typeof document !== 'undefined' && document.visibilityState === 'hidden') return;

      const user = this.#auth.currentUser;
      if (!user) return;
      const now = Date.now();
      if (now - lastValidationAttemptAt < FOREGROUND_REVALIDATION_INTERVAL_MS) return;

      lastValidationAttemptAt = now;
      const observedGeneration = generation;
      const validation = validateSession(this.#auth, user)
        .then((validatedUser) => {
          deliverValidatedUser(validatedUser, user, observedGeneration);
        })
        .catch((error: unknown) => {
          if (!active || observedGeneration !== generation || !currentUserStillMatches(user)) {
            return;
          }
          observer.error(authMessage(error));
        })
        .finally(() => {
          if (foregroundValidation === validation) foregroundValidation = null;
        });
      foregroundValidation = validation;
    };

    const onVisibilityChange = (): void => {
      if (document.visibilityState === 'visible') revalidateForegroundSession();
    };

    if (typeof window !== 'undefined')
      window.addEventListener('focus', revalidateForegroundSession);
    if (typeof document !== 'undefined') {
      document.addEventListener('visibilitychange', onVisibilityChange);
    }

    void this.#ready
      .then(() => {
        if (!active) return;
        unsubscribe = onAuthStateChanged(this.#auth, (user) => {
          const observedGeneration = ++generation;
          if (deliveredInitialState || !user) {
            deliveredInitialState = true;
            lastValidationAttemptAt = Date.now();
            if (!user || this.#authorizedDeletionUid !== user.uid) {
              this.#authorizedDeletionUid = null;
            }
            observer.next(user ? mapUser(user) : null);
            return;
          }

          // Persistence restoration is local and can return an account whose
          // refresh token was revoked elsewhere. Validate once before opening
          // that uid's IndexedDB partition. A network-only failure deliberately
          // falls back to the cached session so existing history stays usable
          // offline; an invalidated account is signed out by Firebase below.
          lastValidationAttemptAt = Date.now();
          void validateSession(this.#auth, user)
            .then((validatedUser) => {
              if (!active || observedGeneration !== generation) return;
              deliveredInitialState = true;
              deliverValidatedUser(validatedUser, user, observedGeneration);
            })
            .catch((error: unknown) => {
              if (!active || observedGeneration !== generation) return;
              deliveredInitialState = true;
              observer.error(authMessage(error));
            });
        });
      })
      .catch((error: unknown) => {
        if (active) observer.error(authMessage(error));
      });

    return () => {
      active = false;
      unsubscribe();
      if (typeof window !== 'undefined') {
        window.removeEventListener('focus', revalidateForegroundSession);
      }
      if (typeof document !== 'undefined') {
        document.removeEventListener('visibilitychange', onVisibilityChange);
      }
    };
  }

  async signIn(provider: SignInProvider): Promise<void> {
    try {
      await this.#ready;
      if (provider === 'google') {
        const google = new GoogleAuthProvider();
        google.setCustomParameters({ prompt: 'select_account' });
        await signInWithPopup(this.#auth, google);
        return;
      }

      const apple = new OAuthProvider('apple.com');
      apple.addScope('email');
      apple.addScope('name');
      await signInWithPopup(this.#auth, apple);
    } catch (error) {
      if (isCancellation(error)) throw new AuthCancelledError();
      throw new Error(authMessage(error));
    }
  }

  async signOut(): Promise<void> {
    try {
      await this.#ready;
      this.#authorizedDeletionUid = null;
      await firebaseSignOut(this.#auth);
    } catch (error) {
      throw new Error(authMessage(error));
    }
  }

  async prepareAccountDeletion(): Promise<void> {
    this.#authorizedDeletionUid = null;
    try {
      await this.#ready;
      const user = this.#auth.currentUser;
      if (!user) throw new Error('There is no signed-in account to delete.');

      const providerIds = new Set(user.providerData.map((provider) => provider.providerId));
      if (providerIds.has('apple.com')) {
        const apple = new OAuthProvider('apple.com');
        apple.addScope('email');
        apple.addScope('name');
        const result = await reauthenticateWithPopup(user, apple);
        const accessToken = OAuthProvider.credentialFromResult(result)?.accessToken;
        if (!accessToken) {
          throw new Error('Apple did not return the authorization needed to delete this account.');
        }
        await revokeAccessToken(this.#auth, accessToken);
      } else if (providerIds.has('google.com')) {
        const google = new GoogleAuthProvider();
        google.setCustomParameters({ prompt: 'select_account' });
        await reauthenticateWithPopup(user, google);
      } else {
        throw new Error('This account has no supported sign-in method for deletion.');
      }

      if (this.#auth.currentUser?.uid !== user.uid) {
        throw new Error('The signed-in account changed before deletion could be confirmed.');
      }
      this.#authorizedDeletionUid = user.uid;
    } catch (error) {
      if (isCancellation(error)) throw new AuthCancelledError();
      if (error instanceof Error && !('code' in error)) throw error;
      throw new Error(authMessage(error));
    }
  }

  async deleteAccount(): Promise<void> {
    try {
      await this.#ready;
      const user = this.#auth.currentUser;
      if (!user) throw new Error('There is no signed-in account to delete.');
      if (this.#authorizedDeletionUid !== user.uid) {
        throw new Error('Confirm your identity again before deleting this account.');
      }
      this.#authorizedDeletionUid = null;
      await deleteUser(user);
    } catch (error) {
      if (error instanceof Error && !('code' in error)) throw error;
      throw new Error(authMessage(error));
    }
  }
}

async function validateSession(auth: Auth, user: User): Promise<User | null> {
  try {
    // `reload()` accepts a still-valid cached ID token, so on its own it cannot
    // detect a refresh token revoked on another device until that ID token
    // expires. Force the refresh first, then reload account state.
    await getIdToken(user, true);
    if (auth.currentUser?.uid !== user.uid) return null;
    await reload(user);
    return user;
  } catch (error) {
    if (isNetworkFailure(error)) return user;
    if (isInvalidatedSession(error)) {
      if (auth.currentUser?.uid === user.uid) {
        await firebaseSignOut(auth).catch(() => undefined);
      }
      return null;
    }
    throw error;
  }
}

let defaultClient: AuthClient | undefined;

export function getDefaultAuthClient(): AuthClient {
  if (defaultClient) return defaultClient;
  const result = readFirebaseConfig();
  if (!result.config) {
    defaultClient = new MissingConfigurationClient(
      result.error ?? 'Sign-in is not configured for this build.',
    );
    return defaultClient;
  }

  const app = getApps().some((candidate) => candidate.name === APP_NAME)
    ? getApp(APP_NAME)
    : initializeApp(result.config, APP_NAME);
  defaultClient = new FirebaseAuthClient(getAuth(app));
  return defaultClient;
}

function mapUser(user: User): AuthUser {
  const providers = new Set<SignInProvider>();
  for (const identity of user.providerData) {
    if (identity.providerId === 'google.com') providers.add('google');
    if (identity.providerId === 'apple.com') providers.add('apple');
  }
  return {
    id: user.uid,
    displayName: user.displayName,
    email: user.email,
    photoUrl: user.photoURL,
    providers: [...providers],
  };
}

function authMessage(error: unknown): string {
  const code =
    typeof error === 'object' && error !== null && 'code' in error
      ? String((error as { code: unknown }).code)
      : '';
  switch (code) {
    case 'auth/popup-blocked':
      return 'Your browser blocked the sign-in window. Allow popups for Axis and try again.';
    case 'auth/network-request-failed':
      return 'Axis could not reach the sign-in service. Check your connection and try again.';
    case 'auth/unauthorized-domain':
      return 'This domain is not authorized for Axis sign-in.';
    case 'auth/operation-not-allowed':
      return 'That sign-in option has not been enabled yet.';
    case 'auth/requires-recent-login':
      return 'Confirm your sign-in again before deleting your account.';
    case 'auth/user-mismatch':
      return 'That provider account does not match the signed-in Axis account.';
    case 'auth/user-disabled':
    case 'auth/user-not-found':
    case 'auth/user-token-expired':
    case 'auth/invalid-user-token':
      return 'Your session is no longer valid. Sign in again to continue.';
    default:
      return 'Sign-in could not be completed. Please try again.';
  }
}

function isCancellation(error: unknown): boolean {
  const code =
    typeof error === 'object' && error !== null && 'code' in error
      ? String((error as { code: unknown }).code)
      : '';
  return (
    code === 'auth/popup-closed-by-user' ||
    code === 'auth/cancelled-popup-request' ||
    code === 'auth/user-cancelled'
  );
}

function isNetworkFailure(error: unknown): boolean {
  return errorCode(error) === 'auth/network-request-failed';
}

function isInvalidatedSession(error: unknown): boolean {
  const code = errorCode(error);
  return (
    code === 'auth/user-disabled' ||
    code === 'auth/user-not-found' ||
    code === 'auth/user-token-expired' ||
    code === 'auth/invalid-user-token'
  );
}

function errorCode(error: unknown): string {
  return typeof error === 'object' && error !== null && 'code' in error
    ? String((error as { code: unknown }).code)
    : '';
}
