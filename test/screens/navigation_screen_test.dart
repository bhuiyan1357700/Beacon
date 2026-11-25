// ナビ画面のテスト
//
// 「skip: true」は、Figma（v2）のデザイン通りに作ったら通るはずのゴール。
// 画面を作ったら skip を消して確認してください。

import 'package:beacon/data/sample_shelters.dart';
import 'package:beacon/models/disaster_type.dart';
import 'package:beacon/screens/navigation_screen.dart';
import 'package:beacon/services/polyline.dart';
import 'package:beacon/services/services.dart';
import 'package:beacon/services/shelter_finder.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_helpers.dart';

void main() {
  // テスト用：避難所Aまで350m
  final match = ShelterMatch(sampleShelters.first, 350);

  // ---- 今すでに通るテスト ----

  testWidgets('行き先の避難所の名前が出る', (tester) async {
    await pumpScreen(
      tester,
      NavigationScreen(match: match, disasterType: DisasterType.earthquake),
    );
    expect(find.text(sampleShelters.first.name), findsOneWidget);
  });

  // ---- ゴール（デザイン v2 を作ったら skip を消す） ----

  testWidgets('残りの距離が「残り 350m」のように出る（ルートに沿った距離）', (tester) async {
    await pumpScreen(
      tester,
      NavigationScreen(match: match, disasterType: DisasterType.earthquake),
    );
    // 画面と同じように、仮の現在地から仮のルートを計算する
    final plan = await const FakeRouteService().planRoute(
      from: demoLocation,
      to: sampleShelters.first,
      disasterType: DisasterType.earthquake,
    );
    expect(
      find.text('残り ${formatDistance(plan.main.distanceMeters)}'),
      findsOneWidget,
    );
  });

  testWidgets('最初の曲がり角を大きく出す（例：北へ進んで「左折」）', (tester) async {
    await pumpScreen(
      tester,
      NavigationScreen(match: match, disasterType: DisasterType.earthquake),
    );
    expect(find.text('左折'), findsOneWidget);
    expect(find.textContaining('m先'), findsOneWidget);
  });

  testWidgets('「消音」を押すと音声案内が OFF になる', (tester) async {
    await pumpScreen(
      tester,
      NavigationScreen(match: match, disasterType: DisasterType.earthquake),
    );
    expect(find.text('音声案内 ON'), findsOneWidget);
    await tester.tap(find.text('消音'));
    await tester.pump();
    expect(find.text('音声案内 OFF'), findsOneWidget);
  });

  testWidgets('歩いて着くと、案内が読み上げられて到着画面になる', (tester) async {
    final location = FakeLocationService();
    final speech = SilentSpeechService();
    Services.location = location;
    Services.speech = speech;
    addTearDown(Services.useFakes);

    await pumpScreen(
      tester,
      NavigationScreen(match: match, disasterType: DisasterType.earthquake),
    );
    final plan = await const FakeRouteService().planRoute(
      from: demoLocation,
      to: sampleShelters.first,
      disasterType: DisasterType.earthquake,
    );
    // 10mずつ歩く
    final line = Polyline(plan.main.points);
    for (var d = 0.0; d <= line.lengthMeters; d += 10) {
      location.moveTo(line.pointAt(d));
      await tester.pump();
    }
    location.moveTo(plan.main.points.last);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    expect(speech.spoken.first, startsWith('北へ進みます'));
    expect(speech.spoken, contains('まもなく、左に曲がります'));
    expect(speech.spoken.last, '避難所に到着しました');
    expect(find.text('避難所に着きました'), findsOneWidget);
  });

  testWidgets('音声案内の表示と「案内を終了」ボタンがある', (tester) async {
    await pumpScreen(
      tester,
      NavigationScreen(match: match, disasterType: DisasterType.earthquake),
    );
    expect(find.textContaining('音声案内'), findsOneWidget);
    expect(find.textContaining('案内を終了'), findsOneWidget);
  });
}
