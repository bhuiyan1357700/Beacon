"""避難場所のデータを Beacon 用の JSON（assets/data/shelters.json）に変換する。

2種類のデータに対応:

1. 神戸市「緊急避難場所・避難所一覧」(Excel .xlsx)  ← 今アプリに入っているのはこれ
     https://www.city.kobe.lg.jp/a70034/bosai/prevention/evacuation.html
     python tools/convert_shelters.py 20260501164727.xlsx --as-of 2026-04

2. 国土地理院「指定緊急避難場所データ」(CSV)
     https://hinanmap.gsi.go.jp/index.html （「ご利用上の注意」に同意してからダウンロード）
     python tools/convert_shelters.py ダウンロードしたCSV --city 神戸市

   全国版（神戸市は 1. のデータを使うので外す）← アプリに入っているのはこれ
     python tools/convert_shelters.py mergeFromCity_2.csv --exclude 兵庫県神戸市 \
         --as-of 2026-12 --out assets/data/shelters_japan.json.gz

出力の形（サイズを小さくするため配列で保存）:
    {"version": 2, "source": ..., "dataAsOf": "2026-04", "generated": ...,
     "typeNotes": {"3": "…"},
     "shelters": [[id, 名前, 住所, 緯度, 経度, 災害ビット, 注意ビット, 備考], ...]}

  災害ビットは lib/models/disaster_type.dart の順番と同じ:
    0 洪水 / 1 土砂災害 / 2 高潮 / 3 地震 / 4 津波 / 5 大規模な火事 / 6 内水氾濫 / 7 火山現象
  注意ビット: 使えるが注意がある災害（神戸市のデータの「△」）。災害ビットにも含まれる。
  typeNotes: データに無い災害を、どう決めたかの説明（画面に出す）。キーは災害ビットの番号。
"""

from __future__ import annotations

import argparse
import csv
import gzip
import json
import re
import sys
import xml.etree.ElementTree as ET
import zipfile
from datetime import date
from pathlib import Path

FLOOD, LANDSLIDE, STORM_SURGE, EARTHQUAKE, TSUNAMI, FIRE, INLAND_FLOOD, VOLCANO = range(8)
NAMES = ["洪水", "土砂災害", "高潮", "地震", "津波", "大規模な火事", "内水氾濫", "火山現象"]

# ---------------------------------------------------------------------------
# 1. 神戸市の Excel
# ---------------------------------------------------------------------------

# 神戸市が指定している4つの災害（列名 → 災害ビット）
KOBE_COLUMNS = {"土砂災害": LANDSLIDE, "洪水": FLOOD, "津波": TSUNAMI, "大火事": FIRE}
YES = {"○", "〇", "◯"}
CAUTION = {"△"}  # 使えるが注意あり（備考に理由）
# ×・－・空欄 は「その災害では使えない」

# 神戸市は上の4つの災害ごとに指定していて、それ以外の災害の指定はデータに無い。
# アプリでは次のように決める（決め方は画面にも出す）。
KOBE_TYPE_NOTES = {
    EARTHQUAKE: "神戸市は地震で緊急避難場所を分けていないため、すべての緊急避難場所を表示しています。揺れがおさまってから移動してください。",
    INLAND_FLOOD: "内水氾濫は、神戸市の「洪水」の指定で判断しています。",
    STORM_SURGE: "高潮は、神戸市の「津波」の指定で判断しています。",
    VOLCANO: "神戸市には、火山現象の緊急避難場所の指定はありません。",
}

_NS = "{http://schemas.openxmlformats.org/spreadsheetml/2006/main}"


def read_xlsx(path: Path) -> list[list[str]]:
    """Excel の最初のシートを、文字列の表として読む（追加のライブラリ不要）。"""
    with zipfile.ZipFile(path) as z:
        shared = []
        if "xl/sharedStrings.xml" in z.namelist():
            for si in ET.fromstring(z.read("xl/sharedStrings.xml")).iter(f"{_NS}si"):
                shared.append("".join(t.text or "" for t in si.iter(f"{_NS}t")))
        sheet = sorted(n for n in z.namelist() if n.startswith("xl/worksheets/sheet"))[0]
        rows = []
        for r in ET.fromstring(z.read(sheet)).iter(f"{_NS}row"):
            cells: dict[int, str] = {}
            for c in r.iter(f"{_NS}c"):
                col = 0
                for ch in re.match(r"[A-Z]+", c.get("r")).group():
                    col = col * 26 + ord(ch) - 64
                kind = c.get("t")
                if kind == "inlineStr":
                    value = "".join(t.text or "" for t in c.iter(f"{_NS}t"))
                else:
                    v = c.find(f"{_NS}v")
                    if v is None:
                        continue
                    value = shared[int(v.text)] if kind == "s" else v.text
                cells[col - 1] = value
            rows.append([cells.get(i, "") for i in range(max(cells) + 1)] if cells else [])
    return rows


# kintone から書き出すと、文字のうしろに読みがな（カタカナ）がくっついている。
#   例：「葺合中学校グラウンド【屋外】フキアイチュウガッコウオクガイ」
# ただし、本当の名前の一部のカタカナ（センター・プラザ など）は消さない。
_TRAILING_KATAKANA = re.compile(r"(?<=[^゠-ヿ\s　])[ァ-ヺー]+$")
_REAL_ENDINGS = ("センター", "プラザ", "ホール", "スタジオ")


def strip_reading(text: str) -> str:
    text = text.strip()
    m = _TRAILING_KATAKANA.search(text)
    if not m:
        return text
    run = m.group()
    if run.endswith(_REAL_ENDINGS):
        return text
    for ending in _REAL_ENDINGS:  # 「交流センターコウリュウ」→「交流センター」
        i = run.rfind(ending)
        if i != -1:
            return text[: m.start() + i + len(ending)]
    return text[: m.start()]


def convert_kobe(path: Path) -> tuple[list[list], dict[int, str]]:
    rows = read_xlsx(path)
    header = [strip_reading(h) for h in rows[0]]

    def col(name: str) -> int:
        # 同じ名前の列を優先（「住所」と「住所の目安」を取りちがえないように）
        for i, h in enumerate(header):
            if h == name:
                return i
        for i, h in enumerate(header):
            if h.startswith(name):
                return i
        sys.exit(f"列が見つかりません: {name}\n見つかった列: {header}")

    c_no, c_name, c_addr, c_note = col("番号"), col("名称"), col("住所"), col("備考")
    c_lng, c_lat = col("世界_10進_X"), col("世界_10進_Y")
    c_types = {col(name): bit for name, bit in KOBE_COLUMNS.items()}

    shelters = []
    for n, row in enumerate(rows[1:], start=2):
        if len(row) <= max(c_lat, c_lng) or not row[c_name].strip():
            continue
        try:
            lat, lng = round(float(row[c_lat]), 6), round(float(row[c_lng]), 6)
        except ValueError:
            print(f"スキップ（緯度経度なし）: {n}行目", file=sys.stderr)
            continue
        mask = caution = 0
        for c, bit in c_types.items():
            value = row[c].strip() if c < len(row) else ""
            if value in YES | CAUTION:
                mask |= 1 << bit
            if value in CAUTION:
                caution |= 1 << bit
        # データに無い災害（KOBE_TYPE_NOTES の説明どおり）
        mask |= 1 << EARTHQUAKE
        for target, source in ((INLAND_FLOOD, FLOOD), (STORM_SURGE, TSUNAMI)):
            if mask & (1 << source):
                mask |= 1 << target
            if caution & (1 << source):
                caution |= 1 << target
        note = strip_reading(row[c_note]) if c_note < len(row) else ""
        shelters.append([
            f"kobe-{row[c_no].strip() or n}",
            strip_reading(row[c_name]),
            strip_reading(row[c_addr]),
            lat,
            lng,
            mask,
            caution,
            note,
        ])
    return shelters, KOBE_TYPE_NOTES


# ---------------------------------------------------------------------------
# 2. 国土地理院の CSV
# ---------------------------------------------------------------------------

GSI_KEYWORDS = [
    ("洪水", FLOOD), ("崖崩れ", LANDSLIDE), ("高潮", STORM_SURGE), ("地震", EARTHQUAKE),
    ("津波", TSUNAMI), ("火事", FIRE), ("内水", INLAND_FLOOD), ("火山", VOLCANO),
]
GSI_TRUE = {"1", "○", "◯", "〇", "true", "TRUE", "True", "有", "可"}


def read_csv(path: Path) -> tuple[list[str], list[list[str]]]:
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


def convert_gsi(paths: list[Path], city: str | None, exclude: str | None = None) -> list[list]:
    shelters: list[list] = []
    seen: set[str] = set()
    for path in paths:
        header, rows = read_csv(path)
        col_id = find_column(header, "ID", required=False)
        col_name = (find_column(header, "施設", "名", required=False)
                    or find_column(header, "場所", "名", required=False)
                    or find_column(header, "名称"))
        col_addr = find_column(header, "住所")
        col_lat = find_column(header, "緯度")
        col_lng = find_column(header, "経度")
        col_note = find_column(header, "備考", required=False)
        disaster_cols = []
        for keyword, bit in GSI_KEYWORDS:
            c = find_column(header, keyword, required=False)
            if c is None:
                print(f"注意: 「{keyword}」の列がありません（{path.name}）", file=sys.stderr)
            else:
                disaster_cols.append((c, bit))

        for n, row in enumerate(rows, start=2):
            if len(row) < len(header):
                continue
            address = row[col_addr].strip()
            if city and city not in address:
                continue
            if exclude and address.startswith(exclude):
                continue
            try:
                lat = round(float(row[col_lat]), 6)
                lng = round(float(row[col_lng]), 6)
                if not (20 <= lat <= 46 and 122 <= lng <= 154):
                    raise ValueError  # 日本の外（緯度と経度の入れちがいなど）
            except ValueError:
                print(f"スキップ（緯度経度なし）: {path.name} {n}行目", file=sys.stderr)
                continue
            mask = 0
            for c, bit in disaster_cols:
                if row[c].strip() in GSI_TRUE:
                    mask |= 1 << bit
            if mask == 0:
                continue  # どの災害にも対応していない行は使わない
            sid = row[col_id].strip() if col_id is not None and row[col_id].strip() else f"{lat},{lng}"
            if sid in seen:
                continue
            seen.add(sid)
            note = row[col_note].strip() if col_note is not None else ""
            shelters.append([sid, row[col_name].strip(), address, lat, lng, mask, 0, note] if note
                            else [sid, row[col_name].strip(), address, lat, lng, mask])
    return shelters


# ---------------------------------------------------------------------------


def write_output(shelters: list[list], notes: dict[int, str], source: str,
                 as_of: str | None, out: Path) -> None:
    """アプリが読む形（JSON。.gz なら gzip で圧縮）で書き出す。"""
    out.parent.mkdir(parents=True, exist_ok=True)
    data = {
        "version": 2,
        "source": source,
        "dataAsOf": as_of,
        "generated": date.today().isoformat(),
        "typeNotes": {str(bit): text for bit, text in notes.items()},
        "shelters": shelters,
    }
    text = json.dumps(data, ensure_ascii=False, separators=(",", ":"))
    if out.suffix == ".gz":
        # 全国版は大きいので gzip で圧縮（時刻を入れず、同じ入力なら同じファイルになるように）
        out.write_bytes(gzip.compress(text.encode("utf-8"), mtime=0))
    else:
        out.write_text(text, encoding="utf-8")


def main() -> None:
    parser = argparse.ArgumentParser(description="避難場所データ → Beacon用JSON")
    parser.add_argument("files", nargs="+", type=Path, help="神戸市のxlsx、または国土地理院のCSV")
    parser.add_argument("--city", help="（CSVのみ）住所に含まれる市区町村名で絞り込む（例：神戸市）")
    parser.add_argument("--exclude", help="（CSVのみ）住所がこれで始まる避難所を外す（例：兵庫県神戸市）")
    parser.add_argument("--as-of", help="データの時点（例：2026-04）。画面に「2026年4月版」と出る")
    parser.add_argument("--out", type=Path, default=Path("assets/data/shelters.json"))
    args = parser.parse_args()

    if args.files[0].suffix.lower() == ".xlsx":
        if len(args.files) > 1:
            sys.exit("神戸市のxlsxは1つだけ指定してください")
        shelters, notes = convert_kobe(args.files[0])
        source = "神戸市「緊急避難場所・避難所一覧」"
    else:
        shelters, notes = convert_gsi(args.files, args.city, args.exclude), {}
        source = "国土地理院 指定緊急避難場所データ"
    if not shelters:
        sys.exit("避難所が1件もありませんでした。--city の指定やファイルを確認してください。")

    write_output(shelters, notes, source, args.as_of, args.out)

    print(f"{len(shelters)}件の避難所を書き出しました → {args.out}")
    for bit, name in enumerate(NAMES):
        total = sum(1 for s in shelters if s[5] & (1 << bit))
        caution = sum(1 for s in shelters if len(s) > 6 and s[6] & (1 << bit))
        extra = f"（うち注意あり {caution}件）" if caution else ""
        note = "  ※推定" if bit in notes else ""
        print(f"  {name}: {total}件{extra}{note}")


if __name__ == "__main__":
    main()
