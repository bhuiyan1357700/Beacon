import 'dart:io';
import 'dart:math' as math;

import 'package:beacon/data/shelter_repository.dart';
import 'package:beacon/models/disaster_type.dart';
import 'package:beacon/models/geo_point.dart';
import 'package:beacon/models/shelter.dart';
import 'package:beacon/services/shelter_finder.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// テスト用：アプリの中のファイルの代わりに、ディスクのファイルを返す
class _FileBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(File(key).readAsBytesSync());
}

void main() {
  late List<Shelter> japan;

  setUpAll(() {
    final gz = File(ShelterRepository.nationwideAssetPath).readAsBytesSync();
    final watch = Stopwatch()..start();
    final (list, source, asOf, _) = ShelterRepository.parseNationwide(gz);
    // ignore: avoid_print
    print('全国 ${list.length}か所を ${watch.elapsedMilliseconds}ms で読みました');
    japan = list;
    expect(source, contains('国土地理院'));
    expect(asOf, isNotNull);
  });

  test('アプリと同じように、別の処理（Isolate）で全国の分を読み込める', () async {
    await ShelterRepository.loadNationwide(bundle: _FileBundle());
    expect(ShelterRepository.hasNationwide, isTrue);
    expect(ShelterRepository.nationwideCount, greaterThan(100000));
    expect(ShelterRepository.revision.value, greaterThan(0));
    expect(ShelterRepository.nationwideDataLabel, isNotNull);
  });

  test('全国の避難所（国土地理院）が入っていて、神戸市の分は入っていない', () {
    expect(japan.length, greaterThan(100000));
    expect(japan.every((s) => s.source == ShelterSource.gsi), isTrue);
    expect(japan.any((s) => s.address.startsWith('兵庫県神戸市')), isFalse);
    // 大阪・東京・札幌・那覇の近くにも、地震の避難所がある
    for (final (lat, lng) in const [
      (34.7025, 135.4959), // 大阪駅
      (35.6812, 139.7671), // 東京駅
      (43.0687, 141.3508), // 札幌駅
      (26.2124, 127.6792), // 那覇
    ]) {
      final near = ShelterFinder(japan)
          .nearestFor(DisasterType.earthquake, lat, lng, limit: 3);
      expect(near, hasLength(3));
      expect(near.first.distanceMeters, lessThan(3000));
    }
  });

  test('マス目の索引で探しても、すべてを比べたときと同じ結果になる', () {
    final random = math.Random(7);
    final finder = ShelterFinder(japan);
    for (var i = 0; i < 300; i++) {
      // 日本の近く（海の上も含む）のでたらめな場所
      final lat = 26 + random.nextDouble() * 19;
      final lng = 127 + random.nextDouble() * 18;
      final type = DisasterType.values[random.nextInt(8)];
      final fast = finder.nearestFor(type, lat, lng, limit: 3);

      final here = GeoPoint(lat, lng);
      final slow = [
        for (final s in japan)
          if (s.supports(type)) (s, here.distanceTo(s.location)),
      ]..sort((a, b) => a.$2.compareTo(b.$2));
      final expected = [
        for (final (s, d) in slow.take(3))
          if (d <= 50000) s.id,
      ];
      expect(
        [for (final m in fast) m.shelter.id],
        expected,
        reason: '($lat, $lng) ${type.name}',
      );
    }
  });

  test('神戸市の推定の説明は、全国のデータの避難所には出さない', () {
    final gsi = japan.first;
    final kobe = Shelter(
      id: 'kobe-1',
      name: '',
      address: '',
      latitude: 34.69,
      longitude: 135.19,
      supportedTypes: const {DisasterType.earthquake},
    );
    expect(ShelterRepository.typeNoteFor(DisasterType.earthquake, gsi), isNull);
    // 神戸市の避難所なら、読み込んだ説明（ここでは無いので null）をそのまま返す
    expect(
      ShelterRepository.typeNoteFor(DisasterType.earthquake, kobe),
      ShelterRepository.typeNote(DisasterType.earthquake),
    );
  });
}
