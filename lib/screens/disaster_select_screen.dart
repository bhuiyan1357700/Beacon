import 'package:flutter/material.dart';

import '../data/shelter_repository.dart';
import '../models/disaster_type.dart';
import '../theme/app_colors.dart';
import '../widgets/bottom_nav.dart';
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
          _Group(types: _main, practice: practice),
          const _GroupLabel('その他の災害'),
          _Group(types: others, practice: practice, compact: true),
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
        color: const Color(0xFFFFF1CC),
        borderRadius: BorderRadius.circular(12),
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

/// 災害のボタンを2列に並べる（同じ行のボタンは同じ高さ）。
/// [compact] なら、小さめのボタン（アイコンと名前を横に並べる）。
class _Group extends StatelessWidget {
  const _Group({
    required this.types,
    required this.practice,
    this.compact = false,
  });

  final List<DisasterType> types;
  final bool practice;
  final bool compact;

  Widget _button(DisasterType type) => compact
      ? _SmallDisasterButton(type: type, practice: practice)
      : _DisasterButton(type: type, practice: practice);

  @override
  Widget build(BuildContext context) {
    final gap = compact ? 8.0 : 12.0;
    return Column(
      children: [
        for (var i = 0; i < types.length; i += 2)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : gap),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _button(types[i])),
                  SizedBox(width: gap),
                  Expanded(
                    child: i + 1 < types.length
                        ? _button(types[i + 1])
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

/// 対応する避難所の数
int _shelterCount(DisasterType type) =>
    ShelterRepository.shelters.where((s) => s.supports(type)).length;

/// 押すと緊急モード画面へ。避難所が1つも無い災害は押せない（null）。
VoidCallback? _open(BuildContext context, DisasterType type, bool practice) =>
    _shelterCount(type) == 0
    ? null
    : () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              EmergencyScreen(disasterType: type, practice: practice),
        ),
      );

/// ボタンの土台：白い面だけ（枠線・影なし）。押すと少し沈む色になる。
class _ButtonBase extends StatelessWidget {
  const _ButtonBase({required this.onTap, required this.child});

  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onTap == null ? 0.45 : 1,
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: child),
      ),
    );
  }
}

/// 大きい災害のボタン（神戸でまず備える4つ）
class _DisasterButton extends StatelessWidget {
  const _DisasterButton({required this.type, required this.practice});

  final DisasterType type;
  final bool practice;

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
    return _ButtonBase(
      onTap: _open(context, type, practice),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 14, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(type.icon, color: type.color, size: 30),
                const Spacer(),
                Text(
                  '${_shelterCount(type)}か所',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              type.shortLabel,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: AppColors.text,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _hint(type),
              style: const TextStyle(
                fontSize: 12,
                height: 1.4,
                color: AppColors.textSub,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 小さい災害のボタン（その他の災害）
class _SmallDisasterButton extends StatelessWidget {
  const _SmallDisasterButton({required this.type, required this.practice});

  final DisasterType type;
  final bool practice;

  @override
  Widget build(BuildContext context) {
    final count = _shelterCount(type);
    return _ButtonBase(
      onTap: _open(context, type, practice),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Icon(type.icon, color: type.color, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    type.shortLabel,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.text,
                    ),
                  ),
                  Text(
                    count > 0 ? '$countか所' : '神戸市の指定なし',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textMuted,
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
