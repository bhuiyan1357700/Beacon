import 'package:flutter/material.dart';

import 'data/app_settings.dart';
import 'data/first_launch.dart';
import 'data/shelter_repository.dart';
import 'screens/home_screen.dart';
import 'screens/startup_screen.dart';
import 'services/services.dart';
import 'theme/app_theme.dart';
import 'widgets/beacon_map.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 避難所データ（オフラインでも使えるよう、アプリの中に入っている）を読み込む
  await ShelterRepository.load();
  // 地図の絵を端末に保存して、一度見た場所は電波が無くても出せるようにする
  await BeaconMap.setUpOfflineCache();

  // 音声案内は端末の読み上げエンジンを使う
  Services.speech = TtsSpeechService();
  // デモ：GPS がまだ仮なので、ナビを始めたら 8倍速でルートを歩く
  // （本物の GPS につないだら、この行を消す）
  Services.simulatedWalkSpeedup = 8;

  // はじめての起動なら、位置情報をお願いするスタート画面から始める
  final firstLaunch = await FirstLaunch.isFirstLaunch();

  runApp(BeaconApp(showStartup: firstLaunch));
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
        theme: AppTheme.normal,
        // 設定画面の「フォントサイズ」をアプリ全体に反映する
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(AppSettings.instance.fontSize.scale),
          ),
          child: child!,
        ),
        home: showStartup ? const StartupScreen() : const HomeScreen(),
      ),
    );
  }
}
