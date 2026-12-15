"""市区町村ごとの「道のデータ」（エリアパック）を作る。

アプリに入っている道のデータは神戸市だけ。ほかの市区町村は、使う人が「よくいる場所」や
旅行先の分だけダウンロードする（docs/area_packs_plan.md のフェーズ2）。

  python tools/build_area_packs.py OSMファイル... --out dist/roads [--only 27100,28202] [--prefecture 27]

- OSM ファイル：Geofabrik の地域のファイル（.osm.pbf）でも、Overpass で取った .osm（XML）でもよい
  （GitHub Actions は Geofabrik、手で少しだけ作るときは Overpass）
- 市区町村の範囲は、全国の避難所（assets/data/shelters_japan.json.gz）から決める：
  その市区町村の避難所をすべて囲む四角 ＋ まわり 3km
  （避難所の ID「E2710002866201」の 2〜6 文字目が市区町村コード 27100）
- 歩ける道の決め方は神戸市と同じ（tools/overpass_kobe_walk.txt と同じ条件）
- 中身の形は神戸市と同じ BRG1（tools/build_road_graph.py）

出てくるもの：
  dist/roads/27100.bin.gz         大阪市の道
  dist/roads/index-27.json        その都道府県の分の一覧（あとで roads-index.json にまとめる）

地図データ：© OpenStreetMap contributors（ODbL）。アプリに出典を表示している。
"""

from __future__ import annotations

import argparse
import gzip
import hashlib
import json
import re
import sys
from datetime import date
from pathlib import Path

import osmium

sys.path.insert(0, str(Path(__file__).parent))
from build_road_graph import build_graph  # noqa: E402

# 市区町村のまわりに足す幅（度）。0.03度 ≒ 3km。境目の近くのルートも作れるように
MARGIN = 0.03

# 歩ける道（tools/overpass_kobe_walk.txt と同じ）
EXCLUDED_HIGHWAY = re.compile(
    r"^(motorway|motorway_link|trunk_link|construction|proposed|abandoned|raceway"
    r"|bus_guideway|platform|elevator)$"
)


def walkable(tags) -> bool:
    hw = tags.get("highway")
    if hw is None or EXCLUDED_HIGHWAY.match(hw):
        return False
    if tags.get("foot") in ("no", "private") or tags.get("access") in ("no", "private"):
        return False
    return tags.get("area") != "yes"


PLACE = re.compile(r"^(.+?[都道府県])(.+?郡)?(.+?[市町村区])")


def municipalities(shelters_gz: Path) -> dict[str, dict]:
    """全国の避難所から、市区町村ごとの（名前, 範囲）を作る。

    範囲は避難所を囲む四角 ＋ まわり 3km。緯度・経度がまちがっている避難所が少しあっても
    範囲が大きくなりすぎないよう、避難所が 20 か所以上なら、両はし 1% ずつは入れない。
    """
    data = json.loads(gzip.decompress(shelters_gz.read_bytes()))
    names: dict[str, str] = {}
    points: dict[str, list[tuple[float, float]]] = {}
    for row in data["shelters"]:
        sid, _, address, lat, lng = row[:5]
        if not (isinstance(sid, str) and len(sid) >= 6 and sid[0] == "E" and sid[1:6].isdigit()):
            continue
        code = sid[1:6]
        if code not in names:
            place = PLACE.match(address)
            names[code] = (place.group(1) + place.group(3)) if place else address[:10]
        points.setdefault(code, []).append((lat, lng))

    def trimmed(values: list[float]) -> tuple[float, float]:
        values = sorted(values)
        cut = len(values) // 100 if len(values) >= 20 else 0
        return values[cut], values[len(values) - 1 - cut]

    out: dict[str, dict] = {}
    for code, pts in points.items():
        s, n = trimmed([p[0] for p in pts])
        w, e = trimmed([p[1] for p in pts])
        out[code] = {
            "name": names[code],
            "bbox": [round(s - MARGIN, 4), round(w - MARGIN, 4),
                     round(n + MARGIN, 4), round(e + MARGIN, 4)],
        }
    return out


class _Collector(osmium.SimpleHandler):
    """歩ける道を読み、範囲が重なる市区町村ごとに分けて集める"""

    def __init__(self, areas: dict[str, dict]):
        super().__init__()
        self.areas = areas
        self.coords = {code: {} for code in areas}
        self.ways = {code: [] for code in areas}

    def way(self, w):
        if not walkable(w.tags):
            return
        pts = []
        for n in w.nodes:
            if not n.location.valid():
                return
            pts.append((n.ref, n.location.lat, n.location.lon))
        if len(pts) < 2:
            return
        s = min(p[1] for p in pts)
        n_ = max(p[1] for p in pts)
        w_ = min(p[2] for p in pts)
        e = max(p[2] for p in pts)
        for code, area in self.areas.items():
            bs, bw, bn, be = area["bbox"]
            if n_ < bs or s > bn or e < bw or w_ > be:
                continue
            coords = self.coords[code]
            for ref, la, lo in pts:
                coords[ref] = (la, lo)
            self.ways[code].append([p[0] for p in pts])


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("osm", nargs="+", type=Path, help=".osm.pbf / .osm")
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--shelters", type=Path,
                        default=Path("assets/data/shelters_japan.json.gz"))
    parser.add_argument("--only", help="この市区町村コードだけ（コンマ区切り）")
    parser.add_argument("--prefecture", help="この都道府県コード（2けた）の市区町村だけ")
    parser.add_argument("--min-nodes", type=int, default=50,
                        help="道の点がこれより少ない市区町村は作らない（データが無い）")
    args = parser.parse_args()

    areas = municipalities(args.shelters)
    if args.only:
        wanted = set(args.only.split(","))
        areas = {c: a for c, a in areas.items() if c in wanted}
    if args.prefecture:
        areas = {c: a for c, a in areas.items() if c.startswith(args.prefecture)}
    if not areas:
        sys.exit("作る市区町村がありません（--only / --prefecture を確かめる）")
    print(f"{len(areas)}の市区町村を作ります")

    collector = _Collector(areas)
    for f in args.osm:
        # locations=True：道の点の緯度・経度も一緒に読む（大きなファイルはディスクに置く）
        collector.apply_file(str(f), locations=True, idx="flex_mem")

    out: Path = args.out
    out.mkdir(parents=True, exist_ok=True)
    index = {}
    for code, area in sorted(areas.items()):
        coords, ways = collector.coords[code], collector.ways[code]
        if len(coords) < args.min_nodes:
            print(f"  {code} {area['name']}: 道のデータが少ないので作りません（{len(coords)}点）")
            continue
        raw, n_count, e_count, *_ = build_graph(coords, ways)
        gz = gzip.compress(raw, compresslevel=9, mtime=0)
        name = f"{code}.bin.gz"
        (out / name).write_bytes(gz)
        index[code] = {
            "name": area["name"],
            "bbox": area["bbox"],
            "file": name,
            "bytes": len(gz),
            "sha256": hashlib.sha256(gz).hexdigest(),
            "nodes": n_count,
            "generated": date.today().isoformat(),
        }
        print(f"  {code} {area['name']}: 点 {n_count:,} ・ 道 {e_count:,} → {len(gz) / 1e6:.1f} MB")

    # 都道府県ごとの一覧（GitHub Actions が roads-index.json にまとめる）
    groups: dict[str, dict] = {}
    for code, info in index.items():
        groups.setdefault(code[:2], {})[code] = info
    for pref, packs in groups.items():
        (out / f"index-{pref}.json").write_text(
            json.dumps(packs, ensure_ascii=False, indent=1), encoding="utf-8"
        )
    print(f"{len(index)}個のエリアパックを書き出しました → {out}")


if __name__ == "__main__":
    main()
