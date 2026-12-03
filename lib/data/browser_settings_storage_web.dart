import 'dart:convert';

import 'package:web/web.dart' as web;

import 'settings_store.dart';

/// ブラウザ（Web 版）では、ブラウザの保存場所（localStorage）に保存する
SettingsStorage platformSettingsStorage() => BrowserSettingsStorage();

/// ブラウザの保存場所（サイトのデータを消すと、元に戻る）
class BrowserSettingsStorage implements SettingsStorage {
  static const _key = 'beacon.settings';

  @override
  Future<Map<String, Object?>> read() async {
    final text = web.window.localStorage.getItem(_key);
    if (text == null) return const {};
    final data = jsonDecode(text);
    return data is Map<String, Object?> ? data : const {};
  }

  @override
  Future<void> write(Map<String, Object?> data) async {
    web.window.localStorage.setItem(_key, jsonEncode(data));
  }
}
