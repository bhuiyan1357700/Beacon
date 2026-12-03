import 'settings_store.dart';

/// スマートフォンでは、端末のファイルに保存する
SettingsStorage platformSettingsStorage() => FileSettingsStorage();
