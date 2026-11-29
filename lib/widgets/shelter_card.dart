import 'package:flutter/material.dart';

import '../services/shelter_finder.dart';
import '../theme/app_theme.dart';
import 'beacon_button.dart';

/// 避難所のカード：名前・距離・徒歩の時間・案内のボタン。全部の画面でこれを使う。
///
/// - ふつう：ボタンは右（文字を大きくしているときは下）
/// - [prominent]：大きいカード（緊急モードの「いちばん近い避難所」）。ボタンは下に横いっぱい
/// - [highlightColor]：枠をその色にする（その災害の色）
/// - [children]：名前の下に入れるもの（注意・地図など）
class ShelterCard extends StatelessWidget {
  const ShelterCard({
    super.key,
    required this.name,
    this.heading,
    this.headingColor,
    this.distanceMeters,
    this.straightLine = false,
    this.detailSuffix = '',
    this.actionLabel,
    this.onAction,
    this.actionKind = BeaconButtonKind.main,
    this.highlightColor,
    this.prominent = false,
    this.children = const [],
  });

  final String name;

  /// 名前の上の小さな見出し（例：「最寄りの避難所（地震）」）
  final String? heading;
  final Color? headingColor;

  /// 距離（メートル）。null なら距離と時間を出さない。
  final double? distanceMeters;

  /// 直線距離か（ルートの距離でないときは「直線」と書く）
  final bool straightLine;

  /// 距離のうしろに付ける文（例：「 ・ 注意あり」）
  final String detailSuffix;

  final String? actionLabel;
  final VoidCallback? onAction;
  final BeaconButtonKind actionKind;
  final Color? highlightColor;
  final bool prominent;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final meters = distanceMeters;
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (heading case final h?) ...[
          Text(
            h,
            style: TextStyle(
              fontSize: AppFontSize.caption,
              fontWeight: headingColor == null
                  ? FontWeight.w400
                  : FontWeight.w700,
              color: headingColor ?? AppColors.textSub,
            ),
          ),
          const SizedBox(height: AppSpace.xs),
        ],
        Text(
          name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: prominent ? AppFontSize.title : AppFontSize.label,
            fontWeight: FontWeight.w700,
            color: AppColors.text,
          ),
        ),
        if (meters != null) ...[
          const SizedBox(height: AppSpace.xs),
          Text(
            '${straightLine ? '直線 ' : ''}${formatDistance(meters)} ・ '
            '${formatWalkTime(meters)}$detailSuffix',
            style: const TextStyle(
              fontSize: AppFontSize.body,
              color: AppColors.textSub,
            ),
          ),
        ],
      ],
    );

    final label = actionLabel;
    final button = label == null
        ? null
        : BeaconButton(
            label: label,
            onPressed: onAction,
            kind: actionKind,
            expand: prominent,
          );

    // 文字を大きくしているときは、ボタンを名前の下に回す（横に並べると、はみ出すため）
    final bigText = MediaQuery.textScalerOf(context).scale(1) > 1.4;
    final stacked = prominent || bigText;

    return Container(
      padding: const EdgeInsets.all(AppSpace.l),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(
          prominent ? AppRadius.largeCard : AppRadius.card,
        ),
        border: highlightColor == null
            ? null
            : Border.all(color: highlightColor!, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (stacked || button == null)
            info
          else
            Row(
              children: [
                Expanded(child: info),
                const SizedBox(width: AppSpace.m),
                button,
              ],
            ),
          for (final child in children) ...[
            const SizedBox(height: AppSpace.m),
            child,
          ],
          if (stacked && button != null) ...[
            const SizedBox(height: AppSpace.l),
            if (prominent)
              button
            else
              Align(alignment: Alignment.centerLeft, child: button),
          ],
        ],
      ),
    );
  }
}
