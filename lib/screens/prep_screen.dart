import 'package:flutter/material.dart';

import '../data/user_profile.dart';
import '../mono/mono_theme.dart';
import '../mono/mono_widgets.dart';
import '../services/personal_advice.dart';
import 'profile_screen.dart';

/// 「あなたの持ち物」：だれにでも必要なもの＋その人に合わせたもの。
///
/// チェックは、そろえたかの確認用（保存はしない）。
class PrepScreen extends StatefulWidget {
  const PrepScreen({super.key});

  @override
  State<PrepScreen> createState() => _PrepScreenState();
}

class _PrepScreenState extends State<PrepScreen> {
  final _checked = <String>{};

  Widget _item(PackItem item) {
    final done = _checked.contains(item.name);
    return CheckboxListTile(
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      value: done,
      onChanged: (_) => setState(
        () => done ? _checked.remove(item.name) : _checked.add(item.name),
      ),
      title: Text(item.name, style: Mono.text(16, height: 1.4)),
      subtitle: item.reason == null
          ? null
          : Text('${item.reason}のため', style: Mono.text(13, color: Mono.sub)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = UserProfile.instance;
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: profile,
          builder: (context, _) {
            final advice = PersonalAdvice(profile);
            final extras = advice.extraItems;
            return ListView(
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
                const MonoTitle('あなたの\n持ち物'),
                const SizedBox(height: 16),
                if (advice.leaveEarly) ...[
                  const MonoNote(
                    'あなたは移動に時間がかかるため、警戒レベル3「高齢者等避難」が出たら、'
                    'すぐに避難を始めてください。',
                    icon: Icons.schedule,
                  ),
                  const SizedBox(height: 16),
                ],
                if (extras.isNotEmpty) ...[
                  Text('あなたに合わせたもの', style: Mono.text(13, color: Mono.sub)),
                  const SizedBox(height: 6),
                  MonoCard(
                    child: Column(children: [for (final i in extras) _item(i)]),
                  ),
                  const SizedBox(height: 20),
                ],
                Text('だれにでも必要なもの', style: Mono.text(13, color: Mono.sub)),
                const SizedBox(height: 6),
                MonoCard(
                  child: Column(
                    children: [for (final i in PersonalAdvice.basics) _item(i)],
                  ),
                ),
                if (!profile.isSet) ...[
                  const SizedBox(height: 20),
                  MonoCard(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const ProfileScreen(),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.person_outline),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            '「あなたについて」に答えると、あなたに合ったものが足されます',
                            style: Mono.text(14, height: 1.5),
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded),
                      ],
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}
