"""国土地理院「指定緊急避難場所データ」(CSV) を Beacon 用の JSON に変換する。

使い方（PowerShell）:
    python tools/convert_shelters.py ダウンロードしたCSV --city 神戸市

  --city を付けると、住所にその文字を含む避難所だけを出力する（付けなければ全部）。
  CSV は複数指定できる（例：兵庫県のファイルと大阪府のファイル）。
  出力先: assets/data/shelters.json

出力の形（サイズを小さくするため配列で保存）:
    {"version": 1, "source": ..., "shelters": [[id, 名前, 住所, 緯度, 経度, 災害ビット], ...]}
  災害ビットは lib/models/disaster_type.dart の順番と同じ:
    0 洪水 / 1 土砂災害 / 2 高潮 / 3 地震 / 4 津波 / 5 大規模な火事 / 6 内水氾濫 / 7 火山現象
"""

from __future__ import annotations

import argparse
import csv
import json
import sys
from datetime import date
from pathlib import Path

# CSV の列名に含まれる言葉 → 災害ビットの番号（disaster_type.dart と同じ順番）
DISASTER_KEYWORDS = [
    ("洪水", 0),
    ("崖崩れ", 1),
    ("高潮", 2),
    ("地震", 3),
    ("津波", 4),
    ("火事", 5),
    ("内水", 6),
    ("火山", 7),
]
TRUE_VALUES = {"1", "○", "◯", "〇", "true", "TRUE", "True", "有", "可"}


def read_rows(path: Path) -> tuple[list[str], list[list[str]]]:
    """UTF-8（BOMあり/なし）と Shift_JIS の両方に対応して読む。"""
    for encoding in ("utf-8-sig", "cp932"):
        try:
            with path.open(encoding=encoding, newline="") as f:
                rows = list(csv.reader(f))
            break
        except UnicodeDecodeError:
            continue
    else:
        sys.exit(f"文字コードが読めません: {path}")
    if not rows:
        sys.exit(f"中身が空です: {path}")
    return [h.strip() for h in rows[0]], rows[1:]


def find_column(header: list[str], *keywords: str, required: bool = True) -> int | None:
    for i, name in enumerate(header):
        if all(k in name for k in keywords):
            return i
    if required:
        sys.exit(f"列が見つかりません: {keywords}\n見つかった列: {header}")
    return None


def convert(paths: list[Path], city: str | None) -> list[list]:
    shelters: list[list] = []
    seen: set[str] = set()
    for path in paths:
        header, rows = read_rows(path)
        col_id = find_column(header, "ID", required=False)
        col_name = find_column(header, "施設", "名", required=False)
        if col_name is None:
            col_name = find_column(header, "場所", "名", required=False)
        if col_name is None:
            col_name = find_column(header, "名称")
        col_addr = find_column(header, "住所")
        col_lat = find_column(header, "緯度")
        col_lng = find_column(header, "経度")
        disaster_cols = []
        for keyword, bit in DISASTER_KEYWORDS:
            col = find_column(header, keyword, required=False)
            if col is None:
                print(f"注意: 「{keyword}」の列がありません（{path.name}）", file=sys.stderr)
            else:
                disaster_cols.append((col, bit))

        for n, row in enumerate(rows, start=2):
            if len(row) < len(header):
                continue
            address = row[col_addr].strip()
            if city and city not in address:
                continue
            try:
                lat = round(float(row[col_lat]), 6)
                lng = round(float(row[col_lng]), 6)
            except ValueError:
                print(f"スキップ（緯度経度なし）: {path.name} {n}行目", file=sys.stderr)
                continue
            mask = 0
            for col, bit in disaster_cols:
                if row[col].strip() in TRUE_VALUES:
                    mask |= 1 << bit
            if mask == 0:
                continue  # どの災害にも対応していない行は使わない
            sid = row[col_id].strip() if col_id is not None and row[col_id].strip() else f"{lat},{lng}"
            if sid in seen:
                continue
            seen.add(sid)
            shelters.append([sid, row[col_name].strip(), address, lat, lng, mask])
    return shelters


def main() -> None:
    parser = argparse.ArgumentParser(description="指定緊急避難場所CSV → Beacon用JSON")
    parser.add_argument("csv", nargs="+", type=Path, help="国土地理院からダウンロードしたCSV")
    parser.add_argument("--city", help="住所に含まれる市区町村名で絞り込む（例：神戸市）")
    parser.add_argument("--out", type=Path, default=Path("assets/data/shelters.json"))
    args = parser.parse_args()

    shelters = convert(args.csv, args.city)
    if not shelters:
        sys.exit("避難所が1件もありませんでした。--city の指定やCSVを確認してください。")

    args.out.parent.mkdir(parents=True, exist_ok=True)
    data = {
        "version": 1,
        "source": "国土地理院 指定緊急避難場所データ",
        "generated": date.today().isoformat(),
        "shelters": shelters,
    }
    args.out.write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")

    counts = {k: sum(1 for s in shelters if s[5] & (1 << b)) for k, b in DISASTER_KEYWORDS}
    print(f"{len(shelters)}件の避難所を書き出しました → {args.out}")
    for k, c in counts.items():
        print(f"  {k}: {c}件")


if __name__ == "__main__":
    main()
