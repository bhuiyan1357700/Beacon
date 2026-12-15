import 'dart:math' as math;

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

  /// 全国の避難所は11万か所以上あるので、毎回すべてを比べず、
  /// 地図をマス目に分けた索引で近くのマスから探す（一覧ごとに1回だけ作る）
  static final _indexes = Expando<_GridIndex>();

  /// これより少ないときは索引を作らず、すべてを比べる（テストや神戸市だけのとき）
  static const _indexMin = 2000;

  /// 全国の避難所から探すとき、これより遠い避難所は出さない（メートル）
  static const _maxSearchMeters = 50000.0;

  /// [type] に対応している避難所を、([latitude], [longitude]) から近い順に最大 [limit] 件返す。
  /// 注意の無い避難所が先、注意つきの避難所が後。
  List<ShelterMatch> nearestFor(
    DisasterType type,
    double latitude,
    double longitude, {
    int limit = 3,
  }) {
    if (shelters.length >= _indexMin) {
      final index = _indexes[shelters] ??= _GridIndex(shelters);
      return index.nearestFor(
        type,
        latitude,
        longitude,
        limit: limit,
        maxMeters: _maxSearchMeters,
      );
    }
    return _sorted(shelters, type, latitude, longitude, limit);
  }

  /// [type] に対応している避難所のうち、([latitude], [longitude]) から [meters] 以内にある数
  int countWithin(
    DisasterType type,
    double latitude,
    double longitude,
    double meters,
  ) {
    final here = GeoPoint(latitude, longitude);
    bool near(Shelter s) =>
        s.supports(type) && here.distanceTo(s.location) <= meters;
    if (shelters.length < _indexMin) return shelters.where(near).length;
    final index = _indexes[shelters] ??= _GridIndex(shelters);
    return index.around(latitude, longitude, meters).where(near).length;
  }

  static List<ShelterMatch> _sorted(
    Iterable<Shelter> candidates,
    DisasterType type,
    double latitude,
    double longitude,
    int limit,
  ) {
    final matches =
        candidates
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

/// 避難所を、緯度・経度 [_cellDeg] 度ごとのマス目に分けた索引。
class _GridIndex {
  _GridIndex(List<Shelter> shelters) {
    for (final s in shelters) {
      (_cells[_key(_row(s.latitude), _col(s.longitude))] ??= []).add(s);
    }
  }

  /// マスの大きさ（度）。0.02度 ≒ 南北 2.2km
  static const _cellDeg = 0.02;

  final _cells = <int, List<Shelter>>{};

  static int _row(double lat) => (lat / _cellDeg).floor();
  static int _col(double lng) => (lng / _cellDeg).floor();
  static int _key(int row, int col) => row * 100000 + col;

  /// ([latitude], [longitude]) から [meters] 以内に入るかもしれないマスの避難所
  Iterable<Shelter> around(
    double latitude,
    double longitude,
    double meters,
  ) sync* {
    final cellMeters =
        _cellDeg * 111320 * math.cos(latitude.abs() * math.pi / 180);
    final reach = (meters / cellMeters).ceil();
    final row = _row(latitude);
    final col = _col(longitude);
    for (var r = row - reach; r <= row + reach; r++) {
      for (var c = col - reach; c <= col + reach; c++) {
        yield* _cells[_key(r, c)] ?? const <Shelter>[];
      }
    }
  }

  /// 近いマスから順に広げて探す。[maxMeters] より遠い避難所は返さない。
  List<ShelterMatch> nearestFor(
    DisasterType type,
    double latitude,
    double longitude, {
    required int limit,
    required double maxMeters,
  }) {
    final row = _row(latitude);
    final col = _col(longitude);
    // マス1つの短い辺（東西の方が短い。北へ行くほど短くなる）
    final cellMeters =
        _cellDeg * 111320 * math.cos(latitude.abs() * math.pi / 180);
    final found = <Shelter>[];
    for (var ring = 0; ; ring++) {
      for (var r = row - ring; r <= row + ring; r++) {
        for (var c = col - ring; c <= col + ring; c++) {
          // 輪の外側のマスだけ（内側はもう見た）
          if ((r - row).abs() != ring && (c - col).abs() != ring) continue;
          final cell = _cells[_key(r, c)];
          if (cell == null) continue;
          for (final s in cell) {
            if (s.supports(type)) found.add(s);
          }
        }
      }
      // まだ見ていないマスの避難所は、少なくとも ring マス分は離れている
      final unseenAtLeast = ring * cellMeters;
      final result = ShelterFinder._sorted(
        found,
        type,
        latitude,
        longitude,
        limit,
      );
      // 注意の無い避難所が limit 件そろい、その一番遠いものより
      // 見ていないマスが遠ければ、もう入れ替わらない
      final plain = result.where((m) => !m.caution).toList();
      if (plain.length == limit && plain.last.distanceMeters <= unseenAtLeast) {
        return result;
      }
      // 遠すぎる避難所（例：神戸から100km先の火山の避難場所）は、歩いて行けないので出さない
      if (unseenAtLeast > maxMeters) {
        return result.where((m) => m.distanceMeters <= maxMeters).toList();
      }
    }
  }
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
