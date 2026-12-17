import 'package:beacon/data/shelter_repository.dart';
import 'package:beacon/models/blocked_area.dart';
import 'package:beacon/models/disaster_type.dart';
import 'package:beacon/models/shelter.dart';
import 'package:beacon/screens/navigation_screen.dart';
import 'package:beacon/services/services.dart';
import 'package:beacon/services/shelter_finder.dart';
import 'package:flutter_test/flutter_test.dart';

import 'screens/test_helpers.dart';

/// 道のデータが無い地域（神戸市の外）のルート計算
class _NoRoads implements RouteService {
  @override
  Future<RoutePlan> planRoute({
    required GeoPoint from,
    required Shelter to,
    required DisasterType disasterType,
    List<BlockedArea> blocked = const [],
  }) => throw const NoRoadDataException('道のデータがありません');
}

/// いつも同じ方角を向いているスマートフォン
class _FixedHeading implements HeadingService {
  const _FixedHeading(this.degrees);

  final double degrees;

  @override
  Stream<double?> headings() => Stream.value(degrees);
}

void main() {
  // 大阪駅の近くと、そこから北へ約1km の避難所（国土地理院のデータ）
  const osaka = GeoPoint(34.7025, 135.4959);
  const north = GeoPoint(34.7115, 135.4959);
  const shelter = Shelter(
    id: 'E27000',
    name: 'テスト公園（大阪）',
    address: '大阪府大阪市北区',
    latitude: 34.7115,
    longitude: 135.4959,
    supportedTypes: {DisasterType.earthquake},
    source: ShelterSource.gsi,
  );

  group('コンパスの案内（方角と距離）', () {
    test('始めに、道のデータが無いことと、方角・距離を読み上げる', () {
      final guidance = CompassGuidance(north);
      final first = guidance.update(osaka);
      expect(first.directionName, '北');
      expect(first.distanceMeters, closeTo(1000, 10));
      expect(first.hasArrived, isFalse);
      expect(first.announcement, contains('方角と距離で案内します'));
      expect(first.announcement, contains('北の方向、約1.0km先'));
    });

    test('区切りの距離を切ったときと、着いたときだけ読み上げる', () {
      // 約900m の所から始める
      final guidance = CompassGuidance(north)..update(osaka.lerp(north, 0.1));
      // 少しだけ近づく（同じ区切りの中）→ 読まない
      expect(guidance.update(osaka.lerp(north, 0.15)).announcement, isNull);
      // 500m を切る → 読む
      final half = guidance.update(osaka.lerp(north, 0.55));
      expect(half.announcement, startsWith('避難所まで、あと約'));
      // 同じ区切りの中 → 読まない
      expect(guidance.update(osaka.lerp(north, 0.56)).announcement, isNull);
      // 着いた
      final arrived = guidance.update(north);
      expect(arrived.hasArrived, isTrue);
      expect(arrived.announcement, contains('着きました'));
      // 着いたあとは読まない
      expect(guidance.update(north).announcement, isNull);
    });
  });

  group('ナビ画面（道のデータが無い地域）', () {
    late FakeLocationService location;
    late SilentSpeechService speech;

    setUp(() {
      location = FakeLocationService(start: osaka);
      speech = SilentSpeechService();
      Services.location = location;
      Services.routes = _NoRoads();
      Services.speech = speech;
      Services.heading = const _FixedHeading(90);
    });
    tearDown(Services.useFakes);

    testWidgets('矢印・方角・まっすぐの距離と、注意を出す', (tester) async {
      await pumpScreen(
        tester,
        NavigationScreen(
          match: const ShelterMatch(shelter, 1000),
          disasterType: DisasterType.earthquake,
        ),
      );
      expect(find.bySemanticsLabel('コンパス'), findsOneWidget);
      expect(find.text('北の方向'), findsOneWidget);
      expect(find.text('まっすぐ 1.0km'), findsOneWidget);
      expect(find.textContaining('道のデータが無いため'), findsWidgets);
      expect(find.text(gsiShelterNotice), findsOneWidget);
      // スマートフォンの向きが分かっているので「北が上」は出さない
      expect(find.textContaining('北が上'), findsNothing);
      expect(speech.spoken.first, contains('方角と距離で案内します'));
    });

    testWidgets('コンパスが使えなければ「北が上」と出す', (tester) async {
      Services.heading = const NoHeadingService();
      await pumpScreen(
        tester,
        NavigationScreen(
          match: const ShelterMatch(shelter, 1000),
          disasterType: DisasterType.earthquake,
        ),
      );
      expect(find.textContaining('北が上'), findsOneWidget);
    });

    testWidgets('歩いて着くと、到着画面になる', (tester) async {
      await pumpScreen(
        tester,
        NavigationScreen(
          match: const ShelterMatch(shelter, 1000),
          disasterType: DisasterType.earthquake,
        ),
      );
      for (var t = 0.0; t <= 1; t += 0.1) {
        location.moveTo(osaka.lerp(north, t));
        await tester.pump();
      }
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(speech.spoken.last, contains('着きました'));
      expect(find.text('避難所に\n着きました'), findsOneWidget);
    });
  });
}
