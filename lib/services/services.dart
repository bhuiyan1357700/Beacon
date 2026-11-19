import 'fakes/fake_location_service.dart';
import 'fakes/fake_route_service.dart';
import 'location_service.dart';
import 'route_service.dart';

export '../models/evacuation_route.dart';
export '../models/geo_point.dart';
export 'fakes/fake_location_service.dart';
export 'fakes/fake_route_service.dart';
export 'guidance.dart';
export 'location_service.dart';
export 'route_service.dart';

/// 画面から使うサービスの置き場所。
///
/// 画面はここからだけサービスを取り出す：
/// ```dart
/// final here = await Services.location.currentPosition();
/// final plan = await Services.routes.planRoute(from: here, to: shelter, disasterType: type);
/// ```
///
/// 今は仮（Fake）のものが入っている。バックエンドが本物を作ったら、
/// ここ（または main.dart）で差し替えるだけで、画面のコードは変えなくてよい。
class Services {
  Services._();

  static LocationService location = FakeLocationService();
  static RouteService routes = const FakeRouteService();

  /// 仮のものに戻す（テスト用）
  static void useFakes() {
    location = FakeLocationService();
    routes = const FakeRouteService();
  }
}
