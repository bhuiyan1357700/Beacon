"""避難所データの最新版を作る（GitHub Actions が毎週動かす。手でも動かせる）。

  python tools/update_shelter_data.py dist/ [--previous 前回の manifest.json]

1. 神戸市のページから、いちばん新しい「緊急避難場所・避難所一覧」の Excel を探して取る
2. 国土地理院の「指定緊急避難場所データ」（全国の CSV）を取る
   （国土地理院の「ご利用上の注意」に同意したうえで使っている。アプリでも注意を表示している）
3. tools/convert_shelters.py と同じ形に変える：
     dist/shelters.json            神戸市
     dist/shelters_japan.json.gz   全国（神戸市を除く）
4. dist/manifest.json を書く。アプリはこれを見て、新しければダウンロードする：
     {"format": 1, "files": {"shelters.json": {
         "sha256": ファイルの SHA-256, "bytes": 大きさ, "generated": 作った日,
         "dataAsOf": データの時点, "count": 件数, "content": 中身の SHA-256}, ...}}

--previous を渡すと、中身（content）が前回と同じファイルは、前回の generated を引き継ぐ。
アプリは generated が新しいときだけダウンロードするので、中身が変わらなければ何も起きない。
すべて同じなら「changed=false」を出す（GitHub Actions は公開しない）。

少しでもおかしければ（件数が少なすぎる・取れない）止める。古いデータのまま公開しない。
"""

from __future__ import annotations

import argparse
import gzip
import hashlib
import json
import os
import re
import sys
import urllib.request
from datetime import date
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import convert_shelters as conv  # noqa: E402

KOBE_PAGE = "https://www.city.kobe.lg.jp/a70034/bosai/prevention/evacuation.html"
GSI_CSV = "https://hinanmap.gsi.go.jp/hinanjocp/defaultFtpData/csv/mergeFromCity_2.csv"

# これより少なければ、取り方がおかしいので止める
MIN_KOBE = 300
MIN_JAPAN = 100_000


def fetch(url: str) -> bytes:
    req = urllib.request.Request(url, headers={"User-Agent": "Beacon-shelter-data-updater"})
    with urllib.request.urlopen(req, timeout=120) as res:
        return res.read()


def find_kobe_excel(html: str) -> tuple[str, str]:
    """神戸市のページから（Excel の URL, データの時点 "2026-04"）を探す"""
    m = re.search(
        r'href="([^"]+\.xlsx)"[^>]*>[^<]*緊急避難場所・避難所一覧【(\d{4})年(\d{1,2})月】',
        html,
    )
    if not m:
        sys.exit("神戸市のページに、避難所一覧の Excel が見つかりません（ページが変わった？）")
    url = urllib.request.urljoin(KOBE_PAGE, m.group(1))
    return url, f"{m.group(2)}-{int(m.group(3)):02d}"


def content_hash(path: Path) -> str:
    """ファイルの中身（避難所・説明）の SHA-256。作った日（generated）は入れない"""
    raw = path.read_bytes()
    if path.suffix == ".gz":
        raw = gzip.decompress(raw)
    data = json.loads(raw)
    data.pop("generated", None)
    return hashlib.sha256(
        json.dumps(data, ensure_ascii=False, sort_keys=True).encode("utf-8")
    ).hexdigest()


def describe(path: Path) -> dict:
    raw = path.read_bytes()
    data = json.loads(gzip.decompress(raw) if path.suffix == ".gz" else raw)
    return {
        "sha256": hashlib.sha256(raw).hexdigest(),
        "bytes": len(raw),
        "generated": data["generated"],
        "dataAsOf": data["dataAsOf"],
        "count": len(data["shelters"]),
        "content": content_hash(path),
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("out", type=Path)
    parser.add_argument("--previous", type=Path, help="前回公開した manifest.json")
    args = parser.parse_args()
    out: Path = args.out
    out.mkdir(parents=True, exist_ok=True)
    work = out / "_download"
    work.mkdir(exist_ok=True)

    # 1. 神戸市
    url, kobe_as_of = find_kobe_excel(fetch(KOBE_PAGE).decode("utf-8", "replace"))
    print(f"神戸市：{url}（{kobe_as_of}）")
    xlsx = work / "kobe.xlsx"
    xlsx.write_bytes(fetch(url))
    kobe, notes = conv.convert_kobe(xlsx)
    if len(kobe) < MIN_KOBE:
        sys.exit(f"神戸市の避難所が {len(kobe)}件しかありません。止めます")
    conv.write_output(kobe, notes, "神戸市「緊急避難場所・避難所一覧」", kobe_as_of,
                      out / "shelters.json")

    # 2. 全国（国土地理院）
    csv = work / "japan.csv"
    csv.write_bytes(fetch(GSI_CSV))
    japan = conv.convert_gsi([csv], None, "兵庫県神戸市")
    if len(japan) < MIN_JAPAN:
        sys.exit(f"全国の避難所が {len(japan)}件しかありません。止めます")
    conv.write_output(japan, {}, "国土地理院 指定緊急避難場所データ",
                      date.today().strftime("%Y-%m"), out / "shelters_japan.json.gz")

    for f in work.iterdir():
        f.unlink()
    work.rmdir()

    # 3. manifest（中身が前回と同じファイルは、前回の generated を引き継ぐ）
    previous = {}
    if args.previous and args.previous.exists():
        previous = json.loads(args.previous.read_text(encoding="utf-8")).get("files", {})
    files = {}
    changed = False
    for name in ("shelters.json", "shelters_japan.json.gz"):
        info = describe(out / name)
        old = previous.get(name)
        if old and old.get("content") == info["content"]:
            info["generated"] = old["generated"]
        else:
            changed = True
        files[name] = info
        print(f"  {name}: {info['count']}件 {info['dataAsOf']} "
              f"{'（変わった）' if not old or old.get('content') != info['content'] else '（同じ）'}")
    (out / "manifest.json").write_text(
        json.dumps({"format": 1, "files": files}, ensure_ascii=False, indent=1),
        encoding="utf-8",
    )

    print(f"changed={str(changed).lower()}")
    if gh_out := os.environ.get("GITHUB_OUTPUT"):
        with open(gh_out, "a", encoding="utf-8") as f:
            f.write(f"changed={str(changed).lower()}\n")


if __name__ == "__main__":
    main()
