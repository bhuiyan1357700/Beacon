import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/shelter_repository.dart';
import '../models/disaster_type.dart';
import '../models/shelter.dart';
import '../theme/app_theme.dart';
import '../widgets/app_icon.dart';
import '../widgets/beacon_button.dart';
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
          // 文字を大きくして入りきらないときは、スクロールできるようにする
          child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.screen,
                0,
                AppSpace.screen,
                AppSpace.xl,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: box.maxHeight - AppSpace.xl,
                ),
                child: IntrinsicHeight(
                  child: Column(
                    children: [
                      const Spacer(flex: 2),
                      const SizedBox(height: AppSpace.xl),
                      // 緑のチェック（安全）と、文字でも「着きました」
                      AppIcon.arrived.build(),
                      const SizedBox(height: AppSpace.xl),
                      const Text(
                        '避難所に着きました',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.text,
                          fontSize: AppFontSize.emergency,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: AppSpace.l),
                      const Text(
                        '係の人の指示に従ってください。落ち着いたら、家族に無事を知らせましょう。',
                        style: TextStyle(
                          color: AppColors.textSub,
                          fontSize: AppFontSize.label,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: AppSpace.xl),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(AppSpace.l),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(
                            AppRadius.largeCard,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              '到着した避難所',
                              style: TextStyle(
                                color: AppColors.textSub,
                                fontSize: AppFontSize.caption,
                              ),
                            ),
                            const SizedBox(height: AppSpace.xs),
                            Text(
                              shelter.name,
                              style: const TextStyle(
                                color: AppColors.text,
                                fontSize: AppFontSize.title,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: AppSpace.xs),
                            Text(
                              '${shelter.address} ・ $supportedに対応',
                              style: const TextStyle(
                                color: AppColors.textSub,
                                fontSize: AppFontSize.body,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (caution != null) ...[
                        const SizedBox(height: AppSpace.m),
                        NoticeBox.caution(caution),
                      ],
                      const Spacer(flex: 3),
                      const SizedBox(height: AppSpace.xl),
                      // 中間報告会のあとで作る機能。今は押せない。
                      const DashedBorder(
                        color: AppColors.textMuted,
                        child: SizedBox(
                          width: double.infinity,
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              vertical: AppSpace.m,
                              horizontal: AppSpace.s,
                            ),
                            child: Column(
                              children: [
                                Text(
                                  '家族に「無事です」を送る',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: AppColors.textSub,
                                    fontSize: AppFontSize.label,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                SizedBox(height: AppSpace.xs),
                                Text(
                                  '準備中',
                                  style: TextStyle(
                                    color: AppColors.textMuted,
                                    fontSize: AppFontSize.caption,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpace.l),
                      BeaconButton(
                        label: 'ホームに戻る',
                        expand: true,
                        onPressed: () => Navigator.of(context)
                            .pushAndRemoveUntil(
                              MaterialPageRoute<void>(
                                builder: (_) => const HomeScreen(),
                              ),
                              (_) => false,
                            ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
