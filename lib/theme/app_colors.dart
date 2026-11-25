import 'package:flutter/material.dart';

/// Figma v2 の色。画面ではここの名前を使い、色の数字を直接書かない。
class AppColors {
  AppColors._();

  /// ヘッダー・メインのボタン
  static const navy = Color(0xFF22355A);

  /// 通常モードの背景
  static const background = Color(0xFFF3F5F8);

  /// カードなど
  static const surface = Colors.white;

  /// 本文の文字
  static const text = Color(0xFF1B2433);

  /// 補足の文字
  static const textSub = Color(0xFF5D6878);

  /// さらに薄い文字（選ばれていない下メニューなど）
  static const textMuted = Color(0xFF8A94A6);

  /// 枠線
  static const border = Color(0xFFD8DEE7);

  /// 少し濃い枠線（サブのボタン）
  static const borderStrong = Color(0xFFC9D1DC);

  /// 「今すぐ避難する」など危険のボタン
  static const danger = Color(0xFFD32F2F);

  /// 安全・完了（オフライン準備OK・到着）
  static const safe = Color(0xFF2E7D32);
  static const safeBackground = Color(0xFFE3F2E5);

  /// 地図の背景
  static const mapBackground = Color(0xFFDCE3EC);

  /// 設定画面のグループの背景
  static const panel = Color(0xBFD9D9D9);
}
