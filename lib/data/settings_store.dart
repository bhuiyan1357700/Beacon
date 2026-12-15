import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../services/app_location_service.dart';
import 'app_settings.dart';

/// 設定を端末に覚えておく（アプリを閉じても、次に開いたときに戻る）。
///
/// 覚えるもの：文字の大きさ・フリガナ・言語・音声案内・デモモード。
/// 端末の小さなファイル（settings.json）に書く。読めない・書けないときは、
/// いつもの設定（標準）で動く。アプリは止めない。
class SettingsStore {
  SettingsStore(this.storage);

  final SettingsStorage storage;

  Future<void> _writing = Future.value();

  /// 覚えている設定を戻してから、設定が変わるたびに書く。
  Future<void> attach({
    required AppSettings settings,
    AppLocationService? location,
  }) async {
    final saved = await _read();
    settings.restore(
      fontSize: _byName(FontSizeLevel.values, saved['fontSize']),
      furigana: saved['furigana'] is bool ? saved['furigana']! as bool : null,
      language: _byName(AppLanguage.values, saved['language']),
      voiceGuidance: saved['voiceGuidance'] is bool
          ? saved['voiceGuidance']! as bool
          : null,
    );
    if (location != null && saved['demoMode'] is bool) {
      location.forceDemo = saved['demoMode']! as bool;
    }

    void save() => _save({
      'fontSize': settings.fontSize.name,
      'furigana': settings.furigana,
      'language': settings.language.name,
      'voiceGuidance': settings.voiceGuidance,
      'demoMode': ?location?.forceDemo,
    });
    settings.addListener(save);
    location?.addListener(save);
  }

  /// 書き終わるのを待つ（テスト用）
  Future<void> get flushed => _writing;

  Future<Map<String, Object?>> _read() async {
    try {
      return await storage.read();
    } on Object catch (e) {
      debugPrint('設定を読めませんでした（標準で始めます）：$e');
      return const {};
    }
  }

  void _save(Map<String, Object?> data) {
    // 前の書き込みが終わってから書く（順番が入れかわらないように）
    _writing = _writing.then((_) async {
      try {
        await storage.write(data);
      } on Object catch (e) {
        debugPrint('設定を保存できませんでした：$e');
      }
    });
  }

  static T? _byName<T extends Enum>(List<T> values, Object? name) {
    for (final v in values) {
      if (v.name == name) return v;
    }
    return null;
  }
}

/// 設定の置き場所
abstract interface class SettingsStorage {
  Future<Map<String, Object?>> read();
  Future<void> write(Map<String, Object?> data);
}

/// 端末のファイル（アプリのデータを消すと、元に戻る）
class FileSettingsStorage implements SettingsStorage {
  Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    return File(p.join(dir.path, 'settings.json'));
  }

  @override
  Future<Map<String, Object?>> read() async {
    final file = await _file();
    if (!await file.exists()) return const {};
    final data = jsonDecode(await file.readAsString());
    return data is Map<String, Object?> ? data : const {};
  }

  @override
  Future<void> write(Map<String, Object?> data) async {
    final file = await _file();
    await file.parent.create(recursive: true);
    // 書いている途中で電池が切れても壊れないよう、別のファイルに書いてから入れかえる
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode(data), flush: true);
    await tmp.rename(file.path);
  }
}

/// テスト用：メモリーに覚えるだけ
class MemorySettingsStorage implements SettingsStorage {
  MemorySettingsStorage([Map<String, Object?>? initial]) : data = {...?initial};

  Map<String, Object?> data;

  @override
  Future<Map<String, Object?>> read() async => {...data};

  @override
  Future<void> write(Map<String, Object?> data) async => this.data = {...data};
}
