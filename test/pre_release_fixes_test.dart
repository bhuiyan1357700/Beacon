// 使ってみて見つけた3つの不具合が、もどってこないことを確かめるテスト：
// - ホーム：移動しても、前の場所の避難所が出たままだった
// - ルート：いちばん近い交差点がうしろにあると、いったん戻ってから Uターンした
// - 無事です：体験・デモで、地図のリンクが着いた避難所ではなく出発の場所だった

import 'package:beacon/data/sample_shelters.dart';
import 'package:beacon/screens/home_screen.dart';
import 'package:beacon/screens/send_safe_screen.dart';
import 'package:beacon/services/route_steps.dart';
import 'package:beacon/services/services.dart';
import 'package:beacon/widgets/beacon_map.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'screens/test_helpers.dart';

void main() {
  tearDown(Services.useFakes);

  group('ホームは、いる場所を追いかける', () {
    late FakeLocationService location;
    setUp(() => Services.location = location = FakeLocationService());

    GeoPoint? shown(WidgetTester tester) =>
        tester.widget<BeaconMap>(find.byType(BeaconMap)).position;

    testWidgets('歩くと今の場所に変わる（少しの GPS のぶれでは変わらない）', (tester) async {
      await pumpScreen(tester, const HomeScreen());
      expect(shown(tester), demoLocation);

      // 約5m：そのまま
      location.moveTo(
        GeoPoint(demoLocation.latitude + 0.00005, demoLocation.longitude),
      );
      await tester.pumpAndSettle();
      expect(shown(tester), demoLocation);

      // 約1km
      final far = GeoPoint(demoLocation.latitude + 0.009, 135.1955);
      location.moveTo(far);
      await tester.pumpAndSettle();
      expect(shown(tester), far);
    });

    testWidgets('アプリを閉じているあいだは止め、戻ったら今の場所にする', (tester) async {
      await pumpScreen(tester, const HomeScreen());
      void state(AppLifecycleState s) =>
          tester.binding.handleAppLifecycleStateChanged(s);
      state(AppLifecycleState.inactive);
      state(AppLifecycleState.hidden);
      state(AppLifecycleState.paused);
      final far = GeoPoint(demoLocation.latitude + 0.009, 135.1955);
      location.moveTo(far);
      state(AppLifecycleState.hidden);
      state(AppLifecycleState.inactive);
      state(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(shown(tester), far);
    });
  });

  group('ルートは、道のとちゅうから始まる', () {
    // 東へまっすぐの道。1つめの交差点は、出発地の 30m うしろ
    GeoPoint east(double m, {double north = 0}) =>
        GeoPoint(34.69 + north / 111195, 135.19 + m / 91430);
    final road = [east(0), east(200), east(400)];

    test('うしろの交差点まで戻らない（到着も行きすぎない）', () {
      final from = east(30, north: 5);
      final to = east(370, north: 5);
      final line = trimEnds(road, from, to);
      expect(line.first.distanceTo(east(30)), lessThan(1));
      expect(line.last.distanceTo(east(370)), lessThan(1));
      expect(line, hasLength(3));

      List<Maneuver> steps(List<GeoPoint> middle) => [
        for (final s in buildRoute([from, ...middle, to]).steps) s.maneuver,
      ];
      expect(steps(road), contains(Maneuver.uTurn), reason: '直す前の線');
      expect(steps(line), isNot(contains(Maneuver.uTurn)));
    });

    test('交差点がいちばん近いときは、そのまま', () {
      expect(trimEnds(road, east(-20), east(420)), road);
    });
  });

  group('「無事です」の地図のリンク', () {
    final shelter = sampleShelters.first;
    String link(GeoPoint p) =>
        '?q=${p.latitude.toStringAsFixed(5)},${p.longitude.toStringAsFixed(5)}';
    String text(WidgetTester tester) =>
        tester.widget<TextField>(find.byType(TextField)).controller!.text;

    testWidgets('体験では、着いた避難所の場所', (tester) async {
      await pumpScreen(tester, SendSafeScreen(shelter: shelter, practice: true));
      expect(text(tester), contains(link(shelter.location)));
    });

    testWidgets('デモでも、着いた避難所の場所', (tester) async {
      Services.location = AppLocationService(
        gps: FakeLocationService(),
        forceDemo: true,
      );
      await pumpScreen(tester, SendSafeScreen(shelter: shelter));
      expect(text(tester), contains(link(shelter.location)));
      expect(text(tester), contains('（デモの位置です）'));
    });

    testWidgets('本番では、本当の現在地のまま', (tester) async {
      const here = GeoPoint(34.6911, 135.1822);
      Services.location = FakeLocationService(start: here);
      await pumpScreen(tester, SendSafeScreen(shelter: shelter));
      expect(text(tester), contains(link(here)));
    });
  });
}
