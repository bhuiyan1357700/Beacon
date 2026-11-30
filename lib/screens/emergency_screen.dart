import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/shelter_repository.dart';
import '../models/disaster_type.dart';
import '../services/services.dart';
import '../services/shelter_finder.dart';
import '../theme/kairi_style.dart';
import '../widgets/beacon_map.dart';
import '../widgets/notice_box.dart';
import 'navigation_screen.dart';

/// 緊急モード画面。警報が来たら（体験では災害を選んだら）最初に開く。
///
/// デザイン：Kairi（disaster_choose の EmergencyAlertScreen）をそのまま使っている。
/// 変えたのは中身だけ：
/// - 避難所は ShelterRepository（神戸市のデータ）から、現在地に近い順に選ぶ
/// - 小さな地図は、本物の地図とルート（BeaconMap）
/// - 「ここまで案内する」「案内」で、本物のナビ画面（NavigationScreen）を開く
/// - 体験のときは、ヘッダーに「体験」の札を付ける（本当の警報とまちがえないように）
class EmergencyScreen extends StatefulWidget {
  const EmergencyScreen({
    super.key,
    required this.disasterType,
    this.practice = true,
  });

  final DisasterType disasterType;

  /// 体験（練習）か。true なら「体験」の札と、想定の警報を出す。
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

  void _goToNavigationScreen(ShelterMatch match) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NavigationScreen(match: match, disasterType: _type),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final config = DisasterConfig.fromType(_type);
    final primary = _matches.isEmpty ? null : _matches.first;
    final typeNote = ShelterRepository.typeNote(_type);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Theme(
        data: kairiTheme,
        child: Scaffold(
          backgroundColor: KairiColors.pageBackground,
          body: Column(
            children: [
              _AlertHeader(config: config, practice: widget.practice),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    _ActionBanner(config: config),
                    const SizedBox(height: 16),
                    if (primary != null)
                      _PrimaryShelterCard(
                        config: config,
                        match: primary,
                        here: _here,
                        route: _route,
                        onStartGuide: () => _goToNavigationScreen(primary),
                      )
                    else if (_here != null)
                      const NoticeBox.info('近くに対応している避難所が見つかりません'),
                    if (typeNote != null) ...[
                      const SizedBox(height: 12),
                      NoticeBox.info(typeNote),
                    ],
                    if (_matches.length > 1) ...[
                      const SizedBox(height: 20),
                      ..._buildOtherShelters(),
                    ],
                    const SizedBox(height: 32),
                    _buildFutureButtons(),
                    const SizedBox(height: 16),
                    _buildEndButton(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildOtherShelters() {
    return [
      const Text(
        'ほかの避難所',
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: KairiColors.textMuted,
        ),
      ),
      const SizedBox(height: 10),
      for (final m in _matches.skip(1))
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _OtherShelterTile(
            match: m,
            onTapGuide: () => _goToNavigationScreen(m),
          ),
        ),
    ];
  }

  Widget _buildFutureButtons() {
    return const Row(
      children: [
        Expanded(
          child: _DashedFutureButton(title: '埋もれた時のアラーム', subtitle: '中間報告会のあと'),
        ),
        SizedBox(width: 12),
        Expanded(
          child: _DashedFutureButton(title: '無事ですを送る', subtitle: '中間報告会のあと'),
        ),
      ],
    );
  }

  Widget _buildEndButton() {
    return Center(
      child: TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(
          widget.practice ? 'シミュレーションを終了' : '戻る',
          style: const TextStyle(color: KairiColors.textMuted),
        ),
      ),
    );
  }
}

/// 「350m ・ 徒歩5分」の形。直線距離のときは「直線」を付ける。
String _distanceText(double meters, {required bool straight}) =>
    '${straight ? '直線 ' : ''}${formatDistance(meters)} ・ ${formatWalkTime(meters)}';

class _AlertHeader extends StatelessWidget {
  const _AlertHeader({required this.config, required this.practice});

  final DisasterConfig config;
  final bool practice;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: config.themeColor,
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
                      '${config.name}の警報',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      practice ? config.subTitle : '対応した避難所を案内します',
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                    ),
                  ],
                ),
              ),
              // 体験のときだけ（本当の警報とまちがえないように）
              if (practice)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: Colors.white70),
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
  const _ActionBanner({required this.config});

  final DisasterConfig config;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: config.lightBgColor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '今やること',
            style: TextStyle(
              color: config.themeColor,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            config.actionGuide,
            style: const TextStyle(
              color: KairiColors.textDark,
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
    required this.config,
    required this.match,
    required this.here,
    required this.route,
    required this.onStartGuide,
  });

  final DisasterConfig config;
  final ShelterMatch match;
  final GeoPoint? here;
  final EvacuationRoute? route;
  final VoidCallback onStartGuide;

  @override
  Widget build(BuildContext context) {
    final shelter = match.shelter;
    // ルートが出ていれば歩く距離、まだなら直線距離
    final meters = route?.distanceMeters ?? match.distanceMeters;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: config.themeColor, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'いちばん近い・${config.name}に対応',
            style: TextStyle(
              color: config.themeColor,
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
              color: KairiColors.textDark,
            ),
          ),
          Text(
            _distanceText(meters, straight: route == null),
            style: const TextStyle(fontSize: 13, color: KairiColors.textMuted),
          ),
          if (match.caution) ...[
            const SizedBox(height: 10),
            NoticeBox.caution(
              shelter.note.isEmpty
                  ? '${config.name}のときは注意して利用してください'
                  : shelter.note,
            ),
          ],
          const SizedBox(height: 12),
          // Kairi の絵の地図の場所に、本物の地図とルート
          // （さわっても動かない：画面のスクロールを優先）
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              height: 130,
              width: double.infinity,
              child: IgnorePointer(
                child: BeaconMap(
                  position: here,
                  pins: [shelter.location],
                  route: route?.points ?? const [],
                  routeColor: config.themeColor,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: ElevatedButton(
              onPressed: onStartGuide,
              style: ElevatedButton.styleFrom(
                backgroundColor: KairiColors.darkNavy,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'ここまで案内する',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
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
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${_distanceText(match.distanceMeters, straight: true)}'
                  '${match.caution ? ' ・ 注意あり' : ''}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: KairiColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          OutlinedButton(
            onPressed: onTapGuide,
            style: OutlinedButton.styleFrom(
              foregroundColor: KairiColors.textDark,
              side: const BorderSide(color: Color(0xFFCCCCCC)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text('案内'),
          ),
        ],
      ),
    );
  }
}

class _DashedFutureButton extends StatelessWidget {
  const _DashedFutureButton({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: const DashedBorderPainter(),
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
                color: KairiColors.textMuted,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 10.5, color: Color(0xFF999999)),
            ),
          ],
        ),
      ),
    );
  }
}
