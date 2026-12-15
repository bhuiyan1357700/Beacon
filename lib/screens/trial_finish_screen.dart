import 'package:flutter/material.dart';

import '../mono/mono_theme.dart';
import '../mono/mono_widgets.dart';
import 'profile_screen.dart';

/// ガイドつきの体験の終わり：できたことの確認と、本番の準備へ。
class TrialFinishScreen extends StatelessWidget {
  const TrialFinishScreen({super.key, required this.onAgain});

  /// 「もう一度体験する」
  final VoidCallback onAgain;

  static const _done = [
    '警報が出たら、いちばん近い避難所と道が出る',
    '曲がる所を、矢印と声で案内してくれる',
    '着いたら、家族に「無事です」を送れる',
  ];

  static const _next = [
    '「あなたについて」に答えて、あなたに合った避難のしかたと持ち物を見ておく',
    '位置情報を許可しておく（電波が無くても、近くの避難所が分かります）',
    '家・職場・学校を「よくいる場所」に登録して、その近くの避難所を見ておく',
    '家・職場・学校など、よくいる場所の近くの避難所を見ておく',
    '「体験」から、ほかの災害（津波・洪水など）も練習しておく',
  ];

  Widget _list(List<String> items, IconData icon) => Column(
    children: [
      for (final item in items)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 20),
              const SizedBox(width: 10),
              Expanded(child: Text(item, style: Mono.text(15, height: 1.5))),
            ],
          ),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(Mono.side, 24, Mono.side, 24),
          children: [
            Text(
              '体験\nおつかれさまでした',
              style: Mono.text(44, weight: 500, height: 1.1),
            ),
            const SizedBox(height: 24),
            Text('できたこと', style: Mono.text(13, color: Mono.sub)),
            const SizedBox(height: 10),
            MonoCard(child: _list(_done, Icons.check_circle_outline)),
            const SizedBox(height: 24),
            Text('本番に備えて', style: Mono.text(13, color: Mono.sub)),
            const SizedBox(height: 10),
            MonoCard(child: _list(_next, Icons.arrow_forward)),
            const SizedBox(height: 28),
            Material(
              color: Mono.ink,
              borderRadius: BorderRadius.circular(999),
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                // 体験を始めた画面に戻ってから、「あなたについて」を開く
                onTap: () => Navigator.of(context).pushReplacement(
                  MaterialPageRoute<void>(
                    builder: (_) => const ProfileScreen(),
                  ),
                ),
                child: SizedBox(
                  height: 60,
                  child: Center(
                    child: Text(
                      '本番の準備をする',
                      style: Mono.text(18, weight: 600, color: Mono.white),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Material(
              color: Mono.white,
              borderRadius: BorderRadius.circular(999),
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () {
                  Navigator.of(context).pop();
                  onAgain();
                },
                child: SizedBox(
                  height: 60,
                  child: Center(
                    child: Text(
                      'もう一度体験する',
                      style: Mono.text(18, weight: 600, color: Mono.ink),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
