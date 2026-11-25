import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// お知らせの枠。
/// - caution：注意して使う避難所（神戸市データの「△」と備考）
/// - info：データの説明（例：地震は神戸市の指定が無いので、すべての避難場所を出している）
class NoticeBox extends StatelessWidget {
  const NoticeBox.caution(this.text, {super.key}) : _caution = true;
  const NoticeBox.info(this.text, {super.key}) : _caution = false;

  final String text;
  final bool _caution;

  @override
  Widget build(BuildContext context) {
    final color = _caution ? const Color(0xFF8A5A00) : AppColors.textSub;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: _caution ? const Color(0xFFFFF4D6) : const Color(0xFFEEF2F7),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: _caution ? const Color(0xFFE6C36A) : AppColors.border,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            _caution ? Icons.warning_amber_rounded : Icons.info_outline,
            size: 18,
            color: color,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: TextStyle(fontSize: 13, color: color)),
          ),
        ],
      ),
    );
  }
}
