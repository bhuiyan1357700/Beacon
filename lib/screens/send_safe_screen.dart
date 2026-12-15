import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/shelter.dart';
import '../mono/mono_theme.dart';
import '../mono/mono_widgets.dart';
import '../services/services.dart';
import '../services/trial_tour.dart';
import '../widgets/trial_coach.dart';
import 'trial.dart';

/// 「無事です」を送る（Beacon Mono・暗い画面）。
///
/// - 様子（無事です／けがをしています）を選ぶと、送る文ができる（直せる）
/// - いる場所：避難所の名前（着いたとき）と、地図のリンク
/// - 送り方：SMS・ほかのアプリ（共有）・災害用伝言ダイヤル（171）
///
/// アプリが勝手に送ることはない。送るのは、開いたアプリで本人が押す。
class SendSafeScreen extends StatefulWidget {
  const SendSafeScreen({super.key, this.shelter, this.practice = false});

  /// 着いた避難所（いる場所として文に入れる）
  final Shelter? shelter;

  /// 体験モードから開いたか（文に「体験・練習です」と入れる）
  final bool practice;

  @override
  State<SendSafeScreen> createState() => _SendSafeScreenState();
}

const _c = MonoColors.dark;

class _SendSafeScreenState extends State<SendSafeScreen> {
  final _text = TextEditingController();
  bool _injured = false;
  GeoPoint? _here;
  bool _demo = false;

  @override
  void initState() {
    super.initState();
    _compose();
    _locate();
  }

  Future<void> _locate() async {
    try {
      final here = await Services.location.currentPosition();
      if (!mounted) return;
      final location = Services.location;
      _demo = location is AppLocationService && location.usingDemo;
      // 体験・デモでは本当には歩いていない（現在地は出発の場所のまま）ので、着いた避難所の場所にする
      _here = _demo || widget.practice
          ? widget.shelter?.location ?? here
          : here;
      _compose();
    } on LocationUnavailableException {
      // 場所が分からなくても、文だけで送れる
    }
  }

  void _compose() {
    _text.text = safetyMessage(
      injured: _injured,
      place: widget.shelter?.name,
      location: _here,
      demoLocation: _demo,
      practice: widget.practice,
    );
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _sms() async {
    final opened = await Services.messages.openSms(_text.text);
    if (!opened && mounted) {
      _tell('SMS のアプリを開けませんでした。ほかのアプリで送ってください。');
    }
  }

  Future<void> _dial171() async {
    final opened = await Services.messages.dial('171');
    if (!opened && mounted) {
      _tell('電話のアプリを開けませんでした。電話で 171 にかけてください。');
    }
  }

  void _tell(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Theme(
        data: Mono.emergencyTheme,
        child: Scaffold(
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(Mono.side, 16, Mono.side, 24),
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
                TrialCoach(
                  step: TrialStep.safe,
                  onFinish: () => finishTrialTour(context),
                ),
                Semantics(
                  header: true,
                  child: Text(
                    '無事ですを\n送る',
                    style: Mono.text(
                      52,
                      weight: 500,
                      color: _c.ink,
                      height: 1.1,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  '家族や友だちに、いまの様子といる場所を知らせます',
                  style: Mono.text(15, color: _c.sub, height: 1.5),
                ),
                const SizedBox(height: 24),
                Text('いまの様子', style: Mono.text(13, color: _c.sub)),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: MonoToggle(
                    labels: const ['無事です', 'けがをしています'],
                    selected: _injured ? 1 : 0,
                    onChanged: (i) => setState(() {
                      _injured = i == 1;
                      _compose();
                    }),
                  ),
                ),
                const SizedBox(height: 20),
                Text('送る文（直せます）', style: Mono.text(13, color: _c.sub)),
                const SizedBox(height: 10),
                MonoCard(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                  child: TextField(
                    controller: _text,
                    maxLines: null,
                    style: Mono.text(16, color: _c.ink, height: 1.6),
                    cursorColor: _c.ink,
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      filled: false,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                _Pill(
                  icon: Icons.sms_outlined,
                  label: 'SMS で送る',
                  primary: true,
                  onTap: _sms,
                ),
                const SizedBox(height: 10),
                _Pill(
                  icon: Icons.ios_share_rounded,
                  label: 'ほかのアプリで送る（LINE など）',
                  onTap: () => Services.messages.share(_text.text),
                ),
                const SizedBox(height: 10),
                MonoCard(
                  onTap: _dial171,
                  child: Row(
                    children: [
                      Icon(Icons.phone_in_talk_rounded, color: _c.ink),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '災害用伝言ダイヤル 171',
                              style: Mono.text(17, weight: 600, color: _c.ink),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '声で無事を残せます。家族は 171 にかけて聞けます',
                              style: Mono.text(13, color: _c.sub, height: 1.5),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                MonoNote(
                  'データ通信がつながらないときも、SMS は届くことがあります。'
                  '送るボタンは、開いたアプリで自分で押してください。',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 横いっぱいのボタン（primary は白、ほかは暗い色）
class _Pill extends StatelessWidget {
  const _Pill({
    required this.icon,
    required this.label,
    required this.onTap,
    this.primary = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final fg = primary ? _c.onInk : _c.ink;
    return Material(
      color: primary ? _c.ink : _c.card,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: fg),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: Mono.text(17, weight: 600, color: fg),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
