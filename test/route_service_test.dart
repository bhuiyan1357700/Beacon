import 'package:beacon/data/sample_shelters.dart';
import 'package:beacon/models/disaster_type.dart';
import 'package:beacon/models/evacuation_route.dart';
import 'package:beacon/models/geo_point.dart';
import 'package:beacon/services/fakes/fake_location_service.dart';
import 'package:beacon/services/fakes/fake_route_service.dart';
import 'package:beacon/services/route_service.dart';
import 'package:beacon/services/route_steps.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const service = FakeRouteService();
  final shelterA = sampleShelters.first; // 三宮駅の北西

  test('仮ルート：出発地から始まり、避難所で終わる', () async {
    final plan = await service.planRoute(
      from: demoLocation,
      to: shelterA,
      disasterType: DisasterType.tsunami,
    );
    final route = plan.main;
    expect(route.points.first, demoLocation);
    expect(route.points.last, shelterA.location);
    expect(route.steps.first.maneuver, Maneuver.depart);
    expect(route.steps.last.maneuver, Maneuver.arrive);
    expect(route.steps.last.pointIndex, route.points.length - 1);
    // L字なので直線距離より長い
    expect(route.distanceMeters,
        greaterThan(demoLocation.distanceTo(shelterA.location)));
    expect(route.estimatedDuration.inSeconds, route.distanceMeters.round());
    expect(plan.alternatives, hasLength(1));
  });

  test('仮ルート：北に進んでから西へ曲がる＝左折', () async {
    final plan = await service.planRoute(
      from: demoLocation,
      to: shelterA,
      disasterType: DisasterType.earthquake,
    );
    final steps = plan.main.steps;
    expect(steps.map((s) => s.maneuver),
        [Maneuver.depart, Maneuver.left, Maneuver.arrive]);
    expect(steps.first.instruction, '北へ進みます');
    // 区間の距離を足すと全体の距離になる
    final sum = steps.fold<double>(0, (t, s) => t + s.distanceMeters);
    expect(sum, closeTo(plan.main.distanceMeters, 0.01));
  });

  test('出発地と避難所が同じならエラー', () {
    expect(
      service.planRoute(
        from: shelterA.location,
        to: shelterA,
        disasterType: DisasterType.flood,
      ),
      throwsA(isA<RouteNotFoundException>()),
    );
  });

  test('曲がり方の判定', () {
    expect(maneuverForTurn(5), isNull);
    expect(maneuverForTurn(90), Maneuver.right);
    expect(maneuverForTurn(-90), Maneuver.left);
    expect(maneuverForTurn(30), Maneuver.slightRight);
    expect(maneuverForTurn(-30), Maneuver.slightLeft);
    expect(maneuverForTurn(170), Maneuver.uTurn);
    expect(maneuverForTurn(350), isNull); // 北(0°)から北西寄り(350°)は−10°
    expect(maneuverForTurn(270), Maneuver.left); // 北→西
  });

  test('ほぼまっすぐの点は案内ポイントにしない', () {
    const a = GeoPoint(34.6900, 135.1900);
    const b = GeoPoint(34.6910, 135.19001);
    const c = GeoPoint(34.6920, 135.1900);
    final route = buildRoute([a, b, c]);
    expect(route.steps.map((s) => s.maneuver),
        [Maneuver.depart, Maneuver.arrive]);
  });
}
