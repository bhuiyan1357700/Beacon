// よくいる場所のテスト（先生方のご意見：いくつも場所を登録できるように）。

import 'package:beacon/data/app_settings.dart';
import 'package:beacon/data/my_places.dart';
import 'package:beacon/data/sample_shelters.dart';
import 'package:beacon/data/settings_store.dart';
import 'package:beacon/screens/home_screen.dart';
import 'package:beacon/screens/place_edit_screen.dart';
import 'package:beacon/screens/places_screen.dart';
import 'package:beacon/services/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'screens/test_helpers.dart';

void main() {
  final places = MyPlaces.instance;
  setUp(places.clear);
  tearDown(() {
    places.clear();
    Services.useFakes();
  });

  test('足す・消す・名前を決めなければ種類の名前', () {
    final home = places.add(
      name: '',
      kind: PlaceKind.home,
      location: const GeoPoint(34.69, 135.19),
    )!;
    places.add(
      name: '大阪の職場',
      kind: PlaceKind.work,
      location: const GeoPoint(34.70, 135.50),
    );
    expect(places.places.map((p) => p.name), ['家', '大阪の職場']);
    places.remove(home.id);
    expect(places.places.map((p) => p.name), ['大阪の職場']);
  });

  test('10か所までで、それ以上は足せない', () {
    for (var i = 0; i < 12; i++) {
      places.add(
        name: '$i',
        kind: PlaceKind.other,
        location: GeoPoint(34.6 + i / 100, 135.1),
      );
    }
    expect(places.places, hasLength(MyPlaces.max));
    expect(places.isFull, isTrue);
  });

  test('端末に覚えて、次の起動で戻る（こわれた行は無視）', () async {
    final storage = MemorySettingsStorage();
    final store = SettingsStore(storage);
    await store.attach(settings: AppSettings.instance, places: places);
    places.add(
      name: '学校',
      kind: PlaceKind.school,
      location: const GeoPoint(34.7, 135.2),
    );
    await store.flushed;
    storage.data['places'] = [
      ...storage.data['places']! as List,
      {'name': 'こわれた行'},
    ];

    places.clear();
    await SettingsStore(storage)
        .attach(settings: AppSettings.instance, places: places);
    expect(places.places.single.name, '学校');
    expect(places.places.single.kind, PlaceKind.school);
    expect(places.places.single.location, const GeoPoint(34.7, 135.2));
  });

  testWidgets('ホームで場所を切り替えると、その近くの避難所になる', (tester) async {
    // 「家」を、仮の避難所C のすぐそばにする（現在地は三宮駅付近＝避難所A が近い）
    final c = sampleShelters[2];
    places.add(name: '', kind: PlaceKind.home, location: c.location);

    await pumpScreen(tester, const HomeScreen());
    expect(find.text('現在地'), findsOneWidget);
    final nearHere = find.text(sampleShelters.first.name);
    expect(nearHere, findsOneWidget);

    await tester.tap(find.text('家'));
    await tester.pumpAndSettle();
    expect(find.textContaining('家の近くの避難所です'), findsOneWidget);
    // いちばん上（いちばん近い）の避難所が C になる
    final names = [
      for (final s in sampleShelters)
        if (find.text(s.name).evaluate().isNotEmpty)
          (s.name, tester.getTopLeft(find.text(s.name)).dy),
    ]..sort((a, b) => a.$2.compareTo(b.$2));
    expect(names.first.$1, c.name);

    await tester.tap(find.text('現在地'));
    await tester.pumpAndSettle();
    expect(find.textContaining('家の近くの避難所です'), findsNothing);
  });

  testWidgets('ホームの「家や職場を登録」から、いまいる場所で足せる', (tester) async {
    await pumpScreen(tester, const HomeScreen());
    await tester.tap(find.text('家や職場を登録'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('職場'));
    await tester.enterText(find.byType(EditableText), '本社');
    final page = find
        .descendant(
          of: find.byType(PlaceEditScreen),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('いまいる場所にする'),
      200,
      scrollable: page,
    );
    await tester.tap(find.text('いまいる場所にする'));
    await tester.pump();
    await tester.scrollUntilVisible(find.text('保存する'), 200, scrollable: page);
    await tester.tap(find.text('保存する'));
    await tester.pumpAndSettle();

    expect(places.places.single.name, '本社');
    expect(places.places.single.kind, PlaceKind.work);
    expect(places.places.single.location, demoLocation);
    // 足した場所が選ばれている
    expect(find.textContaining('本社の近くの避難所です'), findsOneWidget);
  });

  testWidgets('設定の一覧から消せる', (tester) async {
    places.add(
      name: '実家',
      kind: PlaceKind.family,
      location: const GeoPoint(34.7, 135.2),
    );
    await pumpScreen(tester, const PlacesScreen());
    expect(find.text('実家'), findsOneWidget);
    await tester.tap(find.byTooltip('実家を消す'));
    await tester.pump();
    expect(places.places, isEmpty);
    expect(find.text('まだ登録していません'), findsOneWidget);
  });
}
