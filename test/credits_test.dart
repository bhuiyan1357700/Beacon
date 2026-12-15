// 出典・ライセンスの画面のテスト。

import 'package:beacon/screens/credits_screen.dart';
import 'package:beacon/screens/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'screens/test_helpers.dart';

void main() {
  testWidgets('設定から開けて、データの出典と注意がある', (tester) async {
    await pumpScreen(tester, const SettingsScreen());
    await tester.scrollUntilVisible(
      find.text('出典・ライセンス'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    // いちばん下は下のメニューに重なるので、もう少し上げてから押す
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
    await tester.pumpAndSettle();
    await tester.tap(find.text('出典・ライセンス'));
    await tester.pumpAndSettle();
    expect(find.byType(CreditsScreen), findsOneWidget);

    expect(find.textContaining('国土地理院「指定緊急避難場所データ」'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('出典：国土地理院'), 200);
    expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
    expect(find.text('出典：国土地理院'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('SIL Open Font License'),
      200,
    );
    expect(find.textContaining('SIL Open Font License'), findsOneWidget);
    await tester.scrollUntilVisible(find.textContaining('目安です'), 200);
    expect(find.textContaining('目安です'), findsOneWidget);
  });

  testWidgets('「使っているソフトのライセンス」を開ける', (tester) async {
    await pumpScreen(tester, const CreditsScreen());
    await tester.scrollUntilVisible(find.text('使っているソフトのライセンス'), 200);
    await tester.tap(find.text('使っているソフトのライセンス'));
    await tester.pumpAndSettle();
    expect(find.byType(LicensePage), findsOneWidget);
  });
}
