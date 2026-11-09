import 'package:beacon/data/shelter_repository.dart';
import 'package:beacon/models/disaster_type.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('shelters.json の形を読み込める', () {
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
    expect(shelters[1].supportedTypes, {DisasterType.flood});
  });

  test('データが無いときは仮データのまま', () {
    expect(ShelterRepository.usingSampleData, isTrue);
    expect(ShelterRepository.shelters, isNotEmpty);
  });
}
