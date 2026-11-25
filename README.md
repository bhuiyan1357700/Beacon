# Beacon（ビーコン）

電波がなくても、**災害の種類に合った避難所**まで音声で案内する避難ナビアプリ。
チーム BBC（Beneficial Bit Computing）

---

## はじめての人：動かし方

> 先にグループで共有した「Flutter開発環境セットアップガイド」を終わらせておいてください（`flutter doctor` で Flutter と Android toolchain に ✓ が付いていればOK）。

```bash
git clone https://github.com/bhuiyan1357700/Beacon.git
cd Beacon
flutter pub get
flutter run
```

テストの実行：

```bash
flutter test
```

---

## いま動くもの

- ホーム画面の「デモ用シミュレーション」で災害を選ぶ
- 緊急モード画面に切り替わり、**その災害に対応した避難所だけ**を近い順に表示
- 避難所をタップすると道案内画面（地図・ルート・音声はこれから）

※ 避難所は今は仮データ（`lib/data/sample_shelters.dart`）。現在地も三宮駅付近で固定。

---

## 避難所データの更新（バックエンド）

アプリには **神戸市「緊急避難場所・避難所一覧」（2026年4月版・433か所）** が入っています（`assets/data/shelters.json`）。
出典：[神戸市 災害時の避難所](https://www.city.kobe.lg.jp/a70034/bosai/prevention/evacuation.html)（「このデータは著作物ではありません。2次利用が可能です。」）

新しい版が出たら：

1. 上のページから「緊急避難場所・避難所一覧」の Excel をダウンロード
2. 変換する（Beaconフォルダで実行）
   ```bash
   python tools/convert_shelters.py ダウンロードしたxlsx --as-of 2026-04
   ```
3. `assets/data/shelters.json` が新しくなる → アプリを再起動

神戸市のデータの決まりごと：

- 神戸市は **土砂災害・洪水・津波・大火事** の4つで指定している。○＝使える、△＝注意して使える（理由は備考）、×・－＝使えない
- △ の避難所も候補に入れるが、○ を先に出し、備考を画面に出す
- データに無い災害はアプリで決めている（画面にも説明が出る）：
  **地震**＝すべての緊急避難場所／**内水氾濫**＝洪水と同じ／**高潮**＝津波と同じ／**火山**＝なし

国土地理院の「指定緊急避難場所データ」（CSV）も、同じスクリプトで変換できます（`--city 神戸市`）。
ファイルが無いときは、仮データ（`lib/data/sample_shelters.dart`）で動きます。

---

## フォルダ構成と担当

```
lib/
├── main.dart                     アプリの入口
├── models/
│   ├── disaster_type.dart        災害の種類（国土地理院データの8種類）
│   ├── shelter.dart              避難所1か所分のデータ
│   ├── geo_point.dart            地図上の1点（緯度・経度）
│   └── evacuation_route.dart     避難ルート・案内ポイント
├── services/
│   ├── services.dart             画面から使う機能の入口（→ docs/backend_api.md）
│   ├── shelter_finder.dart       災害の種類で避難所を選び、近い順に並べる（中心機能）
│   ├── location_service.dart     現在地（GPS）の約束ごと
│   ├── route_service.dart        ルート計算の約束ごと
│   ├── guidance.dart             道案内・読み上げる文を作る
│   └── fakes/                    GPS・ルート計算の仮のもの（本物ができるまで）
├── data/
│   └── sample_shelters.dart      開発用の仮データ → 本物のデータに置き換える
├── screens/
│   ├── home_screen.dart          ホーム（地図＋シミュレーション）
│   ├── emergency_screen.dart     緊急モード（避難所リスト）
│   └── navigation_screen.dart    道案内（地図・ルート・音声）
└── theme/
    └── app_theme.dart            色・文字（通常モード／緊急モード）
test/                             テスト
```

| 場所 | 担当 |
| --- | --- |
| `screens/` | フロントエンド（かいり、ひろと） |
| `theme/` とデザイン | UI/UX（ひなた、ロヒット、かいり） |
| `services/`、`data/`、オフライン地図・ルート計算 | バックエンド（アナス） |
| 避難所データ・ハザードマップの準備 | リサーチ（ひろと、みつき） |

コードの中の `TODO(フロントエンド)` などが、次にやることの目印です。

**フロントエンドの人へ：** 現在地・ルート・音声案内の使い方は [docs/backend_api.md](docs/backend_api.md) にまとめてあります。

---

## チームのルール

1. **`main` に直接pushしない。** 作業ごとにブランチを作る
   ```bash
   git switch -c feature/作業内容   # 例：feature/map
   ```
2. 終わったら GitHub で **Pull Request** を作り、誰か1人に見てもらってから `main` に入れる
3. 作業を始める前に必ず最新にする
   ```bash
   git switch main
   git pull
   ```
4. コミットメッセージは何をしたか分かるように（例：「避難所リストに距離を表示」）
5. 困ったらグループに**エラーのスクショ**を貼る
