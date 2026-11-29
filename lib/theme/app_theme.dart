import 'package:flutter/material.dart';

import 'app_colors.dart';

/// アプリの見た目。
///
/// 明るく落ち着いた画面。緊急モードは、ヘッダーなどを災害の色にする（各画面で）。
///
/// 担当：UI/UX（色・フォントはここだけで変える）
class AppTheme {
  AppTheme._();

  /// ボタンの角の丸み（Figma v2 の「ボタン」）
  static final _buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(12),
  );
  static const _buttonPadding = EdgeInsets.symmetric(
    horizontal: 24,
    vertical: 12,
  );
  static const _buttonText = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w700,
  );

  /// 通常モード（Figma v2 の共通部品：ヘッダー・ボタン・下メニュー）
  static ThemeData get normal => ThemeData(
    useMaterial3: true,
    // 色は自分で決める（fromSeed だと、スイッチや下から出る画面が
    // うすい紫がかった色になり「いかにも自動で作った」見た目になる）
    colorScheme: const ColorScheme.light(
      primary: AppColors.navy,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFDCE3EE),
      onPrimaryContainer: AppColors.navy,
      secondary: AppColors.navy,
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFFDCE3EE),
      onSecondaryContainer: AppColors.navy,
      surface: AppColors.surface,
      onSurface: AppColors.text,
      onSurfaceVariant: AppColors.textSub,
      surfaceTint: Colors.transparent,
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: Color(0xFFF7F8FA),
      surfaceContainer: Color(0xFFF3F5F8),
      surfaceContainerHigh: Color(0xFFEDF0F4),
      surfaceContainerHighest: Color(0xFFE6EAF0),
      outline: AppColors.borderStrong,
      outlineVariant: AppColors.border,
      error: AppColors.danger,
      onError: Colors.white,
      inverseSurface: AppColors.text,
      onInverseSurface: Colors.white,
    ),
    scaffoldBackgroundColor: AppColors.background,
    splashFactory: InkRipple.splashFactory,
    dividerTheme: const DividerThemeData(color: AppColors.border),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.text,
    ),
    // ヘッダー：紺色・白い太字・中央
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.navy,
      foregroundColor: Colors.white,
      centerTitle: true,
      toolbarHeight: 56,
      titleTextStyle: TextStyle(
        color: Colors.white,
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
    ),
    // ボタン（メイン）
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.navy,
        foregroundColor: Colors.white,
        shape: _buttonShape,
        padding: _buttonPadding,
        textStyle: _buttonText,
      ),
    ),
    // ボタン（サブ）
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: AppColors.text,
        side: const BorderSide(color: AppColors.borderStrong, width: 1.5),
        shape: _buttonShape,
        padding: _buttonPadding,
        textStyle: _buttonText,
      ),
    ),
    // 下メニュー：白・上に線・選んでいるものは紺の太字
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      indicatorColor: Colors.transparent,
      height: 72,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.navy,
              )
            : const TextStyle(fontSize: 12, color: AppColors.textMuted),
      ),
    ),
  );
}
