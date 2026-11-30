// 緊急モード画面のテスト
//
// デザイン：Kairi（disaster_choose）。避難所は神戸市のデータ（テストでは仮データ）。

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

  // ---- Kairi のデザイン ----

  testWidgets('「今やること」が表示される', (tester) async {
    await pumpScreen(
      tester,
      const EmergencyScreen(disasterType: DisasterType.earthquake),
    );
    expect(find.text('今やること'), findsOneWidget);
  });

  testWidgets('いちばん近い避難所に「ここまで案内する」ボタンがある', (tester) async {
    await pumpScreen(
      tester,
      const EmergencyScreen(disasterType: DisasterType.earthquake),
    );
    expect(find.text('ここまで案内する'), findsOneWidget);
    expect(find.text('ほかの避難所'), findsOneWidget);
  });

  testWidgets('「ここまで案内する」を押すとナビ画面になる', (tester) async {
    await pumpScreen(
      tester,
      const EmergencyScreen(disasterType: DisasterType.earthquake),
    );
    await tester.tap(find.text('ここまで案内する'));
    await tester.pumpAndSettle();
    expect(find.textContaining('案内を終了'), findsOneWidget);
  });

  testWidgets('体験では「体験」と想定の警報が出る', (tester) async {
    await pumpScreen(
      tester,
      const EmergencyScreen(disasterType: DisasterType.earthquake),
    );
    expect(find.text('体験'), findsOneWidget);
    expect(find.text('震度6強・神戸市中央区'), findsOneWidget);
  });

  testWidgets('本番（今すぐ避難する）では想定の警報を出さない', (tester) async {
    await pumpScreen(
      tester,
      const EmergencyScreen(
        disasterType: DisasterType.earthquake,
        practice: false,
      ),
    );
    expect(find.text('体験'), findsNothing);
    expect(find.text('震度6強・神戸市中央区'), findsNothing);
    expect(find.text('シミュレーションを終了'), findsNothing);
  });
}
