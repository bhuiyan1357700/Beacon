// エミュレーター・本物の端末で、本物のデータを使ったアプリの流れを確かめる。
//
//   flutter test integration_test/app_test.dart -d emulator-5554
//
// 中身は test/real_data_flow_test.dart と同じ（パソコンでも同じテストが動く）。
// ちがうのは、本物の端末（Android の画面・別の処理 Isolate）の上で動かすこと。
// 地図の絵（国土地理院タイル）は、パソコンのテストと同じく読まない
// （テストの途中でネットの読み込みが失敗すると、テストが失敗になるため）。

import 'package:beacon/data/first_launch.dart';
import 'package:beacon/widgets/beacon_map.dart';
import 'package:integration_test/integration_test.dart';

import '../test/real_data_flow_test.dart' as flows;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  BeaconMap.showTiles = false;
  FirstLaunch.remember = false;
  flows.main();
}
