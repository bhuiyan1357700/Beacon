import 'package:flutter_tts/flutter_tts.dart';

/// 音声の読み上げ。
///
/// 画面は `Services.speech.speak('...')` を呼ぶだけ。
/// 道案内の文は GuidanceSession が作るので、画面で文を考えなくてよい。
abstract interface class SpeechService {
  Future<void> speak(String text);
  Future<void> stop();
}

/// 端末の読み上げエンジン（flutter_tts）で日本語を読み上げる。
///
/// 読み上げエンジンが無い・失敗したときは、何もしない（アプリは止めない）。
class TtsSpeechService implements SpeechService {
  FlutterTts? _tts;

  Future<FlutterTts> _engine() async {
    final existing = _tts;
    if (existing != null) return existing;
    final tts = FlutterTts();
    await tts.setLanguage('ja-JP');
    await tts.setSpeechRate(0.5); // 避難中でも聞き取りやすい速さ
    await tts.setVolume(1);
    return _tts = tts;
  }

  @override
  Future<void> speak(String text) async {
    try {
      final tts = await _engine();
      await tts.stop(); // 前の案内が残っていたら止めて、新しい案内を優先
      await tts.speak(text);
    } catch (_) {
      // 読み上げできなくても、画面の案内は続ける
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _tts?.stop();
    } catch (_) {}
  }
}

/// 何も読み上げない（テスト用）。読み上げようとした文は [spoken] に残る。
class SilentSpeechService implements SpeechService {
  final spoken = <String>[];

  @override
  Future<void> speak(String text) async => spoken.add(text);

  @override
  Future<void> stop() async {}
}
