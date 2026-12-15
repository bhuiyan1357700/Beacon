// ガイドつきの体験のテスト（先生方のご意見：本番の前に、気軽に試せるように）。

import 'package:beacon/screens/disaster_select_screen.dart';
import 'package:beacon/screens/profile_screen.dart';
import 'package:beacon/screens/startup_screen.dart';
import 'package:beacon/screens/trial_finish_screen.dart';
import 'package:beacon/services/services.dart';
import 'package:beacon/services/trial_tour.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'screens/test_helpers.dart';

void main() {
  late FakeLocationService realLocation;
  late RecordingMessageService realMessages;

  setUp(() {
    realLocation = FakeLocationService(start: const GeoPoint(35.68, 139.76));
    realMessages = RecordingMessageService();
    Services.location = realLocation;
    Services.messages = realMessages;
    TrialTour.walkSpeedup = 200;
  });
  tearDown(() {
    TrialTour.instance.reset();
    Services.useFakes();
  });

  /// 体験の道案内（自動で歩く）が着くまで進める
  Future<void> walkToArrival(WidgetTester tester) async {
    for (var i = 0; i < 200; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (find.text('避難所に\n着きました').evaluate().isNotEmpty) break;
    }
    await tester.pumpAndSettle();
  }

  testWidgets('「体験」から、警報 → 道案内 → 到着 → 無事です を説明つきで通せる', (tester) async {
    await pumpScreen(tester, const DisasterSelectScreen());
    await tester.tap(find.text('ガイドつきで体験する'));
    await tester.pumpAndSettle();

    // ① 警報：デモの場所（本当の現在地＝東京ではない）、外へは送らない
    expect(TrialTour.instance.active, isTrue);
    expect(find.text('体験 1/4'), findsOneWidget);
    expect(find.textContaining('「ここまで案内する」を押して'), findsOneWidget);
    expect(Services.location, isNot(same(realLocation)));
    expect(Services.messages, isNot(same(realMessages)));

    await tester.scrollUntilVisible(find.text('ここまで案内する'), 200);
    await tester.tap(find.text('ここまで案内する'));
    await tester.pumpAndSettle();

    // ② 道案内（自動で歩く）
    expect(find.text('体験 2/4'), findsOneWidget);
    await walkToArrival(tester);

    // ③ 到着
    expect(find.text('体験 3/4'), findsOneWidget);
    expect(find.text('体験を終える'), findsOneWidget);
    await tester.tap(find.text('家族に「無事です」を送る'));
    await tester.pumpAndSettle();

    // ④ 無事です（体験では送らない）→ 体験を終える
    expect(find.text('体験 4/4'), findsOneWidget);
    expect(find.textContaining('体験'), findsWidgets);
    await tester.tap(find.text('体験を終える'));
    await tester.pumpAndSettle();

    expect(find.byType(TrialFinishScreen), findsOneWidget);
    expect(find.text('体験\nおつかれさまでした'), findsOneWidget);
    // 元に戻っている
    expect(TrialTour.instance.active, isFalse);
    expect(Services.location, same(realLocation));
    expect(Services.messages, same(realMessages));
    expect(realMessages.sms, isEmpty);
    expect(realMessages.shared, isEmpty);

    // 「本番の準備をする」で「あなたについて」。閉じると、始めた画面（体験）に戻る
    await tester.scrollUntilVisible(find.text('本番の準備をする'), 200);
    await tester.tap(find.text('本番の準備をする'));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileScreen), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.byType(DisasterSelectScreen), findsOneWidget);
  });

  testWidgets('「やめる」で、始めた画面に戻って元に戻る', (tester) async {
    await pumpScreen(tester, const DisasterSelectScreen());
    await tester.tap(find.text('ガイドつきで体験する'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('やめる'));
    await tester.pumpAndSettle();

    expect(find.byType(DisasterSelectScreen), findsOneWidget);
    expect(TrialTour.instance.active, isFalse);
    expect(Services.location, same(realLocation));
  });

  testWidgets('「戻る」で警報の画面を閉じても、元に戻る', (tester) async {
    await pumpScreen(tester, const DisasterSelectScreen());
    await tester.tap(find.text('ガイドつきで体験する'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    expect(TrialTour.instance.active, isFalse);
    expect(Services.location, same(realLocation));
  });

  testWidgets('スタート画面から、位置情報を許可する前に体験できる', (tester) async {
    await pumpScreen(tester, const StartupScreen());
    await tester.scrollUntilVisible(find.text('まず体験してみる'), 200);
    await tester.tap(find.text('まず体験してみる'));
    await tester.pumpAndSettle();
    expect(find.text('体験 1/4'), findsOneWidget);

    await tester.tap(find.text('やめる'));
    await tester.pumpAndSettle();
    expect(find.byType(StartupScreen), findsOneWidget);
    expect(find.text('位置情報を許可しますか？'), findsOneWidget);
  });

  testWidgets('体験していないときは、説明のカードは出ない', (tester) async {
    await pumpScreen(tester, const DisasterSelectScreen());
    await tester.tap(find.text('地震'));
    await tester.pumpAndSettle();
    expect(find.textContaining('体験 1/4'), findsNothing);
    expect(find.byType(Scaffold), findsWidgets);
  });
}
