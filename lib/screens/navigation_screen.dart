import 'dart:async';

import 'package:flutter/material.dart';

import '../models/disaster_type.dart';
import '../services/services.dart';
import '../services/shelter_finder.dart';
import '../theme/app_theme.dart';
import '../widgets/app_icon.dart';
import '../widgets/beacon_button.dart';
import '../widgets/beacon_map.dart';
import '../widgets/notice_box.dart';
import 'arrival_screen.dart';

/// 避難所までの道案内画面。Figma「ナビ v2」。
///
/// 1. 現在地から避難所までのルートを計算する（Services.routes）
/// 2. 現在地が動くたびに案内を更新する（GuidanceSession）
/// 3. 案内の文を読み上げる（Services.speech）。「消音」で止められる
/// 4. ルートから外れたら、今いる場所からルートを作り直す
/// 5. 着いたら到着画面へ
class NavigationScreen extends StatefulWidget {
  const NavigationScreen({
    super.key,
    required this.match,
    required this.disasterType,
  });

  final ShelterMatch match;
  final DisasterType disasterType;

  @override
  State<NavigationScreen> createState() => _NavigationScreenState();
}

class _NavigationScreenState extends State<NavigationScreen> {
  RoutePlan? _plan;
  GuidanceSession? _session;
  GuidanceUpdate? _update;
  StreamSubscription<GeoPoint>? _positions;
  String? _error;
  String? _lastAnnouncement;
  bool _muted = false;
  bool _rerouting = false;
  bool _arrived = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _positions?.cancel();
    _stopDemoWalk();
    Services.speech.stop();
    super.dispose();
  }

  Future<void> _start() async {
    try {
      final here = await Services.location.currentPosition();
      await _planFrom(here);
      _positions = Services.location.watchPosition().listen(_onPosition);
      _startDemoWalk();
    } on LocationUnavailableException {
      _fail('現在地がわかりません。位置情報をオンにしてください');
    } on RouteNotFoundException catch (e) {
      _fail('ルートが見つかりません（${e.message}）');
    }
  }

  Future<void> _planFrom(GeoPoint from) async {
    final plan = await Services.routes.planRoute(
      from: from,
      to: widget.match.shelter,
      disasterType: widget.disasterType,
    );
    if (!mounted) return;
    setState(() {
      _plan = plan;
      _session = GuidanceSession(plan.main);
      _update = null;
    });
  }

  void _fail(String message) {
    if (mounted) setState(() => _error = message);
  }

  void _onPosition(GeoPoint position) {
    final session = _session;
    if (session == null || _arrived) return;
    final update = session.update(position);
    setState(() => _update = update);

    final text = update.announcement;
    if (text != null) {
      _lastAnnouncement = text;
      if (!_muted) Services.speech.speak(text);
    }

    if (update.hasArrived) {
      _arrived = true;
      _stopDemoWalk();
      // 「到着しました」を聞いてから画面を変える
      Future<void>.delayed(const Duration(seconds: 2), _openArrival);
    } else if (update.isOffRoute && !_rerouting) {
      _reroute(position);
    }
  }

  Future<void> _reroute(GeoPoint from) async {
    _rerouting = true;
    try {
      await _planFrom(from);
    } on RouteNotFoundException {
      // 作り直せなくても、今のルートで案内を続ける
    } finally {
      _rerouting = false;
    }
  }

  void _openArrival() {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => ArrivalScreen(
          shelter: widget.match.shelter,
          disasterType: widget.disasterType,
        ),
      ),
    );
  }

  /// この災害で注意して使う避難所なら、その理由（神戸市データの備考）
  String? get _shelterCaution {
    final shelter = widget.match.shelter;
    if (!shelter.needsCautionFor(widget.disasterType)) return null;
    return shelter.note.isEmpty
        ? '${widget.disasterType.shortLabel}のときは注意して利用してください'
        : shelter.note;
  }

  /// デモ：仮の位置情報のときは、ルートに沿って自動で歩く
  void _startDemoWalk() {
    final speedup = Services.simulatedWalkSpeedup;
    final walker = Services.demoWalker;
    final plan = _plan;
    if (speedup == null || walker == null || plan == null) return;
    walker.simulateWalk(plan.main.points, speedup: speedup);
  }

  void _stopDemoWalk() {
    // デモは、案内を終えたら三宮駅付近に戻す（次の案内も同じ所から始まる）
    Services.demoWalker?.reset();
  }

  void _toggleMute() {
    setState(() => _muted = !_muted);
    if (_muted) Services.speech.stop();
  }

  @override
  Widget build(BuildContext context) {
    final plan = _plan;
    final update = _update;
    final remaining =
        update?.remainingDistanceMeters ??
        plan?.main.distanceMeters ??
        widget.match.distanceMeters;

    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          _TurnPanel(
            color: widget.disasterType.color,
            shelterName: widget.match.shelter.name,
            step: update?.nextStep ?? _firstTurn(plan),
            distanceToStep:
                update?.distanceToNextStepMeters ?? _firstTurnDistance(plan),
            message:
                _error ??
                (plan == null
                    ? 'ルートを計算しています…'
                    : (update?.hasArrived ?? false)
                    ? '到着しました'
                    : null),
          ),
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: BeaconMap(
                    position: update?.position,
                    pins: [widget.match.shelter.location],
                    route: plan?.main.points ?? const [],
                    alternativeRoutes: [
                      for (final r
                          in plan?.alternatives ?? const <EvacuationRoute>[])
                        r.points,
                    ],
                    routeColor: widget.disasterType.color,
                  ),
                ),
                if (update?.isOffRoute ?? false)
                  const Positioned(
                    left: AppSpace.screen,
                    right: AppSpace.screen,
                    top: AppSpace.m,
                    child: NoticeBox.caution('ルートから外れています。ルートを作り直しています'),
                  ),
                // 地図の左下の「出典：国土地理院」を隠さない高さに置く
                Positioned(
                  left: AppSpace.screen,
                  right: AppSpace.screen,
                  bottom: AppSpace.xxl,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_shelterCaution != null)
                        NoticeBox.caution(_shelterCaution!),
                      if (plan != null && plan.main.warnings.isNotEmpty) ...[
                        const SizedBox(height: AppSpace.s),
                        NoticeBox.info(plan.main.warnings.join('\n')),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          _BottomSheet(
            remainingMeters: remaining,
            muted: _muted,
            lastAnnouncement: _lastAnnouncement,
            onToggleMute: _toggleMute,
            onEnd: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }

  /// 歩き出す前に見せる、最初の曲がり角（無ければ到着）
  static RouteStep? _firstTurn(RoutePlan? plan) => plan?.main.steps[1];

  static double? _firstTurnDistance(RoutePlan? plan) =>
      plan?.main.steps.first.distanceMeters;
}

//// 上の帯：次の曲がり角を大きく（例：50m先 左折）と、行き先。色はその災害の色。
class _TurnPanel extends StatelessWidget {
  const _TurnPanel({
    required this.color,
    required this.shelterName,
    required this.step,
    required this.distanceToStep,
    this.message,
  });

  final Color color;
  final String shelterName;
  final RouteStep? step;
  final double? distanceToStep;
  final String? message;

  static IconData _icon(Maneuver m) => switch (m) {
    Maneuver.depart => Icons.straight,
    Maneuver.slightLeft => Icons.turn_slight_left,
    Maneuver.left => Icons.turn_left,
    Maneuver.slightRight => Icons.turn_slight_right,
    Maneuver.right => Icons.turn_right,
    Maneuver.uTurn => Icons.u_turn_left,
    Maneuver.arrive => Icons.flag,
  };

  /// 「50m先」：10m単位に丸める
  static String _ahead(double meters) {
    if (meters >= 1000) return '${formatDistance(meters)}先';
    final rounded = ((meters / 10).round() * 10).clamp(10, 990);
    return '${rounded}m先';
  }

  @override
  Widget build(BuildContext context) {
    const white = TextStyle(color: Colors.white, fontWeight: FontWeight.w700);
    final s = step;
    final d = distanceToStep;
    return Container(
      width: double.infinity,
      color: color,
      padding: EdgeInsets.fromLTRB(
        AppSpace.screen,
        MediaQuery.paddingOf(context).top + AppSpace.l,
        AppSpace.screen,
        AppSpace.xl,
      ),
      child: Row(
        children: [
          // 曲がる向きの矢印（文字でも「左折」などと出す）
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(AppRadius.card),
            ),
            child: s == null
                ? null
                : Icon(_icon(s.maneuver), color: Colors.white, size: 56),
          ),
          const SizedBox(width: AppSpace.l),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (message != null)
                  Text(
                    message!,
                    style: white.copyWith(fontSize: AppFontSize.title),
                  )
                else if (s != null && d != null)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          _ahead(d),
                          style: white.copyWith(fontSize: AppFontSize.display),
                        ),
                        const SizedBox(width: AppSpace.m),
                        Text(
                          s.maneuver.label,
                          style: white.copyWith(
                            fontSize: AppFontSize.emergency,
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: AppSpace.s),
                Row(
                  children: [
                    AppIcon.direction.build(width: 16, height: 20),
                    const SizedBox(width: AppSpace.s),
                    Flexible(
                      child: Text(
                        shelterName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: AppFontSize.label,
                        ),
                      ),
                    ),
                    const Text(
                      'へ',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: AppFontSize.label,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 下のパネル：残り時間（徒歩）・残りの距離・到着予定、音声案内、案内を終了
class _BottomSheet extends StatelessWidget {
  const _BottomSheet({
    required this.remainingMeters,
    required this.muted,
    required this.lastAnnouncement,
    required this.onToggleMute,
    required this.onEnd,
  });

  final double remainingMeters;
  final bool muted;
  final String? lastAnnouncement;
  final VoidCallback onToggleMute;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    const sub = TextStyle(color: AppColors.textSub, fontSize: AppFontSize.body);
    final remainingTime = Duration(
      seconds: (remainingMeters / evacuationWalkingSpeed).round(),
    );
    final eta = DateTime.now().add(remainingTime);
    final etaText = '${eta.hour}:${eta.minute.toString().padLeft(2, '0')}';

    return Container(
      padding: EdgeInsets.fromLTRB(
        AppSpace.screen,
        AppSpace.l,
        AppSpace.screen,
        MediaQuery.paddingOf(context).bottom + AppSpace.l,
      ),
      decoration: const BoxDecoration(
        color: AppColors.background,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 残り時間（大きく）と、残りの距離・到着予定
          Wrap(
            spacing: AppSpace.l,
            runSpacing: AppSpace.xs,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              Text(
                '徒歩${formatDuration(remainingTime)}',
                style: const TextStyle(
                  fontSize: AppFontSize.display,
                  fontWeight: FontWeight.w700,
                  color: AppColors.text,
                ),
              ),
              Text('残り ${formatDistance(remainingMeters)}', style: sub),
              Text('到着予定 $etaText', style: sub),
            ],
          ),
          const SizedBox(height: AppSpace.l),
          Container(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.l,
              AppSpace.m,
              AppSpace.m,
              AppSpace.m,
            ),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        muted ? '音声案内 OFF' : '音声案内 ON',
                        style: const TextStyle(
                          fontSize: AppFontSize.label,
                          fontWeight: FontWeight.w700,
                          color: AppColors.text,
                        ),
                      ),
                      if (lastAnnouncement case final a?) ...[
                        const SizedBox(height: AppSpace.xs),
                        Text(
                          a,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: sub,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: AppSpace.m),
                // 音を消す／出す（紺。赤は「危険」だけに使う）
                Material(
                  color: AppColors.navyTint,
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    onTap: onToggleMute,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: 80,
                        minHeight: 64,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpace.s),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              muted ? Icons.volume_up : Icons.volume_off,
                              color: AppColors.navy,
                            ),
                            const SizedBox(height: AppSpace.xs),
                            Text(
                              muted ? '音を出す' : '消音',
                              style: const TextStyle(
                                color: AppColors.navy,
                                fontSize: AppFontSize.body,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.l),
          Center(
            child: BeaconButton(
              label: '案内を終了',
              icon: Icons.close,
              kind: BeaconButtonKind.sub,
              onPressed: onEnd,
            ),
          ),
        ],
      ),
    );
  }
}
