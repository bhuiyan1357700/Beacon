import 'package:flutter/material.dart';

/// Beacon Mono のデザイン：白黒・大きな数字・やわらかいグレーのカード。
///
/// - 色はほぼ白・グレー・黒だけ。選んでいるものは黒、それ以外は明るいグレー
/// - 赤は「ルートの線」「現在の位置の印」「今すぐ避難する」だけに使う
/// - 数字と英字は Space Grotesk、日本語は BIZ UDPゴシック（どちらもアプリの中に入れている）
class Mono {
  Mono._();

  /// 画面の背景
  static const background = Color(0xFFE9E9E9);

  /// カード（背景より少し明るいグレー）
  static const card = Color(0xFFF3F3F3);

  /// カードの縁（上から光が当たったような白い線）
  static const cardEdge = Color(0xFFFFFFFF);

  /// 選んでいるもの・メインのボタン
  static const ink = Color(0xFF111111);

  /// 補足の文字
  static const sub = Color(0xFF626262); // 背景の上で 4.5:1 以上

  /// さらに薄い文字（前後の案内・黒いカードの上の補足）。
  /// 背景の上で 3:1 以上（大きい文字だけに使う）、黒の上で 4.5:1 以上
  static const faint = Color(0xFF858585);

  /// 白
  static const white = Color(0xFFFFFFFF);

  /// アクセント（ルートの線・位置の印・危険）
  static const red = Color(0xFFE2343A);

  /// 地図の背景（地図の絵が読めないとき）
  static const map = Color(0xFFD9D9D9);

  /// 数字・英字のフォント（日本語は fallback の BIZ UDPゴシック）
  static const font = 'SpaceGrotesk';
  static const fallback = ['BIZUDPGothic'];

  /// 文字のスタイル。[weight] は 300〜700（Space Grotesk は太さを変えられるフォント）。
  /// [color] を渡さなければ、テーマの文字の色（通常は黒、緊急モードは白）になる。
  static TextStyle text(
    double size, {
    double weight = 400,
    Color? color,
    double? height,
    double? letterSpacing,
  }) => TextStyle(
    fontFamily: font,
    fontFamilyFallback: fallback,
    fontSize: size,
    height: height,
    letterSpacing: letterSpacing ?? (size >= 40 ? -size * 0.03 : 0),
    color: color,
    fontWeight: weight >= 600 ? FontWeight.w700 : FontWeight.w400,
    fontVariations: [FontVariation.weight(weight)],
  );

  /// 角の丸み
  static const radius = 28.0;
  static const radiusSmall = 20.0;

  /// 画面の左右の余白
  static const side = 20.0;

  /// 緊急モードのテーマ（暗い背景・白い文字）。緊急モード・道案内・到着の画面で使う。
  /// Figma「スタイル」の「背景（緊急）#0E1218」。
  static ThemeData get emergencyTheme {
    const c = MonoColors.dark;
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: font,
      fontFamilyFallback: fallback,
      scaffoldBackgroundColor: c.background,
      textTheme: ThemeData(brightness: Brightness.dark).textTheme
          .apply(bodyColor: c.ink, displayColor: c.ink),
      colorScheme: ColorScheme.dark(
        primary: c.ink,
        onPrimary: c.onInk,
        secondary: c.ink,
        onSecondary: c.onInk,
        surface: c.card,
        onSurface: c.ink,
        onSurfaceVariant: c.sub,
        surfaceTint: Colors.transparent,
        outline: c.faint,
        outlineVariant: c.cardEdge,
        error: red,
      ),
      splashFactory: InkRipple.splashFactory,
    );
  }

  static ThemeData get theme => ThemeData(
    useMaterial3: true,
    fontFamily: font,
    fontFamilyFallback: fallback,
    scaffoldBackgroundColor: background,
    textTheme: ThemeData().textTheme.apply(bodyColor: ink, displayColor: ink),
    colorScheme: const ColorScheme.light(
      primary: ink,
      onPrimary: white,
      secondary: ink,
      onSecondary: white,
      surface: card,
      onSurface: ink,
      onSurfaceVariant: sub,
      surfaceTint: Colors.transparent,
      outline: faint,
      outlineVariant: cardEdge,
      error: red,
    ),
    splashFactory: InkRipple.splashFactory,
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(white),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? ink : faint,
      ),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: background,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(radius)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: ink,
      contentTextStyle: text(14, color: white),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radiusSmall),
      ),
    ),
  );
}

/// 画面の色の組み合わせ。通常（明るいグレー）と、緊急モード（暗い）。
///
/// 部品は [MonoColors.of] で、今のテーマに合う色を取り出す。
/// 「ink」は文字の色で、選んでいるもの（いちばん近い避難所など）の面の色でもある。
/// 通常は黒い面に白い文字、緊急モードは白い面に黒い文字になる。
class MonoColors {
  const MonoColors({
    required this.background,
    required this.card,
    required this.cardEdge,
    required this.ink,
    required this.onInk,
    required this.onInkSub,
    required this.sub,
    required this.faint,
    required this.button,
  });

  /// 画面の背景
  final Color background;

  /// カード
  final Color card;

  /// カードの縁
  final Color cardEdge;

  /// 文字の色・選んでいるものの面の色
  final Color ink;

  /// [ink] の面の上の文字
  final Color onInk;

  /// [ink] の面の上の補足の文字（4.5:1 以上）
  final Color onInkSub;

  /// 補足の文字（背景・カードの上で 4.5:1 以上）
  final Color sub;

  /// うすい文字（大きい文字だけ。3:1 以上）
  final Color faint;

  /// 丸いボタン・ピルの面
  final Color button;

  static const light = MonoColors(
    background: Mono.background,
    card: Mono.card,
    cardEdge: Mono.cardEdge,
    ink: Mono.ink,
    onInk: Mono.white,
    onInkSub: Mono.faint,
    sub: Mono.sub,
    faint: Mono.faint,
    button: Mono.white,
  );

  /// 緊急モード（Figma「背景（緊急）#0E1218」）
  static const dark = MonoColors(
    background: Color(0xFF0E1218),
    card: Color(0xFF181D25),
    cardEdge: Color(0xFF242B35),
    ink: Color(0xFFF2F3F5),
    onInk: Color(0xFF0E1218),
    onInkSub: Color(0xFF555C66),
    sub: Color(0xFFA6ADB7),
    faint: Color(0xFF7D8491),
    button: Color(0xFF222934),
  );

  /// 今のテーマ（明るい／暗い）に合う色
  static MonoColors of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}
