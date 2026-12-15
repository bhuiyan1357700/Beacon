import 'package:flutter/material.dart';

import '../mono/mono_theme.dart';
import '../services/trial_tour.dart';

/// ガイドつきの体験のときだけ、画面の上に出す説明のカード（「体験 2/4」と説明）。
///
/// 体験していないときは何も出さない。出したときに、体験の段階を [step] まで進める。
/// 右上の「やめる」で体験をやめる。最後の段階では「体験を終える」を出す。
class TrialCoach extends StatefulWidget {
  const TrialCoach({super.key, required this.step, this.onFinish});

  final TrialStep step;

  /// 「体験を終える」を押したとき（最後の段階だけ）
  final VoidCallback? onFinish;

  @override
  State<TrialCoach> createState() => _TrialCoachState();
}

class _TrialCoachState extends State<TrialCoach> {
  @override
  void initState() {
    super.initState();
    TrialTour.instance.reached(widget.step);
  }

  @override
  Widget build(BuildContext context) {
    final tour = TrialTour.instance;
    if (!tour.active) return const SizedBox.shrink();
    final step = widget.step;
    final last = step == TrialStep.values.last;
    // 明るい画面でも暗い画面（緊急モード）でも目立つよう、白いカードに黒い文字
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Semantics(
        container: true,
        label: '体験 ${step.number}/${TrialStep.values.length}',
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 14, 10, 16),
          decoration: BoxDecoration(
            color: Mono.white,
            borderRadius: BorderRadius.circular(Mono.radiusSmall),
            border: Border.all(color: Mono.red, width: 2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Mono.red,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '体験 ${step.number}/${TrialStep.values.length}',
                      style: Mono.text(12, weight: 600, color: Mono.white),
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => tour.leave(context),
                    child: Text(
                      'やめる',
                      style: Mono.text(14, weight: 600, color: Mono.sub),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                step.tip,
                style: Mono.text(15, color: Mono.ink, height: 1.6),
              ),
              if (last && widget.onFinish != null) ...[
                const SizedBox(height: 12),
                Material(
                  color: Mono.ink,
                  borderRadius: BorderRadius.circular(999),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: widget.onFinish,
                    child: SizedBox(
                      height: 52,
                      child: Center(
                        child: Text(
                          '体験を終える',
                          style: Mono.text(16, weight: 600, color: Mono.white),
                        ),
                      ),
                    ),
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
