import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/shelter_repository.dart';
import '../models/disaster_type.dart';
import '../services/services.dart';
import '../services/shelter_finder.dart';
import '../theme/app_theme.dart';
import '../widgets/beacon_button.dart';
import '../widgets/beacon_map.dart';
import '../widgets/dashed_border.dart';
import '../widgets/notice_box.dart';
import '../widgets/shelter_card.dart';
import 'navigation_screen.dart';

/// 緊急モード画面。警報が来たら（体験では災害を選んだら）最初に開く。
///
/// デザイン：Kairi（disaster_choose の EmergencyAlertScreen）と Figma v2。
/// - 災害の色のヘッダー「〇〇の警報」（白い警告の三角）
/// - 今やること
/// - いちばん近い、その災害に対応した避難所（大きいカード・地図・「ここまで案内する」）
/// - ほかの避難所（小さいカード・「案内」）
/// - 中間報告会のあとに作る機能の枠
///
/// 避難所は ShelterRepository（神戸市のデータ）から、現在地に近い順に選ぶ。
class EmergencyScreen extends StatefulWidget {
  const EmergencyScreen({
    super.key,
    required this.disasterType,
    this.practice = true,
  });

  final DisasterType disasterType;

  /// 体験（練習）か。true なら「体験」と想定の警報を出す。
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
      // 位置が取れないときは三宮駅付近から探す（体験用）
      here = demoLocation;
    }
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

  void _guideTo(ShelterMatch match) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NavigationScreen(match: match, disasterType: _type),
      ),
    );
  }

  String? _cautionText(ShelterMatch m) => !m.caution
      ? null
      : m.shelter.note.isEmpty
      ? '${_type.shortLabel}のときは注意して利用してください'
      : m.shelter.note;

  @override
  Widget build(BuildContext context) {
    final primary = _matches.isEmpty ? null : _matches.first;
    final typeNote = ShelterRepository.typeNote(_type);
    final route = _route;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            _AlertHeader(type: _type, practice: widget.practice),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(AppSpace.screen),
                children: [
                  _ActionBanner(type: _type),
                  const SizedBox(height: AppSpace.l),
                  if (primary != null)
                    ShelterCard(
                      prominent: true,
                      highlightColor: _type.color,
                      heading: 'いちばん近い・${_type.shortLabel}に対応',
                      headingColor: _type.color,
                      name: primary.shelter.name,
                      // ルートが出ていれば歩く距離、まだなら直線距離
                      distanceMeters:
                          route?.distanceMeters ?? primary.distanceMeters,
                      straightLine: route == null,
                      actionLabel: 'ここまで案内する',
                      onAction: () => _guideTo(primary),
                      children: [
                        if (_cautionText(primary) case final c?)
                          NoticeBox.caution(c),
                        _RoutePreview(
                          here: _here,
                          match: primary,
                          route: route,
                          color: _type.color,
                        ),
                      ],
                    )
                  else if (_here != null)
                    const NoticeBox.info('近くに対応している避難所が見つかりません'),
                  if (typeNote != null) ...[
                    const SizedBox(height: AppSpace.m),
                    NoticeBox.info(typeNote),
                  ],
                  if (_matches.length > 1) ...[
                    const SizedBox(height: AppSpace.xl),
                    const Text(
                      'ほかの避難所',
                      style: TextStyle(
                        fontSize: AppFontSize.body,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSub,
                      ),
                    ),
                    const SizedBox(height: AppSpace.s),
                    for (final m in _matches.skip(1)) ...[
                      ShelterCard(
                        name: m.shelter.name,
                        distanceMeters: m.distanceMeters,
                        straightLine: true,
                        detailSuffix: m.caution ? ' ・ 注意あり' : '',
                        actionLabel: '案内',
                        actionKind: BeaconButtonKind.sub,
                        onAction: () => _guideTo(m),
                      ),
                      const SizedBox(height: AppSpace.s),
                    ],
                  ],
                  const SizedBox(height: AppSpace.l),
                  const Row(
                    children: [
                      Expanded(child: _DashedFutureButton(title: '埋もれた時のアラーム')),
                      SizedBox(width: AppSpace.m),
                      Expanded(child: _DashedFutureButton(title: '無事ですを送る')),
                    ],
                  ),
                  const SizedBox(height: AppSpace.l),
                  Center(
                    child: TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(widget.practice ? 'シミュレーションを終了' : '戻る'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 災害ごとの文（Kairi の DisasterConfig から）
extension on DisasterType {
  /// 体験で想定する警報
  String get scenario => switch (this) {
    DisasterType.earthquake => '震度6強',
    DisasterType.tsunami => '大津波警報',
    DisasterType.flood => '氾濫危険情報',
    DisasterType.landslide => '土砂災害警戒情報',
    DisasterType.stormSurge => '高潮警報',
    DisasterType.fire => '大規模火災',
    DisasterType.inlandFlood => '浸水害警報',
    DisasterType.volcano => '噴火警報',
  };

  /// 今やること
  String get actionGuide => switch (this) {
    DisasterType.earthquake => 'まず身を守ってください。揺れが収まったら避難所へ向かいましょう。',
    DisasterType.tsunami => '海岸や川から離れ、ただちに高い場所や津波避難ビルへ逃げてください。',
    DisasterType.flood => '川の様子を見に行かず、浸水する前に安全な避難所へ移動してください。',
    DisasterType.landslide => '山や崖の近くから離れ、早めに安全な避難所へ移動してください。',
    DisasterType.stormSurge => '海抜の低い場所や地下から離れ、建物の高い階や避難所へ移動してください。',
    DisasterType.fire => '煙を吸わないよう姿勢を低くし、風上にある広い避難場所へ逃げてください。',
    DisasterType.inlandFlood => '道路の冠水に注意し、マンホールや側溝に近づかず避難してください。',
    DisasterType.volcano => '噴石や火山灰から頭を守り、頑丈な建物や避難所へ避難してください。',
  };
}

/// 災害の色のヘッダー：白い警告の三角と「〇〇の警報」
class _AlertHeader extends StatelessWidget {
  const _AlertHeader({required this.type, required this.practice});

  final DisasterType type;
  final bool practice;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: type.color,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.screen,
            AppSpace.l,
            AppSpace.screen,
            AppSpace.xl,
          ),
          child: Row(
            children: [
              const Icon(Icons.warning_rounded, color: Colors.white, size: 48),
              const SizedBox(width: AppSpace.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${type.shortLabel}の警報',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: AppFontSize.emergency,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      practice ? '${type.scenario}（想定）' : '対応した避難所を案内します',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: AppFontSize.body,
                      ),
                    ),
                  ],
                ),
              ),
              if (practice)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.m,
                    vertical: AppSpace.xs,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    '体験',
                    style: TextStyle(
                      color: type.color,
                      fontSize: AppFontSize.caption,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 今やること
class _ActionBanner extends StatelessWidget {
  const _ActionBanner({required this.type});

  final DisasterType type;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpace.l),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '今やること',
            style: TextStyle(
              color: type.color,
              fontSize: AppFontSize.caption,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpace.xs),
          Text(
            type.actionGuide,
            style: const TextStyle(
              color: AppColors.text,
              fontSize: AppFontSize.label,
              fontWeight: FontWeight.w700,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

/// いちばん近い避難所までのルートの小さな地図（さわっても動かない：画面のスクロールを優先）
class _RoutePreview extends StatelessWidget {
  const _RoutePreview({
    required this.here,
    required this.match,
    required this.route,
    required this.color,
  });

  final GeoPoint? here;
  final ShelterMatch match;
  final EvacuationRoute? route;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: SizedBox(
        height: 160,
        child: IgnorePointer(
          child: BeaconMap(
            position: here,
            pins: [match.shelter.location],
            route: route?.points ?? const [],
            routeColor: color,
          ),
        ),
      ),
    );
  }
}

/// まだ使えない機能の枠（中間報告会のあとに作る。画面には「準備中」と出す）
class _DashedFutureButton extends StatelessWidget {
  const _DashedFutureButton({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return DashedBorder(
      color: AppColors.textMuted,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: AppSpace.m,
          horizontal: AppSpace.s,
        ),
        child: Column(
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: AppFontSize.body,
                fontWeight: FontWeight.w700,
                color: AppColors.textSub,
              ),
            ),
            const SizedBox(height: AppSpace.xs),
            const Text(
              '準備中',
              style: TextStyle(
                fontSize: AppFontSize.caption,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
