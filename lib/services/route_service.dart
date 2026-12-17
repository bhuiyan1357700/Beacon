import '../models/blocked_area.dart';
import '../models/disaster_type.dart';
import '../models/evacuation_route.dart';
import '../models/geo_point.dart';
import '../models/shelter.dart';

/// ルートが見つからないときに投げる（道のデータが無い範囲など）
class RouteNotFoundException implements Exception {
  const RouteNotFoundException(this.message);

  final String message;

  @override
  String toString() => 'RouteNotFoundException: $message';
}

/// 出発地か避難所の近くに、道のデータが無い（今は神戸市の外）。
///
/// このときナビは、避難所の方角と直線の距離で案内する（コンパスの案内）。
class NoRoadDataException extends RouteNotFoundException {
  const NoRoadDataException(super.message);

  @override
  String toString() => 'NoRoadDataException: $message';
}

/// 避難所までの歩くルートの計算（オフライン）。
///
/// 画面は `Services.routes` からこれを使う。
/// 今は FakeRouteService（L字の仮ルート）が入っている。
/// 本物（アプリに入れた道路データで計算するもの）はバックエンドが作って差し替える。
abstract interface class RouteService {
  /// [from] から [to] までのルート。
  ///
  /// [disasterType] によって避ける場所が変わる（例：津波なら浸水想定区域を避ける）。
  /// [blocked] の場所は通らない（使う人が「この道は通れない」を押した所）。
  /// 見つからないときは [RouteNotFoundException]。
  /// 道のデータがある範囲の外なら、その一種の [NoRoadDataException]。
  Future<RoutePlan> planRoute({
    required GeoPoint from,
    required Shelter to,
    required DisasterType disasterType,
    List<BlockedArea> blocked = const [],
  });
}
