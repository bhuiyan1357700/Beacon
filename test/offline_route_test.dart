// 本物のルート計算（オフライン）と、現在地（GPS／デモ）のテスト。
//
// アプリに入っている神戸市の道のデータは大きいので、ここでは小さな「碁盤の目」の道を作って確かめる。

import 'dart:io' show gzip;
import 'dart:typed_data';

import 'package:beacon/data/sample_shelters.dart';
import 'package:beacon/models/blocked_area.dart';
import 'package:beacon/models/disaster_type.dart';
import 'package:beacon/models/evacuation_route.dart';
import 'package:beacon/models/geo_point.dart';
import 'package:beacon/models/shelter.dart';
import 'package:beacon/services/app_location_service.dart';
import 'package:beacon/services/fakes/fake_location_service.dart';
import 'package:beacon/services/location_service.dart';
import 'package:beacon/services/offline_route_service.dart';
import 'package:beacon/services/road_graph.dart';
import 'package:beacon/services/route_service.dart';
import 'package:beacon/services/route_steps.dart' as steps;
import 'package:flutter_test/flutter_test.dart';

/// 三宮駅付近から始まる、[size]×[size] の碁盤の目（1マス約100m）。
/// [missing] の道（点の番号の組）は作らない。
RoadGraph grid(int size, {Set<(int, int)> missing = const {}}) {
  const lat0 = 34.6946, lng0 = 135.1955;
  const dLat = 0.0009, dLng = 0.0011; // 約100m
  int id(int r, int c) => r * size + c;
  final lat = Int32List(size * size);
  final lng = Int32List(size * size);
  final adj = List.generate(size * size, (_) => <int>[]);
  for (var r = 0; r < size; r++) {
    for (var c = 0; c < size; c++) {
      lat[id(r, c)] = ((lat0 + r * dLat) * 1e7).round();
      lng[id(r, c)] = ((lng0 + c * dLng) * 1e7).round();
      void link(int a, int b) {
        if (missing.contains((a, b)) || missing.contains((b, a))) return;
        adj[a].add(b);
        adj[b].add(a);
      }

      if (c + 1 < size) link(id(r, c), id(r, c + 1));
      if (r + 1 < size) link(id(r, c), id(r + 1, c));
    }
  }
  final offsets = Uint32List(size * size + 1);
  final targets = <int>[];
  final lengths = <int>[];
  for (var i = 0; i < size * size; i++) {
    for (final j in adj[i]) {
      targets.add(j);
      final a = GeoPoint(lat[i] / 1e7, lng[i] / 1e7);
      final b = GeoPoint(lat[j] / 1e7, lng[j] / 1e7);
      lengths.add((a.distanceTo(b) * 10).round());
    }
    offsets[i + 1] = targets.length;
  }
  return RoadGraph(
    latE7: lat,
    lngE7: lng,
    offsets: offsets,
    targets: Uint32List.fromList(targets),
    lengthsDm: Uint16List.fromList(lengths),
  );
}

Shelter shelterAt(GeoPoint p) => sampleShelters.first.copyWithLocation(p);

extension on Shelter {
  Shelter copyWithLocation(GeoPoint p) => Shelter(
    id: id,
    name: name,
    address: address,
    latitude: p.latitude,
    longitude: p.longitude,
    supportedTypes: supportedTypes,
  );
}

void main() {
  group('道のデータ', () {
    test('ファイルの形（BRG1）を読める', () {
      final g = grid(3);
      // tools/build_road_graph.py と同じ形のバイト列を作って、読み直す
      final b = BytesBuilder()
        ..add('BRG1'.codeUnits)
        ..add(_u32([g.nodeCount, g.edgeCount]))
        ..add(Int32List.fromList(g.latE7).buffer.asUint8List())
        ..add(Int32List.fromList(g.lngE7).buffer.asUint8List())
        ..add(Uint32List.fromList(g.offsets).buffer.asUint8List())
        ..add(Uint32List.fromList(g.targets).buffer.asUint8List())
        ..add(Uint16List.fromList(g.lengthsDm).buffer.asUint8List());
      final read = RoadGraph.fromGzip(gzip.encode(b.toBytes()));
      expect(read.nodeCount, 9);
      expect(read.edgeCount, g.edgeCount);
      expect(read.pointOf(4), g.pointOf(4));
    });

    test('いちばん近い点を探す（遠すぎれば見つからない）', () {
      final g = grid(4);
      final near = GeoPoint(g.latOf(5) + 0.0001, g.lngOf(5) - 0.0001);
      expect(g.nearestNode(near), 5);
      expect(g.nearestNode(const GeoPoint(35.5, 136.0)), isNull);
    });

    test('碁盤の目の最短ルートは、たて＋よこの長さ', () {
      final g = grid(5);
      final path = shortestPath(g, 0, 24)!;
      expect(path.first, 0);
      expect(path.last, 24);
      // 4マス上・4マス右 → 8本の道
      expect(path, hasLength(9));
    });

    test('道が途切れていたら、つながっている道で回り道する', () {
      // 0─1─2 の 0─1 を切ると、0 から 2 へは上を回る
      final g = grid(3, missing: {(0, 1)});
      final path = shortestPath(g, 0, 2)!;
      expect(path.first, 0);
      expect(path.last, 2);
      // 切れた 0─1 は通らず、ある道だけを通る
      expect(path[1], isNot(1));
      for (var i = 0; i + 1 < path.length; i++) {
        expect(edgeBetween(g, path[i], path[i + 1]), isNot(-1));
      }
    });
  });

  group('ルート計算（OfflineRouteService）', () {
    test('道に沿ったルートで、出発・曲がり角・到着の案内がある', () async {
      final g = grid(5);
      final service = OfflineRouteService(g);
      final from = g.pointOf(0);
      final to = shelterAt(g.pointOf(24));
      final plan = await service.planRoute(
        from: from,
        to: to,
        disasterType: DisasterType.earthquake,
      );
      final route = plan.main;
      expect(route.points.first, from);
      expect(route.points.last, to.location);
      expect(route.steps.first.maneuver, Maneuver.depart);
      expect(route.steps.last.maneuver, Maneuver.arrive);
      // 碁盤の目なので、まっすぐ行くより長く、たて＋よこ（約800m）くらい
      expect(route.distanceMeters, greaterThan(from.distanceTo(to.location)));
      expect(route.distanceMeters, closeTo(800, 30));
      // 仮のルートの注意書きは出ない
      expect(route.warnings, isNot(contains(contains('仮のルート'))));
    });

    test('碁盤の目なら、別ルートも出る', () async {
      final g = grid(5);
      final plan = await OfflineRouteService(g).planRoute(
        from: g.pointOf(0),
        to: shelterAt(g.pointOf(24)),
        disasterType: DisasterType.earthquake,
      );
      expect(plan.alternatives, hasLength(1));
    });

    test('通れない場所があれば、そこを通らないルートになる', () async {
      final g = grid(5);
      // 1本道を まっすぐ東へ（点0→4）。はじめの区間のまん中が通れない
      final from = g.pointOf(0);
      final to = shelterAt(g.pointOf(4));
      final area = BlockedArea(from.lerp(g.pointOf(1), 0.4), 20);
      Future<RoutePlan> plan(List<BlockedArea> blocked) =>
          OfflineRouteService(g).planRoute(
            from: from,
            to: to,
            disasterType: DisasterType.earthquake,
            blocked: blocked,
          );
      bool crosses(EvacuationRoute r) => [
        for (var i = 0; i + 1 < r.points.length; i++)
          area.crosses(r.points[i], r.points[i + 1]),
      ].contains(true);

      final normal = await plan(const []);
      expect(crosses(normal.main), isTrue);
      final detour = await plan([area]);
      expect(crosses(detour.main), isFalse);
      for (final alt in detour.alternatives) {
        expect(crosses(alt), isFalse);
      }
      // 1つ上の道へ回るので、約200m 長い
      expect(
        detour.main.distanceMeters - normal.main.distanceMeters,
        closeTo(200, 20),
      );
    });

    test('いちばん近い点が通れない場所の向こう側なら、手前の点から始める', () async {
      final g = grid(5);
      // 点0と1の間、1に近い所にいて、すぐ先（1の手前）が通れない
      final from = g.pointOf(0).lerp(g.pointOf(1), 0.6);
      final area = BlockedArea(g.pointOf(0).lerp(g.pointOf(1), 0.85), 10);
      final plan = await OfflineRouteService(g).planRoute(
        from: from,
        to: shelterAt(g.pointOf(4)),
        disasterType: DisasterType.earthquake,
        blocked: [area],
      );
      for (var i = 0; i + 1 < plan.main.points.length; i++) {
        expect(
          area.crosses(plan.main.points[i], plan.main.points[i + 1]),
          isFalse,
        );
      }
    });

    test('通れる道が無ければ RouteNotFoundException（データが無いとは言わない）', () async {
      final g = grid(3);
      await expectLater(
        OfflineRouteService(g).planRoute(
          from: g.pointOf(0),
          to: shelterAt(g.pointOf(8)),
          disasterType: DisasterType.earthquake,
          // 出発地から出る道を、両方ふさぐ
          blocked: [
            BlockedArea(g.pointOf(0).lerp(g.pointOf(1), 0.5), 20),
            BlockedArea(g.pointOf(0).lerp(g.pointOf(3), 0.5), 20),
          ],
        ),
        throwsA(
          allOf(
            isA<RouteNotFoundException>(),
            isNot(isA<NoRoadDataException>()),
          ),
        ),
      );
    });

    test('道から遠い場所では「道のデータが無い」（ナビはコンパスの案内になる）', () async {
      final g = grid(3);
      expect(
        () => OfflineRouteService(g).planRoute(
          from: const GeoPoint(35.5, 136.0),
          to: shelterAt(g.pointOf(8)),
          disasterType: DisasterType.earthquake,
        ),
        throwsA(isA<NoRoadDataException>()),
      );
    });
  });

  group('線をなめらかにする', () {
    test('ほぼまっすぐの点は消え、曲がり角は残る', () {
      const a = GeoPoint(34.6946, 135.1955);
      final points = [
        a,
        const GeoPoint(34.69505, 135.19551), // ほぼまっすぐ（1m ずれ）
        const GeoPoint(34.6955, 135.1955), // 曲がり角
        const GeoPoint(34.6955, 135.1966),
      ];
      final simple = simplifyLine(points, 6);
      expect(simple, [points[0], points[2], points[3]]);
    });
  });

  group('細かい曲がりを消す', () {
    test('道を渡るだけの小さなジグザグ（15m 未満）は消える', () {
      const a = GeoPoint(34.6946, 135.1955);
      const b = GeoPoint(34.6964, 135.1955); // 北へ 200m
      const c = GeoPoint(34.6964, 135.19558); // 東へ 7m（横断歩道）
      const d = GeoPoint(34.6982, 135.19558); // また北へ 200m
      final cleaned = dropShortSegments([a, b, c, d], 15);
      expect(cleaned, hasLength(3));
      expect(cleaned.first, a);
      expect(cleaned.last, d);
    });

    test('到着の直前の「引き返します」は案内しない', () {
      const a = GeoPoint(34.6946, 135.1955);
      const b = GeoPoint(34.6964, 135.1955); // 北へ 200m
      const c = GeoPoint(34.6962, 135.1955); // 引き返して 20m で到着
      final route = dropFinalApproachTurns(buildRouteForTest([a, b, c]));
      expect(route.steps.map((s) => s.maneuver), [
        Maneuver.depart,
        Maneuver.arrive,
      ]);
      expect(route.steps.first.distanceMeters, closeTo(220, 5));
      expect(route.points, [a, b, c], reason: '地図の線はそのまま');
    });
  });

  group('現在地（GPS／デモ）', () {
    test('神戸市の中なら、本物の GPS を使う', () async {
      final gps = FakeLocationService(start: const GeoPoint(34.69, 135.18));
      final location = AppLocationService(gps: gps);
      final here = await location.currentPosition();
      expect(here, const GeoPoint(34.69, 135.18));
      expect(location.usingDemo, isFalse);
      expect(location.demo, isNull);
    });

    test('神戸市の外でも日本の中なら、本物の GPS を使う（例：東京駅）', () async {
      final gps = FakeLocationService(start: const GeoPoint(35.68, 139.76));
      final location = AppLocationService(gps: gps);
      final here = await location.currentPosition();
      expect(here, const GeoPoint(35.68, 139.76));
      expect(location.usingDemo, isFalse);
    });

    test('日本の外なら、デモ（三宮駅付近）にする', () async {
      final gps = FakeLocationService(start: const GeoPoint(51.50, -0.12));
      final location = AppLocationService(gps: gps);
      final here = await location.currentPosition();
      expect(here, demoLocation);
      expect(location.usingDemo, isTrue);
      expect(location.demoReason, contains('日本の外'));
      expect(location.demo, isNotNull);
    });

    test('GPS が使えないときも、デモにする', () async {
      final location = AppLocationService(gps: _BrokenGps());
      final here = await location.currentPosition();
      expect(here, demoLocation);
      expect(location.demoReason, contains('現在地が分からない'));
    });

    test('デモモードを ON にすると、いつもデモ', () async {
      final gps = FakeLocationService(start: const GeoPoint(34.69, 135.18));
      final location = AppLocationService(gps: gps, forceDemo: true);
      expect(await location.currentPosition(), demoLocation);
      expect(location.usingDemo, isTrue);
      location.forceDemo = false;
      expect(await location.currentPosition(), const GeoPoint(34.69, 135.18));
    });
  });
}

EvacuationRoute buildRouteForTest(List<GeoPoint> points) =>
    steps.buildRoute(points);

List<int> _u32(List<int> values) =>
    Uint32List.fromList(values).buffer.asUint8List();

class _BrokenGps implements LocationService {
  @override
  Future<LocationPermissionStatus> requestPermission() async =>
      LocationPermissionStatus.denied;

  @override
  Future<GeoPoint> currentPosition() async =>
      throw const LocationUnavailableException(LocationPermissionStatus.denied);

  @override
  Stream<GeoPoint> watchPosition() => const Stream.empty();
}
