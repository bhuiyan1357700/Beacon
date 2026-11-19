import '../models/evacuation_route.dart';
import '../models/geo_point.dart';
import 'polyline.dart';

/// ルートの形（点の並び）から、案内ポイント（出発・曲がり角・到着）を作る。
///
/// 仮のルート計算（FakeRouteService）も、本物のオフラインルート計算も、
/// 最後はこれを使って [EvacuationRoute] を作る。
EvacuationRoute buildRoute(
  List<GeoPoint> points, {
  List<String> warnings = const [],
}) {
  assert(points.length >= 2, 'ルートには2点以上必要');
  final line = Polyline(points);

  // 曲がる地点（向きが大きく変わる点）を探す
  final turns = <(int, Maneuver)>[];
  for (var i = 1; i < points.length - 1; i++) {
    final before = points[i - 1].bearingTo(points[i]);
    final after = points[i].bearingTo(points[i + 1]);
    final maneuver = maneuverForTurn(after - before);
    if (maneuver != null) turns.add((i, maneuver));
  }

  final indices = [0, for (final (i, _) in turns) i, points.length - 1];
  final maneuvers = [
    Maneuver.depart,
    for (final (_, m) in turns) m,
    Maneuver.arrive,
  ];

  final steps = <RouteStep>[
    for (var k = 0; k < indices.length; k++)
      RouteStep(
        maneuver: maneuvers[k],
        pointIndex: indices[k],
        distanceMeters: k == indices.length - 1
            ? 0
            : line.distanceAt(indices[k + 1]) - line.distanceAt(indices[k]),
        instruction: switch (maneuvers[k]) {
          Maneuver.depart =>
            '${compassName(points[0].bearingTo(points[1]))}へ進みます',
          final m => instructionFor(m),
        },
      ),
  ];

  return EvacuationRoute(
    points: List.unmodifiable(points),
    steps: List.unmodifiable(steps),
    distanceMeters: line.lengthMeters,
    warnings: warnings,
  );
}

/// 向きの変化（度）から曲がり方を決める。ほぼまっすぐなら null。
/// プラスが右回り（右に曲がる）。
Maneuver? maneuverForTurn(double degrees) {
  final d = ((degrees + 540) % 360) - 180; // -180〜180 に直す
  final a = d.abs();
  if (a < 20) return null;
  if (a > 150) return Maneuver.uTurn;
  if (a < 45) return d > 0 ? Maneuver.slightRight : Maneuver.slightLeft;
  return d > 0 ? Maneuver.right : Maneuver.left;
}

/// 案内の文
String instructionFor(Maneuver m) => switch (m) {
      Maneuver.depart => '出発します',
      Maneuver.slightLeft => '左斜めに進みます',
      Maneuver.left => '左に曲がります',
      Maneuver.slightRight => '右斜めに進みます',
      Maneuver.right => '右に曲がります',
      Maneuver.uTurn => '引き返します',
      Maneuver.arrive => '避難所に到着します',
    };

/// 方角の名前（8方位）
String compassName(double bearing) {
  const names = ['北', '北東', '東', '南東', '南', '南西', '西', '北西'];
  return names[((bearing % 360) / 45).round() % 8];
}
