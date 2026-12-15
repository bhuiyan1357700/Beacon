import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../data/shelter_repository.dart';
import 'background.dart';

/// データの更新を確かめた結果
enum ShelterUpdateResult {
  /// 新しいデータに入れかえた
  updated('避難所データを最新にしました'),

  /// もう最新だった
  upToDate('避難所データは最新です'),

  /// 確かめられなかった（ネットにつながらない・ファイルがおかしい）。今のデータのまま
  failed('確かめられませんでした。今のデータのまま使えます'),

  /// 今日はもう確かめた・Web 版（確かめない）
  skipped('');

  const ShelterUpdateResult(this.message);

  /// 画面に出す文
  final String message;
}

/// 避難所データの更新（先生方のご意見：避難所の情報は変わるので、地図を新しくできるように）。
///
/// GitHub Actions（.github/workflows/shelter-data.yml）が毎週、神戸市と国土地理院の
/// 最新のデータから作り直して、GitHub Releases の「shelter-data」に置く。
/// アプリは起動したとき（1日1回まで）と、設定の「最新のデータを確認」で：
/// 1. manifest.json を取る（ファイルごとの作った日・大きさ・SHA-256）
/// 2. 今のデータより新しいファイルだけをダウンロードする
/// 3. 大きさ・SHA-256・中身が読めるかを確かめてから、入れかえる（途中で失敗したら、今のまま）
/// 4. 読み直す（画面は ShelterRepository.revision で描き直される）
///
/// 電波が無くても、アプリの中のデータ（または前にダウンロードしたデータ）でいつも動く。
class ShelterDataUpdater {
  ShelterDataUpdater({
    required this.directory,
    http.Client? client,
    DateTime Function()? now,
    this.manifestUrl = defaultManifestUrl,
  }) : _client = client ?? http.Client(),
       _now = now ?? DateTime.now;

  static const defaultManifestUrl =
      'https://github.com/bhuiyan1357700/Beacon/releases/download/shelter-data/manifest.json';

  /// 自動で確かめるのは、これだけ時間がたってから
  static const interval = Duration(hours: 24);

  /// ダウンロードしたファイルを置くフォルダ（ShelterRepository.downloads と同じ）
  final Directory directory;
  final String manifestUrl;
  final http.Client _client;
  final DateTime Function() _now;

  /// 最後に確かめた時刻（確かめていなければ null）
  DateTime? get lastChecked {
    try {
      final f = File('${directory.path}/checked.txt');
      return f.existsSync() ? DateTime.tryParse(f.readAsStringSync()) : null;
    } on Object {
      return null;
    }
  }

  Future<ShelterUpdateResult>? _running;

  /// 新しいデータがあれば入れかえる。[force] でなければ、1日1回まで
  Future<ShelterUpdateResult> check({bool force = false}) =>
      _running ??= _check(force).whenComplete(() => _running = null);

  Future<ShelterUpdateResult> _check(bool force) async {
    if (kIsWeb) return ShelterUpdateResult.skipped;
    final last = lastChecked;
    if (!force && last != null && _now().difference(last) < interval) {
      return ShelterUpdateResult.skipped;
    }
    try {
      final manifest = await _getJson(manifestUrl);
      final files = manifest['files'] as Map<String, dynamic>;
      final base = manifestUrl.substring(0, manifestUrl.lastIndexOf('/') + 1);

      var changed = false;
      for (final (name, current) in [
        (ShelterRepository.localFileName, ShelterRepository.generated),
        (
          ShelterRepository.nationwideFileName,
          ShelterRepository.nationwideGenerated,
        ),
      ]) {
        final info = files[name] as Map<String, dynamic>?;
        if (info == null) continue;
        final generated = info['generated'] as String?;
        if (generated == null ||
            (current != null && generated.compareTo(current) <= 0)) {
          continue; // 今のデータの方が新しいか同じ
        }
        await _download('$base$name', name, info);
        changed = true;
      }
      await directory.create(recursive: true);
      await File('${directory.path}/checked.txt')
          .writeAsString(_now().toIso8601String());

      if (!changed) return ShelterUpdateResult.upToDate;
      await ShelterRepository.load();
      await ShelterRepository.loadNationwide(reload: true);
      ShelterRepository.revision.value++;
      return ShelterUpdateResult.updated;
    } on Object catch (e) {
      debugPrint('避難所データを更新できませんでした（今のデータのまま）：$e');
      return ShelterUpdateResult.failed;
    }
  }

  /// 中身を読んで件数を数える（全国の分は大きいので、別の処理で）。
  /// static にしているのは、別の処理に [bytes] 以外を渡さないため
  static Future<int> _count(Uint8List bytes, {required bool nationwide}) =>
      nationwide
      ? runInBackground(
          () => ShelterRepository.parseNationwide(bytes).$1.length,
        )
      : Future.value(ShelterRepository.parse(utf8.decode(bytes)).length);

  /// 今アプリで使っている更新の係（main.dart で作る。Web 版・テストでは null）
  static ShelterDataUpdater? instance;

  Future<Map<String, dynamic>> _getJson(String url) async {
    final res = await _client
        .get(Uri.parse(url))
        .timeout(const Duration(seconds: 20));
    if (res.statusCode != 200) {
      throw HttpException('HTTP ${res.statusCode}', uri: Uri.parse(url));
    }
    return jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
  }

  /// ダウンロードして確かめてから、入れかえる
  Future<void> _download(
    String url,
    String name,
    Map<String, dynamic> info,
  ) async {
    final res = await _client
        .get(Uri.parse(url))
        .timeout(const Duration(minutes: 2));
    if (res.statusCode != 200) {
      throw HttpException('HTTP ${res.statusCode}', uri: Uri.parse(url));
    }
    final bytes = res.bodyBytes;
    if (bytes.length != info['bytes']) {
      throw FormatException('$name の大きさがちがいます');
    }
    if (sha256.convert(bytes).toString() != info['sha256']) {
      throw FormatException('$name の SHA-256 がちがいます（こわれている）');
    }
    // 中身が読めるか・件数が合うかも確かめる
    final count = await _count(bytes, nationwide: name.endsWith('.gz'));
    if (count == 0 || count != info['count']) {
      throw FormatException('$name の件数がちがいます（$count）');
    }
    await directory.create(recursive: true);
    // 書いている途中で止まっても壊れないよう、別のファイルに書いてから入れかえる
    final tmp = File('${directory.path}/$name.tmp');
    await tmp.writeAsBytes(bytes, flush: true);
    await tmp.rename('${directory.path}/$name');
  }
}
