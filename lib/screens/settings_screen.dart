import 'package:flutter/material.dart';

import '../data/app_settings.dart';
import '../data/shelter_repository.dart';
import '../mono/mono_nav.dart';
import '../mono/mono_theme.dart';
import '../mono/mono_widgets.dart';
import '../services/services.dart';

/// 設定（Beacon Mono）
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings.instance;
    return MonoTabScaffold(
      tab: MonoTab.settings,
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(Mono.side, 20, Mono.side, 24),
          children: [
            const SizedBox(height: 56),
            const MonoTitle('設定'),
            const SizedBox(height: 24),
            MonoCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('文字の大きさ', style: Mono.text(13, color: Mono.sub)),
                  const SizedBox(height: 4),
                  Text('避難所まで約400m', style: Mono.text(20, weight: 500)),
                  const SizedBox(height: 14),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: MonoToggle(
                      labels: [for (final l in FontSizeLevel.values) l.label],
                      selected: settings.fontSize.index,
                      onChanged: (i) =>
                          settings.fontSize = FontSizeLevel.values[i],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            if (Services.location case final AppLocationService location)
              ListenableBuilder(
                listenable: location,
                builder: (context, _) => MonoCard(
                  dark: location.forceDemo,
                  onTap: () => location.forceDemo = !location.forceDemo,
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              location.forceDemo ? 'ON' : 'OFF',
                              style: Mono.text(
                                13,
                                color: location.forceDemo
                                    ? Mono.faint
                                    : Mono.sub,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'デモモード',
                              style: Mono.text(
                                20,
                                weight: 500,
                                color: location.forceDemo
                                    ? Mono.white
                                    : Mono.ink,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              location.forceDemo
                                  ? '三宮駅付近から、ナビで自動で歩きます（発表・練習用）'
                                  : location.usingDemo
                                  ? location.demoReason ?? ''
                                  : '本物の現在地（GPS）を使っています',
                              style: Mono.text(
                                13,
                                color: location.forceDemo
                                    ? Mono.faint
                                    : Mono.sub,
                                height: 1.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: location.forceDemo,
                        onChanged: (v) => location.forceDemo = v,
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 10),
            _InfoCard(
              label: '避難所',
              title: '${ShelterRepository.shelters.length}か所',
              body:
                  '${ShelterRepository.source ?? ''}'
                  '${ShelterRepository.dataLabel == null ? '' : '・${ShelterRepository.dataLabel}'}',
            ),
            const SizedBox(height: 10),
            const _InfoCard(
              label: '道（ルート計算）',
              title: 'オフライン',
              body: '© OpenStreetMap contributors（ODbL）。電波が無くても、アプリの中の道でルートを計算します',
            ),
            const SizedBox(height: 10),
            const _InfoCard(
              label: '地図',
              title: '国土地理院',
              body: '淡色地図を白黒で表示。一度見た場所は、電波が無くても表示できます',
            ),
            const SizedBox(height: 20),
            Text(
              '「体験」は防災訓練や防災学習のための機能です。実際の緊急速報や警報とは連携していません。',
              style: Mono.text(13, color: Mono.sub, height: 1.6),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.label,
    required this.title,
    required this.body,
  });

  final String label;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return MonoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Mono.text(13, color: Mono.sub)),
          const SizedBox(height: 4),
          Text(title, style: Mono.text(24, weight: 500)),
          const SizedBox(height: 6),
          Text(body, style: Mono.text(13, color: Mono.sub, height: 1.5)),
        ],
      ),
    );
  }
}
