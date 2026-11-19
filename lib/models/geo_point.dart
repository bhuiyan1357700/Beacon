import 'dart:math' as math;

/// 地図上の1点（緯度・経度）。
///
/// 地図ライブラリ（MapLibre など）の LatLng には依存しない。
/// 画面側で地図に渡すときは `LatLng(p.latitude, p.longitude)` に変換する。
class GeoPoint {
  const GeoPoint(this.latitude, this.longitude);

  final double latitude;
  final double longitude;

  static const earthRadiusMeters = 6371000.0;

  /// [other] までの直線距離（メートル）。ハバーサイン公式。
  double distanceTo(GeoPoint other) {
    final dLat = _rad(other.latitude - latitude);
    final dLng = _rad(other.longitude - longitude);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_rad(latitude)) *
            math.cos(_rad(other.latitude)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    return 2 * earthRadiusMeters * math.asin(math.min(1, math.sqrt(a)));
  }

  /// [other] へ向かう方角（度）。0=北、90=東、180=南、270=西。
  double bearingTo(GeoPoint other) {
    final lat1 = _rad(latitude);
    final lat2 = _rad(other.latitude);
    final dLng = _rad(other.longitude - longitude);
    final y = math.sin(dLng) * math.cos(lat2);
    final x = math.cos(lat1) * math.sin(lat2) -
        math.sin(lat1) * math.cos(lat2) * math.cos(dLng);
    return (math.atan2(y, x) * 180 / math.pi + 360) % 360;
  }

  /// この点と [other] の間で、割合 [t]（0〜1）の位置にある点。短い距離用。
  GeoPoint lerp(GeoPoint other, double t) => GeoPoint(
        latitude + (other.latitude - latitude) * t,
        longitude + (other.longitude - longitude) * t,
      );

  static double _rad(double degrees) => degrees * math.pi / 180;

  @override
  bool operator ==(Object other) =>
      other is GeoPoint &&
      other.latitude == latitude &&
      other.longitude == longitude;

  @override
  int get hashCode => Object.hash(latitude, longitude);

  @override
  String toString() => 'GeoPoint($latitude, $longitude)';
}
