// Beacon Mono の画面のテスト。前のデザインのテストと同じことを、新しい画面で確かめる。
//
// 避難所は仮データ（テスト避難所A〜C）、現在地は仮（三宮駅付近）、ルートは仮（L字）。

import 'package:beacon/data/app_settings.dart';
import 'package:beacon/data/sample_shelters.dart';
import 'package:beacon/main.dart';
import 'package:beacon/models/disaster_type.dart';
import 'package:beacon/screens/arrival_screen.dart';
import 'package:beacon/screens/disaster_select_screen.dart';
import 'package:beacon/screens/emergency_screen.dart';
import 'package:beacon/screens/home_screen.dart';
import 'package:beacon/screens/map_screen.dart';
import 'package:beacon/screens/navigation_screen.dart';
import 'package:beacon/mono/mono_widgets.dart';
import 'package:beacon/screens/settings_screen.dart';
import 'package:beacon/screens/startup_screen.dart';
import 'package:beacon/services/polyline.dart';
import 'package:beacon/services/services.dart';
import 'package:beacon/services/shelter_finder.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_helpers.dart';

void main() {
  final match = ShelterMatch(sampleShelters.first, 350);

  group('スタート', () {
    testWidgets('位置情報の許可をお願いし、押すとホームになる', (tester) async {
      await pumpScreen(tester, const StartupScreen());
      expect(find.text('位置情報を許可しますか？'), findsOneWidget);
      await tester.tap(find.text('許可する'));
      await tester.pumpAndSettle();
      expect(find.text('Beacon'), findsOneWidget);
    });

    testWidgets('「許可しない」でもホームになる', (tester) async {
      await pumpScreen(tester, const StartupScreen());
      await tester.tap(find.text('許可しない'));
      await tester.pumpAndSettle();
      expect(find.text('Beacon'), findsOneWidget);
    });
  });

  group('ホーム', () {
    testWidgets('タイトル・近い避難所・下のメニューがある', (tester) async {
      await pumpScreen(tester, const HomeScreen());
      expect(find.text('Beacon'), findsOneWidget);
      expect(find.textContaining('いちばん近い'), findsOneWidget);
      expect(find.textContaining('オフラインOK'), findsOneWidget);
      for (final label in ['ホーム', '体験', '設定']) {
        expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
        expect(find.text(label), findsWidgets, reason: '$label の文字も出す');
      }
    });

    testWidgets('災害を切り替えると、その災害の避難所だけになる', (tester) async {
      await pumpScreen(tester, const HomeScreen());
      await tester.tap(find.bySemanticsLabel('津波'));
      await tester.pumpAndSettle();
      expect(find.textContaining('津波の避難所'), findsOneWidget);
      // 仮データでは、津波に対応しているのは避難所Aだけ
      expect(find.textContaining('テスト避難所A'), findsOneWidget);
      expect(find.textContaining('テスト避難所B'), findsNothing);
    });

    testWidgets('「今すぐ避難する」で災害を選ぶ画面になる', (tester) async {
      await pumpScreen(tester, const HomeScreen());
      await tester.tap(find.text('今すぐ避難する'));
      await tester.pumpAndSettle();
      expect(find.text('災害を選ぶ'), findsOneWidget);
    });

    testWidgets('避難所を押すと道案内になる', (tester) async {
      await pumpScreen(tester, const HomeScreen());
      await tester.tap(find.textContaining('いちばん近い'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('案内を終了'), findsOneWidget);
    });
  });

  group('地図', () {
    testWidgets('いちばん近い避難所のカードと、災害の目盛りがある', (tester) async {
      await pumpScreen(
        tester,
        const MapScreen(disasterType: DisasterType.earthquake),
      );
      expect(find.text('地震の避難所'), findsOneWidget);
      expect(find.textContaining('いちばん近い'), findsOneWidget);
      await tester.tap(find.text('津波').last);
      await tester.pumpAndSettle();
      expect(find.text('津波の避難所'), findsOneWidget);
    });
  });

  group('体験（災害を選ぶ）', () {
    testWidgets('「体験モード」の札と、8つの災害が出る', (tester) async {
      await pumpScreen(tester, const DisasterSelectScreen());
      expect(find.text('体験モード ・ これは練習です'), findsOneWidget);
      for (final type in DisasterType.displayOrder) {
        await tester.scrollUntilVisible(find.text(type.shortLabel), 100);
        expect(find.text(type.shortLabel), findsOneWidget);
      }
    });

    testWidgets('津波を押すと津波の警報になる', (tester) async {
      await pumpScreen(tester, const DisasterSelectScreen());
      await tester.tap(find.text('津波'));
      await tester.pumpAndSettle();
      expect(find.text('津波の\n警報'), findsOneWidget);
    });

    testWidgets('対応する避難所が無い災害（火山）は押せない', (tester) async {
      await pumpScreen(tester, const DisasterSelectScreen());
      await tester.scrollUntilVisible(find.text('火山現象'), 100);
      await tester.tap(find.text('火山現象'));
      await tester.pumpAndSettle();
      expect(find.text('火山現象の\n警報'), findsNothing);
    });
  });

  group('緊急モード', () {
    testWidgets('警報・今やること・いちばん近い避難所・案内のボタン', (tester) async {
      await pumpScreen(
        tester,
        const EmergencyScreen(disasterType: DisasterType.earthquake),
      );
      expect(find.text('地震の\n警報'), findsOneWidget);
      expect(find.text('体験 ・ 震度6強（想定）'), findsOneWidget);
      expect(find.text('今やること'), findsOneWidget);
      expect(find.text('ここまで案内する'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('シミュレーションを終了'), 200);
      expect(find.text('シミュレーションを終了'), findsOneWidget);
      // もしものときの道具
      expect(find.text('埋もれた時のアラーム'), findsOneWidget);
      expect(find.text('無事ですを送る'), findsOneWidget);
    });

    testWidgets('本番（今すぐ避難する）では「体験」と想定の警報を出さない', (tester) async {
      await pumpScreen(
        tester,
        const EmergencyScreen(
          disasterType: DisasterType.earthquake,
          practice: false,
        ),
      );
      expect(find.text('避難してください'), findsOneWidget);
      expect(find.textContaining('想定'), findsNothing);
    });

    testWidgets('津波のときは、津波に対応した避難所だけが出る', (tester) async {
      await pumpScreen(
        tester,
        const EmergencyScreen(disasterType: DisasterType.tsunami),
      );
      expect(find.textContaining('テスト避難所A'), findsOneWidget);
      expect(find.textContaining('テスト避難所B'), findsNothing);
    });

    testWidgets('「ここまで案内する」を押すと道案内になる', (tester) async {
      await pumpScreen(
        tester,
        const EmergencyScreen(disasterType: DisasterType.earthquake),
      );
      await tester.tap(find.text('ここまで案内する'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('案内を終了'), findsOneWidget);
    });
  });

  group('道案内', () {
    testWidgets('行き先・残りの距離・最初の曲がり角', (tester) async {
      await pumpScreen(
        tester,
        NavigationScreen(match: match, disasterType: DisasterType.earthquake),
      );
      final plan = await const FakeRouteService().planRoute(
        from: demoLocation,
        to: sampleShelters.first,
        disasterType: DisasterType.earthquake,
      );
      expect(find.text(sampleShelters.first.name), findsOneWidget);
      expect(
        find.text('残り ${formatDistance(plan.main.distanceMeters)}'),
        findsOneWidget,
      );
      expect(find.text('左折'), findsOneWidget);
      expect(find.text('m先'), findsOneWidget);
    });

    testWidgets('「消音」を押すと「音を出す」に変わる', (tester) async {
      await pumpScreen(
        tester,
        NavigationScreen(match: match, disasterType: DisasterType.earthquake),
      );
      expect(find.text('音声案内 ON'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('消音'));
      await tester.pump();
      expect(find.bySemanticsLabel('音を出す'), findsOneWidget);
      expect(find.text('音声案内 OFF'), findsOneWidget);
    });

    testWidgets('設定で音声案内を OFF にしていると、はじめから消音', (tester) async {
      final speech = SilentSpeechService();
      Services.speech = speech;
      AppSettings.instance.voiceGuidance = false;
      addTearDown(Services.useFakes);
      addTearDown(AppSettings.instance.reset);

      await pumpScreen(
        tester,
        NavigationScreen(match: match, disasterType: DisasterType.earthquake),
      );
      expect(find.text('音声案内 OFF'), findsOneWidget);
      expect(speech.spoken, isEmpty);
    });

    testWidgets('地図に切り替えられる', (tester) async {
      await pumpScreen(
        tester,
        NavigationScreen(match: match, disasterType: DisasterType.earthquake),
      );
      await tester.tap(find.text('地図'));
      await tester.pumpAndSettle();
      expect(find.text(sampleShelters.first.name), findsNothing);
    });

    testWidgets('「この道は通れない」で別の道になり、取り消すと元に戻る', (tester) async {
      final speech = SilentSpeechService();
      Services.speech = speech;
      addTearDown(Services.useFakes);
      await pumpScreen(
        tester,
        NavigationScreen(match: match, disasterType: DisasterType.earthquake),
      );
      expect(find.text('左折'), findsOneWidget);
      expect(find.text('取り消す'), findsNothing);

      await tester.tap(find.text('この道は通れない'));
      await tester.pumpAndSettle();
      // 仮のルート：先に東西へ進む別ルートになるので、曲がる向きが変わる
      expect(find.text('右折'), findsOneWidget);
      expect(find.textContaining('通れない道をさけて案内しています'), findsOneWidget);
      expect(speech.spoken.last, startsWith('通れない道をさけます。'));

      await tester.tap(find.text('取り消す'));
      await tester.pumpAndSettle();
      expect(find.text('左折'), findsOneWidget);
      expect(find.text('取り消す'), findsNothing);
      expect(find.textContaining('さけて案内'), findsNothing);
    });

    testWidgets('文字が「最大」の小さな画面でも、通れない道の表示がはみ出さない', (tester) async {
      // アプリの文字の大きさは、端末の設定と合わせて2倍まで
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpScreen(
        tester,
        NavigationScreen(match: match, disasterType: DisasterType.earthquake),
      );
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pump();
      await tester.tap(find.text('この道は通れない'));
      await tester.pumpAndSettle();
      expect(find.text('取り消す'), findsOneWidget);
      expect(tester.takeException(), isNull);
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
      expect(find.text('避難所に\n着きました'), findsOneWidget);
    });
  });

  group('到着', () {
    testWidgets('「着きました」と避難所の名前、ホームに戻る', (tester) async {
      await pumpScreen(tester, ArrivalScreen(shelter: sampleShelters.first));
      expect(find.text('避難所に\n着きました'), findsOneWidget);
      expect(find.text(sampleShelters.first.name), findsOneWidget);
      await tester.tap(find.text('ホームに戻る'));
      await tester.pumpAndSettle();
      expect(find.text('Beacon'), findsOneWidget);
    });
  });

  group('設定', () {
    tearDown(AppSettings.instance.reset);

    testWidgets('文字の大きさを「最大」にできる', (tester) async {
      await pumpScreen(tester, const SettingsScreen());
      expect(find.widgetWithText(MonoTitle, '設定'), findsOneWidget);
      await tester.tap(find.text('最大'));
      await tester.pump();
      expect(AppSettings.instance.fontSize, FontSizeLevel.max);
    });

    testWidgets('フリガナ・言語・データ・体験モードの説明がある', (tester) async {
      await pumpScreen(tester, const SettingsScreen());
      expect(find.text('フリガナ'), findsOneWidget);
      expect(find.text('言語'), findsOneWidget);
      await tester.tap(find.text('フリガナ'));
      await tester.pump();
      expect(AppSettings.instance.furigana, isFalse);
      AppSettings.instance.furigana = true;

      final page = find.byType(Scrollable).first;

      await tester.scrollUntilVisible(
        find.text('道のデータがある地域'),
        200,
        scrollable: page,
      );
      expect(find.textContaining('東灘区'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('最新のデータを確認'),
        200,
        scrollable: page,
      );
      await tester.tap(find.text('最新のデータを確認'));
      await tester.pump();
      expect(find.textContaining('データの更新は使えません'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.textContaining('テレビ・ラジオ'),
        200,
        scrollable: page,
      );
      expect(find.text('体験モードについて'), findsOneWidget);
    });

    testWidgets('言語は日本語だけ選べる（ほかは準備中）', (tester) async {
      await pumpScreen(tester, const SettingsScreen());
      await tester.tap(find.text('言語'));
      await tester.pumpAndSettle();
      expect(find.text('English'), findsOneWidget);
      expect(find.text('準備中'), findsWidgets);
      await tester.tap(find.text('English'));
      await tester.pumpAndSettle();
      expect(AppSettings.instance.language, AppLanguage.japanese);
    });
  });

  testWidgets('アプリ：ホーム →「体験」→ 地震 で緊急モードになる', (tester) async {
    await tester.pumpWidget(const BeaconApp());
    await tester.pumpAndSettle();
    expect(find.text('Beacon'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('体験'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('地震'));
    await tester.pumpAndSettle();
    expect(find.text('地震の\n警報'), findsOneWidget);
  });
}
