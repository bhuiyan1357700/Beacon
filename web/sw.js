// Beacon（Web 版）の service worker：電波が無くても、一度開いたことがあれば開けるようにする。
//
// - アプリのファイル（同じサイト）：まずネットから読む（新しい版があれば使う）。
//   ネットが無い・遅い（4秒）ときは、覚えておいた物を使う。
// - 地図の絵（国土地理院タイル）：覚えておいた物を先に使う。無ければネットから読んで覚える。
//
// 中身を大きく変えたら CACHE の名前を変える（古い物は消える）。
const CACHE = 'beacon-v1';
const TILE_CACHE = 'beacon-tiles-v1';
const TILE_HOST = 'cyberjapandata.gsi.go.jp';
const NETWORK_TIMEOUT_MS = 4000;

self.addEventListener('install', () => self.skipWaiting());

self.addEventListener('activate', (event) => {
  event.waitUntil(
    (async () => {
      for (const name of await caches.keys()) {
        if (name !== CACHE && name !== TILE_CACHE) await caches.delete(name);
      }
      await self.clients.claim();
    })(),
  );
});

self.addEventListener('fetch', (event) => {
  const request = event.request;
  if (request.method !== 'GET') return;
  const url = new URL(request.url);
  if (url.hostname === TILE_HOST) {
    event.respondWith(cacheFirst(request));
  } else if (url.origin === self.location.origin) {
    event.respondWith(networkFirst(request));
  }
});

async function networkFirst(request) {
  const cache = await caches.open(CACHE);
  const network = fetch(request).then((response) => {
    if (response.ok) cache.put(request, response.clone());
    return response;
  });
  try {
    return await withTimeout(network, NETWORK_TIMEOUT_MS);
  } catch (e) {
    const cached = await cache.match(request, { ignoreSearch: true });
    if (cached) return cached;
    // 覚えた物が無いとき（はじめて開いたとき）は、遅くてもネットを待つ
    return network;
  }
}

async function cacheFirst(request) {
  const cache = await caches.open(TILE_CACHE);
  const cached = await cache.match(request);
  if (cached) return cached;
  const response = await fetch(request);
  if (response.ok || response.type === 'opaque') cache.put(request, response.clone());
  return response;
}

function withTimeout(promise, ms) {
  return new Promise((resolve, reject) => {
    const timer = setTimeout(() => reject(new Error('timeout')), ms);
    promise.then(
      (value) => {
        clearTimeout(timer);
        resolve(value);
      },
      (error) => {
        clearTimeout(timer);
        reject(error);
      },
    );
  });
}
