# Plan: Beacon everywhere — "My places" area packs + trip mode

Status: **draft plan, nothing built yet.**

## Why

At the mid-term presentation (12/11) the teachers pointed out that Beacon only
works in Kobe. If someone lives in Kobe but works in Osaka, or is on a trip, the
app has nothing for them — today it even switches to the demo (三宮) when you are
outside Kobe (`AppLocationService.isInKobe`).

## The idea in one picture

| Where you are | What Beacon gives you | Needs internet? |
| --- | --- | --- |
| A place you saved (home / work / school) and downloaded | Map, nearest shelters, **turn-by-turn walking route** | No |
| Anywhere else in Japan (a trip, a visit) | Nearest shelters for the disaster type, distance, **compass arrow** pointing to the shelter | No |
| A trip place, while you still have signal | Offer: "Download this area?" → then full routes | Only for the download |

Two layers:

1. **Built into the app (works anywhere, from install):** every designated
   evacuation shelter in Japan (国土地理院「指定緊急避難場所データ」, ~110,000
   places, about +3 MB) and **compass mode**. Kobe's road data stays built in as now.
2. **Area packs (downloaded on purpose):** one file per area with that area's
   walking roads (and later an offline map). The user downloads packs for
   "My places", or for a trip destination before/at arrival.

## User flows

- **First launch:** "Where do you spend your time?" → add home / work / school
  (pick on map or search a town). Each one shows the pack it needs and its size
  → "Download on Wi-Fi". Skippable.
- **On a trip with no pack:** home screen works as normal, but the shelter card
  says 「この地域の道のデータがありません。方角と距離で案内します」 and the
  navigation screen shows a big arrow + distance instead of a route.
- **Arriving somewhere new with signal:** a one-time banner
  「大阪府の道のデータを入れますか？（約25MB）」.
- **Settings → 保存エリア:** list of downloaded packs (size, data date), update,
  delete, add.

## Phases (build in this order; each phase is usable on its own)

### Phase 1 — Nationwide shelters + compass mode (≈2–3 days)

Solves the teachers' complaint by itself.

- `tools/convert_shelters.py` already reads the GSI CSV (`--city`); add a
  nationwide mode and merge with Kobe's own list (Kobe's data is richer: △ notes,
  備考 — keep Kobe's rows for Kobe, GSI rows elsewhere).
- `ShelterRepository` / `ShelterFinder`: 433 → ~110,000 shelters. The current
  linear scan would be slow-ish; add a simple grid index (same idea as
  `RoadGraph._buildGrid`).
- `AppLocationService`: stop switching to the demo outside Kobe. Demo only when
  the setting is on or there is no GPS.
- Route service: if no road data covers the user, return a "direction only"
  result instead of an error.
- New compass UI on the navigation screen (phone heading via a compass
  plugin, e.g. `flutter_compass`; falls back to "north is up" arrow + bearing text
  if the phone has no compass).
- Credits screen + privacy policy: add 国土地理院 as a source.

### Phase 2 — Area packs: data, hosting, download (≈4–5 days)

- **Pack = one prefecture** (47 packs). Big ones (Tokyo, Osaka, Kanagawa,
  Aichi, Hokkaido) may need splitting — see "Risks / memory".
- **Build script:** extend `tools/build_road_graph.py` to take a prefecture
  (Overpass in tiles, like `overpass_kobe_walk_tiles.sh`), include a ~3 km border
  margin so routes near a prefecture line still work, write the same `BRG1` file.
- **Pack index** (`packs.json`): id, name (日本語), bbox, size, sha256,
  dataAsOf, url.
- **Hosting (backend):** GitHub Releases on the repo (free, fine at student
  scale). `packs.json` at a fixed URL.
- **Download manager:** progress, Wi-Fi-only option, resume after failure,
  sha256 check, free-space check, store in app support folder (not cache — the OS
  must not delete it).
- **Routing:** `OfflineRouteService` holds one graph today → make a service that
  picks the pack covering the start point (built-in Kobe first), loads it on
  demand and keeps at most 1–2 in memory.

### Phase 3 — "My places" (≈2–3 days)

- Save places in `SettingsStore` (name, lat/lng, pack id).
- Onboarding step + settings screen list (replaces the current fixed
  「保存エリア：神戸市」 card).
- "New area" banner when the user is outside every downloaded pack and online.

### Phase 4 — Offline map in each pack (≈3–5 days, optional)

- Today the map pictures come from GSI over the internet and are cached as you
  look at them (`BeaconMap.setUpOfflineCache`). Until this phase, areas you never
  looked at show a blank map while offline — routes and the compass still work.
- Add vector map tiles built from OpenStreetMap (one `.mbtiles`/`.pmtiles` per
  pack, ~30–70 MB) and draw them with a vector tile plugin for `flutter_map`.
  Needs a map style that matches Beacon Mono and Japanese label fonts.

**Total: about 2–3 weeks for one person**, phases 1–3 ≈ 1.5 weeks.

## Sizes (estimates, not measured yet)

| | Size |
| --- | --- |
| App from the store (with nationwide shelters) | ~35 MB |
| Osaka pack (roads / + map in phase 4) | ~25 MB / ~75 MB |
| Hyōgo pack | ~40 MB / ~100 MB |
| Tokyo pack | ~40 MB / ~110 MB |
| Typical commuter (2–3 packs) | ~100–250 MB on the phone |

## Risks and things to watch

- **Memory:** Kobe's graph is 6 MB compressed but several times that in memory.
  A Tokyo/Osaka-sized graph could be 100 MB+ in RAM — too much for cheap phones.
  Measure in phase 2; if too big, split big prefectures into city packs.
- **Routes across pack borders:** solved mostly by the border margin. A route
  that truly needs two packs falls back to compass mode.
- **Shelter data quality outside Kobe:** GSI's list has disaster types but not
  Kobe's △/備考 detail. Show the data source on the card. Each city updates its
  own list → re-run the script regularly (e.g. every 3 months).
- **Compass accuracy:** phone compasses are off near steel/buildings; show
  "about" wording and the distance, and tell users to follow signs on site.
- **Wording / safety:** compass mode must clearly say it is a straight-line
  direction, not a safe walking route (rivers, rail lines, the sea).
- **Licences:** OSM (ODbL) needs the credit line we already show; GSI shelter
  data needs 出典「国土地理院」. Both fine for redistribution with credit.
- **Hosting:** if many people install it, GitHub Releases bandwidth is fine;
  a real launch would move to a CDN.
- **Web version:** keep it Kobe + nationwide shelters + compass (no packs;
  browsers can't reliably store 100 MB).
- **Privacy:** downloading a pack reveals the chosen area to the host (like map
  tiles today). Add one line to the privacy policy.

## Files that change

- `tools/convert_shelters.py`, `tools/build_road_graph.py`, new `tools/build_pack.py`
- `lib/data/shelter_repository.dart`, `lib/services/shelter_finder.dart`
- `lib/services/app_location_service.dart`, `lib/services/offline_route_service.dart`
- new `lib/services/area_packs.dart` (index, download, storage)
- `lib/screens/navigation_screen.dart` (compass mode), `home_screen.dart`,
  `settings_screen.dart`, `credits_screen.dart`, new places/onboarding screen
- `lib/data/settings_store.dart` (saved places)
- `docs/privacy_policy.md`, `docs/store_listing.md`
