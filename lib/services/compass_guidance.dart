import '../models/geo_point.dart';
import 'route_steps.dart';
import 'shelter_finder.dart';

/// コンパスの案内の、1回分の状態
class CompassUpdate {
  const CompassUpdate({
    required this.position,
    required this.distanceMeters,
    required this.bearing,
    required this.hasArrived,
    this.announcement,
  });

  final GeoPoint position;

  /// 避難所までの直線の距離（メートル）
  final double distanceMeters;

  /// 避難所の方角（北を 0 度として時計回り）
  final double bearing;

  /// 避難所のすぐ近くに着いたか
  final bool hasArrived;

  /// 読み上げる文（読み上げることが無ければ null）
  final String? announcement;

  /// 方角の名前（例：北東）
  String get directionName => compassName(bearing);
}

/// 道のデータが無い地域で使う「方角と距離」の案内（コンパスの案内）。
///
/// 道に沿ったルートは作れないので、避難所の方角とまっすぐの距離だけを伝える。
/// 読み上げは、始めたとき・近づいて区切りの距離を切ったとき・着いたときだけ。
class CompassGuidance {
  CompassGuidance(this.target);

  final GeoPoint target;

  /// これより近づいたら「着いた」とする（GPS のずれを考えて少し広め）
  static const arriveMeters = 40.0;

  bool _started = false;
  bool _arrived = false;
  int? _lastBucket;

  CompassUpdate update(GeoPoint here) {
    final meters = here.distanceTo(target);
    final bearing = here.bearingTo(target);
    final direction = compassName(bearing);
    String? say;

    if (!_started) {
      _started = true;
      _lastBucket = _bucket(meters);
      say =
          'この地域は道のデータが無いため、方角と距離で案内します。'
          '避難所は$directionの方向、${_about(meters)}先です';
    } else if (!_arrived && meters <= arriveMeters) {
      _arrived = true;
      say = '避難所の近くに着きました。周りの案内板も確かめてください';
    } else if (!_arrived) {
      final bucket = _bucket(meters);
      if (bucket < _lastBucket!) {
        _lastBucket = bucket;
        say = '避難所まで、あと${_about(meters)}。$directionの方向です';
      }
    }
    if (meters <= arriveMeters) _arrived = true;

    return CompassUpdate(
      position: here,
      distanceMeters: meters,
      bearing: bearing,
      hasArrived: _arrived,
      announcement: say,
    );
  }

  /// 読み上げの区切り：500m までは 100m ごと、その先は 500m ごと
  static int _bucket(double meters) =>
      meters < 500 ? (meters / 100).floor() : 5 + (meters / 500).floor();

  static String _about(double meters) => '約${formatDistance(meters)}';
}
