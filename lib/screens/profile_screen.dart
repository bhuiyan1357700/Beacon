import 'package:flutter/material.dart';

import '../data/user_profile.dart';
import '../mono/mono_theme.dart';
import '../mono/mono_widgets.dart';
import 'prep_screen.dart';

/// 「あなたについて」：年齢・性別・気をつけること（すべて任意）。
///
/// 答えると、警報の画面の「あなたへ」の注意・歩く時間・持ち物が、その人に合わせて変わる。
/// 答えはこの端末の中だけに保存し、外には送らない。
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final profile = UserProfile.instance;
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: profile,
          builder: (context, _) => ListView(
            padding: const EdgeInsets.fromLTRB(Mono.side, 16, Mono.side, 32),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: MonoRoundButton(
                  icon: Icons.arrow_back,
                  label: '戻る',
                  onTap: () => Navigator.of(context).pop(),
                ),
              ),
              const SizedBox(height: 20),
              const MonoTitle('あなたに\nついて'),
              const SizedBox(height: 10),
              Text(
                '答えると、あなたに合った避難のしかたと持ち物を出します。'
                'すべて答えなくても大丈夫です。'
                '答えはこのスマートフォンの中だけに保存し、外には送りません。',
                style: Mono.text(14, color: Mono.sub, height: 1.6),
              ),
              const SizedBox(height: 24),
              _Section(
                title: '年齢',
                child: _Choices<AgeGroup>(
                  values: AgeGroup.values,
                  label: (a) => a.label,
                  selected: (a) => profile.age == a,
                  // もう一度押すと、答えない
                  onTap: (a) => profile.age = profile.age == a ? null : a,
                ),
              ),
              _Section(
                title: '性別',
                note: '持ち物のリストだけに使います（避難所やルートは変わりません）',
                child: _Choices<Gender>(
                  values: Gender.values,
                  label: (g) => g.label,
                  selected: (g) => profile.gender == g,
                  onTap: (g) => profile.gender = profile.gender == g ? null : g,
                ),
              ),
              _Section(
                title: '当てはまるもの（いくつでも）',
                child: _Choices<Need>(
                  values: Need.values,
                  label: (n) => n.label,
                  selected: profile.has,
                  onTap: profile.toggle,
                ),
              ),
              const SizedBox(height: 8),
              Material(
                color: Mono.ink,
                borderRadius: BorderRadius.circular(999),
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const PrepScreen()),
                  ),
                  child: SizedBox(
                    height: 60,
                    child: Center(
                      child: Text(
                        'あなたの持ち物を見る',
                        style: Mono.text(18, weight: 600, color: Mono.white),
                      ),
                    ),
                  ),
                ),
              ),
              if (profile.isSet) ...[
                const SizedBox(height: 10),
                TextButton(
                  onPressed: profile.clear,
                  child: Text(
                    '答えをすべて消す',
                    style: Mono.text(15, weight: 600, color: Mono.sub),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child, this.note});

  final String title;
  final String? note;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: Mono.text(17, weight: 600)),
        ),
        if (note != null) ...[
          const SizedBox(height: 4),
          Text(note!, style: Mono.text(13, color: Mono.sub, height: 1.5)),
        ],
        const SizedBox(height: 10),
        child,
      ],
    ),
  );
}

/// 押して選ぶ丸いボタンの並び（選んでいるものは黒）
class _Choices<T> extends StatelessWidget {
  const _Choices({
    required this.values,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final List<T> values;
  final String Function(T) label;
  final bool Function(T) selected;
  final void Function(T) onTap;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final v in values)
        Semantics(
          button: true,
          selected: selected(v),
          child: Material(
            color: selected(v) ? Mono.ink : Mono.white,
            borderRadius: BorderRadius.circular(999),
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () => onTap(v),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (selected(v)) ...[
                      Icon(Icons.check, size: 18, color: Mono.white),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      label(v),
                      style: Mono.text(
                        15,
                        weight: 500,
                        color: selected(v) ? Mono.white : Mono.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
    ],
  );
}
