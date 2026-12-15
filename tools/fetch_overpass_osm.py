"""1つの市区町村の歩ける道を Overpass API から取る（.osm、XML）。手で少しだけエリアパックを作るとき用。

  python tools/fetch_overpass_osm.py 28202 work/
  python tools/build_area_packs.py work/28202_*.osm --only 28202 --out dist/roads

全国の分は GitHub Actions（.github/workflows/roads.yml）が Geofabrik のファイルから作る
（Overpass は皆で使うサーバーなので、たくさん取らない）。
範囲が大きいときは、0.1度ずつのマスに分けて、少し待ちながら取る。
"""

from __future__ import annotations

import math
import sys
import time
import urllib.parse
import urllib.request
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from build_area_packs import municipalities  # noqa: E402

URL = "https://overpass-api.de/api/interpreter"
FILTER = ('["highway"]["highway"!~"^(motorway|motorway_link|trunk_link|construction|proposed'
          '|abandoned|raceway|bus_guideway|platform|elevator)$"]["foot"!~"^(no|private)$"]'
          '["access"!~"^(no|private)$"]["area"!="yes"]')
STEP = 0.1


def main(code: str, out: Path) -> None:
    area = municipalities(Path("assets/data/shelters_japan.json.gz"))[code]
    s, w, n, e = area["bbox"]
    out.mkdir(parents=True, exist_ok=True)
    rows, cols = math.ceil((n - s) / STEP), math.ceil((e - w) / STEP)
    print(f"{area['name']}：{rows}×{cols} マス")
    for i in range(rows):
        for j in range(cols):
            ts, tw = s + i * STEP, w + j * STEP
            tn, te = min(n, ts + STEP), min(e, tw + STEP)
            q = f"[out:xml][timeout:240];way({ts},{tw},{tn},{te}){FILTER};(._;>;);out qt;"
            dst = out / f"{code}_{i}{j}.osm"
            for attempt in range(6):
                try:
                    req = urllib.request.Request(
                        URL, data=urllib.parse.urlencode({"data": q}).encode(),
                        headers={"User-Agent": "BeaconAreaPackBuilder/0.1"})
                    with urllib.request.urlopen(req, timeout=300) as res:
                        dst.write_bytes(res.read())
                    print(f"  {dst.name}: {dst.stat().st_size / 1e6:.1f} MB")
                    break
                except Exception as err:  # noqa: BLE001
                    print(f"  {dst.name}: {err}（少し待ってからもう一度）")
                    time.sleep((attempt + 1) * 45)
            else:
                sys.exit("取れませんでした")
            time.sleep(10)


if __name__ == "__main__":
    main(sys.argv[1], Path(sys.argv[2]))
