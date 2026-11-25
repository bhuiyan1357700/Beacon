import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/shelter_repository.dart';
import '../models/disaster_type.dart';
import '../models/shelter.dart';
import '../theme/app_colors.dart';
import '../widgets/app_icon.dart';
import '../widgets/dashed_border.dart';
import '../widgets/notice_box.dart';
import 'home_screen.dart';

/// 到着画面。Figma「到着 v2」。ナビで避難所に着いたら開く。
class ArrivalScreen extends StatelessWidget {
  const ArrivalScreen({super.key, required this.shelter, this.disasterType});

  final Shelter shelter;

  /// どの災害で避難してきたか（注意事項を出すため）。分からなければ null。
  final DisasterType? disasterType;

  @override
  Widget build(BuildContext context) {
    // 「〜に対応」には、データで指定されている災害だけを出す
    // （地震など、指定が無くアプリで推定した災害は出さない）
    final supported = [
      for (final type in DisasterType.displayOrder)
        if (shelter.supports(type) && ShelterRepository.typeNote(type) == null)
          type.shortLabel,
    ].join('・');
    final type = disasterType;
    final caution = type != null && shelter.needsCautionFor(type)
        ? (shelter.note.isEmpty
              ? '${type.shortLabel}のときは注意して利用してください'
              : shelter.note)
        : null;

    // ヘッダーが無い明るい画面なので、上の時計などを黒い文字にする
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Column(
              children: [
                const Spacer(flex: 2),
                AppIcon.arrived.build(),
                const SizedBox(height: 20),
                const Text(
                  '避難所に着きました',
                  style: TextStyle(
                    color: AppColors.text,
                    fontSize: 30,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 20),
                const SizedBox(
                  width: 340,
                  child: Text(
                    '係の人の指示に従ってください。落ち着いたら、家族に無事を知らせましょう。',
                    style: TextStyle(color: AppColors.textSub, fontSize: 16),
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '到着した避難所',
                        style: TextStyle(
                          color: AppColors.textSub,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        shelter.name,
                        style: const TextStyle(
                          color: AppColors.text,
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${shelter.address} ・ $supportedに対応',
                        style: const TextStyle(
                          color: AppColors.textSub,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
                if (caution != null) ...[
                  const SizedBox(height: 12),
                  NoticeBox.caution(caution),
                ],
                const Spacer(flex: 3),
                // 中間報告会のあとで作る機能。今は押せない。
                const DashedBorder(
                  color: AppColors.borderStrong,
                  child: SizedBox(
                    width: double.infinity,
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: Column(
                        children: [
                          Text(
                            '家族に「無事です」を送る',
                            style: TextStyle(
                              color: AppColors.textSub,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            '中間報告会のあと',
                            style: TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute<void>(
                        builder: (_) => const HomeScreen(),
                      ),
                      (_) => false,
                    ),
                    child: const Text('ホームに戻る'),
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
