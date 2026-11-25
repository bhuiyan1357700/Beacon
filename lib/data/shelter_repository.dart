import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/disaster_type.dart';
import '../models/shelter.dart';
import 'sample_shelters.dart';

/// 避難所データの読み込み担当。
///
/// アプリ起動時に `assets/data/shelters.json` を読み込む。
/// 今入っているのは神戸市「緊急避難場所・避難所一覧」を
/// tools/convert_shelters.py で変換したもの（433か所）。
/// ファイルが無いときは、仮データ（sample_shelters.dart）を使う。
///
/// 担当：バックエンド
class ShelterRepository {
  ShelterRepository._();

  static const assetPath = 'assets/data/shelters.json';

  static List<Shelter> _shelters = sampleShelters;
  static bool _usingSampleData = true;
  static String? _source;
  static String? _dataAsOf;
  static Map<DisasterType, String> _typeNotes = const {};

  /// 今使っている避難所の一覧
  static List<Shelter> get shelters => _shelters;

  /// 本物のデータが無く、仮データを使っているか
  static bool get usingSampleData => _usingSampleData;

  /// データの出典（例：神戸市「緊急避難場所・避難所一覧」）
  static String? get source => _source;

  /// データの時点を「2026年4月版」の形で。分からなければ null。
  static String? get dataLabel {
    final m = RegExp(r'^(\d{4})-(\d{1,2})').firstMatch(_dataAsOf ?? '');
    if (m == null) return null;
    return '${m.group(1)}年${int.parse(m.group(2)!)}月版';
  }

  /// [type] の避難所をどう決めたかの説明（データに指定が無く、推定した災害だけ）。
  /// 例：地震 →「神戸市は地震で緊急避難場所を分けていないため…」
  static String? typeNote(DisasterType type) => _typeNotes[type];

  /// アプリ起動時に1回呼ぶ。失敗しても仮データのまま動く。
  static Future<void> load({AssetBundle? bundle}) async {
    try {
      final text = await (bundle ?? rootBundle).loadString(assetPath);
      final data = jsonDecode(text) as Map<String, dynamic>;
      final list = _sheltersFrom(data);
      if (list.isEmpty) return;
      _shelters = list;
      _usingSampleData = false;
      _source = data['source'] as String?;
      _dataAsOf = data['dataAsOf'] as String?;
      _typeNotes = {
        for (final MapEntry(:key, :value)
            in ((data['typeNotes'] as Map<String, dynamic>?) ?? {}).entries)
          DisasterType.values[int.parse(key)]: value as String,
      };
    } catch (_) {
      // データファイルが無い・壊れている → 仮データのまま
    }
  }

  /// JSON の文字列を避難所のリストにする
  static List<Shelter> parse(String jsonText) =>
      _sheltersFrom(jsonDecode(jsonText) as Map<String, dynamic>);

  static List<Shelter> _sheltersFrom(Map<String, dynamic> data) => [
    for (final row in data['shelters'] as List<dynamic>)
      Shelter.fromCompact(row as List<dynamic>),
  ];
}
