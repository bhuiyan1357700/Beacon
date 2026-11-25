import 'package:flutter/material.dart';

import '../models/disaster_type.dart';
import '../widgets/app_icon.dart';
import '../widgets/bottom_nav.dart';
import 'emergency_screen.dart';

/// 災害を選ぶ画面。Figma「災害を選ぶ v2」。
///
/// 8つの災害を大きなタイルで出す。押すと、その災害の緊急モード画面になる。
/// - 下メニューの「体験」から開いたとき（[practice] = true）は「これは体験です!!」を出す
/// - ホームの「今すぐ避難する」から開いたときは出さない
class DisasterSelectScreen extends StatelessWidget {
  const DisasterSelectScreen({super.key, this.practice = true});

  /// 体験（練習）モードか
  final bool practice;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: const Text('災害を選ぶ')),
      bottomNavigationBar: BeaconBottomNav(
        current: practice ? AppTab.practice : AppTab.home,
      ),
      body: CustomScrollView(
        slivers: [
          if (practice) const SliverToBoxAdapter(child: _PracticeBanner()),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(28, 17, 28, 24),
            sliver: SliverGrid.count(
              crossAxisCount: 2,
              mainAxisSpacing: 16,
              crossAxisSpacing: 16,
              childAspectRatio: 170 / 150,
              children: [
                for (final type in DisasterType.displayOrder)
                  _DisasterTile(type: type),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 「⚠ これは体験です!!」の帯
class _PracticeBanner extends StatelessWidget {
  const _PracticeBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 6),
      height: 81,
      padding: const EdgeInsets.symmetric(horizontal: 40),
      decoration: BoxDecoration(
        color: const Color(0xFFD9D9D9),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          AppIcon.warning.build(),
          const SizedBox(width: 14),
          const Expanded(
            child: Text(
              'これは体験です!!',
              style: TextStyle(fontSize: 24, letterSpacing: 2.4),
            ),
          ),
        ],
      ),
    );
  }
}

/// 災害のタイル（その災害の色・左下に名前）
class _DisasterTile extends StatelessWidget {
  const _DisasterTile({required this.type});

  final DisasterType type;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: type.color,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => EmergencyScreen(disasterType: type),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Align(
            alignment: Alignment.bottomLeft,
            child: Text(
              type.shortLabel,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
