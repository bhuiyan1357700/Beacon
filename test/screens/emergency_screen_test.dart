// 緊急モード画面のテスト
//
// 「skip: true」は、Figma（v2）のデザイン通りに作ったら通るはずのゴール。
// 画面を作ったら skip を消して確認してください。

import 'package:beacon/models/disaster_type.dart';
import 'package:beacon/screens/emergency_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_helpers.dart';

void main() {
  // ---- 今すでに通るテスト（アプリの一番大事な部分） ----

  testWidgets('災害の名前が警報として出る', (tester) async {
    await pumpScreen(
      tester,
      const EmergencyScreen(disasterType: DisasterType.earthquake),
    );
    expect(find.text('地震の警報'), findsOneWidget);
  });

  testWidgets('津波のときは、津波に対応した避難所だけが出る', (tester) async {
    await pumpScreen(
      tester,
      const EmergencyScreen(disasterType: DisasterType.tsunami),
    );
    // 仮データでは、津波に対応しているのは避難所Aだけ
    expect(find.textContaining('テスト避難所A'), findsOneWidget);
    expect(find.textContaining('テスト避難所B'), findsNothing);
    expect(find.textContaining('テスト避難所C'), findsNothing);
  });

  testWidgets('シミュレーションを終了できる', (tester) async {
    await pumpScreen(
      tester,
      const EmergencyScreen(disasterType: DisasterType.earthquake),
    );
    expect(find.text('シミュレーションを終了'), findsOneWidget);
  });

  // ---- ゴール（デザイン v2 を作ったら skip を消す） ----

  testWidgets('「今やること」が表示される', (tester) async {
    await pumpScreen(
      tester,
      const EmergencyScreen(disasterType: DisasterType.earthquake),
    );
    expect(find.text('今やること'), findsOneWidget);
  }, skip: true);

  testWidgets('いちばん近い避難所に「ここまで案内する」ボタンがある', (tester) async {
    await pumpScreen(
      tester,
      const EmergencyScreen(disasterType: DisasterType.earthquake),
    );
    expect(find.text('ここまで案内する'), findsOneWidget);
    expect(find.text('ほかの避難所'), findsOneWidget);
  }, skip: true);

  testWidgets('「ここまで案内する」を押すとナビ画面になる', (tester) async {
    await pumpScreen(
      tester,
      const EmergencyScreen(disasterType: DisasterType.earthquake),
    );
    await tester.tap(find.text('ここまで案内する'));
    await tester.pumpAndSettle();
    expect(find.textContaining('案内を終了'), findsOneWidget);
  }, skip: true);
}
