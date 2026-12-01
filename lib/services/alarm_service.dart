import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:vibration/vibration.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// 埋もれた時のアラーム：周りの人に居場所を知らせる。電波が無くても動く。
///
/// 画面は `Services.alarm.start()` / `stop()` を呼ぶだけ。
/// 音・振動・光は、どれも同じ SOS（・・・ － － － ・・・）のリズムで出す。
abstract interface class AlarmService {
  bool get running;
  Future<void> start();
  Future<void> stop();
}

/// SOS のリズム：(鳴らすか, 長さ ms) の並び。最後に長めの休みを入れて、くり返す。
///
/// いちばん速い点滅でも 1 秒に 2.5 回（光の点滅で気分が悪くなりにくい、1 秒 3 回より少ない）。
const List<(bool, int)> sosPattern = [
  // S ・・・
  (true, 200), (false, 200), (true, 200), (false, 200), (true, 200),
  (false, 600),
  // O － － －
  (true, 600), (false, 200), (true, 600), (false, 200), (true, 600),
  (false, 600),
  // S ・・・
  (true, 200), (false, 200), (true, 200), (false, 200), (true, 200),
  (false, 1400),
];

/// SOS 1回分の長さ
Duration get sosCycle =>
    Duration(milliseconds: sosPattern.fold(0, (sum, p) => sum + p.$2));

/// 笛の音（約 3kHz。救助用の笛と同じくらいの高さで、がれきの中でも聞こえやすい）を
/// SOS のリズムで鳴らす WAV を作る。音のファイルをアプリに入れなくてよい。
Uint8List buildSosWav({int sampleRate = 22050, double frequency = 3150}) {
  final samples = <int>[];
  const fadeMs = 5; // 音の始まりと終わりの「プツッ」を消す
  for (final (on, ms) in sosPattern) {
    final n = sampleRate * ms ~/ 1000;
    final fade = sampleRate * fadeMs ~/ 1000;
    for (var i = 0; i < n; i++) {
      if (!on) {
        samples.add(0);
        continue;
      }
      final edge = math.min(1.0, math.min(i, n - 1 - i) / fade);
      final v = math.sin(2 * math.pi * frequency * i / sampleRate);
      samples.add((v * edge * 32000).round());
    }
  }
  final data = ByteData(44 + samples.length * 2);
  void ascii(int at, String s) {
    for (var i = 0; i < s.length; i++) {
      data.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  ascii(0, 'RIFF');
  data.setUint32(4, 36 + samples.length * 2, Endian.little);
  ascii(8, 'WAVE');
  ascii(12, 'fmt ');
  data.setUint32(16, 16, Endian.little); // fmt の長さ
  data.setUint16(20, 1, Endian.little); // PCM
  data.setUint16(22, 1, Endian.little); // モノラル
  data.setUint32(24, sampleRate, Endian.little);
  data.setUint32(28, sampleRate * 2, Endian.little);
  data.setUint16(32, 2, Endian.little);
  data.setUint16(34, 16, Endian.little); // 16 bit
  ascii(36, 'data');
  data.setUint32(40, samples.length * 2, Endian.little);
  for (var i = 0; i < samples.length; i++) {
    data.setInt16(44 + i * 2, samples[i], Endian.little);
  }
  return data.buffer.asUint8List();
}

/// 振動のパターン（Android の形：待つ・振動・待つ・振動…）
List<int> get sosVibrationPattern => [0, for (final (_, ms) in sosPattern) ms];

/// 本物：スピーカーから大きな音（アラームの音量で鳴らす）・振動・画面を消さない。
///
/// どれかが使えない端末でも、ほかは続ける。
class DeviceAlarmService implements AlarmService {
  AudioPlayer? _player;
  Uint8List? _wav;
  bool _running = false;

  @override
  bool get running => _running;

  @override
  Future<void> start() async {
    if (_running) return;
    _running = true;
    // 音の準備を待たずに、振動と画面もすぐに始める
    await Future.wait([_try(WakelockPlus.enable), _try(_vibrate), _try(_play)]);
  }

  // hasVibrator() は振動できる端末でも false を返すことがあるので、確かめずに鳴らす
  // （振動できない端末では何も起きない）
  Future<void> _vibrate() =>
      Vibration.vibrate(pattern: sosVibrationPattern, repeat: 0);

  Future<void> _play() async {
    final player = _player ??= AudioPlayer();
    await player.setReleaseMode(ReleaseMode.loop);
    await player.play(
      BytesSource(_wav ??= buildSosWav(), mimeType: 'audio/wav'),
      volume: 1,
      ctx: AudioContext(
        // 「アラーム」の音量で鳴らす（マナーモードやメディアの音量が小さくても聞こえる）
        android: const AudioContextAndroid(
          usageType: AndroidUsageType.alarm,
          contentType: AndroidContentType.sonification,
          audioFocus: AndroidAudioFocus.gain,
          stayAwake: true,
        ),
        iOS: AudioContextIOS(category: AVAudioSessionCategory.playback),
      ),
    );
  }

  @override
  Future<void> stop() async {
    if (!_running) return;
    _running = false;
    await _try(() async => _player?.stop());
    await _try(Vibration.cancel);
    await _try(WakelockPlus.disable);
  }

  static Future<void> _try(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      // 音・振動・画面のどれかが使えなくても、アラームの画面（光）は続ける
      debugPrint('alarm: $e');
    }
  }
}

/// テスト用：何も鳴らさず、鳴らした回数だけ数える。
class SilentAlarmService implements AlarmService {
  int starts = 0;
  int stops = 0;
  bool _running = false;

  @override
  bool get running => _running;

  @override
  Future<void> start() async {
    if (_running) return;
    _running = true;
    starts++;
  }

  @override
  Future<void> stop() async {
    if (!_running) return;
    _running = false;
    stops++;
  }
}
