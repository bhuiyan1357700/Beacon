// ナビ画面のテスト
//
// 「skip: true」は、Figma（v2）のデザイン通りに作ったら通るはずのゴール。
// 画面を作ったら skip を消して確認してください。

import 'package:beacon/data/sample_shelters.dart';
import 'package:beacon/models/disaster_type.dart';
import 'package:beacon/screens/navigation_screen.dart';
import 'package:beacon/services/shelter_finder.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_helpers.dart';

void main() {
  // テスト用：避難所Aまで350m
  final match = ShelterMatch(sampleShelters.first, 350);

  // ---- 今すでに通るテスト ----

  testWidgets('行き先の避難所の名前が出る', (tester) async {
    await pumpScreen(
      tester,
      NavigationScreen(match: match, disasterType: DisasterType.earthquake),
    );
    expect(find.text(sampleShelters.first.name), findsOneWidget);
  });

  // ---- ゴール（デザイン v2 を作ったら skip を消す） ----

  testWidgets('残りの距離が「残り 350m」のように出る', (tester) async {
    await pumpScreen(
      tester,
      NavigationScreen(match: match, disasterType: DisasterType.earthquake),
    );
    expect(find.textContaining('残り 350m'), findsOneWidget);
  }, skip: true);

  testWidgets('音声案内の表示と「案内を終了」ボタンがある', (tester) async {
    await pumpScreen(
      tester,
      NavigationScreen(match: match, disasterType: DisasterType.earthquake),
    );
    expect(find.textContaining('音声案内'), findsOneWidget);
    expect(find.textContaining('案内を終了'), findsOneWidget);
  }, skip: true);
}
