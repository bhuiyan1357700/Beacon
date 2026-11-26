// 災害を選ぶ・到着・設定 画面のテスト（Figma v2）

import 'package:beacon/data/app_settings.dart';
import 'package:beacon/data/sample_shelters.dart';
import 'package:beacon/screens/arrival_screen.dart';
import 'package:beacon/screens/disaster_select_screen.dart';
import 'package:beacon/screens/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_helpers.dart';

void main() {
  group('災害を選ぶ', () {
    testWidgets('8つの災害が、まずやること・避難所の数と一緒に並ぶ', (tester) async {
      await pumpScreen(tester, const DisasterSelectScreen());
      for (final label in [
        '地震',
        '津波',
        '洪水',
        '土砂災害',
        '高潮',
        '火事',
        '内水氾濫',
        '火山現象',
      ]) {
        await tester.scrollUntilVisible(find.text(label), 100);
        expect(find.text(label), findsOneWidget, reason: label);
      }
      await tester.scrollUntilVisible(find.text('すぐに高い場所へ。戻らない'), -100);
      // 仮データでは、津波に対応しているのは避難所Aの1か所
      expect(find.text('1か所'), findsWidgets);
    });

    testWidgets('体験モードでは「体験モード」の帯を出す', (tester) async {
      await pumpScreen(tester, const DisasterSelectScreen());
      expect(find.text('体験モード'), findsOneWidget);
      expect(find.text('これは練習です。実際の警報ではありません。'), findsOneWidget);
    });

    testWidgets('「今すぐ避難する」から開いたときは出さない', (tester) async {
      await pumpScreen(tester, const DisasterSelectScreen(practice: false));
      expect(find.text('体験モード'), findsNothing);
    });

    testWidgets('津波を押すと津波の緊急モードになる', (tester) async {
      await pumpScreen(tester, const DisasterSelectScreen());
      await tester.tap(find.text('津波'));
      await tester.pumpAndSettle();
      expect(find.text('津波の警報'), findsOneWidget);
    });

    testWidgets('対応する避難所が無い災害（火山）は押せない', (tester) async {
      await pumpScreen(tester, const DisasterSelectScreen());
      await tester.scrollUntilVisible(find.text('火山現象'), 100);
      expect(find.text('神戸市には指定された避難場所がありません'), findsOneWidget);
      await tester.tap(find.text('火山現象'));
      await tester.pumpAndSettle();
      expect(find.text('火山現象の警報'), findsNothing);
    });
  });

  group('到着', () {
    final shelter = sampleShelters.first;

    testWidgets('「避難所に着きました」と避難所の名前が出る', (tester) async {
      await pumpScreen(tester, ArrivalScreen(shelter: shelter));
      expect(find.text('避難所に着きました'), findsOneWidget);
      expect(find.text(shelter.name), findsOneWidget);
      expect(find.textContaining('地震・津波・洪水・高潮・火事に対応'), findsOneWidget);
    });

    testWidgets('「ホームに戻る」を押すとホームに戻る', (tester) async {
      await pumpScreen(tester, ArrivalScreen(shelter: shelter));
      await tester.tap(find.text('ホームに戻る'));
      await tester.pumpAndSettle();
      expect(find.text('Beacon'), findsOneWidget);
      expect(find.text('今すぐ避難する'), findsOneWidget);
    });
  });

  group('設定', () {
    tearDown(AppSettings.instance.reset);

    testWidgets('4つのグループがある', (tester) async {
      await pumpScreen(tester, const SettingsScreen());
      for (final title in ['表示', '言語', '避難所・地図データ']) {
        expect(find.text(title), findsWidgets, reason: title);
      }
      await tester.scrollUntilVisible(find.text('体験モードについて'), 200);
      expect(find.text('体験モードについて'), findsOneWidget);
    });

    testWidgets('フリガナを切り替えられる', (tester) async {
      await pumpScreen(tester, const SettingsScreen());
      expect(AppSettings.instance.furigana, isTrue);
      await tester.tap(find.byType(Switch));
      await tester.pump();
      expect(AppSettings.instance.furigana, isFalse);
    });

    testWidgets('文字の大きさを「最大」にできる', (tester) async {
      await pumpScreen(tester, const SettingsScreen());
      await tester.tap(find.text('最大'));
      await tester.pump();
      expect(AppSettings.instance.fontSize, FontSizeLevel.max);
    });

    testWidgets('準備中の言語は選べない', (tester) async {
      await pumpScreen(tester, const SettingsScreen());
      await tester.tap(find.widgetWithText(ListTile, '言語'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('English'));
      await tester.pumpAndSettle();
      expect(AppSettings.instance.language, AppLanguage.japanese);
    });
  });
}
