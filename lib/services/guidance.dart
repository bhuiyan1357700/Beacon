import '../models/evacuation_route.dart';
import '../models/geo_point.dart';
import 'polyline.dart';
import 'shelter_finder.dart';

/// 案内の状態（現在地が変わるたびに1つ作られる）
class GuidanceUpdate {
  const GuidanceUpdate({
    required this.position,
    required this.nextStep,
    required this.distanceToNextStepMeters,
    required this.remainingDistanceMeters,
    required this.isOffRoute,
    required this.hasArrived,
    this.announcement,
  });

  /// 今の現在地
  final GeoPoint position;

  /// 次の案内ポイント（次の曲がり角、または到着）
  final RouteStep nextStep;

  /// 次の案内ポイントまでの距離（メートル）
  final double distanceToNextStepMeters;

  /// 避難所までの残りの距離（メートル）
  final double remainingDistanceMeters;

  /// ルートから外れているか（外れたら planRoute でルートを作り直す）
  final bool isOffRoute;

  /// 避難所に着いたか
  final bool hasArrived;

  /// 今読み上げる文。読み上げることが無ければ null。
  /// 画面側はこれが null でないときだけ flutter_tts で読み上げればよい。
  final String? announcement;

  /// 到着までのおおよその時間
  Duration get remainingDuration => Duration(
      seconds: (remainingDistanceMeters / walkingSpeed).round());
}

/// 1本のルートに沿った道案内。
///
/// 使い方：
/// ```dart
/// final session = GuidanceSession(plan.main);
/// session.follow(Services.location.watchPosition()).listen((u) {
///   if (u.announcement != null) tts.speak(u.announcement!);
/// });
/// ```
class GuidanceSession {
  GuidanceSession(
    this.route, {
    this.offRouteThresholdMeters = 30,
    this.arrivalThresholdMeters = 20,
    this.farAnnounceMeters = 50,
    this.nearAnnounceMeters = 15,
  }) : _line = Polyline(route.points);

  final EvacuationRoute route;

  /// ルートからこれ以上離れたら「外れた」とみなす
  final double offRouteThresholdMeters;

  /// 避難所までこれ以内なら「着いた」とみなす
  final double arrivalThresholdMeters;

  /// 曲がり角の何メートル手前で「〜m先、右に曲がります」と言うか
  final double farAnnounceMeters;

  /// 曲がり角の何メートル手前で「まもなく、右に曲がります」と言うか
  final double nearAnnounceMeters;

  final Polyline _line;
  final Set<String> _spoken = {};
  bool _wasOffRoute = false;
  double _progress = 0;

  /// 現在地の流れを、案内の流れにする
  Stream<GuidanceUpdate> follow(Stream<GeoPoint> positions) =>
      positions.map(update);

  /// ルートの残りの距離（メートル）
  double get remainingMeters =>
      (_line.lengthMeters - _progress).clamp(0.0, double.infinity);

  /// 今の場所から、ルートに沿って [meters] 先の点
  GeoPoint pointAhead(double meters) => _line.pointAt(_progress + meters);

  /// 新しい現在地で案内を更新する
  GuidanceUpdate update(GeoPoint position) {
    final projected = _line.project(position);
    final isOffRoute = projected.offsetMeters > offRouteThresholdMeters;
    // GPS のぶれで後ろに戻らないよう、進んだ距離は減らさない
    if (!isOffRoute && projected.alongMeters > _progress) {
      _progress = projected.alongMeters;
    }

    final remaining = (_line.lengthMeters - _progress).clamp(0.0, double.infinity);
    final hasArrived = position.distanceTo(route.points.last) <=
            arrivalThresholdMeters ||
        (!isOffRoute && remaining <= arrivalThresholdMeters);

    final nextIndex = route.steps.indexWhere(
      (s) =>
          s.maneuver != Maneuver.depart &&
          _line.distanceAt(s.pointIndex) > _progress + 1,
    );
    final nextStep =
        nextIndex == -1 ? route.steps.last : route.steps[nextIndex];
    final toNext = nextIndex == -1
        ? 0.0
        : _line.distanceAt(nextStep.pointIndex) - _progress;

    final announcement = _announce(
      hasArrived: hasArrived,
      isOffRoute: isOffRoute,
      stepIndex: nextIndex == -1 ? route.steps.length - 1 : nextIndex,
      nextStep: nextStep,
      toNext: toNext,
      remaining: remaining,
    );

    return GuidanceUpdate(
      position: position,
      nextStep: nextStep,
      distanceToNextStepMeters: toNext,
      remainingDistanceMeters: hasArrived ? 0 : remaining,
      isOffRoute: isOffRoute,
      hasArrived: hasArrived,
      announcement: announcement,
    );
  }

  String? _announce({
    required bool hasArrived,
    required bool isOffRoute,
    required int stepIndex,
    required RouteStep nextStep,
    required double toNext,
    required double remaining,
  }) {
    if (hasArrived) {
      return _once('arrived', '避難所に到着しました');
    }

    if (isOffRoute) {
      if (_wasOffRoute) return null;
      _wasOffRoute = true;
      return 'ルートから外れています';
    }
    final backOnRoute = _wasOffRoute;
    _wasOffRoute = false;

    if (_spoken.add('start')) {
      return '${route.steps.first.instruction}。'
          '避難所まで${_spokenDistance(remaining)}です';
    }

    if (toNext <= nearAnnounceMeters) {
      _spoken.add('far-$stepIndex'); // 近い案内を言ったら、遠い案内はもう言わない
      final text = _once('near-$stepIndex', 'まもなく、${nextStep.instruction}');
      if (text != null) return text;
    } else if (toNext <= farAnnounceMeters) {
      final text = _once(
        'far-$stepIndex',
        '${_spokenDistance(toNext)}先、${nextStep.instruction}',
      );
      if (text != null) return text;
    }

    if (backOnRoute) return 'ルートに戻りました';
    return null;
  }

  String? _once(String key, String text) => _spoken.add(key) ? text : null;

  /// 読み上げ用の距離（10m単位に丸める）
  static String _spokenDistance(double meters) {
    if (meters >= 1000) return '約${formatDistance(meters)}';
    final rounded = ((meters / 10).round() * 10).clamp(10, 990);
    return '約${rounded}m';
  }
}
