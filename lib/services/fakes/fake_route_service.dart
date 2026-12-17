import '../../models/blocked_area.dart';
import '../../models/disaster_type.dart';
import '../../models/evacuation_route.dart';
import '../../models/geo_point.dart';
import '../../models/shelter.dart';
import '../route_service.dart';
import '../route_steps.dart';

/// 仮のルート計算。道路データを使わず、L字のルートを作る。
///
/// - おすすめのルート：先に南北に進み、曲がって東西に進む
/// - 別ルート：先に東西に進み、曲がって南北に進む
/// - 通れない場所があるとき：別ルートのほうをおすすめにする
///
/// 本物のルート計算ができるまで、画面（地図の線・案内・音声）を作るために使う。
/// 返す形は本物と同じ。
class FakeRouteService implements RouteService {
  const FakeRouteService({this.delay = Duration.zero});

  /// 計算に時間がかかるふり（読み込み中の表示を確認したいとき用）
  final Duration delay;

  @override
  Future<RoutePlan> planRoute({
    required GeoPoint from,
    required Shelter to,
    required DisasterType disasterType,
    List<BlockedArea> blocked = const [],
  }) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    final end = to.location;
    if (from.distanceTo(end) < 1) {
      throw const RouteNotFoundException('出発地と避難所が同じ場所です');
    }

    final main = buildRoute(
      _lShape(from, GeoPoint(end.latitude, from.longitude), end),
      warnings: const ['仮のルートです（実際の道とは違います）'],
    );
    final corner = GeoPoint(from.latitude, end.longitude);
    final isStraight =
        corner.distanceTo(from) < 1 || corner.distanceTo(end) < 1;
    if (blocked.isNotEmpty) {
      if (isStraight) throw const RouteNotFoundException('通れる道が見つかりません');
      return RoutePlan(
        shelter: to,
        main: buildRoute(
          _lShape(from, corner, end),
          warnings: const ['仮のルートです（実際の道とは違います）'],
        ),
      );
    }
    return RoutePlan(
      shelter: to,
      main: main,
      alternatives: [
        if (!isStraight)
          buildRoute(
            _lShape(from, corner, end),
            warnings: const ['仮のルートです（実際の道とは違います）'],
          ),
      ],
    );
  }

  /// 曲がり角が出発地や避難所とほぼ同じなら、まっすぐの線にする
  static List<GeoPoint> _lShape(GeoPoint a, GeoPoint corner, GeoPoint b) {
    if (corner.distanceTo(a) < 1 || corner.distanceTo(b) < 1) return [a, b];
    return [a, corner, b];
  }
}
