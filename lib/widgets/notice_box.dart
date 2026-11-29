import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// お知らせの枠（面の色だけで分ける。枠線は付けない）。
/// - caution：注意して使う避難所（神戸市データの「△」と備考）
/// - info：データの説明（例：地震は神戸市の指定が無いので、すべての避難場所を出している）
///
/// 色だけに頼らないよう、必ずアイコンを付ける。
class NoticeBox extends StatelessWidget {
  const NoticeBox.caution(this.text, {super.key}) : _caution = true;
  const NoticeBox.info(this.text, {super.key}) : _caution = false;

  final String text;
  final bool _caution;

  @override
  Widget build(BuildContext context) {
    final color = _caution ? AppColors.caution : AppColors.textSub;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.m,
        vertical: AppSpace.s,
      ),
      decoration: BoxDecoration(
        color: _caution
            ? AppColors.cautionBackground
            : AppColors.infoBackground,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            _caution ? Icons.warning_amber_rounded : Icons.info_outline,
            size: 20,
            color: color,
          ),
          const SizedBox(width: AppSpace.s),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: AppFontSize.body,
                height: 1.5,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
