import 'package:flutter/material.dart';

import '../screens/disaster_select_screen.dart';
import '../screens/home_screen.dart';
import '../screens/settings_screen.dart';
import 'mono_widgets.dart';

/// 下のメニューで画面を切り替える（切り替えの動きは無し）
void openTab(BuildContext context, MonoTab tab, MonoTab current) {
  if (tab == current) return;
  final screen = switch (tab) {
    MonoTab.home => const HomeScreen(),
    MonoTab.practice => const DisasterSelectScreen(),
    MonoTab.settings => const SettingsScreen(),
  };
  Navigator.of(context).pushAndRemoveUntil(
    PageRouteBuilder<void>(
      pageBuilder: (_, _, _) => screen,
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
    ),
    (_) => false,
  );
}

/// 下のメニューつきの画面
class MonoTabScaffold extends StatelessWidget {
  const MonoTabScaffold({super.key, required this.tab, required this.body});

  final MonoTab tab;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(bottom: false, child: body),
      bottomNavigationBar: MonoNavBar(
        current: tab,
        onTap: (t) => openTab(context, t, tab),
      ),
    );
  }
}
