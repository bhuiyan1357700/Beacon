// 使いやすさ（アクセシビリティ）のテスト。子どもやお年寄りも使うので、全部の画面で確かめる。
//
// - 押せるものは 48×48 以上（Android のきまり）
// - 文字と背景のコントラストが 4.5:1 以上（大きい文字は 3:1 以上）
// - 文字をいちばん大きく（2倍）しても、画面がはみ出さない
//
// Beacon Mono：全部の画面で確かめる。

import 'package:beacon/data/sample_shelters.dart';
import 'package:beacon/models/disaster_type.dart';
import 'package:beacon/screens/alarm_screen.dart';
import 'package:beacon/screens/arrival_screen.dart';
import 'package:beacon/screens/credits_screen.dart';
import 'package:beacon/screens/disaster_select_screen.dart';
import 'package:beacon/screens/emergency_screen.dart';
import 'package:beacon/screens/home_screen.dart';
import 'package:beacon/screens/navigation_screen.dart';
import 'package:beacon/screens/send_safe_screen.dart';
import 'package:beacon/screens/map_screen.dart';
import 'package:beacon/screens/settings_screen.dart';
import 'package:beacon/screens/startup_screen.dart';
import 'package:beacon/services/shelter_finder.dart';
import 'package:beacon/mono/mono_theme.dart';
import 'package:beacon/theme/app_theme.dart' show maxTextScale;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// 全部の画面（名前と、作り方）
final _screens = <String, Widget Function()>{
  'スタート': () => const StartupScreen(),
  'ホーム': () => const HomeScreen(),
  '地図': () => const MapScreen(disasterType: DisasterType.earthquake),
  '緊急モード': () => const EmergencyScreen(disasterType: DisasterType.earthquake),
  '災害を選ぶ': () => const DisasterSelectScreen(),
  'ナビ': () => NavigationScreen(
    match: ShelterMatch(sampleShelters.first, 350),
    disasterType: DisasterType.earthquake,
  ),
  '到着': () => ArrivalScreen(shelter: sampleShelters.first),
  '設定': () => const SettingsScreen(),
  'アラーム': () => const AlarmScreen(practice: true),
  '出典・ライセンス': () => const CreditsScreen(),
  '無事ですを送る': () => SendSafeScreen(shelter: sampleShelters.first),
};

/// スマホと同じ大きさ（412×917）で、文字の大きさ [textScale] で表示する
Future<void> _pump(
  WidgetTester tester,
  Widget screen, {
  double textScale = 1,
}) async {
  tester.view.physicalSize = const Size(412 * 3, 917 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: Mono.theme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: screen,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final MapEntry(key: name, value: build) in _screens.entries) {
    group(name, () {
      testWidgets('押せるものは 48×48 以上', (tester) async {
        final handle = tester.ensureSemantics();
        await _pump(tester, build());
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        handle.dispose();
      });

      testWidgets('文字のコントラストが十分', (tester) async {
        final handle = tester.ensureSemantics();
        await _pump(tester, build());
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        handle.dispose();
      });

      testWidgets('文字を2倍にしても、はみ出さない', (tester) async {
        await _pump(tester, build(), textScale: maxTextScale);
        // はみ出すと、Flutter がエラー（RenderFlex overflowed）を出す
        expect(tester.takeException(), isNull);
      });
    });
  }
}
