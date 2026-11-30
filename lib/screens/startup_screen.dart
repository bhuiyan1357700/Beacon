import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/first_launch.dart';
import '../services/services.dart';
import '../theme/kairi_style.dart';
import 'home_screen.dart';

/// スタート画面：はじめて起動したときに、位置情報の許可をお願いする。
///
/// デザイン：Kairi（disaster_choose の StartupScreen）をそのまま使っている。
/// 変えたのは押したあとの動きだけ：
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
      child: Theme(
        data: kairiTheme,
        child: Scaffold(
          backgroundColor: KairiColors.darkNavy,
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(32, 0, 32, 40),
                child: _buildLogoAndDialog(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLogoAndDialog() {
    return Stack(
      alignment: Alignment.topCenter,
      clipBehavior: Clip.none,
      children: [
        const AppLogoIcon(),
        Padding(
          padding: const EdgeInsets.only(top: 122),
          child: _LocationPermissionDialog(
            onAllow: () => _finish(allow: true),
            onDeny: () => _finish(allow: false),
          ),
        ),
      ],
    );
  }
}

class _LocationPermissionDialog extends StatelessWidget {
  const _LocationPermissionDialog({
    required this.onAllow,
    required this.onDeny,
  });

  final VoidCallback onAllow;
  final VoidCallback onDeny;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: _buildDialogBox(),
      ),
    );
  }

  Widget _buildDialogBox() {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxWidth: 310),
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
      decoration: BoxDecoration(
        color: KairiColors.dialogSurface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [_buildTexts(), const SizedBox(height: 22), _buildButtons()],
      ),
    );
  }

  Widget _buildTexts() {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '位置情報を許可しますか？',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        SizedBox(height: 10),
        Text(
          'マップを使うためには位置情報の\n許可が必要です',
          style: TextStyle(fontSize: 13.5, height: 1.45),
        ),
      ],
    );
  }

  Widget _buildButtons() {
    return Column(
      children: [
        _CapsuleButton(label: '許可する', onTap: onAllow),
        const SizedBox(height: 10),
        _CapsuleButton(label: '許可しない', onTap: onDeny),
      ],
    );
  }
}

class _CapsuleButton extends StatelessWidget {
  const _CapsuleButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 44,
      child: Material(
        color: KairiColors.grayButton,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Center(
            child: Text(
              label,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
            ),
          ),
        ),
      ),
    );
  }
}

/// アプリのロゴ（Kairi の AppLogoIcon）
class AppLogoIcon extends StatelessWidget {
  const AppLogoIcon({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 96,
      height: 96,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [KairiColors.orangeTop, KairiColors.orangeBottom],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 12,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: const Icon(
        Icons.cell_tower_rounded,
        color: Colors.white,
        size: 54,
      ),
    );
  }
}
