import 'dart:async';

import 'package:flutter/material.dart';

import '../models/disaster_type.dart';
import '../services/services.dart';
import '../services/shelter_finder.dart';
import '../theme/app_colors.dart';
import '../widgets/app_icon.dart';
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
    final location = Services.location;
    final plan = _plan;
    if (speedup == null || location is! FakeLocationService || plan == null) {
      return;
    }
    location.simulateWalk(plan.main.points, speedup: speedup);
  }

  void _stopDemoWalk() {
    final location = Services.location;
    if (location is FakeLocationService) location.stopWalk();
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
            message: _error ?? (plan == null ? 'ルートを計算しています…' : null),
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
                    left: 16,
                    right: 16,
                    top: 12,
                    child: NoticeBox.caution('ルートから外れています。ルートを作り直しています'),
                  ),
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 12,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_shelterCaution != null)
                        NoticeBox.caution(_shelterCaution!),
                      if (plan != null && plan.main.warnings.isNotEmpty) ...[
                        const SizedBox(height: 6),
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

/// 上の帯：次の曲がり角を大きく（例：50m先 左折）と、行き先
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
    const white = TextStyle(color: Colors.white);
    final s = step;
    final d = distanceToStep;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        18,
        MediaQuery.paddingOf(context).top + 16,
        16,
        20,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.71),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
      ),
      child: Row(
        children: [
          Container(
            width: 90,
            height: 90,
            color: Colors.white.withValues(alpha: 0.25),
            child: s == null
                ? null
                : Icon(_icon(s.maneuver), color: Colors.white, size: 60),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (message != null)
                  Text(message!, style: white.copyWith(fontSize: 22))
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
                          style: white.copyWith(
                            fontSize: 43,
                            letterSpacing: 4.3,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          s.maneuver.label,
                          style: white.copyWith(
                            fontSize: 32,
                            letterSpacing: 3.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    AppIcon.direction.build(width: 20, height: 26),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        shelterName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.76),
                          fontSize: 24,
                          letterSpacing: 2.4,
                        ),
                      ),
                    ),
                    Text(
                      'へ',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.76),
                        fontSize: 24,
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

/// 下のシート：残り時間・距離・到着予定、音声案内、案内を終了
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
    const grey = TextStyle(
      color: Color(0xFF595858),
      fontSize: 16,
      letterSpacing: 2.4,
    );
    final remainingTime = Duration(
      seconds: (remainingMeters / evacuationWalkingSpeed).round(),
    );
    final eta = DateTime.now().add(remainingTime);
    final etaText = '${eta.hour}:${eta.minute.toString().padLeft(2, '0')}';

    return Container(
      padding: EdgeInsets.fromLTRB(
        21,
        12,
        21,
        MediaQuery.paddingOf(context).bottom + 12,
      ),
      decoration: const BoxDecoration(
        color: Color(0xFFE4E4E4),
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 131,
              height: 10,
              decoration: BoxDecoration(
                color: const Color(0xFF9C9C9C),
                borderRadius: BorderRadius.circular(30),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  formatDuration(remainingTime),
                  style: const TextStyle(fontSize: 36, letterSpacing: 5.4),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '残り ${formatDistance(remainingMeters)}',
                        style: grey,
                      ),
                    ),
                    Expanded(child: Text('到着予定 $etaText', style: grey)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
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
                          fontSize: 16,
                          letterSpacing: 1.6,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        lastAnnouncement ?? '',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppColors.textSub,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Material(
                  color: const Color(0xA8D1D1D1),
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: onToggleMute,
                    child: SizedBox(
                      width: 101,
                      height: 74,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            muted ? Icons.volume_up : Icons.volume_off,
                            color: const Color(0xFFFF5F62),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            muted ? '音を出す' : '消音',
                            style: const TextStyle(
                              color: Color(0xFFFF5F62),
                              fontSize: 16,
                              letterSpacing: 1.6,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Center(
            child: OutlinedButton(
              onPressed: onEnd,
              child: const Text('× 案内を終了'),
            ),
          ),
        ],
      ),
    );
  }
}
