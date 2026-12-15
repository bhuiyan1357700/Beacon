import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/geo_point.dart';

/// 1つの市区町村の道のデータ（エリアパック）
class AreaPack {
  const AreaPack({
    required this.code,
    required this.name,
    required this.south,
    required this.west,
    required this.north,
    required this.east,
    required this.url,
    required this.bytes,
    required this.sha256,
    required this.nodes,
    required this.generated,
  });

  /// 市区町村コード（例：27100 大阪市）
  final String code;

  /// 例：大阪府大阪市
  final String name;

  /// 道のデータがある範囲（市区町村＋まわり 3km）
  final double south, west, north, east;

  final String url;
  final int bytes;
  final String sha256;
  final int nodes;

  /// 作った日（"2026-12-15"）。新しいものが出たら更新できる
  final String generated;

  /// 画面に出す短い名前（都道府県を外す。例：大阪市）
  String get shortName =>
      name.replaceFirst(RegExp(r'^(北海道|東京都|(京都|大阪)府|.{2,3}県)'), '');

  /// 大きさ（例：8.2MB）
  String get sizeLabel => '${(bytes / 1e6).toStringAsFixed(1)}MB';

  bool contains(GeoPoint p) =>
      p.latitude >= south &&
      p.latitude <= north &&
      p.longitude >= west &&
      p.longitude <= east;

  double get _area => (north - south) * (east - west);

  static AreaPack? fromJson(String code, Object? json) {
    if (json is! Map) return null;
    try {
      final bbox = (json['bbox'] as List).cast<num>();
      return AreaPack(
        code: code,
        name: json['name'] as String,
        south: bbox[0].toDouble(),
        west: bbox[1].toDouble(),
        north: bbox[2].toDouble(),
        east: bbox[3].toDouble(),
        url: json['url'] as String,
        bytes: (json['bytes'] as num).toInt(),
        sha256: json['sha256'] as String,
        nodes: (json['nodes'] as num).toInt(),
        generated: json['generated'] as String,
      );
    } on Object {
      return null;
    }
  }

  Map<String, Object?> toJson() => {
    'name': name,
    'bbox': [south, west, north, east],
    'url': url,
    'bytes': bytes,
    'sha256': sha256,
    'nodes': nodes,
    'generated': generated,
  };
}

/// エリアパック（市区町村ごとの道のデータ）の一覧・ダウンロード・削除。
///
/// アプリに入っている道は神戸市だけ。ほかの市区町村は、使う人が必要な分だけダウンロードすると、
/// コンパスの案内ではなく、道に沿ったルートで案内できる（docs/area_packs_plan.md）。
///
/// - 一覧（roads-index.json）は GitHub Actions（.github/workflows/roads.yml）が作って
///   GitHub Releases に置く。アプリは1日1回まで取りに行き、端末にも覚えておく
/// - ダウンロードしたら、大きさ・SHA-256 を確かめてから入れる
/// - 入れたパックは端末の中だけ。電波が無くても使える
class AreaPacks extends ChangeNotifier {
  AreaPacks({
    required this.directory,
    http.Client? client,
    this.indexUrl = defaultIndexUrl,
    DateTime Function()? now,
  }) : _client = client ?? http.Client(),
       _now = now ?? DateTime.now;

  static const defaultIndexUrl =
      'https://github.com/bhuiyan1357700/Beacon/releases/download/roads/roads-index.json';

  /// 今アプリで使っている係（main.dart で作る。Web 版・テストでは null）
  static AreaPacks? instance;

  /// パックを置くフォルダ
  final Directory directory;
  final String indexUrl;
  final http.Client _client;
  final DateTime Function() _now;

  Map<String, AreaPack> _available = const {};
  Map<String, AreaPack> _installed = const {};
  final _downloading = <String, double>{};

  /// ダウンロードできるパック（一覧を取れていなければ空）
  Map<String, AreaPack> get available => _available;

  /// 入れたパック
  Map<String, AreaPack> get installed => _installed;

  /// ダウンロード中のパックと、どこまで進んだか（0〜1）
  Map<String, double> get downloading => _downloading;

  /// 入れたパックの大きさの合計
  int get installedBytes =>
      _installed.values.fold(0, (sum, p) => sum + p.bytes);

  File _file(String code) => File('${directory.path}/$code.bin.gz');
  File get _indexFile => File('${directory.path}/index.json');
  File get _installedFile => File('${directory.path}/installed.json');

  /// 端末に覚えている一覧と、入れたパックを読む（アプリ起動時）
  Future<void> init() async {
    _available = _parseIndex(await _readJson(_indexFile));
    final installed = await _readJson(_installedFile);
    _installed = {
      if (installed is Map)
        for (final MapEntry(:key, :value) in installed.entries)
          if (AreaPack.fromJson(key as String, value) case final p?)
            if (_file(p.code).existsSync()) p.code: p,
    };
    notifyListeners();
  }

  static Map<String, AreaPack> _parseIndex(Object? json) {
    if (json is! Map || json['packs'] is! Map) return const {};
    return {
      for (final MapEntry(:key, :value) in (json['packs'] as Map).entries)
        key as String: ?AreaPack.fromJson(key, value),
    };
  }

  /// 一覧を新しくする（[force] でなければ1日1回まで）。取れなければ false
  Future<bool> refreshIndex({bool force = false}) async {
    try {
      final stat = _indexFile.existsSync() ? _indexFile.statSync() : null;
      if (!force &&
          stat != null &&
          _now().difference(stat.modified) < const Duration(hours: 24) &&
          _available.isNotEmpty) {
        return true;
      }
      final res = await _client
          .get(Uri.parse(indexUrl))
          .timeout(const Duration(seconds: 20));
      if (res.statusCode != 200) return false;
      final json = jsonDecode(utf8.decode(res.bodyBytes));
      final packs = _parseIndex(json);
      if (packs.isEmpty) return false;
      await directory.create(recursive: true);
      await _indexFile.writeAsString(jsonEncode(json));
      _available = packs;
      notifyListeners();
      return true;
    } on Object catch (e) {
      debugPrint('道のデータの一覧を取れませんでした：$e');
      return false;
    }
  }

  /// [point] をふくむパック（範囲がいちばん小さいもの）。無ければ null
  static AreaPack? _smallestContaining(
    Iterable<AreaPack> packs,
    GeoPoint point,
  ) {
    AreaPack? best;
    for (final p in packs) {
      if (p.contains(point) && (best == null || p._area < best._area)) {
        best = p;
      }
    }
    return best;
  }

  /// [point] の道のデータとして、ダウンロードできるパック
  AreaPack? availableFor(GeoPoint point) =>
      _smallestContaining(_available.values, point);

  /// [point] の道のデータとして、入れてあるパック
  AreaPack? installedFor(GeoPoint point) =>
      _smallestContaining(_installed.values, point);

  /// 入れたパックに、新しいものが出ているか
  bool hasUpdate(String code) {
    final mine = _installed[code];
    final latest = _available[code];
    return mine != null &&
        latest != null &&
        latest.generated.compareTo(mine.generated) > 0;
  }

  /// ダウンロードして、確かめてから入れる（失敗したら例外。入っていたものはそのまま）
  Future<void> download(AreaPack pack) async {
    if (_downloading.containsKey(pack.code)) return;
    _downloading[pack.code] = 0;
    notifyListeners();
    try {
      final req = http.Request('GET', Uri.parse(pack.url));
      final res = await _client.send(req).timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) {
        throw HttpException('HTTP ${res.statusCode}', uri: Uri.parse(pack.url));
      }
      final builder = BytesBuilder(copy: false);
      await for (final chunk in res.stream.timeout(
        const Duration(seconds: 60),
      )) {
        builder.add(chunk);
        _downloading[pack.code] = (builder.length / pack.bytes).clamp(0, 1);
        notifyListeners();
      }
      final bytes = builder.takeBytes();
      if (bytes.length != pack.bytes) {
        throw FormatException('${pack.name} の大きさがちがいます');
      }
      if (sha256.convert(bytes).toString() != pack.sha256) {
        throw FormatException('${pack.name} の SHA-256 がちがいます（こわれている）');
      }
      if (bytes.length < 2 || bytes[0] != 0x1f || bytes[1] != 0x8b) {
        throw FormatException('${pack.name} は gzip ではありません');
      }
      await directory.create(recursive: true);
      // 書いている途中で止まっても壊れないよう、別のファイルに書いてから入れかえる
      final tmp = File('${_file(pack.code).path}.tmp');
      await tmp.writeAsBytes(bytes, flush: true);
      await tmp.rename(_file(pack.code).path);
      _installed = {..._installed, pack.code: pack};
      await _saveInstalled();
    } finally {
      _downloading.remove(pack.code);
      notifyListeners();
    }
  }

  /// パックを消す
  Future<void> remove(String code) async {
    try {
      await _file(code).delete();
    } on FileSystemException {
      // もう無い
    }
    _installed = {..._installed}..remove(code);
    await _saveInstalled();
    notifyListeners();
  }

  /// 入れたパックの中身（道のデータ。gzip のまま）
  Future<Uint8List> read(String code) => _file(code).readAsBytes();

  Future<void> _saveInstalled() async {
    await directory.create(recursive: true);
    await _installedFile.writeAsString(
      jsonEncode({for (final p in _installed.values) p.code: p.toJson()}),
    );
  }

  static Future<Object?> _readJson(File file) async {
    try {
      return file.existsSync() ? jsonDecode(await file.readAsString()) : null;
    } on Object {
      return null;
    }
  }
}
