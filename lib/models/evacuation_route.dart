import 'geo_point.dart';
import 'shelter.dart';

/// 避難時の歩く速さ（メートル/秒）。
/// 普段の歩行（約1.3m/s）より遅め。高齢者・子ども連れ・混雑を考えた値。
const evacuationWalkingSpeed = 1.0;

/// 今使っている人の歩く速さ（メートル/秒）。「徒歩◯分」・到着予定の計算に使う。
///
/// ふつうは [evacuationWalkingSpeed]。「あなたについて」で65歳以上・車いすなどを選ぶと
/// 遅くなる（main.dart で PersonalAdvice.walkingSpeed を入れる）。
double walkingSpeed = evacuationWalkingSpeed;

/// 曲がり方などの動作
enum Maneuver {
  depart('出発'),
  slightLeft('左斜め'),
  left('左折'),
  slightRight('右斜め'),
  right('右折'),
  uTurn('Uターン'),
  arrive('到着');

  const Maneuver(this.label);

  /// 画面に表示する短い名前
  final String label;
}

/// ルートの中の1つの案内ポイント（出発・曲がり角・到着）。
class RouteStep {
  const RouteStep({
    required this.maneuver,
    required this.pointIndex,
    required this.distanceMeters,
    required this.instruction,
  });

  /// この地点でする動作
  final Maneuver maneuver;

  /// この案内ポイントが [EvacuationRoute.points] の何番目の点か
  final int pointIndex;

  /// この地点から次の案内ポイントまでの距離（メートル）。到着は 0。
  final double distanceMeters;

  /// 画面表示・音声読み上げ用の文（例：「右に曲がります」）
  final String instruction;
}

/// 避難所までの1本のルート。
class EvacuationRoute {
  const EvacuationRoute({
    required this.points,
    required this.steps,
    required this.distanceMeters,
    this.warnings = const [],
  });

  /// ルートの形（地図に線として描く点の並び）。最初が出発地、最後が避難所。
  final List<GeoPoint> points;

  /// 案内ポイント。最初は必ず [Maneuver.depart]、最後は必ず [Maneuver.arrive]。
  final List<RouteStep> steps;

  /// 歩く距離（メートル）
  final double distanceMeters;

  /// 注意事項（例：「浸水想定区域を通ります」）。無ければ空。
  final List<String> warnings;

  /// 到着までのおおよその時間
  Duration get estimatedDuration =>
      Duration(seconds: (distanceMeters / walkingSpeed).round());
}

/// ルート検索の結果：おすすめのルート＋別ルート。
class RoutePlan {
  const RoutePlan({
    required this.shelter,
    required this.main,
    this.alternatives = const [],
  });

  final Shelter shelter;

  /// おすすめのルート
  final EvacuationRoute main;

  /// 別ルート（道がふさがっているとき用）。無いこともある。
  final List<EvacuationRoute> alternatives;
}
