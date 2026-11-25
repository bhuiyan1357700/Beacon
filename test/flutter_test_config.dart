import 'dart:async';

import 'package:beacon/widgets/beacon_map.dart';

/// すべてのテストの前に1回だけ動く（flutter test の決まりのファイル名）。
///
/// テストではネットにつながないので、地図の絵（国土地理院タイル）は読まない。
/// ピン・ルート・現在地はふつうに描かれる。
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  BeaconMap.showTiles = false;
  await testMain();
}
