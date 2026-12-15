import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/shelter_repository.dart';
import '../data/user_profile.dart';
import '../models/disaster_type.dart';
import '../models/shelter.dart';
import '../mono/mono_theme.dart';
import '../mono/mono_widgets.dart';
import '../services/personal_advice.dart';
import '../services/services.dart';
import '../services/shelter_finder.dart';
import '../services/trial_tour.dart';
import '../widgets/beacon_map.dart';
import '../widgets/trial_coach.dart';
import 'alarm_screen.dart';
import 'navigation_screen.dart';
import 'send_safe_screen.dart';

/// 緊急モード（Beacon Mono）。
///
/// - とても大きな「地震の / 警報」と、想定の警報（体験のとき）
/// - 今やること
/// - 白黒の地図に赤いルート。いちばん近い避難所は黒いカード
/// - ほかの避難所
class EmergencyScreen extends StatefulWidget {
  const EmergencyScreen({
    super.key,
    required this.disasterType,
    this.practice = true,
  });

  final DisasterType disasterType;
  final bool practice;

  @override
  State<EmergencyScreen> createState() => _EmergencyScreenState();
}

class _EmergencyScreenState extends State<EmergencyScreen> {
  GeoPoint? _here;
  List<ShelterMatch> _matches = const [];
  EvacuationRoute? _route;

  DisasterType get _type => widget.disasterType;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    GeoPoint here;
    try {
      here = await Services.location.currentPosition();
    } on LocationUnavailableException {
      here = demoLocation;
    }
    // 起動してすぐだと、全国の避難所をまだ読んでいることがある（1秒ほど）
    await ShelterRepository.nationwideReady;
    final matches = ShelterFinder(ShelterRepository.shelters)
        .nearestFor(_type, here.latitude, here.longitude, limit: 3);
    if (!mounted) return;
    setState(() {
      _here = here;
      _matches = matches;
    });
    if (matches.isEmpty) return;
    try {
      final plan = await Services.routes.planRoute(
        from: here,
        to: matches.first.shelter,
        disasterType: _type,
      );
      if (mounted) setState(() => _route = plan.main);
    } on RouteNotFoundException {
      // ルートが無くても、直線距離で案内できる
    }
  }

  void _guideTo(ShelterMatch m) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => NavigationScreen(match: m, disasterType: _type),
    ),
  );

  static String _scenario(DisasterType t) => switch (t) {
    DisasterType.earthquake => '震度6強',
    DisasterType.tsunami => '大津波警報',
    DisasterType.flood => '氾濫危険情報',
    DisasterType.landslide => '土砂災害警戒情報',
    DisasterType.stormSurge => '高潮警報',
    DisasterType.fire => '大規模火災',
    DisasterType.inlandFlood => '浸水害警報',
    DisasterType.volcano => '噴火警報',
  };

  static String _action(DisasterType t) => switch (t) {
    DisasterType.earthquake => 'まず身を守ってください。揺れが収まったら避難所へ向かいましょう。',
    DisasterType.tsunami => '海岸や川から離れ、ただちに高い場所や津波避難ビルへ逃げてください。',
    DisasterType.flood => '川の様子を見に行かず、浸水する前に安全な避難所へ移動してください。',
    DisasterType.landslide => '山や崖の近くから離れ、早めに安全な避難所へ移動してください。',
    DisasterType.stormSurge => '海抜の低い場所や地下から離れ、建物の高い階や避難所へ移動してください。',
    DisasterType.fire => '煙を吸わないよう姿勢を低くし、風上にある広い避難場所へ逃げてください。',
    DisasterType.inlandFlood => '道路の冠水に注意し、マンホールや側溝に近づかず避難してください。',
    DisasterType.volcano => '噴石や火山灰から頭を守り、頑丈な建物や避難所へ避難してください。',
  };

  @override
  Widget build(BuildContext context) {
    final primary = _matches.isEmpty ? null : _matches.first;
    final route = _route;
    final typeNote = ShelterRepository.typeNoteFor(_type, primary?.shelter);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Theme(
        data: Mono.emergencyTheme,
        child: Scaffold(
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(Mono.side, 12, Mono.side, 32),
              children: [
                Row(
                  children: [
                    MonoRoundButton(
                      icon: Icons.arrow_back,
                      label: '戻る',
                      onTap: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 12),
                    // 文字を大きくしたときは、札の中で折り返す
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            // 体験はその災害の色、本番は赤
                            color: widget.practice ? _type.color : Mono.red,
                            borderRadius: BorderRadius.circular(
                              Mono.radiusSmall,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.warning_rounded,
                                size: 16,
                                color: Mono.white,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  widget.practice
                                      ? '体験 ・ ${_scenario(_type)}（想定）'
                                      : '避難してください',
                                  style: Mono.text(
                                    13,
                                    weight: 500,
                                    color: widget.practice
                                        ? _c.onInk
                                        : Mono.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                const TrialCoach(step: TrialStep.alert),
                Text(
                  '${_type.shortLabel}の\n警報',
                  style: Mono.text(64, weight: 500, height: 1.02),
                ),
                const SizedBox(height: 20),
                Text('今やること', style: Mono.text(13, color: _c.sub)),
                const SizedBox(height: 6),
                Text(
                  _action(_type),
                  style: Mono.text(20, weight: 500, height: 1.5),
                ),
                // 「あなたについて」に答えていれば、その人への注意
                for (final note in PersonalAdvice(
                  UserProfile.instance,
                ).alertNotes) ...[
                  const SizedBox(height: 10),
                  MonoNote(note, icon: Icons.person_outline),
                ],
                const SizedBox(height: 24),
                if (primary != null) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(Mono.radius),
                    child: SizedBox(
                      height: 340,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: IgnorePointer(
                              child: BeaconMap(
                                position: _here,
                                pins: [primary.shelter.location],
                                route: route?.points ?? const [],
                                routeColor: Mono.red,
                              ),
                            ),
                          ),
                          Positioned(
                            left: 12,
                            right: 12,
                            bottom: 30,
                            child: _PrimaryCard(
                              match: primary,
                              routeMeters: route?.distanceMeters,
                              onTap: () => _guideTo(primary),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (primary.caution) ...[
                    const SizedBox(height: 12),
                    MonoNote(
                      primary.shelter.note.isEmpty
                          ? '${_type.shortLabel}のときは注意して利用してください'
                          : primary.shelter.note,
                      icon: Icons.warning_amber_rounded,
                    ),
                  ],
                  const SizedBox(height: 14),
                  _BlackPill(label: 'ここまで案内する', onTap: () => _guideTo(primary)),
                ] else if (_here == null)
                  MonoCard(
                    child: Row(
                      children: [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: _c.ink,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            '近くの避難所を探しています…',
                            style: Mono.text(16, color: _c.sub),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  MonoCard(
                    child: Text(
                      '近くに対応している避難所が見つかりません',
                      style: Mono.text(16, color: _c.sub),
                    ),
                  ),
                if (typeNote != null) ...[
                  const SizedBox(height: 14),
                  MonoNote(typeNote),
                ],
                if (primary?.shelter.source == ShelterSource.gsi) ...[
                  const SizedBox(height: 14),
                  const MonoNote(gsiShelterNotice),
                ],
                if (_matches.length > 1) ...[
                  const SizedBox(height: 28),
                  Text('ほかの避難所', style: Mono.text(13, color: _c.sub)),
                  const SizedBox(height: 10),
                  for (final m in _matches.skip(1)) ...[
                    MonoCard(
                      onTap: () => _guideTo(m),
                      padding: const EdgeInsets.fromLTRB(22, 14, 12, 14),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '直線 ${formatDistance(m.distanceMeters)} ・ '
                                  '${formatWalkTime(m.distanceMeters)}',
                                  style: Mono.text(12, color: _c.sub),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  m.shelter.name,
                                  style: Mono.text(16, weight: 500),
                                ),
                              ],
                            ),
                          ),
                          MonoRoundButton(
                            icon: Icons.arrow_forward,
                            label: '${m.shelter.name}へ案内',
                            onTap: () => _guideTo(m),
                            size: 48,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                ],
                const SizedBox(height: 28),
                Text('もしものとき', style: Mono.text(13, color: _c.sub)),
                const SizedBox(height: 10),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _ToolCard(
                          icon: Icons.campaign_rounded,
                          title: '埋もれた時のアラーム',
                          note: '音・振動・光で知らせる',
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  AlarmScreen(practice: widget.practice),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _ToolCard(
                          icon: Icons.favorite_rounded,
                          title: '無事ですを送る',
                          note: 'SMS・LINE・171',
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  SendSafeScreen(practice: widget.practice),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Center(
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(
                      widget.practice ? 'シミュレーションを終了' : '戻る',
                      style: Mono.text(15, color: _c.sub),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PrimaryCard extends StatelessWidget {
  const _PrimaryCard({
    required this.match,
    required this.routeMeters,
    required this.onTap,
  });

  final ShelterMatch match;
  final double? routeMeters;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final m = routeMeters ?? match.distanceMeters;
    final (number, unit) = m < 1000
        ? ('${m.round()}', 'm')
        : ((m / 1000).toStringAsFixed(1), 'km');
    return MonoCard(
      dark: true,
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(22, 16, 22, 16),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'いちばん近い ・ ${formatWalkTime(m)}',
                  style: Mono.text(12, color: _c.onInkSub),
                ),
                const SizedBox(height: 2),
                Text(
                  match.shelter.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Mono.text(17, weight: 500, color: _c.onInk),
                ),
              ],
            ),
          ),
          // 数字はカードの右端にそろえる（入りきらなければ小さくする）
          Expanded(
            flex: 2,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: number,
                      style: Mono.text(40, weight: 500, color: _c.onInk),
                    ),
                    TextSpan(
                      text: unit,
                      style: Mono.text(16, weight: 500, color: _c.onInk),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BlackPill extends StatelessWidget {
  const _BlackPill({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _c.ink,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: SizedBox(
          height: 60,
          child: Center(
            child: Text(
              label,
              style: Mono.text(18, weight: 600, color: _c.onInk),
            ),
          ),
        ),
      ),
    );
  }
}

/// 緊急モードの色（この画面はいつも緊急モードの暗いテーマ）
const _c = MonoColors.dark;

/// 「もしものとき」の道具（アラーム・無事ですを送る）。[onTap] が無いものは準備中。
class _ToolCard extends StatelessWidget {
  const _ToolCard({
    required this.icon,
    required this.title,
    this.note,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String? note;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ready = onTap != null;
    return Semantics(
      button: ready,
      child: MonoCard(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: ready ? _c.ink : _c.sub, size: 28),
            const SizedBox(height: 10),
            Text(
              title,
              style: Mono.text(
                16,
                weight: 600,
                color: ready ? _c.ink : _c.sub,
                height: 1.35,
              ),
            ),
            if (note case final n?) ...[
              const SizedBox(height: 4),
              Text(n, style: Mono.text(12, color: _c.sub)),
            ],
          ],
        ),
      ),
    );
  }
}
