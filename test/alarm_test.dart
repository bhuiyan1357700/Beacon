// 埋もれた時のアラームのテスト（音の作り方・光の速さ・画面の動き）。

import 'dart:typed_data';

import 'package:beacon/models/disaster_type.dart';
import 'package:beacon/screens/alarm_screen.dart';
import 'package:beacon/screens/emergency_screen.dart';
import 'package:beacon/services/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'screens/test_helpers.dart';

void main() {
  group('SOS のリズム', () {
    test('・・・ － － － ・・・ の 9 回鳴って、最後に休む', () {
      final beeps = sosPattern.where((p) => p.$1).map((p) => p.$2).toList();
      expect(beeps, [200, 200, 200, 600, 600, 600, 200, 200, 200]);
      expect(sosPattern.last.$1, isFalse, reason: 'くり返す前に休む');
    });

    test('光の点滅は 1 秒に 3 回より少ない（気分が悪くなりにくい）', () {
      // いちばん短い「光る＋消える」が 1 回分
      var shortest = 1 << 30;
      for (var i = 0; i + 1 < sosPattern.length; i++) {
        if (sosPattern[i].$1) {
          final cycle = sosPattern[i].$2 + sosPattern[i + 1].$2;
          if (cycle < shortest) shortest = cycle;
        }
      }
      expect(1000 / shortest, lessThan(3));
    });

    test('振動のパターンは、待ってから SOS と同じ長さで鳴る', () {
      expect(sosVibrationPattern.first, 0);
      expect(sosVibrationPattern.skip(1), [for (final p in sosPattern) p.$2]);
    });
  });

  group('音（WAV）', () {
    test('WAV の形で、長さは SOS 1 回分', () {
      final wav = buildSosWav(sampleRate: 8000);
      final data = ByteData.sublistView(wav);
      String ascii(int at) => String.fromCharCodes(wav.sublist(at, at + 4));
      expect(ascii(0), 'RIFF');
      expect(ascii(8), 'WAVE');
      expect(ascii(36), 'data');
      expect(data.getUint16(22, Endian.little), 1, reason: 'モノラル');
      expect(data.getUint32(24, Endian.little), 8000);
      final samples = data.getUint32(40, Endian.little) ~/ 2;
      expect(samples / 8000, closeTo(sosCycle.inMilliseconds / 1000, 0.01));
    });

    test('鳴るところは大きく、休むところは無音', () {
      final wav = buildSosWav(sampleRate: 8000);
      final data = ByteData.sublistView(wav);
      int sampleAt(int ms) =>
          data.getInt16(44 + (8000 * ms ~/ 1000) * 2, Endian.little);
      var loudest = 0;
      for (var ms = 50; ms < 150; ms++) {
        loudest = sampleAt(ms).abs() > loudest ? sampleAt(ms).abs() : loudest;
      }
      expect(loudest, greaterThan(20000), reason: '最初の「・」');
      expect(sampleAt(300), 0, reason: '「・」と「・」のあいだ');
    });
  });

  group('アラームの画面', () {
    late SilentAlarmService alarm;
    setUp(() => Services.alarm = alarm = SilentAlarmService());
    tearDown(Services.useFakes);

    testWidgets('開くと鳴り、「アラームを止める」で止まって閉じる', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const AlarmScreen()),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('SOS'), findsOneWidget);
      expect(alarm.running, isTrue);

      await tester.tap(find.text('アラームを止める'));
      await tester.pumpAndSettle();
      expect(find.text('SOS'), findsNothing);
      expect(alarm.running, isFalse);
      expect(alarm.stops, 1);
    });

    testWidgets('画面が SOS のリズムで光り、「光」を押すと止まる', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: AlarmScreen()));
      Color background() =>
          tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor!;

      // 最初の「・」で光り、200ms 後に消える
      expect(background(), isNot(Colors.black));
      await tester.pump(const Duration(milliseconds: 200));
      expect(background(), Colors.black);
      await tester.pump(const Duration(milliseconds: 200));
      expect(background(), isNot(Colors.black));

      await tester.tap(find.bySemanticsLabel('画面の光を止める'));
      await tester.pump();
      expect(background(), Colors.black);
      expect(find.text('光 OFF'), findsOneWidget);
      // しばらくたっても光らない（音と振動は続く）
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 200));
        expect(background(), Colors.black);
      }
      expect(alarm.running, isTrue);
    });

    testWidgets('暗いときも、文字のコントラストが十分', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(home: const AlarmScreen(practice: true)),
      );
      await tester.pump(const Duration(milliseconds: 200)); // 消えているとき
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    });

    testWidgets('緊急モードの「埋もれた時のアラーム」から開ける', (tester) async {
      await pumpScreen(
        tester,
        const EmergencyScreen(disasterType: DisasterType.earthquake),
      );
      await tester.scrollUntilVisible(find.text('シミュレーションを終了'), 200);
      await tester.tap(find.text('埋もれた時のアラーム'));
      await tester.pumpAndSettle();
      expect(find.text('SOS'), findsOneWidget);
      expect(find.text('体験 ・ 本当に音が鳴ります'), findsOneWidget);
      expect(alarm.running, isTrue);
    });
  });
}
