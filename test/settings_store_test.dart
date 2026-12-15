// 設定を端末に覚えるテスト（アプリを閉じても、次に開いたときに戻る）。

import 'package:beacon/data/app_settings.dart';
import 'package:beacon/data/settings_store.dart';
import 'package:beacon/services/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppSettings settings;
  setUp(() => settings = AppSettings.instance..reset());
  tearDown(() => AppSettings.instance.reset());

  AppLocationService newLocation() =>
      AppLocationService(gps: FakeLocationService());

  test('変えた設定を覚えて、次の起動で戻る', () async {
    final storage = MemorySettingsStorage();
    final location = newLocation();
    final store = SettingsStore(storage);
    await store.attach(settings: settings, location: location);

    settings.fontSize = FontSizeLevel.max;
    settings.furigana = false;
    settings.voiceGuidance = false;
    location.forceDemo = true;
    await store.flushed;

    // アプリを閉じて、開き直す
    settings.reset();
    final location2 = newLocation();
    expect(settings.fontSize, FontSizeLevel.normal);
    await SettingsStore(storage)
        .attach(settings: settings, location: location2);
    expect(settings.fontSize, FontSizeLevel.max);
    expect(settings.furigana, isFalse);
    expect(settings.voiceGuidance, isFalse);
    expect(settings.language, AppLanguage.japanese);
    expect(location2.forceDemo, isTrue);
  });

  test('はじめて（何も覚えていない）なら標準のまま', () async {
    final location = newLocation();
    await SettingsStore(MemorySettingsStorage())
        .attach(settings: settings, location: location);
    expect(settings.fontSize, FontSizeLevel.normal);
    expect(settings.furigana, isTrue);
    expect(settings.voiceGuidance, isTrue);
    expect(location.forceDemo, isFalse);
  });

  test('ファイルがこわれていても、知らない値は無視して動く', () async {
    await SettingsStore(
      MemorySettingsStorage({
        'fontSize': 'huge',
        'furigana': 'yes',
        'language': 'english',
      }),
    ).attach(settings: settings);
    expect(settings.fontSize, FontSizeLevel.normal);
    expect(settings.furigana, isTrue);
    expect(settings.language, AppLanguage.english);
  });

  test('読めない・書けないときも、アプリは止まらない', () async {
    final store = SettingsStore(_BrokenStorage());
    await store.attach(settings: settings);
    settings.fontSize = FontSizeLevel.large;
    await store.flushed;
    expect(settings.fontSize, FontSizeLevel.large);
  });
}

class _BrokenStorage implements SettingsStorage {
  @override
  Future<Map<String, Object?>> read() => Future.error(Exception('read'));

  @override
  Future<void> write(Map<String, Object?> data) =>
      Future.error(Exception('write'));
}
