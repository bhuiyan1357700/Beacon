import 'package:flutter/material.dart';

/// Beacon のデザインのきまり（色・文字・余白・角の丸み）。ここだけで決める。
///
/// Figma「スタイル」ページと v2 の画面に合わせている。画面では、ここにある名前を使い、
/// 色や大きさの数字を直接書かない。
///
/// 担当：UI/UX（色・フォントを変えるときは、このファイルだけを変える）

/// 色
class AppColors {
  AppColors._();

  /// メイン（紺）：ヘッダー・メインのボタン・選んでいるもの。アクセントはこの色だけ。
  static const navy = Color(0xFF22355A);

  /// 紺をうすくした色（選んでいる行の背景など）
  static const navyTint = Color(0xFFDCE3EE);

  /// 背景
  static const background = Color(0xFFF3F5F8);

  /// カードなどの面
  static const surface = Color(0xFFFFFFFF);

  /// 本文の文字
  static const text = Color(0xFF1B2433);

  /// 補足の文字
  static const textSub = Color(0xFF5D6878);

  /// さらに薄い文字（選んでいない下メニュー・件数など）。
  /// Figma は #8A94A6 だが、白地・背景色で 4.5:1 に届かないので濃くしている。
  static const textMuted = Color(0xFF626C7C);

  /// 枠線・区切り線（影の代わりに使う）
  static const border = Color(0xFFD8DEE7);

  /// 危険：「今すぐ避難する」だけに使う
  static const danger = Color(0xFFD32F2F);

  /// 安全：オフライン準備OK・到着だけに使う
  static const safe = Color(0xFF2E7D32);
  static const safeBackground = Color(0xFFE3F2E5);

  /// 注意：注意して使う避難所（神戸市データの「△」）と、体験モードの帯
  static const caution = Color(0xFF7A4F00);
  static const cautionBackground = Color(0xFFFFF1CC);

  /// お知らせ（データの説明）の背景
  static const infoBackground = Color(0xFFE9EDF3);

  /// 地図の背景（地図の絵が読めないとき）
  static const mapBackground = Color(0xFFD9D9D9); // Beacon Mono：グレー
}

/// 文字の大きさ。この6つだけを使う。
class AppFontSize {
  AppFontSize._();

  /// 小さい補足（件数・出典など）
  static const double caption = 12;

  /// 本文・説明
  static const double body = 14;

  /// ボタン・行の名前
  static const double label = 16;

  /// 見出し・避難所の名前
  static const double title = 20;

  /// 緊急の文字（〇〇の警報・到着しました）
  static const double emergency = 28;

  /// いちばん大きい文字（ナビの「50m先」・残り時間）
  static const double display = 34;
}

/// 余白（8の倍数を基本に、4・12 も使う）
class AppSpace {
  AppSpace._();

  static const double xs = 4;
  static const double s = 8;
  static const double m = 12;
  static const double l = 16;
  static const double xl = 24;
  static const double xxl = 32;

  /// どの画面も、左右はこの余白
  static const double screen = 16;
}

/// 角の丸み
class AppRadius {
  AppRadius._();

  /// ボタン・カード
  static const double card = 12;

  /// 大きいカード（地図・いちばん近い避難所など）
  static const double largeCard = 16;

  /// チップ・小さな札
  static const double pill = 999;
}

/// タップできるものの最小の大きさ（子どもやお年寄りでも押せるように）
const double minTapSize = 48;

/// 文字の大きさの上限（端末の設定 × アプリの設定）。これ以上は大きくしない。
const double maxTextScale = 2.0;

class AppTheme {
  AppTheme._();

  /// 文字：BIZ UDPゴシック（アプリの中に入っている。pubspec.yaml の fonts）
  static const fontFamily = 'BIZUDPGothic';

  static final _buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(AppRadius.card),
  );
  static const _buttonPadding = EdgeInsets.symmetric(
    horizontal: AppSpace.xl,
    vertical: AppSpace.m,
  );
  static const _buttonText = TextStyle(
    fontFamily: fontFamily,
    fontSize: AppFontSize.label,
    fontWeight: FontWeight.w700,
  );
  static const _buttonMinSize = Size(minTapSize, minTapSize);

  /// 文字の決まり（Material の名前を、上の6つの大きさに当てはめる）
  static const _textTheme = TextTheme(
    displaySmall: TextStyle(
      fontSize: AppFontSize.display,
      fontWeight: FontWeight.w700,
    ),
    headlineMedium: TextStyle(
      fontSize: AppFontSize.emergency,
      fontWeight: FontWeight.w700,
    ),
    headlineSmall: TextStyle(
      fontSize: AppFontSize.title,
      fontWeight: FontWeight.w700,
    ),
    titleLarge: TextStyle(
      fontSize: AppFontSize.title,
      fontWeight: FontWeight.w700,
    ),
    titleMedium: TextStyle(fontSize: AppFontSize.label),
    titleSmall: TextStyle(fontSize: AppFontSize.body),
    bodyLarge: TextStyle(fontSize: AppFontSize.label),
    bodyMedium: TextStyle(fontSize: AppFontSize.body),
    bodySmall: TextStyle(fontSize: AppFontSize.caption),
    labelLarge: TextStyle(
      fontSize: AppFontSize.label,
      fontWeight: FontWeight.w700,
    ),
    labelMedium: TextStyle(fontSize: AppFontSize.body),
    labelSmall: TextStyle(fontSize: AppFontSize.caption),
  );

  /// アプリ全体の見た目
  static ThemeData get normal => ThemeData(
    useMaterial3: true,
    fontFamily: fontFamily,
    textTheme: _textTheme.apply(
      bodyColor: AppColors.text,
      displayColor: AppColors.text,
    ),
    // 色は自分で決める（fromSeed だと、スイッチや下から出る画面が
    // うすい紫がかった色になり「いかにも自動で作った」見た目になる）
    colorScheme: const ColorScheme.light(
      primary: AppColors.navy,
      onPrimary: Colors.white,
      primaryContainer: AppColors.navyTint,
      onPrimaryContainer: AppColors.navy,
      secondary: AppColors.navy,
      onSecondary: Colors.white,
      secondaryContainer: AppColors.navyTint,
      onSecondaryContainer: AppColors.navy,
      surface: AppColors.surface,
      onSurface: AppColors.text,
      onSurfaceVariant: AppColors.textSub,
      surfaceTint: Colors.transparent,
      surfaceContainerLowest: AppColors.surface,
      surfaceContainerLow: AppColors.surface,
      surfaceContainer: AppColors.background,
      surfaceContainerHigh: AppColors.surface,
      surfaceContainerHighest: AppColors.background,
      outline: AppColors.border,
      outlineVariant: AppColors.border,
      error: AppColors.danger,
      onError: Colors.white,
      inverseSurface: AppColors.text,
      onInverseSurface: Colors.white,
    ),
    scaffoldBackgroundColor: AppColors.background,
    splashFactory: InkRipple.splashFactory,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    dividerTheme: const DividerThemeData(
      color: AppColors.border,
      thickness: 1,
      space: 1,
    ),
    // 影はほとんど使わない（面の色と細い線で分ける）
    cardTheme: const CardThemeData(
      elevation: 0,
      color: AppColors.surface,
      margin: EdgeInsets.zero,
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.text,
      contentTextStyle: TextStyle(
        fontFamily: fontFamily,
        fontSize: AppFontSize.body,
        color: Colors.white,
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.largeCard),
        ),
      ),
    ),
    listTileTheme: const ListTileThemeData(
      minTileHeight: 56,
      // 2行の行でも高さが 48 以上になるように
      minVerticalPadding: AppSpace.m,
      contentPadding: EdgeInsets.symmetric(horizontal: AppSpace.l),
      titleTextStyle: TextStyle(
        fontFamily: fontFamily,
        fontSize: AppFontSize.label,
        color: AppColors.text,
      ),
      subtitleTextStyle: TextStyle(
        fontFamily: fontFamily,
        fontSize: AppFontSize.body,
        color: AppColors.textSub,
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? AppColors.navy
            : AppColors.border,
      ),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    radioTheme: const RadioThemeData(
      fillColor: WidgetStatePropertyAll(AppColors.navy),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor: AppColors.navy,
        selectedForegroundColor: Colors.white,
        foregroundColor: AppColors.text,
        side: const BorderSide(color: AppColors.border),
        // 押せる高さを 48 にする（標準の 40 だと小さい）
        minimumSize: const Size(minTapSize, 52),
        visualDensity: VisualDensity.standard,
        tapTargetSize: MaterialTapTargetSize.padded,
        textStyle: const TextStyle(
          fontFamily: fontFamily,
          fontSize: AppFontSize.body,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    // ヘッダー：紺色・白い太字・中央（BeaconAppBar）
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.navy,
      foregroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      toolbarHeight: 56,
      titleTextStyle: TextStyle(
        fontFamily: fontFamily,
        color: Colors.white,
        fontSize: AppFontSize.title,
        fontWeight: FontWeight.w700,
      ),
    ),
    // ボタン（メイン）。色ちがい（危険・安全）は BeaconButton で。
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.navy,
        foregroundColor: Colors.white,
        shape: _buttonShape,
        padding: _buttonPadding,
        textStyle: _buttonText,
        minimumSize: _buttonMinSize,
        elevation: 0,
      ),
    ),
    // ボタン（サブ）：白・細い枠線
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.text,
        side: const BorderSide(color: AppColors.border),
        shape: _buttonShape,
        padding: _buttonPadding,
        textStyle: _buttonText,
        minimumSize: _buttonMinSize,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.textSub,
        shape: _buttonShape,
        minimumSize: _buttonMinSize,
        textStyle: const TextStyle(
          fontFamily: fontFamily,
          fontSize: AppFontSize.label,
        ),
      ),
    ),
    // 下メニュー：白・上に線・選んでいるものは紺の太字（BeaconBottomNav）
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: Colors.transparent,
      elevation: 0,
      height: 72,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? const TextStyle(
                fontFamily: fontFamily,
                fontSize: AppFontSize.caption,
                fontWeight: FontWeight.w700,
                color: AppColors.navy,
              )
            : const TextStyle(
                fontFamily: fontFamily,
                fontSize: AppFontSize.caption,
                color: AppColors.textMuted,
              ),
      ),
    ),
  );
}
