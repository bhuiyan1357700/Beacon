import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/first_launch.dart';
import '../services/services.dart';
import '../theme/app_theme.dart';
import '../widgets/beacon_button.dart';
import 'home_screen.dart';

/// スタート画面：はじめて起動したときに、位置情報の許可をお願いする。
///
/// デザイン：Kairi（disaster_choose の StartupScreen）。紺の背景に、ロゴと白いカード。
/// 「許可する」→ 端末の許可ダイアログを出す → ホームへ。
/// 「許可しない」→ そのままホームへ（避難所の一覧と地図は使える）。
class StartupScreen extends StatefulWidget {
  const StartupScreen({super.key});

  @override
  State<StartupScreen> createState() => _StartupScreenState();
}

class _StartupScreenState extends State<StartupScreen> {
  bool _busy = false;

  Future<void> _finish({required bool allow}) async {
    if (_busy) return;
    setState(() => _busy = true);
    if (allow) {
      try {
        await Services.location.requestPermission();
      } on Object {
        // 許可が取れなくても、ホームは使える
      }
    }
    await FirstLaunch.markDone();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        pageBuilder: (_, _, _) => const HomeScreen(),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.navy,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpace.xxl),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 340),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const AppLogoIcon(),
                    const SizedBox(height: AppSpace.xl),
                    _LocationPermissionCard(
                      onAllow: _busy ? null : () => _finish(allow: true),
                      onDeny: _busy ? null : () => _finish(allow: false),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 「位置情報を許可しますか？」の白いカード（すりガラスは使わない）
class _LocationPermissionCard extends StatelessWidget {
  const _LocationPermissionCard({required this.onAllow, required this.onDeny});

  final VoidCallback? onAllow;
  final VoidCallback? onDeny;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpace.xl),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.largeCard),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.location_on_outlined, color: AppColors.navy),
              SizedBox(width: AppSpace.s),
              Expanded(
                child: Text(
                  '位置情報を許可しますか？',
                  style: TextStyle(
                    fontSize: AppFontSize.label,
                    fontWeight: FontWeight.w700,
                    color: AppColors.text,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.s),
          const Text(
            'マップを使うためには位置情報の許可が必要です',
            style: TextStyle(
              fontSize: AppFontSize.body,
              height: 1.5,
              color: AppColors.textSub,
            ),
          ),
          const SizedBox(height: AppSpace.xl),
          BeaconButton(label: '許可する', onPressed: onAllow, expand: true),
          const SizedBox(height: AppSpace.s),
          BeaconButton(
            label: '許可しない',
            onPressed: onDeny,
            kind: BeaconButtonKind.sub,
            expand: true,
          ),
        ],
      ),
    );
  }
}

/// アプリのロゴ（オレンジの角丸に電波塔）。ロゴなので、ここだけはオレンジを使う。
class AppLogoIcon extends StatelessWidget {
  const AppLogoIcon({super.key});

  static const _orange = Color(0xFFF5A12F);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 96,
      height: 96,
      decoration: BoxDecoration(
        color: _orange,
        borderRadius: BorderRadius.circular(AppSpace.xl),
      ),
      child: const Icon(
        Icons.cell_tower_rounded,
        color: Colors.white,
        size: 56,
      ),
    );
  }
}
