import 'alarm_service.dart';
import 'app_location_service.dart';
import 'fakes/fake_location_service.dart';
import 'fakes/fake_route_service.dart';
import 'heading_service.dart';
import 'location_service.dart';
import 'message_service.dart';
import 'route_service.dart';
import 'speech_service.dart';

export '../models/evacuation_route.dart';
export '../models/geo_point.dart';
export 'alarm_service.dart';
export 'app_location_service.dart';
export 'fakes/fake_location_service.dart';
export 'fakes/fake_route_service.dart';
export 'compass_guidance.dart';
export 'guidance.dart';
export 'gps_location_service.dart';
export 'heading_service.dart';
export 'location_service.dart';
export 'message_service.dart';
export 'offline_route_service.dart';
export 'route_service.dart';
export 'speech_service.dart';

/// 画面から使うサービスの置き場所。
///
/// 画面はここからだけサービスを取り出す：
/// ```dart
/// final here = await Services.location.currentPosition();
/// final plan = await Services.routes.planRoute(from: here, to: shelter, disasterType: type);
/// ```
///
/// ここでは仮（Fake）のものが入っていて、テストはこのまま使う。
/// アプリでは main.dart で本物に差し替える：
/// - 現在地：AppLocationService（GPS。使えない・日本の外ならデモの三宮駅付近）
/// - ルート：OfflineRouteService（アプリに入っている神戸市の道で計算）
class Services {
  Services._();

  static LocationService location = FakeLocationService();
  static RouteService routes = const FakeRouteService();

  /// スマートフォンの向き（コンパスの案内で使う）。テストでは「分からない」。
  static HeadingService heading = const NoHeadingService();

  /// 読み上げ。テストでは何も読まない。アプリでは main.dart で本物（TTS）に替える。
  static SpeechService speech = SilentSpeechService();

  /// 埋もれた時のアラーム（音・振動）。テストでは鳴らさない。アプリでは main.dart で本物に替える。
  static AlarmService alarm = SilentAlarmService();

  /// 「無事です」を送る（SMS・共有・171）。テストでは何も開かない。
  static MessageService messages = RecordingMessageService();

  /// デモ用：ナビを始めたら、仮の位置情報でルートを自動で歩く（何倍速か）。
  /// null なら歩かない。本物の GPS のときは使われない。
  static double? simulatedWalkSpeedup;

  /// デモのときに、ルートを自動で歩く「仮の位置情報」。本物の GPS のときは null。
  static FakeLocationService? get demoWalker => switch (location) {
    final FakeLocationService fake => fake,
    final AppLocationService app => app.demo,
    _ => null,
  };

  /// 仮のものに戻す（テスト用）
  static void useFakes() {
    location = FakeLocationService();
    routes = const FakeRouteService();
    heading = const NoHeadingService();
    speech = SilentSpeechService();
    alarm = SilentAlarmService();
    messages = RecordingMessageService();
    simulatedWalkSpeedup = null;
  }
}
