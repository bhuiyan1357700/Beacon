import 'disaster_type.dart';
import 'geo_point.dart';

/// 避難所（指定緊急避難場所）1か所分のデータ。
class Shelter {
  const Shelter({
    required this.id,
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.supportedTypes,
  });

  final String id;
  final String name;
  final String address;
  final double latitude;
  final double longitude;

  /// この避難所が対応している災害の種類
  final Set<DisasterType> supportedTypes;

  /// shelters.json の1行 `[id, 名前, 住所, 緯度, 経度, 災害ビット]` から作る。
  /// 災害ビットは DisasterType の順番（0=洪水 … 7=火山現象）。
  factory Shelter.fromCompact(List<dynamic> row) {
    final mask = (row[5] as num).toInt();
    return Shelter(
      id: row[0] as String,
      name: row[1] as String,
      address: row[2] as String,
      latitude: (row[3] as num).toDouble(),
      longitude: (row[4] as num).toDouble(),
      supportedTypes: {
        for (final type in DisasterType.values)
          if (mask & (1 << type.index) != 0) type,
      },
    );
  }

  /// 避難所の位置
  GeoPoint get location => GeoPoint(latitude, longitude);

  /// [type] の災害のときに、ここへ避難してよいか
  bool supports(DisasterType type) => supportedTypes.contains(type);
}
