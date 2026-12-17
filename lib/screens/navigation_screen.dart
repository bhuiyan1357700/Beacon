import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:vibration/vibration.dart';

import '../data/app_settings.dart';
import '../data/shelter_repository.dart';
import '../data/user_profile.dart';
import '../models/blocked_area.dart';
import '../models/disaster_type.dart';
import '../models/shelter.dart';
import '../mono/mono_theme.dart';
import '../mono/mono_widgets.dart';
import '../services/personal_advice.dart';
import '../services/services.dart';
import '../services/shelter_finder.dart';
import '../services/trial_tour.dart';
import '../widgets/area_pack_offer.dart';
import '../widgets/beacon_map.dart';
import '../widgets/trial_coach.dart';
import 'arrival_screen.dart';

/// 避難所までの道案内画面。Figma「ナビ v2」。
///
/// 1. 現在地から避難所までのルートを計算する（Services.routes）
/// 2. 現在地が動くたびに案内を更新する（GuidanceSession）
/// 3. 案内の文を読み上げる（Services.speech）。「消音」で止められる
/// 4. ルートから外れたら、今いる場所からルートを作り直す
/// 5. 「この道は通れない」を押すと、すぐ先の道をさけて、ルートを作り直す
/// 6. 着いたら到着画面へ
///
/// 道のデータが無い地域（今は神戸市の外）では、ルートの代わりに
/// 避難所の方角を指す矢印と、まっすぐの距離で案内する（コンパスの案内）。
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

  /// 声で読み上げないか。設定の「音声案内」が OFF なら、はじめから消音
  bool _muted = !AppSettings.instance.voiceGuidance;
  bool _rerouting = false;
  bool _arrived = false;
  bool _showMap = false;

  /// 「この道は通れない」を押した所。案内を終えるまで、どのルートでも通らない
  final _blocked = <BlockedArea>[];

  /// 「この道は通れない」の結果（例：回り道で約120m 長くなる）
  String? _blockedMessage;

  /// ルート計算の番号。あとから始めた計算があれば、前の結果は使わない
  int _planRequest = 0;

  /// コンパスの案内（道のデータが無い地域）。null ならふつうのルート案内
  CompassGuidance? _compass;
  CompassUpdate? _compassUpdate;
  double? _heading;
  StreamSubscription<double?>? _headings;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _positions?.cancel();
    _headings?.cancel();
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
    } on NoRoadDataException {
      _startCompass();
    } on RouteNotFoundException catch (e) {
      _fail('ルートが見つかりません（${e.message}）');
    }
  }

  /// ルートを作って使う。先に画面が閉じたか、別の計算が始まっていたら使わずに false
  Future<bool> _planFrom(GeoPoint from) async {
    final request = ++_planRequest;
    final plan = await Services.routes.planRoute(
      from: from,
      to: widget.match.shelter,
      disasterType: widget.disasterType,
      blocked: [..._blocked],
    );
    if (!mounted || request != _planRequest) return false;
    setState(() {
      _plan = plan;
      _session = GuidanceSession(plan.main);
      _update = null;
    });
    return true;
  }

  /// 道のデータが無い → 方角と距離で案内する
  Future<void> _startCompass() async {
    if (!mounted) return;
    setState(() => _compass = CompassGuidance(widget.match.shelter.location));
    _headings = Services.heading.headings().listen((h) {
      if (mounted && h != null) setState(() => _heading = h);
    });
    try {
      _onPosition(await Services.location.currentPosition());
      _positions = Services.location.watchPosition().listen(_onPosition);
    } on LocationUnavailableException {
      _fail('現在地がわかりません。位置情報をオンにしてください');
    }
  }

  /// 道のデータを入れたので、コンパスの案内をやめて、道に沿ったルートで案内し直す
  Future<void> _restartWithRoads() async {
    await _positions?.cancel();
    await _headings?.cancel();
    if (!mounted) return;
    setState(() {
      _compass = null;
      _compassUpdate = null;
      _arrived = false;
      _error = null;
    });
    await _start();
  }

  void _onCompassPosition(CompassGuidance compass, GeoPoint position) {
    final update = compass.update(position);
    setState(() => _compassUpdate = update);
    _say(update.announcement);
    if (update.hasArrived && !_arrived) {
      _arrived = true;
      Future<void>.delayed(const Duration(seconds: 2), _openArrival);
    }
  }

  void _say(String? text) {
    if (text == null) return;
    _lastAnnouncement = text;
    if (!_muted) Services.speech.speak(text);
    // 耳が聞こえにくい人には、振動でも知らせる（消音のときも）
    if (PersonalAdvice(UserProfile.instance).vibrateGuidance) _buzz();
  }

  static Future<void> _buzz() async {
    try {
      await Vibration.vibrate(pattern: const [0, 400, 200, 400]);
    } on Object {
      // 振動できない端末・テストでは何もしない
    }
  }

  void _fail(String message) {
    if (mounted) setState(() => _error = message);
  }

  void _onPosition(GeoPoint position, {String prefix = ''}) {
    if (_compass case final compass?) {
      if (!_arrived) _onCompassPosition(compass, position);
      return;
    }
    final session = _session;
    if (session == null || _arrived) return;
    final update = session.update(position);
    setState(() => _update = update);

    final announcement = update.announcement;
    _say(announcement == null ? null : '$prefix$announcement');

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

  /// この道は通れない → ルートのすぐ先をさけて、今いる場所からルートを作り直す。
  ///
  /// 約30m 先を中心に、半径20m を通れないことにする（目の前の道と、そのとなりの歩道）。
  /// 避難所がもっと近いときは、今いる場所や避難所をふくまないよう小さくする。
  Future<void> _blockAhead() async {
    final session = _session;
    if (session == null || _arrived) return;
    final ahead = math.min(30.0, session.remainingMeters / 2);
    final area = BlockedArea(
      session.pointAhead(ahead),
      math.min(20.0, ahead * 2 / 3),
    );
    final before = session.remainingMeters;
    setState(() => _blocked.add(area));
    await _replanBlocked(
      prefix: '通れない道をさけます。',
      done: () {
        final longer = _session!.remainingMeters - before;
        return longer < 10
            ? '通れない道をさけて案内しています'
            : '通れない道をさけて案内しています（約${formatDistance(longer)} 長くなります）';
      },
      failed: () {
        _blocked.remove(area);
        _say('ほかの道が見つかりません');
        return 'ほかの道が見つかりません。むりに通らず、案内を終了して別の避難所を選ぶか、'
            '周りの人の指示を確かめてください';
      },
    );
  }

  /// 押しまちがい → 最後に知らせた場所を、通れることに戻す
  Future<void> _undoBlocked() async {
    if (_blocked.isEmpty || _arrived) return;
    final area = _blocked.last;
    setState(() => _blocked.remove(area));
    await _replanBlocked(
      done: () => _blocked.isEmpty ? null : '通れない道をさけて案内しています',
      failed: () {
        _blocked.add(area);
        return 'ルートを作り直せませんでした';
      },
    );
  }

  Future<void> _replanBlocked({
    String prefix = '',
    required String? Function() done,
    required String Function() failed,
  }) async {
    final here = _update?.position ?? _plan!.main.points.first;
    try {
      if (!await _planFrom(here)) return;
      setState(() => _blockedMessage = done());
      // 止まっていても、新しい案内をすぐに出す
      _onPosition(here, prefix: prefix);
      _startDemoWalk();
    } on RouteNotFoundException {
      if (mounted) setState(() => _blockedMessage = failed());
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
    if (_compass != null) return _buildCompass(context);
    final plan = _plan;
    final update = _update;
    final remaining =
        update?.remainingDistanceMeters ??
        plan?.main.distanceMeters ??
        widget.match.distanceMeters;
    final step = update?.nextStep ?? _firstTurn(plan);
    final toStep = update?.distanceToNextStepMeters ?? _firstTurnDistance(plan);
    final message =
        _error ??
        (plan == null
            ? 'ルートを計算しています…'
            : (update?.hasArrived ?? false)
            ? '到着しました'
            : null);

    // 次の次の案内（うすく出す）
    RouteStep? after;
    if (plan != null && step != null) {
      final i = plan.main.steps.indexOf(step);
      if (i >= 0 && i + 1 < plan.main.steps.length) {
        after = plan.main.steps[i + 1];
      }
    }

    // 道案内はいつも緊急モード（暗いテーマ）
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Theme(
        data: Mono.emergencyTheme,
        child: Scaffold(
          body: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Mono.side,
                    12,
                    Mono.side,
                    0,
                  ),
                  child: Row(
                    children: [
                      MonoRoundButton(
                        icon: step == null
                            ? Icons.navigation
                            : _icon(step.maneuver),
                        label: step?.maneuver.label ?? '案内',
                        dark: true,
                      ),
                      const Spacer(),
                      MonoToggle(
                        labels: const ['案内', '地図'],
                        selected: _showMap ? 1 : 0,
                        onChanged: (i) => setState(() => _showMap = i == 1),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: _showMap
                      ? Padding(
                          padding: const EdgeInsets.fromLTRB(
                            Mono.side,
                            16,
                            Mono.side,
                            0,
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(Mono.radius),
                            child: BeaconMap(
                              position: update?.position,
                              pins: [widget.match.shelter.location],
                              route: plan?.main.points ?? const [],
                              alternativeRoutes: [
                                for (final r
                                    in plan?.alternatives ??
                                        const <EvacuationRoute>[])
                                  r.points,
                              ],
                              blocked: [for (final b in _blocked) b.center],
                              routeColor: Mono.red,
                            ),
                          ),
                        )
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(
                            Mono.side,
                            8,
                            Mono.side,
                            16,
                          ),
                          children: [
                            const TrialCoach(step: TrialStep.navigate),
                            if (message != null)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 24,
                                ),
                                child: Text(
                                  message,
                                  style: Mono.text(
                                    44,
                                    weight: 500,
                                    height: 1.1,
                                  ),
                                ),
                              )
                            else if (step != null && toStep != null)
                              _TurnBlock(
                                meters: toStep,
                                step: step,
                                after: after,
                              ),
                            const SizedBox(height: 8),
                            _RemainingBlock(remainingMeters: remaining),
                            const SizedBox(height: 20),
                            Text(
                              widget.match.shelter.name,
                              style: Mono.text(46, weight: 500, height: 1.08),
                            ),
                            const SizedBox(height: 16),
                            if (_lastAnnouncement case final a?)
                              MonoNote(a, icon: Icons.volume_up_outlined),
                            if (update?.isOffRoute ?? false) ...[
                              const SizedBox(height: 8),
                              const MonoNote(
                                'ルートから外れています。ルートを作り直しています',
                                icon: Icons.warning_amber_rounded,
                              ),
                            ],
                            if (_shelterCaution case final c?) ...[
                              const SizedBox(height: 8),
                              MonoNote(c, icon: Icons.warning_amber_rounded),
                            ],
                            if (plan != null &&
                                plan.main.warnings.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              MonoNote(plan.main.warnings.join('\n')),
                            ],
                            // 小さな地図（押すと大きな地図に切り替え）
                            const SizedBox(height: 20),
                            GestureDetector(
                              onTap: () => setState(() => _showMap = true),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  Mono.radius,
                                ),
                                child: SizedBox(
                                  height: 260,
                                  child: IgnorePointer(
                                    child: BeaconMap(
                                      position: update?.position,
                                      pins: [widget.match.shelter.location],
                                      route: plan?.main.points ?? const [],
                                      blocked: [
                                        for (final b in _blocked) b.center,
                                      ],
                                      routeColor: Mono.red,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
                if (plan != null && _error == null && !_arrived)
                  _BlockedBar(
                    message: _blockedMessage,
                    onBlocked: _blockAhead,
                    onUndo: _blocked.isEmpty ? null : _undoBlocked,
                  ),
                _bottomButtons(context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 下のボタン（消音・案内を終了・地図）
  Widget _bottomButtons(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      // 文字を大きくした小さな画面では、はみ出さないよう全体を少し小さくする
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            MonoRoundButton(
              icon: _muted ? Icons.volume_off : Icons.volume_up,
              label: _muted ? '音を出す' : '消音',
              caption: _muted ? '音声案内 OFF' : '音声案内 ON',
              onTap: _toggleMute,
            ),
            const SizedBox(width: 8),
            MonoRoundButton(
              icon: Icons.close,
              label: '案内を終了',
              caption: '終了',
              dark: true,
              size: 64,
              onTap: () => Navigator.of(context).pop(),
            ),
            const SizedBox(width: 8),
            MonoRoundButton(
              icon: _showMap ? Icons.notes : Icons.public,
              label: _showMap ? '案内' : '地図',
              caption: _showMap ? '案内を見る' : '地図を見る',
              onTap: () => setState(() => _showMap = !_showMap),
            ),
          ],
        ),
      ),
    ),
  );

  /// コンパスの案内の画面：避難所の方を指す大きな矢印と、まっすぐの距離
  Widget _buildCompass(BuildContext context) {
    final update = _compassUpdate;
    final shelter = widget.match.shelter;
    final meters = update?.distanceMeters ?? widget.match.distanceMeters;
    final heading = _heading;
    // 矢印の向き：スマートフォンの向きが分かれば、それに合わせて回す。分からなければ北が上
    final turn = update == null ? 0.0 : update.bearing - (heading ?? 0);
    final message =
        _error ??
        (update == null
            ? '現在地を確かめています…'
            : update.hasArrived
            ? '到着しました'
            : null);
    final map = BeaconMap(
      position: update?.position,
      pins: [shelter.location],
      routeColor: Mono.red,
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Theme(
        data: Mono.emergencyTheme,
        child: Scaffold(
          body: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Mono.side,
                    12,
                    Mono.side,
                    0,
                  ),
                  child: Row(
                    children: [
                      const MonoRoundButton(
                        icon: Icons.explore_outlined,
                        label: 'コンパス',
                        dark: true,
                      ),
                      const Spacer(),
                      MonoToggle(
                        labels: const ['案内', '地図'],
                        selected: _showMap ? 1 : 0,
                        onChanged: (i) => setState(() => _showMap = i == 1),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: _showMap
                      ? Padding(
                          padding: const EdgeInsets.fromLTRB(
                            Mono.side,
                            16,
                            Mono.side,
                            0,
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(Mono.radius),
                            child: map,
                          ),
                        )
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(
                            Mono.side,
                            8,
                            Mono.side,
                            16,
                          ),
                          children: [
                            if (message != null)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 24,
                                ),
                                child: Text(
                                  message,
                                  style: Mono.text(
                                    44,
                                    weight: 500,
                                    height: 1.1,
                                  ),
                                ),
                              )
                            else if (update != null)
                              _CompassBlock(
                                turnDegrees: turn,
                                meters: meters,
                                direction: update.directionName,
                                northUp: heading == null,
                              ),
                            const SizedBox(height: 8),
                            _RemainingBlock(
                              remainingMeters: meters,
                              straight: true,
                            ),
                            const SizedBox(height: 20),
                            Text(
                              shelter.name,
                              style: Mono.text(46, weight: 500, height: 1.08),
                            ),
                            const SizedBox(height: 16),
                            if (_lastAnnouncement case final a?) ...[
                              MonoNote(a, icon: Icons.volume_up_outlined),
                              const SizedBox(height: 8),
                            ],
                            const MonoNote(
                              'この地域は道のデータが無いため、まっすぐの方角と距離だけを案内しています。'
                              '川・線路・海などで まっすぐ進めないことがあります。'
                              '案内板や、周りの人の指示も確かめてください。',
                              icon: Icons.warning_amber_rounded,
                            ),
                            // 電波があれば、この地域の道のデータを入れて、道に沿った案内に切り替えられる
                            if (update != null) ...[
                              const SizedBox(height: 12),
                              AreaPackOffer(
                                point: update.position,
                                dark: true,
                                onInstalled: _restartWithRoads,
                              ),
                            ],
                            if (_shelterCaution case final c?) ...[
                              const SizedBox(height: 8),
                              MonoNote(c, icon: Icons.warning_amber_rounded),
                            ],
                            if (shelter.source == ShelterSource.gsi) ...[
                              const SizedBox(height: 8),
                              const MonoNote(gsiShelterNotice),
                            ],
                            const SizedBox(height: 20),
                            GestureDetector(
                              onTap: () => setState(() => _showMap = true),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  Mono.radius,
                                ),
                                child: SizedBox(
                                  height: 260,
                                  child: IgnorePointer(child: map),
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
                _bottomButtons(context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static IconData _icon(Maneuver m) => switch (m) {
    Maneuver.depart => Icons.straight,
    Maneuver.slightLeft => Icons.turn_slight_left,
    Maneuver.left => Icons.turn_left,
    Maneuver.slightRight => Icons.turn_slight_right,
    Maneuver.right => Icons.turn_right,
    Maneuver.uTurn => Icons.u_turn_left,
    Maneuver.arrive => Icons.flag,
  };

  /// 歩き出す前に見せる、最初の曲がり角（無ければ到着）
  static RouteStep? _firstTurn(RoutePlan? plan) => plan?.main.steps[1];

  static double? _firstTurnDistance(RoutePlan? plan) =>
      plan?.main.steps.first.distanceMeters;
}

/// 次の曲がり角：とても大きな距離と、曲がり方（参考：大きな時刻と、回る秒の数字）。
/// 曲がり方は、上下に前後の案内をうすく並べる。
class _TurnBlock extends StatelessWidget {
  const _TurnBlock({
    required this.meters,
    required this.step,
    required this.after,
  });

  final double meters;
  final RouteStep step;
  final RouteStep? after;

  @override
  Widget build(BuildContext context) {
    final String number;
    final String unit;
    if (meters >= 1000) {
      number = (meters / 1000).toStringAsFixed(1);
      unit = 'km先';
    } else {
      number = '${((meters / 10).round() * 10).clamp(10, 990)}';
      unit = 'm先';
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              number,
              style: Mono.text(150, weight: 600, height: 0.95),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(unit, style: Mono.text(24, weight: 500)),
              const SizedBox(height: 6),
              Text(step.maneuver.label, style: Mono.text(34, weight: 600)),
              if (after != null)
                Text(
                  'その後 ${after!.maneuver.label}',
                  style: Mono.text(20, weight: 600, color: _c.faint),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 「この道は通れない」のボタンと、その結果・取り消し
class _BlockedBar extends StatelessWidget {
  const _BlockedBar({
    required this.message,
    required this.onBlocked,
    required this.onUndo,
  });

  final String? message;
  final VoidCallback onBlocked;

  /// null なら「取り消す」を出さない
  final VoidCallback? onUndo;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(Mono.side, 10, Mono.side, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (message case final m?)
            Row(
              children: [
                Expanded(child: MonoNote(m, icon: Icons.alt_route)),
                if (onUndo != null)
                  TextButton(
                    onPressed: onUndo,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(64, 48),
                      foregroundColor: _c.ink,
                    ),
                    child: Text(
                      '取り消す',
                      style: Mono.text(15, weight: 600, color: _c.ink),
                    ),
                  ),
              ],
            ),
          if (message != null) const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: onBlocked,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              foregroundColor: _c.ink,
              side: BorderSide(color: _c.ink, width: 1.5),
              shape: const StadiumBorder(),
            ),
            icon: const Icon(Icons.block, size: 22),
            label: Text(
              'この道は通れない',
              style: Mono.text(18, weight: 600, color: _c.ink),
            ),
          ),
        ],
      ),
    );
  }
}

/// 避難所の方を指す大きな矢印と、まっすぐの距離
class _CompassBlock extends StatelessWidget {
  const _CompassBlock({
    required this.turnDegrees,
    required this.meters,
    required this.direction,
    required this.northUp,
  });

  /// 矢印を回す角度（上から時計回り）
  final double turnDegrees;
  final double meters;

  /// 方角の名前（例：北東）
  final String direction;

  /// スマートフォンの向きが分からず、北を上にして出しているか
  final bool northUp;

  @override
  Widget build(BuildContext context) {
    final number = meters >= 1000
        ? (meters / 1000).toStringAsFixed(1)
        : '${((meters / 10).round() * 10).clamp(10, 990)}';
    final unit = meters >= 1000 ? 'km' : 'm';
    return Semantics(
      label: '避難所は$directionの方向、まっすぐ$number$unit',
      excludeSemantics: true,
      child: Row(
        children: [
          Transform.rotate(
            angle: turnDegrees * math.pi / 180,
            child: Icon(Icons.navigation, size: 140, color: Mono.red),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: number,
                          style: Mono.text(96, weight: 600, height: 0.95),
                        ),
                        TextSpan(
                          text: ' $unit',
                          style: Mono.text(24, weight: 500),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text('$directionの方向', style: Mono.text(30, weight: 600)),
                if (northUp)
                  Text(
                    '北が上（コンパスが使えません）',
                    style: Mono.text(14, color: _c.faint),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 残りの距離・時間・到着予定（参考：日の出・日の入りの小さな2行）
class _RemainingBlock extends StatelessWidget {
  const _RemainingBlock({required this.remainingMeters, this.straight = false});

  final double remainingMeters;

  /// まっすぐの距離（コンパスの案内）か。実際に歩く距離はもっと長い
  final bool straight;

  @override
  Widget build(BuildContext context) {
    final time = Duration(seconds: (remainingMeters / walkingSpeed).round());
    final eta = DateTime.now().add(time);
    final etaText = '${eta.hour}:${eta.minute.toString().padLeft(2, '0')}';
    // 文字を大きくしても はみ出さないよう、入りきらなければ次の行へ
    return Wrap(
      spacing: 16,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.directions_walk, size: 18, color: _c.ink),
            const SizedBox(width: 6),
            Text(
              straight
                  ? 'まっすぐ ${formatDistance(remainingMeters)}'
                  : '残り ${formatDistance(remainingMeters)}',
              style: Mono.text(16, weight: 500),
            ),
          ],
        ),
        Text(
          straight
              ? '歩く距離は、これより長くなります'
              : '徒歩${formatDuration(time)} ・ 到着予定 $etaText',
          style: Mono.text(16, color: _c.sub),
        ),
      ],
    );
  }
}

/// 緊急モードの色（この画面はいつも緊急モードの暗いテーマ）
const _c = MonoColors.dark;
