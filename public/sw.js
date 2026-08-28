/*
 * Axis service worker.
 *
 * Its whole job is to make the app open without a network, which for this app
 * is the normal case rather than a fallback: there is no API to be offline
 * from. It caches this origin's own GET responses and nothing else — a request
 * to another origin is not passed through, it is refused, mirroring the egress
 * guard in the page so the two cannot disagree.
 *
 * No user data is ever cached here. Measurements and photographs live encrypted
 * in IndexedDB and never travel through the network layer at all.
 */

const CACHE = 'axis-shell-v1';

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches
      .open(CACHE)
      .then((cache) => cache.addAll(['/', '/index.html', '/manifest.webmanifest', '/icon.svg']))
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
  if (request.method !== 'GET') return;

  const url = new URL(request.url);
  if (url.origin !== self.location.origin) {
    // Same rule as the page: nothing leaves this origin.
    event.respondWith(new Response('Blocked by Axis: this app is local-only.', { status: 403 }));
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
        .catch(() =>
          caches
            .match('/index.html')
            .then(
              (fallback) =>
                fallback ??
                new Response('Axis is offline and this page is not cached yet.', { status: 504 }),
            ),
        );
    }),
  );
});
