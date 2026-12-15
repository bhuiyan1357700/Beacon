import 'dart:async';
import 'dart:convert';
import 'dart:io' show Directory, File, gzip;

import 'package:archive/archive.dart' show GZipDecoder;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/disaster_type.dart';
import '../models/shelter.dart';
import '../services/background.dart';
import 'sample_shelters.dart';

/// 全国のデータ（国土地理院）の避難所を出すときに添える注意。
/// 国土地理院の「ご利用上の注意」で、使う人に正しく伝えるよう求められている。
const gsiShelterNotice =
    '国土地理院「指定緊急避難場所データ」（各市町村が登録したもの）です。'
    '最新でない場合や、載っていない避難場所があります。'
    '最新の情報は、その市町村に確かめてください。';

/// 避難所データの読み込み担当。
///
/// 2つのファイルを読み込む（どちらも tools/convert_shelters.py で作る）：
/// - `assets/data/shelters.json`：神戸市「緊急避難場所・避難所一覧」（433か所。注意△・備考あり）
/// - `assets/data/shelters_japan.json.gz`：国土地理院「指定緊急避難場所データ」
///   （全国の約11万5千か所。神戸市の分は上のデータを使うので入っていない）
///
/// 全国の分は大きい（読むのに1秒ほど）ので、起動を待たせないよう後から読む
/// （[loadNationwide]。読み終わったら [revision] が変わる）。
/// 神戸市のファイルが無いときは、仮データ（sample_shelters.dart）を使う。
///
/// データの更新（ShelterDataUpdater）でダウンロードした新しいファイルが [downloads] にあれば、
/// アプリの中のファイルと比べて、作った日（generated）が新しい方を使う。
///
/// 担当：バックエンド
class ShelterRepository {
  ShelterRepository._();

  static const assetPath = 'assets/data/shelters.json';
  static const nationwideAssetPath = 'assets/data/shelters_japan.json.gz';

  /// ダウンロードした最新のデータを置くフォルダ（main.dart で決める。Web 版は null）
  static Directory? downloads;

  /// ダウンロードしたファイルの名前（アプリの中のファイルと同じ名前）
  static const localFileName = 'shelters.json';
  static const nationwideFileName = 'shelters_japan.json.gz';

  static String? _generated;
  static String? _nationwideGenerated;

  static List<Shelter> _shelters = sampleShelters;
  static List<Shelter> _local = sampleShelters;
  static List<Shelter> _nationwide = const [];
  static String? _nationwideSource;
  static String? _nationwideAsOf;
  static Completer<void>? _nationwideLoading;

  /// 避難所の一覧が変わるたび（全国の分を読み終えたとき）に1増える。画面はこれを見て描き直す
  static final ValueNotifier<int> revision = ValueNotifier(0);
  static bool _usingSampleData = true;
  static String? _source;
  static String? _dataAsOf;
  static Map<DisasterType, String> _typeNotes = const {};

  /// 今使っている避難所の一覧（神戸市＋読み終えていれば全国）
  static List<Shelter> get shelters => _shelters;

  /// 全国の分（国土地理院）を読み終えたか
  static bool get hasNationwide => _nationwide.isNotEmpty;

  /// 全国の分の件数（まだ読んでいなければ 0）
  static int get nationwideCount => _nationwide.length;

  /// 全国の分の出典（例：国土地理院 指定緊急避難場所データ）
  static String? get nationwideSource => _nationwideSource;

  /// 全国の分のデータの時点（「2026年12月版」）
  static String? get nationwideDataLabel => _label(_nationwideAsOf);

  /// 神戸市の分を作った日（"2026-11-25"）。データの更新で、新しいかを比べるのに使う
  static String? get generated => _generated;

  /// 全国の分を作った日
  static String? get nationwideGenerated => _nationwideGenerated;

  /// 全国の分を読み終えるのを待つ（読んでいなければ、すぐ終わる）
  static Future<void> get nationwideReady =>
      _nationwideLoading?.future ?? Future.value();

  /// 本物のデータが無く、仮データを使っているか
  static bool get usingSampleData => _usingSampleData;

  /// データの出典（例：神戸市「緊急避難場所・避難所一覧」）
  static String? get source => _source;

  /// データの時点を「2026年4月版」の形で。分からなければ null。
  static String? get dataLabel => _label(_dataAsOf);

  static String? _label(String? asOf) {
    final m = RegExp(r'^(\d{4})-(\d{1,2})').firstMatch(asOf ?? '');
    if (m == null) return null;
    return '${m.group(1)}年${int.parse(m.group(2)!)}月版';
  }

  /// [type] の避難所をどう決めたかの説明（データに指定が無く、推定した災害だけ）。
  /// 例：地震 →「神戸市は地震で緊急避難場所を分けていないため…」
  static String? typeNote(DisasterType type) => _typeNotes[type];

  /// [shelter] を [type] の避難所として出すときの説明。
  /// 推定の説明は神戸市のデータのものなので、全国のデータの避難所には出さない。
  static String? typeNoteFor(DisasterType type, Shelter? shelter) =>
      shelter == null || shelter.source == ShelterSource.kobe
      ? _typeNotes[type]
      : null;

  /// アプリ起動時に1回呼ぶ。失敗しても仮データのまま動く。
  static Future<void> load({AssetBundle? bundle}) async {
    try {
      var text = await (bundle ?? rootBundle).loadString(assetPath);
      // ダウンロードした方が新しければ、そちらを使う
      final downloaded = await _readDownloaded(localFileName);
      if (downloaded != null) {
        final disk = utf8.decode(downloaded, allowMalformed: true);
        if (_newer(
          peekGenerated(utf8.encode(disk)),
          peekGenerated(utf8.encode(text)),
        )) {
          text = disk;
        }
      }
      final data = jsonDecode(text) as Map<String, dynamic>;
      final list = _sheltersFrom(data, ShelterSource.kobe);
      if (list.isEmpty) return;
      _local = list;
      _shelters = [...list, ..._nationwide];
      _usingSampleData = false;
      _source = data['source'] as String?;
      _dataAsOf = data['dataAsOf'] as String?;
      _generated = data['generated'] as String?;
      _typeNotes = {
        for (final MapEntry(:key, :value)
            in ((data['typeNotes'] as Map<String, dynamic>?) ?? {}).entries)
          DisasterType.values[int.parse(key)]: value as String,
      };
    } catch (_) {
      // データファイルが無い・壊れている → 仮データのまま
    }
  }

  /// 全国の避難所（国土地理院）を読み込む。起動後に、待たずに呼ぶ。
  /// 失敗しても神戸市のデータだけで動く。何回呼んでも読むのは1回
  /// （[reload] なら読み直す。データを更新したとき）。
  static Future<void> loadNationwide({
    AssetBundle? bundle,
    bool reload = false,
  }) {
    if (!reload) {
      if (_nationwideLoading case final loading?) return loading.future;
    }
    final loading = _nationwideLoading = Completer<void>();
    () async {
      try {
        final data = await (bundle ?? rootBundle).load(nationwideAssetPath);
        final bundled = data.buffer.asUint8List(
          data.offsetInBytes,
          data.lengthInBytes,
        );
        final downloaded = await _readDownloaded(nationwideFileName);
        final (list, source, asOf, generated) = await _parseInBackground(
          bundled,
          downloaded,
        );
        _nationwide = list;
        _nationwideSource = source;
        _nationwideAsOf = asOf;
        _nationwideGenerated = generated;
        _shelters = [..._local, ...list];
        revision.value++;
      } catch (e) {
        debugPrint('全国の避難所データを読めませんでした：$e');
      } finally {
        loading.complete();
      }
    }();
    return loading.future;
  }

  /// 解凍と読み取りは別の処理（Isolate）で（画面が止まらないように）。
  ///
  /// 別の関数にしているのは、別の処理に渡す関数が [bytes] 以外を持たないようにするため。
  /// loadNationwide の中で書くと、送れない Completer まで一緒に送ろうとして失敗する。
  static Future<NationwideData> _parseInBackground(
    Uint8List bundled,
    Uint8List? downloaded,
  ) => runInBackground(() {
    // ダウンロードした方が新しく、読めれば、そちらを使う
    if (downloaded != null) {
      try {
        final disk = _gunzip(downloaded);
        if (_newer(peekGenerated(disk), peekGenerated(_gunzip(bundled)))) {
          return _nationwideFrom(disk);
        }
      } on Object {
        // こわれていれば、アプリの中の方を使う
      }
    }
    return parseNationwide(bundled);
  });

  /// 全国版のファイル（gzip で圧縮した JSON）の中身を読む
  static NationwideData parseNationwide(Uint8List gz) =>
      _nationwideFrom(_gunzip(gz));

  static NationwideData _nationwideFrom(List<int> raw) {
    final data = jsonDecode(utf8.decode(raw)) as Map<String, dynamic>;
    return (
      _sheltersFrom(data, ShelterSource.gsi),
      data['source'] as String?,
      data['dataAsOf'] as String?,
      data['generated'] as String?,
    );
  }

  // ブラウザ（Web 版）には dart:io の gzip が無いので、Dart だけで書かれた方を使う
  static List<int> _gunzip(List<int> gz) =>
      kIsWeb ? GZipDecoder().decodeBytes(gz) : gzip.decode(gz);

  /// JSON の始めの方から、作った日（"generated":"2026-12-15"）だけを読む（全部は読まない）
  static String? peekGenerated(List<int> json) {
    final head = utf8.decode(
      json.length > 1000 ? json.sublist(0, 1000) : json,
      allowMalformed: true,
    );
    return RegExp(r'"generated"\s*:\s*"(\d{4}-\d{2}-\d{2})"')
        .firstMatch(head)
        ?.group(1);
  }

  /// [a] の日付が [b] より新しいか（分からなければ false）
  static bool _newer(String? a, String? b) =>
      a != null && (b == null || a.compareTo(b) > 0);

  /// ダウンロードしたファイル（無ければ null）
  static Future<Uint8List?> _readDownloaded(String name) async {
    final dir = downloads;
    if (dir == null) return null;
    try {
      final file = File('${dir.path}/$name');
      return await file.exists() ? await file.readAsBytes() : null;
    } on Object {
      return null;
    }
  }

  /// JSON の文字列を避難所のリストにする
  static List<Shelter> parse(
    String jsonText, {
    ShelterSource source = ShelterSource.kobe,
  }) => _sheltersFrom(jsonDecode(jsonText) as Map<String, dynamic>, source);

  static List<Shelter> _sheltersFrom(
    Map<String, dynamic> data,
    ShelterSource source,
  ) => [
    for (final row in data['shelters'] as List<dynamic>)
      Shelter.fromCompact(row as List<dynamic>, source: source),
  ];
}

/// 全国版を読んだ結果：（避難所, 出典, データの時点, 作った日）
typedef NationwideData = (List<Shelter>, String?, String?, String?);
