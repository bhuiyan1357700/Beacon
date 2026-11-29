import 'package:flutter/material.dart';

import '../data/shelter_repository.dart';
import '../models/disaster_type.dart';
import '../theme/app_theme.dart';
import '../widgets/beacon_app_bar.dart';
import '../widgets/bottom_nav.dart';
import '../widgets/disaster_tile.dart';
import 'emergency_screen.dart';

/// 災害を選ぶ画面。押すと、その災害の緊急モード画面になる。
///
/// 災害ごとに1つのボタン（2列）。神戸でまず備える4つは大きく（まずやること付き）、
/// その他の災害は小さく並べる。
/// - 下メニューの「体験」から開いたとき（[practice] = true）は「体験モード」の帯を出す
/// - ホームの「今すぐ避難する」から開いたときは出さない
/// - 対応する避難所が1つも無い災害（神戸市の火山現象など）は押せない
class DisasterSelectScreen extends StatelessWidget {
  const DisasterSelectScreen({super.key, this.practice = true});

  /// 体験（練習）モードか
  final bool practice;

  /// 神戸でよく起きる・備えておく災害（先に、大きく出す）
  static const _main = [
    DisasterType.earthquake,
    DisasterType.tsunami,
    DisasterType.flood,
    DisasterType.landslide,
  ];

  /// まずやること（1行）
  static String _hint(DisasterType type) => switch (type) {
    DisasterType.earthquake => '身を守ってから避難',
    DisasterType.tsunami => 'すぐ高い場所へ。戻らない',
    DisasterType.flood => '川から離れ、早めに避難',
    DisasterType.landslide => 'がけや斜面から離れる',
    _ => '',
  };

  @override
  Widget build(BuildContext context) {
    final others = [
      for (final type in DisasterType.displayOrder)
        if (!_main.contains(type)) type,
    ];

    VoidCallback? open(DisasterType type) => _count(type) == 0
        ? null
        : () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  EmergencyScreen(disasterType: type, practice: practice),
            ),
          );

    return Scaffold(
      appBar: const BeaconAppBar(title: '災害を選ぶ'),
      bottomNavigationBar: BeaconBottomNav(
        current: practice ? AppTab.practice : AppTab.home,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.screen,
          AppSpace.l,
          AppSpace.screen,
          AppSpace.xl,
        ),
        children: [
          if (practice) ...[
            const _PracticeBanner(),
            const SizedBox(height: AppSpace.xl),
          ],
          Text(
            practice
                ? '練習したい災害を選んでください。警報が出たときの画面になります。'
                : 'いま起きている災害を選んでください。対応した避難所だけを案内します。',
            style: const TextStyle(
              fontSize: AppFontSize.body,
              height: 1.5,
              color: AppColors.textSub,
            ),
          ),
          const SizedBox(height: AppSpace.m),
          _TwoColumns(
            gap: AppSpace.m,
            children: [
              for (final type in _main)
                DisasterTile(
                  type: type,
                  detail: '${_count(type)}か所',
                  hint: _hint(type),
                  onTap: open(type),
                ),
            ],
          ),
          const SizedBox(height: AppSpace.xl),
          const Text(
            'その他の災害',
            style: TextStyle(
              fontSize: AppFontSize.body,
              fontWeight: FontWeight.w700,
              color: AppColors.textSub,
            ),
          ),
          const SizedBox(height: AppSpace.s),
          _TwoColumns(
            gap: AppSpace.s,
            children: [
              for (final type in others)
                DisasterTile.small(
                  type: type,
                  detail: _count(type) > 0 ? '${_count(type)}か所' : '神戸市の指定なし',
                  onTap: open(type),
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// 対応する避難所の数
  static int _count(DisasterType type) =>
      ShelterRepository.shelters.where((s) => s.supports(type)).length;
}

/// 2列に並べる（同じ行は同じ高さ）
class _TwoColumns extends StatelessWidget {
  const _TwoColumns({required this.children, required this.gap});

  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < children.length; i += 2)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : gap),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: children[i]),
                  SizedBox(width: gap),
                  Expanded(
                    child: i + 1 < children.length
                        ? children[i + 1]
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// 体験モードの帯（落ち着いた色で、でもはっきり。アイコンと文字で伝える）
class _PracticeBanner extends StatelessWidget {
  const _PracticeBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpace.l),
      decoration: BoxDecoration(
        color: AppColors.cautionBackground,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: const Row(
        children: [
          Icon(Icons.school_outlined, color: AppColors.caution),
          SizedBox(width: AppSpace.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '体験モード',
                  style: TextStyle(
                    fontSize: AppFontSize.label,
                    fontWeight: FontWeight.w700,
                    color: AppColors.caution,
                  ),
                ),
                SizedBox(height: AppSpace.xs),
                Text(
                  'これは練習です。実際の警報ではありません。',
                  style: TextStyle(
                    fontSize: AppFontSize.body,
                    color: AppColors.caution,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
