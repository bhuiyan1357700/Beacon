# バックエンドの使い方（フロントエンド向け）

画面から使う機能は、すべて `Services` から取り出します。

```dart
import 'package:beacon/services/services.dart';
```

今は **仮（Fake）** のものが入っています。GPS や本物のルート計算がまだ無くても、
このページのとおりに画面を作っておけば、バックエンドが本物に差し替えたときに
**画面のコードは変えなくて大丈夫** です。

| 機能 | 使うもの | 今入っているもの |
| --- | --- | --- |
| 現在地 | `Services.location` | 三宮駅付近で固定（歩くシミュレーションあり） |
| ルート計算 | `Services.routes` | L字の仮ルート（実際の道ではない） |
| 道案内・音声の文 | `GuidanceSession` | **本物**（このまま使える） |

---

## 1. 現在地 `Services.location`

```dart
// 最初に1回、許可をお願いする
final status = await Services.location.requestPermission();
if (status != LocationPermissionStatus.granted) {
  // 「位置情報をオンにしてください」を表示
}

// 今の現在地（1回だけ）
final GeoPoint here = await Services.location.currentPosition();

// 動くたびに更新（最初に今の位置が1回流れてくる）
Services.location.watchPosition().listen((GeoPoint p) { ... });
```

- 現在地が取れないときは `LocationUnavailableException` が投げられます。
- `GeoPoint` は `latitude` / `longitude` を持つだけのクラスです。
  MapLibre に渡すときは `LatLng(p.latitude, p.longitude)` に変換してください。
- 緊急モード画面の `demoLatitude/demoLongitude` は、`currentPosition()` に置き換えられます。

## 2. ルート計算 `Services.routes`

```dart
final plan = await Services.routes.planRoute(
  from: here,
  to: shelter,               // ShelterMatch.shelter
  disasterType: disasterType,
);

plan.main            // おすすめのルート
plan.alternatives    // 別ルート（無いこともある）
```

`EvacuationRoute`（1本のルート）の中身：

| フィールド | 意味 | 画面での使いみち |
| --- | --- | --- |
| `points` | ルートの形（`List<GeoPoint>`） | 地図に線を描く |
| `distanceMeters` | 歩く距離 | 「歩いて 450m」 |
| `estimatedDuration` | おおよその時間 | 「約8分」 |
| `steps` | 案内ポイント（出発・曲がり角・到着） | 案内の一覧、矢印アイコン |
| `warnings` | 注意事項の文 | 黄色い注意表示 |

`RouteStep`（案内ポイント）：`maneuver`（`Maneuver.left` など。アイコン選びに使う）、
`instruction`（「右に曲がります」）、`distanceMeters`（次の案内ポイントまでの距離）。

- 見つからないときは `RouteNotFoundException` が投げられます。
- 計算には時間がかかることがあります。読み込み中の表示を用意してください。
  確認したいときは `Services.routes = const FakeRouteService(delay: Duration(seconds: 2));`

## 3. 道案内・音声 `GuidanceSession`

ルートと現在地から、「次はどこで曲がるか」「今なにを読み上げるか」を出します。
**読み上げる文はバックエンドが作るので、画面は `announcement` を読むだけ** です。

```dart
final session = GuidanceSession(plan.main);
session.follow(Services.location.watchPosition()).listen((u) {
  if (u.announcement != null) tts.speak(u.announcement!);   // flutter_tts

  u.nextStep                  // 次の案内ポイント（矢印アイコン・文）
  u.distanceToNextStepMeters  // 「50m先」
  u.remainingDistanceMeters   // 残りの距離
  u.remainingDuration         // 残りの時間
  u.isOffRoute                // true なら planRoute をもう一度呼んでルートを作り直す
  u.hasArrived                // true なら到着画面へ
});
```

読み上げられる文の例：

```
北へ進みます。避難所まで約410mです
約50m先、右に曲がります
まもなく、右に曲がります
ルートから外れています
避難所に到着しました
```

## 4. デモ：歩いているふりをする

GPS が無くても、ルートに沿って歩くふりができます（発表のデモや音声の確認に使えます）。

```dart
final fake = Services.location as FakeLocationService;
fake.simulateWalk(plan.main.points, speedup: 10);  // 10倍速で歩く
fake.stopWalk();                                    // 止める
fake.moveTo(GeoPoint(34.69, 135.19));               // 好きな場所へ移動
```

---

## 決まりごと（バックエンドとの約束）

- `steps` の最初は必ず `Maneuver.depart`、最後は必ず `Maneuver.arrive`。
- `points` の最初は出発地、最後は避難所の位置。
- 距離はすべて **メートル**、角度は **度**（0=北、90=東）。
- 歩く速さは `evacuationWalkingSpeed`（1.0m/秒）で計算している。
- ここに書いてある名前・形を変えるときは、先にグループで相談する。
