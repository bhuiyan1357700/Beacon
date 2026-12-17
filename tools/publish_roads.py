"""全国のエリアパック（市区町村ごとの道のデータ）を作って、GitHub Releases に置く。

GitHub Actions（.github/workflows/roads.yml）が月に1回動かす。

  python tools/publish_roads.py work/ [--prefectures "27 28"] [--no-upload]

1. Geofabrik から日本全体の OSM ファイル（japan-latest.osm.pbf、約2GB）を1回だけ取る
   （関西だけを作るときは、7分の1の大きさの関西のファイルを使う）
2. osmium extract で、都道府県ごとのファイルに1回で分ける（範囲は避難所から決める）
3. 都道府県ごとに tools/build_area_packs.py で市区町村のパックを作る
4. 都道府県ごとのリリース「roads-27」などに置く（1つのリリースに置けるのは1000個まで）
5. 一覧 roads-index.json（どのパックがどこにあるか）を、リリース「roads」に置く。
   一部の都道府県だけ作り直したときは、前の一覧に足す

必要なもの：osmium-tool（osmium コマンド）、pyosmium、gh（GitHub CLI。GH_TOKEN・GITHUB_REPOSITORY）
地図データ：© OpenStreetMap contributors（ODbL）
"""

from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from build_area_packs import municipalities  # noqa: E402

# 地図のファイルの置き場所。上から順にためす（Geofabrik は GitHub からの接続を断ることがあるので、
# だめなら OpenStreetMap フランスが配っている同じ地域のファイルを使う）
JAPAN_URLS = [
    "https://download.geofabrik.de/asia/japan-latest.osm.pbf",
    "https://download.openstreetmap.fr/extracts/asia/japan-latest.osm.pbf",
]
# 関西だけのファイル（約0.4GB）。となりの地方との境目では、県の外の道が少し欠けることがある
KANSAI_URLS = [
    "https://download.geofabrik.de/asia/japan/kansai-latest.osm.pbf",
    "https://download.openstreetmap.fr/extracts/asia/japan/kansai-latest.osm.pbf",
]
KANSAI = {"25", "26", "27", "28", "29", "30"}  # 滋賀・京都・大阪・兵庫・奈良・和歌山
SHELTERS = Path("assets/data/shelters_japan.json.gz")


def run(*cmd: str, check: bool = True) -> subprocess.CompletedProcess:
    print("$", " ".join(cmd), flush=True)
    return subprocess.run(cmd, check=check, text=True, capture_output=not check)


def download(urls: list[str], to: Path) -> None:
    """[urls] を上から順にためして、取れたものを [to] に置く"""
    for url in urls:
        # つながらないときも、少しずつ待って何度かためす（--retry だけでは、接続を断られると1回で終わる）
        got = subprocess.run(["curl", "-fL", "--retry", "3", "--retry-all-errors",
                              "--retry-delay", "20", "--connect-timeout", "30",
                              "-o", str(to), url])
        if got.returncode == 0:
            print(f"地図のファイル：{url}", flush=True)
            return
        print(f"取れませんでした（curl {got.returncode}）：{url}", flush=True)
    sys.exit("地図のファイルをどこからも取れませんでした")


def repo() -> str:
    return os.environ.get("GITHUB_REPOSITORY", "bhuiyan1357700/Beacon")


def ensure_release(tag: str, title: str) -> None:
    if run("gh", "release", "view", tag, check=False).returncode != 0:
        run("gh", "release", "create", tag, "--title", title, "--latest=false",
            "--notes", "Beacon アプリがダウンロードする道のデータ。"
                       "GitHub Actions（Road data）が作る。手で消さないこと。")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("work", type=Path)
    parser.add_argument("--prefectures", default="", help="2けたのコード（空ならすべて）")
    parser.add_argument("--osm", type=Path, help="日本全体の .osm.pbf（無ければ Geofabrik から取る）")
    parser.add_argument("--no-upload", action="store_true", help="作るだけ（試すとき）")
    args = parser.parse_args()
    work: Path = args.work
    work.mkdir(parents=True, exist_ok=True)

    areas = municipalities(SHELTERS)
    wanted = set(args.prefectures.split()) or {c[:2] for c in areas}
    prefs: dict[str, list[float]] = {}
    for code, a in areas.items():
        p = code[:2]
        if p not in wanted:
            continue
        s, w, n, e = a["bbox"]
        b = prefs.setdefault(p, [s, w, n, e])
        prefs[p] = [min(b[0], s), min(b[1], w), max(b[2], n), max(b[3], e)]
    print(f"都道府県：{' '.join(sorted(prefs))}")

    # 1. 日本全体（関西だけなら関西のファイル）
    osm = args.osm
    if osm is None:
        kansai_only = set(prefs) <= KANSAI
        osm = work / ("kansai.osm.pbf" if kansai_only else "japan.osm.pbf")
        if not osm.exists():
            download(KANSAI_URLS if kansai_only else JAPAN_URLS, osm)

    # 2. 都道府県ごとに1回で分ける
    pref_dir = work / "pref"
    pref_dir.mkdir(exist_ok=True)  # osmium は出力先のフォルダーを自分では作らない
    config = {
        "directory": str(pref_dir),
        "extracts": [
            {"output": f"{p}.osm.pbf", "bbox": [b[1], b[0], b[3], b[2]]}  # 西,南,東,北
            for p, b in sorted(prefs.items())
        ],
    }
    (work / "extracts.json").write_text(json.dumps(config), encoding="utf-8")
    run("osmium", "extract", "--overwrite", "-c", str(work / "extracts.json"), str(osm))
    if args.osm is None:
        osm.unlink()  # ディスクをあける

    # 3〜4. 都道府県ごとに作って置く
    index: dict[str, dict] = {}
    for p in sorted(prefs):
        out = work / "roads" / p
        run(sys.executable, str(Path(__file__).parent / "build_area_packs.py"),
            str(work / "pref" / f"{p}.osm.pbf"), "--prefecture", p,
            "--out", str(out), "--shelters", str(SHELTERS))
        (work / "pref" / f"{p}.osm.pbf").unlink()
        listing = out / f"index-{p}.json"
        if not listing.exists():
            continue
        packs = json.loads(listing.read_text(encoding="utf-8"))
        tag = f"roads-{p}"
        for code, info in packs.items():
            info["url"] = f"https://github.com/{repo()}/releases/download/{tag}/{info.pop('file')}"
            index[code] = info
        if not args.no_upload:
            ensure_release(tag, f"道のデータ（都道府県 {p}）")
            files = sorted(str(f) for f in out.glob("*.bin.gz"))
            for i in range(0, len(files), 50):  # 長すぎるコマンドにならないよう、50個ずつ
                run("gh", "release", "upload", tag, *files[i:i + 50], "--clobber")
        for f in out.glob("*.bin.gz"):
            f.unlink()

    # 5. 一覧（一部だけ作ったときは、前の一覧に足す）
    previous: dict[str, dict] = {}
    if not args.no_upload and wanted != {c[:2] for c in areas}:
        got = run("gh", "release", "download", "roads", "--pattern", "roads-index.json",
                  "--dir", str(work), "--clobber", check=False)
        if got.returncode == 0:
            previous = json.loads((work / "roads-index.json").read_text(encoding="utf-8"))["packs"]
    merged = {**previous, **index}
    (work / "roads-index.json").write_text(
        json.dumps({"format": 1, "packs": merged}, ensure_ascii=False), encoding="utf-8")
    print(f"一覧：{len(merged)}個（今回 {len(index)}個）")
    if not args.no_upload:
        ensure_release("roads", "道のデータの一覧")
        run("gh", "release", "upload", "roads", str(work / "roads-index.json"), "--clobber")


if __name__ == "__main__":
    main()
