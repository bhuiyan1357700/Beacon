import 'package:beacon/models/evacuation_route.dart';
import 'package:beacon/models/geo_point.dart';
import 'package:beacon/services/fakes/fake_location_service.dart';
import 'package:beacon/services/guidance.dart';
import 'package:beacon/services/polyline.dart';
import 'package:beacon/services/route_steps.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // 北へ約222m進み、右（東）へ曲がって約183m進むルート
  const start = GeoPoint(34.6900, 135.1900);
  const corner = GeoPoint(34.6920, 135.1900);
  const end = GeoPoint(34.6920, 135.1920);
  final route = buildRoute([start, corner, end]);
  final line = Polyline(route.points);

  /// ルートを [meters] ごとに歩いたときの読み上げを集める
  List<String> walk(GuidanceSession session, double meters) {
    final spoken = <String>[];
    for (var d = 0.0; d <= line.lengthMeters + meters; d += meters) {
      final u = session.update(line.pointAt(d));
      if (u.announcement != null) spoken.add(u.announcement!);
    }
    return spoken;
  }

  test('ルートどおりに歩くと、順番に案内が流れる', () {
    final spoken = walk(GuidanceSession(route), 5);
    expect(spoken, [
      '北へ進みます。避難所まで約410mです',
      '約50m先、右に曲がります',
      'まもなく、右に曲がります',
      '約50m先、避難所に到着します',
      '避難所に到着しました',
    ]);
  });

  test('同じ案内は2回言わない', () {
    final session = GuidanceSession(route);
    session.update(start);
    final near = line.pointAt(line.distanceAt(1) - 10);
    expect(session.update(near).announcement, 'まもなく、右に曲がります');
    expect(session.update(near).announcement, isNull);
  });

  test('残りの距離と次の案内ポイント', () {
    final session = GuidanceSession(route);
    final u = session.update(line.pointAt(100));
    expect(u.nextStep.maneuver, Maneuver.right);
    expect(u.distanceToNextStepMeters, closeTo(line.distanceAt(1) - 100, 1));
    expect(u.remainingDistanceMeters, closeTo(line.lengthMeters - 100, 1));
    expect(u.hasArrived, isFalse);
  });

  test('ルートから外れたら知らせ、戻ったらまた案内する', () {
    final session = GuidanceSession(route);
    session.update(start);
    // ルートの西へ約90m
    final off = session.update(const GeoPoint(34.6905, 135.1890));
    expect(off.isOffRoute, isTrue);
    expect(off.announcement, 'ルートから外れています');
    expect(session.update(const GeoPoint(34.6906, 135.1890)).announcement,
        isNull);
    final back = session.update(line.pointAt(60));
    expect(back.isOffRoute, isFalse);
    expect(back.announcement, 'ルートに戻りました');
  });

  test('GPS のぶれで少し戻っても、進んだ距離は減らない', () {
    final session = GuidanceSession(route);
    session.update(line.pointAt(150));
    final u = session.update(line.pointAt(140));
    expect(u.remainingDistanceMeters, closeTo(line.lengthMeters - 150, 1));
  });

  test('仮の位置情報でルートを歩くと、到着まで案内される', () async {
    final location = FakeLocationService();
    final session = GuidanceSession(route);
    final updates = <GuidanceUpdate>[];
    final sub = session.follow(location.watchPosition()).listen(updates.add);
    await location.simulateWalk(
      route.points,
      speedup: 500,
      tick: const Duration(milliseconds: 10),
    );
    await Future<void>.delayed(Duration.zero);
    await sub.cancel();
    location.dispose();
    expect(updates.last.hasArrived, isTrue);
    expect(updates.last.position, end);
    expect(
      updates.map((u) => u.announcement).whereType<String>(),
      contains('避難所に到着しました'),
    );
  });
}
