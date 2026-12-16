import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

/// 新しいバージョンのアプリのお知らせ（サイトの version.json の中身）
class AppRelease {
  const AppRelease({required this.version, required this.url, this.notes = ''});

  /// 例：1.1.0
  final String version;

  /// 更新するページ（ストア、またはサイトのダウンロードのページ）。https だけ
  final Uri url;

  /// 新しくなったこと（1〜2行）
  final String notes;

  /// 形がおかしいときは FormatException
  factory AppRelease.fromJson(Map<String, dynamic> json) {
    final version = json['version'];
    final url = Uri.tryParse('${json['url']}');
    if (version is! String || parseVersion(version) == null) {
      throw const FormatException('version がおかしい');
    }
    if (url == null || url.scheme != 'https' || url.host.isEmpty) {
      throw const FormatException('url は https だけ');
    }
    return AppRelease(
      version: version,
      url: url,
      notes: json['notes'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
    'version': version,
    'url': '$url',
    'notes': notes,
  };
}

/// 「1.2.3」「1.2.3+4」を数の並びにする。数でなければ null
List<int>? parseVersion(String version) {
  final numbers = [
    for (final part in version.split('+').first.split('.')) int.tryParse(part),
  ];
  return numbers.contains(null) ? null : numbers.cast<int>();
}

/// [a] が [b] より新しいか（1.10.0 は 1.9.0 より新しい）
bool isNewerVersion(String a, String b) {
  final x = parseVersion(a), y = parseVersion(b);
  if (x == null || y == null) return false;
  for (var i = 0; i < x.length || i < y.length; i++) {
    final d = (i < x.length ? x[i] : 0) - (i < y.length ? y[i] : 0);
    if (d != 0) return d > 0;
  }
  return false;
}

/// 確かめた結果
enum AppUpdateResult { available, upToDate, failed, skipped }

/// アプリそのものの更新のお知らせ。
///
/// サイトに置いた version.json を、起動したとき（1日1回まで）と、設定の「アプリの更新を確認」で見る：
/// ```json
/// {"android": {"version": "1.1.0", "url": "https://…", "notes": "…"},
///  "ios":     {"version": "1.1.0", "url": "https://…", "notes": "…"}}
/// ```
/// 新しければ、ホームに小さなお知らせを出す。押すと更新のページ（ストアなど）を開くだけで、
/// アプリが自分で入れかえることはない（Google Play・App Store の決まり）。
///
/// - お知らせは閉じられる。閉じたら、もっと新しいバージョンが出るまで出さない
/// - 避難の画面には出さない。電波が無くても、アプリはいつもどおり使える
/// - サイトに利用者の情報は送らない（ファイルを1つ取るだけ）
///
/// 避難所のデータの更新は別（ShelterDataUpdater。自動で入れかわる）。
class AppUpdater extends ChangeNotifier {
  AppUpdater({
    required this.directory,
    required this.versionUrl,
    required this.currentVersion,
    required this.platform,
    http.Client? client,
    DateTime Function()? now,
    Future<bool> Function(Uri url)? open,
  }) : _client = client ?? http.Client(),
       _now = now ?? DateTime.now,
       _open = open ?? _launch {
    _restore();
  }

  /// 今アプリで使っている係（main.dart で作る。サイトの場所が決まっていない・Web 版・テストでは null）
  static AppUpdater? instance;

  /// 自動で確かめるのは、これだけ時間がたってから
  static const interval = Duration(hours: 24);

  final Directory directory;
  final String versionUrl;

  /// 今入っているアプリのバージョン
  final String currentVersion;

  /// version.json のどちらを見るか（android / ios）
  final String platform;

  final http.Client _client;
  final DateTime Function() _now;
  final Future<bool> Function(Uri url) _open;

  AppRelease? _latest;
  String? _dismissed;
  DateTime? _lastChecked;

  /// 新しいバージョン（無ければ null）
  AppRelease? get available {
    final latest = _latest;
    return latest != null && isNewerVersion(latest.version, currentVersion)
        ? latest
        : null;
  }

  /// ホームに出すお知らせ（閉じたものは出さない）
  AppRelease? get notice =>
      available?.version == _dismissed ? null : available;

  /// お知らせを閉じる
  Future<void> dismiss() async {
    _dismissed = available?.version;
    notifyListeners();
    await _save();
  }

  /// 更新のページを開く
  Future<bool> openUpdatePage() async {
    final release = available;
    return release != null && await _open(release.url);
  }

  /// 新しいバージョンがあるか確かめる。[force] でなければ、1日1回まで
  Future<AppUpdateResult> check({bool force = false}) async {
    final last = _lastChecked;
    if (!force && last != null && _now().difference(last) < interval) {
      return AppUpdateResult.skipped;
    }
    try {
      final res = await _client
          .get(Uri.parse(versionUrl))
          .timeout(const Duration(seconds: 20));
      if (res.statusCode != 200) {
        throw HttpException('HTTP ${res.statusCode}');
      }
      final json =
          jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      final entry = json[platform] as Map<String, dynamic>?;
      // この端末向けがまだ無い（例：iOS 版は準備中）なら、最新あつかい
      _latest = entry == null ? null : AppRelease.fromJson(entry);
      _lastChecked = _now();
    } on Object catch (e) {
      debugPrint('アプリの更新を確かめられませんでした：$e');
      return AppUpdateResult.failed;
    }
    notifyListeners();
    await _save();
    return available == null
        ? AppUpdateResult.upToDate
        : AppUpdateResult.available;
  }

  File get _file => File('${directory.path}/app_update.json');

  void _restore() {
    try {
      if (!_file.existsSync()) return;
      final json = jsonDecode(_file.readAsStringSync()) as Map<String, dynamic>;
      _lastChecked = DateTime.tryParse('${json['checked']}');
      _dismissed = json['dismissed'] as String?;
      final latest = json['latest'] as Map<String, dynamic>?;
      _latest = latest == null ? null : AppRelease.fromJson(latest);
    } on Object {
      // 読めなければ、はじめから
    }
  }

  Future<void> _save() async {
    try {
      await directory.create(recursive: true);
      await _file.writeAsString(
        jsonEncode({
          'checked': _lastChecked?.toIso8601String(),
          'dismissed': _dismissed,
          'latest': _latest?.toJson(),
        }),
      );
    } on Object catch (e) {
      debugPrint('アプリの更新の記録を保存できませんでした：$e');
    }
  }

  static Future<bool> _launch(Uri url) async {
    try {
      return await launchUrl(url, mode: LaunchMode.externalApplication);
    } on Object catch (e) {
      debugPrint('開けませんでした（$url）：$e');
      return false;
    }
  }
}
