import 'package:flutter/material.dart';

import '../data/app_settings.dart';
import '../data/shelter_repository.dart';
import '../theme/app_colors.dart';
import '../widgets/bottom_nav.dart';

/// 設定画面。
///
/// ふつうの設定アプリと同じ形：小さな見出し＋白いグループ＋1行に1つの設定。
/// - 文字の大きさ（アプリ全体にすぐ反映される）
/// - フリガナ・言語（選べるが、表示はまだ日本語のみ＝「準備中」と出す）
/// - 避難所データ・地図データ（出典・時点・保存エリア）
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

  Future<void> _pickLanguage(BuildContext context) async {
    final settings = AppSettings.instance;
    final picked = await showModalBottomSheet<AppLanguage>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: RadioGroup<AppLanguage>(
          groupValue: settings.language,
          onChanged: (lang) => Navigator.of(context).pop(lang),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final lang in AppLanguage.values)
                RadioListTile<AppLanguage>(
                  value: lang,
                  title: Text(lang.label),
                  subtitle: lang == AppLanguage.japanese
                      ? null
                      : const Text('準備中'),
                  enabled: lang == AppLanguage.japanese,
                ),
            ],
          ),
        ),
      ),
    );
    if (picked != null) settings.language = picked;
  }

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings.instance;
    final shelterCount = ShelterRepository.shelters.length;
    return Scaffold(
      appBar: AppBar(title: const Text('設定')),
      bottomNavigationBar: const BeaconBottomNav(current: AppTab.settings),
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            const _SectionHeader('表示'),
            _Group(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('文字の大きさ', style: _Styles.title),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<FontSizeLevel>(
                          showSelectedIcon: false,
                          style: SegmentedButton.styleFrom(
                            selectedBackgroundColor: AppColors.navy,
                            selectedForegroundColor: Colors.white,
                            foregroundColor: AppColors.text,
                            side: const BorderSide(
                              color: AppColors.borderStrong,
                            ),
                          ),
                          segments: [
                            for (final level in FontSizeLevel.values)
                              ButtonSegment(
                                value: level,
                                label: Text(level.label),
                              ),
                          ],
                          selected: {settings.fontSize},
                          onSelectionChanged: (s) =>
                              settings.fontSize = s.first,
                        ),
                      ),
                      const SizedBox(height: 12),
                      // いまの大きさの見本（アプリ全体がこの大きさになる）
                      const Text(
                        '見本：避難所まで約400mです',
                        style: TextStyle(
                          fontSize: 15,
                          color: AppColors.textSub,
                        ),
                      ),
                    ],
                  ),
                ),
                SwitchListTile(
                  value: settings.furigana,
                  onChanged: (v) => settings.furigana = v,
                  title: const Text('フリガナ', style: _Styles.title),
                  subtitle: const Text(
                    '漢字に読みがなをつけます（準備中）',
                    style: _Styles.subtitle,
                  ),
                ),
              ],
            ),
            const _SectionHeader('言語'),
            _Group(
              children: [
                ListTile(
                  title: const Text('言語', style: _Styles.title),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(settings.language.label, style: _Styles.value),
                      const Icon(
                        Icons.chevron_right,
                        color: AppColors.textMuted,
                      ),
                    ],
                  ),
                  onTap: () => _pickLanguage(context),
                ),
              ],
            ),
            const _SectionHeader('避難所・地図データ'),
            _Group(
              children: [
                ListTile(
                  title: const Text('避難所データ', style: _Styles.title),
                  subtitle: Text(
                    ShelterRepository.usingSampleData
                        ? '仮データ（実在しません）'
                        : '${ShelterRepository.source ?? ''}'
                              '${ShelterRepository.dataLabel == null ? '' : '・${ShelterRepository.dataLabel}'}',
                    style: _Styles.subtitle,
                  ),
                  trailing: Text('$shelterCountか所', style: _Styles.value),
                ),
                ListTile(
                  title: const Text('保存エリア', style: _Styles.title),
                  subtitle: Text(_wards.join('・'), style: _Styles.subtitle),
                  trailing: const Text('神戸市', style: _Styles.value),
                ),
                const ListTile(
                  title: Text('地図', style: _Styles.title),
                  subtitle: Text(
                    '国土地理院の淡色地図。一度見た場所は、電波が無くても表示できます',
                    style: _Styles.subtitle,
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.refresh, color: AppColors.navy),
                  title: const Text(
                    '最新のデータを確認',
                    style: TextStyle(
                      fontSize: 16,
                      color: AppColors.navy,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onTap: () => _updateData(context),
                ),
              ],
            ),
            const _SectionHeader('体験モードについて'),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                '「体験」は防災訓練や防災学習のための機能です。実際の緊急速報や警報とは連携していません。'
                '本当の災害のときは、テレビ・ラジオ・自治体からの情報も確認してください。',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.6,
                  color: AppColors.textSub,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Styles {
  static const title = TextStyle(fontSize: 16, color: AppColors.text);
  static const subtitle = TextStyle(fontSize: 13, color: AppColors.textSub);
  static const value = TextStyle(fontSize: 15, color: AppColors.textMuted);
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: AppColors.textSub,
      ),
    ),
  );
}

/// 白い角丸のグループ（行の間に細い線）
class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              const Divider(height: 1, indent: 16, color: AppColors.border),
            children[i],
          ],
        ],
      ),
    );
  }
}
