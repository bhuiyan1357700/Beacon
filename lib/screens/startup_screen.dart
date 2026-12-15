import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/first_launch.dart';
import '../mono/mono_theme.dart';
import '../mono/mono_widgets.dart';
import '../services/services.dart';
import 'home_screen.dart';
import 'trial.dart';

/// スタート（Beacon Mono）：はじめての起動で、位置情報の許可をお願いする。
///
/// 許可する前に「まず体験してみる」で、ガイドつきの体験（デモの場所）ができる。
/// 体験を終えると、この画面に戻ってくる。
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
        transitionsBuilder: (_, a, _, child) =>
            FadeTransition(opacity: a, child: child),
      ),
    );
  }

  Widget _pill(
    String label, {
    required bool dark,
    required VoidCallback onTap,
  }) => Material(
    color: dark ? Mono.ink : Mono.white,
    borderRadius: BorderRadius.circular(999),
    child: InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: _busy ? null : onTap,
      child: SizedBox(
        height: 60,
        child: Center(
          child: Text(
            label,
            style: Mono.text(
              18,
              weight: 600,
              color: dark ? Mono.white : Mono.ink,
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(Mono.side, 24, Mono.side, 24),
            children: [
              const Row(
                children: [
                  MonoRoundButton(
                    icon: Icons.cell_tower_rounded,
                    label: 'Beacon',
                    dark: true,
                  ),
                ],
              ),
              const SizedBox(height: 40),
              Text('Beacon', style: Mono.text(88, weight: 500, height: 1)),
              const SizedBox(height: 12),
              Text(
                '電波がなくても、\n近くの避難所まで案内します',
                style: Mono.text(22, weight: 500, height: 1.4),
              ),
              const SizedBox(height: 40),
              MonoCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.location_on_outlined),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '位置情報を許可しますか？',
                            style: Mono.text(17, weight: 600),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'いちばん近い避難所を探して、道を案内するために使います。'
                      '位置情報は端末の外に送りません。',
                      style: Mono.text(14, color: Mono.sub, height: 1.6),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              _pill('許可する', dark: true, onTap: () => _finish(allow: true)),
              const SizedBox(height: 10),
              _pill('許可しない', dark: false, onTap: () => _finish(allow: false)),
              const SizedBox(height: 28),
              MonoCard(
                onTap: _busy ? null : () => startTrialTour(context),
                child: Row(
                  children: [
                    const Icon(Icons.play_circle_outline),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('まず体験してみる', style: Mono.text(17, weight: 600)),
                          const SizedBox(height: 4),
                          Text(
                            '約1分。位置情報なしで、避難の流れを練習できます',
                            style: Mono.text(13, color: Mono.sub, height: 1.5),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
