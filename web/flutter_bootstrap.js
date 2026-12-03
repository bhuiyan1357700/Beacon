{{flutter_js}}
{{flutter_build_config}}

// Flutter の標準の service worker は、もう何もしない（自分を消すだけ）ので使わない。
// かわりに sw.js（電波が無くても開けるように、読んだファイルを覚える）を使う。
if ('serviceWorker' in navigator) {
  window.addEventListener('load', () => {
    navigator.serviceWorker.register('sw.js').catch((e) => {
      console.warn('service worker を登録できませんでした', e);
    });
  });
  // はじめて開いたときは、sw.js が動き出す前にアプリのファイルを読んでしまう。
  // 読み終わったファイル（同じサイトの物）を、ここで覚えさせる（覚えていない物だけ）。
  const rememberLoadedFiles = async () => {
    if (!('caches' in window)) return;
    const urls = new Set([location.href.split('#')[0]]);
    for (const entry of performance.getEntriesByType('resource')) {
      if (new URL(entry.name).origin === location.origin) urls.add(entry.name);
    }
    const cache = await caches.open('beacon-v1'); // sw.js の CACHE と同じ名前
    await Promise.all(
      [...urls].map(async (url) => {
        if (!(await cache.match(url, { ignoreSearch: true }))) {
          await cache.add(url).catch(() => {});
        }
      }),
    );
  };
  // （ページから直接覚えさせる。navigator.serviceWorker.ready は、はじめて開いたときに
  //   解決しないことがあるので待たない）
  window.addEventListener('load', () => {
    setTimeout(rememberLoadedFiles, 3000);
    // 道のデータなど、あとから読むファイルもあるので、少ししてからもう一度
    setTimeout(rememberLoadedFiles, 15000);
  });
}

_flutter.loader.load();
