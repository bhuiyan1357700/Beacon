import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/shelter.dart';
import 'sample_shelters.dart';

/// 避難所データの読み込み担当。
///
/// アプリ起動時に `assets/data/shelters.json`（国土地理院のデータを
/// tools/convert_shelters.py で変換したもの）を読み込む。
/// ファイルがまだ無いときは、仮データ（sample_shelters.dart）を使う。
///
/// 担当：バックエンド
class ShelterRepository {
  ShelterRepository._();

  static const assetPath = 'assets/data/shelters.json';

  static List<Shelter> _shelters = sampleShelters;
  static bool _usingSampleData = true;

  /// 今使っている避難所の一覧
  static List<Shelter> get shelters => _shelters;

  /// 本物のデータが無く、仮データを使っているか
  static bool get usingSampleData => _usingSampleData;

  /// アプリ起動時に1回呼ぶ。失敗しても仮データのまま動く。
  static Future<void> load({AssetBundle? bundle}) async {
    try {
      final text = await (bundle ?? rootBundle).loadString(assetPath);
      final list = parse(text);
      if (list.isNotEmpty) {
        _shelters = list;
        _usingSampleData = false;
      }
    } catch (_) {
      // データファイルがまだ無い・壊れている → 仮データのまま
    }
  }

  /// JSON の文字列を避難所のリストにする
  static List<Shelter> parse(String jsonText) {
    final data = jsonDecode(jsonText) as Map<String, dynamic>;
    final rows = data['shelters'] as List<dynamic>;
    return [for (final row in rows) Shelter.fromCompact(row as List<dynamic>)];
  }
}
