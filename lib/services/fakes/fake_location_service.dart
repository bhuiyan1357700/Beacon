import 'dart:async';

import '../../data/sample_shelters.dart';
import '../../models/evacuation_route.dart';
import '../../models/geo_point.dart';
import '../location_service.dart';
import '../polyline.dart';

/// デモで使う現在地（三宮駅付近）
const demoLocation = GeoPoint(demoLatitude, demoLongitude);

/// 仮の位置情報。GPS が無くても画面を作れるようにするためのもの。
///
/// - 最初は三宮駅付近にいる
/// - [moveTo] で好きな場所に移動できる
/// - [simulateWalk] でルートに沿って歩いているふりができる（デモ・音声案内の確認用）
class FakeLocationService implements LocationService {
  FakeLocationService({this.start = demoLocation}) : _current = start;

  /// 最初にいる場所（[reset] で戻る）
  final GeoPoint start;

  GeoPoint _current;
  final _controller = StreamController<GeoPoint>.broadcast();
  Timer? _walkTimer;
  Completer<void>? _walkDone;

  /// 今の（仮の）現在地
  GeoPoint get current => _current;

  @override
  Future<LocationPermissionStatus> requestPermission() async =>
      LocationPermissionStatus.granted;

  @override
  Future<GeoPoint> currentPosition() async => _current;

  @override
  Stream<GeoPoint> watchPosition() async* {
    yield _current;
    yield* _controller.stream;
  }

  /// 現在地を [point] にする
  void moveTo(GeoPoint point) {
    _current = point;
    _controller.add(point);
  }

  /// [points] の線に沿って歩くふりをする。歩き終わると Future が終わる。
  ///
  /// [speedup] を大きくすると早送り（例：10 なら10倍速）。
  Future<void> simulateWalk(
    List<GeoPoint> points, {
    double metersPerSecond = evacuationWalkingSpeed,
    double speedup = 1,
    Duration tick = const Duration(seconds: 1),
  }) {
    stopWalk();
    final line = Polyline(points);
    final step = metersPerSecond * speedup * tick.inMicroseconds / 1e6;
    var walked = 0.0;
    final done = _walkDone = Completer<void>();
    moveTo(line.pointAt(0));
    _walkTimer = Timer.periodic(tick, (timer) {
      walked += step;
      moveTo(line.pointAt(walked));
      if (walked >= line.lengthMeters) stopWalk();
    });
    return done.future;
  }

  /// 歩くシミュレーションを止める
  /// 歩くのをやめて、最初の場所に戻る（デモを何回でも同じ所から始められるように）
  void reset() {
    stopWalk();
    moveTo(start);
  }

  void stopWalk() {
    _walkTimer?.cancel();
    _walkTimer = null;
    final done = _walkDone;
    _walkDone = null;
    if (done != null && !done.isCompleted) done.complete();
  }

  void dispose() {
    stopWalk();
    _controller.close();
  }
}
