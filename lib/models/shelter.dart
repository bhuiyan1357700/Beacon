import 'disaster_type.dart';
import 'geo_point.dart';

/// 避難所（緊急避難場所）1か所分のデータ。
class Shelter {
  const Shelter({
    required this.id,
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.supportedTypes,
    this.cautionTypes = const {},
    this.note = '',
  });

  final String id;
  final String name;
  final String address;
  final double latitude;
  final double longitude;

  /// この避難所が対応している災害の種類（注意つきのものも含む）
  final Set<DisasterType> supportedTypes;

  /// 使えるが注意がある災害（神戸市のデータの「△」）。理由は [note]。
  final Set<DisasterType> cautionTypes;

  /// 神戸市のデータの「備考」（例：≪津波時≫建物の3階以上へ）。無ければ空。
  final String note;

  /// shelters.json の1行から作る。
  ///
  /// `[id, 名前, 住所, 緯度, 経度, 災害ビット, 注意ビット, 備考]`
  /// （注意ビット・備考は無くてもよい＝古い形式）。
  /// ビットは DisasterType の順番（0=洪水 … 7=火山現象）。
  factory Shelter.fromCompact(List<dynamic> row) {
    Set<DisasterType> types(int mask) => {
      for (final type in DisasterType.values)
        if (mask & (1 << type.index) != 0) type,
    };
    return Shelter(
      id: row[0] as String,
      name: row[1] as String,
      address: row[2] as String,
      latitude: (row[3] as num).toDouble(),
      longitude: (row[4] as num).toDouble(),
      supportedTypes: types((row[5] as num).toInt()),
      cautionTypes: row.length > 6 ? types((row[6] as num).toInt()) : const {},
      note: row.length > 7 ? row[7] as String : '',
    );
  }

  /// 避難所の位置
  GeoPoint get location => GeoPoint(latitude, longitude);

  /// [type] の災害のときに、ここへ避難してよいか（注意つきも含む）
  bool supports(DisasterType type) => supportedTypes.contains(type);

  /// [type] の災害のときは、注意して使う場所か（備考を読む必要がある）
  bool needsCautionFor(DisasterType type) => cautionTypes.contains(type);
}
