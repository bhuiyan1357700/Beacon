import 'dart:math' as math;

import '../models/geo_point.dart';

/// 現在地をルートの線に当てはめた結果
class PolylinePosition {
  const PolylinePosition({
    required this.alongMeters,
    required this.offsetMeters,
    required this.segmentIndex,
  });

  /// 出発地から、線に沿って何メートル進んだ位置か
  final double alongMeters;

  /// 線からどれだけ離れているか（メートル）
  final double offsetMeters;

  /// 一番近い区間（points[i] → points[i+1]）の i
  final int segmentIndex;
}

/// 点の並び（ルートの線）の計算をまとめたもの。
class Polyline {
  Polyline(this.points) : assert(points.isNotEmpty) {
    var total = 0.0;
    _cumulative.add(0);
    for (var i = 1; i < points.length; i++) {
      total += points[i - 1].distanceTo(points[i]);
      _cumulative.add(total);
    }
  }

  final List<GeoPoint> points;
  final List<double> _cumulative = [];

  /// 線の長さ（メートル）
  double get lengthMeters => _cumulative.last;

  /// points[i] までの、線に沿った距離
  double distanceAt(int i) => _cumulative[i];

  /// 出発地から [meters] 進んだ位置の点
  GeoPoint pointAt(double meters) {
    if (meters <= 0) return points.first;
    if (meters >= lengthMeters) return points.last;
    for (var i = 1; i < points.length; i++) {
      if (_cumulative[i] >= meters) {
        final segment = _cumulative[i] - _cumulative[i - 1];
        final t = segment == 0 ? 0.0 : (meters - _cumulative[i - 1]) / segment;
        return points[i - 1].lerp(points[i], t);
      }
    }
    return points.last;
  }

  /// [p] を線の上で一番近い位置に当てはめる
  PolylinePosition project(GeoPoint p) {
    if (points.length == 1) {
      return PolylinePosition(
        alongMeters: 0,
        offsetMeters: p.distanceTo(points.first),
        segmentIndex: 0,
      );
    }
    PolylinePosition? best;
    for (var i = 0; i < points.length - 1; i++) {
      final a = points[i];
      final b = points[i + 1];
      // 区間の始点を原点にした平面（メートル）で考える。数百m程度なら十分正確。
      final cosLat = math.cos(a.latitude * math.pi / 180);
      const mPerDeg = GeoPoint.earthRadiusMeters * math.pi / 180;
      final bx = (b.longitude - a.longitude) * cosLat * mPerDeg;
      final by = (b.latitude - a.latitude) * mPerDeg;
      final px = (p.longitude - a.longitude) * cosLat * mPerDeg;
      final py = (p.latitude - a.latitude) * mPerDeg;
      final len2 = bx * bx + by * by;
      final t = len2 == 0 ? 0.0 : ((px * bx + py * by) / len2).clamp(0.0, 1.0);
      final dx = px - bx * t;
      final dy = py - by * t;
      final offset = math.sqrt(dx * dx + dy * dy);
      if (best == null || offset < best.offsetMeters) {
        best = PolylinePosition(
          alongMeters: _cumulative[i] + math.sqrt(len2) * t,
          offsetMeters: offset,
          segmentIndex: i,
        );
      }
    }
    return best!;
  }
}
