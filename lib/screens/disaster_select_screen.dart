import 'package:flutter/material.dart';

import '../data/shelter_repository.dart';
import '../models/disaster_type.dart';
import '../theme/app_colors.dart';
import '../widgets/bottom_nav.dart';
import 'emergency_screen.dart';

/// 災害を選ぶ画面。押すと、その災害の緊急モード画面になる。
///
/// 1行に1つの災害：色のついたアイコン・名前・まずやること・対応する避難所の数。
/// - 下メニューの「体験」から開いたとき（[practice] = true）は「体験モード」の帯を出す
/// - ホームの「今すぐ避難する」から開いたときは出さない
/// - 対応する避難所が1つも無い災害（神戸市の火山現象など）は押せない
class DisasterSelectScreen extends StatelessWidget {
  const DisasterSelectScreen({super.key, this.practice = true});

  /// 体験（練習）モードか
  final bool practice;

  /// 神戸でよく起きる・備えておく災害（先に出す）
  static const _main = [
    DisasterType.earthquake,
    DisasterType.tsunami,
    DisasterType.flood,
    DisasterType.landslide,
  ];

  @override
  Widget build(BuildContext context) {
    final others = [
      for (final type in DisasterType.displayOrder)
        if (!_main.contains(type)) type,
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('災害を選ぶ')),
      bottomNavigationBar: BeaconBottomNav(
        current: practice ? AppTab.practice : AppTab.home,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          if (practice) ...[
            const _PracticeBanner(),
            const SizedBox(height: 20),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
            child: Text(
              practice
                  ? '練習したい災害を選んでください。警報が出たときの画面になります。'
                  : 'いま起きている災害を選んでください。対応した避難所だけを案内します。',
              style: const TextStyle(fontSize: 14, color: AppColors.textSub),
            ),
          ),
          _Group(types: _main),
          const _GroupLabel('その他の災害'),
          _Group(types: others),
        ],
      ),
    );
  }
}

/// 体験モードの帯（落ち着いた色で、でもはっきり）
class _PracticeBanner extends StatelessWidget {
  const _PracticeBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4D6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE6C36A)),
      ),
      child: const Row(
        children: [
          Icon(Icons.school_outlined, color: Color(0xFF8A5A00)),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '体験モード',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF8A5A00),
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'これは練習です。実際の警報ではありません。',
                  style: TextStyle(fontSize: 13, color: Color(0xFF8A5A00)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 24, 4, 8),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: AppColors.textSub,
      ),
    ),
  );
}

/// 白い角丸の枠に、災害の行を並べる（行の間に細い線）
class _Group extends StatelessWidget {
  const _Group({required this.types});

  final List<DisasterType> types;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < types.length; i++) ...[
            if (i > 0)
              const Divider(height: 1, indent: 72, color: AppColors.border),
            _DisasterRow(type: types[i]),
          ],
        ],
      ),
    );
  }
}

/// 1つの災害の行
class _DisasterRow extends StatelessWidget {
  const _DisasterRow({required this.type});

  final DisasterType type;

  /// まずやること（1行）
  static String _hint(DisasterType type) => switch (type) {
    DisasterType.earthquake => '身を守り、揺れがおさまってから',
    DisasterType.tsunami => 'すぐに高い場所へ。戻らない',
    DisasterType.flood => '川から離れ、早めに避難',
    DisasterType.landslide => 'がけや斜面から離れる',
    DisasterType.stormSurge => '海岸から離れ、高い所へ',
    DisasterType.fire => '風上の広い場所へ',
    DisasterType.inlandFlood => '低い土地や地下から離れる',
    DisasterType.volcano => '噴火の情報に従って避難',
  };

  @override
  Widget build(BuildContext context) {
    final count = ShelterRepository.shelters
        .where((s) => s.supports(type))
        .length;
    final available = count > 0;
    return InkWell(
      onTap: available
          ? () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => EmergencyScreen(disasterType: type),
              ),
            )
          : null,
      child: Opacity(
        opacity: available ? 1 : 0.45,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          child: Row(
            children: [
              // 災害の色をうすく敷いた丸に、その色のアイコン
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: type.color.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(type.icon, color: type.color, size: 22),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      type.shortLabel,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppColors.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      available ? _hint(type) : '神戸市には指定された避難場所がありません',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSub,
                      ),
                    ),
                  ],
                ),
              ),
              if (available) ...[
                Text(
                  '$countか所',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textMuted,
                  ),
                ),
                const Icon(Icons.chevron_right, color: AppColors.textMuted),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
