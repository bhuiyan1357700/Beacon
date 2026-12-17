import 'dart:math' as math;

import 'geo_point.dart';

/// 通れない場所（がれき・火事・浸水・通行止めなど）。使う人がナビで「この道は通れない」を押した所。
///
/// 丸い範囲にしているのは、OpenStreetMap では大きな道の両側の歩道が別の道になっていて、
/// 道を1本だけ消すと、すぐとなりの（たぶん同じように通れない）歩道へ案内してしまうため。
class BlockedArea {
  const BlockedArea(this.center, this.radiusMeters);

  final GeoPoint center;
  final double radiusMeters;

  bool contains(GeoPoint p) => center.distanceTo(p) <= radiusMeters;

  /// [a] から [b] へのまっすぐの線が、この範囲を通るか
  bool crosses(GeoPoint a, GeoPoint b) {
    // center を原点にした平面（メートル）で考える。数百m なら十分正確
    const mPerDeg = GeoPoint.earthRadiusMeters * math.pi / 180;
    final cosLat = math.cos(center.latitude * math.pi / 180);
    final ax = (a.longitude - center.longitude) * cosLat * mPerDeg;
    final ay = (a.latitude - center.latitude) * mPerDeg;
    final dx = (b.longitude - a.longitude) * cosLat * mPerDeg;
    final dy = (b.latitude - a.latitude) * mPerDeg;
    final len2 = dx * dx + dy * dy;
    final t = len2 == 0 ? 0.0 : (-(ax * dx + ay * dy) / len2).clamp(0.0, 1.0);
    final x = ax + dx * t, y = ay + dy * t;
    return x * x + y * y <= radiusMeters * radiusMeters;
  }
}
