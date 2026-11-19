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

/// 避難所までの歩くルートの計算（オフライン）。
///
/// 画面は `Services.routes` からこれを使う。
/// 今は FakeRouteService（L字の仮ルート）が入っている。
/// 本物（アプリに入れた道路データで計算するもの）はバックエンドが作って差し替える。
abstract interface class RouteService {
  /// [from] から [to] までのルート。
  ///
  /// [disasterType] によって避ける場所が変わる（例：津波なら浸水想定区域を避ける）。
  /// 見つからないときは [RouteNotFoundException]。
  Future<RoutePlan> planRoute({
    required GeoPoint from,
    required Shelter to,
    required DisasterType disasterType,
  });
}
