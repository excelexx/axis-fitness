import { act, render, screen, waitFor } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import { AuthProvider, useAuthActions, useAuthState } from './AuthContext';
import type { AuthClient, AuthObserver, AuthUser, SignInProvider } from './types';

const USER: AuthUser = {
  id: 'firebase-user',
  displayName: 'Sam Reyes',
  email: 'sam@example.com',
  photoUrl: null,
  providers: ['apple'],
};

const OTHER_USER: AuthUser = {
  id: 'firebase-other-user',
  displayName: 'Alex Chen',
  email: 'alex@example.com',
  photoUrl: null,
  providers: ['google'],
};

class LifecycleClient implements AuthClient {
  readonly configurationError = null;
  readonly events: string[] = [];
  failDelete = false;
  signInCalls = 0;
  signInResult: Promise<void> = Promise.resolve();
  #observer: AuthObserver | null = null;

  constructor(private readonly initialUser: AuthUser | null = USER) {}

  subscribe(observer: AuthObserver): () => void {
    this.#observer = observer;
    queueMicrotask(() => {
      observer.next(this.initialUser);
    });
    return () => {
      this.#observer = null;
    };
  }

  signIn(_provider: SignInProvider): Promise<void> {
    this.signInCalls += 1;
    return this.signInResult;
  }

  signOut(): Promise<void> {
    this.#observer?.next(null);
    return Promise.resolve();
  }

  prepareAccountDeletion(): Promise<void> {
    this.events.push('prepare');
    return Promise.resolve();
  }

  deleteAccount(): Promise<void> {
    this.events.push('remote-delete');
    if (this.failDelete) return Promise.reject(new Error('Remote deletion failed.'));
    this.#observer?.next(null);
    return Promise.resolve();
  }

  emit(user: AuthUser | null): void {
    this.#observer?.next(user);
  }
}

describe('AuthProvider sign-in lifecycle', () => {
  it('drops duplicate provider requests before React can disable the buttons', async () => {
    let finishSignIn: () => void = () => undefined;
    const client = new LifecycleClient(null);
    client.signInResult = new Promise<void>((resolve) => {
      finishSignIn = resolve;
    });
    const user = userEvent.setup();
    renderHarness(client, () => Promise.resolve());
    await screen.findByText('signedOut');

    await user.dblClick(screen.getByRole('button', { name: 'Sign in' }));
    expect(client.signInCalls).toBe(1);

    await act(async () => {
      finishSignIn();
      await Promise.resolve();
      client.emit(USER);
    });
    await screen.findByText('signedIn');
  });
});

describe('AuthProvider account deletion lifecycle', () => {
  let client: LifecycleClient;

  beforeEach(() => {
    client = new LifecycleClient();
  });

  it('holds the signed-in account open until local cleanup finishes after remote deletion', async () => {
    let releaseCleanup: () => void = () => undefined;
    const cleanup = vi.fn(
      () =>
        new Promise<void>((resolve) => {
          releaseCleanup = resolve;
        }),
    );
    const user = userEvent.setup();
    renderHarness(client, cleanup);
    await screen.findByText('signedIn');

    await user.click(screen.getByRole('button', { name: 'Delete' }));
    await waitFor(() => {
      expect(client.events).toEqual(['prepare', 'remote-delete']);
      expect(cleanup).toHaveBeenCalledOnce();
    });

    expect(screen.getByLabelText('status')).toHaveTextContent('deletingAccount');
    expect(screen.getByLabelText('user')).toHaveTextContent('firebase-user');

    releaseCleanup();
    await waitFor(() => {
      expect(screen.getByLabelText('status')).toHaveTextContent('signedOut');
      expect(screen.getByLabelText('user')).toHaveTextContent('none');
    });
  });

  it('resumes a different account observed while deleted-account cleanup is pending', async () => {
    let releaseCleanup: () => void = () => undefined;
    const cleanup = vi.fn(
      () =>
        new Promise<void>((resolve) => {
          releaseCleanup = resolve;
        }),
    );
    const user = userEvent.setup();
    renderHarness(client, cleanup);
    await screen.findByText('signedIn');

    await user.click(screen.getByRole('button', { name: 'Delete' }));
    await waitFor(() => {
      expect(cleanup).toHaveBeenCalledOnce();
    });
    act(() => {
      client.emit(OTHER_USER);
    });
    expect(screen.getByLabelText('user')).toHaveTextContent(USER.id);

    await act(async () => {
      releaseCleanup();
      await Promise.resolve();
    });
    await waitFor(() => {
      expect(screen.getByLabelText('status')).toHaveTextContent('signedIn');
      expect(screen.getByLabelText('user')).toHaveTextContent(OTHER_USER.id);
    });
  });

  it('does not erase local history when Firebase refuses account deletion', async () => {
    client.failDelete = true;
    const cleanup = vi.fn(() => Promise.resolve());
    const user = userEvent.setup();
    renderHarness(client, cleanup);
    await screen.findByText('signedIn');

    await user.click(screen.getByRole('button', { name: 'Delete' }));

    await waitFor(() => {
      expect(screen.getByLabelText('status')).toHaveTextContent('signedIn');
      expect(screen.getByRole('alert')).toHaveTextContent('Remote deletion failed.');
    });
    expect(cleanup).not.toHaveBeenCalled();
  });
});

function renderHarness(client: AuthClient, cleanup: () => Promise<void>): void {
  render(
    <AuthProvider client={client}>
      <Harness cleanup={cleanup} />
    </AuthProvider>,
  );
}

function Harness({ cleanup }: { cleanup: () => Promise<void> }) {
  const auth = useAuthState();
  const actions = useAuthActions();
  return (
    <>
      <output aria-label="status">{auth.status}</output>
      <output aria-label="user">{auth.user?.id ?? 'none'}</output>
      {auth.error ? <p role="alert">{auth.error}</p> : null}
      <button
        type="button"
        onClick={() => {
          void actions.signIn('google');
        }}
      >
        Sign in
      </button>
      <button
        type="button"
        onClick={() => {
          void actions.deleteAccount(cleanup);
        }}
      >
        Delete
      </button>
    </>
  );
}
