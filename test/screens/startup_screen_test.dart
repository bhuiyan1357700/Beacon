// スタート画面（位置情報の許可）のテスト。デザイン：Kairi（disaster_choose）

import 'package:beacon/screens/startup_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_helpers.dart';

void main() {
  testWidgets('位置情報の許可をお願いする', (tester) async {
    await pumpScreen(tester, const StartupScreen());
    expect(find.text('位置情報を許可しますか？'), findsOneWidget);
    expect(find.text('許可する'), findsOneWidget);
    expect(find.text('許可しない'), findsOneWidget);
  });

  testWidgets('「許可する」を押すとホームになる', (tester) async {
    await pumpScreen(tester, const StartupScreen());
    await tester.tap(find.text('許可する'));
    await tester.pumpAndSettle();
    expect(find.text('今すぐ避難する'), findsOneWidget);
  });

  testWidgets('「許可しない」を押してもホームになる', (tester) async {
    await pumpScreen(tester, const StartupScreen());
    await tester.tap(find.text('許可しない'));
    await tester.pumpAndSettle();
    expect(find.text('今すぐ避難する'), findsOneWidget);
  });
}
