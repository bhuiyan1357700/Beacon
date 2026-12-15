"""歩ける道のデータ（OpenStreetMap）から、アプリに入れる「道のつながり」のファイルを作る。

使い方：
  1. Overpass API で神戸市の歩ける道を取ってくる（3×3 のマスに分けて9ファイル）
       bash tools/overpass_kobe_walk_tiles.sh <保存するフォルダ>
     （1回で全部を取る問い合わせは tools/overpass_kobe_walk.txt。重くて断られることがある）
  2. このスクリプトで変換する（ファイルはいくつ渡してもよい。重なる道は1つにまとめる）
       python tools/build_road_graph.py kobe_walk_*.json assets/data/kobe_roads.bin.gz

出てくるファイル（gzip で圧縮した、リトルエンディアンのバイナリ）：
  magic      4 bytes  b'BRG1'
  nodeCount  uint32
  edgeCount  uint32   （向きありで数える。A→B と B→A は2本）
  lat        int32 × nodeCount   緯度 × 10^7
  lng        int32 × nodeCount   経度 × 10^7
  offsets    uint32 × (nodeCount + 1)   点 i から出る道は targets[offsets[i]:offsets[i+1]]
  targets    uint32 × edgeCount
  lengths    uint16 × edgeCount   道の長さ（10cm 単位）

- いちばん大きくつながっている部分だけを残す（離れ小島のような道からは、どこへも行けないため）
- 一方通行は歩く人には関係ないので、すべて両方向にする

地図データ：© OpenStreetMap contributors（ODbL）。アプリに出典を表示すること。
"""

import gzip
import json
import math
import struct
import sys
from collections import deque


def haversine_m(lat1, lng1, lat2, lng2):
    r = 6371008.8
    p1, p2 = math.radians(lat1), math.radians(lat2)
    dp = p2 - p1
    dl = math.radians(lng2 - lng1)
    a = math.sin(dp / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2
    return 2 * r * math.asin(math.sqrt(a))


def build_graph(coords, ways):
    """OSM の点（id → (緯度, 経度)）と道（点の id の並び）から、BRG1 の中身（圧縮前）を作る。

    いちばん大きくつながっている部分だけを残す。全国の道のデータ（tools/build_area_packs.py）でも使う。
    返り値：(中身, 点の数, 道の数, 緯度×10^7, 経度×10^7, 長さ（10cm）)
    """

    # 隣どうしの点をつなぐ（向きなし）
    adj = {}
    for nodes in ways:
        for a, b in zip(nodes, nodes[1:]):
            if a == b or a not in coords or b not in coords:
                continue
            adj.setdefault(a, set()).add(b)
            adj.setdefault(b, set()).add(a)

    # いちばん大きくつながっている部分
    seen = set()
    best = []
    for start in adj:
        if start in seen:
            continue
        comp = []
        queue = deque([start])
        seen.add(start)
        while queue:
            n = queue.popleft()
            comp.append(n)
            for m in adj[n]:
                if m not in seen:
                    seen.add(m)
                    queue.append(m)
        if len(comp) > len(best):
            best = comp

    # 番号を付け直す（緯度の順に並べると、近い点が近い番号になる）
    best.sort(key=lambda n: (coords[n][0], coords[n][1]))
    index = {n: i for i, n in enumerate(best)}

    lat = []
    lng = []
    offsets = [0]
    targets = []
    lengths = []
    for n in best:
        la, lo = coords[n]
        lat.append(round(la * 1e7))
        lng.append(round(lo * 1e7))
        for m in sorted(adj[n], key=lambda x: index[x]):
            mla, mlo = coords[m]
            d = haversine_m(la, lo, mla, mlo)
            targets.append(index[m])
            lengths.append(min(65535, max(1, round(d * 10))))
        offsets.append(len(targets))

    n_count = len(best)
    e_count = len(targets)
    raw = b''.join([
        b'BRG1',
        struct.pack('<II', n_count, e_count),
        struct.pack(f'<{n_count}i', *lat),
        struct.pack(f'<{n_count}i', *lng),
        struct.pack(f'<{n_count + 1}I', *offsets),
        struct.pack(f'<{e_count}I', *targets),
        struct.pack(f'<{e_count}H', *lengths),
    ])
    return raw, n_count, e_count, lat, lng, lengths


def main(sources, dst):
    coords = {}
    ways = {}
    for src in sources:
        with open(src, encoding='utf-8') as f:
            data = json.load(f)
        for el in data['elements']:
            if el['type'] == 'node':
                coords[el['id']] = (el['lat'], el['lon'])
            elif el['type'] == 'way':
                ways[el['id']] = el['nodes']
    ways = list(ways.values())
    print(f'OSM: 点 {len(coords):,} ・ 道 {len(ways):,}')
    raw, n_count, e_count, lat, lng, lengths = build_graph(coords, ways)
    with gzip.open(dst, 'wb', compresslevel=9) as f:
        f.write(raw)

    total_km = sum(lengths) / 10 / 1000 / 2
    lats = [v / 1e7 for v in lat]
    lngs = [v / 1e7 for v in lng]
    print(f'点 {n_count:,} ・ 道（向きあり）{e_count:,} ・ 道の長さ 約{total_km:,.0f}km')
    print(f'範囲：緯度 {min(lats):.4f}〜{max(lats):.4f} ・ 経度 {min(lngs):.4f}〜{max(lngs):.4f}')
    print(f'ファイル：{len(raw) / 1e6:.1f} MB → 圧縮 {dst}')


if __name__ == '__main__':
    if len(sys.argv) < 3:
        print(__doc__)
        sys.exit(1)
    main(sys.argv[1:-1], sys.argv[-1])
