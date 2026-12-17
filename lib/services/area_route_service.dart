import '../models/blocked_area.dart';
import '../models/disaster_type.dart';
import '../models/evacuation_route.dart';
import '../models/geo_point.dart';
import '../models/shelter.dart';
import 'area_packs.dart';
import 'offline_route_service.dart';
import 'route_service.dart';

/// 神戸市（アプリに入っている道）と、ダウンロードしたエリアパックの道でルートを作る。
///
/// 1. 神戸市の道で作れれば、それを使う
/// 2. だめなら、出発地をふくむ（入れてある）エリアパックの道で作る
///    （避難所もふくむパックがあれば、そちらを先に使う）
/// 3. どれにも無ければ NoRoadDataException（ナビはコンパスの案内になる）
///
/// エリアパックの道は、使うときに読む（数百ミリ秒）。読んだものは2つまで覚えておく。
class AreaRouteService implements RouteService {
  AreaRouteService({this.builtIn, required this.packs}) {
    // 消したパックの道は、覚えておかない
    packs.addListener(() {
      _loaded.removeWhere((code, _) => !packs.installed.containsKey(code));
    });
  }

  /// 神戸市の道（読めなかったときは null）
  final RouteService? builtIn;
  final AreaPacks packs;

  /// 読んだエリアパックの道（新しく使ったものが後ろ）
  final _loaded = <String, Future<OfflineRouteService>>{};
  static const _keep = 2;

  @override
  Future<RoutePlan> planRoute({
    required GeoPoint from,
    required Shelter to,
    required DisasterType disasterType,
    List<BlockedArea> blocked = const [],
  }) async {
    if (builtIn case final kobe?) {
      try {
        return await kobe.planRoute(
          from: from,
          to: to,
          disasterType: disasterType,
          blocked: blocked,
        );
      } on NoRoadDataException {
        // 神戸市の外 → エリアパックで
      }
    }
    final candidates = packs.installed.values.where((p) => p.contains(from));
    final both = candidates.where((p) => p.contains(to.location));
    final pack = both.isNotEmpty ? both.first : packs.installedFor(from);
    if (pack == null) {
      throw const NoRoadDataException('この地域の道のデータが入っていません');
    }
    final service = await _service(pack.code);
    return service.planRoute(
      from: from,
      to: to,
      disasterType: disasterType,
      blocked: blocked,
    );
  }

  Future<OfflineRouteService> _service(String code) {
    final loading = _loaded.remove(code) ?? _read(code);
    _loaded[code] = loading;
    // 古いものから忘れる（メモリを使いすぎないように）
    while (_loaded.length > _keep) {
      _loaded.remove(_loaded.keys.first);
    }
    return loading;
  }

  Future<OfflineRouteService> _read(String code) async {
    try {
      return await OfflineRouteService.fromGzipBytes(await packs.read(code));
    } on Object {
      // 読めなかったら覚えない（次にまた読む）。ナビはコンパスの案内にする
      _loaded.remove(code);
      throw const NoRoadDataException('この地域の道のデータを読めませんでした');
    }
  }

  /// パックを消したときなどに、覚えている道を忘れる
  void forget(String code) => _loaded.remove(code);
}
