import 'dart:io';

import 'package:beacon/data/shelter_repository.dart';
import 'package:beacon/models/disaster_type.dart';
import 'package:beacon/models/shelter.dart';
import 'package:beacon/services/shelter_finder.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// テスト用：文字列を assets/data/shelters.json として返す
class _FakeBundle extends CachingAssetBundle {
  _FakeBundle(this.text);

  final String text;

  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(Uint8List.fromList(text.codeUnits));

  @override
  Future<String> loadString(String key, {bool cache = true}) async => text;
}

void main() {
  test('shelters.json の古い形（v1）も読み込める', () {
    // 災害ビット 24 = 地震(3) + 津波(4)
    const json = '{"version":1,"shelters":['
        '["A1","テスト小学校","神戸市中央区1-1",34.69,135.19,24],'
        '["A2","テスト公園","神戸市中央区2-2",34.70,135.20,1]'
        ']}';
    final shelters = ShelterRepository.parse(json);

    expect(shelters.length, 2);
    expect(shelters[0].name, 'テスト小学校');
    expect(shelters[0].latitude, 34.69);
    expect(
      shelters[0].supportedTypes,
      {DisasterType.earthquake, DisasterType.tsunami},
    );
    expect(shelters[0].cautionTypes, isEmpty);
    expect(shelters[1].supportedTypes, {DisasterType.flood});
  });

  test('データが無いときは仮データのまま', () {
    expect(ShelterRepository.usingSampleData, isTrue);
    expect(ShelterRepository.shelters, isNotEmpty);
  });

  test('v2：注意（△）・備考・データの時点・推定の説明を読み込める', () async {
    // 災害ビット 24 = 地震 + 津波、注意ビット 16 = 津波
    const json = '{"version":2,"source":"神戸市「緊急避難場所・避難所一覧」",'
        '"dataAsOf":"2026-04","typeNotes":{"3":"地震はすべて"},'
        '"shelters":[["kobe-4","東灘高校","神戸市東灘区深江浜町50",34.71,135.30,24,16,'
        '"≪津波時≫建物の3階以上へ"]]}';
    await ShelterRepository.load(bundle: _FakeBundle(json));

    final s = ShelterRepository.shelters.single;
    expect(s.supports(DisasterType.tsunami), isTrue);
    expect(s.needsCautionFor(DisasterType.tsunami), isTrue);
    expect(s.needsCautionFor(DisasterType.earthquake), isFalse);
    expect(s.note, '≪津波時≫建物の3階以上へ');
    expect(ShelterRepository.usingSampleData, isFalse);
    expect(ShelterRepository.dataLabel, '2026年4月版');
    expect(ShelterRepository.typeNote(DisasterType.earthquake), '地震はすべて');
    expect(ShelterRepository.typeNote(DisasterType.tsunami), isNull);
  });

  test('近い順に並べるが、注意の無い避難所（○）を先にする', () {
    Shelter shelter(String id, double lat, {bool caution = false}) => Shelter(
          id: id,
          name: id,
          address: '',
          latitude: lat,
          longitude: 135.19,
          supportedTypes: {DisasterType.tsunami},
          cautionTypes: caution ? {DisasterType.tsunami} : const {},
        );
    final finder = ShelterFinder([
      shelter('近いけど注意', 34.6901, caution: true),
      shelter('遠い○', 34.7000),
      shelter('少し遠い○', 34.6950),
    ]);
    final results = finder.nearestFor(DisasterType.tsunami, 34.69, 135.19);
    expect(results.map((m) => m.shelter.id), ['少し遠い○', '遠い○', '近いけど注意']);
    expect(results.last.caution, isTrue);
  });

  test('アプリに入っている神戸市のデータ（433か所）が正しく読める', () async {
    final text = await File('assets/data/shelters.json').readAsString();
    await ShelterRepository.load(bundle: _FakeBundle(text));
    final shelters = ShelterRepository.shelters;

    expect(shelters, hasLength(433));
    expect(ShelterRepository.dataLabel, '2026年4月版');
    // 住所は「住所の目安」ではなく本当の住所
    expect(shelters.every((s) => s.address.startsWith('神戸市')), isTrue);
    // すべて神戸市の範囲内
    for (final s in shelters) {
      expect(s.latitude, inInclusiveRange(34.6, 34.9), reason: s.name);
      expect(s.longitude, inInclusiveRange(134.9, 135.4), reason: s.name);
    }
    // 読みがな（カタカナ）が名前に残っていない
    expect(shelters.where((s) => s.name.endsWith('オクガイ')), isEmpty);
    // 地震はすべて、火山は無し
    expect(shelters.every((s) => s.supports(DisasterType.earthquake)), isTrue);
    expect(shelters.any((s) => s.supports(DisasterType.volcano)), isFalse);
    expect(ShelterRepository.typeNote(DisasterType.earthquake), isNotNull);
  });
}
