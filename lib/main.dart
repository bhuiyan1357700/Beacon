import 'package:flutter/material.dart';

import 'data/shelter_repository.dart';
import 'screens/home_screen.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 避難所データ（オフラインでも使えるよう、アプリの中に入っている）を読み込む
  await ShelterRepository.load();
  runApp(const BeaconApp());
}

class BeaconApp extends StatelessWidget {
  const BeaconApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Beacon',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.normal,
      home: const HomeScreen(),
    );
  }
}
