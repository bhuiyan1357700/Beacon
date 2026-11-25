import '../models/disaster_type.dart';
import '../models/evacuation_route.dart';
import '../models/geo_point.dart';
import '../models/shelter.dart';

/// 避難所と、現在地からの距離（メートル）のセット
class ShelterMatch {
  const ShelterMatch(this.shelter, this.distanceMeters, {this.caution = false});

  final Shelter shelter;
  final double distanceMeters;

  /// この災害では注意して使う場所か（理由は shelter.note）
  final bool caution;
}

/// このアプリの中心機能：
/// 「災害の種類」に対応している避難所だけを選び、近い順に並べる。
///
/// 例：地震で安全な避難所でも、津波には対応していないことがある。
/// その場合、津波のときはその避難所を候補から外す。
///
/// 注意つき（△）の避難所も候補に入れるが、注意の無い（○）避難所を先に並べる。
class ShelterFinder {
  const ShelterFinder(this.shelters);

  final List<Shelter> shelters;

  /// [type] に対応している避難所を、([latitude], [longitude]) から近い順に最大 [limit] 件返す。
  /// 注意の無い避難所が先、注意つきの避難所が後。
  List<ShelterMatch> nearestFor(
    DisasterType type,
    double latitude,
    double longitude, {
    int limit = 3,
  }) {
    final matches =
        shelters
            .where((s) => s.supports(type))
            .map(
              (s) => ShelterMatch(
                s,
                distanceMeters(latitude, longitude, s.latitude, s.longitude),
                caution: s.needsCautionFor(type),
              ),
            )
            .toList()
          ..sort((a, b) {
            if (a.caution != b.caution) return a.caution ? 1 : -1;
            return a.distanceMeters.compareTo(b.distanceMeters);
          });
    return matches.take(limit).toList();
  }

  /// 2地点間の直線距離（メートル）。ハバーサイン公式。
  /// ※ 実際に歩く距離ではない。歩く距離はルート計算で出す。
  static double distanceMeters(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) => GeoPoint(lat1, lng1).distanceTo(GeoPoint(lat2, lng2));
}

/// 距離を「350m」「1.2km」の形にする
String formatDistance(double meters) {
  if (meters < 1000) return '${meters.round()}m';
  return '${(meters / 1000).toStringAsFixed(1)}km';
}

/// 時間を「5分」「1時間23分」の形にする（1分未満は切り上げて1分）
String formatDuration(Duration duration) {
  final minutes = (duration.inSeconds / 60).ceil();
  if (minutes < 60) return '$minutes分';
  return '${minutes ~/ 60}時間${minutes % 60}分';
}

/// 歩いて何分かを「徒歩5分」の形にする
String formatWalkTime(double meters) =>
    '徒歩${formatDuration(Duration(seconds: (meters / evacuationWalkingSpeed).round()))}';
