import 'package:flutter/foundation.dart';

import '../models/geo_point.dart';

/// 場所の種類（アイコンと、名前を決めないときの名前）
enum PlaceKind {
  home('家'),
  work('職場'),
  school('学校'),
  family('実家・親せき'),
  other('そのほか');

  const PlaceKind(this.label);

  final String label;
}

/// 登録した「よくいる場所」1つ
class SavedPlace {
  const SavedPlace({
    required this.id,
    required this.name,
    required this.kind,
    required this.location,
  });

  final String id;
  final String name;
  final PlaceKind kind;
  final GeoPoint location;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'kind': kind.name,
    'lat': location.latitude,
    'lng': location.longitude,
  };

  /// 保存したものから戻す（こわれていれば null）
  static SavedPlace? fromJson(Object? json) {
    if (json is! Map) return null;
    final lat = json['lat'];
    final lng = json['lng'];
    final name = json['name'];
    if (lat is! num || lng is! num || name is! String) return null;
    return SavedPlace(
      id: json['id'] is String ? json['id'] as String : '$lat,$lng',
      name: name,
      kind: PlaceKind.values.firstWhere(
        (k) => k.name == json['kind'],
        orElse: () => PlaceKind.other,
      ),
      location: GeoPoint(lat.toDouble(), lng.toDouble()),
    );
  }
}

/// よくいる場所（家・職場・学校など）。先生方のご意見：いくつも場所を登録できるように。
///
/// ホームで場所を切り替えると、その場所の近くの避難所が出る（全国どこでも）。
/// この端末の中だけに保存し（SettingsStore）、外には送らない。
class MyPlaces extends ChangeNotifier {
  MyPlaces._();

  static final instance = MyPlaces._();

  /// 登録できる数
  static const max = 10;

  List<SavedPlace> _places = const [];

  List<SavedPlace> get places => _places;

  bool get isFull => _places.length >= max;

  /// 場所を足す（いっぱいなら何もしない）
  SavedPlace? add({
    required String name,
    required PlaceKind kind,
    required GeoPoint location,
  }) {
    if (isFull) return null;
    // 時刻だけだと、続けて足したときに同じになることがあるので、使っていない番号を付ける
    final time = DateTime.now().microsecondsSinceEpoch;
    var n = 0;
    String id;
    do {
      id = '$time-${n++}';
    } while (_places.any((p) => p.id == id));
    final place = SavedPlace(
      id: id,
      name: name.trim().isEmpty ? kind.label : name.trim(),
      kind: kind,
      location: location,
    );
    _places = [..._places, place];
    notifyListeners();
    return place;
  }

  void remove(String id) {
    _places = [
      for (final p in _places)
        if (p.id != id) p,
    ];
    notifyListeners();
  }

  /// 覚えていた場所を戻す
  void restore(List<SavedPlace> places) {
    _places = List.unmodifiable(places.take(max));
    notifyListeners();
  }

  /// すべて消す（テスト用）
  void clear() => restore(const []);
}
