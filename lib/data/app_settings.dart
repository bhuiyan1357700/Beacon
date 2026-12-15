import 'package:flutter/foundation.dart';

/// 文字の大きさ（設定画面のスライダー）
enum FontSizeLevel {
  small('最小', 0.85),
  normal('標準', 1.0),
  large('大', 1.2),
  max('最大', 1.4);

  const FontSizeLevel(this.label, this.scale);

  final String label;

  /// 文字の倍率
  final double scale;
}

/// 表示の言語
enum AppLanguage {
  japanese('日本語'),
  english('English'),
  chinese('中文'),
  korean('한국어');

  const AppLanguage(this.label);

  final String label;
}

/// アプリの設定。変わると、聞いている画面が作り直される。
///
/// 端末への保存は SettingsStore（アプリを閉じても戻る）。
/// ※ 言語・フリガナは選べるだけで、表示はまだ日本語のみ。
class AppSettings extends ChangeNotifier {
  AppSettings._();

  static final instance = AppSettings._();

  FontSizeLevel _fontSize = FontSizeLevel.normal;
  bool _furigana = true;
  AppLanguage _language = AppLanguage.japanese;
  bool _voiceGuidance = true;

  FontSizeLevel get fontSize => _fontSize;
  bool get furigana => _furigana;
  AppLanguage get language => _language;

  /// 道案内を声で読み上げるか（ナビ画面の「消音」は、その案内のあいだだけ）
  bool get voiceGuidance => _voiceGuidance;

  set fontSize(FontSizeLevel value) => _set(() => _fontSize = value);
  set furigana(bool value) => _set(() => _furigana = value);
  set language(AppLanguage value) => _set(() => _language = value);
  set voiceGuidance(bool value) => _set(() => _voiceGuidance = value);

  void _set(VoidCallback change) {
    change();
    notifyListeners();
  }

  /// 覚えていた設定を戻す（null のものは、そのまま）
  void restore({
    FontSizeLevel? fontSize,
    bool? furigana,
    AppLanguage? language,
    bool? voiceGuidance,
  }) => _set(() {
    _fontSize = fontSize ?? _fontSize;
    _furigana = furigana ?? _furigana;
    _language = language ?? _language;
    _voiceGuidance = voiceGuidance ?? _voiceGuidance;
  });

  /// 最初の状態に戻す（テスト用）
  void reset() => _set(() {
    _fontSize = FontSizeLevel.normal;
    _furigana = true;
    _language = AppLanguage.japanese;
    _voiceGuidance = true;
  });
}
