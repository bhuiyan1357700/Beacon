import 'package:flutter/material.dart';

import '../screens/disaster_select_screen.dart';
import '../screens/home_screen.dart';
import '../screens/settings_screen.dart';
import '../theme/app_colors.dart';
import 'app_icon.dart';

/// 下メニューのタブ
enum AppTab { home, practice, settings }

/// 下メニュー（Figma v2「下メニュー」）：ホーム／体験／設定
class BeaconBottomNav extends StatelessWidget {
  const BeaconBottomNav({super.key, required this.current});

  final AppTab current;

  static Widget _screenFor(AppTab tab) => switch (tab) {
        AppTab.home => const HomeScreen(),
        AppTab.practice => const DisasterSelectScreen(),
        AppTab.settings => const SettingsScreen(),
      };

  void _open(BuildContext context, int index) {
    final tab = AppTab.values[index];
    if (tab == current) return;
    Navigator.of(context).pushAndRemoveUntil(
      PageRouteBuilder<void>(
        pageBuilder: (_, _, _) => _screenFor(tab),
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
      ),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    NavigationDestination item(AppIcon icon, String label) =>
        NavigationDestination(
          icon: icon.build(color: AppColors.textMuted),
          selectedIcon: icon.build(color: AppColors.navy),
          label: label,
        );

    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: NavigationBar(
        selectedIndex: current.index,
        onDestinationSelected: (i) => _open(context, i),
        destinations: [
          item(AppIcon.navHome, 'ホーム'),
          item(AppIcon.navPractice, '体験'),
          item(AppIcon.navSettings, '設定'),
        ],
      ),
    );
  }
}
