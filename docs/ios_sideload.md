# iPhone・iPad で試す（Mac なし・Apple の年会費なし）

App Store に出すには Apple Developer Program（年 US$99）と Mac が要る。
それまでのあいだ、チームの iPhone・iPad で試すための2つの方法。

| | A. アプリとして入れる（Sideloadly） | B. Web 版をホーム画面に追加 |
| --- | --- | --- |
| 必要な物 | Windows の PC・USB ケーブル・Apple ID | Safari だけ |
| 使える期間 | **7日**（すぎたら入れ直す） | ずっと |
| 振動・画面を消さない | 使える | 振動は使えない |
| 向いている使い方 | 本物に近い動きを確かめる | 見た目・流れをすぐ見せる |

---

## A. アプリとして入れる（GitHub で作って、Sideloadly で入れる）

### 1. .ipa を作る（GitHub の Mac が作る）

1. GitHub の Beacon リポジトリ → **Actions** → **iOS build (unsigned)**
2. **Run workflow** を押す（main に push したときも自動で作られる）
3. 15〜25分くらいで終わる。終わった実行を開き、下の **Artifacts** から
   **Beacon-unsigned-ipa** をダウンロードして、zip を開く → `Beacon-unsigned.ipa`

> GitHub の Mac は、公開リポジトリなら無料。非公開リポジトリだと無料枠を
> 10倍の速さで使う（毎月 2,000 分の枠なら、Mac で約 200 分）。何回も回さないこと。

### 2. 準備（はじめの1回だけ）

- **Apple ID は、ふだん使っていない予備の物を使う**（Sideloadly は Apple 以外の道具なので、
  メインの Apple ID は入れない）。予備の Apple ID は appleid.apple.com で作れる。
- PC に **iTunes**（Apple のサイトから入れる版。Microsoft Store 版ではない）と
  **iCloud** を入れる。Sideloadly が iPhone とつながるのに使う。
- PC に **Sideloadly** を入れる（sideloadly.io）。

### 3. 入れる

1. iPhone を USB で PC につなぎ、iPhone で「このコンピュータを信頼」を押す
2. Sideloadly を開き、`Beacon-unsigned.ipa` を窓にドラッグする
3. Apple ID の欄に予備の Apple ID を入れて **Start**（パスワードと確認コードは自分で入れる）
4. iPhone で：**設定 → 一般 → VPNとデバイス管理** → 予備の Apple ID → **信頼**
5. iOS 16 以降：**設定 → プライバシーとセキュリティ → デベロッパモード** を ON
   （iPhone が再起動する）

### 気をつけること

- **7日で開かなくなる。** もう一度 3 の手順で入れ直す（設定は残る）。
- 無料の Apple ID で入れられるアプリは **同時に3つまで**。
- iPad も同じ手順。ただし Wi-Fi だけの iPad は GPS が無いので現在地が粗く、
  SMS と 171 の電話は使えない。

---

## B. Web 版をホーム画面に追加

### 1. Web 版を出す（チームのだれか1人が1回）

- **GitHub Pages を使う場合：** GitHub の Settings → Pages → Source を **GitHub Actions** にしてから、
  Actions → **Web (GitHub Pages)** → **Run workflow**。
  `https://bhuiyan1357700.github.io/Beacon/` で開けるようになる。
  **だれでも見られるページになる**ので、チームで決めてから押す。
- **アプリのサイトを作ったら：** `flutter build web --release --no-web-resources-cdn` でできる
  `build/web` の中身を、サイトに置く（サイトの `/` 以外に置くときは `--base-href /置く場所/`）。
  `--no-web-resources-cdn` を忘れると、電波が無いときに開けない（描画のエンジンを Google から読むため）。

### 2. iPhone・iPad に追加

1. Safari で上のページを開く（はじめは道のデータなどを読むので少し待つ）
2. 共有ボタン → **ホーム画面に追加**
3. ホーム画面の Beacon から開く。位置情報は「許可」を押す

### 気をつけること

- 一度ネットで開いたあとは、電波が無くても開ける（読んだファイルをブラウザが覚える）。
  ただし、ブラウザのデータを消すと、また最初にネットが要る。
- 振動は使えない（音と光は使える）。画面を消さないのも、アプリ版より弱い。
- 音声案内と音は、iPhone のマナーモード（消音）では鳴らないことがある。
