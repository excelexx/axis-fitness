/** End-to-end app tests use the real account store and an app-owned fake auth client. */

import { beforeEach, describe, expect, it, vi } from 'vitest';
import { act, render, screen, waitFor } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { IDBFactory } from 'fake-indexeddb';
import { App } from './App';
import type { AuthClient, AuthObserver, AuthUser, SignInProvider } from './auth/types';

const SAM: AuthUser = {
  id: 'firebase-sam',
  displayName: 'Sam Reyes',
  email: 'sam@example.com',
  photoUrl: null,
  providers: ['google'],
};

const ALEX: AuthUser = {
  id: 'firebase-alex',
  displayName: 'Alex Chen',
  email: 'alex@example.com',
  photoUrl: null,
  providers: ['apple'],
};

class FakeAuthClient implements AuthClient {
  readonly configurationError: string | null;
  readonly signInCalls: SignInProvider[] = [];
  readonly signOutMock = vi.fn();
  readonly prepareAccountDeletionMock = vi.fn();
  readonly deleteAccountMock = vi.fn();
  #observer: AuthObserver | null = null;
  #initial: AuthUser | null | undefined;
  #nextSignInUser: AuthUser;

  constructor(options?: {
    initial?: AuthUser | null | undefined;
    nextSignInUser?: AuthUser;
    configurationError?: string | null;
  }) {
    this.#initial = options?.initial;
    this.#nextSignInUser = options?.nextSignInUser ?? SAM;
    this.configurationError = options?.configurationError ?? null;
  }

  subscribe(observer: AuthObserver): () => void {
    this.#observer = observer;
    if (this.#initial !== undefined) {
      queueMicrotask(() => {
        observer.next(this.#initial ?? null);
      });
    }
    return () => {
      if (this.#observer === observer) this.#observer = null;
    };
  }

  signIn(provider: SignInProvider): Promise<void> {
    this.signInCalls.push(provider);
    this.emit(this.#nextSignInUser);
    return Promise.resolve();
  }

  signOut(): Promise<void> {
    this.signOutMock();
    this.emit(null);
    return Promise.resolve();
  }

  prepareAccountDeletion(): Promise<void> {
    this.prepareAccountDeletionMock();
    return Promise.resolve();
  }

  deleteAccount(): Promise<void> {
    this.deleteAccountMock();
    this.emit(null);
    return Promise.resolve();
  }

  emit(user: AuthUser | null): void {
    this.#initial = user;
    this.#observer?.next(user);
  }

  nextSignInAs(user: AuthUser): void {
    this.#nextSignInUser = user;
  }
}

beforeEach(() => {
  globalThis.indexedDB = new IDBFactory();
});

async function signIn(client = new FakeAuthClient({ initial: null })) {
  const user = userEvent.setup();
  render(<App authClient={client} />);
  await user.click(await screen.findByRole('button', { name: /continue with google/iu }));
  await screen.findByRole('navigation', { name: /main/iu });
  return { user, client };
}

async function addBodyGoal(user: ReturnType<typeof userEvent.setup>) {
  await user.click(screen.getByRole('button', { name: /^body$/iu }));
  await user.click(await screen.findByRole('button', { name: /state a goal in words/iu }));
  await user.type(
    screen.getByLabelText(/your goal/iu),
    'I want bigger calves without increasing my waist',
  );
  await user.click(screen.getByRole('button', { name: /^send$/iu }));
  await user.click(await screen.findByRole('button', { name: /build this scan set/iu }));
}

describe('account entrance', () => {
  it('shows a restoring state until auth resolves', () => {
    render(<App authClient={new FakeAuthClient()} />);
    expect(screen.getByText(/restoring your session/iu)).toBeInTheDocument();
    expect(screen.queryByRole('button', { name: /continue with/iu })).not.toBeInTheDocument();
  });

  it('offers Apple and Google without any passphrase UI', async () => {
    const client = new FakeAuthClient({ initial: null });
    const user = userEvent.setup();
    render(<App authClient={client} />);

    expect(await screen.findByRole('heading', { name: /see what changes/iu })).toBeInTheDocument();
    expect(screen.getByRole('button', { name: /continue with apple/iu })).toBeInTheDocument();
    expect(screen.getByRole('button', { name: /continue with google/iu })).toBeInTheDocument();
    expect(screen.queryByLabelText(/passphrase/iu)).not.toBeInTheDocument();

    await user.click(screen.getByRole('button', { name: /continue with apple/iu }));
    expect(client.signInCalls).toEqual(['apple']);
  });

  it('explains missing Firebase configuration and disables sign-in', async () => {
    const client = new FakeAuthClient({
      initial: null,
      configurationError: 'Sign-in is not configured. Missing VITE_FIREBASE_API_KEY.',
    });
    render(<App authClient={client} />);

    expect(await screen.findByRole('alert')).toHaveTextContent(/sign-in needs configuration/iu);
    expect(screen.getByRole('button', { name: /continue with apple/iu })).toBeDisabled();
    expect(screen.getByRole('button', { name: /continue with google/iu })).toBeDisabled();
  });

  it('lets someone sign out when their local account store cannot open', async () => {
    Object.defineProperty(globalThis, 'indexedDB', {
      configurable: true,
      value: undefined,
      writable: true,
    });
    const client = new FakeAuthClient({ initial: SAM });
    const user = userEvent.setup();
    render(<App authClient={client} />);

    expect(await screen.findByText(/your local history could not be opened/iu)).toBeInTheDocument();
    await user.click(screen.getByRole('button', { name: /sign out and switch account/iu }));
    expect(client.signOutMock).toHaveBeenCalledOnce();
    expect(
      await screen.findByRole('button', { name: /continue with google/iu }),
    ).toBeInTheDocument();
  });

  it('restores a returning session and signs out from You', async () => {
    const client = new FakeAuthClient({ initial: SAM });
    const user = userEvent.setup();
    render(<App authClient={client} />);

    await screen.findByRole('navigation', { name: /main/iu });
    await user.click(screen.getByRole('button', { name: /^you$/iu }));
    expect(await screen.findByText('sam@example.com')).toBeInTheDocument();
    await user.click(screen.getByRole('button', { name: /^sign out\b/iu }));

    expect(client.signOutMock).toHaveBeenCalledOnce();
    expect(
      await screen.findByRole('button', { name: /continue with google/iu }),
    ).toBeInTheDocument();
  });

  it('sanitises provider display names before creating a local profile', async () => {
    const client = new FakeAuthClient({
      initial: {
        ...SAM,
        displayName: `  Sam${String.fromCharCode(0)}   ${'Reyes'.repeat(20)}`,
      },
    });
    const user = userEvent.setup();
    render(<App authClient={client} />);

    await screen.findByRole('navigation', { name: /main/iu });
    await user.click(screen.getByRole('button', { name: /^you$/iu }));
    const input = await screen.findByRole('textbox', { name: /your name/iu });
    const value = (input as HTMLInputElement).value;
    expect(value).toHaveLength(60);
    expect(value).not.toContain(String.fromCharCode(0));
    expect(value).toMatch(/^Sam Reyes/u);
  });
});

describe('signed-in local data', () => {
  it('starts empty and preserves the four destination tabs', async () => {
    const { user } = await signIn();

    expect(
      await screen.findByRole('button', { name: /start tracking something/iu }),
    ).toBeInTheDocument();
    const navigation = screen.getByRole('navigation', { name: /main/iu });
    expect(navigation.querySelectorAll('button')).toHaveLength(4);

    await user.click(screen.getByRole('button', { name: /^body$/iu }));
    expect(await screen.findByRole('button', { name: /new body scan/iu })).toBeInTheDocument();
    await user.click(screen.getByRole('button', { name: /^face$/iu }));
    expect(await screen.findByRole('button', { name: /new face scan/iu })).toBeInTheDocument();
  });

  it('keeps histories separate and restores them when the same account returns', async () => {
    const client = new FakeAuthClient({ initial: null, nextSignInUser: SAM });
    const { user } = await signIn(client);
    await addBodyGoal(user);

    await user.click(screen.getByRole('button', { name: /^you$/iu }));
    expect(await screen.findByText('Calves up, waist flat')).toBeInTheDocument();
    await user.click(screen.getByRole('button', { name: /^sign out\b/iu }));

    client.nextSignInAs(ALEX);
    await user.click(await screen.findByRole('button', { name: /continue with apple/iu }));
    await user.click(await screen.findByRole('button', { name: /^you$/iu }));
    expect(screen.getByText(/no goals yet/iu)).toBeInTheDocument();

    await user.click(screen.getByRole('button', { name: /^sign out\b/iu }));
    client.nextSignInAs(SAM);
    await user.click(await screen.findByRole('button', { name: /continue with google/iu }));
    await user.click(await screen.findByRole('button', { name: /^you$/iu }));
    expect(await screen.findByText('Calves up, waist flat')).toBeInTheDocument();
  }, 30_000);

  it('remounts local state when Firebase changes directly between accounts', async () => {
    const client = new FakeAuthClient({ initial: SAM });
    const user = userEvent.setup();
    render(<App authClient={client} />);

    await screen.findByRole('navigation', { name: /main/iu });
    await addBodyGoal(user);
    await user.click(screen.getByRole('button', { name: /^you$/iu }));
    expect(await screen.findByText('Calves up, waist flat')).toBeInTheDocument();

    // An auth observer is allowed to deliver A -> B without an intervening
    // signed-out state. Account A's in-memory data must disappear immediately.
    act(() => {
      client.emit(ALEX);
    });
    await screen.findByRole('button', { name: /start tracking something/iu });
    await user.click(screen.getByRole('button', { name: /^you$/iu }));
    expect(await screen.findByText(/no goals yet/iu)).toBeInTheDocument();
    expect(screen.queryByText('Calves up, waist flat')).not.toBeInTheDocument();
    expect(screen.getByText('alex@example.com')).toBeInTheDocument();
  }, 30_000);

  it('starts the Face camera after a new tracker mounts its preview', async () => {
    const originalMediaDevices = Object.getOwnPropertyDescriptor(navigator, 'mediaDevices');
    const stop = vi.fn();
    const stream = { getTracks: () => [{ stop }] } as unknown as MediaStream;
    const getUserMedia = vi.fn(() => Promise.resolve(stream));
    Object.defineProperty(navigator, 'mediaDevices', {
      configurable: true,
      value: { getUserMedia },
    });
    const play = vi.spyOn(HTMLMediaElement.prototype, 'play').mockResolvedValue();
    const client = new FakeAuthClient({ initial: SAM });
    const user = userEvent.setup();
    const rendered = render(<App authClient={client} />);

    try {
      await screen.findByRole('navigation', { name: /main/iu });
      await user.click(screen.getByRole('button', { name: /^face$/iu }));
      await user.click(await screen.findByRole('button', { name: /new face scan/iu }));
      const input = await screen.findByRole('textbox', { name: /what to watch/iu });
      expect(getUserMedia).not.toHaveBeenCalled();

      await user.type(input, 'my acne');
      await user.click(screen.getByRole('button', { name: /new face scan/iu }));
      await waitFor(() => {
        expect(getUserMedia).toHaveBeenCalledOnce();
      });
      await waitFor(() => {
        expect(document.querySelector('video')?.srcObject).toBe(stream);
      });
    } finally {
      rendered.unmount();
      play.mockRestore();
      if (originalMediaDevices) {
        Object.defineProperty(navigator, 'mediaDevices', originalMediaDevices);
      } else {
        Reflect.deleteProperty(navigator, 'mediaDevices');
      }
    }
    expect(stop).toHaveBeenCalledOnce();
  }, 30_000);

  it('deletes the Firebase account and only that account local partition', async () => {
    const client = new FakeAuthClient({ initial: null });
    const { user } = await signIn(client);
    await addBodyGoal(user);
    await user.click(screen.getByRole('button', { name: /^you$/iu }));

    await user.click(screen.getByRole('button', { name: /delete axis account/iu }));
    await user.click(screen.getByRole('button', { name: /tap again to delete your account/iu }));
    expect(client.prepareAccountDeletionMock).toHaveBeenCalledOnce();
    expect(client.deleteAccountMock).toHaveBeenCalledOnce();
    expect(
      await screen.findByRole('button', { name: /continue with google/iu }),
    ).toBeInTheDocument();

    client.nextSignInAs(SAM);
    await user.click(screen.getByRole('button', { name: /continue with google/iu }));
    await user.click(await screen.findByRole('button', { name: /^you$/iu }));
    await waitFor(() => {
      expect(screen.getByText(/no goals yet/iu)).toBeInTheDocument();
    });
  }, 30_000);
});
