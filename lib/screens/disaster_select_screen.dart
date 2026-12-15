import 'package:flutter/material.dart';

import '../data/shelter_repository.dart';
import '../models/disaster_type.dart';
import '../mono/mono_nav.dart';
import '../mono/mono_theme.dart';
import '../mono/mono_widgets.dart';
import '../services/services.dart';
import '../services/shelter_finder.dart';
import 'emergency_screen.dart';
import 'trial.dart';

/// 災害を選ぶ（Beacon Mono）。参考：World Time の一覧。
///
/// 1行に1つの災害：左に「まずやること」と名前、右に近く（5km以内）の対応する避難所の数を大きく。
/// 体験（練習）のときは、上に黒い札「体験モード」。
class DisasterSelectScreen extends StatefulWidget {
  const DisasterSelectScreen({super.key, this.practice = true});

  final bool practice;

  @override
  State<DisasterSelectScreen> createState() => _DisasterSelectScreenState();
}

class _DisasterSelectScreenState extends State<DisasterSelectScreen> {
  bool get practice => widget.practice;

  /// 数える範囲（メートル）
  static const _nearMeters = 5000.0;

  GeoPoint? _here;

  @override
  void initState() {
    super.initState();
    _locate();
    ShelterRepository.revision.addListener(_refresh);
  }

  @override
  void dispose() {
    ShelterRepository.revision.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _locate() async {
    try {
      final here = await Services.location.currentPosition();
      if (mounted) setState(() => _here = here);
    } on LocationUnavailableException {
      // 位置が分からないときは、数を「―」にする
    }
  }

  static String _hint(DisasterType type) => switch (type) {
    DisasterType.earthquake => '身を守ってから避難',
    DisasterType.tsunami => 'すぐ高い場所へ。戻らない',
    DisasterType.flood => '川から離れ、早めに避難',
    DisasterType.landslide => 'がけや斜面から離れる',
    DisasterType.stormSurge => '海岸から離れ、高い所へ',
    DisasterType.fire => '風上の広い場所へ',
    DisasterType.inlandFlood => '低い土地や地下から離れる',
    DisasterType.volcano => '火口から離れ、頑丈な建物へ',
  };

  /// 近く（5km以内）の、[type] に対応している避難所の数。位置が分からなければ null
  int? _count(DisasterType type) {
    final here = _here;
    if (here == null) return null;
    return ShelterFinder(ShelterRepository.shelters)
        .countWithin(type, here.latitude, here.longitude, _nearMeters);
  }

  @override
  Widget build(BuildContext context) {
    final list = ListView(
      padding: const EdgeInsets.fromLTRB(Mono.side, 20, Mono.side, 24),
      children: [
        Row(
          children: [
            if (!practice)
              MonoRoundButton(
                icon: Icons.arrow_back,
                label: '戻る',
                onTap: () => Navigator.of(context).pop(),
              ),
            const SizedBox(width: 12),
            if (practice)
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Mono.ink,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '体験モード ・ これは練習です',
                      style: Mono.text(13, weight: 500, color: Mono.white),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 24),
        MonoTitle(practice ? '体験' : '災害を選ぶ'),
        const SizedBox(height: 6),
        Text(
          '${practice ? '練習したい災害を選ぶと、警報が出たときの画面になります' : 'いま起きている災害を選んでください'}'
          '\n数字は、いる場所から5km以内の避難所の数です',
          style: Mono.text(13, color: Mono.sub),
        ),
        const SizedBox(height: 20),
        if (practice) ...[
          MonoCard(
            dark: true,
            onTap: () => startTrialTour(context),
            child: Row(
              children: [
                Icon(Icons.play_circle_outline, color: Mono.white),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ガイドつきで体験する',
                        style: Mono.text(17, weight: 600, color: Mono.white),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '約1分。説明を読みながら、警報から到着までを通しで練習します',
                        style: Mono.text(
                          13,
                          color: Mono.white.withValues(alpha: 0.75),
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: Mono.white),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        for (final type in DisasterType.displayOrder) ...[
          _DisasterRow(
            type: type,
            count: _count(type),
            hint: _hint(type),
            onTap: _count(type) == 0
                ? null
                : () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => EmergencyScreen(
                        disasterType: type,
                        practice: practice,
                      ),
                    ),
                  ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
    if (!practice) return Scaffold(body: SafeArea(child: list));
    return MonoTabScaffold(tab: MonoTab.practice, body: list);
  }
}

class _DisasterRow extends StatelessWidget {
  const _DisasterRow({
    required this.type,
    required this.count,
    required this.hint,
    required this.onTap,
  });

  final DisasterType type;

  /// 近くの避難所の数。位置が分からなければ null（「―」と出す）
  final int? count;
  final String hint;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onTap == null ? 0.45 : 1,
      child: MonoCard(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(20, 16, 22, 16),
        child: Row(
          children: [
            // その災害の色（色と名前の両方で分かるように）
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: type.color.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(type.icon, color: type.color, size: 24),
            ),
            const SizedBox(width: 16),
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(hint, style: Mono.text(12, color: Mono.sub)),
                  const SizedBox(height: 2),
                  Text(type.shortLabel, style: Mono.text(19, weight: 500)),
                ],
              ),
            ),
            // 数字はカードの右端にそろえる（入りきらなければ小さくする）
            Expanded(
              flex: 2,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: count == null ? '―' : '$count',
                        style: Mono.text(34, weight: 500, height: 1),
                      ),
                      TextSpan(
                        text: 'か所',
                        style: Mono.text(13, color: Mono.sub),
                      ),
                    ],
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
