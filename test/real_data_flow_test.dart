// 本物のデータ（避難所・道）を使った、アプリの流れのテスト。
//
// エミュレーターで手で確かめたことを、自動で確かめる：
// - 大阪（道のデータが無い）：全国の避難所が出て、コンパスの案内で着ける
// - 神戸（道のデータがある）：神戸市の避難所が出て、道に沿ったルートで案内する
// - 災害を選ぶ画面：いる場所から5km以内の避難所の数
//
// パソコンで：flutter test test/real_data_flow_test.dart
// エミュレーターで：flutter test integration_test/app_test.dart -d emulator-5554
//
// ※ 避難所の名前はデータ（2026年12月版・神戸市2026年4月版）のもの。データを更新して
//   いちばん近い避難所が変わったら、ここの名前も直す。

import 'package:beacon/data/shelter_repository.dart';
import 'package:beacon/models/blocked_area.dart';
import 'package:beacon/models/disaster_type.dart';
import 'package:beacon/screens/disaster_select_screen.dart';
import 'package:beacon/screens/home_screen.dart';
import 'package:beacon/screens/navigation_screen.dart';
import 'package:beacon/services/polyline.dart';
import 'package:beacon/services/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'screens/test_helpers.dart';

/// 大阪駅と、そこからいちばん近い地震の避難所（国土地理院のデータ）
const osaka = GeoPoint(34.7025, 135.4959);
const umedaGarden = GeoPoint(34.701239, 135.501432);

/// 三宮駅の近く（神戸市の道のデータがある）
const kobe = GeoPoint(34.6920, 135.1930);

/// いつも同じ方角を向いているスマートフォン
class _FixedHeading implements HeadingService {
  const _FixedHeading(this.degrees);

  final double degrees;

  @override
  Stream<double?> headings() => Stream.value(degrees);
}

void main() {
  late OfflineRouteService roads;

  setUpAll(() async {
    // アプリと同じように読み込む（全国の分は別の処理で）
    await ShelterRepository.load();
    await ShelterRepository.loadNationwide();
    roads = await OfflineRouteService.load();
  });

  late FakeLocationService location;
  late SilentSpeechService speech;

  void startAt(GeoPoint where) {
    location = FakeLocationService(start: where);
    speech = SilentSpeechService();
    Services.location = location;
    Services.routes = roads;
    Services.speech = speech;
    Services.heading = const _FixedHeading(0);
  }

  tearDown(Services.useFakes);

  /// [target] を押して、ナビ画面のルート計算（別の処理＝Isolate）が終わるまで待つ。
  ///
  /// テストの時計は止まった「にせの時間」なので、ナビ画面を始めるところから
  /// 本当の時間（runAsync）の中で動かす（最大10秒）。
  Future<void> openNavigation(WidgetTester tester, Finder target) async {
    await tester.runAsync(() async {
      await tester.tap(target);
      for (var i = 0; i < 50; i++) {
        await tester.pump();
        if (find.text('ルートを計算しています…').evaluate().isEmpty &&
            find.text('現在地を確かめています…').evaluate().isEmpty &&
            find.byType(NavigationScreen).evaluate().isNotEmpty) {
          break;
        }
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
    });
    await tester.pumpAndSettle();
  }

  test('本物のデータを読み込めている', () {
    expect(ShelterRepository.usingSampleData, isFalse);
    expect(ShelterRepository.hasNationwide, isTrue);
    expect(ShelterRepository.shelters.length, greaterThan(115000));
  });

  group('大阪（道のデータが無い）', () {
    testWidgets('ホームに全国の数と大阪の避難所が出る', (tester) async {
      startAt(osaka);
      await pumpScreen(tester, const HomeScreen());
      expect(find.textContaining('全国 115,'), findsOneWidget);
      expect(find.textContaining('梅田ガーデン'), findsOneWidget);
      // 神戸の避難所（17km 先）は出ない
      expect(find.textContaining('東灘'), findsNothing);
    });

    testWidgets('コンパスの案内で歩いて、到着画面になる', (tester) async {
      startAt(osaka);
      await pumpScreen(tester, const HomeScreen());
      await openNavigation(tester, find.textContaining('梅田ガーデン'));

      expect(find.bySemanticsLabel('コンパス'), findsOneWidget);
      expect(find.text('東の方向'), findsOneWidget);
      expect(find.textContaining('まっすぐ 5'), findsOneWidget);
      expect(find.text(gsiShelterNotice), findsOneWidget);
      expect(speech.spoken.first, contains('避難所は東の方向'));

      // ナビ画面は本当の時間で動いているので、歩くのも本当の時間で
      await tester.runAsync(() async {
        for (var t = 0.0; t <= 1.0; t += 0.1) {
          location.moveTo(osaka.lerp(umedaGarden, t));
          await tester.pump();
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
        location.moveTo(umedaGarden);
        // 「着きました」を聞いてから（2秒後に）到着画面になる
        await Future<void>.delayed(const Duration(milliseconds: 2500));
      });
      await tester.pumpAndSettle();

      expect(speech.spoken, contains(startsWith('避難所まで、あと約')));
      expect(speech.spoken.last, contains('着きました'));
      expect(find.text('避難所に\n着きました'), findsOneWidget);
      expect(find.textContaining('大阪府大阪市北区曽根崎'), findsOneWidget);
    });

    testWidgets('災害を選ぶ画面は、5km以内の数を出す', (tester) async {
      startAt(osaka);
      await pumpScreen(tester, const DisasterSelectScreen(practice: false));
      expect(find.textContaining('5km以内'), findsOneWidget);
      expect(find.text('―'), findsNothing);
      // 大阪駅から5km以内の地震の避難所は、たくさんあるが全国の数ではない
      final near = int.parse(
        (tester
                    .widget<RichText>(
                      find
                          .descendant(
                            of: find
                                .ancestor(
                                  of: find.text(
                                    DisasterType.earthquake.shortLabel,
                                  ),
                                  matching: find.byType(Row),
                                )
                                .first,
                            matching: find.byType(RichText),
                          )
                          .last,
                    )
                    .text
                as TextSpan)
            .toPlainText()
            .replaceAll('か所', ''),
      );
      expect(near, inInclusiveRange(50, 5000));
    });
  });

  group('神戸（道のデータがある）', () {
    testWidgets('神戸市のデータの避難所が出る', (tester) async {
      startAt(kobe);
      await pumpScreen(tester, const HomeScreen());
      expect(find.textContaining('東遊園地'), findsOneWidget);
    });

    testWidgets('道に沿ったルートで案内する（コンパスではない）', (tester) async {
      startAt(kobe);
      await pumpScreen(tester, const HomeScreen());
      await openNavigation(tester, find.textContaining('東遊園地'));

      expect(find.bySemanticsLabel('コンパス'), findsNothing);
      expect(find.textContaining('残り '), findsOneWidget);
      expect(find.text('m先'), findsOneWidget);
      expect(speech.spoken, isNotEmpty);
    });

    test('本物の道でも、通れない場所をさけたルートになる', () async {
      final shelter = ShelterRepository.shelters.firstWhere(
        (s) => s.name.contains('東遊園地'),
      );
      Future<RoutePlan> plan(List<BlockedArea> blocked) => roads.planRoute(
        from: demoLocation,
        to: shelter,
        disasterType: DisasterType.earthquake,
        blocked: blocked,
      );
      // 行き先まで、約100m ごとに どこがふさがっていても回り道できる
      final normal = (await plan(const [])).main;
      final line = Polyline(normal.points);
      for (var d = 30.0; d < line.lengthMeters - 60; d += 100) {
        final area = BlockedArea(line.pointAt(d), 20);
        final detour = (await plan([area])).main;
        // 線をなめらかにする分（約10m）だけは、ふちにかかってもよい
        final core = BlockedArea(area.center, 8);
        for (var i = 0; i + 1 < detour.points.length; i++) {
          expect(
            core.crosses(detour.points[i], detour.points[i + 1]),
            isFalse,
            reason: '$d m 先をふさいだとき',
          );
        }
        // ignore: avoid_print
        print(
          '${d.round()}m 先：${normal.distanceMeters.round()} → '
          '${detour.distanceMeters.round()}m',
        );
      }
    });
  });
}
