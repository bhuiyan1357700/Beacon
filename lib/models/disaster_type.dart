import 'package:flutter/material.dart';

/// 災害の種類。
///
/// 国土地理院「指定緊急避難場所データ」の8つの災害種別に合わせている。
/// 避難所ごとに「どの災害に対応しているか」がこの8種類で決まっている。
///
/// ※ 並び順は shelters.json の災害ビットの番号なので、変えないこと。
///   画面に並べる順番は [DisasterType.displayOrder] を使う。
enum DisasterType {
  flood('洪水', Icons.water, Color(0xFF1E6FD9)),
  landslide('土砂災害', Icons.landslide, Color(0xFF8D5524)),
  stormSurge('高潮', Icons.waves, Color(0xFF0C8E9B)),
  earthquake('地震', Icons.vibration, Color(0xFFE0661B)),
  tsunami('津波', Icons.tsunami, Color(0xFF1F4E9E)),
  fire('大規模な火事', Icons.local_fire_department, Color(0xFFC2185B), '火事'),
  inlandFlood('内水氾濫', Icons.water_drop, Color(0xFF3D8BD9)),
  volcano('火山現象', Icons.volcano, Color(0xFF6D4C41));

  const DisasterType(this.label, this.icon, this.color, [this._shortLabel]);

  /// 画面に並べる順番（Figma v2 の「災害を選ぶ」と同じ）
  static const displayOrder = [
    earthquake,
    tsunami,
    flood,
    landslide,
    stormSurge,
    fire,
    inlandFlood,
    volcano,
  ];

  /// 画面に表示する日本語名
  final String label;

  final String? _shortLabel;

  /// タイル・ボタン用の短い名前（例：大規模な火事 → 火事）
  String get shortLabel => _shortLabel ?? label;

  /// アイコン
  final IconData icon;

  /// 緊急モードで使う、この災害のテーマカラー
  final Color color;
}
