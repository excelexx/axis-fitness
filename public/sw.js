/*
 * Axis service worker.
 *
 * It caches this origin's own GET responses. Firebase Auth's exact build-time
 * allowlist is passed through without caching; every other cross-origin GET is
 * refused, mirroring the page guard and CSP.
 *
 * No user data is ever cached here. Measurements and photographs live in the
 * signed-in account's local IndexedDB and never travel through this layer.
 */

const CACHE = 'axis-shell-v3';
// Replaced by the Vite build. No Firebase configuration means an empty list.
const FIREBASE_AUTH_ORIGINS = '__AXIS_FIREBASE_AUTH_ORIGINS__'.split(',').filter(Boolean);
// Kept as valid JavaScript in public/; the production build replaces the
// marked empty array with every emitted/static shell file, including hashes.
const SHELL_ASSETS = /* __AXIS_SHELL_ASSETS__ */ [];
const PRECACHE_URLS = ['/', ...SHELL_ASSETS];
const PRECACHE_PATHS = new Set(
  PRECACHE_URLS.map((path) => new URL(path, self.location.origin).pathname),
);
const APPROVED_CROSS_ORIGINS = [
  'https://generativelanguage.googleapis.com',
  ...FIREBASE_AUTH_ORIGINS,
];

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches
      .open(CACHE)
      .then((cache) => cache.addAll(PRECACHE_URLS))
      .then(() => self.skipWaiting()),
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches
      .keys()
      .then((keys) =>
        Promise.all(keys.filter((key) => key !== CACHE).map((key) => caches.delete(key))),
      )
      .then(() => self.clients.claim()),
  );
});

self.addEventListener('fetch', (event) => {
  const request = event.request;
  const url = new URL(request.url);

  // Firebase Hosting serves its popup helper and callback under the app's own
  // origin. Those responses can carry one-time auth state and must never enter
  // the shell cache, even though they are same-origin GETs.
  if (url.origin === self.location.origin && url.pathname.startsWith('/__/auth/')) {
    event.respondWith(fetch(request));
    return;
  }

  if (url.origin !== self.location.origin) {
    if (APPROVED_CROSS_ORIGINS.includes(url.origin)) {
      event.respondWith(fetch(request));
      return;
    }
    event.respondWith(new Response('Blocked by Axis: destination not approved.', { status: 403 }));
    return;
  }

  if (request.method !== 'GET') return;

  // This worker is a shell cache, not a general response cache. Future
  // same-origin endpoints therefore stay network-only unless the build has
  // explicitly listed them as part of the deploy.
  if (request.mode !== 'navigate' && !PRECACHE_PATHS.has(url.pathname)) {
    event.respondWith(fetch(request));
    return;
  }

  event.respondWith(
    caches.match(request).then((cached) => {
      if (cached) {
        // Refresh in the background so a new build is picked up next launch.
        event.waitUntil(
          fetch(request)
            .then((response) => {
              if (response.ok)
                return caches.open(CACHE).then((cache) => cache.put(request, response));
              return undefined;
            })
            .catch(() => undefined),
        );
        return cached;
      }
      return fetch(request)
        .then((response) => {
          if (response.ok && response.type === 'basic') {
            const copy = response.clone();
            event.waitUntil(caches.open(CACHE).then((cache) => cache.put(request, copy)));
          }
          return response;
        })
        .catch(() => {
          if (request.mode !== 'navigate') {
            return new Response('Axis is offline and this asset is not cached yet.', {
              status: 504,
            });
          }
          return caches
            .match('/index.html')
            .then(
              (fallback) =>
                fallback ??
                new Response('Axis is offline and this page is not cached yet.', { status: 504 }),
            );
        });
    }),
  );
});
