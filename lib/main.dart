import 'dart:async';
import 'dart:io' show Directory;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'data/app_settings.dart';
import 'data/browser_settings_storage.dart';
import 'data/first_launch.dart';
import 'data/my_places.dart';
import 'data/settings_store.dart';
import 'data/shelter_repository.dart';
import 'data/user_profile.dart';
import 'screens/home_screen.dart';
import 'screens/startup_screen.dart';
import 'services/app_updater.dart';
import 'services/area_packs.dart';
import 'services/area_route_service.dart';
import 'services/personal_advice.dart';
import 'services/services.dart';
import 'services/shelter_updater.dart';
import 'mono/mono_theme.dart';
import 'theme/app_theme.dart';
import 'widgets/beacon_map.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // アプリに入れているフォントのライセンスを「使っているソフトのライセンス」に出す
  LicenseRegistry.addLicense(_fontLicenses);
  // 避難所データ（オフラインでも使えるよう、アプリの中に入っている）を読み込む
  // 前にダウンロードした最新の避難所データがあれば、そちらを使う
  final dataDir = await _shelterDataDirectory();
  ShelterRepository.downloads = dataDir;
  await ShelterRepository.load();
  // 全国の避難所は大きいので、起動を待たせず後から読む（読み終えたら画面が描き直される）
  unawaited(ShelterRepository.loadNationwide());
  // 読み終えたら、新しい避難所データがあるか確かめる（1日1回まで。電波が無ければ何もしない）
  if (dataDir != null) {
    final updater = ShelterDataUpdater.instance = ShelterDataUpdater(
      directory: dataDir,
    );
    unawaited(ShelterRepository.nationwideReady.then((_) => updater.check()));
  }
  // 地図の絵を端末に保存して、一度見た場所は電波が無くても出せるようにする
  await BeaconMap.setUpOfflineCache();

  // 音声案内は端末の読み上げエンジンを使う
  Services.speech = TtsSpeechService();
  Services.alarm = DeviceAlarmService();
  Services.messages = const DeviceMessageService();
  // 道のデータが無い地域のナビで、矢印を避難所の方へ向ける
  Services.heading = const DeviceHeadingService();
  // 現在地：本物の GPS。使えない・日本の外ならデモ（三宮駅付近）
  final location = AppLocationService(gps: const GpsLocationService());
  Services.location = location;
  // 文字の大きさ・デモモードなど、前に選んだ設定に戻す（変えたら、そのたびに覚える）
  await SettingsStore(platformSettingsStorage()).attach(
    settings: AppSettings.instance,
    location: location,
    profile: UserProfile.instance,
    places: MyPlaces.instance,
  );
  // 「あなたについて」の答えに合わせて、歩く速さ（徒歩◯分）を変える
  void useProfile() =>
      walkingSpeed = PersonalAdvice(UserProfile.instance).walkingSpeed;
  UserProfile.instance.addListener(useProfile);
  useProfile();
  // デモのときだけ、ナビを始めたら 8倍速でルートを歩く（本物の GPS のときは歩かない）
  Services.simulatedWalkSpeedup = 8;
  // ルート：アプリに入っている神戸市の道で計算する（電波が無くても動く）。
  // ほかの市区町村は、ダウンロードしたエリアパックの道で計算する
  RouteService? kobe;
  try {
    kobe = await OfflineRouteService.load();
  } on Object catch (e) {
    debugPrint('神戸市の道のデータを読めませんでした：$e');
  }
  final packs = await _areaPacks();
  if (packs != null) {
    Services.routes = AreaRouteService(builtIn: kobe, packs: packs);
    // 道のデータの一覧を新しくする（1日1回まで。電波が無ければ何もしない）
    unawaited(packs.refreshIndex());
  } else if (kobe != null) {
    Services.routes = kobe;
  } else {
    debugPrint('道のデータがありません。仮のルートを使います');
  }

  // 新しいバージョンのアプリがあるか、サイトで確かめる（1日1回まで。起動は待たせない）
  await _setUpAppUpdater();

  // はじめての起動なら、位置情報をお願いするスタート画面から始める
  final firstLaunch = await FirstLaunch.isFirstLaunch();

  runApp(BeaconApp(showStartup: firstLaunch));
}

/// 道のデータの一覧の場所。エミュレーターで試すときは
/// --dart-define=BEACON_ROADS_INDEX=http://10.0.2.2:8766/roads-index.json のように変えられる
const _roadsIndexUrl = String.fromEnvironment(
  'BEACON_ROADS_INDEX',
  defaultValue: AreaPacks.defaultIndexUrl,
);

/// 新しいバージョンのお知らせ（version.json）の場所。
/// サイトができたら defaultValue に入れる。空のあいだは、確かめない・何も出さない。
const _appVersionUrl = String.fromEnvironment(
  'BEACON_VERSION_URL',
  defaultValue: '',
);

Future<void> _setUpAppUpdater() async {
  if (kIsWeb || _appVersionUrl.isEmpty) return;
  try {
    final dir = await getApplicationSupportDirectory();
    final info = await PackageInfo.fromPlatform();
    final updater = AppUpdater.instance = AppUpdater(
      directory: dir,
      versionUrl: _appVersionUrl,
      currentVersion: info.version,
      platform: defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android',
    );
    unawaited(updater.check());
  } on Object catch (e) {
    debugPrint('アプリの更新を確かめる準備ができませんでした：$e');
  }
}

/// エリアパック（市区町村ごとの道のデータ）。Web 版・フォルダが取れないときは null
Future<AreaPacks?> _areaPacks() async {
  if (kIsWeb) return null;
  try {
    final dir = await getApplicationSupportDirectory();
    final packs = AreaPacks.instance = AreaPacks(
      directory: Directory(p.join(dir.path, 'roads')),
      indexUrl: _roadsIndexUrl,
    );
    await packs.init();
    return packs;
  } on Object catch (e) {
    debugPrint('道のデータのフォルダを使えません：$e');
    return null;
  }
}

/// ダウンロードした避難所データを置くフォルダ（Web 版・取れないときは null）
Future<Directory?> _shelterDataDirectory() async {
  if (kIsWeb) return null;
  try {
    final dir = await getApplicationSupportDirectory();
    return Directory(p.join(dir.path, 'shelter_data'));
  } on Object {
    return null;
  }
}

Stream<LicenseEntry> _fontLicenses() async* {
  for (final (font, file) in const [
    ('BIZ UDPGothic', 'assets/fonts/OFL.txt'),
    ('Space Grotesk', 'assets/fonts/OFL_SpaceGrotesk.txt'),
  ]) {
    yield LicenseEntryWithLineBreaks([font], await rootBundle.loadString(file));
  }
}

class BeaconApp extends StatelessWidget {
  const BeaconApp({super.key, this.showStartup = false});

  /// スタート画面（位置情報の許可）から始めるか
  final bool showStartup;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppSettings.instance,
      builder: (context, _) => MaterialApp(
        title: 'Beacon',
        debugShowCheckedModeBanner: false,
        theme: Mono.theme,
        // 文字の大きさ＝端末の設定 × アプリの設定画面の「文字の大きさ」。
        // 大きくなりすぎて画面が崩れないよう、最大で2倍にする。
        builder: (context, child) {
          final system = MediaQuery.textScalerOf(context).scale(1);
          final scale = (system * AppSettings.instance.fontSize.scale).clamp(
            0.8,
            maxTextScale,
          );
          return MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          );
        },
        home: showStartup ? const StartupScreen() : const HomeScreen(),
      ),
    );
  }
}
