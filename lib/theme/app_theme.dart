import 'package:flutter/material.dart';

import 'app_colors.dart';

/// アプリの見た目。
///
/// - 通常モード：明るく落ち着いた画面
/// - 緊急モード：暗い背景・大きい文字・ボタンは少なく
///
/// 担当：UI/UX（色・フォントはここだけで変える）
class AppTheme {
  AppTheme._();

  static const navy = Color(0xFF22355A);

  /// ボタンの角の丸み（Figma v2 の「ボタン」）
  static final _buttonShape =
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  static const _buttonPadding = EdgeInsets.symmetric(horizontal: 24, vertical: 12);
  static const _buttonText = TextStyle(fontSize: 16, fontWeight: FontWeight.w700);

  /// 通常モード（Figma v2 の共通部品：ヘッダー・ボタン・下メニュー）
  static ThemeData get normal => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: navy,
          primary: AppColors.navy,
          error: AppColors.danger,
        ),
        scaffoldBackgroundColor: AppColors.background,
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

  static ThemeData get emergency => ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: navy,
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xFF0E1218),
        textTheme: const TextTheme(
          headlineLarge: TextStyle(fontSize: 32, fontWeight: FontWeight.w900),
          titleLarge: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
          bodyLarge: TextStyle(fontSize: 18),
        ),
      );
}
