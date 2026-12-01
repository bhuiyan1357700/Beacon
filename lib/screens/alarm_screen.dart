import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../mono/mono_theme.dart';
import '../mono/mono_widgets.dart';
import '../services/services.dart';

/// 埋もれた時のアラーム（Beacon Mono）。
///
/// がれきの下などで動けないときに、周りの人に居場所を知らせる。電波が無くても動く。
/// - 大きな音（笛のような高い音）と振動を、SOS のリズムでくり返す（Services.alarm）
/// - 画面も SOS のリズムで白く光る（「光」のボタンで止められる）
/// - 画面は消えない。「止める」か、この画面を閉じると止まる
class AlarmScreen extends StatefulWidget {
  const AlarmScreen({super.key, this.practice = false});

  /// 体験モードから開いたか（「体験」の札を出す）
  final bool practice;

  @override
  State<AlarmScreen> createState() => _AlarmScreenState();
}

class _AlarmScreenState extends State<AlarmScreen> {
  Timer? _timer;
  int _step = 0;
  bool _flashOn = true;

  bool get _lit => _flashOn && sosPattern[_step].$1;

  @override
  void initState() {
    super.initState();
    Services.alarm.start();
    _schedule();
  }

  void _schedule() {
    _timer = Timer(Duration(milliseconds: sosPattern[_step].$2), () {
      if (!mounted) return;
      setState(() => _step = (_step + 1) % sosPattern.length);
      _schedule();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    Services.alarm.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bg = _lit ? Mono.white : Colors.black;
    final fg = _lit ? Mono.ink : Mono.white;
    final sub = _lit ? Mono.sub : const Color(0xFFA9AEB6);
    return Theme(
      data: Mono.emergencyTheme,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: _lit ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: bg,
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(Mono.side, 16, Mono.side, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (widget.practice)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        border: Border.all(color: fg),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '体験 ・ 本当に音が鳴ります',
                        style: Mono.text(13, weight: 600, color: fg),
                      ),
                    ),
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 24),
                          Semantics(
                            header: true,
                            label: 'SOS アラームを鳴らしています',
                            child: ExcludeSemantics(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  'SOS',
                                  style: Mono.text(
                                    132,
                                    weight: 600,
                                    color: fg,
                                    height: 1,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          ExcludeSemantics(
                            child: Text(
                              'アラームを鳴らしています',
                              style: Mono.text(24, weight: 600, color: fg),
                            ),
                          ),
                          const SizedBox(height: 28),
                          for (final tip in const [
                            '声を出しつづけると体力を使います。音はスマホにまかせましょう',
                            '近くの物をたたいて音を出すのも効きます',
                            '人の声や物音がしたら、大きな声で返事をしてください',
                          ]) ...[
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: fg,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    tip,
                                    style: Mono.text(
                                      16,
                                      color: sub,
                                      height: 1.6,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Theme(
                        data: _lit ? Mono.theme : Mono.emergencyTheme,
                        child: MonoRoundButton(
                          icon: _flashOn
                              ? Icons.flashlight_on_rounded
                              : Icons.flashlight_off_rounded,
                          label: _flashOn ? '画面の光を止める' : '画面を光らせる',
                          caption: _flashOn ? '光 ON' : '光 OFF',
                          // 白く光っているときは黒い丸にする（白の上で見えるように）
                          dark: _lit,
                          onTap: () => setState(() => _flashOn = !_flashOn),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Material(
                          color: _lit ? Mono.ink : Mono.white,
                          borderRadius: BorderRadius.circular(999),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(999),
                            onTap: () => Navigator.of(context).pop(),
                            child: SizedBox(
                              height: 72,
                              child: Center(
                                child: Text(
                                  'アラームを止める',
                                  style: Mono.text(
                                    19,
                                    weight: 600,
                                    color: _lit ? Mono.white : Mono.ink,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
