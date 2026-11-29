import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/shelter_repository.dart';
import '../models/disaster_type.dart';
import '../services/services.dart';
import '../services/shelter_finder.dart';
import '../theme/app_colors.dart';
import '../widgets/beacon_map.dart';
import '../widgets/dashed_border.dart';
import '../widgets/notice_box.dart';
import 'navigation_screen.dart';

/// 緊急モード画面。警報が来たら（体験では災害を選んだら）最初に開く。
///
/// デザイン：Kairi（disaster_choose の EmergencyAlertScreen）。
/// - 災害の色のヘッダー「〇〇の警報」
/// - 今やること
/// - いちばん近い、その災害に対応した避難所（地図・ルート・「ここまで案内する」）
/// - ほかの避難所（「案内」）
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

  @override
  Widget build(BuildContext context) {
    final primary = _matches.isEmpty ? null : _matches.first;
    final typeNote = ShelterRepository.typeNote(_type);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: Column(
          children: [
            _AlertHeader(type: _type, practice: widget.practice),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _ActionBanner(type: _type),
                  const SizedBox(height: 16),
                  if (primary != null)
                    _PrimaryShelterCard(
                      type: _type,
                      match: primary,
                      here: _here,
                      route: _route,
                      onStartGuide: () => _guideTo(primary),
                    )
                  else if (_here != null)
                    const NoticeBox.info('近くに対応している避難所が見つかりません'),
                  if (typeNote != null) ...[
                    const SizedBox(height: 12),
                    NoticeBox.info(typeNote),
                  ],
                  if (_matches.length > 1) ...[
                    const SizedBox(height: 20),
                    const Text(
                      'ほかの避難所',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textSub,
                      ),
                    ),
                    const SizedBox(height: 10),
                    // 1つの白い面に並べる（行の間に細い線）
                    Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          for (final (i, m) in _matches.skip(1).indexed) ...[
                            if (i > 0) const Divider(height: 1, indent: 16),
                            _OtherShelterTile(
                              match: m,
                              onTapGuide: () => _guideTo(m),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 22),
                  const Row(
                    children: [
                      Expanded(child: _DashedFutureButton(title: '埋もれた時のアラーム')),
                      SizedBox(width: 12),
                      Expanded(child: _DashedFutureButton(title: '無事ですを送る')),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(
                        widget.practice ? 'シミュレーションを終了' : '戻る',
                        style: const TextStyle(color: AppColors.textSub),
                      ),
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
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Row(
            children: [
              const Icon(Icons.warning_rounded, color: Colors.white, size: 48),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${type.shortLabel}の警報',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      practice ? '${type.scenario}（想定）' : '対応した避難所を案内します',
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                    ),
                  ],
                ),
              ),
              if (practice)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    '体験',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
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

class _ActionBanner extends StatelessWidget {
  const _ActionBanner({required this.type});

  final DisasterType type;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          type.color.withValues(alpha: 0.10),
          Colors.white,
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '今やること',
            style: TextStyle(
              color: type.color,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            type.actionGuide,
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 14,
              fontWeight: FontWeight.bold,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _PrimaryShelterCard extends StatelessWidget {
  const _PrimaryShelterCard({
    required this.type,
    required this.match,
    required this.here,
    required this.route,
    required this.onStartGuide,
  });

  final DisasterType type;
  final ShelterMatch match;
  final GeoPoint? here;
  final EvacuationRoute? route;
  final VoidCallback onStartGuide;

  @override
  Widget build(BuildContext context) {
    final shelter = match.shelter;
    // ルートが出ていれば歩く距離、まだなら直線距離
    final meters = route?.distanceMeters ?? match.distanceMeters;
    final distance = route == null
        ? '直線 ${formatDistance(meters)}'
        : formatDistance(meters);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: type.color, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'いちばん近い・${type.shortLabel}に対応',
            style: TextStyle(
              color: type.color,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            shelter.name,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppColors.text,
            ),
          ),
          Text(
            '$distance ・ ${formatWalkTime(meters)}',
            style: const TextStyle(fontSize: 13, color: AppColors.textSub),
          ),
          if (match.caution) ...[
            const SizedBox(height: 10),
            NoticeBox.caution(
              shelter.note.isEmpty
                  ? '${type.shortLabel}のときは注意して利用してください'
                  : shelter.note,
            ),
          ],
          const SizedBox(height: 12),
          // 小さな地図（さわっても動かない：画面のスクロールを優先）
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              height: 150,
              child: IgnorePointer(
                child: BeaconMap(
                  position: here,
                  pins: [shelter.location],
                  route: route?.points ?? const [],
                  routeColor: type.color,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton(
              onPressed: onStartGuide,
              child: const Text('ここまで案内する'),
            ),
          ),
        ],
      ),
    );
  }
}

class _OtherShelterTile extends StatelessWidget {
  const _OtherShelterTile({required this.match, required this.onTapGuide});

  final ShelterMatch match;
  final VoidCallback onTapGuide;

  @override
  Widget build(BuildContext context) {
    final meters = match.distanceMeters;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  match.shelter.name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '直線 ${formatDistance(meters)} ・ ${formatWalkTime(meters)}'
                  '${match.caution ? ' ・ 注意あり' : ''}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSub,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            onPressed: onTapGuide,
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
              textStyle: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: const Text('案内'),
          ),
        ],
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
      color: const Color(0xFFBBBBBB),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        child: Column(
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
                color: AppColors.textSub,
              ),
            ),
            const SizedBox(height: 2),
            const Text(
              '準備中',
              style: TextStyle(fontSize: 10.5, color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}
