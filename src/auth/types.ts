export type SignInProvider = 'apple' | 'google';

/** A provider window closed by the user is a neutral outcome, not an error. */
export class AuthCancelledError extends Error {
  constructor() {
    super('Authentication was cancelled.');
    this.name = 'AuthCancelledError';
  }
}

export interface AuthUser {
  /** Stable Firebase uid. This is the local data-partition key. */
  readonly id: string;
  readonly displayName: string | null;
  readonly email: string | null;
  readonly photoUrl: string | null;
  readonly providers: readonly SignInProvider[];
}

export interface AuthObserver {
  readonly next: (user: AuthUser | null) => void;
  readonly error: (message: string) => void;
}

/** App-owned seam. Tests provide a fake; Firebase stays behind this boundary. */
export interface AuthClient {
  readonly configurationError: string | null;
  subscribe(observer: AuthObserver): () => void;
  signIn(provider: SignInProvider): Promise<void>;
  signOut(): Promise<void>;
  /**
   * Confirms the current user's identity immediately before destructive local
   * cleanup. Apple authorization is also revoked here while its fresh token is
   * still available.
   */
  prepareAccountDeletion(): Promise<void>;
  /** Deletes the account authorized by prepareAccountDeletion(). */
  deleteAccount(): Promise<void>;
}
