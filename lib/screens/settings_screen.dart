import 'package:flutter/material.dart';

import '../data/app_settings.dart';
import '../data/shelter_repository.dart';
import '../theme/app_colors.dart';
import '../widgets/app_icon.dart';
import '../widgets/bottom_nav.dart';

/// 設定画面。Figma「設定 v2」。
///
/// - 文字の大きさ（アプリ全体にすぐ反映される）
/// - フリガナ表示・言語（選べるだけ。表示はまだ日本語のみ）
/// - 地図データ（保存エリア）
/// - 体験モードについて
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  // 神戸市の9区（避難所データもこの9区）
  static const _wards = [
    '東灘区',
    '灘区',
    '中央区',
    '兵庫区',
    '北区',
    '長田区',
    '須磨区',
    '垂水区',
    '西区',
  ];

  void _updateData(BuildContext context) {
    final status = ShelterRepository.usingSampleData
        ? '今は仮のデータで動いています。'
        : '避難所データは${ShelterRepository.dataLabel ?? ''}です。';
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('$status ネットからの更新は準備中です。')));
  }

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings.instance;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: const Text('設定')),
      bottomNavigationBar: const BeaconBottomNav(current: AppTab.settings),
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 24),
          children: [
            const _SectionTitle('表示・アクセシビリティー'),
            _Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _Label('フォントサイズ'),
                  Slider(
                    value: settings.fontSize.index.toDouble(),
                    max: FontSizeLevel.values.length - 1.0,
                    divisions: FontSizeLevel.values.length - 1,
                    label: settings.fontSize.label,
                    activeColor: const Color(0xFF7ED957),
                    inactiveColor: const Color(0xFFBDBDBD),
                    onChanged: (v) =>
                        settings.fontSize = FontSizeLevel.values[v.round()],
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '最小',
                          style: TextStyle(fontSize: 13, letterSpacing: 3.9),
                        ),
                        Text(
                          '標準',
                          style: TextStyle(fontSize: 20, letterSpacing: 6),
                        ),
                        Text(
                          '最大',
                          style: TextStyle(fontSize: 32, letterSpacing: 9.6),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      const Expanded(child: _Label('フリガナ表示')),
                      Switch(
                        value: settings.furigana,
                        activeTrackColor: const Color(0xFF7ED957),
                        onChanged: (v) => settings.furigana = v,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const _SectionTitle('言語'),
            _Panel(
              child: Row(
                children: [
                  const Expanded(child: _Label('現在の言語', spacing: 2)),
                  Container(
                    width: 160,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<AppLanguage>(
                        value: settings.language,
                        isExpanded: true,
                        icon: const Icon(
                          Icons.arrow_drop_down,
                          color: Colors.black,
                        ),
                        items: [
                          for (final lang in AppLanguage.values)
                            DropdownMenuItem(
                              value: lang,
                              child: Text(
                                lang.label,
                                style: const TextStyle(
                                  fontSize: 18,
                                  letterSpacing: 2,
                                ),
                              ),
                            ),
                        ],
                        onChanged: (lang) {
                          if (lang != null) settings.language = lang;
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const _SectionTitle('地図データ'),
            _Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _Label('地図データの更新'),
                  const SizedBox(height: 16),
                  Center(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.safe,
                      ),
                      onPressed: () => _updateData(context),
                      child: const Text('最新データを取得'),
                    ),
                  ),
                  const SizedBox(height: 24),
                  const _Label('保存エリア', spacing: 2),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Text(
                              '神戸市',
                              style: TextStyle(
                                fontSize: 16,
                                letterSpacing: 1.6,
                              ),
                            ),
                            Icon(Icons.expand_more, size: 20),
                          ],
                        ),
                        Padding(
                          padding: const EdgeInsets.only(left: 26, top: 4),
                          child: Wrap(
                            spacing: 14,
                            runSpacing: 6,
                            children: [
                              for (final ward in _wards)
                                Text(
                                  ward,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    letterSpacing: 1.6,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    ShelterRepository.usingSampleData
                        ? '避難所：仮データ（実在しません）'
                        : '避難所の出典：${ShelterRepository.source ?? ''}'
                              '${ShelterRepository.dataLabel == null ? '' : '（${ShelterRepository.dataLabel}）'}'
                              '\n${ShelterRepository.shelters.length}か所',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSub,
                    ),
                  ),
                ],
              ),
            ),
            const _SectionTitle('体験モードについて'),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFD9D9D9),
                borderRadius: BorderRadius.circular(5),
              ),
              child: Row(
                children: [
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      AppIcon.info.build(),
                      const Text('！', style: TextStyle(fontSize: 18)),
                    ],
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      '防災訓練や防災学習を目的としたものです。実際の緊急連絡とは連携しません。',
                      style: TextStyle(fontSize: 13, letterSpacing: 2),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 10, 0, 12),
    child: Text(text, style: const TextStyle(fontSize: 20, letterSpacing: 6)),
  );
}

class _Label extends StatelessWidget {
  const _Label(this.text, {this.spacing = 6});

  final String text;
  final double spacing;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: TextStyle(fontSize: 20, letterSpacing: spacing));
}

/// 灰色の角丸のグループ
class _Panel extends StatelessWidget {
  const _Panel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
    decoration: BoxDecoration(
      color: AppColors.panel,
      borderRadius: BorderRadius.circular(20),
    ),
    child: child,
  );
}
