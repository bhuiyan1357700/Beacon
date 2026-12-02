// 「無事です」を送るのテスト（文の作り方・送り方・開き方）。

import 'package:beacon/data/sample_shelters.dart';
import 'package:beacon/models/disaster_type.dart';
import 'package:beacon/screens/arrival_screen.dart';
import 'package:beacon/screens/emergency_screen.dart';
import 'package:beacon/screens/send_safe_screen.dart';
import 'package:beacon/services/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'screens/test_helpers.dart';

void main() {
  group('送る文', () {
    final now = DateTime(2026, 12, 11, 9, 5);

    test('無事・いる場所・地図のリンク・時刻が入る', () {
      final text = safetyMessage(
        injured: false,
        place: '神戸生田中学校',
        location: const GeoPoint(34.6946, 135.1955),
        now: now,
      );
      expect(text, startsWith('【無事です】'));
      expect(text, contains('いる場所：神戸生田中学校'));
      expect(text, contains('https://maps.google.com/?q=34.69460,135.19550'));
      expect(text, contains('12/11 9:05'));
      expect(text, isNot(contains('体験')));
    });

    test('けが・体験・デモの位置は、そうと分かるように書く', () {
      final text = safetyMessage(
        injured: true,
        location: const GeoPoint(34.69, 135.19),
        demoLocation: true,
        practice: true,
        now: now,
      );
      expect(text, startsWith('【体験・練習です】'));
      expect(text, contains('【けがをしています】'));
      expect(text, contains('（デモの位置です）'));
      expect(text, isNot(contains('いる場所')));
    });
  });

  group('送る画面', () {
    late RecordingMessageService messages;
    setUp(() => Services.messages = messages = RecordingMessageService());
    tearDown(Services.useFakes);

    testWidgets('SMS・ほかのアプリ・171 を開ける（文はそのまま渡す）', (tester) async {
      await pumpScreen(tester, SendSafeScreen(shelter: sampleShelters.first));
      final text = tester
          .widget<TextField>(find.byType(TextField))
          .controller!
          .text;
      expect(text, contains('【無事です】'));
      expect(text, contains(sampleShelters.first.name));
      expect(text, contains('maps.google.com'), reason: '現在地のリンク');

      await tester.tap(find.text('SMS で送る'));
      await tester.pump();
      expect(messages.sms, [text]);

      await tester.tap(find.text('ほかのアプリで送る（LINE など）'));
      await tester.pump();
      expect(messages.shared, [text]);

      await tester.scrollUntilVisible(
        find.text('災害用伝言ダイヤル 171'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('災害用伝言ダイヤル 171'));
      await tester.pump();
      expect(messages.dialed, ['171']);
    });

    testWidgets('「けがをしています」を選ぶと文が変わり、直した文を送れる', (tester) async {
      await pumpScreen(tester, const SendSafeScreen());
      await tester.tap(find.text('けがをしています'));
      await tester.pump();
      final field = find.byType(TextField);
      expect(
        tester.widget<TextField>(field).controller!.text,
        contains('【けがをしています】'),
      );

      await tester.enterText(field, '足をけがしました。三宮にいます');
      await tester.tap(find.text('SMS で送る'));
      await tester.pump();
      expect(messages.sms, ['足をけがしました。三宮にいます']);
    });
  });

  group('開き方', () {
    tearDown(Services.useFakes);

    testWidgets('緊急モード（体験）から開くと、文に「体験」と入る', (tester) async {
      await pumpScreen(
        tester,
        const EmergencyScreen(disasterType: DisasterType.earthquake),
      );
      await tester.scrollUntilVisible(find.text('シミュレーションを終了'), 200);
      await tester.tap(find.text('無事ですを送る'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        startsWith('【体験・練習です】'),
      );
    });

    testWidgets('到着の画面から開くと、避難所の名前が入る', (tester) async {
      await pumpScreen(tester, ArrivalScreen(shelter: sampleShelters.first));
      await tester.tap(find.text('家族に「無事です」を送る'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        contains('いる場所：${sampleShelters.first.name}'),
      );
    });
  });
}
