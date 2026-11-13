# フロントエンド作業ガイド（Beacon）

Flutterのセットアップが終わった人向けです。上から順番にやってください。

---

## ① GitHubの招待を受ける

メールに届いているGitHubの招待（Beaconリポジトリ）を開いて **Accept** を押す。

## ② プロジェクトをダウンロードする

PowerShellで：

```powershell
cd $HOME
git clone https://github.com/bhuiyan1357700/Beacon.git
cd Beacon
flutter pub get
```

## ③ NDKを入れる（最初の1回だけ）

これがないとAndroidでビルドできません。

1. Android Studio → **More Actions → SDK Manager**
2. **SDK Tools** タブ → 右下の **Show Package Details** にチェック
3. **NDK (Side by side)** を開いて **28.2.13676358** にチェック
4. **Apply → OK**（約1GB、少し時間がかかります）

## ④ アプリを動かしてみる

1. Android Studioでエミュレーターを起動（**More Actions → Virtual Device Manager → ▶**）
2. VS Codeで Beacon フォルダを開く（**File → Open Folder**）
3. **F5** を押す（最初は数分かかります）
4. 「Beacon」のホーム画面が出て、「地震」を押すと緊急モードになればOK

## ⑤ テストを動かしてみる

```powershell
flutter test
```

`All tests passed!` と出ればOK（`skipped` と出るものはまだ作っていない画面のテストです。下の⑨を見てください）。

---

## ⑥ 作業を始めるとき（毎回）

```powershell
git switch main
git pull
git switch -c feature/作る画面の名前
```

例：`feature/home-screen`

## ⑦ 作る画面

Figmaの「画面」ページの **下の段（v2）が完成版** です。上の段は前のバージョンなので、v2を見て作ってください。

中間報告会（12/11）のデモで使う順に：

| 順番 | 画面 | ファイル | テスト |
| --- | --- | --- | --- |
| 1 | ホーム | `lib/screens/home_screen.dart` | `test/screens/home_screen_test.dart` |
| 2 | 緊急モード | `lib/screens/emergency_screen.dart` | `test/screens/emergency_screen_test.dart` |
| 3 | ナビ | `lib/screens/navigation_screen.dart` | `test/screens/navigation_screen_test.dart` |
| 4 | 災害を選ぶ・到着・最初の起動・設定 | 新しく作る | 自分で追加（⑩） |

コードの中の `TODO(フロントエンド)` が、やることの目印です。

## ⑧ Figmaの部品 → Flutterのウィジェット

| Figma | Flutter |
| --- | --- |
| ヘッダー | `AppBar` |
| 下メニュー | `NavigationBar` |
| ボタン（メイン／危険／安全） | `FilledButton` |
| ボタン（サブ） | `OutlinedButton` |
| 災害タイル・避難所カード | `Card` + `GridView` / `ListView` |
| 地図 | `MapLibreMap`（maplibre_gl） |

- 色とフォントは `lib/theme/app_theme.dart` にまとめる。画面ごとに色を直接書かない。
- 災害ごとの色は `lib/models/disaster_type.dart` の `color` を使う。
- Figmaで部品をクリックすると、右側に色・サイズ・余白が出る。

---

## ⑨ テストの使い方（ゴールのテスト）

`test/screens/` の中のテストは2種類あります。

- **今すでに通るテスト**：アプリの大事な動き（例：津波のときは津波に対応した避難所だけ出る）。**これが壊れたら直してください。**
- **`skip: true` が付いたテスト**：Figma v2 の通りに作ったら通るはずの **ゴール**。

画面を作るときの流れ：

1. 作る画面のテストファイルを開く
2. ゴールのテストを1つ選んで、`skip: true` を消す
3. `flutter test test/screens/home_screen_test.dart` を実行 → 最初は失敗する（赤）
4. 画面を作る
5. もう一度実行して通れば（緑）その部分は完成。次のゴールへ

例：「今すぐ避難する」ボタンのテスト

```dart
testWidgets('「今すぐ避難する」ボタンがある', (tester) async {
  await pumpScreen(tester, const HomeScreen());
  expect(find.text('今すぐ避難する'), findsOneWidget);
}, skip: true);   // ← 画面を作ったらこの skip: true を消す
```

## ⑩ 新しいテストの書き方

新しい画面を作ったら、同じ形でテストを追加してください。

```dart
import 'package:beacon/screens/arrival_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_helpers.dart';

void main() {
  testWidgets('「避難所に着きました」と表示される', (tester) async {
    await pumpScreen(tester, const ArrivalScreen());   // 画面を表示
    expect(find.text('避難所に着きました'), findsOneWidget);   // 文字があるか確認
  });

  testWidgets('「ホームに戻る」を押すとホームに戻る', (tester) async {
    await pumpScreen(tester, const ArrivalScreen());
    await tester.tap(find.text('ホームに戻る'));   // ボタンを押す
    await tester.pumpAndSettle();                   // 画面が切り替わるのを待つ
    expect(find.text('Beacon'), findsOneWidget);
  });
}
```

よく使うもの：

| やりたいこと | 書き方 |
| --- | --- |
| 文字があるか | `expect(find.text('文字'), findsOneWidget);` |
| 文字の一部があるか | `find.textContaining('一部')` |
| 無いことを確認 | `findsNothing` |
| ウィジェットの種類で探す | `find.byType(NavigationBar)` |
| ボタンを押す | `await tester.tap(find.text('ボタン'));` |
| 画面の切り替えを待つ | `await tester.pumpAndSettle();` |

---

## ⑪ できたらGitHubに送る

```powershell
flutter test
git add .
git commit -m "ホーム画面を作成"
git push -u origin feature/home-screen
```

GitHubを開いて **Compare & pull request → Create pull request**。
誰かに見てもらってから `main` に入れます。**`flutter test` が通ってから** 出してください。

---

困ったら、エラーのスクショをグループに貼ってください。
