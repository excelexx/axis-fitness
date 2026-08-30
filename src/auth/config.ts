export interface FirebasePublicConfig {
  readonly apiKey: string;
  readonly authDomain: string;
  readonly projectId: string;
  readonly appId: string;
}

export interface FirebaseConfigResult {
  readonly config: FirebasePublicConfig | null;
  readonly error: string | null;
}

const REQUIRED = [
  ['VITE_FIREBASE_API_KEY', 'apiKey'],
  ['VITE_FIREBASE_AUTH_DOMAIN', 'authDomain'],
  ['VITE_FIREBASE_PROJECT_ID', 'projectId'],
  ['VITE_FIREBASE_APP_ID', 'appId'],
] as const;

export function readFirebaseConfig(
  environment: Record<string, string | undefined> = import.meta.env,
): FirebaseConfigResult {
  const missing = REQUIRED.filter(([environmentName]) => {
    return (environment[environmentName] ?? '').trim().length === 0;
  }).map(([environmentName]) => environmentName);

  if (missing.length > 0) {
    return {
      config: null,
      error: `Sign-in is not configured. Missing ${missing.join(', ')}.`,
    };
  }

  const config = Object.fromEntries(
    REQUIRED.map(([environmentName, property]) => [property, environment[environmentName]?.trim()]),
  ) as unknown as FirebasePublicConfig;

  try {
    firebaseAuthOrigin(config.authDomain);
  } catch {
    return {
      config: null,
      error: 'Sign-in is not configured. VITE_FIREBASE_AUTH_DOMAIN must be a valid HTTPS host.',
    };
  }

  return { config, error: null };
}

export function firebaseAuthOrigin(authDomain: string): string {
  const value = authDomain.trim();
  if (value.length === 0 || value.includes('/') || value.includes(':')) {
    throw new Error('Firebase authDomain must be a hostname.');
  }
  const url = new URL(`https://${value}`);
  if (url.hostname !== value || url.origin !== `https://${value}`) {
    throw new Error('Firebase authDomain must be a hostname.');
  }
  return url.origin;
}
