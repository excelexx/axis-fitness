import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import type { Auth, User } from 'firebase/auth';
import { AuthCancelledError } from './types';

const firebaseMocks = vi.hoisted(() => {
  class GoogleAuthProvider {
    readonly setCustomParameters = vi.fn();
  }

  class OAuthProvider {
    static readonly credentialFromResult = vi.fn();
    readonly addScope = vi.fn();

    constructor(readonly providerId: string) {}
  }

  return {
    GoogleAuthProvider,
    OAuthProvider,
    deleteUser: vi.fn(),
    getIdToken: vi.fn(),
    onAuthStateChanged: vi.fn(),
    reauthenticateWithPopup: vi.fn(),
    reload: vi.fn(),
    revokeAccessToken: vi.fn(),
    setPersistence: vi.fn(),
    signInWithPopup: vi.fn(),
    signOut: vi.fn(),
  };
});

vi.mock('firebase/auth', () => ({
  GoogleAuthProvider: firebaseMocks.GoogleAuthProvider,
  OAuthProvider: firebaseMocks.OAuthProvider,
  browserLocalPersistence: { type: 'LOCAL' },
  deleteUser: firebaseMocks.deleteUser,
  getAuth: vi.fn(),
  getIdToken: firebaseMocks.getIdToken,
  onAuthStateChanged: firebaseMocks.onAuthStateChanged,
  reauthenticateWithPopup: firebaseMocks.reauthenticateWithPopup,
  reload: firebaseMocks.reload,
  revokeAccessToken: firebaseMocks.revokeAccessToken,
  setPersistence: firebaseMocks.setPersistence,
  signInWithPopup: firebaseMocks.signInWithPopup,
  signOut: firebaseMocks.signOut,
}));

vi.mock('firebase/app', () => ({
  getApp: vi.fn(),
  getApps: vi.fn(() => []),
  initializeApp: vi.fn(),
}));

import { FirebaseAuthClient } from './firebaseClient';

let authListener: ((user: User | null) => void) | null = null;
const subscriptionCleanups: (() => void)[] = [];
let dateNowSpy: ReturnType<typeof vi.spyOn> | null = null;

beforeEach(() => {
  authListener = null;
  vi.clearAllMocks();
  firebaseMocks.setPersistence.mockResolvedValue(undefined);
  firebaseMocks.onAuthStateChanged.mockImplementation(
    (_auth: Auth, listener: (user: User | null) => void) => {
      authListener = listener;
      return () => {
        authListener = null;
      };
    },
  );
  firebaseMocks.getIdToken.mockResolvedValue('fresh-firebase-token');
  firebaseMocks.reload.mockResolvedValue(undefined);
  firebaseMocks.reauthenticateWithPopup.mockResolvedValue({ user: null });
  firebaseMocks.revokeAccessToken.mockResolvedValue(undefined);
  firebaseMocks.deleteUser.mockResolvedValue(undefined);
  firebaseMocks.signOut.mockResolvedValue(undefined);
});

afterEach(() => {
  for (const cleanup of subscriptionCleanups.splice(0)) cleanup();
  dateNowSpy?.mockRestore();
  dateNowSpy = null;
});

describe('FirebaseAuthClient restored sessions', () => {
  it('validates a persisted user before exposing its local partition', async () => {
    const user = fakeUser(['google.com']);
    const auth = fakeAuth(user);
    const client = new FirebaseAuthClient(auth);
    const next = vi.fn();
    observe(client, { next, error: vi.fn() });
    await listenerReady();

    authListener?.(user);

    await vi.waitFor(() => {
      expect(firebaseMocks.getIdToken).toHaveBeenCalledWith(user, true);
      expect(firebaseMocks.reload).toHaveBeenCalledWith(user);
      expect(next).toHaveBeenCalledWith(expect.objectContaining({ id: 'firebase-user' }));
    });
    expect(firebaseMocks.getIdToken.mock.invocationCallOrder[0]).toBeLessThan(
      firebaseMocks.reload.mock.invocationCallOrder[0] ?? Number.POSITIVE_INFINITY,
    );
  });

  it('keeps the cached session usable when the forced refresh cannot reach Firebase', async () => {
    const user = fakeUser(['google.com']);
    firebaseMocks.getIdToken.mockRejectedValueOnce(firebaseError('auth/network-request-failed'));
    const client = new FirebaseAuthClient(fakeAuth(user));
    const next = vi.fn();
    observe(client, { next, error: vi.fn() });
    await listenerReady();

    authListener?.(user);

    await vi.waitFor(() => {
      expect(next).toHaveBeenCalledWith(expect.objectContaining({ id: 'firebase-user' }));
    });
    expect(firebaseMocks.reload).not.toHaveBeenCalled();
    expect(firebaseMocks.signOut).not.toHaveBeenCalled();
  });

  it('keeps the cached session usable when validation fails only because the network is down', async () => {
    const user = fakeUser(['google.com']);
    firebaseMocks.reload.mockRejectedValueOnce(firebaseError('auth/network-request-failed'));
    const client = new FirebaseAuthClient(fakeAuth(user));
    const next = vi.fn();
    observe(client, { next, error: vi.fn() });
    await listenerReady();

    authListener?.(user);

    await vi.waitFor(() => {
      expect(next).toHaveBeenCalledWith(expect.objectContaining({ id: 'firebase-user' }));
    });
    expect(firebaseMocks.signOut).not.toHaveBeenCalled();
  });

  it('clears a revoked persisted session before opening local history', async () => {
    const user = fakeUser(['google.com']);
    firebaseMocks.getIdToken.mockRejectedValueOnce(firebaseError('auth/invalid-user-token'));
    const auth = fakeAuth(user);
    const client = new FirebaseAuthClient(auth);
    const next = vi.fn();
    observe(client, { next, error: vi.fn() });
    await listenerReady();

    authListener?.(user);

    await vi.waitFor(() => {
      expect(firebaseMocks.signOut).toHaveBeenCalledWith(auth);
      expect(next).toHaveBeenCalledWith(null);
    });
  });

  it('clears a persisted session whose Firebase account was deleted elsewhere', async () => {
    const user = fakeUser(['google.com']);
    firebaseMocks.getIdToken.mockRejectedValueOnce(firebaseError('auth/user-not-found'));
    const auth = fakeAuth(user);
    const client = new FirebaseAuthClient(auth);
    const next = vi.fn();
    observe(client, { next, error: vi.fn() });
    await listenerReady();

    authListener?.(user);

    await vi.waitFor(() => {
      expect(firebaseMocks.signOut).toHaveBeenCalledWith(auth);
      expect(next).toHaveBeenCalledWith(null);
    });
  });

  it('revalidates a foreground session at most once per interval', async () => {
    let now = 1_000_000;
    dateNowSpy = vi.spyOn(Date, 'now').mockImplementation(() => now);
    const user = fakeUser(['google.com']);
    const client = new FirebaseAuthClient(fakeAuth(user));
    const next = vi.fn();
    observe(client, { next, error: vi.fn() });
    await listenerReady();
    authListener?.(user);
    await vi.waitFor(() => {
      expect(firebaseMocks.getIdToken).toHaveBeenCalledTimes(1);
      expect(next).toHaveBeenCalledTimes(1);
    });

    now += 5 * 60 * 1_000;
    window.dispatchEvent(new Event('focus'));
    document.dispatchEvent(new Event('visibilitychange'));
    await vi.waitFor(() => {
      expect(firebaseMocks.getIdToken).toHaveBeenCalledTimes(2);
      expect(firebaseMocks.reload).toHaveBeenCalledTimes(2);
    });

    window.dispatchEvent(new Event('focus'));
    document.dispatchEvent(new Event('visibilitychange'));
    await Promise.resolve();
    expect(firebaseMocks.getIdToken).toHaveBeenCalledTimes(2);

    now += 5 * 60 * 1_000;
    document.dispatchEvent(new Event('visibilitychange'));
    await vi.waitFor(() => {
      expect(firebaseMocks.getIdToken).toHaveBeenCalledTimes(3);
      expect(firebaseMocks.reload).toHaveBeenCalledTimes(3);
    });
  });

  it('signs out when foreground revalidation discovers a revoked session', async () => {
    let now = 1_000_000;
    dateNowSpy = vi.spyOn(Date, 'now').mockImplementation(() => now);
    const user = fakeUser(['google.com']);
    const auth = fakeAuth(user);
    const client = new FirebaseAuthClient(auth);
    const next = vi.fn();
    observe(client, { next, error: vi.fn() });
    await listenerReady();
    authListener?.(user);
    await vi.waitFor(() => {
      expect(next).toHaveBeenCalledWith(expect.objectContaining({ id: 'firebase-user' }));
    });

    next.mockClear();
    firebaseMocks.getIdToken.mockRejectedValueOnce(firebaseError('auth/user-token-expired'));
    now += 5 * 60 * 1_000;
    window.dispatchEvent(new Event('focus'));

    await vi.waitFor(() => {
      expect(firebaseMocks.signOut).toHaveBeenCalledWith(auth);
      expect(next).toHaveBeenCalledWith(null);
    });
  });

  it('does not let a stale failed check sign out an account selected in another tab', async () => {
    let now = 1_000_000;
    dateNowSpy = vi.spyOn(Date, 'now').mockImplementation(() => now);
    const firstUser = fakeUser(['google.com'], 'account-a');
    const secondUser = fakeUser(['apple.com'], 'account-b');
    const auth = fakeAuth(firstUser);
    const client = new FirebaseAuthClient(auth);
    const next = vi.fn();
    observe(client, { next, error: vi.fn() });
    await listenerReady();
    authListener?.(firstUser);
    await vi.waitFor(() => {
      expect(next).toHaveBeenCalledWith(expect.objectContaining({ id: 'account-a' }));
    });

    let rejectForegroundValidation: (reason: unknown) => void = () => undefined;
    firebaseMocks.getIdToken.mockImplementationOnce(
      () =>
        new Promise<string>((_resolve, reject) => {
          rejectForegroundValidation = reject;
        }),
    );
    now += 5 * 60 * 1_000;
    window.dispatchEvent(new Event('focus'));
    await vi.waitFor(() => {
      expect(firebaseMocks.getIdToken).toHaveBeenCalledTimes(2);
    });

    (auth as unknown as { currentUser: User | null }).currentUser = secondUser;
    authListener?.(secondUser);
    rejectForegroundValidation(firebaseError('auth/invalid-user-token'));

    await vi.waitFor(() => {
      expect(next).toHaveBeenLastCalledWith(expect.objectContaining({ id: 'account-b' }));
    });
    expect(firebaseMocks.signOut).not.toHaveBeenCalled();
    expect(next).not.toHaveBeenCalledWith(null);
  });

  it('ignores a stale null result before the new account listener event arrives', async () => {
    let now = 1_000_000;
    dateNowSpy = vi.spyOn(Date, 'now').mockImplementation(() => now);
    const firstUser = fakeUser(['google.com'], 'account-a');
    const secondUser = fakeUser(['apple.com'], 'account-b');
    const auth = fakeAuth(firstUser);
    const client = new FirebaseAuthClient(auth);
    const next = vi.fn();
    observe(client, { next, error: vi.fn() });
    await listenerReady();
    authListener?.(firstUser);
    await vi.waitFor(() => {
      expect(next).toHaveBeenCalledWith(expect.objectContaining({ id: 'account-a' }));
    });

    let rejectForegroundValidation: (reason: unknown) => void = () => undefined;
    firebaseMocks.getIdToken.mockImplementationOnce(
      () =>
        new Promise<string>((_resolve, reject) => {
          rejectForegroundValidation = reject;
        }),
    );
    now += 5 * 60 * 1_000;
    window.dispatchEvent(new Event('focus'));
    await vi.waitFor(() => {
      expect(firebaseMocks.getIdToken).toHaveBeenCalledTimes(2);
    });

    next.mockClear();
    (auth as unknown as { currentUser: User | null }).currentUser = secondUser;
    rejectForegroundValidation(firebaseError('auth/invalid-user-token'));
    await Promise.resolve();
    await Promise.resolve();

    expect(firebaseMocks.signOut).not.toHaveBeenCalled();
    expect(next).not.toHaveBeenCalledWith(null);

    authListener?.(secondUser);
    await vi.waitFor(() => {
      expect(next).toHaveBeenLastCalledWith(expect.objectContaining({ id: 'account-b' }));
    });
  });
});

describe('FirebaseAuthClient account deletion', () => {
  it('reauthenticates Apple, revokes its fresh access token, then authorizes deletion', async () => {
    const events: string[] = [];
    const user = fakeUser(['apple.com']);
    const auth = fakeAuth(user);
    firebaseMocks.reauthenticateWithPopup.mockImplementation(() => {
      events.push('reauthenticate');
      return Promise.resolve({ user });
    });
    firebaseMocks.OAuthProvider.credentialFromResult.mockReturnValue({
      accessToken: 'fresh-apple-token',
    });
    firebaseMocks.revokeAccessToken.mockImplementation(() => {
      events.push('revoke');
      return Promise.resolve();
    });
    firebaseMocks.deleteUser.mockImplementation(() => {
      events.push('delete');
      return Promise.resolve();
    });
    const client = new FirebaseAuthClient(auth);

    await client.prepareAccountDeletion();
    await client.deleteAccount();

    expect(events).toEqual(['reauthenticate', 'revoke', 'delete']);
    expect(firebaseMocks.revokeAccessToken).toHaveBeenCalledWith(auth, 'fresh-apple-token');
  });

  it('keeps a cancelled deletion reauthentication quiet and unauthorized', async () => {
    const user = fakeUser(['google.com']);
    firebaseMocks.reauthenticateWithPopup.mockRejectedValueOnce(
      firebaseError('auth/user-cancelled'),
    );
    const client = new FirebaseAuthClient(fakeAuth(user));

    await expect(client.prepareAccountDeletion()).rejects.toBeInstanceOf(AuthCancelledError);
    await expect(client.deleteAccount()).rejects.toThrow(/confirm your identity/iu);
    expect(firebaseMocks.deleteUser).not.toHaveBeenCalled();
  });
});

function fakeAuth(user: User | null): Auth {
  return { currentUser: user } as Auth;
}

function fakeUser(providerIds: string[], uid = 'firebase-user'): User {
  return {
    uid,
    displayName: 'Sam Reyes',
    email: 'sam@example.com',
    photoURL: null,
    providerData: providerIds.map((providerId) => ({ providerId })),
  } as User;
}

function firebaseError(code: string): Error & { code: string } {
  return Object.assign(new Error(code), { code });
}

async function listenerReady(): Promise<void> {
  await vi.waitFor(() => {
    expect(authListener).not.toBeNull();
  });
}

function observe(
  client: FirebaseAuthClient,
  observer: Parameters<FirebaseAuthClient['subscribe']>[0],
): void {
  subscriptionCleanups.push(client.subscribe(observer));
}
