// エリアパック（市区町村ごとの道のデータ）のテスト。
//
// 本物の GitHub Releases の代わりに、にせのサーバー（MockClient）と、
// 小さなマス目の道（BRG1 の形）を使う。

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:beacon/models/blocked_area.dart';
import 'package:beacon/models/disaster_type.dart';
import 'package:beacon/models/shelter.dart';
import 'package:beacon/screens/navigation_screen.dart';
import 'package:beacon/services/area_packs.dart';
import 'package:beacon/services/area_route_service.dart';
import 'package:beacon/services/services.dart';
import 'package:beacon/services/shelter_finder.dart';
import 'package:beacon/widgets/area_pack_offer.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'screens/test_helpers.dart';

/// 大阪駅の近くに、[n]×[n] のマス目の道（1マス約100m）を作る（BRG1・gzip）
List<int> gridPack({int n = 8}) {
  const lat0 = 34.70, lng0 = 135.49, step = 0.0009;
  final lat = <int>[], lng = <int>[], offsets = <int>[0], targets = <int>[];
  final lengths = <int>[];
  for (var r = 0; r < n; r++) {
    for (var c = 0; c < n; c++) {
      lat.add(((lat0 + r * step) * 1e7).round());
      lng.add(((lng0 + c * step) * 1e7).round());
      for (final (dr, dc) in const [(-1, 0), (1, 0), (0, -1), (0, 1)]) {
        final rr = r + dr, cc = c + dc;
        if (rr < 0 || cc < 0 || rr >= n || cc >= n) continue;
        targets.add(rr * n + cc);
        lengths.add(1000); // 100m（10cm 単位）
      }
      offsets.add(targets.length);
    }
  }
  final b = BytesBuilder()
    ..add(ascii.encode('BRG1'))
    ..add(_u32([lat.length, targets.length]))
    ..add(Int32List.fromList(lat).buffer.asUint8List())
    ..add(Int32List.fromList(lng).buffer.asUint8List())
    ..add(_u32(offsets))
    ..add(_u32(targets))
    ..add(Uint16List.fromList(lengths).buffer.asUint8List());
  return gzip.encode(b.takeBytes());
}

List<int> _u32(List<int> v) => Uint32List.fromList(v).buffer.asUint8List();

const _start = GeoPoint(34.7001, 135.4901);
const _shelterAt = GeoPoint(34.7054, 135.4954); // マス目の反対の角あたり
const _shelter = Shelter(
  id: 'E27100',
  name: 'テスト公園（大阪）',
  address: '大阪府大阪市北区',
  latitude: 34.7054,
  longitude: 135.4954,
  supportedTypes: {DisasterType.earthquake},
  source: ShelterSource.gsi,
);

/// 神戸市の外（道のデータが無い）
class _NoRoads implements RouteService {
  @override
  Future<RoutePlan> planRoute({
    required GeoPoint from,
    required Shelter to,
    required DisasterType disasterType,
    List<BlockedArea> blocked = const [],
  }) => throw const NoRoadDataException('神戸市の外');
}

void main() {
  late Directory dir;
  late List<int> pack;
  late List<String> requested;

  Map<String, Object?> index({String generated = '2026-12-15', String? sha}) =>
      {
        'format': 1,
        'packs': {
          '27100': {
            'name': '大阪府大阪市',
            'bbox': [34.69, 135.48, 34.72, 135.51],
            'url': 'https://example.test/roads-27/27100.bin.gz',
            'bytes': pack.length,
            'sha256': sha ?? sha256.convert(pack).toString(),
            'nodes': 64,
            'generated': generated,
          },
          // 大阪市をふくむ大きな範囲（小さい方が選ばれるか）
          '27000': {
            'name': '大阪府どこか',
            'bbox': [34.0, 135.0, 35.0, 136.0],
            'url': 'https://example.test/roads-27/27000.bin.gz',
            'bytes': 1,
            'sha256': '',
            'nodes': 1,
            'generated': generated,
          },
        },
      };

  AreaPacks packsWith(Map<String, Object?> idx, {int status = 200}) {
    final client = MockClient((req) async {
      requested.add(req.url.pathSegments.last);
      if (status != 200) return http.Response('', status);
      return req.url.path.endsWith('roads-index.json')
          ? http.Response.bytes(utf8.encode(jsonEncode(idx)), 200)
          : http.Response.bytes(pack, 200);
    });
    return AreaPacks(
      directory: dir,
      client: client,
      indexUrl: 'https://example.test/roads/roads-index.json',
    );
  }

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('beacon_roads_');
    pack = gridPack();
    requested = [];
  });
  tearDown(() async {
    AreaPacks.instance = null;
    Services.useFakes();
    await dir.delete(recursive: true);
  });

  group('一覧とダウンロード', () {
    test('一覧を取り、その場所をふくむいちばん小さいパックを選ぶ', () async {
      final packs = packsWith(index());
      expect(await packs.refreshIndex(), isTrue);
      expect(packs.availableFor(_start)?.code, '27100');
      expect(packs.availableFor(_start)?.shortName, '大阪市');
      expect(packs.availableFor(const GeoPoint(43.06, 141.35)), isNull); // 札幌
      expect(packs.installedFor(_start), isNull);
    });

    test('ダウンロードして確かめてから入れる。次に開いたときも入っている', () async {
      final packs = packsWith(index());
      await packs.refreshIndex();
      await packs.download(packs.available['27100']!);
      expect(packs.installedFor(_start)?.code, '27100');
      expect(packs.installedBytes, pack.length);

      final reopened = packsWith(index());
      await reopened.init();
      expect(reopened.installed.keys, ['27100']);
      expect(reopened.available.keys, contains('27100'));
    });

    test('SHA-256 が合わなければ入れない', () async {
      final packs = packsWith(index(sha: 'x' * 64));
      await packs.refreshIndex();
      await expectLater(
        packs.download(packs.available['27100']!),
        throwsA(isA<FormatException>()),
      );
      expect(packs.installed, isEmpty);
      expect(File('${dir.path}/27100.bin.gz').existsSync(), isFalse);
    });

    test('新しいものが出たら「更新」できる。消せる', () async {
      final packs = packsWith(index());
      await packs.refreshIndex();
      await packs.download(packs.available['27100']!);
      expect(packs.hasUpdate('27100'), isFalse);

      final newer = packsWith(index(generated: '2027-01-01'));
      await newer.init();
      await newer.refreshIndex(force: true);
      expect(newer.hasUpdate('27100'), isTrue);

      await newer.remove('27100');
      expect(newer.installed, isEmpty);
      expect(File('${dir.path}/27100.bin.gz').existsSync(), isFalse);
    });

    test('一覧は1日1回まで取りに行く。取れなくても、覚えている一覧で動く', () async {
      final packs = packsWith(index());
      await packs.refreshIndex();
      await packs.refreshIndex();
      expect(requested, ['roads-index.json']);

      final offline = packsWith(index(), status: 503);
      await offline.init();
      expect(await offline.refreshIndex(force: true), isFalse);
      expect(offline.available.keys, contains('27100'));
    });
  });

  group('ルート', () {
    test('神戸市の外でも、入れたパックの道に沿ってルートを作る', () async {
      final packs = packsWith(index());
      await packs.refreshIndex();
      final routes = AreaRouteService(builtIn: _NoRoads(), packs: packs);

      // 入れる前は、道のデータが無い（コンパスの案内）
      await expectLater(
        routes.planRoute(
          from: _start,
          to: _shelter,
          disasterType: DisasterType.earthquake,
        ),
        throwsA(isA<NoRoadDataException>()),
      );

      await packs.download(packs.available['27100']!);
      final plan = await routes.planRoute(
        from: _start,
        to: _shelter,
        disasterType: DisasterType.earthquake,
      );
      // マス目を歩くので、まっすぐより長い（縦横に約600m＋約600m）
      expect(
        plan.main.distanceMeters,
        greaterThan(_start.distanceTo(_shelterAt)),
      );
      expect(plan.main.distanceMeters, lessThan(1500));
    });

    test('パックの外なら、道のデータが無い（コンパスの案内）', () async {
      final packs = packsWith(index());
      await packs.refreshIndex();
      await packs.download(packs.available['27100']!);
      final routes = AreaRouteService(builtIn: _NoRoads(), packs: packs);
      await expectLater(
        routes.planRoute(
          from: const GeoPoint(43.06, 141.35),
          to: _shelter,
          disasterType: DisasterType.earthquake,
        ),
        throwsA(isA<NoRoadDataException>()),
      );
    });
  });

  testWidgets('コンパスの案内の画面で「入れる」と、道に沿った案内に切り替わる', (tester) async {
    late AreaPacks packs;
    await tester.runAsync(() async {
      packs = AreaPacks.instance = packsWith(index());
      await packs.refreshIndex();
    });
    Services.location = FakeLocationService(start: _start);
    Services.routes = AreaRouteService(builtIn: _NoRoads(), packs: packs);

    await tester.runAsync(() async {
      await pumpScreen(
        tester,
        const NavigationScreen(
          match: ShelterMatch(_shelter, 700),
          disasterType: DisasterType.earthquake,
        ),
      );
    });
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('コンパス'), findsOneWidget);
    expect(find.byType(AreaPackOffer), findsOneWidget);
    expect(find.text('大阪市の道のデータ'), findsOneWidget);

    // 「入れる」→ ダウンロード → 道に沿ったルートで案内し直す（本当の時間で待つ）
    await tester.scrollUntilVisible(find.textContaining('入れる'), 200);
    await tester.runAsync(() async {
      await tester.tap(find.textContaining('入れる'));
      for (var i = 0; i < 50; i++) {
        await tester.pump();
        if (find.textContaining('残り ').evaluate().isNotEmpty) break;
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    });
    await tester.pumpAndSettle();
    expect(packs.installed.keys, ['27100']);
    expect(find.bySemanticsLabel('コンパス'), findsNothing);
    expect(find.textContaining('残り '), findsOneWidget);
  });
}
