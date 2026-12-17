import 'dart:async';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import '../models/blocked_area.dart';
import '../models/disaster_type.dart';
import '../models/evacuation_route.dart';
import '../models/geo_point.dart';
import '../models/shelter.dart';
import 'road_graph.dart';
import 'route_service.dart';
import 'route_steps.dart';

/// 本物のルート計算（オフライン）。
///
/// アプリに入っている神戸市の歩ける道（OpenStreetMap）の上で、いちばん短い歩くルートを探す。
/// 電波が無くても動く。
///
/// - 出発地と避難所を、いちばん近い道に合わせる（離れすぎていたら見つからない扱い）
/// - 探すのは別の処理（Isolate）で行い、画面が止まらないようにする
/// - 道の細かい曲がりで「曲がります」と言わないよう、線を少しなめらかにしてから案内を作る
/// - 通れない場所（使う人が知らせた所）にかかる道は、無いものとして探す
/// - 別ルート：おすすめのルートの道を遠回りに見せて、もう一度探す（ちがう道になったときだけ出す）
///
/// ※ 今は災害の種類で道を変えていない（例：津波なら海側を避ける、は今後）。
class OfflineRouteService implements RouteService {
  OfflineRouteService(this.graph);

  final RoadGraph graph;

  /// 道のデータ（アプリの中のファイル）
  static const assetPath = 'assets/data/kobe_roads.bin.gz';

  /// アプリの中から道のデータを読む（数百ミリ秒かかる）
  static Future<OfflineRouteService> load([AssetBundle? bundle]) async {
    final data = await (bundle ?? rootBundle).load(assetPath);
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    return fromGzipBytes(bytes);
  }

  /// 道のデータ（gzip で圧縮した BRG1）から作る。ダウンロードしたエリアパックにも使う
  static Future<OfflineRouteService> fromGzipBytes(Uint8List bytes) async =>
      OfflineRouteService(await _background(() => RoadGraph.fromGzip(bytes)));

  /// 出発地・避難所から道までの、いちばん遠くてよい距離
  static const maxSnapMeters = 500.0;

  /// 線をなめらかにするときの許し（メートル）
  static const simplifyMeters = 10.0;

  /// これより短い区間は、案内の線から消す（メートル）。
  /// OpenStreetMap では歩道や横断歩道が別の短い道として描かれていて、
  /// 道を渡るだけで「右・左」と細かく曲がることになるため。
  static const minSegmentMeters = 15.0;

  @override
  Future<RoutePlan> planRoute({
    required GeoPoint from,
    required Shelter to,
    required DisasterType disasterType,
    List<BlockedArea> blocked = const [],
  }) async {
    final end = to.location;
    if (from.distanceTo(end) < 1) {
      throw const RouteNotFoundException('出発地と避難所が同じ場所です');
    }
    if (graph.nearestNode(from, maxMeters: maxSnapMeters) == null) {
      throw const NoRoadDataException('近くに道のデータがありません（道のデータは神戸市だけです）');
    }
    if (graph.nearestNode(end, maxMeters: maxSnapMeters) == null) {
      throw const NoRoadDataException('避難所の近くに道のデータがありません');
    }

    final start = _startNode(from, blocked);
    final goal = graph.nearestNode(
      end,
      maxMeters: maxSnapMeters,
      where: (n) => !blocked.any((b) => b.contains(n)),
    );
    if (start == null || goal == null) {
      throw const RouteNotFoundException('通れる道が見つかりません');
    }

    // 探すのは別の処理で（画面が止まらないように）。道の数字の並びだけを渡す
    final arrays = _Arrays.of(graph);
    final (main, alternative) = await _background(
      () => _search(arrays, start, goal, blocked),
    );
    if (main == null) {
      throw RouteNotFoundException(
        blocked.isEmpty ? '避難所までつながる道が見つかりません' : '通れる道が見つかりません',
      );
    }

    final warnings = <String>[
      if (from.distanceTo(graph.pointOf(start)) > 50) '最初は近くの道まで歩いてください',
    ];
    EvacuationRoute toRoute(List<int> nodes) => dropFinalApproachTurns(
      buildRoute(
        _cleanLine([
          from,
          ...trimEnds([for (final n in nodes) graph.pointOf(n)], from, end),
          end,
        ]),
        warnings: warnings,
      ),
    );

    final mainRoute = toRoute(main);
    final alternatives = <EvacuationRoute>[
      if (alternative != null) toRoute(alternative),
    ];
    return RoutePlan(shelter: to, main: mainRoute, alternatives: alternatives);
  }

  /// 出発する道の点。通れない場所の中や、その向こう側の点からは始めない
  int? _startNode(GeoPoint from, List<BlockedArea> blocked) {
    // 今いる所をふくむ範囲は、そこから出るしかないので「向こう側」の判定には使わない
    final around = blocked.where((b) => !b.contains(from)).toList();
    return graph.nearestNode(
      from,
      maxMeters: maxSnapMeters,
      where: (n) =>
          !blocked.any((b) => b.contains(n)) &&
          !around.any((b) => b.crosses(from, n)),
    );
  }

  /// 重なった点を消し、細かい曲がりをならす
  static List<GeoPoint> _cleanLine(List<GeoPoint> points) {
    final unique = <GeoPoint>[];
    for (final p in points) {
      if (unique.isEmpty || unique.last.distanceTo(p) >= 1) unique.add(p);
    }
    if (unique.length < 2) return [points.first, points.last];
    return dropShortSegments(
      simplifyLine(unique, simplifyMeters),
      minSegmentMeters,
    );
  }
}

/// 道の線の両はしを、[from]・[to] にいちばん近い「道の上の場所」で切る。
///
/// ルートは交差点（点）から交差点までで探すので、いちばん近い交差点がうしろにあると、
/// いったん戻ってから「引き返します」と言ってしまう。道のとちゅうから始めれば、戻らずにすむ。
List<GeoPoint> trimEnds(List<GeoPoint> road, GeoPoint from, GeoPoint to) {
  final head = _trimStart(road, from);
  return _trimStart(head.reversed.toList(), to).reversed.toList();
}

/// はじめの [withinMeters] のうち、[p] にいちばん近い場所より前を切る
List<GeoPoint> _trimStart(
  List<GeoPoint> road,
  GeoPoint p, {
  double withinMeters = 200,
}) {
  if (road.length < 2) return road;
  final metersPerLat = 6371000.0 * math.pi / 180;
  final metersPerLng = metersPerLat * math.cos(p.latitude * math.pi / 180);
  var best = p.distanceTo(road.first);
  var bestPoint = road.first;
  var bestSegment = 0;
  var walked = 0.0;
  for (var i = 0; i + 1 < road.length && walked < withinMeters; i++) {
    final a = road[i], b = road[i + 1];
    final dx = (b.longitude - a.longitude) * metersPerLng;
    final dy = (b.latitude - a.latitude) * metersPerLat;
    final len2 = dx * dx + dy * dy;
    if (len2 == 0) continue;
    final px = (p.longitude - a.longitude) * metersPerLng;
    final py = (p.latitude - a.latitude) * metersPerLat;
    final t = ((px * dx + py * dy) / len2).clamp(0.0, 1.0);
    final q = GeoPoint(
      a.latitude + (b.latitude - a.latitude) * t,
      a.longitude + (b.longitude - a.longitude) * t,
    );
    final d = p.distanceTo(q);
    if (d < best) {
      best = d;
      bestPoint = q;
      bestSegment = i;
    }
    walked += a.distanceTo(b);
  }
  return [bestPoint, ...road.skip(bestSegment + 1)];
}

/// 到着の直前（[withinMeters] 以内）の曲がる案内を消す。
///
/// 避難所の地図の点は道から少し入った所にあることが多く、最後に「引き返します」などと
/// 言ってしまうため。消した区間の距離は、ひとつ前の案内に足す。線（地図に描く形）はそのまま。
EvacuationRoute dropFinalApproachTurns(
  EvacuationRoute route, {
  double withinMeters = 40,
}) {
  final steps = [...route.steps];
  while (steps.length > 2) {
    final beforeArrive = steps[steps.length - 2];
    if (beforeArrive.maneuver == Maneuver.depart ||
        beforeArrive.distanceMeters >= withinMeters) {
      break;
    }
    final prev = steps[steps.length - 3];
    steps[steps.length - 3] = RouteStep(
      maneuver: prev.maneuver,
      pointIndex: prev.pointIndex,
      distanceMeters: prev.distanceMeters + beforeArrive.distanceMeters,
      instruction: prev.instruction,
    );
    steps.removeAt(steps.length - 2);
  }
  if (steps.length == route.steps.length) return route;
  return EvacuationRoute(
    points: route.points,
    steps: List.unmodifiable(steps),
    distanceMeters: route.distanceMeters,
    warnings: route.warnings,
  );
}

/// 短い区間をなくす：となりの区間が [minMeters] より短い点を、短いところから順に消す。
/// 最初と最後の点は消さない。道を渡るときの小さなジグザグや、行き止まりの往復が消える。
List<GeoPoint> dropShortSegments(List<GeoPoint> points, double minMeters) {
  final list = [...points];
  while (list.length > 2) {
    var shortest = double.infinity;
    var index = -1;
    for (var i = 1; i < list.length - 1; i++) {
      final d = math.min(
        list[i - 1].distanceTo(list[i]),
        list[i].distanceTo(list[i + 1]),
      );
      if (d < shortest) {
        shortest = d;
        index = i;
      }
    }
    if (shortest >= minMeters) break;
    list.removeAt(index);
  }
  return list;
}

/// 別の処理（Isolate）で動かす。ブラウザ（Web 版）では Isolate が使えないので、そのまま動かす。
Future<T> _background<T>(T Function() work) =>
    kIsWeb ? Future(work) : Isolate.run(work);

/// 別の処理へ渡す、道の数字の並び（マス目の索引は渡さない）
class _Arrays {
  const _Arrays(this.lat, this.lng, this.offsets, this.targets, this.lengths);

  factory _Arrays.of(RoadGraph g) =>
      _Arrays(g.latE7, g.lngE7, g.offsets, g.targets, g.lengthsDm);

  final Int32List lat;
  final Int32List lng;
  final Uint32List offsets;
  final Uint32List targets;
  final Uint16List lengths;
}

/// おすすめのルートと、別ルート（ちがう道のときだけ）
(List<int>?, List<int>?) _search(
  _Arrays a,
  int start,
  int goal,
  List<BlockedArea> blocked,
) {
  final g = RoadGraph(
    latE7: a.lat,
    lngE7: a.lng,
    offsets: a.offsets,
    targets: a.targets,
    lengthsDm: a.lengths,
    withIndex: false,
  );
  // 通れない場所にかからない道か
  bool open(int u, int e) =>
      !blocked.any((b) => b.crosses(g.pointOf(u), g.pointOf(g.targets[e])));
  final main = shortestPath(
    g,
    start,
    goal,
    usable: blocked.isEmpty ? null : open,
  );
  if (main == null || main.length < 3) return (main, null);

  // おすすめのルートの道を 3倍の長さに見せて、もう一度探す
  final used = <int>{};
  for (var i = 0; i + 1 < main.length; i++) {
    final e = edgeBetween(g, main[i], main[i + 1]);
    if (e >= 0) used.add(e);
    final back = edgeBetween(g, main[i + 1], main[i]);
    if (back >= 0) used.add(back);
  }
  final alt = shortestPath(
    g,
    start,
    goal,
    extraCost: (e) => used.contains(e) ? 3.0 : 1.0,
    usable: blocked.isEmpty ? null : open,
  );
  if (alt == null) return (main, null);

  // 同じ道ばかりなら出さない。遠回りすぎても出さない
  var shared = 0;
  for (var i = 0; i + 1 < alt.length; i++) {
    if (used.contains(edgeBetween(g, alt[i], alt[i + 1]))) shared++;
  }
  final mainLength = pathLength(g, main);
  final altLength = pathLength(g, alt);
  final mostlyNew = shared < (alt.length - 1) * 0.6;
  final notTooLong = altLength <= mainLength * 1.6 + 200;
  return (main, mostlyNew && notTooLong ? alt : null);
}

/// 点の並びの長さ（メートル）
double pathLength(RoadGraph g, List<int> path) {
  var total = 0.0;
  for (var i = 0; i + 1 < path.length; i++) {
    final e = edgeBetween(g, path[i], path[i + 1]);
    if (e >= 0) total += g.lengthsDm[e] / 10;
  }
  return total;
}

/// 線を少ない点で表す（ダグラス・ポイカー法）。[tolerance] メートルまでのずれは無視する。
/// 最初と最後の点は必ず残る。
List<GeoPoint> simplifyLine(List<GeoPoint> points, double tolerance) {
  if (points.length <= 2) return points;
  final keep = List<bool>.filled(points.length, false);
  keep[0] = true;
  keep[points.length - 1] = true;
  final stack = <(int, int)>[(0, points.length - 1)];
  // その場所付近を平らな地図とみなして、メートルで計算する
  final lat0 = points.first.latitude * math.pi / 180;
  const r = 6371000.0;
  double x(GeoPoint p) => p.longitude * math.pi / 180 * r * math.cos(lat0);
  double y(GeoPoint p) => p.latitude * math.pi / 180 * r;

  while (stack.isNotEmpty) {
    final (s, e) = stack.removeLast();
    final ax = x(points[s]), ay = y(points[s]);
    final bx = x(points[e]), by = y(points[e]);
    final dx = bx - ax, dy = by - ay;
    final len2 = dx * dx + dy * dy;
    var maxD = -1.0;
    var index = -1;
    for (var i = s + 1; i < e; i++) {
      final px = x(points[i]), py = y(points[i]);
      double d;
      if (len2 == 0) {
        d = math.sqrt((px - ax) * (px - ax) + (py - ay) * (py - ay));
      } else {
        final t = (((px - ax) * dx + (py - ay) * dy) / len2).clamp(0.0, 1.0);
        final qx = ax + t * dx, qy = ay + t * dy;
        d = math.sqrt((px - qx) * (px - qx) + (py - qy) * (py - qy));
      }
      if (d > maxD) {
        maxD = d;
        index = i;
      }
    }
    if (maxD > tolerance && index > 0) {
      keep[index] = true;
      stack
        ..add((s, index))
        ..add((index, e));
    }
  }
  return [
    for (var i = 0; i < points.length; i++)
      if (keep[i]) points[i],
  ];
}
